"""Red team: Settings -> Delete All really removes the text from bridge.db, its WAL and the WAL index (spec 16.8, 20.2).
M6 proved it for feedback; here every store that keeps text is filled through the API, with rows big enough to
spill into overflow pages, and the raw bytes of every SQLite file are searched afterwards."""
from __future__ import annotations

import asyncio
import copy
import dataclasses
import sqlite3
import sys
import threading
import time
import traceback
from pathlib import Path

import pytest

from conftest import read_log
from bridge.alerts import Alert
from bridge.data_lifecycle import CONFIRMATION_TEXT, DailyPurge, finish_wal
from bridge.openamika_wipe import WipeResult
from bridge.storage import Storage
from test_data_lifecycle import FakeWiper
from test_diagnostics import RUN

MARK = "QQRTWIPE"


def disk_bytes(db):
    return {f.name: f.read_bytes() for f in db.parent.iterdir() if f.name.startswith(db.name)}


def leftovers(db) -> set[str]:
    return {name for name, data in disk_bytes(db).items() if MARK.encode() in data or MARK.encode("utf-16-le") in data}


def fill_every_store(client, auth) -> None:
    long = (MARK + "-long ") * 400  # > one 4 KiB page: an overflow chain
    assert client.post("/settings", json={"health_context_enabled": True}, headers=auth).status_code == 200
    ok = [
        client.post("/talk", json={"session_id": "s1", "text": f"{MARK} talk {long}"[:2000],
                                   "context": {"time": "2026-12-01T15:00:00-05:00"}}, headers=auth),
        client.post("/feedback", json={"said": f"{MARK} said", "should_say": f"{MARK} should {long}"[:2000]}, headers=auth),
        client.post("/chat/history", json={"turns": [{"session_id": "lite", "user": f"{MARK} lite user",
                                                      "amika": f"{MARK} lite amika", "at": "2026-12-01T03:10:00-05:00",
                                                      "mode": "lite"}]}, headers=auth),
        client.post("/digest/mute", json={"sender_email": f"{MARK.lower()}@example.com", "muted": True}, headers=auth),
        client.post("/health-context", json={"heart_rate": 77, "workout_active": True, "workout_type": f"{MARK} run"},
                    headers=auth),
    ]
    # The stores merged later (review N13): ideas, scheduled tasks, alerts.
    ok.append(client.post("/ideas", json={"text": f"{MARK} idea {long}"[:900]}, headers=auth))
    ok.append(client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": f"{MARK} task {long}"[:500]},
                          headers=auth))
    hub = client.app.state.ctx.state["alerts"]
    asyncio.run(hub.deliver(Alert(kind="notify", title=f"{MARK} alert", body=f"{MARK} body {long}"[:900])))
    run = copy.deepcopy(RUN)
    run["results"][1]["label"] = f"{MARK} label"
    ok.append(client.post("/diagnostics", json=run, headers=auth))
    for response in ok:
        assert response.status_code < 300, (response.request.url, response.status_code, response.text[:200])
    approvals = client.app.state.ctx.state["approvals"]
    approvals.create("reply", f"{MARK} title", f"{MARK} detail", {"thread_id": "t", "source": "gmail", "text": f"{MARK} reply"})


@pytest.fixture
def db_client(make_client, tmp_path):
    db = tmp_path / "data" / "bridge.db"
    storage = Storage(db)
    return make_client(storage=storage), db, storage


def test_delete_all_leaves_no_text_from_any_store_on_disk(db_client, auth):
    client, db, storage = db_client
    fill_every_store(client, auth)
    assert leftovers(db)  # the probe sees the text while it is there
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["deleted"] is True
    assert leftovers(db) == set()
    assert len(disk_bytes(db).get("bridge.db-wal", b"")) == 0
    counts = r.json()["counts"]
    assert counts["feedback"] >= 1 and counts["approvals"] >= 1 and counts["lab_runs"] >= 1
    assert counts["ideas"] >= 1 and counts["scheduled_tasks"] >= 1 and counts["alerts"] >= 1


def test_delete_all_twice_and_after_new_text(db_client, auth):
    client, db, _ = db_client
    fill_every_store(client, auth)
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    fill_every_store(client, auth)
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 200
    assert leftovers(db) == set()


