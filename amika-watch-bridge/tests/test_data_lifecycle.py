"""Delete All (DELETE /data), OpenAmika's memory wipe, the daily 03:00 purge and the backup reminder (spec 20.2, 21.2)."""
import asyncio
import dataclasses
import json
import os
import time as systime
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import httpx
import pytest
from fastapi.testclient import TestClient

from bridge.data_lifecycle import DailyPurge, backup_age_days, check_backups, next_run
from bridge.openamika_wipe import OpenAmikaWiper, WipeResult
from bridge.storage import StoreSpec
from conftest import NOW, read_log

NY = ZoneInfo("America/New_York")
MINE = ("avatar_state", "bridge_settings", "feedback", "health_context")  # other features add their own stores
GATEWAY = "http://127.0.0.1:53000"
BRAIN = "http://127.0.0.1:5202"


def put_everything(client, auth):
    client.post("/settings", json={"health_context_enabled": True}, headers=auth)
    client.post("/health-context", json={"heart_rate": 80}, headers=auth)
    client.post("/feedback", json={"said": "a", "should_say": "b"}, headers=auth)
    client.post("/feedback", json={"said": "c"}, headers=auth)
    client.post("/talk", json={"session_id": "s", "text": "hi", "context": {"time": "t"}}, headers=auth)


# --- DELETE /data ----------------------------------------------------------------------------------------------------

def test_delete_needs_the_key_and_the_typed_word(client, auth):
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}).status_code == 401
    for body in (None, {}, {"confirm": "delete"}, {"confirm": "YES"}):
        r = client.request("DELETE", "/data", json=body, headers=auth)
        assert r.status_code == 400, body
        assert r.json()["deleted"] is False and r.json()["error"] == "confirmation_required"
        assert r.json()["openamika_memory"] == "not_attempted"


def test_a_refused_confirmation_deletes_nothing(client, auth):
    put_everything(client, auth)
    client.request("DELETE", "/data", json={"confirm": "nope"}, headers=auth)
    assert client.app.state.ctx.storage.count_all()["feedback"] == 2


def test_delete_all_empties_every_store_and_returns_counts_only(client, auth, log_dir):
    put_everything(client, auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200
    body = r.json()
    assert {k: body["counts"][k] for k in MINE} == {"avatar_state": 1, "bridge_settings": 1, "feedback": 2, "health_context": 1}
    assert (body["deleted"], body["openamika_memory"], body["openamika_backup_id"], body["error"]) == (True, "skipped_mock", None, "")
    ctx = client.app.state.ctx
    assert all(n in (0, None) for n in ctx.storage.count_all().values())
    assert ctx.state["health_opt_in"] is False and "avatar" not in ctx.state
    entry = next(json.loads(line) for line in read_log(log_dir).splitlines() if '"delete_all"' in line)
    assert entry["count"] >= 5 and entry["store_counts"]["feedback"] == 2 and entry["openamika"] == "skipped_mock"


def test_a_store_that_fails_to_wipe_is_reported_and_the_rest_still_go(live, auth, log_dir):
    client, wiper = live(WipeResult("wiped", "b"))
    client.post("/feedback", json={"said": "x"}, headers=auth)

    def broken(conn):
        raise RuntimeError("locked")

    client.app.state.ctx.storage.register(StoreSpec("aaa_broken", "", purge=lambda conn, now: 0, wipe=broken))
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 500
    assert r.json()["deleted"] is False and r.json()["error"] == "store_wipe_failed"
    assert r.json()["counts"]["feedback"] == 1 and "aaa_broken" not in r.json()["counts"]
    assert wiper.calls == [False]  # OpenAmika's memory is still wiped
    assert '"stores": ["aaa_broken"]' in read_log(log_dir)


def test_delete_all_reaches_a_store_added_by_another_feature(client, auth):
    storage = client.app.state.ctx.storage
    storage.register(StoreSpec("added_later", "CREATE TABLE IF NOT EXISTS added_later (id INTEGER PRIMARY KEY, at TEXT)",
                               purge=lambda conn, now: 0, wipe=lambda conn: conn.execute("DELETE FROM added_later").rowcount))
    storage.execute("INSERT INTO added_later (at) VALUES ('x')")
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).json()["counts"]["added_later"] == 1


