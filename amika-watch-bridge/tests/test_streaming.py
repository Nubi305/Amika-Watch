"""Streamed talk and barge-in (bridge/streaming.py, LiveOpenAmika.talk_stream) against the fakes of her brain,
speech gateway and voice server. Every time here is against fake services, not measured on a real OpenAmika.
"""
from __future__ import annotations

import base64
import json
import socket
import threading
import time
import warnings

import httpx
import pytest

from bridge import interruption
from bridge.openamika import DID_NOT_HEAR, FALLBACK_TEXT
from bridge.openamika_live import NO_REPLY_TEXT
from bridge.streaming import INTERRUPTED_MARK
from care_fakes import CARE, FakeScreen
from conftest import API_KEY, read_log
from fakes.brain import THOUGHT
from fakes.voice import seconds_for
from test_openamika_live import AUTH, CONTEXT, body, expected_samples, host, live_client, oa, wait_for  # noqa: F401

SAMPLES = lambda sentence: base64.b64decode(sentence["audio_base64"]).__len__() // 2  # noqa: E731


def parse(raw: str) -> list[tuple[str, dict]]:
    """Server-sent events as (event, data); comment lines (keep-alives) are skipped, as a client does."""
    out = []
    for block in raw.replace("\r\n", "\n").split("\n\n"):
        event, data = "", []
        for line in block.split("\n"):
            if line.startswith("event:"):
                event = line[6:].strip()
            elif line.startswith("data:"):
                data.append(line[5:].lstrip())
        if event:
            out.append((event, json.loads("\n".join(data))))
    return out


def stream(client, text: str, session: str = "s1", path: str = "/talk/stream") -> list[tuple[str, dict]]:
    r = client.post(path, json=body(text, session), headers=AUTH)
    assert r.status_code == 200, r.text
    assert r.headers["content-type"].startswith("text/event-stream")
    return parse(r.text)


def names(events) -> list[str]:
    return [event for event, _ in events]


def history(client) -> list[tuple[str, str]]:
    return [(t["role"], t["text"]) for t in client.get("/chat/history", headers=AUTH).json()["turns"]]


class Background:
    """A request made from another thread, so a second one can cut in."""

    def __init__(self, call):
        self.result, self.elapsed = None, None

        def run():
            started = time.monotonic()
            self.result = call()
            self.elapsed = time.monotonic() - started

        self.thread = threading.Thread(target=run, daemon=True)
        self.thread.start()

    def join(self, timeout: float = 10.0):
        self.thread.join(timeout)
        assert not self.thread.is_alive(), "the request never came back"
        return self.result


# ------------------------------------------------------------------------------------------------ the stream
def test_mock_bridge_streams_the_same_events(client, auth):
    r = client.post("/talk/stream", json=body("Hello"), headers=auth)
    events = parse(r.text)
    assert names(events) == ["status", "text", "status", "sentence", "done"]
    assert events[0][1] == {"phase": "thinking", "detail": ""} and events[2][1]["phase"] == "speaking"
    sentence, done = events[3][1], events[4][1]
    assert sentence["index"] == 0 and sentence["text"] == events[1][1]["delta"] == done["text"]
    assert sentence["audio_base64"] and done["audio_base64"] is None and done["fallback"] is False
    assert history(client) == [("user", "Hello"), ("amika", done["text"])]


def test_stream_needs_the_key(client):
    for path in ("/talk/stream", "/audio/stream", "/talk/stop"):
        assert client.post(path, json=body("Hello")).status_code == 401


