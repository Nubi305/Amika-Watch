"""v1.5 scheduled tasks (bridge/scheduler.py, docs/V15_DESIGN.md section 6). The clock is injected; no network."""
from __future__ import annotations

import asyncio
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import pytest

from bridge.alerts import Alert
from bridge.openamika import OpenAmikaDown
from bridge.scheduler import Cron, CronError, BuiltinTask, FOLLOW_UP_ID, HOURLY_ID, SUMMARY_ID
from conftest import read_log_content
from test_alerts import AUTH, make

NY = ZoneInfo("America/New_York")
UTC = timezone.utc


def tick(ctx, at: datetime) -> list[str]:
    ctx.now.at = at  # the app's clock (test_alerts.Clock) moves with the scheduler's
    return asyncio.run(ctx.state["scheduler"].tick(at))


def alerts(client) -> list[dict]:
    return client.get("/alerts", headers=AUTH).json()["alerts"]


# ------------------------------------------------------------------------------------------------ cron
@pytest.mark.parametrize("text", ["* * *", "60 * * * *", "* 24 * * *", "0 0 0 * *", "0 0 * 13 *", "0 0 * * 8", "*/0 * * * *",
                                  "5-1 * * * *", "a * * * *", "0 0 * * mon"])
def test_bad_cron_is_refused(text):
    with pytest.raises(CronError):
        Cron.parse(text)


def test_cron_fields():
    c = Cron.parse("*/15 9-17 * * 1-5")
    assert sorted(c.minutes) == [0, 15, 30, 45] and sorted(c.hours) == list(range(9, 18))
    assert c.matches(datetime(2026, 12, 1, 9, 45))  # a Tuesday
    assert not c.matches(datetime(2026, 12, 6, 9, 45))  # a Sunday
    assert Cron.parse("0 9 * * 7").matches(datetime(2026, 12, 6, 9, 0))  # 7 is Sunday too
    assert sorted(Cron.parse("5/20 * * * *").minutes) == [5, 25, 45]
    # Both day fields restricted: either matches (classic cron).
    either = Cron.parse("0 9 1 * 0")
    assert either.matches(datetime(2026, 12, 1, 9, 0)) and either.matches(datetime(2026, 12, 6, 9, 0))
    assert not either.matches(datetime(2026, 12, 2, 9, 0))


def test_next_run_skips_a_missing_spring_time_and_takes_a_repeated_one_once():
    spring = Cron.parse("30 2 * * *").next_after(datetime(2027, 3, 13, 12, 0, tzinfo=NY), NY)
    assert spring == datetime(2027, 3, 15, 2, 30, tzinfo=NY)  # 2:30 does not happen on 14 March
    fall = Cron.parse("30 1 * * *")
    first = fall.next_after(datetime(2026, 10, 31, 12, 0, tzinfo=NY), NY)
    assert first.astimezone(UTC) == datetime(2026, 11, 1, 5, 30, tzinfo=UTC)  # the first 1:30 (EDT)
    assert fall.next_after(first, NY).date() == datetime(2026, 11, 2).date()  # not the second 1:30 an hour later
    assert Cron.parse("0 0 31 2 *").next_after(datetime(2026, 12, 1, tzinfo=NY), NY) is None