def test_a_reopened_bridge_finds_nothing(db_client, auth, make_client):
    client, db, storage = db_client
    fill_every_store(client, auth)
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    storage.close()
    conn = sqlite3.connect(db)
    tables = [r[0] for r in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")]
    for table in tables:
        for row in conn.execute(f'SELECT * FROM "{table}"'):
            assert MARK not in repr(row), table
    conn.close()


async def no_sleep(_seconds):
    return None


def hold_a_reader(db):
    """backup.sh copying bridge.db at that very moment: its read snapshot keeps the WAL from being truncated."""
    reader = sqlite3.connect(db, check_same_thread=False)
    reader.execute("BEGIN")
    reader.execute("SELECT COUNT(*) FROM feedback").fetchall()
    return reader


def test_delete_all_never_says_deleted_while_text_survives_in_the_wal(db_client, auth, log_dir):
    """RT-09: before, the answer was 200 deleted while the text sat in bridge.db-wal until the next purge."""
    client, db, storage = db_client
    storage.execute("PRAGMA busy_timeout = 50")
    client.app.state.ctx.state["wal_retry_sleep"] = no_sleep
    fill_every_store(client, auth)
    reader = hold_a_reader(db)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert (r.status_code, r.json()["deleted"], r.json()["error"]) == (202, False, "finishing")
    assert leftovers(db)  # honest: the text is still on disk, and the answer says so
    reader.close()
    finished = asyncio.run(finish_wal(client.app.state.ctx, sleep=no_sleep, every_s=1, for_s=3))
    assert finished is True and leftovers(db) == set()
    assert '"event": "wal_checkpoint", "status": "done"' in read_log(log_dir)


def test_a_short_hold_is_waited_out_and_answered_deleted(db_client, auth):
    """A backup copy that lets go within the quick retries: plain 200 deleted, nothing left."""
    client, db, storage = db_client
    storage.execute("PRAGMA busy_timeout = 50")
    reader = hold_a_reader(db)

    async def let_go(_seconds):
        reader.close()

    client.app.state.ctx.state["wal_retry_sleep"] = let_go
    fill_every_store(client, auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert (r.status_code, r.json()["deleted"]) == (200, True) and leftovers(db) == set()


def test_the_finisher_gives_up_politely_and_the_daily_purge_still_finishes(db_client, auth, log_dir):
    client, db, storage = db_client
    storage.execute("PRAGMA busy_timeout = 50")
    client.app.state.ctx.state["wal_retry_sleep"] = no_sleep
    fill_every_store(client, auth)
    reader = hold_a_reader(db)
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 202
    assert asyncio.run(finish_wal(client.app.state.ctx, sleep=no_sleep, every_s=1, for_s=2)) is False
    reader.close()
    DailyPurge(client.app.state.ctx).run_once()
    assert leftovers(db) == set()


def test_a_retry_never_stalls_the_bridge_while_a_reader_holds_the_wal(db_client, auth):
    """Review N1: with sqlite's usual 5 s busy timeout, each retry held the storage lock for 5 s, and every request
    waited behind it (measured 21.6 s for one Delete All). A retry now does not wait at all."""
    client, db, storage = db_client  # the usual busy timeout: no shortening here
    fill_every_store(client, auth)
    reader = hold_a_reader(db)
    started = time.monotonic()
    assert storage.checkpoint() is True  # the reader still holds it ...
    took = time.monotonic() - started
    other = {}
    worker = threading.Thread(target=lambda: other.update(rows=storage.query("SELECT 1")))
    worker.start()
    worker.join(2)
    reader.close()
    assert took < 1.0, took  # ... and the answer came at once, not after 5 s
    assert other.get("rows") is not None  # another request was not kept waiting
    assert int(storage.query("PRAGMA busy_timeout")[0][0]) == 5000  # the usual timeout is back for everything else


class TimedConn:
    """Wraps Storage's connection: every statement slower than `slow_s` is written down with its thread, so a test
    that fails on time says which statement waited (the lead saw a 6.2 s failure once, under load)."""

    def __init__(self, conn, slow_s=0.25):
        self._conn, self.slow_s, self.slow = conn, slow_s, []

    def _timed(self, name, sql, *args):
        started = time.monotonic()
        try:
            return getattr(self._conn, name)(sql, *args)
        finally:
            took = time.monotonic() - started
            if took >= self.slow_s:
                self.slow.append(f"{took:.2f}s {threading.current_thread().name}: {' '.join(str(sql).split())[:90]}")

    def execute(self, sql, *args):
        return self._timed("execute", sql, *args)

    def executemany(self, sql, *args):
        return self._timed("executemany", sql, *args)

    def executescript(self, sql):
        return self._timed("executescript", sql)

    def __getattr__(self, name):
        return getattr(self._conn, name)


def stacks_after(seconds, done):
    """Every thread's stack once `seconds` have passed without `done`: what a slow request was waiting on."""
    seen = []

    def look():
        if not done.wait(seconds):
            for ident, frame in sys._current_frames().items():
                if ident != threading.get_ident():
                    name = next((t.name for t in threading.enumerate() if t.ident == ident), str(ident))
                    lines = traceback.format_stack(frame)[-6:]
                    seen.append(f"--- {name}\n" + "".join(lines))

    looker = threading.Thread(target=look, daemon=True)
    looker.start()
    return seen, looker


def test_delete_all_with_a_reader_held_answers_fast_and_does_not_hold_up_other_requests(db_client, auth):
    """Re-review note 1: the wipe's own checkpoint waited sqlite's 5 s on the event loop. With the usual timeout and a
    reader held, Delete All now answers 202 at once, and a GET sent meanwhile is not kept waiting. When it is slow,
    the failure lists the slow statements and every thread's stack at 1.5 s."""
    client, db, storage = db_client
    client.app.state.ctx.state["wal_retry_sleep"] = no_sleep
    fill_every_store(client, auth)
    timed = storage._conn = TimedConn(storage._conn)
    reader = hold_a_reader(db)
    answers = {}

    def delete():
        started = time.monotonic()
        answers["delete"] = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code
        answers["delete_s"] = round(time.monotonic() - started, 3)

    done = threading.Event()
    seen, looker = stacks_after(1.5, done)
    worker = threading.Thread(target=delete, name="delete")
    worker.start()
    started = time.monotonic()
    answers["get"] = client.get("/ideas", headers=auth).status_code
    answers["get_s"] = round(time.monotonic() - started, 3)
    worker.join(10)
    done.set()
    looker.join(5)
    reader.close()
    why = f"{answers}\nslow statements: {timed.slow}\n" + "\n".join(seen)
    assert answers["delete"] == 202 and answers["get"] == 200, why
    assert answers["delete_s"] < 2.0 and answers["get_s"] < 2.0, why


def test_a_busy_openamika_still_finishes_the_wal(make_client, settings, tmp_path, auth):
    """Review N2: the finisher started only on the 'would be 200' path. A 409 (OpenAmika busy) or a 500 left the
    wiped text in bridge.db-wal until the 03:00 purge."""
    db = tmp_path / "data" / "bridge.db"
    storage = Storage(db)
    storage.execute("PRAGMA busy_timeout = 50")
    fill_every_store(make_client(storage=storage), auth)  # through the mock brain: live /talk needs OpenAmika
    client = make_client(settings=dataclasses.replace(settings, openamika_mode="live"), storage=storage)
    ctx = client.app.state.ctx
    ctx.state["openamika_wiper"] = FakeWiper(WipeResult("busy"))
    ctx.state["wal_retry_sleep"] = no_sleep
    reader = hold_a_reader(db)

    async def let_go(_seconds):
        reader.close()

    ctx.state["wal_finish_sleep"] = let_go
    with client:
        r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
        assert (r.status_code, r.json()["error"]) == (409, "openamika_busy")
        task = ctx.state["wal_finisher"]

        async def finished():
            return await asyncio.wait_for(task, 5)

        assert client.portal.call(finished) is True
    assert leftovers(db) == set()


def test_the_finisher_stops_with_the_bridge(make_client, settings, tmp_path, auth):
    db = tmp_path / "data" / "bridge.db"
    storage = Storage(db)
    storage.execute("PRAGMA busy_timeout = 50")
    client = make_client(storage=storage)
    ctx = client.app.state.ctx
    ctx.state["wal_retry_sleep"] = no_sleep

    async def forever(_seconds):
        await asyncio.Event().wait()

    ctx.state["wal_finish_sleep"] = forever
    fill_every_store(client, auth)
    reader = hold_a_reader(db)
    with client:
        assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 202
        task = ctx.state["wal_finisher"]
    reader.close()
    assert task.cancelled()


def test_a_backup_dir_that_is_a_file_holds_no_backups(db_client, auth, settings):
    client, _, _ = db_client
    settings.backup_dir.parent.mkdir(parents=True, exist_ok=True)
    settings.backup_dir.write_text("not a folder")
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["counts"]["backups"] == 0


# ---- RT-10 / D-29: the backups go too ----

def make_backup(root: Path, name: str, text: str) -> Path:
    folder = root / name
    folder.mkdir(parents=True)
    (folder / "bridge.db").write_text(text)
    (folder / ".env").write_text(f"BRIDGE_API_KEY={text}")
    return folder


def test_delete_all_deletes_the_backups_and_nothing_else_in_the_folder(db_client, auth, settings):
    client, db, _ = db_client
    root = settings.backup_dir
    made = [make_backup(root, name, MARK) for name in ("20261201-031500", "20261202-031500", "20261202-031500-1")]
    keep = root / "holiday-photos"
    keep.mkdir()
    (keep / "beach.txt").write_text("mine")
    odd = make_backup(root, "my-copy", MARK)  # not a name backup.sh writes: never ours to delete
    (root / "notes.txt").write_text("mine")
    elsewhere = root.parent / "elsewhere"
    make_backup(elsewhere, "20261130-031500", MARK)
    (root / "20261130-031500").symlink_to(elsewhere / "20261130-031500")  # a link: not followed
    fill_every_store(client, auth)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["counts"]["backups"] == 3
    assert not any(p.exists() for p in made)
    assert (keep / "beach.txt").read_text() == "mine" and (root / "notes.txt").exists() and odd.exists()
    assert (elsewhere / "20261130-031500" / "bridge.db").exists()


def test_no_backup_folder_is_fine(db_client, auth, settings):
    client, _, _ = db_client
    assert not settings.backup_dir.exists()
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert r.status_code == 200 and r.json()["counts"]["backups"] == 0


def test_a_backup_that_cannot_be_deleted_is_never_answered_deleted(db_client, auth, settings, monkeypatch):
    client, _, _ = db_client
    make_backup(settings.backup_dir, "20261202-031500", MARK)
    import bridge.data_lifecycle as lifecycle

    def refuse(path):
        raise PermissionError(13, "denied", str(path))

    monkeypatch.setattr(lifecycle.shutil, "rmtree", refuse)
    r = client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert (r.status_code, r.json()["deleted"], r.json()["error"]) == (500, False, "store_wipe_failed")


def test_the_iphone_shows_the_bridges_confirmation_word_for_word():
    swift = (Path(__file__).resolve().parents[2] / "AmikaCore/Sources/AmikaCore/DeleteAll.swift").read_text()
    assert f'confirmation = "{CONFIRMATION_TEXT}"' in swift
    assert CONFIRMATION_TEXT == "This deletes everything Amika keeps, including backups. It cannot be undone."  # D-29
    readme = (Path(__file__).resolve().parents[1] / "README.md").read_text()
    assert CONFIRMATION_TEXT in readme


def test_a_wrong_confirmation_or_no_key_deletes_nothing(db_client, auth):
    client, db, _ = db_client
    fill_every_store(client, auth)
    for kwargs in ({"json": {"confirm": "delete"}, "headers": auth}, {"json": {"confirm": "DELETE "}, "headers": auth},
                   {"json": {}, "headers": auth}, {"json": {"confirm": "DELETE"}},
                   {"json": {"confirm": "DELETE"}, "headers": {**auth, "Origin": "https://evil.example"}}):
        assert client.request("DELETE", "/data", **kwargs).status_code in (400, 401, 403, 422)
    assert client.app.state.ctx.storage.count_all()["feedback"] == 1
