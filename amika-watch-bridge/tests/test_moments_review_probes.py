"""The reviewer's probes for heart (docs/reviews/v15-heart-probes.py.txt, review of 4bd540c), against the real
scheduler and AlertHub: skipped until claude/v15-alerts is merged (bridge.scheduler). Print-only probes became asserts."""
from __future__ import annotations

import asyncio
import json
import time
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
from fastapi.testclient import TestClient

from conftest import API_KEY, read_log

pytest.importorskip("bridge.scheduler")
from bridge import moments
from bridge.app import create_app
from bridge.features import FEATURES
from bridge.logging_setup import setup_logging
from bridge.storage import Storage

NY = ZoneInfo("America/New_York")
H = {"X-API-Key": API_KEY}


@pytest.fixture
def box():
    return {"now": datetime(2026, 12, 1, 15, 0, tzinfo=NY)}


@pytest.fixture
def make(settings, log_dir, clock, box):
    def build(openamika=None) -> TestClient:
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        app = create_app(settings, openamika=openamika, logger=logger, clock=clock, now=lambda: box["now"],
                         storage=Storage(None))
        return TestClient(app)
    return build


def test_order_of_features():
    assert FEATURES[-1] == "bridge.hardening" and "bridge.moments" in FEATURES and "bridge.scheduler" in FEATURES


def test_bedtime_registered_with_moments_loaded_before_the_scheduler(settings, log_dir, clock):
    order = [f for f in FEATURES if f != "bridge.moments"]
    order.insert(order.index("bridge.scheduler"), "bridge.moments")
    logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
    app = create_app(settings, logger=logger, clock=clock, storage=Storage(None), features=order)
    ids = [t["id"] for t in TestClient(app).get("/scheduled-tasks", headers=H).json()["tasks"]]
    assert "builtin-heart-bedtime" in ids


def test_bedtime_registered_with_real_scheduler(make):
    client = make()
    ids = [t["id"] for t in client.get("/scheduled-tasks", headers=H).json()["tasks"]]
    print("scheduled task ids:", ids)
    assert "builtin-heart-bedtime" in ids


class StrBrain:
    """The real live client's inject contract (openamika_live.py on claude/v15-alerts): returns str."""
    mode = "live"

    def __init__(self, delay=0.0):
        self.delay = delay
        self.calls = 0

    async def health(self):
        return "up"

    async def talk(self, *a):
        raise AssertionError

    async def inject(self, note, context_line):
        self.calls += 1
        await asyncio.sleep(self.delay)
        return "Morning, love. You have two messages."


def test_voiced_brief_with_real_inject_contract(make):
    brain = StrBrain()
    client = make(openamika=brain)
    brief = asyncio.run(moments.morning_brief(client.app.state.ctx, datetime(2026, 12, 2, 7, 5, tzinfo=NY)))
    print("inject calls", brain.calls, "voiced", brief.voiced, "text", brief.text)
    assert brief.voiced, "her words were thrown away: inject returns str, moments reads .text"


def test_real_cap_one_count_each(make, box):
    client = make()
    ctx = client.app.state.ctx
    hub = ctx.state["alerts"]
    ctx.state["health_opt_in"] = True  # D-49: only then is a stress check-in claimed
    box["now"] = datetime(2026, 12, 2, 9, 0, tzinfo=NY)
    r1 = client.post("/moments/claim", json={"id": "S1", "kind": "stress"}, headers=H).json()
    r1b = client.post("/moments/claim", json={"id": "S1", "kind": "stress"}, headers=H).json()
    r2 = client.post("/moments/claim", json={"id": "M1", "kind": "morning"}, headers=H).json()
    r3 = client.post("/moments/claim", json={"id": "S2", "kind": "stress"}, headers=H).json()
    print(r1, r1b, r2, r3, "today", hub.proactive_today())
    assert r1["allowed"] and r1b == r1 and r2["allowed"] and r3["reason"] == "cap_reached"
    assert hub.proactive_today() == 2


def test_bedtime_through_real_scheduler_counts_once_and_not_downgraded(make, box):
    client = make()
    ctx = client.app.state.ctx
    sched, hub = ctx.state["scheduler"], ctx.state["alerts"]
    if "builtin-heart-bedtime" not in sched.builtins:
        moments.register_with_scheduler(ctx)
    box["now"] = datetime(2026, 12, 2, 23, 0, tzinfo=NY)
    sched.last_tick = None
    started = asyncio.run(sched.tick(box["now"]))
    alerts = client.get("/alerts", headers=H).json()
    print("started", started, "alerts", [(a["kind"], a["body"], a["proactive"]) for a in alerts["alerts"]],
          "today", hub.proactive_today())
    # D-62: the task still runs at quiet-hours start, sends nothing and takes no slot (it sent one `notify` alert and
    # counted 1 before; the devices send the wind-down themselves now).
    assert "builtin-heart-bedtime" in started
    assert [a["kind"] for a in alerts["alerts"] if a["body"] == moments.BEDTIME_TEXT] == []
    assert hub.proactive_today() == 0
    row = sched.row("builtin-heart-bedtime")
    assert row["last_status"] == "nothing_to_send"