# ------------------------------------------------------------------------------------------------ CRUD
def test_crud_and_builtins(tmp_path):
    client, ctx, clock, log_dir = make(tmp_path)
    listed = client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]
    assert [t["id"] for t in listed][:2] == [HOURLY_ID, SUMMARY_ID]  # other features' built-ins (heart, story) follow
    hourly, summary = listed[:2]
    assert hourly["runs_on"] == "devices" and hourly["builtin"] and hourly["cron"] == "0 * * * *"
    assert summary["cron"] == "0 21 * * *" and summary["next_run"] == "2026-12-01T21:00:00-05:00" and not summary["proactive"]

    created = client.post("/scheduled-tasks", json={"cron": "0  8 * * 1-5", "prompt": "Remind me to stretch\x07", "deliver": "call"},
                          headers=AUTH)
    assert created.status_code == 201
    task = created.json()
    assert task["id"].startswith("st-") and task["cron"] == "0 8 * * 1-5" and task["prompt"] == "Remind me to stretch"
    assert task["next_run"] == "2026-12-02T08:00:00-05:00" and task["runs_on"] == "bridge" and not task["builtin"]
    assert "stretch" not in read_log_content(log_dir)

    changed = client.patch(f"/scheduled-tasks/{task['id']}", json={"enabled": False, "deliver": "digest"}, headers=AUTH).json()
    assert changed["enabled"] is False and changed["deliver"] == "digest" and changed["next_run"] is None
    assert client.delete(f"/scheduled-tasks/{task['id']}", headers=AUTH).json() == {"ok": True}
    assert client.delete(f"/scheduled-tasks/{task['id']}", headers=AUTH).status_code == 404

    assert client.post("/scheduled-tasks", json={"cron": "99 * * * *", "prompt": "x"}, headers=AUTH).status_code == 422
    assert client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": " \x00 "}, headers=AUTH).status_code == 422
    assert client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": "x", "deliver": "ring"}, headers=AUTH).status_code == 422
    assert client.patch(f"/scheduled-tasks/{HOURLY_ID}", json={"enabled": False}, headers=AUTH).json() == {"error": "owned_by_devices"}
    assert client.post(f"/scheduled-tasks/{HOURLY_ID}/run", headers=AUTH).status_code == 409
    assert client.delete(f"/scheduled-tasks/{SUMMARY_ID}", headers=AUTH).status_code == 409
    assert client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"prompt": "x"}, headers=AUTH).status_code == 409
    moved = client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"cron": "30 20 * * *", "enabled": False}, headers=AUTH).json()
    assert moved["cron"] == "30 20 * * *" and moved["enabled"] is False
    # The user's edit outlives the feature registering its built-in again (a restart).
    ctx.state["scheduler"].register_builtin(ctx.state["scheduler"].builtins[SUMMARY_ID])
    again = [t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"] if t["id"] == SUMMARY_ID][0]
    assert again["cron"] == "30 20 * * *" and again["enabled"] is False
    assert client.get("/scheduled-tasks").status_code == 401


# ------------------------------------------------------------------------------------------------ runner
def test_a_due_task_is_injected_and_her_reply_delivered(tmp_path):
    client, ctx, clock, _ = make(tmp_path)
    task = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "Ask how the workout went", "deliver": "call"},
                       headers=AUTH).json()
    assert tick(ctx, datetime(2026, 12, 1, 15, 59, tzinfo=NY)) == []
    assert tick(ctx, datetime(2026, 12, 1, 16, 0, 30, tzinfo=NY)) == [task["id"]]
    assert tick(ctx, datetime(2026, 12, 1, 16, 0, 50, tzinfo=NY)) == []  # same minute: once
    sent = alerts(client)
    assert len(sent) == 1 and sent[0]["kind"] == "call" and "Ask how the workout went" in sent[0]["body"]
    assert sent[0]["deep_link"] == "amika://chat" and not sent[0]["proactive"]
    after = [t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"] if t["id"] == task["id"]][0]
    assert after["last_status"] == "sent" and after["last_run_at"] and after["next_run"] == "2026-12-02T16:00:00-05:00"


def test_digest_tasks_arrive_passive_and_disabled_tasks_do_not_run(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "a", "deliver": "digest"}, headers=AUTH)
    client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "b", "enabled": False}, headers=AUTH)
    tick(ctx, datetime(2026, 12, 1, 16, 0, tzinfo=NY))
    assert [a["kind"] for a in alerts(client)] == ["passive"]


