"""Review of v15-alerts, blocking 3: a brain blip must not re-ring pending approvals."""
import asyncio

from test_alerts import AUTH, make


def test_probe_brain_blip_rerings_pending_approvals(tmp_path):
    from bridge.openamika_tools import BrainUnavailable, MockBrainTools

    client, ctx, _, _ = make(tmp_path)
    brain = MockBrainTools(now=1_764_619_200.0)
    ctx.state["brain_tools"] = brain
    watcher = ctx.state["work_watcher"]
    asyncio.run(watcher.poll())
    brain.pending.append({"id": "new01", "ts": 1_764_619_300.0, "server": "gmail", "tool": "send_email",
                          "arguments": {"to": "a@example.com"}})
    first = asyncio.run(watcher.poll())
    real = brain.status

    async def down():
        raise BrainUnavailable("down")
    brain.status = down
    during = asyncio.run(watcher.poll())
    brain.status = real
    after = asyncio.run(watcher.poll())
    rings = [a for a in client.get("/alerts", headers=AUTH).json()["alerts"] if a["category"] == "amika-approval"]
    print("first:", len(first), "during:", len(during), "after brain is back:", len(after),
          "approval rings:", [(a["data"], a["requested_kind"]) for a in rings])
    assert len(rings) == 1


def _rings(client):
    return [a for a in client.get("/alerts", headers=AUTH).json()["alerts"] if a["category"] == "amika-approval"]


def _brain(ctx):
    from bridge.openamika_tools import BrainUnavailable, MockBrainTools

    brain = MockBrainTools(now=1_764_619_200.0)
    ctx.state["brain_tools"] = brain
    real = brain.status

    async def down():
        raise BrainUnavailable("down")

    return brain, (lambda: setattr(brain, "status", down)), (lambda: setattr(brain, "status", real))


def test_r2_n1_bridge_approvals_ring_while_brain_is_down(tmp_path):
    """Review r2 N1: the Bridge's own (br-) approvals still ring while OpenAmika is down, once each."""
    client, ctx, _, _ = make(tmp_path)
    brain, go_down, come_back = _brain(ctx)
    approvals = ctx.state["approvals"]
    approvals.register_handler("test", lambda *a, **k: None)
    watcher = ctx.state["work_watcher"]
    asyncio.run(watcher.poll())  # baseline, brain up
    brain.pending.append({"id": "old01", "ts": 1_764_619_300.0, "server": "gmail", "tool": "send_email", "arguments": {}})
    asyncio.run(watcher.poll())
    go_down()
    made = approvals.create("test", "Bridge asks", "detail")
    asyncio.run(watcher.poll())
    asyncio.run(watcher.poll())
    come_back()
    asyncio.run(watcher.poll())
    rings = _rings(client)
    assert sorted(r["data"]["approval_id"].partition(".")[0] for r in rings) == sorted(["oc-old01", made.id])


def test_r2_n1_brain_down_at_startup_does_not_ring_its_old_ones(tmp_path):
    """Review r2 N1: with the brain down at the first poll, its pending ones are learnt at the first poll it answers."""
    client, ctx, _, _ = make(tmp_path)
    brain, go_down, come_back = _brain(ctx)
    brain.pending.append({"id": "old01", "ts": 1_764_619_300.0, "server": "gmail", "tool": "send_email", "arguments": {}})
    go_down()
    watcher = ctx.state["work_watcher"]
    asyncio.run(watcher.poll())
    come_back()
    asyncio.run(watcher.poll())
    assert _rings(client) == []
    brain.pending.append({"id": "new01", "ts": 1_764_619_400.0, "server": "gmail", "tool": "send_email", "arguments": {}})
    asyncio.run(watcher.poll())
    assert [r["data"]["approval_id"].partition(".")[0] for r in _rings(client)] == ["oc-new01"]