def test_say_turn_goes_out_sentence_by_sentence(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        events = stream(client, "Hello there")
        assert names(events) == ["status", "text", "status", "sentence", "sentence", "done"]
        first, second, done = events[3][1], events[4][1], events[5][1]
        assert (first["index"], first["text"]) == (0, "Hi!") and (second["index"], second["text"]) == (1, "You said: Hello there")
        assert first["emotion"] == "casual_smile" and first["avatar_state"] == "happy"
        # Each sentence carries its own 24 kHz mono PCM (the fake voice answers 44.1 kHz stereo).
        assert abs(SAMPLES(first) - expected_samples(["Hi!"])) <= 2
        assert abs(SAMPLES(second) - expected_samples(["You said: Hello there"])) <= 2
        assert done["text"] == "Hi! You said: Hello there" == "".join(d["delta"] for e, d in events if e == "text")
        assert done["audio_base64"] is None and done["error"] == "" and done["fallback"] is False
        assert done["emotion"] == "casual_smile" and done["audio_format"] == "pcm16_24k_mono"
        assert done["timing"]["brain_ms"] > 0 and done["timing"]["tts_ms"] > 0 and done["timing"]["first_audio_ms"] > 0
        # Her brain: kept once her first sentence went out, marked said after the last.
        assert wait_for(lambda: oa.brain.names() == ["message", "protect", "speech_done"])
        assert [q["text"] for q in oa.voice.requests] == ["【happy1】.Hi!", "【happy1】.You said: Hello there"]
        turn_id = oa.brain.events[0][1]["turn_id"]
        assert [q["turn_id"] for q in oa.voice.requests] == [f"{turn_id}-0", f"{turn_id}-1"]
        assert history(client) == [("user", "Hello there"), ("amika", "Hi! You said: Hello there")]
    log = read_log(log_dir)
    assert "Hello there" not in log and '"first_audio_ms"' in log


def test_say_and_think_never_sends_her_thoughts(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk/stream", json=body("please say and think"), headers=AUTH)
    events = parse(r.text)
    assert THOUGHT not in r.text and "我心想" not in r.text and "mode:" not in r.text
    sentences = [d for e, d in events if e == "sentence"]
    assert [s["text"] for s in sentences] == ["Oh, good question.", "Let me tell you about the sea.", "It is very deep."]
    assert [s["index"] for s in sentences] == [0, 1, 2]
    assert [s["emotion"] for s in sentences] == ["casual_surprise", "casual_happy", "intimate_caring"]
    assert all(s.get("audio_base64") for s in sentences)
    assert events[-1][0] == "done" and events[-1][1]["text"] == "Oh, good question. Let me tell you about the sea. It is very deep."
    assert all(d["detail"] == "" for e, d in events if e == "status")  # status lines are fixed words, never hers



def test_a_turn_in_pieces_streams_each_deep_done_in_order(oa, log_dir):
    """A turn may have several deep_done, each with the segments after the last (docs/OPENAMIKA_API.md, One turn).
    Each goes out in order, once, and the whole reply is what she said."""
    oa.brain.piece_s = 0.05
    client, _ = live_client(oa, log_dir)
    with client:
        events = parse(client.post("/talk/stream", json=body("Tell me about the sea, in pieces"), headers=AUTH).text)
        said = "Oh, good question. Let me tell you about the sea. It is very deep. And very old."
        sentences = [d for e, d in events if e == "sentence"]
        assert [s["text"] for s in sentences] == said.replace(". ", ".|").split("|")
        assert [s["index"] for s in sentences] == [0, 1, 2, 3] and all(s.get("audio_base64") for s in sentences)
        assert events[-1][0] == "done" and events[-1][1]["text"] == said and events[-1][1]["error"] == ""
        assert history(client)[-1] == ("amika", said)


def test_stop_in_a_turn_in_pieces_says_where_she_was(oa, log_dir):
    oa.voice.serial_s = 0.3
    oa.brain.piece_s = 0.05
    client, app = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "Tell me about the sea, in pieces"))
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is not None and len(live._in_flight.stream.spoken) == 2)
        played_ms = int((seconds_for("Oh, good question.") + 0.5 * seconds_for("Let me tell you about the sea.")) * 1000)
        client.post("/talk/stop", json={"session_id": "s1", "played_ms": played_ms}, headers=AUTH)
        events = turn.join()
        done = events[-1][1]
        assert done["error"] == "interrupted" and done["text"].startswith("Oh, good question. Let me tell")
        assert "It is very deep" not in done["text"] and "speech_done" not in oa.brain.names()
        client.post("/talk", json=body("Wait"), headers=AUTH)
        assert [d for e, d in oa.brain.events if e == "message"][-1]["my_partial"].startswith("Let me tell")