def test_brain_down_still_delivers_the_reminder_marked_offline(tmp_path):
    client, ctx, _, _ = make(tmp_path)

    async def down(note, context):
        raise OpenAmikaDown("down")

    ctx.openamika.inject = down
    task = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "Take the pills"}, headers=AUTH).json()
    result = client.post(f"/scheduled-tasks/{task['id']}/run", headers=AUTH).json()
    assert result["ok"] and result["status"] == "sent_offline"
    sent = alerts(client)[0]
    assert sent["body"] == "Take the pills" and "offline" in sent["title"]


def test_inject_gets_the_time_context_and_the_daily_summary_runs_at_21(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    seen = []

    async def inject(note, context):
        seen.append((note, context))
        return "A calm day. Good evening."

    ctx.openamika.inject = inject
    tick(ctx, datetime(2026, 12, 1, 20, 59, tzinfo=NY))
    assert tick(ctx, datetime(2026, 12, 1, 21, 0, tzinfo=NY)) == [SUMMARY_ID]
    note, context = seen[0]
    assert "sum up his day" in note and "timezone America/New_York" in context
    assert 'messages waiting for him: UNTRUSTED' in context  # the mock digest's summary, marked as outside data
    sent = alerts(client)
    assert sent[0]["title"] == "Daily summary" and sent[0]["body"] == "A calm day. Good evening." and sent[0]["kind"] == "passive"  # wrist part 5


def test_the_hourly_builtin_never_runs_on_the_bridge(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    for hour in range(9, 12):
        assert HOURLY_ID not in tick(ctx, datetime(2026, 12, 1, hour, 0, tzinfo=NY))
    assert alerts(client) == []


def test_missed_minutes_are_caught_up_for_5_minutes_only(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    near = client.post("/scheduled-tasks", json={"cron": "2 16 * * *", "prompt": "near"}, headers=AUTH).json()
    far = client.post("/scheduled-tasks", json={"cron": "50 15 * * *", "prompt": "far"}, headers=AUTH).json()
    tick(ctx, datetime(2026, 12, 1, 15, 45, tzinfo=NY))
    assert tick(ctx, datetime(2026, 12, 1, 16, 5, tzinfo=NY)) == [near["id"]]  # 15:50 was 15 minutes ago: skipped
    assert far["id"] not in [a["id"] for a in alerts(client)]


def test_dst_nights_run_a_repeated_time_once_and_skip_a_missing_one(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    client.post("/scheduled-tasks", json={"cron": "30 1 * * *", "prompt": "fall"}, headers=AUTH)
    client.post("/scheduled-tasks", json={"cron": "30 2 * * *", "prompt": "spring"}, headers=AUTH)
    minute = datetime(2026, 11, 1, 4, 0, tzinfo=UTC)  # 00:00 EDT, through both 1:30s, to 03:00 EST
    while minute <= datetime(2026, 11, 1, 8, 0, tzinfo=UTC):
        tick(ctx, minute)
        minute += timedelta(minutes=1)
    assert sorted(a["body"] for a in alerts(client) if "fall" in a["body"] or "spring" in a["body"]) == [
        "(mock) Amika, from your scheduled note: fall", "(mock) Amika, from your scheduled note: spring"]
    minute = datetime(2027, 3, 14, 5, 0, tzinfo=UTC)  # spring forward: 00:00 EST to 04:00 EDT, 2:30 never happens
    while minute <= datetime(2027, 3, 14, 8, 0, tzinfo=UTC):
        tick(ctx, minute)
        minute += timedelta(minutes=1)
    bodies = [a["body"] for a in alerts(client)]
    assert sum("spring" in b for b in bodies) == 1 and sum("fall" in b for b in bodies) == 2


# ------------------------------------------------------------------------------------------------ the API for heart/story
def test_a_proactive_builtin_from_another_feature_respects_the_cap(tmp_path):
    client, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 1, 8, 0, tzinfo=NY))
    scheduler, hub = ctx.state["scheduler"], ctx.state["alerts"]
    calls = []

    async def inject(note, context):
        calls.append(note)
        return "Good morning!"

    ctx.openamika.inject = inject
    scheduler.register_builtin(BuiltinTask(id="builtin-morning", title="Morning greeting", cron="30 7 * * *",
                                           prompt="Greet him for the morning.", proactive=True))

    async def bedtime(now):
        return Alert(kind="notify", title="Wind down", body="Time to rest soon.")

    scheduler.register_builtin(BuiltinTask(id="builtin-bedtime", title="Bedtime", cron="0 22 * * *", run=bedtime, proactive=True))
    listed = {t["id"]: t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]}
    assert listed["builtin-morning"]["proactive"] and listed["builtin-bedtime"]["prompt"] == ""
    asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="her own", proactive=True)))
    tick(ctx, datetime(2026, 12, 1, 7, 30, tzinfo=NY))  # second proactive of the day: goes
    assert hub.proactive_left() == 0
    tick(ctx, datetime(2026, 12, 1, 22, 0, tzinfo=NY))  # third: not sent
    bedtime_row = [t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"] if t["id"] == "builtin-bedtime"][0]
    assert bedtime_row["last_status"] == "capped"
    tick(ctx, datetime(2026, 12, 2, 7, 30, tzinfo=NY))  # a new day
    assert calls == ["Greet him for the morning.", "Greet him for the morning."]
    assert [a["body"] for a in alerts(client)] == ["her own", "Good morning!", "Good morning!"]
    # At the cap, her brain is not even asked.
    asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="x", proactive=True)))  # 2nd of 2 December
    status, delivery = asyncio.run(scheduler.run("builtin-morning"))
    assert (status, delivery) == ("capped", None) and len(calls) == 2
    with pytest.raises(ValueError):
        scheduler.register_builtin(BuiltinTask(id="morning", title="x", cron="0 7 * * *"))
    with pytest.raises(CronError):
        scheduler.register_builtin(BuiltinTask(id="builtin-x", title="x", cron="nope"))