def test_bedtime_spends_the_last_slot_of_a_day_whose_cap_is_used(make, box):
    client = make()
    ctx = client.app.state.ctx
    sched, hub = ctx.state["scheduler"], ctx.state["alerts"]
    if "builtin-heart-bedtime" not in sched.builtins:
        moments.register_with_scheduler(ctx)
    box["now"] = datetime(2026, 12, 2, 10, 0, tzinfo=NY)
    for i in range(2):
        assert client.post("/moments/claim", json={"id": f"S{i}", "kind": "morning"}, headers=H).json()["allowed"]
    box["now"] = datetime(2026, 12, 2, 23, 0, tzinfo=NY)
    sched.last_tick = None
    started = asyncio.run(sched.tick(box["now"]))
    row = sched.row("builtin-heart-bedtime")
    print("started", started, "status", row["last_status"], "today", hub.proactive_today())
    assert hub.proactive_today() == 2


def test_morning_claim_latency_vs_iphone_timeout(make, box, monkeypatch):
    """The cap is claimed first, then the brief is built; the iPhone's BridgeClient gives up at 10 s."""
    brain = StrBrain(delay=30)
    client = make(openamika=brain)
    ctx = client.app.state.ctx
    hub = ctx.state["alerts"]
    box["now"] = datetime(2026, 12, 2, 7, 30, tzinfo=NY)
    t = time.perf_counter()
    r = client.post("/moments/claim", json={"id": "M1", "kind": "morning"}, headers=H).json()
    took = time.perf_counter() - t
    print(f"morning claim took {took:.1f}s, allowed={r['allowed']}, slots used={hub.proactive_today()}")
    assert took < 10, "slower than the iPhone's 10 s BridgeClient timeout: slot spent, Watch shows nothing"


def test_concurrent_resend_same_id_counts_twice(make, box):
    brain = StrBrain(delay=1)
    client = make(openamika=brain)
    ctx = client.app.state.ctx
    hub = ctx.state["alerts"]
    box["now"] = datetime(2026, 12, 2, 7, 30, tzinfo=NY)

    async def both():
        body = moments.MomentClaim(id="M1", kind="morning")
        return await asyncio.gather(moments.claim(ctx, body, box["now"]), moments.claim(ctx, body, box["now"]))
    asyncio.run(both())
    print("slots used by one claim id sent twice:", hub.proactive_today())
    assert hub.proactive_today() == 1


def test_with_health_context_off_a_stress_claim_leaves_nothing(make, box, log_dir):
    """D-49: with Health Context off a stress check-in stays on the Watch. One that reaches the Bridge anyway (an old
    Watch) is refused "off": no slot, no row, no memory, no log line."""
    client = make()
    ctx = client.app.state.ctx
    assert not ctx.state.get("health_opt_in")
    box["now"] = datetime(2026, 12, 2, 14, 3, tzinfo=NY)
    before = read_log(log_dir)
    r = client.post("/moments/claim", json={"id": "S1", "kind": "stress"}, headers=H).json()
    assert r == {"id": "S1", "kind": "stress", "allowed": False, "reason": "off", "text": "", "status": ""}
    assert read_log(log_dir) == before
    assert ctx.storage.query("SELECT COUNT(*) AS n FROM proactive_claims")[0]["n"] == 0
    assert not ctx.state["moment_claims"].answers and ctx.state["alerts"].proactive_today() == 0


def test_delete_all_clears_claims_and_moment_memory(make, box):
    client = make()
    ctx = client.app.state.ctx
    ctx.state["health_opt_in"] = True
    box["now"] = datetime(2026, 12, 2, 14, 3, tzinfo=NY)
    client.post("/moments/claim", json={"id": "S1", "kind": "stress"}, headers=H)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE", "force": True}, headers=H)
    assert r.status_code == 200, r.text
    rows = ctx.storage.query("SELECT COUNT(*) AS n FROM proactive_claims")
    print("after Delete All: claims", rows[0]["n"], "memory", len(ctx.state["moment_claims"].answers))
    assert rows[0]["n"] == 0 and not ctx.state["moment_claims"].answers