def test_first_voice_does_not_wait_for_the_whole_reply(oa, log_dir):
    """Time to her first sentence with voice. FAKE SERVICES (0.15 s per sentence, one at a time): not measured on
    a real OpenAmika."""
    oa.voice.serial_s = 0.15
    client, _ = live_client(oa, log_dir)
    line = "One. Two. Three. Four. Five."
    with client:
        started = time.monotonic()
        whole = client.post("/talk", json=body(line), headers=AUTH)
        whole_ms = (time.monotonic() - started) * 1000
        events = stream(client, line, "s2")
    assert whole.status_code == 200 and whole.json()["audio_base64"]
    done = events[-1][1]
    sentences = [d for e, d in events if e == "sentence"]
    assert len(sentences) == 6 and all(s.get("audio_base64") for s in sentences)
    first_ms = done["timing"]["first_audio_ms"]
    print(f"\nfirst voice (fake services, not measured on real OpenAmika): stream {first_ms:.0f} ms, whole reply {whole_ms:.0f} ms")
    assert first_ms < 450 < 900 < whole_ms  # one sentence's voice, not six
    assert first_ms < done["timing"]["tts_ms"]


def test_a_voice_failure_mid_reply_turns_her_voice_off_for_the_rest(oa, log_dir):
    oa.voice.fail_when, oa.voice.serial_s = "Two", 0.05
    client, _ = live_client(oa, log_dir)
    with client:
        events = stream(client, "One. Two. Three.")
    sentences = [d for e, d in events if e == "sentence"]
    assert [s["text"] for s in sentences] == ["Hi!", "You said: One.", "Two.", "Three."]
    assert [bool(s.get("audio_base64")) for s in sentences] == [True, True, False, False]
    assert events[-1][1]["error"] == "tts_failed" and events[-1][1]["text"] == "Hi! You said: One. Two. Three."


def test_no_voice_server_still_streams_her_words(oa, log_dir):
    oa.host.stop(oa.voice_url)
    client, _ = live_client(oa, log_dir)
    with client:
        events = stream(client, "Hello")
    assert [bool(d.get("audio_base64")) for e, d in events if e == "sentence"] == [False, False]
    assert events[-1][1]["error"] == "tts_failed" and "first_audio_ms" not in events[-1][1]["timing"]
    assert wait_for(lambda: oa.brain.names() == ["message", "protect", "speech_done"])