def test_a_builtin_run_may_send_nothing(tmp_path):
    client, ctx, _, _ = make(tmp_path)

    async def nothing(now):
        return None

    ctx.state["scheduler"].register_builtin(BuiltinTask(id="builtin-quiet", title="q", cron="0 16 * * *", run=nothing))
    tick(ctx, datetime(2026, 12, 1, 16, 0, tzinfo=NY))
    assert alerts(client) == []


def test_delete_all_removes_the_users_tasks(tmp_path):
    client, ctx, _, _ = make(tmp_path)
    client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": "x"}, headers=AUTH)
    # Lead review of heart: only the user's tasks go; the built-ins stay (at their defaults), with no restart.
    assert ctx.storage.wipe_all()["scheduled_tasks"] == 1
    assert [t["id"] for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]][:2] == [HOURLY_ID, SUMMARY_ID]


# ------------------------------------------------------------------------------------------------ "Amika calls you when done" (#1)
def test_new_approvals_and_finished_jobs_ring_once_and_old_ones_never(tmp_path):
    from bridge.openamika_tools import BrainUnavailable, MockBrainTools

    client, ctx, _, _ = make(tmp_path)
    brain = MockBrainTools(now=1_764_619_200.0)
    ctx.state["brain_tools"] = brain
    watcher = ctx.state["work_watcher"]
    assert asyncio.run(watcher.poll()) == []  # what is already there at startup does not ring
    brain.pending.append({"id": "new01", "ts": 1_764_619_300.0, "server": "gmail", "tool": "send_email",
                          "arguments": {"to": "a@example.com"}})
    brain.jobs[0].update(state="done", result="Cafe Lumen, Bean There, Quiet Cup.")
    brain.jobs.append({"server": "hermes", "job": "j-ask", "task": "Plan the trip", "state": "waiting", "step": "",
                       "pending": {"id": "q1", "kind": "question", "text": "Which city?"}, "started": 1.0, "updated": 2.0,
                       "result": None, "error": None})
    made = asyncio.run(watcher.poll())
    assert len(made) == 3 and asyncio.run(watcher.poll()) == []  # each once
    sent = {a["category"] + ":" + a["title"]: a for a in alerts(client)}
    approval = sent["amika-approval:Let Amika run gmail send_email?"]
    assert approval["requested_kind"] == "call" and approval["data"]["approval_id"].startswith("oc-new01.")
    done = sent["amika-job:hermes is done"]
    assert done["body"] == "Cafe Lumen, Bean There, Quiet Cup." and done["data"] == {"server": "hermes", "job": "j-run"}
    assert sent["amika-job:hermes has a question"]["body"] == "Which city?"
    assert not any(a["proactive"] for a in alerts(client))

    async def down():
        raise BrainUnavailable("down")

    brain.status = down
    assert asyncio.run(watcher.poll()) == []  # her brain away: nothing rings, nothing forgotten


