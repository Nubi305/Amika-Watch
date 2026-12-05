"""Listen-ahead (docs/briefs/listen-ahead.md): /audio/stream with `provisional: true` starts her ears and brain at his
short pause and holds everything until /talk/confirm; closing it ("he went on") leaves nothing. Fake brain, ears and
voice; made-up words."""
from __future__ import annotations

import base64
import time

import httpx

from bridge import streaming
from test_openamika_live import AUTH, CONTEXT, host, live_client, oa, wait_for  # noqa: F401
from test_streaming import Background, history, names, parse
from test_streaming import served  # noqa: F401  (the fixture)

CLIP = base64.b64encode(b"\x01\x00" * 12_000).decode()


def provisional(session: str = "s1", **extra) -> dict:
    return {"session_id": session, "audio_base64": CLIP, "context": CONTEXT, "provisional": True, **extra}


def test_a_held_turn_starts_her_brain_at_once_and_sends_nothing_until_confirmed(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        assert wait_for(lambda: "message" in oa.brain.names())  # her ears and brain started on the clip so far
        time.sleep(0.6)  # her brain has answered and her voice is ready: still held
        assert "protect" not in oa.brain.names()
        assert history(client) == []
        assert turn.result is None
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": True}
        events = parse(turn.join().text)
        assert events[0] == ("transcript", {"text": "What is my dog's name?"})
        assert "sentence" in names(events) and events[-1][0] == "done"
        assert wait_for(lambda: "protect" in oa.brain.names())
        assert history(client)[0] == ("user", "What is my dog's name?")
        # nothing is held any more
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": False}


def test_he_went_on_closing_the_held_stream_drops_the_turn_without_a_trace(oa, served):
    url, app = served
    with httpx.Client(base_url=url, headers=AUTH, timeout=10) as http:
        got = []
        with http.stream("POST", "/audio/stream", json=provisional()) as r:
            assert r.status_code == 200
            assert wait_for(lambda: "message" in oa.brain.names())
            time.sleep(0.3)
        # the iPhone closed it: he went on
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is None, 2.0)
        assert wait_for(lambda: "interrupt" in oa.brain.names())
        interrupts = [d for e, d in oa.brain.events if e == "interrupt"]
        assert all("heard" not in d for d in interrupts)  # nothing of hers went out: her brain drops the turn
        assert "protect" not in oa.brain.names()
        assert got == [] and http.get("/chat/history").json()["turns"] == []
        assert http.post("/talk/confirm", json={"session_id": "s1"}).json() == {"confirmed": False}
        # his whole clip comes next and is an ordinary turn; the next message carries no cut of a dropped turn
        whole = parse(http.post("/audio/stream", json={**provisional(), "provisional": False}).text)
        assert whole[0][0] == "transcript" and whole[-1][0] == "done"
        assert not [d for e, d in oa.brain.events if e == "message"][-1].get("my_partial")


def test_a_held_turn_not_confirmed_in_time_ends_with_nothing_sent(oa, log_dir, monkeypatch):
    monkeypatch.setattr(streaming, "HOLD_S", 0.5)
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/audio/stream", json=provisional(), headers=AUTH)
        assert r.status_code == 200 and parse(r.text) == []
        assert "protect" not in oa.brain.names() and history(client) == []


def test_a_newer_provisional_clip_replaces_the_older(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        first = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        assert wait_for(lambda: oa.brain.names().count("message") == 1)
        second = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        assert wait_for(lambda: oa.brain.names().count("message") == 2)
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": True}
        events = parse(second.join().text)
        assert events[-1][0] == "done"
        first.join()
        assert [role for role, _ in history(client)].count("user") == 1


def test_confirm_needs_the_key(client):
    assert client.post("/talk/confirm", json={"session_id": "s1"}).status_code == 401