def test_brain_down_broken_and_silent(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        assert stream(client, "please break")[-1] == ("error", {"error": "openamika_down", "fallback_text": FALLBACK_TEXT})
        silent = stream(client, "be silent")[-1]
        assert silent[0] == "done" and silent[1]["text"] == NO_REPLY_TEXT and silent[1]["error"] == "empty_reply"
        oa.host.stop(oa.brain_url)
        assert stream(client, "Hello")[-1] == ("error", {"error": "openamika_down", "fallback_text": FALLBACK_TEXT})
        # Nothing of hers went out in any of them. A turn that failed outright keeps no line here: the iPhone asks it
        # again through POST /talk, which writes the line itself (no duplicate). The turn that ended keeps his line.
        assert history(client) == [("user", "be silent")]
        assert client.get("/avatar-state", headers=AUTH).json()["state"] == "sad"


def test_care_rides_on_the_last_event_with_and_without_a_screen(oa, log_dir):
    # Crisis care (bridge/care_hook.py): a stand-in screen with bridge/crisis.py's contract. Nothing flagged: no card
    # (`care` absent or null: the reply's schema carries the key since the crisis piece merged). The real screen on
    # these paths: tests/test_care_on_every_path.py.
    client, _ = live_client(oa, log_dir)
    state = client.app.state.ctx.state
    with client:
        assert stream(client, "Hello")[-1][1].get("care") is None
        screen = state["crisis_screen"] = FakeScreen(word="dog")
        done = stream(client, "I love my dog")[-1]
        assert done[0] == "done" and done[1]["care"] == CARE and done[1]["text"]       # her reply is not changed
        assert stream(client, "Hello")[-1][1].get("care") is None
        audio = {"session_id": "s1", "audio_base64": base64.b64encode(b"\x01\x00" * 12_000).decode(), "context": CONTEXT}
        heard = parse(client.post("/audio/stream", json=audio, headers=AUTH).text)[-1]  # "What is my dog's name?"
        assert heard[0] == "done" and heard[1]["care"] == CARE
        assert [(t.finished, t.cancelled) for t in screen.turns] == [(1, 1)] * 3
        state["crisis_screen"] = FakeScreen(word="break")
        failed = stream(client, "please break")[-1]                                    # her brain fails: still screened
        assert failed == ("error", {"error": "openamika_down", "fallback_text": FALLBACK_TEXT, "care": CARE})
        state["crisis_screen"] = FakeScreen(word="dog", breaks=True)                   # a broken guard costs nothing
        done = stream(client, "I love my dog")[-1]
        assert done[0] == "done" and done[1].get("care") is None
        state["crisis_screen"] = FakeScreen(word="dog", off=True)                      # the card is off in Settings
        assert stream(client, "I love my dog")[-1][1].get("care") is None
    state.pop("crisis_screen", None)


def test_audio_stream_says_what_it_heard_first(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    audio = {"session_id": "s1", "audio_base64": base64.b64encode(b"\x01\x00" * 12_000).decode(), "context": CONTEXT}
    with client:
        r = client.post("/audio/stream", json=audio, headers=AUTH)
        events = parse(r.text)
        assert events[0] == ("transcript", {"text": "What is my dog's name?"})
        done = events[-1][1]
        assert events[-1][0] == "done" and done["transcript"] == "What is my dog's name?" and done["timing"]["stt_ms"] > 0
        assert history(client)[0] == ("user", "What is my dog's name?")
        assert oa.gateway.uploads[-1]["rate"] == 24_000   # no audio_format: an older app, 24 kHz
        # D-47: a 16 kHz upload reaches speech to text as 16 kHz, and its 16 s cap counts at that rate.
        slow = {**audio, "audio_format": "pcm16_16k_mono"}
        assert parse(client.post("/audio/stream", json=slow, headers=AUTH).text)[0][0] == "transcript"
        assert oa.gateway.uploads[-1]["rate"] == 16_000
        too_long = {**slow, "audio_base64": base64.b64encode(b"\x01\x00" * (16_000 * 16 + 1)).decode()}
        assert client.post("/audio/stream", json=too_long, headers=AUTH).status_code == 413
        oa.gateway.transcript = ""
        nothing = parse(client.post("/audio/stream", json=audio, headers=AUTH).text)
        assert nothing[-1][1]["text"] == DID_NOT_HEAR and nothing[-1][1]["error"] == "stt_empty"
        oa.gateway.asr_status = 500
        assert parse(client.post("/audio/stream", json=audio, headers=AUTH).text) == [
            ("error", {"error": "openamika_down", "fallback_text": FALLBACK_TEXT})]
        assert client.post("/audio/stream", json={**audio, "audio_base64": "!!!"}, headers=AUTH).status_code == 400
        assert client.post("/audio/stream", json={**audio, "audio_base64": base64.b64encode(b"abc").decode()}, headers=AUTH).status_code == 400


def test_helper_jobs_and_parked_calls_show_up_while_she_works(oa, log_dir, monkeypatch):
    """`tool`, `approval` and the "tool" status line. Her brain's control API is faked by MockBrainTools' data
    behind a live-mode name; the job's own arguments and her reasoning never go out."""
    import bridge.streaming as streaming
    from bridge.openamika_tools import MockBrainTools

    class Tools(MockBrainTools):
        mode = "live"

    monkeypatch.setattr(streaming, "TOOLS_POLL_S", 0.05)
    tools = Tools()
    tools.pending, tools.jobs = [], [j for j in tools.jobs if j["job"] == "j-done"]
    oa.brain.step_s = 0.3
    client, app = live_client(oa, log_dir)
    with client:
        app.state.ctx.state["brain_tools"] = tools
        # Not "find me a cafe": "find me ..." is a web search the Bridge answers itself (bridge/eyes/grammar.py)
        turn = Background(lambda: stream(client, "help me pick a quiet cafe"))
        assert wait_for(lambda: oa.brain.names() == ["message"])
        time.sleep(0.1)  # the first look is the baseline: what was there before is not repeated
        tools.jobs.append({"server": "hermes", "job": "j-new", "task": "Find three quiet cafes", "state": "running",
                           "step": "Reading reviews", "pending": None, "started": time.time(), "updated": time.time(),
                           "result": None, "error": None})
        tools.pending.append({"id": "p9", "ts": time.time(), "server": "gmail", "tool": "send_email",
                              "arguments": {"to": "sam@example.com", "subject": "Dinner", "body": "7 works for me."}})
        events = turn.join()
    tool = [d for e, d in events if e == "tool"]
    assert tool == [{"job_id": "j-new", "server": "hermes", "state": "running", "line": "Reading reviews"}]
    assert {"phase": "tool", "detail": "Reading reviews"} in [d for e, d in events if e == "status"]
    approvals = [d for e, d in events if e == "approval"]
    assert len(approvals) == 1 and approvals[0]["source"] == "openamika_call" and approvals[0]["id"]
    assert "j-done" not in json.dumps(events) and events[-1][0] == "done" and events[-1][1]["error"] == ""


# ------------------------------------------------------------------------------------------------ barge-in
def test_a_second_turn_does_not_wait_behind_the_first(oa, log_dir):
    """He talks over her while her brain is still working: the first turn gives way at once."""
    client, app = live_client(oa, log_dir)
    with client:
        first = Background(lambda: client.post("/talk", json=body("please stall"), headers=AUTH))
        assert wait_for(lambda: oa.brain.names() == ["message"])
        started = time.monotonic()
        second = client.post("/talk", json=body("Hello again", "s2"), headers=AUTH)
        waited = time.monotonic() - started
        gone = first.join().json()
    assert second.status_code == 200 and second.json()["text"] == "Hi! You said: Hello again"
    assert waited < 1.0, f"the second turn waited {waited:.2f} s"  # TALK_TIMEOUT_S is 10 s here
    assert gone["error"] == "interrupted" and gone["fallback"] is True and gone["text"] == ""
    # Her brain got the new message while the old turn was unprotected: that is its cancel (PROTOCOL 1.3).
    assert [e for e in oa.brain.names() if e == "message"] == ["message", "message"]
    assert [t.text for t in oa.brain.history] == ["Hello again"] and "my_partial" not in oa.brain.events[1][1]


def test_a_streamed_turn_gives_way_to_the_next_one(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        first = Background(lambda: stream(client, "please stall"))
        assert wait_for(lambda: oa.brain.names() == ["message"])
        started = time.monotonic()
        second = stream(client, "Hello again", "s2")
        waited = time.monotonic() - started
        gone = first.join()
    assert second[-1][1]["text"] == "Hi! You said: Hello again" and waited < 1.0
    assert gone[-1][0] == "done" and gone[-1][1]["error"] == "interrupted" and gone[-1][1]["text"] == ""


def test_stop_ends_the_turn_within_500_ms(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "please stall"))
        assert wait_for(lambda: oa.brain.names() == ["message"])
        started = time.monotonic()
        stop = client.post("/talk/stop", json={"session_id": "s1"}, headers=AUTH)
        events = turn.join()
        took = time.monotonic() - started
        assert stop.json() == {"stopped": True, "state": "in_flight"}
        assert took < 0.5, f"Stop took {took * 1000:.0f} ms"
        assert events[-1][0] == "done" and events[-1][1]["error"] == "interrupted"
        assert history(client) == [("user", "please stall")]  # nothing of hers was heard
        # Another session's Stop, or a Stop with nothing in flight, stops nothing.
        assert client.post("/talk/stop", json={"session_id": "s1"}, headers=AUTH).json() == {"stopped": False, "state": "none"}
        # The next turn is answered at once; nothing was protected, so there is no cut to tell her about.
        assert stream(client, "Hello")[-1][1]["text"] == "Hi! You said: Hello"
        assert "my_partial" not in oa.brain.events[1][1]


def test_stop_mid_voice_drops_the_rest_and_tells_her_where_she_was(oa, log_dir):
    oa.voice.serial_s = 0.3
    client, app = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "The quick brown fox jumps over. Two. Three. Four."))
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is not None and len(live._in_flight.stream.spoken) == 2)  # two went out
        assert "protect" in oa.brain.names()
        started = time.monotonic()
        # The Watch had played 1.1 s of her voice: "Hi!" (0.26 s) and most of the next sentence.
        played_ms = int((seconds_for("Hi!") + 0.75 * seconds_for("You said: The quick brown fox jumps over.")) * 1000)
        stop = client.post("/talk/stop", json={"session_id": "s1", "played_ms": played_ms}, headers=AUTH)
        events = turn.join()
        took = time.monotonic() - started
        assert stop.json()["state"] == "in_flight" and took < 0.5, f"Stop took {took * 1000:.0f} ms"
        sentences = [d for e, d in events if e == "sentence"]
        assert 1 <= len(sentences) < 5  # the rest of her voice never went out
        done = events[-1][1]
        assert done["error"] == "interrupted" and done["text"] == "Hi! You said: The quick brown fox"
        assert history(client) == [("user", "The quick brown fox jumps over. Two. Three. Four."),
                                   ("amika", f"Hi! You said: The quick brown fox {INTERRUPTED_MARK}")]
        assert "speech_done" not in oa.brain.names()  # she did not finish saying it
        client.post("/talk", json=body("Wait"), headers=AUTH)
        message = [d for e, d in oa.brain.events if e == "message"][-1]
        assert message["my_partial"] == "The quick brown fox"  # brain/PROTOCOL.md: where she was cut off
        client.post("/talk", json=body("And then"), headers=AUTH)
        assert "my_partial" not in [d for e, d in oa.brain.events if e == "message"][-1]  # once