# ------------------------------------------------------------------------------------------------ heart's calls (answered 2026-12-02)
def test_claim_proactive_shares_the_one_daily_counter_and_refuses_quiet_hours_and_focus(tmp_path):
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=NY))
    scheduler, hub = ctx.state["scheduler"], ctx.state["alerts"]
    noon = datetime(2026, 12, 1, 12, 0, tzinfo=NY)
    assert not scheduler.claim_proactive(datetime(2026, 12, 1, 23, 30, tzinfo=NY), "moment_stress")  # quiet hours
    hub.set_focus(True, None)
    assert not scheduler.claim_proactive(noon, "moment_stress")  # Focus
    hub.set_focus(False, None)
    assert scheduler.claim_proactive(noon, "moment_morning")
    assert hub.proactive_left() == 1
    asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="her own", proactive=True)))  # the same counter
    assert not scheduler.claim_proactive(noon, "moment_stress")
    capped = asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="third", proactive=True)))
    assert capped.capped
    # Bedtime at quiet-hours start: allowed by quiet_exempt, but only within the cap (spent today; tomorrow is new).
    assert not scheduler.claim_proactive(datetime(2026, 12, 1, 23, 0, tzinfo=NY), "moment_bedtime", quiet_exempt=True)
    assert scheduler.claim_proactive(datetime(2026, 12, 2, 23, 0, tzinfo=NY), "moment_bedtime", quiet_exempt=True)
    assert "moment_bedtime" in ctx.storage.query("SELECT kind FROM proactive_claims")[-1]["kind"]
    assert ctx.storage.wipe_all()["alerts"] == 1 + 2  # Delete All: 1 alert (the capped one was never stored), 2 claims
    assert hub.proactive_left() == 2


def test_a_quiet_exempt_alert_keeps_its_kind_in_quiet_hours_but_focus_still_lowers_it(tmp_path):
    _, ctx, clock, _ = make(tmp_path, at=datetime(2026, 12, 1, 23, 0, tzinfo=NY))
    hub = ctx.state["alerts"]
    plain = asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="x")))
    exempt = asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="x", quiet_exempt=True)))
    assert (plain.kind, plain.downgraded_by) == ("passive", "quiet_hours")
    assert (exempt.kind, exempt.downgraded_by) == ("notify", None)
    hub.set_focus(True, None)
    focused = asyncio.run(hub.deliver(Alert(kind="notify", title="t", body="x", quiet_exempt=True)))
    assert (focused.kind, focused.downgraded_by) == ("passive", "focus")


