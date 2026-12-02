"""GET /chat/history (spec 18.2, 20.2, 25.3): every turn kept, newest 500 lines, wiped by Delete All."""
import base64
import re
from datetime import timedelta

from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.chat_history import MAX_LINES, ChatHistory
from bridge.logging_setup import setup_logging
from bridge.openamika import FALLBACK_TEXT, OpenAmikaDown
from bridge.storage import Storage
from conftest import NOW, read_log

CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


def talk(client, auth, text, session="s1"):
    return client.post("/talk", json={"session_id": session, "text": text, "context": CONTEXT}, headers=auth)


def history(client, auth, **params):
    return client.get("/chat/history", params=params, headers=auth)


def test_talk_and_audio_turns_are_recorded_in_order(client, auth):
    talk(client, auth, "Hi Amika", session="a")
    pcm = b"\x01\x00" * 24_000
    client.post("/audio", json={"session_id": "b", "audio_base64": base64.b64encode(pcm).decode(), "context": CONTEXT},
                headers=auth)
    turns = history(client, auth).json()["turns"]
    assert [(t["session_id"], t["role"]) for t in turns] == [("a", "user"), ("a", "amika"), ("b", "user"), ("b", "amika")]
    assert turns[0]["text"] == "Hi Amika" and "I heard: Hi Amika" in turns[1]["text"]
    assert turns[2]["text"] == "(mock transcript of 1.0 s of audio)"  # for a spoken turn: what was heard
    assert [t["id"] for t in turns] == [1, 2, 3, 4] and all(t["at"] == NOW.isoformat() for t in turns)


class DownBrain:
    mode = "live"

    async def health(self):
        return "down"

    async def talk(self, *args):
        raise OpenAmikaDown("down")

    async def transcribe(self, pcm, sample_rate=24_000):
        return ""


def test_a_fallback_is_not_her_reply_and_nothing_heard_is_not_a_turn(make_client, auth):
    client = make_client(openamika=DownBrain())
    assert talk(client, auth, "Are you there?").json()["text"] == FALLBACK_TEXT
    client.post("/audio", json={"session_id": "s", "audio_base64": base64.b64encode(b"\x00\x00" * 9000).decode(),
                                "context": CONTEXT}, headers=auth)
    assert [(t["role"], t["text"]) for t in history(client, auth).json()["turns"]] == [("user", "Are you there?")]


class WordlessBrain(DownBrain):
    async def talk(self, *args):
        from bridge.schemas import TalkResponse

        return TalkResponse(text="Amika didn't say anything - try again", fallback=True, error="empty_reply")


def test_a_fallback_line_returned_as_a_reply_is_not_kept_as_hers(make_client, auth):
    client = make_client(openamika=WordlessBrain())
    assert talk(client, auth, "Hello?").status_code == 200
    assert [t["role"] for t in history(client, auth).json()["turns"]] == ["user"]


def test_limit_gives_the_newest_lines_oldest_first(client, auth):
    for i in range(3):
        talk(client, auth, f"line {i}")
    turns = history(client, auth, limit=2).json()["turns"]
    assert [t["role"] for t in turns] == ["user", "amika"] and turns[0]["text"] == "line 2"
    assert len(history(client, auth).json()["turns"]) == 6  # default 50
    assert history(client, auth, limit=0).status_code == 422 and history(client, auth, limit=MAX_LINES + 1).status_code == 422
    assert len(history(client, auth, limit=MAX_LINES).json()["turns"]) == 6


def test_history_needs_the_key(client):
    assert client.get("/chat/history").status_code == 401


def test_never_more_than_500_lines(client, auth):
    store: ChatHistory = client.app.state.ctx.state["chat_history"]
    for i in range(MAX_LINES + 20):
        store.add("s", "user", f"line {i}")
    assert client.app.state.ctx.storage.query("SELECT COUNT(*) AS n FROM chat_history")[0]["n"] == MAX_LINES
    turns = history(client, auth, limit=MAX_LINES).json()["turns"]
    assert len(turns) == MAX_LINES and turns[0]["text"] == "line 20" and turns[-1]["text"] == f"line {MAX_LINES + 19}"


def test_daily_purge_keeps_the_newest_500_and_delete_all_wipes(client, auth):
    storage: Storage = client.app.state.ctx.storage
    for i in range(MAX_LINES + 100):  # straight into the table, as if written before the cap existed
        storage.execute("INSERT INTO chat_history (session_id, role, text, at) VALUES (?, ?, ?, ?)",
                        ("s", "user", f"old {i}", (NOW - timedelta(days=30)).isoformat()))
    assert storage.purge_all(NOW)["chat_history"] == 100
    turns = history(client, auth, limit=MAX_LINES).json()["turns"]
    assert len(turns) == MAX_LINES and turns[0]["text"] == "old 100"
    assert storage.wipe_all()["chat_history"] == MAX_LINES
    assert history(client, auth).json()["turns"] == []
    talk(client, auth, "fresh start")
    assert history(client, auth).json()["turns"][0]["id"] == 1  # ids start again after Delete All


def test_history_survives_a_bridge_restart(settings, log_dir, auth, tmp_path):
    def app():
        logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
        return TestClient(create_app(settings, logger=logger, now=lambda: NOW, storage=Storage(tmp_path / "bridge.db")))

    talk(app(), auth, "Remember this")
    assert [t["text"] for t in history(app(), auth).json()["turns"]][0] == "Remember this"


def test_what_was_said_never_reaches_the_log(client, auth, log_dir):
    talk(client, auth, "my bank pin is 4321")
    history(client, auth)
    log = read_log(log_dir)
    assert "4321" not in log and "bank" not in log
    assert re.search(r'"event": "chat_history", "count": 2', log)


def test_server_timing_in_mock_mode_too(client, auth):
    r = talk(client, auth, "Hi")
    assert re.fullmatch(r"brain;dur=\d+\.\d, tts;dur=\d+\.\d", r.headers["server-timing"])
    spoken = client.post("/audio", json={"session_id": "s", "audio_base64": base64.b64encode(b"\x01\x00" * 24_000).decode(),
                                         "context": CONTEXT}, headers=auth)
    assert re.fullmatch(r"stt;dur=\d+\.\d, brain;dur=\d+\.\d, tts;dur=\d+\.\d", spoken.headers["server-timing"])
    assert "server-timing" not in client.get("/hourly-digest", headers=auth).headers
