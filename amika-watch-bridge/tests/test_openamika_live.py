"""The live OpenAmika client against fakes of her brain, speech gateway and voice server (tests/fakes).

None of this has run against a real OpenAmika; the fakes follow its source at eaf2a641.
"""
from __future__ import annotations

import asyncio
import base64
import re
import time
from types import SimpleNamespace

import numpy as np
import pytest
from fastapi.testclient import TestClient

from bridge.app import create_app
from bridge.audio import SAMPLE_RATE, leading_silence_s
from bridge.config import load_settings
from bridge.logging_setup import setup_logging
from bridge.openamika import DID_NOT_HEAR, FALLBACK_TEXT, THINKING_TEXT
from bridge.openamika_live import NO_REPLY_TEXT, LiveOpenAmika
from bridge.storage import Storage
from conftest import API_KEY, NOW, read_log
from fakes import FakeBrain, FakeGateway, FakeVoice, ServerHost
from fakes.brain import THOUGHT
from fakes.host import free_port
from fakes.voice import seconds_for

AUTH = {"X-API-Key": API_KEY}
CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


def body(text: str, session: str = "s1") -> dict:
    return {"session_id": session, "text": text, "context": CONTEXT}


@pytest.fixture(scope="module")
def host():
    h = ServerHost()
    yield h
    h.close()


@pytest.fixture
def oa(host):
    """A running fake OpenAmika: brain, speech gateway and voice server, each on its own port."""
    brain, gateway, voice = FakeBrain(), FakeGateway(), FakeVoice()
    env = SimpleNamespace(host=host, brain=brain, gateway=gateway, voice=voice, storages=[],
                          brain_url=host.start(brain.app, before_stop=brain.drop_everyone),
                          base_url=host.start(gateway.app),
                          voice_url=host.start(voice.app, before_stop=voice.drop_everyone))
    yield env
    for url in (env.brain_url, env.base_url, env.voice_url):
        if host.running(url):
            host.stop(url)
    for storage in env.storages:
        storage.close()


def live_settings(oa, log_dir, **extra):
    return load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "OPENAMIKA_MODE": "live",
                          "OPENAMIKA_BASE_URL": oa.base_url, "OPENAMIKA_BRAIN_URL": oa.brain_url,
                          "OPENAMIKA_TTS_URL": oa.voice_url, "TALK_TIMEOUT_S": "10", **extra})


def live_client(oa, log_dir, settings=None, **client_args):
    """The Bridge app in live mode. One `with TestClient` block keeps one event loop, as uvicorn does."""
    settings = settings or live_settings(oa, log_dir)
    logger = setup_logging(log_dir, [settings.api_key], to_stdout=False)
    openamika = None
    if client_args:
        openamika = LiveOpenAmika(settings.openamika_base_url, settings.openamika_brain_url, settings.openamika_tts_url,
                                  settings.openamika_tts_character, logger, talk_timeout_s=settings.talk_timeout_s,
                                  **client_args)
    storage = Storage(None)
    oa.storages.append(storage)
    app = create_app(settings, openamika=openamika, logger=logger, now=lambda: NOW, storage=storage)
    return TestClient(app), app


def pcm_of(reply: dict) -> np.ndarray:
    return np.frombuffer(base64.b64decode(reply["audio_base64"]), dtype="<i2")


def expected_samples(sentences: list[str]) -> int:
    return sum(round(seconds_for(s) * SAMPLE_RATE) for s in sentences)


def wait_for(condition, timeout: float = 5.0) -> bool:
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if condition():
            return True
        time.sleep(0.02)
    return condition()


# ------------------------------------------------------------------------------------------------ full turns
def test_say_turn_text_voice_and_emotion(oa, log_dir):
    client, app = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert r.status_code == 200, r.text
    reply = r.json()
    assert reply["text"] == "Hi! You said: Hello there" and reply["fallback"] is False and reply["error"] == ""
    assert reply["emotion"] == "casual_smile" and reply["avatar_state"] == "happy"
    assert reply["audio_format"] == "pcm16_24k_mono"
    # Two sentences, each 44.1 kHz stereo from the voice server, now 24 kHz mono 16-bit, in order.
    assert abs(len(pcm_of(reply)) - expected_samples(["Hi!", "You said: Hello there"])) <= 4

    message = oa.brain.events[0][1]
    assert message["text"] == "Hello there" and message["channel"] == "" and message["voice"] is True
    assert message["turn_id"].startswith("watch-") and "Apple Watch" in message["context"]
    turn_id = message["turn_id"]
    requests = oa.voice.requests
    assert [q["text"] for q in requests] == ["【happy1】.Hi!", "【happy1】.You said: Hello there"]
    assert [q["turn_id"] for q in requests] == [f"{turn_id}-0", f"{turn_id}-1"]
    assert all(q["character_id"] == "MekaHime_Amika" and q["audio_format"] == "wav" and q["language"] == "English"
               for q in requests)


