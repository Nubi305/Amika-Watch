"""POST /health-context (spec 4.8, 20.2), its use in /talk, GET /avatar-state and POST /feedback."""
from datetime import timedelta

import pytest

from bridge.feedback import export
from bridge.openamika import MockOpenAmika
from bridge.storage import Storage
from bridge import logging_setup
from conftest import NOW, read_log, read_log_content

READING = {"heart_rate": 92, "steps_today": 6500, "workout_active": True, "workout_type": "Running"}
TALK = {"session_id": "s-1", "text": "How am I doing?", "context": {"time": "2026-12-01T15:00:00-05:00"}}


class RecordingBrain(MockOpenAmika):
    """The mock brain, keeping the context line it was given."""

    def __init__(self):
        self.lines: list[str] = []

    async def talk(self, text, context_line, session_id):
        self.lines.append(context_line)
        return await super().talk(text, context_line, session_id)


class Clock:
    def __init__(self):
        self.now = NOW

    def __call__(self):
        return self.now


@pytest.fixture
def brain():
    return RecordingBrain()


@pytest.fixture
def opted_in(make_client, brain, auth):
    clock = Clock()
    from fastapi.testclient import TestClient

    client: TestClient = make_client(openamika=brain)
    client.app.state.ctx.now = clock
    client.post("/settings", json={"health_context_enabled": True}, headers=auth)
    client.clock = clock
    return client


def test_refused_while_health_context_is_off(client, auth, log_dir):
    r = client.post("/health-context", json=READING, headers=auth)
    assert r.status_code == 409
    assert r.json() == {"ok": False, "stored": False, "error": "health_context_off"}
    assert client.app.state.ctx.state["health_latest"].reading is None
    assert '"status": 409' in read_log(log_dir)


def test_needs_the_key_and_valid_values(opted_in, auth):
    assert opted_in.post("/health-context", json=READING).status_code == 401
    for bad in ({"heart_rate": 900}, {"steps_today": -1}, {"workout_type": "x" * 65}, {"workout_active": "maybe"}):
        r = opted_in.post("/health-context", json={**READING, **bad}, headers=auth)
        assert r.status_code == 422, bad
        assert "900" not in r.text


def test_stored_value_reaches_talk_only_when_opted_in(opted_in, brain, auth):
    assert opted_in.post("/health-context", json=READING, headers=auth).json() == {"ok": True, "stored": True, "error": ""}
    opted_in.post("/talk", json=TALK, headers=auth)
    assert "heart rate 92" in brain.lines[-1] and "steps today 6500" in brain.lines[-1]
    assert "in a workout (Running)" in brain.lines[-1] and "medical" in brain.lines[-1]
    opted_in.post("/settings", json={"health_context_enabled": False}, headers=auth)
    opted_in.post("/talk", json=TALK, headers=auth)
    assert "heart rate" not in brain.lines[-1] and "medical" not in brain.lines[-1]


def test_turning_it_off_forgets_the_value(opted_in, auth):
    opted_in.post("/health-context", json=READING, headers=auth)
    opted_in.post("/settings", json={"health_context_enabled": False}, headers=auth)
    assert opted_in.app.state.ctx.state["health_latest"].reading is None
    opted_in.post("/settings", json={"health_context_enabled": True}, headers=auth)
    assert opted_in.app.state.ctx.state["health_latest"].reading is None  # not brought back


def test_only_the_latest_value_is_kept(opted_in, brain, auth):
    opted_in.post("/health-context", json=READING, headers=auth)
    opted_in.post("/health-context", json={"heart_rate": 64, "steps_today": 7000}, headers=auth)
    opted_in.post("/talk", json=TALK, headers=auth)
    assert "heart rate 64" in brain.lines[-1] and "heart rate 92" not in brain.lines[-1]
    assert "workout" not in brain.lines[-1]
    assert opted_in.app.state.ctx.storage.count_all()["health_context"] == 1


def test_a_stale_value_is_not_used(opted_in, brain, auth):
    opted_in.post("/health-context", json=READING, headers=auth)
    opted_in.clock.now = NOW + timedelta(minutes=16)
    opted_in.post("/talk", json=TALK, headers=auth)
    assert "heart rate" not in brain.lines[-1]


def test_the_requests_own_health_values_win_and_are_not_mixed(opted_in, brain, auth):
    opted_in.post("/health-context", json=READING, headers=auth)
    own = {**TALK, "context": {**TALK["context"], "heart_rate": 70}}
    opted_in.post("/talk", json=own, headers=auth)
    assert "heart rate 70" in brain.lines[-1] and "6500" not in brain.lines[-1] and "workout" not in brain.lines[-1]