def test_delete_all_empties_the_chat_history_and_message_triage_stores(client, auth):
    """The real M4 and M5 stores, in the full app: chat lines, a muted sender, a snooze and a Done mark."""
    client.post("/talk", json={"session_id": "s", "text": "hi", "context": {"time": "t"}}, headers=auth)
    client.post("/digest/mute", json={"sender_email": "mike@example.org"}, headers=auth)
    client.post("/digest/snooze", json={"thread_id": "mock-g-1", "source": "gmail"}, headers=auth)
    client.post("/digest/done", json={"thread_id": "mock-o-2", "source": "outlook"}, headers=auth)
    assert client.get("/chat/history", headers=auth).json()["turns"]
    assert client.get("/digest/sources", headers=auth).json()["muted_senders"] == ["mike@example.org"]
    counts = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).json()["counts"]
    assert counts["chat_history"] == 2 and counts["muted_senders"] == 1 and counts["digest_marks"] == 2
    assert client.get("/chat/history", headers=auth).json()["turns"] == []
    assert client.get("/digest/sources", headers=auth).json()["muted_senders"] == []


def disk_bytes(db):
    """Every file SQLite keeps for `db` (the database, its WAL and the WAL index), as raw bytes."""
    return {f.name: f.read_bytes() for f in db.parent.iterdir() if f.name.startswith(db.name)}


def test_delete_all_leaves_no_deleted_text_in_the_files_on_disk(make_client, auth, tmp_path):
    # bridge.db runs in WAL mode: a DELETE alone leaves the old rows in bridge.db-wal until a checkpoint (threat 6).
    from bridge.storage import Storage

    db = tmp_path / "data" / "bridge.db"
    client = make_client(storage=Storage(db))
    for i in range(3):
        assert client.post("/feedback", json={"said": f"QQWIPEDSAID{i}", "should_say": f"QQWIPEDSHOULD{i}"},
                           headers=auth).status_code == 200
    assert any(b"QQWIPEDSAID0" in data for data in disk_bytes(db).values())  # the probe sees text that is there
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["counts"]["feedback"] == 3
    files = disk_bytes(db)
    assert "bridge.db" in files
    leftovers = {name for name, data in files.items() if b"QQWIPED" in data}
    assert leftovers == set(), leftovers
    assert len(files.get("bridge.db-wal", b"")) == 0  # truncated, not just marked reusable


async def no_sleep(_seconds):
    return None


def test_a_reader_that_blocks_the_wal_truncation_is_logged_and_the_next_purge_finishes_it(make_client, auth, tmp_path,
                                                                                            log_dir):
    # e.g. backup.sh copying bridge.db at that moment: its read snapshot keeps the WAL from being truncated.
    import sqlite3

    from bridge.storage import Storage

    db = tmp_path / "bridge.db"
    storage = Storage(db)
    storage.execute("PRAGMA busy_timeout = 50")  # the default 5 s wait, shortened for the test
    client = make_client(storage=storage)
    client.post("/feedback", json={"said": "QQHELDSAID"}, headers=auth)
    reader = sqlite3.connect(db)
    reader.execute("BEGIN")
    reader.execute("SELECT COUNT(*) FROM feedback").fetchall()
    client.app.state.ctx.state["wal_retry_sleep"] = no_sleep
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    # RT-09 (docs/SECURITY.md): not "deleted" while the text is still in the WAL; the Bridge finishes it.
    assert (r.status_code, r.json()["deleted"], r.json()["error"]) == (202, False, "finishing") and storage.wal_left is True
    assert '"event": "wal_checkpoint", "error_kind": "wal_busy"' in read_log(log_dir)
    reader.close()
    DailyPurge(client.app.state.ctx).run_once()
    assert storage.wal_left is False
    assert {name for name, data in disk_bytes(db).items() if b"QQHELD" in data} == set()


def test_the_daily_purge_leaves_no_purged_text_in_the_files_on_disk(make_client, auth, tmp_path):
    from bridge.storage import Storage

    db = tmp_path / "bridge.db"
    client = make_client(storage=Storage(db))
    client.post("/feedback", json={"said": "QQPURGEDSAID"}, headers=auth)
    ctx = client.app.state.ctx
    ctx.now = lambda: NOW + timedelta(days=31)
    assert DailyPurge(ctx).run_once()["feedback"] == 1
    assert {name for name, data in disk_bytes(db).items() if b"QQPURGED" in data} == set()


class FakeWiper:
    def __init__(self, result):
        self.result, self.calls = result, []

    async def wipe(self, force=False):
        self.calls.append(force)
        return self.result


@pytest.fixture
def live(make_client, settings):
    def make(result):
        client = make_client(settings=dataclasses.replace(settings, openamika_mode="live"))
        wiper = FakeWiper(result)
        client.app.state.ctx.state["openamika_wiper"] = wiper
        return client, wiper
    return make