def test_protect_then_speech_done_after_the_reply(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert oa.brain.names() == ["message", "protect", "speech_done"]
    assert oa.brain.events[2][1] == {"turn_id": oa.brain.events[0][1]["turn_id"]}
    assert oa.brain.history[-1].archived  # protected + complete + speech_done: she keeps it


def test_think_mode_reply_comes_from_the_deep_and_her_thoughts_stay_hers(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Should I go? think it over"), headers=AUTH).json()
    assert reply["text"] == "I thought about it. Yes." and reply["emotion"] == "serious_neutral"
    assert reply["avatar_state"] == "talking" and THOUGHT not in str(reply) and "我心想" not in str(reply)
    assert [q["text"] for q in oa.voice.requests] == ["【firm1】.I thought about it.", "【firm1】.Yes."]


def test_think_mode_filler_is_spoken_before_the_deep_reply(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("With a filler, think it over"), headers=AUTH).json()
    assert reply["text"] == "Hmm, let me see. I thought about it. Yes."
    assert [q["text"] for q in oa.voice.requests][0] == "【neutral1】.Hmm, let me see."


def test_say_and_think_speaks_the_quick_line_then_the_deep(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Tell me about the sea, say and think"), headers=AUTH).json()
    assert reply["text"] == "Oh, good question. Let me tell you about the sea. It is very deep."  # 【Laugh】 removed
    assert reply["emotion"] == "casual_happy" and reply["avatar_state"] == "happy"  # most of what she says
    assert THOUGHT not in reply["text"]
    assert [q["text"] for q in oa.voice.requests] == [
        "【surprise1】.Oh, good question.", "【happy2】.Let me tell you about the sea.", "【caring3】.It is very deep."]
    assert abs(len(pcm_of(reply)) - expected_samples(
        ["Oh, good question.", "Let me tell you about the sea.", "It is very deep."])) <= 6



def test_each_deep_done_of_a_turn_in_pieces_is_said_and_voiced_in_order(oa, log_dir):
    """A turn may have several deep_done, each with the segments after the last (docs/OPENAMIKA_API.md, One turn)."""
    oa.brain.piece_s = 0.05
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Tell me about the sea, in pieces"), headers=AUTH).json()
    assert reply["text"] == "Oh, good question. Let me tell you about the sea. It is very deep. And very old."
    assert [q["text"] for q in oa.voice.requests] == [
        "【surprise1】.Oh, good question.", "【happy2】.Let me tell you about the sea.", "【caring3】.It is very deep.",
        "【neutral1】.And very old."]
    assert abs(len(pcm_of(reply)) - expected_samples(
        ["Oh, good question.", "Let me tell you about the sea.", "It is very deep.", "And very old."])) <= 8

def test_deep_without_segments_is_parsed_from_her_tagged_text(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("The weather? raw only"), headers=AUTH).json()
    assert reply["text"] == "I miss the rain. It will come back."
    assert reply["emotion"] == "whisper_happy" and THOUGHT not in reply["text"]
    assert [q["text"].split("】")[0] for q in oa.voice.requests] == ["【neutral1", "【neutral1"]  # not in the fake's map


def test_brain_error_is_the_brain_down_fallback_and_nothing_is_kept(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("now break"), headers=AUTH)
    assert r.status_code == 503 and r.json()["text"] == FALLBACK_TEXT and r.json()["fallback"] is True
    assert oa.brain.names() == ["message"] and oa.voice.requests == []


def test_a_turn_with_no_words_says_so_instead_of_staying_silent(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("stay silent"), headers=AUTH)
    assert r.status_code == 200
    assert r.json()["text"] == NO_REPLY_TEXT and r.json()["fallback"] is True and r.json()["error"] == "empty_reply"
    assert oa.brain.names() == ["message"]  # nothing to protect or archive


# ------------------------------------------------------------------------------------------------ down, slow, back
def test_brain_down_gives_the_fallback_well_under_10_seconds(oa, log_dir):
    settings = live_settings(oa, log_dir, OPENAMIKA_BRAIN_URL=f"http://127.0.0.1:{free_port()}")
    client, _ = live_client(oa, log_dir, settings=settings)
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("Hello"), headers=AUTH)
        elapsed = time.monotonic() - started
        health = client.get("/health").json()
    assert r.status_code == 503 and r.json()["fallbackText"] == FALLBACK_TEXT
    assert elapsed < 10, elapsed
    assert health["openamika"] == "down"


def test_slow_brain_gets_the_apps_thinking_fallback_and_the_next_turn_still_works(oa, log_dir):
    settings = live_settings(oa, log_dir, TALK_TIMEOUT_S="1")
    client, _ = live_client(oa, log_dir, settings=settings)
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("please stall"), headers=AUTH)
        assert r.status_code == 503 and r.json()["text"] == THINKING_TEXT and time.monotonic() - started < 2.5
        r2 = client.post("/talk", json=body("Hello again"), headers=AUTH)
    assert r2.status_code == 200 and r2.json()["text"] == "Hi! You said: Hello again"
    assert "protect" not in oa.brain.names()[:2]  # the stalled turn was never protected


@pytest.mark.parametrize("graceful", [False, True], ids=["killed", "said-goodbye"])
def test_brain_restart_is_reconnected_on_the_next_call(oa, log_dir, graceful):
    client, app = live_client(oa, log_dir)
    with client:
        assert client.post("/talk", json=body("first"), headers=AUTH).status_code == 200
        oa.host.stop(oa.brain_url, graceful=graceful)
        down = client.post("/talk", json=body("second"), headers=AUTH)
        assert down.status_code == 503 and down.json()["fallbackText"] == FALLBACK_TEXT
        assert client.get("/health").json()["openamika"] == "down"
        again = FakeBrain()
        oa.host.start(again.app, port=int(oa.brain_url.rsplit(":", 1)[1]), before_stop=again.drop_everyone)
        r = client.post("/talk", json=body("third"), headers=AUTH)
        third_connects = again.connects
        r4 = client.post("/talk", json=body("fourth"), headers=AUTH)
    assert r.status_code == 200 and r.json()["text"] == "Hi! You said: third"
    assert r4.status_code == 200 and again.connects == third_connects == 1  # the link stays open between turns
    assert again.names() == ["message", "protect", "speech_done"] * 2
    assert app.state.ctx.openamika.brain.connects == 2


def test_a_send_that_fails_is_the_brain_down_fallback_not_a_crash(oa, log_dir, monkeypatch):
    import socketio

    async def broken_emit(self, *args, **kwargs):
        raise socketio.exceptions.BadNamespaceError("/ is not a connected namespace.")

    client, _ = live_client(oa, log_dir)
    with client:
        assert client.get("/health").json()["openamika"] == "up"  # the link is open
        monkeypatch.setattr(socketio.AsyncClient, "emit", broken_emit)
        r = client.post("/talk", json=body("Hello"), headers=AUTH)
    assert r.status_code == 503 and r.json()["fallbackText"] == FALLBACK_TEXT


def test_brain_lost_mid_turn_fails_at_once_not_at_the_timeout(oa, log_dir):
    import threading

    client, _ = live_client(oa, log_dir)
    with client:
        started = time.monotonic()
        threading.Timer(0.4, lambda: oa.host.stop(oa.brain_url, graceful=False)).start()
        r = client.post("/talk", json=body("please stall"), headers=AUTH)
        elapsed = time.monotonic() - started
    assert r.status_code == 503 and r.json()["error"] == "openamika_down"
    assert elapsed < 5  # TALK_TIMEOUT_S is 10


def test_health_needs_the_gateway_and_the_brain(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        assert client.get("/health").json()["openamika"] == "up"
        oa.gateway.healthy = False
        assert client.get("/health").json()["openamika"] == "down"


def test_startup_logs_whether_openamika_is_up_and_opens_both_links(oa, log_dir):
    import sys

    client, app = live_client(oa, log_dir)
    with client:
        assert wait_for(lambda: '"event": "startup"' in read_log(log_dir))
        live = app.state.ctx.openamika
        assert live.brain.connected and live.voice.connected  # the first turn does not pay for connecting
        assert "scipy.signal" in sys.modules
    line = next(line for line in read_log(log_dir).splitlines() if '"event": "startup"' in line)
    assert '"openamika": "up"' in line and '"mode": "live"' in line


def test_startup_says_down_when_openamika_is_not_running(oa, log_dir):
    settings = live_settings(oa, log_dir, OPENAMIKA_BRAIN_URL=f"http://127.0.0.1:{free_port()}",
                             OPENAMIKA_TTS_URL=f"http://127.0.0.1:{free_port()}")
    client, _ = live_client(oa, log_dir, settings=settings)
    with client:
        assert wait_for(lambda: '"event": "startup"' in read_log(log_dir))
        assert client.get("/health").status_code == 200  # the Bridge itself is up
    line = next(line for line in read_log(log_dir).splitlines() if '"event": "startup"' in line)
    assert '"openamika": "down"' in line


# ------------------------------------------------------------------------------------------------ memory
def test_she_remembers_across_turns_because_speech_done_was_sent(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        client.post("/talk", json=body("remember my dog is Max"), headers=AUTH)
        reply = client.post("/talk", json=body("what is my dog's name?"), headers=AUTH).json()
    assert reply["text"] == "You told me: my dog is Max." and oa.brain.memory == ["my dog is Max"]


def test_without_speech_done_she_would_not_remember(oa, log_dir, monkeypatch):
    async def no_speech_done(self, sio, turn):
        return None

    monkeypatch.setattr(LiveOpenAmika, "_speech_done", no_speech_done)
    client, _ = live_client(oa, log_dir)
    with client:
        client.post("/talk", json=body("remember my dog is Max"), headers=AUTH)
        reply = client.post("/talk", json=body("what is my dog's name?"), headers=AUTH).json()
    assert reply["text"] == "Hmm, I don't know that yet." and oa.brain.memory == []


# ------------------------------------------------------------------------------------------------ her voice
def test_voice_server_error_gives_text_without_audio(oa, log_dir):
    oa.voice.fail = True
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert r.status_code == 200 and r.json()["text"] == "Hi! You said: Hello there"
    assert r.json()["audio_base64"] is None and r.json()["error"] == "tts_failed" and r.json()["fallback"] is False


def test_voice_server_down_gives_text_without_audio(oa, log_dir):
    oa.host.stop(oa.voice_url)
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert r.status_code == 200 and r.json()["audio_base64"] is None and r.json()["text"] == "Hi! You said: Hello there"


def test_hung_voice_server_still_lets_the_text_out_before_the_timeout(oa, log_dir):
    oa.voice.mute = True
    client, _ = live_client(oa, log_dir, settings=live_settings(oa, log_dir, TALK_TIMEOUT_S="2"))
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert r.status_code == 200 and r.json()["audio_base64"] is None and time.monotonic() - started < 2.5


def test_long_lead_in_silence_is_trimmed(oa, log_dir):
    oa.voice.lead_silence_s = 1.5
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Hello"), headers=AUTH).json()
    pcm = base64.b64decode(reply["audio_base64"])
    assert leading_silence_s(pcm) <= 0.11
    assert abs(len(pcm) // 2 - round((seconds_for("Hi!") + seconds_for("You said: Hello") + 2 * 0.1) * SAMPLE_RATE)) <= 6


def test_voice_adapter_off_sends_her_own_emotion_key_and_voice(oa, log_dir):
    oa.gateway.adapter_enabled = False
    settings = live_settings(oa, log_dir, OPENAMIKA_TTS_CHARACTER="MyVoice")
    client, _ = live_client(oa, log_dir, settings=settings)
    with client:
        client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert oa.voice.requests[0]["text"] == "【casual_smile】.Hi!" and oa.voice.requests[0]["character_id"] == "MyVoice"


def test_turns_are_sent_one_at_a_time(oa, log_dir):
    import logging

    brain = LiveOpenAmika(oa.base_url, oa.brain_url, oa.voice_url, "MekaHime_Amika", logging.getLogger("t"))

    async def both():
        try:
            return await asyncio.wait_for(
                asyncio.gather(brain.talk("one", "[Context]", "s"), brain.talk("two", "[Context]", "s")), 5)
        finally:
            await brain.aclose()

    first, second = asyncio.run(both())
    assert (first.text, second.text) == ("Hi! You said: one", "Hi! You said: two")
    # A second `message` before the first turn is protected would make the brain drop the first one.
    assert oa.brain.names() == ["message", "protect", "speech_done", "message", "protect", "speech_done"]


# ------------------------------------------------------------------------------------------------ speech to text
def tone_pcm(seconds: float = 1.0) -> bytes:
    t = np.arange(int(SAMPLE_RATE * seconds)) / SAMPLE_RATE
    return (0.3 * np.sin(2 * np.pi * 220 * t) * 32767).astype("<i2").tobytes()


def audio_body(pcm: bytes) -> dict:
    return {"session_id": "s1", "audio_base64": base64.b64encode(pcm).decode(), "context": CONTEXT}


def test_spoken_turn_sends_a_24k_wav_in_english_and_reads_the_clean_text(oa, log_dir):
    pcm = tone_pcm(1.0)
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/audio", json=audio_body(pcm), headers=AUTH)
    assert r.status_code == 200, r.text
    upload = oa.gateway.uploads[0]
    assert (upload["rate"], upload["channels"], upload["width"], upload["frames"]) == (24_000, 1, 2, 24_000)
    assert upload["pcm"] == pcm and upload["lang"] == "en" and upload["filename"].endswith(".wav")
    assert r.json()["transcript"] == "What is my dog's name?"  # clean_text: no <|tags|>, no emoji
    assert r.json()["text"] == "Hmm, I don't know that yet."
    assert oa.brain.events[0][1]["text"] == "What is my dog's name?"


def test_speech_to_text_failure_and_silence(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        oa.gateway.transcript = ""
        quiet = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
        oa.gateway.asr_status = 500
        broken = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
    assert quiet.status_code == 200 and quiet.json()["text"] == DID_NOT_HEAR
    assert broken.status_code == 503 and broken.json()["fallbackText"] == FALLBACK_TEXT


def test_speech_to_text_down_is_the_fallback(oa, log_dir):
    oa.host.stop(oa.base_url)
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
    assert r.status_code == 503 and r.json()["fallback"] is True


def test_transcript_without_clean_text_loses_its_tags_and_emoji():
    from bridge.openamika_live import _plain_transcript

    assert _plain_transcript("<|en|><|HAPPY|>Good   morning!\U0001F60A") == "Good morning!"


# ------------------------------------------------------------------------------------------------ timing, logs
SERVER_TIMING = re.compile(r"^(stt|brain|tts);dur=\d+\.\d(, (stt|brain|tts);dur=\d+\.\d)*$")


def test_server_timing_has_stt_brain_tts_as_numbers_only(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        talk = client.post("/talk", json=body("Hello there"), headers=AUTH)
        spoken = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
    assert SERVER_TIMING.match(talk.headers["server-timing"]) and talk.headers["server-timing"].startswith("brain;")
    assert "tts;dur=" in talk.headers["server-timing"]
    timing = dict(part.split(";dur=") for part in spoken.headers["server-timing"].split(", "))
    assert set(timing) == {"stt", "brain", "tts"} and all(float(v) >= 0 for v in timing.values())


def test_no_words_of_the_conversation_reach_the_log(oa, log_dir):
    oa.gateway.transcript = "My secret is pineapple"
    client, _ = live_client(oa, log_dir)
    with client:
        client.post("/talk", json=body("Tell me about the sea, say and think"), headers=AUTH)
        client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
    log = read_log(log_dir)
    for words in ("pineapple", "secret", "the sea", "good question", "very deep", THOUGHT, "Hi! You said"):
        assert words.lower() not in log.lower(), words
    assert '"event": "timing"' in log and '"brain_ms"' in log and '"turn_id": "watch-' in log


# ------------------------------------------------------------------------------------------------ edges
def test_deep_reply_with_only_plain_speech_is_still_said(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Anything? speech only"), headers=AUTH).json()
    assert reply["text"] == "Just plain words." and reply["emotion"] == "casual_neutral" and reply["audio_base64"]


def test_her_speak_first_turn_is_not_mistaken_for_a_reply(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        assert client.post("/talk", json=body("Hello"), headers=AUTH).status_code == 200
        oa.host.run(oa.brain.speak_first("I was thinking about you."))
        # v1.5 (bridge/alerts.py): no longer dropped, it reaches the user as a capped proactive `notify` alert.
        def delivered():
            alerts = client.get("/alerts", headers=AUTH).json()["alerts"]
            return [a for a in alerts if a["proactive"] and "thinking about you" in a["body"]]
        assert wait_for(lambda: bool(delivered()))
        assert delivered()[0]["requested_kind"] == "notify"
        r = client.post("/talk", json=body("Hello again"), headers=AUTH)
    assert r.json()["text"] == "Hi! You said: Hello again"


def test_a_refused_protect_is_logged_and_the_reply_still_goes_out(oa, log_dir):
    oa.brain.refuse_protect = True
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello"), headers=AUTH)
    assert r.status_code == 200 and r.json()["text"] == "Hi! You said: Hello"
    assert "protect_failed" in read_log(log_dir) and oa.brain.names() == ["message", "protect", "speech_done"]


def test_voice_server_hanging_up_mid_line_gives_text_without_audio(oa, log_dir):
    oa.voice.drop_on_request = True
    client, _ = live_client(oa, log_dir)
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("Hello"), headers=AUTH)
    assert r.status_code == 200 and r.json()["audio_base64"] is None and time.monotonic() - started < 5


def test_unreadable_voice_map_sends_her_own_key(oa, log_dir):
    oa.gateway.voice_map_status = 500
    client, _ = live_client(oa, log_dir)
    with client:
        assert client.post("/talk", json=body("Hello"), headers=AUTH).json()["audio_base64"]
    assert oa.voice.requests[0]["text"] == "【casual_smile】.Hi!" and oa.voice.requests[0]["character_id"] == "MekaHime_Amika"


def voice_client():
    import logging

    return LiveOpenAmika("http://gw", "http://brain", "http://voice", "MekaHime_Amika", logging.getLogger("t"))


def test_voice_answers_as_base64_text_in_chunks_or_not_wav():
    from bridge.openamika_live import _VoiceRequest
    from fakes.voice import tone_wav

    async def run():
        client = voice_client()
        wav = tone_wav(0.2)
        whole, chunked, opus = _VoiceRequest("a"), _VoiceRequest("b"), _VoiceRequest("c")
        client._voice.update(a=whole, b=chunked, c=opus)
        client._on_voice("audio_ready", {"task_id": "a", "audio": base64.b64encode(wav).decode(), "audio_format": "wav"})
        client._on_voice("audio_ready", {"task_id": "b", "audio": wav[100:], "chunk_index": 1, "chunk_count": 2})
        assert not chunked.future.done()  # waits for the other chunk
        client._on_voice("audio_ready", {"task_id": "b", "audio": wav[:100], "chunk_index": 0, "chunk_count": 2})
        client._on_voice("audio_ready", {"task_id": "c", "audio": b"OggS", "audio_format": "opus"})
        client._on_voice("audio_ready", {"task_id": "nobody", "audio": wav})  # someone else's: ignored
        assert whole.future.result() == wav and chunked.future.result() == wav
        with pytest.raises(RuntimeError):
            opus.future.result()

    asyncio.run(run())


def test_unexpected_speech_to_text_answer_is_the_fallback():
    import httpx

    from bridge.openamika import OpenAmikaDown

    def answer(request: httpx.Request) -> httpx.Response:
        assert request.url.path == "/api/v1/asr"
        return httpx.Response(200, json={"result": "not a list of results"})

    client = voice_client()
    client.http_transport = httpx.MockTransport(answer)
    with pytest.raises(OpenAmikaDown):
        asyncio.run(client.transcribe(bytearray(b"\x01\x00" * 2400)))
    client.http_transport = httpx.MockTransport(
        lambda request: httpx.Response(200, json={"result": [{"text": "<|en|>Hi.\U0001F60A"}]}))
    pcm = bytearray(b"\x01\x00" * 2400)
    assert asyncio.run(client.transcribe(pcm)) == "Hi."


# ------------------------------------------------------------------------------------------------ one budget per request
# The app's timer (BridgeClient, 10 s) started before the request reached the Bridge, so TALK_TIMEOUT_S counts from
# the request's arrival: on /audio, speech to text comes out of the same budget as her brain and her voice.
def test_hung_voice_on_a_spoken_turn_still_lets_the_text_out_before_the_timeout(oa, log_dir):
    oa.gateway.asr_delay_s = 1.0
    oa.voice.mute = True
    client, _ = live_client(oa, log_dir, settings=live_settings(oa, log_dir, TALK_TIMEOUT_S="2"))
    with client:
        started = time.monotonic()
        r = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
        elapsed = time.monotonic() - started
    assert r.status_code == 200 and r.json()["text"] == "Hmm, I don't know that yet."
    assert r.json()["audio_base64"] is None and r.json()["error"] == "tts_failed"
    assert elapsed < 2.0, elapsed  # TALK_TIMEOUT_S, speech to text included


def test_slow_brain_on_a_spoken_turn_gets_the_thinking_fallback_by_the_timeout(oa, log_dir):
    oa.gateway.asr_delay_s = 1.0
    oa.gateway.transcript = "please stall"
    client, _ = live_client(oa, log_dir, settings=live_settings(oa, log_dir, TALK_TIMEOUT_S="2"))
    with client:
        started = time.monotonic()
        r = client.post("/audio", json=audio_body(tone_pcm(0.5)), headers=AUTH)
        elapsed = time.monotonic() - started
    assert r.status_code == 503 and r.json()["text"] == THINKING_TEXT
    assert elapsed < 2.5, elapsed  # not 1 s of speech to text + a fresh 2 s for the brain (3 s)
    assert "protect" not in oa.brain.names() and "speech_done" not in oa.brain.names()


class HoldTheLastByte:
    """ASGI wrapper (outermost): holds back the end of the first /talk response for `delay_s`, and notes what the
    brain had received by the moment it lets it go."""

    def __init__(self, app, delay_s: float, brain: FakeBrain, seen: list):
        self.app, self.delay_s, self.brain, self.seen = app, delay_s, brain, seen

    async def __call__(self, scope, receive, send):
        async def held(message):
            if (scope.get("path") == "/talk" and message["type"] == "http.response.body"
                    and not message.get("more_body") and not self.seen):
                await asyncio.sleep(self.delay_s)
                self.seen.append(self.brain.names())
            await send(message)

        await self.app(scope, receive, held)


def test_speech_done_is_sent_once_the_reply_has_gone_out(oa, log_dir):
    seen: list = []
    client, app = live_client(oa, log_dir)
    app.add_middleware(HoldTheLastByte, delay_s=0.3, brain=oa.brain, seen=seen)
    with client:
        r = client.post("/talk", json=body("remember my dog is Max"), headers=AUTH)
        assert r.status_code == 200
        assert wait_for(lambda: "speech_done" in oa.brain.names())
    assert seen == [["message", "protect"]]  # nothing archived while the reply was still on its way
    assert oa.brain.names() == ["message", "protect", "speech_done"] and oa.brain.memory == ["my dog is Max"]


def test_a_reply_that_goes_out_after_the_timeout_is_not_archived_or_kept(oa, log_dir):
    seen: list = []
    # The talk timeout leaves an ordinary turn room on a busy machine: the crisis screen's model loads in the
    # background when the Bridge starts and shares the CPU with the first turns (3 of 8 runs went past a 1 s timeout
    # on the lead, 2026-12-19). Only the first reply is held past it.
    client, app = live_client(oa, log_dir, settings=live_settings(oa, log_dir, TALK_TIMEOUT_S="4"))
    app.add_middleware(HoldTheLastByte, delay_s=4.5, brain=oa.brain, seen=seen)
    with client:
        late = client.post("/talk", json=body("remember my dog is Max"), headers=AUTH)
        reply = client.post("/talk", json=body("what is my dog's name?"), headers=AUTH).json()
        turns = client.get("/chat/history", headers=AUTH).json()["turns"]
    assert late.status_code == 200  # it did go out, but after the app had given up on it
    assert reply["text"] == "Hmm, I don't know that yet." and oa.brain.memory == []
    first_turn = oa.brain.events[0][1]["turn_id"]
    assert ("speech_done", {"turn_id": first_turn}) not in oa.brain.events
    assert [(t["role"], t["text"]) for t in turns] == [("user", "remember my dog is Max"), ("user", "what is my dog's name?"),
                                                       ("amika", "Hmm, I don't know that yet.")]
    assert "reply_late" in read_log(log_dir)


# ------------------------------------------------------------------------------------------------ voice: fail fast
def test_one_sentence_failing_gives_text_without_audio_at_once(oa, log_dir):
    oa.voice.mute = True  # "Hi!" never comes back ...
    oa.voice.fail_when = "You said"  # ... and the second sentence fails at once
    client, _ = live_client(oa, log_dir)
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
        elapsed = time.monotonic() - started
    assert r.status_code == 200 and r.json()["audio_base64"] is None and r.json()["error"] == "tts_failed"
    assert elapsed < 3, elapsed  # not the 9.6 s voice deadline


def test_a_later_part_failing_does_not_wait_for_the_quick_line(oa, log_dir):
    oa.voice.mute = True  # her quick line hangs; a sentence of the deep reply fails
    oa.voice.fail_when = "very deep"
    client, _ = live_client(oa, log_dir)
    with client:
        started = time.monotonic()
        r = client.post("/talk", json=body("Tell me about the sea, say and think"), headers=AUTH)
        elapsed = time.monotonic() - started
    assert r.status_code == 200 and r.json()["audio_base64"] is None
    assert r.json()["text"] == "Oh, good question. Let me tell you about the sea. It is very deep."
    assert elapsed < 3, elapsed


def test_punctuation_only_fragments_are_not_sent_to_her_voice(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/talk", json=body("Well... ... okay"), headers=AUTH).json()
    assert reply["text"] == "Hi! You said: Well... ... okay"
    turn_id = oa.brain.events[0][1]["turn_id"]
    assert [(q["text"], q["turn_id"]) for q in oa.voice.requests] == [
        ("【happy1】.Hi!", f"{turn_id}-0"), ("【happy1】.You said: Well...", f"{turn_id}-1"), ("【happy1】.okay", f"{turn_id}-2")]
    assert abs(len(pcm_of(reply)) - expected_samples(["Hi!", "You said: Well...", "okay"])) <= 6


# ------------------------------------------------------------------------------------------------ small edges
def test_clean_text_keeps_its_symbols_only_the_emoji_text_loses_them():
    import httpx

    client = voice_client()
    client.http_transport = httpx.MockTransport(lambda request: httpx.Response(
        200, json={"result": [{"clean_text": "It is 20°C, ™ and ©.", "text": "It is 20°C, ™ and ©.\U0001F60A"}]}))
    assert asyncio.run(client.transcribe(bytearray(b"\x01\x00" * 2400))) == "It is 20°C, ™ and ©."


def test_blank_typed_text_is_not_sent_to_her_brain(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("   "), headers=AUTH)
    assert r.status_code == 200 and r.json()["text"] == DID_NOT_HEAR
    assert r.json()["fallback"] is True and r.json()["error"] == "empty_text"
    assert oa.brain.names() == []


# ------------------------------------------------------------------------------------------------ the hourly in her voice
HOURLY = {"text": "It's 3pm. You have 2 that need you: Sarah about dinner.", "hour": "2026-12-01T15:00:00-05:00"}


def hourly_pcm(reply: dict) -> bytes:
    wav = base64.b64decode(reply["audio_base64"])
    assert wav[:4] == b"RIFF" and wav[8:12] == b"WAVE" and wav[36:40] == b"data"
    return wav[44:]


def test_hourly_clip_is_her_voice_through_the_talk_voice_path(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/hourly/clip", json=HOURLY, headers=AUTH)
    assert r.status_code == 200, r.text
    reply = r.json()
    # "amika" is HourlyRuntime.spokenVoice: the apps play it as her voice, not the system voice or the default sound.
    assert reply["voice"] == "amika" and reply["error"] == "" and reply["sample_rate"] == SAMPLE_RATE
    sentences = ["It's 3pm.", "You have 2 that need you: Sarah about dinner."]
    pcm = np.frombuffer(hourly_pcm(reply), dtype="<i2")
    assert abs(len(pcm) - expected_samples(sentences)) <= 4 and np.abs(pcm).max() > 1000  # real speech-shaped PCM
    assert reply["duration_ms"] == len(pcm) * 1000 // SAMPLE_RATE
    requests = oa.voice.requests
    assert [q["text"] for q in requests] == [f"【neutral1】.{s}" for s in sentences]
    assert all(q["turn_id"].startswith("hourly-") and q["character_id"] == "MekaHime_Amika" for q in requests)
    assert oa.brain.events == []  # the hourly is not a turn: nothing goes to her brain or her memory


def test_hourly_clip_falls_back_to_the_tone_when_her_voice_fails(oa, log_dir):
    oa.voice.fail = True
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/hourly/clip", json=HOURLY, headers=AUTH).json()
    assert reply["voice"] == "tone" and reply["error"] == "tts_failed"


def test_hourly_clip_falls_back_to_the_tone_when_the_voice_server_is_down(oa, log_dir):
    oa.host.stop(oa.voice_url)
    client, _ = live_client(oa, log_dir)
    with client:
        reply = client.post("/hourly/clip", json=HOURLY, headers=AUTH).json()
    assert reply["voice"] == "tone" and reply["error"] == "tts_failed"


def test_hourly_line_never_reaches_the_log(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        client.post("/hourly/clip", json=HOURLY, headers=AUTH)
    assert "Sarah" not in read_log(log_dir)


# ------------------------------------------------------------------------------------------------ D-47: 16 kHz uploads
def tone_pcm_at(rate: int, seconds: float) -> bytes:
    t = np.arange(int(rate * seconds)) / rate
    return (0.3 * np.sin(2 * np.pi * 220 * t) * 32767).astype("<i2").tobytes()


def test_16k_upload_reaches_speech_to_text_as_a_16k_wav_of_the_right_length(oa, log_dir):
    """End to end (D-47): the iPhone posts 16 kHz PCM labelled pcm16_16k_mono; SenseVoice gets a 16 kHz WAV of the same
    1.5 s, unconverted, and her reply comes from that transcript."""
    pcm = tone_pcm_at(16_000, 1.5)
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/audio", json={**audio_body(pcm), "audio_format": "pcm16_16k_mono"}, headers=AUTH)
    assert r.status_code == 200, r.text
    upload = oa.gateway.uploads[0]
    assert (upload["rate"], upload["channels"], upload["width"], upload["frames"]) == (16_000, 1, 2, 24_000)
    assert upload["frames"] / upload["rate"] == 1.5 and upload["pcm"] == pcm
    assert r.json()["transcript"] == "What is my dog's name?"
    assert oa.brain.events[0][1]["text"] == "What is my dog's name?"


def test_an_upload_without_a_format_is_still_24k(oa, log_dir):
    """Older apps: no audio_format, or pcm16_24k_mono, means 24 kHz as before."""
    pcm = tone_pcm_at(24_000, 0.5)
    client, _ = live_client(oa, log_dir)
    with client:
        body = audio_body(pcm)
        body.pop("audio_format", None)
        assert client.post("/audio", json=body, headers=AUTH).status_code == 200
        assert client.post("/audio", json={**body, "audio_format": "pcm16_24k_mono"}, headers=AUTH).status_code == 200
    assert [(u["rate"], u["frames"]) for u in oa.gateway.uploads] == [(24_000, 12_000), (24_000, 12_000)]


# --- v1.5 scheduled tasks (bridge/scheduler.py): her `inject`, text only, delivered as an alert ---

def test_a_scheduled_prompt_is_injected_and_her_words_come_back_as_an_alert(oa, log_dir):
    client, _ = live_client(oa, log_dir)
    with client:
        task = client.post("/scheduled-tasks", json={"cron": "0 8 * * *", "prompt": "Remind him to stretch"}, headers=AUTH).json()
        run = client.post(f"/scheduled-tasks/{task['id']}/run", headers=AUTH).json()
        assert run["ok"] and run["status"] == "sent"
        sent = client.get("/alerts", headers=AUTH).json()["alerts"]
    assert [a["body"] for a in sent] == ["About your note: Remind him to stretch"]
    assert not sent[0]["proactive"]  # her answer to the user's own task, not her idle reflection: never capped
    names = oa.brain.names()
    assert names[:1] == ["inject"] and "protect" in names and "speech_done" in names
    inject = dict(oa.brain.events)["inject"]
    assert inject["text"] == "Remind him to stretch" and "scheduled note" in inject["context"]
    assert oa.voice.requests == []  # words only: no voice was asked for


def test_an_empty_or_refused_inject_counts_as_her_brain_down(oa, log_dir):
    client, app = live_client(oa, log_dir)
    with client:
        async def run():
            return await app.state.ctx.openamika.inject("", "[Context]")
        from bridge.openamika import OpenAmikaDown
        with pytest.raises(OpenAmikaDown, match="inject refused"):
            client.portal.call(run)