def test_stop_while_the_watch_is_still_playing_a_reply_that_already_went_out(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        events = stream(client, "Tell me about the sea please")
        assert events[-1][1]["error"] == ""
        assert client.post("/talk/stop", json={"session_id": "other", "played_ms": 100}, headers=AUTH).json()["state"] == "none"
        stop = client.post("/talk/stop", json={"session_id": "s1", "played_ms": 300}, headers=AUTH)
        assert stop.json() == {"stopped": True, "state": "playing"}
        assert history(client)[-1] == ("amika", f"Hi! {INTERRUPTED_MARK}")
        assert client.post("/talk/stop", json={"session_id": "s1", "played_ms": 300}, headers=AUTH).json()["state"] == "none"
        client.post("/talk", json=body("Wait"), headers=AUTH)
        assert [d for e, d in oa.brain.events if e == "message"][-1]["my_partial"] == "You said: Tell me"
        # A Stop after she had finished (everything played) is not an interruption.
        stream(client, "Hello", "s3")
        assert client.post("/talk/stop", json={"session_id": "s3", "played_ms": 60_000}, headers=AUTH).json()["state"] == "none"


def interrupts(oa) -> list[dict]:
    return [d for e, d in oa.brain.events if e == "interrupt"]


def test_a_stop_while_she_thinks_tells_her_brain_at_once_so_her_model_stops(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "please stall"))
        assert wait_for(lambda: oa.brain.names() == ["message"])
        turn_id = [d for e, d in oa.brain.events if e == "message"][0]["turn_id"]
        assert client.post("/talk/stop", json={"session_id": "s1", "played_ms": 0}, headers=AUTH).json()["state"] == "in_flight"
        turn.join()
        assert wait_for(lambda: interrupts(oa) == [{"turn_id": turn_id}, {"turn_id": turn_id}])  # no `heard`: not protected