def test_spring_forward_bedtime_real_scheduler(make, box, settings):
    client = make()
    ctx = client.app.state.ctx
    sched = ctx.state["scheduler"]
    if "builtin-heart-bedtime" not in sched.builtins:
        moments.register_with_scheduler(ctx)
    client.post("/settings", json={"quiet_start": "02:30"}, headers=H)
    fired = []
    t = datetime(2026, 3, 7, 22, 0, tzinfo=NY).astimezone(ZoneInfo("UTC"))
    sched.last_tick = None
    for _ in range(8 * 60):
        box["now"] = t
        fired += asyncio.run(sched.tick(t))
        t += timedelta(minutes=1)
    assert "builtin-heart-bedtime" not in fired  # 02:30 does not exist that night
    client.post("/settings", json={"quiet_start": "01:30"}, headers=H)
    fired = []
    t = datetime(2026, 10, 31, 22, 0, tzinfo=NY).astimezone(ZoneInfo("UTC"))
    sched.last_tick = None
    for _ in range(8 * 60):
        box["now"] = t
        fired += asyncio.run(sched.tick(t))
        t += timedelta(minutes=1)
    assert fired.count("builtin-heart-bedtime") == 1  # 01:30 happens twice; once


def _all_records(client, log_dir) -> tuple[dict, list]:
    """Every table the Bridge keeps, and every log line, without the clock, salts and timings."""
    import json
    storage = client.app.state.ctx.storage
    tables = {r["name"]: [tuple(row) for row in storage.query(f'SELECT * FROM "{r["name"]}"')]
              for r in storage.query("SELECT name FROM sqlite_master WHERE type = 'table'")}
    lines = []
    for line in read_log(log_dir).splitlines():
        row = json.loads(line)
        for noisy in ("ts", "ip_hash", "duration_ms", "request_id"):
            row.pop(noisy, None)
        lines.append(row)
    return tables, lines


def test_a_stress_claim_leaves_nothing_a_morning_claim_does_not(settings, clock, tmp_path):
    """Re-reviews 2 and 3, blocking B1: Health Context on (off, a stress check-in never reaches the Bridge, D-49); a
    morning claim at 07:30 on one Bridge, a stress claim at
    14:03 on another, with a mail refresh that takes 1.5 s. Every table and every log line is the same, times
    included (the claim row holds the local day only), and both claims take the same short time."""
    seen, took = {}, {}
    for kind, at in (("morning", (7, 30)), ("stress", (14, 3))):
        folder = tmp_path / kind
        folder.mkdir()
        logger = setup_logging(folder, [settings.api_key], to_stdout=False)
        when = {"now": datetime(2026, 12, 2, 0, 5, tzinfo=NY)}  # both Bridges start at the same moment
        client = TestClient(create_app(settings, logger=logger, clock=clock, now=lambda: when["now"],
                                       storage=Storage(None)))
        ctx = client.app.state.ctx
        ctx.state["health_opt_in"] = True
        when["now"] = datetime(2026, 12, 2, *at, tzinfo=NY)
        feed = ctx.state["digest_feed"]
        slow_refresh = feed.digest

        async def digest(device, force_refresh=False):
            await asyncio.sleep(1.5)
            return await slow_refresh(device)

        feed.digest = digest
        start = time.perf_counter()
        r = client.post("/moments/claim", json={"id": "C1", "kind": kind}, headers=H).json()
        took[kind] = time.perf_counter() - start
        assert r["allowed"], r
        seen[kind] = _all_records(client, folder)
    import re

    def same(x):  # random row ids (pc-<hex>) differ run to run
        return re.sub(r"\b([a-z]+)-[0-9a-f]{12,}\b", r"\1-<id>", str(x))
    assert same(seen["stress"]) == same(seen["morning"])
    assert "stress" not in str(seen["stress"]) and "14:03" not in str(seen["stress"])
    assert took["morning"] < 0.3 and took["stress"] < 0.3, took


# --- re-review 3 of 947180f (docs/reviews/v15-heart-r3.md), blocking B1: timing ---