def test_live_mode_also_wipes_openamika_memory(live, auth, log_dir):
    client, wiper = live(WipeResult("wiped", "20261201-150000"))
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and wiper.calls == [False]
    assert r.json()["deleted"] is True and r.json()["openamika_memory"] == "wiped"
    assert r.json()["openamika_backup_id"] == "20261201-150000"
    assert '"openamika": "wiped"' in read_log(log_dir)


@pytest.mark.parametrize("status, code", [("busy", 409), ("unreachable", 503), ("refused", 502), ("unconfirmed", 502), ("failed", 502)])
def test_when_openamika_is_not_wiped_the_answer_says_so(live, auth, status, code):
    client, wiper = live(WipeResult(status))
    client.post("/feedback", json={"said": "x"}, headers=auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE", "force": True}, headers=auth)
    assert r.status_code == code and wiper.calls == [True]
    body = r.json()
    assert body["deleted"] is False and body["openamika_memory"] == status and body["error"] == f"openamika_{status}"
    assert body["counts"]["feedback"] == 1  # the Bridge's own data is gone anyway; a retry is safe


@pytest.mark.parametrize("force", ["yes", "true", 1, "1", "on"])
def test_a_malformed_force_is_refused_and_nothing_is_deleted(live, auth, force):
    # force stops OpenAmika mid-conversation: only a real JSON true may ask for it (strict, as /settings is).
    client, wiper = live(WipeResult("wiped", "b"))
    client.post("/feedback", json={"said": "x"}, headers=auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE", "force": force}, headers=auth)
    assert r.status_code == 422
    assert wiper.calls == [] and client.app.state.ctx.storage.count_all()["feedback"] == 1


def test_mock_mode_never_calls_openamika(client, auth):
    wiper = FakeWiper(WipeResult("wiped"))
    client.app.state.ctx.state["openamika_wiper"] = wiper
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert wiper.calls == []


# --- the OpenAmika wipe request (as launch.py --wipe-memory sends it) ------------------------------------------------

def run(coro):
    return asyncio.run(coro)


def recorder(responses):
    seen = []

    def handle(request: httpx.Request):
        seen.append(request)
        answer = responses[str(request.url)]
        if isinstance(answer, Exception):
            raise answer
        return answer

    return seen, httpx.MockTransport(handle)


def test_wipe_request_is_exactly_the_gateway_contract():
    seen, transport = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.Response(200, json={
        "ok": True, "backup_id": "b-1", "memory": {}, "usage": {}})})
    result = run(OpenAmikaWiper(GATEWAY, BRAIN, transport).wipe())
    assert result == WipeResult("wiped", "b-1")
    request = seen[0]
    assert request.method == "POST" and str(request.url) == f"{GATEWAY}/api/build_f/wipe"
    assert request.headers["origin"] == GATEWAY and request.headers["x-build-f-action"] == "wipe-memory"
    assert request.headers["content-type"] == "application/json"
    assert json.loads(request.content) == {"confirmation": "WIPE", "wait_s": 12}
    assert len(request.content) <= 1024  # the gateway refuses bigger bodies


def test_forced_wipe_sends_force_and_no_wait():
    seen, transport = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.Response(200, json={"ok": True, "backup_id": "b"})})
    run(OpenAmikaWiper(GATEWAY + "/", BRAIN, transport).wipe(force=True))
    assert json.loads(seen[0].content) == {"confirmation": "WIPE", "force": True}


@pytest.mark.parametrize("code, body, status", [
    (409, {"detail": {"code": "busy", "message": "Amika is busy"}}, "busy"),
    (400, {"detail": "Type WIPE to confirm the memory reset."}, "refused"),
    (403, {"detail": "Memory reset requires the same-origin app page."}, "refused"),
    (415, {"detail": "Memory reset requires JSON."}, "refused"),
    (503, {"detail": "Memory reset result is unconfirmed."}, "unconfirmed"),
    (500, {}, "failed"),
    (200, {"ok": True}, "unconfirmed"),  # no backup id: the gateway itself treats that as unconfirmed
    (200, {"ok": False, "backup_id": "b"}, "unconfirmed"),
])
def test_gateway_answers_map_to_statuses(code, body, status):
    _, transport = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.Response(code, json=body)})
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, transport).wipe()).status == status


def test_gateway_down_falls_back_to_the_brain_without_an_origin():
    seen, transport = recorder({
        f"{GATEWAY}/api/build_f/wipe": httpx.ConnectError("refused"),
        f"{BRAIN}/api/build_f/wipe": httpx.Response(200, json={"ok": True, "backup_id": "b-2"}),
    })
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, transport).wipe()) == WipeResult("wiped", "b-2")
    brain_request = seen[1]
    assert "origin" not in brain_request.headers  # the brain refuses any Origin header
    assert brain_request.headers["x-build-f-action"] == "wipe-memory"