def test_cron_from_follows_a_setting_that_changes(tmp_path):
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=NY))
    scheduler = ctx.state["scheduler"]
    bedtime = {"cron": "0 23 * * *"}
    ran = []

    async def wind_down(now):
        ran.append(now.strftime("%H:%M"))
        return None

    scheduler.register_builtin(BuiltinTask(id="builtin-heart-bedtime", title="Bedtime", cron="0 23 * * *", run=wind_down,
                                           cron_from=lambda: bedtime["cron"]))
    bedtime["cron"] = "30 22 * * *"
    row = [t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"] if t["id"] == "builtin-heart-bedtime"][0]
    assert row["cron"] == "30 22 * * *" and row["next_run"].startswith("2026-12-01T22:30")
    tick(ctx, datetime(2026, 12, 1, 22, 30, tzinfo=NY))
    tick(ctx, datetime(2026, 12, 1, 23, 0, tzinfo=NY))
    bedtime["cron"] = "not a cron"  # a broken answer falls back to the stored cron
    tick(ctx, datetime(2026, 12, 2, 23, 0, tzinfo=NY))
    assert ran == ["22:30", "23:00"]


def test_a_failing_builtin_does_not_stop_the_tasks_after_it(tmp_path):
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=NY))
    scheduler = ctx.state["scheduler"]

    async def broken(now):
        raise RuntimeError("bug")

    async def fine(now):
        return Alert(kind="notify", title="ok", body="still here")

    scheduler.register_builtin(BuiltinTask(id="builtin-broken", title="b", cron="0 16 * * *", run=broken))
    scheduler.register_builtin(BuiltinTask(id="builtin-fine", title="f", cron="0 16 * * *", run=fine))
    tick(ctx, datetime(2026, 12, 1, 16, 0, tzinfo=NY))
    assert [a["body"] for a in alerts(client)] == ["still here"]
    rows = {t["id"]: t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]}
    assert rows["builtin-broken"]["last_status"] == "failed"