def test_values_never_reach_the_log(opted_in, auth, log_dir, monkeypatch):
    # A salt whose hash of the test client's address contains "187": the ip_hash is noise, not a leak.
    monkeypatch.setattr(logging_setup, "_IP_SALT", (1325).to_bytes(4, "big"))
    assert "187" in logging_setup.hash_ip("testclient")
    opted_in.post("/health-context", json={"heart_rate": 187, "steps_today": 43210, "workout_active": True,
                                           "workout_type": "Secret Sport"}, headers=auth)
    opted_in.post("/talk", json=TALK, headers=auth)
    assert "187" in read_log(log_dir)  # the raw log holds "187" (in ip_hash): a check on it would fail at random
    log = read_log_content(log_dir)
    assert "187" not in log and "43210" not in log and "Secret Sport" not in log


def test_log_content_drops_only_the_noise_fields(log_dir):
    log_dir.mkdir(parents=True, exist_ok=True)
    (log_dir / "bridge.log").write_text(
        '{"ts": "2026-12-02T21:45:07", "level": "INFO", "msg": "request", "ip_hash": "a93f3ee4187f", "duration_ms": 187}\n'
        '{"ts": "2026-12-02T09:00:00", "level": "INFO", "msg": "leaked 187 at 21:45"}\n'
        'not json 43210\n', encoding="utf-8")
    content = read_log_content(log_dir).splitlines()
    assert "187" not in content[0] and "21:45" not in content[0] and '"msg": "request"' in content[0]
    assert "187" in content[1] and "21:45" in content[1]  # a value in any other field is still caught
    assert content[2] == "not json 43210"


def test_purge_drops_a_stale_value_and_delete_all_drops_any(opted_in, auth):
    ctx = opted_in.app.state.ctx
    opted_in.post("/health-context", json=READING, headers=auth)
    assert ctx.storage.purge_all(NOW)["health_context"] == 0
    assert ctx.storage.purge_all(NOW + timedelta(hours=1))["health_context"] == 1
    opted_in.post("/health-context", json=READING, headers=auth)
    assert opted_in.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth).json()["counts"]["health_context"] == 1
    assert ctx.state["health_latest"].reading is None


# --- GET /avatar-state ---------------------------------------------------------------------------------------------

def test_avatar_is_idle_before_any_talk(client, auth):
    assert client.get("/avatar-state").status_code == 401
    assert client.get("/avatar-state", headers=auth).json() == {"state": "idle", "updated_at": None}


def test_avatar_follows_the_last_reply_then_returns_to_idle(opted_in, auth):
    opted_in.post("/talk", json=TALK, headers=auth)
    assert opted_in.get("/avatar-state", headers=auth).json() == {"state": "talking", "updated_at": "2026-12-01T15:00:00-05:00"}
    opted_in.clock.now = NOW + timedelta(seconds=31)
    assert opted_in.get("/avatar-state", headers=auth).json()["state"] == "idle"


def test_avatar_is_sad_when_the_brain_is_down(make_client, auth):
    from test_contract import DownBrain

    client = make_client(openamika=DownBrain())
    assert client.post("/talk", json=TALK, headers=auth).status_code == 503
    assert client.get("/avatar-state", headers=auth).json()["state"] == "sad"
    client.request("DELETE", "/data", json={"confirm": "DELETE"}, headers=auth)
    assert client.get("/avatar-state", headers=auth).json()["state"] == "idle"


# --- POST /feedback ------------------------------------------------------------------------------------------------

def test_feedback_is_stored_and_the_log_has_counts_only(client, auth, log_dir):
    r = client.post("/feedback", json={"said": "It is 3pm in Tokyo", "should_say": "It is 3pm here", "session_id": "s-9"},
                    headers=auth)
    assert r.status_code == 200 and r.json() == {"received": True}
    rows = client.app.state.ctx.storage.query("SELECT said, should_say, session_id FROM feedback")
    assert [tuple(row) for row in rows] == [("It is 3pm in Tokyo", "It is 3pm here", "s-9")]
    log = read_log(log_dir)
    assert '"event": "feedback", "count": 1' in log and "Tokyo" not in log


def test_feedback_needs_the_key_and_some_text(client, auth):
    assert client.post("/feedback", json={"said": "x"}).status_code == 401
    assert client.post("/feedback", json={"said": ""}, headers=auth).status_code == 422
    assert client.post("/feedback", json={"said": "x" * 2001}, headers=auth).status_code == 422


def test_feedback_is_purged_after_30_days(client, auth):
    storage = client.app.state.ctx.storage
    client.post("/feedback", json={"said": "old"}, headers=auth)
    assert storage.purge_all(NOW + timedelta(days=29))["feedback"] == 0
    assert storage.purge_all(NOW + timedelta(days=30, minutes=1))["feedback"] == 1


def test_feedback_export_prints_json_lines(make_client, auth, tmp_path):
    import io
    import json

    db = tmp_path / "bridge.db"
    client = make_client(storage=Storage(db))
    client.post("/feedback", json={"said": "said ü", "should_say": "should"}, headers=auth)
    out = io.StringIO()
    assert export(db, out) == 1
    assert json.loads(out.getvalue()) == {"created_at": "2026-12-01T20:00:00+00:00", "said": "said ü", "should_say": "should"}
    assert export(tmp_path / "missing.db", io.StringIO()) == 0