def test_nothing_running_is_unreachable_and_a_lost_answer_is_unconfirmed():
    _, down = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.ConnectError("x"), f"{BRAIN}/api/build_f/wipe": httpx.ConnectError("x")})
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, down).wipe()).status == "unreachable"
    _, slow = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.ReadTimeout("x")})
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, slow).wipe()).status == "unconfirmed"
    _, brain_slow = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.ConnectError("x"), f"{BRAIN}/api/build_f/wipe": httpx.ReadTimeout("x")})
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, brain_slow).wipe()).status == "unconfirmed"
    _, garbage = recorder({f"{GATEWAY}/api/build_f/wipe": httpx.Response(200, content=b"<html>")})
    assert run(OpenAmikaWiper(GATEWAY, BRAIN, garbage).wipe()).status == "unconfirmed"


# --- the 03:00 schedule ----------------------------------------------------------------------------------------------

def local(*args):
    return datetime(*args, tzinfo=NY)


def test_next_run_is_the_next_3am_local():
    assert next_run(local(2026, 12, 1, 15, 0), NY) == local(2026, 12, 2, 3, 0).astimezone(timezone.utc)
    assert next_run(local(2026, 12, 2, 2, 59), NY) == local(2026, 12, 2, 3, 0).astimezone(timezone.utc)
    assert next_run(local(2026, 12, 2, 3, 0), NY) == local(2026, 12, 3, 3, 0).astimezone(timezone.utc)


def test_next_run_on_dst_nights_counts_real_hours():
    spring = local(2026, 3, 8, 0, 0)  # 2am -> 3am: only 2 real hours to 3am EDT
    assert (next_run(spring, NY) - spring.astimezone(timezone.utc)) == timedelta(hours=2)
    fall = local(2026, 11, 1, 0, 0)  # 2am -> 1am: 4 real hours to 3am EST
    assert (next_run(fall, NY) - fall.astimezone(timezone.utc)) == timedelta(hours=4)
    tokyo = ZoneInfo("Asia/Tokyo")
    # 15:00 in New York is already 05:00 on Dec 2 in Tokyo, so the next 3am there is Dec 3.
    assert next_run(local(2026, 12, 1, 15, 0), tokyo) == datetime(2026, 12, 3, 3, 0, tzinfo=tokyo).astimezone(timezone.utc)


class Stop(Exception):
    pass


class FakeTime:
    """A wall clock that the fake sleep moves forward; stops the loop after `limit` sleeps."""

    def __init__(self, start, limit=50):
        self.now, self.slept, self.limit = start, [], limit

    def __call__(self):
        return self.now

    async def sleep(self, seconds):
        if len(self.slept) >= self.limit:
            raise Stop
        self.slept.append(seconds)
        self.now += timedelta(seconds=seconds)


def purge_counter(client):
    runs = []
    client.app.state.ctx.storage.register(StoreSpec("probe", "", purge=lambda conn, now: runs.append(now) or 1,
                                                    wipe=lambda conn: 0))
    return runs


def test_daily_job_purges_at_3am_each_day_in_short_sleeps(client):
    runs = purge_counter(client)
    ctx = client.app.state.ctx
    fake = FakeTime(local(2026, 12, 1, 15, 0), limit=250)  # 48 sleeps to the first 3am, then 96 a day
    ctx.now = fake
    job = DailyPurge(ctx, sleep=fake.sleep)
    with pytest.raises(Stop):
        asyncio.run(job.run_forever())
    assert [r.astimezone(NY).strftime("%m-%d %H:%M") for r in runs] == ["12-02 03:00", "12-03 03:00", "12-04 03:00"]
    assert max(fake.slept) <= 900  # never one long sleep: a PC that slept through 3am purges when it wakes
    assert ctx.state["last_purge"][0] == runs[-1]


def test_a_pc_asleep_at_3am_purges_when_it_wakes(client):
    runs = purge_counter(client)
    ctx = client.app.state.ctx
    fake = FakeTime(local(2026, 12, 2, 2, 50), limit=3)

    async def sleep(seconds):  # the PC sleeps for 4 hours during the first short sleep
        await fake.sleep(seconds if fake.slept else 4 * 3600)

    ctx.now = fake
    with pytest.raises(Stop):
        asyncio.run(DailyPurge(ctx, sleep=sleep).run_forever())
    assert [r.astimezone(NY).strftime("%d %H:%M") for r in runs] == ["02 06:50"]