def test_a_stop_mid_voice_tells_her_brain_what_he_heard(oa, log_dir):
    oa.voice.serial_s = 0.3
    client, app = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "The quick brown fox jumps over. Two. Three. Four."))
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is not None and len(live._in_flight.stream.spoken) == 2)
        played_ms = int((seconds_for("Hi!") + 0.75 * seconds_for("You said: The quick brown fox jumps over.")) * 1000)
        client.post("/talk/stop", json={"session_id": "s1", "played_ms": played_ms}, headers=AUTH)
        turn.join()
        assert wait_for(lambda: any("heard" in d for d in interrupts(oa)))
        told = [d for d in interrupts(oa) if "heard" in d]
        assert told[0]["heard"] == "Hi! You said: The quick brown fox" and told[0]["my_partial"] == "The quick brown fox"


def test_a_stop_just_after_the_stream_closed_places_the_cut_by_what_was_played(oa, served):
    """The Mac closes the stream and sends its Stop with played_ms; the close can arrive first."""
    url, app = served
    oa.voice.serial_s = 0.3
    with httpx.Client(base_url=url, headers=AUTH, timeout=10) as http:
        with http.stream("POST", "/talk/stream", json=body("One. Two. Three. Four. Five.")) as r:
            sentences = 0
            for line in r.iter_lines():
                if line.startswith("event: sentence"):
                    sentences += 1
                    if sentences == 2:
                        break  # closed before the Stop
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is None, 2.0)
        assert wait_for(lambda: any("heard" in d for d in interrupts(oa)))
        played_ms = int((seconds_for("Hi!") + seconds_for("You said: One.")) * 1000) + 50
        stop = http.post("/talk/stop", json={"session_id": "s1", "played_ms": played_ms}).json()
        assert stop == {"stopped": True, "state": "placed"}
        assert wait_for(lambda: [d for d in interrupts(oa) if "heard" in d][-1]["heard"] == "Hi! You said: One.")
        turns = http.get("/chat/history").json()["turns"]
        assert turns[-1]["text"] == f"Hi! You said: One. {INTERRUPTED_MARK}"
        assert http.post("/talk/stop", json={"session_id": "s1", "played_ms": 100}).json()["state"] == "none"  # once