@pytest.mark.parametrize("health_context", [True, False])
def test_a_claim_leaves_no_log_line_and_no_time_of_day(make, box, log_dir, health_context):
    """Claims at 07:30 (morning) and 14:03, 14:08 (stress, the second refused): not one log line, and the claim rows
    carry the local day, never the time: nothing says when a stress check-in happened. Health Context off: the stress
    claims leave no row at all (D-49)."""
    client = make()
    ctx = client.app.state.ctx
    ctx.state["health_opt_in"] = health_context
    before = len(read_log(log_dir).splitlines())
    for at, kind, cid in [((7, 30), "morning", "M1"), ((14, 3), "stress", "S1"), ((14, 8), "stress", "S2"),
                          ((14, 13), "stress", "S3")]:
        box["now"] = datetime(2026, 12, 2, *at, tzinfo=NY)
        client.post("/moments/claim", json={"id": cid, "kind": kind}, headers=H)
    assert read_log(log_dir).splitlines()[before:] == []
    rows = [dict(r) for r in ctx.storage.query("SELECT kind, local_day, created_at FROM proactive_claims")]
    midnight = datetime(2026, 12, 2, tzinfo=NY).astimezone(ZoneInfo("UTC")).isoformat(timespec="microseconds")
    assert rows == [{"kind": "moment", "local_day": "2026-12-02", "created_at": midnight}] * (2 if health_context else 1)


def test_a_morning_claim_reads_only_the_cached_digest(make, box):
    """B1(d): a morning claim never refreshes or triages mail (that took 1.5 s, and only morning did it)."""
    client = make()
    ctx = client.app.state.ctx
    saved = asyncio.run(ctx.state["digest_feed"].digest("watch"))  # what the last refresh left
    refreshed = []

    class CachedOnly:
        mode = "live"

        async def digest(self, device, force_refresh=False):
            refreshed.append(device)
            await asyncio.sleep(1.5)
            return saved

        def cached(self, device):
            return saved

    ctx.state["digest_feed"] = CachedOnly()
    box["now"] = datetime(2026, 12, 2, 7, 30, tzinfo=NY)
    t = time.perf_counter()
    r = client.post("/moments/claim", json={"id": "M1", "kind": "morning"}, headers=H).json()
    assert r["allowed"] and time.perf_counter() - t < 0.5 and refreshed == []
    assert r["text"].startswith("Good morning. It's 7:30am. 2 messages need you")


# --- re-review 4 (docs/reviews/v15-heart-r4.md), blocking B3 (a)(b): no count of claims anywhere ---

def test_no_count_of_moment_claims_is_reported(make, box, log_dir):
    """How many moments were claimed on a day tells a stress check-in apart: the nightly purge line, the Delete All
    line and /debug store_counts report 0 for moment_claims, whatever the memory holds."""
    from bridge.data_lifecycle import DailyPurge

    client = make()
    ctx = client.app.state.ctx
    ctx.state["health_opt_in"] = True
    box["now"] = datetime(2026, 12, 2, 7, 30, tzinfo=NY)
    for cid, kind in (("M1", "morning"), ("S1", "stress")):
        assert client.post("/moments/claim", json={"id": cid, "kind": kind}, headers=H).json()["allowed"]
    assert len(ctx.state["moment_claims"].answers) == 2
    debug = client.get("/debug", headers=H).json()
    assert debug["store_counts"].get("moment_claims", 0) == 0
    box["now"] = datetime(2026, 12, 3, 9, 0, tzinfo=NY)  # past the memory's 24 h: the purge drops both
    assert DailyPurge(ctx).run_once().get("moment_claims", 0) == 0
    assert not ctx.state["moment_claims"].answers  # still purged, just not counted
    client.post("/moments/claim", json={"id": "M2", "kind": "morning"}, headers=H)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE", "force": True}, headers=H)
    assert r.status_code == 200, r.text
    assert r.json()["counts"].get("moment_claims", 0) == 0 and not ctx.state["moment_claims"].answers
    for line in read_log(log_dir).splitlines():
        row = json.loads(line)
        if "store_counts" in row:
            assert row["store_counts"].get("moment_claims", 0) == 0, row


def test_a_private_claim_in_the_repeated_hour_is_stamped_with_the_days_real_start(make):
    """B4: on the fall-back night the hour after midnight comes twice in the Azores (01:00 -> 00:00). A claim at
    00:30 on the second pass (fold=1) is stamped with the day's start, 00:00 local = 00:00Z, not 01:00Z."""
    client = make()
    ctx = client.app.state.ctx
    hub = ctx.state["alerts"]
    hub.tz = ZoneInfo("Atlantic/Azores")
    second_pass = datetime(2026, 10, 25, 0, 30, fold=1, tzinfo=hub.tz)
    assert second_pass.utcoffset() == timedelta(hours=-1)  # the repeated hour, winter time
    assert hub.claim_proactive("moment", second_pass, quiet_exempt=True, private=True)
    row = ctx.storage.query("SELECT local_day, created_at FROM proactive_claims")[0]
    assert row["local_day"] == "2026-10-25"
    assert datetime.fromisoformat(row["created_at"]) == datetime(2026, 10, 25, 0, 0, tzinfo=ZoneInfo("UTC"))