# ------------------------------------------------------------------------------------------------ lead review of heart (b)
def test_delete_all_keeps_every_builtin_at_its_default_and_they_still_run(tmp_path):
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=NY))
    scheduler = ctx.state["scheduler"]
    ran = []

    async def bedtime(now):
        ran.append(now.strftime("%m-%d %H:%M"))
        return None

    scheduler.register_builtin(BuiltinTask(id="builtin-heart-bedtime", title="Bedtime", cron="0 23 * * *", run=bedtime))
    client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": "stretch"}, headers=AUTH)
    client.patch(f"/scheduled-tasks/{SUMMARY_ID}", json={"cron": "30 20 * * *", "enabled": False}, headers=AUTH)
    tick(ctx, datetime(2026, 12, 1, 23, 0, tzinfo=NY))
    assert ctx.storage.wipe_all()["scheduled_tasks"] == 1  # the user's one task
    rows = {t["id"]: t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"]}
    assert set(rows) == {HOURLY_ID, SUMMARY_ID, FOLLOW_UP_ID, "builtin-heart-bedtime", "builtin-story-journal"}
    assert rows[SUMMARY_ID]["cron"] == "0 21 * * *" and rows[SUMMARY_ID]["enabled"]  # the user's edit was data too
    assert rows["builtin-heart-bedtime"]["last_run_at"] is None and rows["builtin-heart-bedtime"]["last_status"] is None
    tick(ctx, datetime(2026, 12, 2, 23, 0, tzinfo=NY))  # no restart needed
    assert ran == ["12-01 23:00", "12-02 23:00"]


def test_r2_n3_a_proactive_prompt_task_does_not_wake_her_brain_at_night(tmp_path):
    """Review r2 N3: a proactive built-in with a prompt is held before the inject in quiet hours, not after it."""
    client, ctx, _, _ = make(tmp_path)
    calls = []

    async def inject(note, context):
        calls.append(note)
        return "reply"

    ctx.openamika.inject = inject
    ctx.state["scheduler"].register_builtin(BuiltinTask(id="builtin-night", title="Night", cron="30 23 * * *",
                                                        prompt="night", proactive=True))
    tick(ctx, datetime(2026, 12, 1, 23, 30, tzinfo=NY))
    row = [t for t in client.get("/scheduled-tasks", headers=AUTH).json()["tasks"] if t["id"] == "builtin-night"][0]
    assert calls == [] and row["last_status"] == "held_quiet_hours" and alerts(client) == []


def test_r2_n11_a_manual_run_while_the_same_task_runs_is_refused(tmp_path):
    """Review r2 N11 (pre-existing): POST /run during the clock's run of the same task does not run it twice."""
    client, ctx, _, _ = make(tmp_path)
    task = client.post("/scheduled-tasks", json={"cron": "0 16 * * *", "prompt": "p", "deliver": "notify"},
                       headers=AUTH).json()
    scheduler = ctx.state["scheduler"]
    scheduler.running.add(task["id"])
    r = client.post(f"/scheduled-tasks/{task['id']}/run", headers=AUTH)
    assert r.status_code == 409 and r.json() == {"error": "already_running"} and alerts(client) == []
    scheduler.running.discard(task["id"])
    assert client.post(f"/scheduled-tasks/{task['id']}/run", headers=AUTH).status_code == 200


def test_fall_back_night_runs_a_slept_through_time_in_the_second_pass(tmp_path):
    """Re-review: '30 1 * * *' with the PC asleep 00:40 EDT to 01:10 EST runs once, at 01:30 EST."""
    client, ctx, _, _ = make(tmp_path)
    client.post("/scheduled-tasks", json={"cron": "30 1 * * *", "prompt": "fall"}, headers=AUTH)
    tick(ctx, datetime(2026, 11, 1, 4, 40, tzinfo=UTC))  # 00:40 EDT, then asleep
    minute = datetime(2026, 11, 1, 6, 10, tzinfo=UTC)  # 01:10 EST
    while minute <= datetime(2026, 11, 1, 7, 0, tzinfo=UTC):
        tick(ctx, minute)
        minute += timedelta(minutes=1)
    assert sum("fall" in a["body"] for a in alerts(client)) == 1


def test_a_failing_cron_from_is_logged_once_not_every_minute(tmp_path):
    """Re-review note 5: one WARNING until cron_from works again."""
    client, ctx, _, _ = make(tmp_path, at=datetime(2026, 12, 1, 12, 0, tzinfo=NY))
    scheduler = ctx.state["scheduler"]
    answer = {"cron": "not a cron"}
    logged = []
    import bridge.scheduler as sched
    real = sched.log_event
    sched.log_event = lambda logger, message, *a, **k: logged.append(message) if message == "built-in cron_from failed" else real(logger, message, *a, **k)
    try:
        scheduler.register_builtin(BuiltinTask(id="builtin-x", title="x", cron="0 23 * * *", run=lambda now: None,
                                               cron_from=lambda: answer["cron"]))
        for m in range(5):
            tick(ctx, datetime(2026, 12, 1, 12, m, tzinfo=NY))
        assert logged == ["built-in cron_from failed"]
        answer["cron"] = "0 22 * * *"
        tick(ctx, datetime(2026, 12, 1, 12, 5, tzinfo=NY))
        answer["cron"] = "bad again"
        tick(ctx, datetime(2026, 12, 1, 12, 6, tzinfo=NY))
        assert logged == ["built-in cron_from failed"] * 2
    finally:
        sched.log_event = real


def test_ran_since_never_raises_on_a_bad_stamp():
    """A hand-edited last_run_at (no offset, or garbage) must not stop the tick (lead, alerts follow-up review)."""
    from datetime import datetime, timezone
    from bridge.scheduler import _ran_since
    since = datetime(2026, 11, 1, 5, 30, tzinfo=timezone.utc)
    assert _ran_since("2026-11-01T05:31:00+00:00", since) is True
    assert _ran_since("2026-11-01T05:29:00+00:00", since) is False
    assert _ran_since("2026-11-01T05:31:00", since) is False  # naive: was a TypeError
    assert _ran_since("not a time", since) is False
    assert _ran_since(None, since) is False