def test_an_openamika_brain_without_the_interrupt_event_still_gets_her_last_words_on_the_next_message(oa, log_dir):
    oa.brain.sio.handlers["/"].pop("interrupt")  # OpenAmika on a PC has no such event: it is ignored there
    oa.voice.serial_s = 0.3
    client, app = live_client(oa, log_dir)
    with client:
        turn = Background(lambda: stream(client, "The quick brown fox jumps over. Two. Three. Four."))
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is not None and len(live._in_flight.stream.spoken) == 2)
        played_ms = int((seconds_for("Hi!") + 0.75 * seconds_for("You said: The quick brown fox jumps over.")) * 1000)
        assert client.post("/talk/stop", json={"session_id": "s1", "played_ms": played_ms}, headers=AUTH).json()["state"] == "in_flight"
        assert turn.join()[-1][1]["error"] == "interrupted"
        assert interrupts(oa) == []
        answer = client.post("/talk", json=body("Wait"), headers=AUTH).json()
        assert answer["text"] == "Hi! You said: Wait"  # the link to her brain is unharmed
        assert [d for e, d in oa.brain.events if e == "message"][-1]["my_partial"] == "The quick brown fox"


def test_a_scheduled_note_gives_way_to_him(oa, log_dir):
    from bridge.openamika import OpenAmikaDown

    client, app = live_client(oa, log_dir)
    # The note would take 30 s: only his Talk can end it. It took 0.5 s, and once a loaded check_all run let the note
    # finish before the Talk arrived (F-build-32).
    oa.brain.inject_delay_s = 30.0
    with client:
        live = app.state.ctx.openamika
        note = Background(lambda: _outcome(client.portal.call, live.inject, "Remind him to drink water", ""))
        assert wait_for(lambda: "inject" in oa.brain.names())
        started = time.monotonic()
        assert client.post("/talk", json=body("Hello"), headers=AUTH).json()["text"] == "Hi! You said: Hello"
        assert isinstance(note.join(), OpenAmikaDown)
        assert time.monotonic() - started < 15  # the Talk ended the note; it did not run its 30 s out