def test_purge_logs_counts_never_content_and_survives_a_failing_hook(client, auth, log_dir):
    client.post("/feedback", json={"said": "very private words"}, headers=auth)
    ctx = client.app.state.ctx
    ctx.now = lambda: NOW + timedelta(days=31)
    assert DailyPurge(ctx).run_once()["feedback"] == 1

    def broken(conn, now):
        raise RuntimeError("disk full")

    ctx.storage.register(StoreSpec("aaa_broken", "", purge=broken, wipe=lambda conn: 0))
    client.post("/feedback", json={"said": "older words"}, headers=auth)
    ctx.now = lambda: NOW + timedelta(days=62)
    counts = DailyPurge(ctx).run_once()
    assert counts["feedback"] == 1 and "aaa_broken" not in counts  # the other stores were still purged
    log = read_log(log_dir)
    assert '"event": "purge", "count": 1' in log
    assert '"stores": ["aaa_broken"], "error_kind": "RuntimeError"' in log
    assert "very private words" not in log and "older words" not in log


def test_lifespan_purges_at_start_and_stops_the_job(make_client, auth, log_dir):
    client = make_client()
    ctx = client.app.state.ctx
    started = []

    async def sleep(seconds):
        started.append(seconds)
        await asyncio.Event().wait()  # sleep until cancelled

    ctx.state["scheduler_sleep"] = sleep
    with client:
        assert ctx.state["last_purge"] == (NOW, 0)
        assert client.get("/health").status_code == 200
    assert started and started[0] <= 900
    assert '"event": "purge"' in read_log(log_dir)


# --- backup reminder -------------------------------------------------------------------------------------------------

def make_backup(folder, name, age_days, what="bridge.db"):
    path = folder / name
    path.mkdir(parents=True)
    (path / what).write_text("x")
    stamp = NOW.timestamp() - age_days * 86_400
    os.utime(path, (stamp, stamp))
    return path


def test_backup_age_is_the_newest_backup_folder(tmp_path):
    assert backup_age_days(tmp_path / "missing", NOW) is None
    assert backup_age_days(tmp_path, NOW) is None
    make_backup(tmp_path, "20261101-090000", 30)
    make_backup(tmp_path, "20261128-090000", 3, ".env")
    (tmp_path / "unrelated").mkdir()
    os.utime(tmp_path / "unrelated", (NOW.timestamp(), NOW.timestamp()))
    assert backup_age_days(tmp_path, NOW) == pytest.approx(3.0)


@pytest.mark.parametrize("age, warns", [(None, True), (8, True), (6, False)])
def test_reminder_warns_when_the_newest_backup_is_older_than_7_days(client, settings, tmp_path, log_dir, age, warns):
    ctx = client.app.state.ctx
    ctx.settings = dataclasses.replace(settings, backup_dir=tmp_path / "backups")
    if age is not None:
        make_backup(tmp_path / "backups", "b", age)
    assert check_backups(ctx) == (None if age is None else pytest.approx(age))
    log = read_log(log_dir) if (log_dir / "bridge.log").exists() else ""
    assert ('"event": "backup_reminder"' in log) is warns


def test_storage_errors_without_a_handler_still_raise_and_counts_cover_every_store(client):
    storage = client.app.state.ctx.storage

    def broken(conn, now=None):
        raise RuntimeError("x")

    storage.register(StoreSpec("zzz_broken", "", purge=broken, wipe=broken))
    with pytest.raises(RuntimeError):
        storage.purge_all(NOW)  # the old behaviour, for callers that pass no on_error
    with pytest.raises(RuntimeError):
        storage.wipe_all()
    storage.register(StoreSpec("zzz_table", "CREATE TABLE IF NOT EXISTS zzz_table (x)", purge=lambda c, n: 0, wipe=lambda c: 0))
    storage.execute("INSERT INTO zzz_table VALUES (1)")
    counts = storage.count_all()
    assert counts["zzz_broken"] is None and counts["zzz_table"] == 1 and counts["feedback"] == 0


def test_a_purge_that_cannot_run_at_all_is_logged_and_tried_again_next_time(client, log_dir):
    ctx = client.app.state.ctx

    class Locked:
        def purge_all(self, now, on_error=None):
            raise OSError("database is locked")

    real, ctx.storage = ctx.storage, Locked()
    assert DailyPurge(ctx).run_once() == {}
    assert "last_purge" not in ctx.state
    assert '"event": "purge", "error_kind": "OSError"' in read_log(log_dir)
    ctx.storage = real
    assert "feedback" in DailyPurge(ctx).run_once()
