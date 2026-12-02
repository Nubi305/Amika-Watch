"""POST /chat/history: Lite Amika's turns join M4's chat history once the Bridge is back (docs/LITE.md)."""
from bridge.lite_history import MAX_TURNS
from conftest import read_log_content

CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


def turn(user="Are you there?", amika="I'm here, the short version of me.", at="2026-12-01T03:10:00-05:00", session="lite-1"):
    return {"session_id": session, "user": user, "amika": amika, "at": at, "mode": "lite"}


def post(client, auth, turns):
    return client.post("/chat/history", json={"turns": turns}, headers=auth)


def lines(client, auth):
    return client.get("/chat/history", params={"limit": 50}, headers=auth).json()["turns"]


def test_lite_turns_join_the_history_with_their_own_time(client, auth):
    r = post(client, auth, [turn(at="2026-12-01T03:12:00-05:00", user="Later", amika="Still here."), turn()])
    assert r.status_code == 200 and r.json() == {"stored": 4, "skipped": 0}
    got = lines(client, auth)
    assert [(t["role"], t["text"]) for t in got] == [
        ("user", "Are you there?"), ("amika", "I'm here, the short version of me."), ("user", "Later"), ("amika", "Still here.")]
    assert got[0]["at"] == "2026-12-01T03:10:00-05:00" and got[0]["session_id"] == "lite-1"


def test_a_retried_upload_is_not_stored_twice(client, auth):
    post(client, auth, [turn()])
    assert post(client, auth, [turn()]).json() == {"stored": 0, "skipped": 2}
    assert len(lines(client, auth)) == 2


def test_full_turns_after_lite_still_recorded(client, auth):
    post(client, auth, [turn()])
    client.post("/talk", json={"session_id": "s2", "text": "Back?", "context": CONTEXT}, headers=auth)
    roles = [(t["session_id"], t["role"]) for t in lines(client, auth)]
    assert roles == [("lite-1", "user"), ("lite-1", "amika"), ("s2", "user"), ("s2", "amika")]


def test_needs_the_key_and_a_sane_body(client, auth):
    assert client.post("/chat/history", json={"turns": [turn()]}).status_code == 401
    assert post(client, auth, [turn()] * (MAX_TURNS + 1)).status_code == 422
    assert post(client, auth, [dict(turn(), mode="full")]).status_code == 422
    assert post(client, auth, [dict(turn(), session_id="")]).status_code == 422


def test_bad_time_falls_back_to_now_and_empty_lines_are_skipped(client, auth):
    r = post(client, auth, [turn(at="not a time", amika=" ")])
    assert r.json() == {"stored": 1, "skipped": 0}
    assert lines(client, auth)[0]["text"] == "Are you there?"


def test_words_never_reach_the_log(client, auth, log_dir):
    post(client, auth, [turn(user="my secret words")])
    log = read_log_content(log_dir)
    assert "my secret words" not in log and "lite_history" in log


def test_delete_all_wipes_lite_lines_too(client, auth):
    post(client, auth, [turn()])
    client.app.state.ctx.storage.wipe_all()
    assert lines(client, auth) == []
