"""The review of v15-alerts (docs/reviews/v15-alerts.md): the reviewer's probes, each failing at e4ef130, as tests."""
from __future__ import annotations

import asyncio
import json
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import httpx

from bridge.alerts import Alert
from bridge.scheduler import BuiltinTask
from test_alerts import AUTH, make

NY = ZoneInfo("America/New_York")
UTC = timezone.utc
BARK = {"ALERT_CHANNELS": "app,bark", "BARK_SERVER": "http://127.0.0.1:8080", "BARK_DEVICE_KEY": "devkey123"}


class SlowBark:
    def __init__(self, delay=0.05, body=None):
        self.delay, self.body = delay, body if body is not None else {"code": 200}
        self.n = 0

    async def handler(self, request):
        self.n += 1
        await asyncio.sleep(self.delay)
        return httpx.Response(200, content=json.dumps(self.body).encode(), headers={"content-type": "application/json"})

    @property
    def transport(self):
        return httpx.MockTransport(self.handler)


def test_probe_cap_race_two_concurrent_proactive(tmp_path):
    client, ctx, clock, _ = make(tmp_path, env=BARK, at=datetime(2026, 12, 1, 15, 0, tzinfo=NY))
    bark = SlowBark()
    ctx.state["alerts_transport"] = bark.transport
    hub = ctx.state["alerts"]

    async def go():
        await hub.deliver(Alert(kind="notify", title="A", body="first", proactive=True))
        r = await asyncio.gather(hub.deliver(Alert(kind="notify", title="B", body="second", proactive=True)),
                                 hub.deliver(Alert(kind="notify", title="C", body="third", proactive=True)))
        return r
    results = asyncio.run(go())
    print("delivered:", [r.delivered for r in results], "proactive_today:", hub.proactive_today())
    assert hub.proactive_today() <= 2, f"cap broken: {hub.proactive_today()} proactive alerts today"


def test_probe_claim_during_bark_await(tmp_path):
    client, ctx, clock, _ = make(tmp_path, env=BARK, at=datetime(2026, 12, 1, 15, 0, tzinfo=NY))
    ctx.state["alerts_transport"] = SlowBark().transport
    hub = ctx.state["alerts"]

    async def go():
        await hub.deliver(Alert(kind="notify", title="A", body="first", proactive=True))
        task = asyncio.ensure_future(hub.deliver(Alert(kind="notify", title="B", body="second", proactive=True)))
        await asyncio.sleep(0.01)  # the deliver is waiting on Bark
        claimed = hub.claim_proactive("heart-moment")
        await task
        return claimed
    claimed = asyncio.run(go())
    print("claim:", claimed, "proactive_today:", hub.proactive_today())
    assert hub.proactive_today() <= 2, f"cap broken: {hub.proactive_today()}"


def test_probe_bark_answers_json_null_loses_app_copy(tmp_path):
    client, ctx, clock, _ = make(tmp_path, env=BARK)
    ctx.state["alerts_transport"] = SlowBark(delay=0, body=None).transport
    # body=None -> {"code":200} default; force null
    bark = SlowBark(delay=0)
    bark.body = None

    async def handler(request):
        return httpx.Response(200, content=b"null", headers={"content-type": "application/json"})
    ctx.state["alerts_transport"] = httpx.MockTransport(handler)
    hub = ctx.state["alerts"]
    err = None
    try:
        asyncio.run(hub.deliver(Alert(kind="call", title="Approval", body="pay?")))
    except Exception as exc:
        err = exc
    listed = client.get("/alerts", headers=AUTH).json()["alerts"]
    print("exception:", type(err).__name__ if err else None, "queued for iPhone:", len(listed))
    assert err is None and len(listed) == 1
    assert listed[0]["kind"] == "call"
    assert json.loads(ctx.storage.query("SELECT channels FROM alerts")[0]["channels"]) == {"app": "queued", "bark": "refused"}


def test_probe_bark_failure_in_tick_skips_other_tasks(tmp_path):
    client, ctx, clock, _ = make(tmp_path, env=BARK)

    async def handler(request):
        return httpx.Response(200, content=b"[]", headers={"content-type": "application/json"})
    ctx.state["alerts_transport"] = httpx.MockTransport(handler)
    a = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "one"}, headers=AUTH).json()
    b = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "two"}, headers=AUTH).json()
    sched = ctx.state["scheduler"]
    at = datetime(2026, 12, 1, 16, 0, tzinfo=NY)
    clock.at = at
    err = None
    try:
        asyncio.run(sched.tick(at))
    except Exception as exc:
        err = exc
    clock.at = at + timedelta(minutes=1)
    asyncio.run(sched.tick(at + timedelta(minutes=1)))
    rows = {r["id"]: (r["last_run_key"], r["last_status"]) for r in sched.rows()}
    print("tick error:", type(err).__name__ if err else None, "a:", rows[a["id"]], "b:", rows[b["id"]],
          "alerts:", len(client.get("/alerts", headers=AUTH).json()["alerts"]))
    assert rows[b["id"]][1] is not None, "second task in the same minute never ran"


def test_probe_builtin_context_raising_blocks_the_rest(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    sched = ctx.state["scheduler"]

    async def bad_context():
        raise RuntimeError("feature bug")
    sched.register_builtin(BuiltinTask(id="builtin-aaa", title="x", cron="0 16 * * *", prompt="hi", context=bad_context))
    user = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "user task"}, headers=AUTH).json()
    at = datetime(2026, 12, 1, 16, 0, tzinfo=NY)
    clock.at = at
    err = None
    try:
        asyncio.run(sched.tick(at))
    except Exception as exc:
        err = exc
    row = [r for r in sched.rows() if r["id"] == user["id"]][0]
    print("tick error:", type(err).__name__ if err else None, "user task status:", row["last_status"])
    assert row["last_status"] is not None


