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

WAIT_S = 600.0  # R-97200: waits poll for their event, bounded at 600 s


def waiting_confirms(live) -> int:
    """How many held turns wait for their confirm (LiveOpenAmika._confirm_when_held's task)."""
    return sum(1 for t in list(live._brain_tells) if not t.done() and t.get_coro().__name__ == "confirm")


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


def test_her_brain_is_told_the_turn_is_provisional_and_an_ordinary_turn_is_not(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        assert wait_for(lambda: "message" in oa.brain.names())
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": True}
        turn.join()
        parse(client.post("/audio/stream", json={**provisional(), "provisional": False}, headers=AUTH).text)
    messages = [d for e, d in oa.brain.events if e == "message"]
    assert messages[0].get("provisional") is True and "provisional" not in messages[1]


def test_the_crisis_screen_runs_on_a_provisional_turn_at_once_and_its_care_rides_on_the_confirmed_turn(oa, log_dir):
    """The lead's must: the screen starts on the clip so far, before the confirm; a flagged provisional turn, once
    confirmed, carries its care like any flagged turn. bridge/crisis.py is called, not changed (a stand-in here)."""
    from care_fakes import CARE, FakeScreen

    client, _ = live_client(oa, log_dir)
    state = client.app.state.ctx.state
    screen = state["crisis_screen"] = FakeScreen(word="dog")  # "What is my dog's name?"
    try:
        with client:
            turn = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
            assert wait_for(lambda: len(screen.turns) == 1)  # screened at once, while held
            assert "protect" not in oa.brain.names() and turn.result is None
            client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH)
            done = parse(turn.join().text)[-1]
            assert done[0] == "done" and done[1]["care"] == CARE and done[1]["text"]
            assert screen.turns[0].finished == 1
    finally:
        state.pop("crisis_screen", None)


def test_a_dropped_provisional_turn_cancels_its_screening_and_shows_no_care(oa, served):
    from care_fakes import FakeScreen

    url, app = served
    state = app.state.ctx.state
    screen = state["crisis_screen"] = FakeScreen(word="dog")
    try:
        with httpx.Client(base_url=url, headers=AUTH, timeout=10) as http:
            with http.stream("POST", "/audio/stream", json=provisional()) as r:
                assert r.status_code == 200
                assert wait_for(lambda: len(screen.turns) == 1 and "message" in oa.brain.names())
            assert wait_for(lambda: screen.turns[0].cancelled == 1, 3.0)  # he went on: the screening is let go
            assert screen.turns[0].finished == 0 and http.get("/chat/history").json()["turns"] == []
    finally:
        state.pop("crisis_screen", None)


def test_a_confirmed_held_turn_is_counted_with_its_own_turn_id(oa, log_dir):
    """The lead's review 4: her brain takes only a confirm naming the held turn; the held message carries no count."""
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        live = client.app.state.ctx.openamika
        assert wait_for(lambda: "message" in oa.brain.names(), WAIT_S)
        assert wait_for(lambda: waiting_confirms(live) == 1, WAIT_S)  # the held turn waits for its confirm
        assert oa.brain.counts == []  # not counted while held
        held = [d for e, d in oa.brain.events if e == "message"][0]
        assert held.get("provisional") is True and "person_turn" not in held
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": True}
        turn.join()
        assert wait_for(lambda: oa.brain.counts)
    assert oa.brain.counts == [{"n": 1, "confirms": held["turn_id"]}]


def test_a_held_turn_never_confirmed_is_not_counted(oa, log_dir, monkeypatch):
    monkeypatch.setattr(streaming, "HOLD_S", 0.5)
    from bridge import openamika_live
    monkeypatch.setattr(openamika_live, "HELD_CONFIRM_S", 0.5)
    client, _ = live_client(oa, log_dir)
    with client:
        live = client.app.state.ctx.openamika
        client.post("/audio/stream", json=provisional(), headers=AUTH)
        assert wait_for(lambda: "message" in oa.brain.names(), WAIT_S)
        assert wait_for(lambda: waiting_confirms(live) == 0, WAIT_S)  # its confirm wait has run out
    assert oa.brain.counts == []


def test_plain_talk_ends_a_held_turn_so_a_late_confirm_confirms_nothing(oa, log_dir):
    """The lead's review 5 (SHOULD): a plain /talk (and /audio, which goes through it) releases the held turn."""
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: client.post("/audio/stream", json=provisional(), headers=AUTH))
        assert wait_for(lambda: "message" in oa.brain.names(), WAIT_S)
        assert client.post("/talk", json={"session_id": "s1", "text": "Never mind that", "context": CONTEXT},
                           headers=AUTH).status_code == 200
        assert client.post("/talk/confirm", json={"session_id": "s1"}, headers=AUTH).json() == {"confirmed": False}
        assert "done" not in names(parse(turn.join().text))  # the held turn ended with nothing sent
    assert [role for role, _ in history(client)].count("user") == 1
