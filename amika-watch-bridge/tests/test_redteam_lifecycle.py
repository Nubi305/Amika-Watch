"""Red team: Settings -> Delete All really removes the text from bridge.db, its WAL and the WAL index (spec 16.8, 20.2).
M6 proved it for feedback; here every store that keeps text is filled through the API, with rows big enough to
spill into overflow pages, and the raw bytes of every SQLite file are searched afterwards."""
from __future__ import annotations

import copy
import sqlite3

import pytest

from bridge.data_lifecycle import DailyPurge
from bridge.storage import Storage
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


def test_a_reader_during_delete_all_leaves_text_until_the_next_purge(db_client, auth, log_dir):
    """The known gap (docs/SECURITY.md RT-09): a backup reading bridge.db at that very moment keeps the WAL. Delete All
    still answers deleted, the log says wal_busy, and the next purge (at start, or 03:00) finishes the job."""
    client, db, storage = db_client
    storage.execute("PRAGMA busy_timeout = 50")
    fill_every_store(client, auth)
    reader = sqlite3.connect(db)
    reader.execute("BEGIN")
    reader.execute("SELECT COUNT(*) FROM feedback").fetchall()
    assert client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).status_code == 200
    assert storage.wal_left is True
    reader.close()
    DailyPurge(client.app.state.ctx).run_once()
    assert leftovers(db) == set()


def test_a_wrong_confirmation_or_no_key_deletes_nothing(db_client, auth):
    client, db, _ = db_client
    fill_every_store(client, auth)
    for kwargs in ({"json": {"confirm": "delete"}, "headers": auth}, {"json": {"confirm": "DELETE "}, "headers": auth},
                   {"json": {}, "headers": auth}, {"json": {"confirm": "DELETE"}},
                   {"json": {"confirm": "DELETE"}, "headers": {**auth, "Origin": "https://evil.example"}}):
        assert client.request("DELETE", "/data", **kwargs).status_code in (400, 401, 403, 422)
    assert client.app.state.ctx.storage.count_all()["feedback"] == 1