def test_probe_inject_unexpected_error_blocks_the_rest(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    sched = ctx.state["scheduler"]
    calls = []

    async def inject(note, context):
        calls.append(note)
        if note == "first":
            raise ConnectionResetError("socket")
        return "ok " + note
    ctx.openamika.inject = inject
    a = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "first"}, headers=AUTH).json()
    b = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "second"}, headers=AUTH).json()
    at = datetime(2026, 12, 1, 16, 0, tzinfo=NY)
    clock.at = at
    err = None
    try:
        asyncio.run(sched.tick(at))
    except Exception as exc:
        err = exc
    print("tick error:", type(err).__name__ if err else None, "injects:", calls)
    assert calls == ["first", "second"]


def test_probe_dst_fall_back_two_times_in_repeated_hour(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    t = client.post("/scheduled-tasks", json={"cron": "0,30 1 * * *", "prompt": "pills"}, headers=AUTH).json()
    sched = ctx.state["scheduler"]
    runs = []
    minute = datetime(2026, 11, 1, 4, 0, tzinfo=UTC)
    while minute <= datetime(2026, 11, 1, 8, 0, tzinfo=UTC):
        clock.at = minute
        if asyncio.run(sched.tick(minute)):
            runs.append(minute.astimezone(NY).isoformat())
        minute += timedelta(minutes=1)
    print("runs:", runs)
    assert len(runs) == 2, runs


def test_probe_night_proactive_eats_morning_slot(tmp_path):
    client, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 2, 2, 0, tzinfo=NY))
    hub = ctx.state["alerts"]
    r1 = asyncio.run(hub.deliver(Alert(kind="notify", title="Amika", body="night thought 1", proactive=True)))
    clock.at = datetime(2026, 12, 2, 4, 0, tzinfo=NY)
    r2 = asyncio.run(hub.deliver(Alert(kind="notify", title="Amika", body="night thought 2", proactive=True)))
    clock.at = datetime(2026, 12, 2, 7, 30, tzinfo=NY)
    morning = hub.claim_proactive("morning-greeting")
    print("night kinds:", r1.kind, r2.kind, "morning claim:", morning)
    # Lead decision: proactive alerts in quiet hours are held, not sent, and use no slot.
    assert r1.held and r2.held and not r1.delivered and not r2.delivered and not r1.capped
    assert morning and hub.proactive_left() == 1
    assert client.get("/alerts", headers=AUTH).json()["alerts"] == []


def test_a_bark_channel_that_raises_still_queues_the_app_copy(tmp_path):
    client, ctx, clock, _ = make(tmp_path, env=BARK)

    async def boom(alert_id, alert):
        raise RuntimeError("bug")
    ctx.state["alerts"].channels["bark"].send = boom
    result = asyncio.run(ctx.state["alerts"].deliver(Alert(kind="call", title="t", body="b")))
    assert result.delivered and result.channels == {"app": "queued", "bark": "error"}
    assert len(client.get("/alerts", headers=AUTH).json()["alerts"]) == 1


def test_bark_is_told_not_to_archive(tmp_path):
    bark = SlowBark(delay=0)
    seen = []

    async def handler(request):
        seen.append(json.loads(request.content))
        return httpx.Response(200, json={"code": 200})
    _, ctx, _, _ = make(tmp_path, env=BARK)
    ctx.state["alerts_transport"] = httpx.MockTransport(handler)
    asyncio.run(ctx.state["alerts"].deliver(Alert(kind="notify", title="t", body="b")))
    assert seen[0]["isArchive"] == "0"


def test_a_late_night_call_keeps_the_calls_expiry(tmp_path):
    from bridge.alerts import parse_time
    client, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 2, 2, 0, tzinfo=NY))
    asyncio.run(ctx.state["alerts"].deliver(Alert(kind="call", title="Approval", body="pay?")))
    a = client.get("/alerts", headers=AUTH).json()["alerts"][0]
    assert a["kind"] == "notify" and a["requested_kind"] == "call"
    assert parse_time(a["expires_at"]) - parse_time(a["created_at"]) == timedelta(minutes=30)


def test_dst_fall_back_runs_a_repeated_every_minute_task_once_per_wall_minute(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    client.post("/scheduled-tasks", json={"cron": "15 1 * * *", "prompt": "a"}, headers=AUTH)
    sched = ctx.state["scheduler"]
    ran = []
    minute = datetime(2026, 11, 1, 5, 0, tzinfo=UTC)  # 01:00 EDT, then the hour repeats at 06:00 UTC (01:00 EST)
    while minute <= datetime(2026, 11, 1, 7, 0, tzinfo=UTC):
        clock.at = minute
        ran += asyncio.run(sched.tick(minute))
        minute += timedelta(minutes=1)
    assert len(ran) == 1


def test_vixie_day_rule_and_bidi_characters():
    from bridge.scheduler import Cron, clean_prompt
    from datetime import date
    every_other_day_on_mondays = Cron.parse("0 9 */2 * 1")  # "*/2" counts as unrestricted: Mondays only matter...
    assert every_other_day_on_mondays.day_matches(date(2026, 12, 7))  # Monday, day 7 (in */2)
    assert not every_other_day_on_mondays.day_matches(date(2026, 12, 8))  # Tuesday, day 8: not (AND, not OR)
    assert not every_other_day_on_mondays.day_matches(date(2026, 12, 14))  # Monday, day 14: not in */2 (1,3,...)
    assert clean_prompt("pay‮evil​") == "payevil"
