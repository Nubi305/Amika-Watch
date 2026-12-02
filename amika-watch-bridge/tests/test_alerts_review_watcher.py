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