def _outcome(call, *args):
    try:
        return call(*args)
    except Exception as exc:
        return exc


# ------------------------------------------------------------------------------------------------ a real socket
@pytest.fixture
def served(oa, log_dir):
    """The app under uvicorn on a real port: the only way to see events arrive one by one and a client hang up."""
    import uvicorn

    client, app = live_client(oa, log_dir)
    client.close()
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        server = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=port, log_level="warning"))
    thread = threading.Thread(target=server.run, daemon=True)
    thread.start()
    assert wait_for(lambda: server.started)
    yield f"http://127.0.0.1:{port}", app
    server.should_exit = True
    thread.join(5)


def test_events_arrive_as_they_happen_and_hanging_up_is_an_interruption(oa, served):
    url, app = served
    oa.voice.serial_s = 0.3
    arrivals = []
    with httpx.Client(base_url=url, headers=AUTH, timeout=10) as http:
        started = time.monotonic()
        with http.stream("POST", "/talk/stream", json=body("One. Two. Three. Four. Five.")) as r:
            assert r.status_code == 200
            for line in r.iter_lines():
                if line.startswith("event:"):
                    arrivals.append((line[6:].strip(), time.monotonic() - started))
                if line.startswith("event: sentence"):
                    time.sleep(0.2)  # he hears most of "Hi!" (0.26 s)
                    break  # the iPhone closes the stream on a Stop
        hung_up = time.monotonic()
        first_sentence = arrivals[-1][1]
        assert first_sentence < 1.0  # six sentences at 0.3 s each would be 1.8 s
        live = app.state.ctx.openamika
        assert wait_for(lambda: live._in_flight is None, 2.0)
        noticed = time.monotonic() - hung_up
        assert noticed < 0.5, f"the Bridge took {noticed * 1000:.0f} ms to give the turn up"
        # The next turn is not held up, and her brain is told she was cut off.
        answer = http.post("/talk", json=body("Wait", "s2"))
        assert answer.json()["text"] == "Hi! You said: Wait"
        assert [d for e, d in oa.brain.events if e == "message"][-1].get("my_partial")
        turns = http.get("/chat/history").json()["turns"]
        assert INTERRUPTED_MARK in turns[1]["text"] and turns[1]["role"] == "amika"


# ------------------------------------------------------------------------------------------------ where she was
def test_anchor_is_a_few_words_at_the_cut():
    line = "I went to the library yesterday and saw a book"
    assert interruption.anchor(line, 1.0) == "and saw a book"
    assert interruption.anchor(line, 0.5) == "went to the library"
    assert interruption.anchor(line, 0.0) == "I went to the"
    assert interruption.anchor("Hi!", 0.5) == "Hi!"
    assert interruption.anchor("我昨天去了图书馆", 1.0) == "了图书馆"
    assert interruption.anchor("", 0.5) == ""


def test_the_cut_from_what_the_watch_played_or_from_the_clock():
    spoken = [interruption.Spoken("One two three four.", 2.0, 100.0), interruption.Spoken("Five six seven eight.", 2.0, 100.1)]
    assert interruption.anchor_at(spoken, 0, played_ms=1000) == "One two three four."
    assert interruption.heard(spoken, 0, played_ms=1000) == "One two"
    assert interruption.heard(spoken, 0, played_ms=3000) == "One two three four. Five six"
    assert interruption.heard(spoken, 0, played_ms=99_000) == "One two three four. Five six seven eight."
    # No word from the Watch: the second sentence starts when the first has played (102.0), not when it was sent.
    assert interruption.heard(spoken, 101.0) == "One two"
    assert interruption.heard(spoken, 103.0) == "One two three four. Five six"
    assert interruption.heard(spoken, 100.0) == "" and interruption.anchor_at(spoken, 100.0) == "One two three four."
    assert interruption.playing_until(spoken) == 104.0
    assert interruption.anchor_at([], 5.0) == "" and interruption.heard([], 5.0) == ""
    assert interruption.duration_of("x", 48_000) == 1.0 and interruption.duration_of("x" * 30, 0) == 2.0
