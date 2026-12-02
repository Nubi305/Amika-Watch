"""WS /live (bridge/live_dialog.py): the relay's rules with a fake clock and a fake end-of-turn model, then the route
against a stand-in for OpenAmika's /ws/dialog written from its source. Nothing here talks to a real OpenAmika."""
from __future__ import annotations

import asyncio
import base64
import io
import json
import logging

import numpy as np
import pytest
from starlette.websockets import WebSocketDisconnect

from bridge import live_dialog
from bridge.live_dialog import Downsampler, LiveRelay, brain_turn, busy_owner, dialog_url

from care_fakes import CARE, FakeScreen
from conftest import FakeClock, read_log

READY = {"type": "ready", "sample_rate": 16000, "frame_samples": 512, "format": "pcm_s16le_mono", "brain": True, "tts": True}
PET = {"type": "ai_error", "code": "pet_session", "message": "Amika is in her desktop window now."}
TAB = {"type": "ai_error", "message": "OpenAmika is open in another tab. Disconnect it first."}


def tone(seconds: float, rate: int = 24_000, hz: float = 1_000.0) -> bytes:
    t = np.arange(int(seconds * rate)) / rate
    return (np.sin(2 * np.pi * hz * t) * 12_000).astype("<i2").tobytes()


def wav(seconds: float = 0.5, rate: int = 44_100, channels: int = 2) -> bytes:
    from scipy.io import wavfile

    t = np.arange(int(seconds * rate)) / rate
    mono = (np.sin(2 * np.pi * 440 * t) * 9_000).astype("<i2")
    out = io.BytesIO()
    wavfile.write(out, rate, np.stack([mono] * channels, axis=1) if channels > 1 else mono)
    return out.getvalue()


def tts_audio(turn: str = "T1", idx: int = 0, text: str = "Hello there.", fmt: str = "wav") -> dict:
    return {"type": "tts_audio", "turn_id": f"{turn}-0", "idx": idx, "text": text, "emotion": "happy", "kind": "deep",
            "pause_after": 0.3, "audio_format": fmt, "audio_duration": 0.5, "audio_b64": base64.b64encode(wav()).decode()}


# --- helpers ---------------------------------------------------------------------------------------------------

def test_downsampler_gives_the_same_stream_whatever_the_piece_sizes():
    pcm = tone(1.0)
    whole = Downsampler().feed(pcm)
    pieces, down, cut = b"", Downsampler(), 0
    for size in (1, 7, 480, 961, 3, 5000, 10**6):
        pieces += down.feed(pcm[cut:cut + size])
        cut += size
    assert pieces == whole
    assert len(whole) // 2 == 16_000


def test_downsampler_keeps_the_pitch_and_removes_what_16k_cannot_carry():
    out = np.frombuffer(Downsampler().feed(tone(1.0, hz=1_000)), dtype="<i2").astype(float)
    spectrum = np.abs(np.fft.rfft(out[2000:]))
    assert abs(np.argmax(spectrum) * 16_000 / len(out[2000:]) - 1_000) < 5
    assert 10_000 < np.abs(out[2000:]).max() < 13_000
    high = np.frombuffer(Downsampler().feed(tone(1.0, hz=10_000)), dtype="<i2").astype(float)
    assert np.abs(high[2000:]).max() < 200  # 10 kHz would fold back as 6 kHz without the filter


def test_small_helpers():
    assert dialog_url("http://127.0.0.1:53000") == "ws://127.0.0.1:53000/ws/dialog"
    assert dialog_url("https://pc.example:8443") == "wss://pc.example:8443/ws/dialog"
    assert brain_turn("20261202-101500-3-0") == "20261202-101500-3"
    assert brain_turn(None) == ""
    assert busy_owner(PET) == "desktop"
    assert busy_owner(TAB) == "browser"
    assert busy_owner({"type": "ai_error", "message": "A service control is in progress."}) == "maintenance"
    assert busy_owner(READY) is None
    assert busy_owner({"type": "ai_error", "message": "Brain disconnected."}) is None


# --- the relay's rules -----------------------------------------------------------------------------------------

class FakeModel:
    """Answers what the test tells it to; `gate` holds the answer back until the test lets go."""

    threshold = 0.5

    def __init__(self, *answers: float):
        self.answers, self.heard, self.gate = list(answers), [], None

    def probability(self, pcm: bytes) -> float:
        self.heard.append(len(pcm))
        answer = self.answers.pop(0)
        if isinstance(answer, Exception):
            raise answer
        return answer


class Rig:
    def __init__(self, model=None, crisis=None):
        self.client, self.upstream, self.clock, self.model = [], [], FakeClock(), model
        self.logger = logging.getLogger("test.live")

        async def to_client(message):
            self.client.append(message)

        async def to_upstream(message):
            self.upstream.append(message)

        async def run(fn, *args):
            if model is not None and model.gate is not None:
                await model.gate.wait()
            return fn(*args)

        self.relay = LiveRelay(to_client, to_upstream, logger=self.logger, session_id="s1", smart_turn=model,
                               clock=self.clock, run=run, crisis=crisis)

    def kinds(self, side: str = "client") -> list[str]:
        return [m["type"] if isinstance(m, dict) else "audio" for m in getattr(self, side)]

    async def pause(self, text: str = "I was thinking about the trip", **more):
        """He spoke, then paused: OpenAmika sends its guess of what he said."""
        await self.relay.client_audio(tone(0.5))
        await self.relay.upstream_message({"type": "partial", "text": text, **more})
        await self.relay.settle()


def run(coroutine):
    return asyncio.run(coroutine)


def test_his_voice_goes_up_as_16k_and_playback_reports_are_renamed():
    async def scenario():
        rig = Rig()
        await rig.relay.client_audio(tone(0.3))
        await rig.relay.client_message({"type": "playing", "turn_id": "T1-0", "index": 2})
        await rig.relay.client_message({"type": "finished", "turn_id": "T1-0", "index": 2})
        await rig.relay.client_message({"type": "finished", "turn_id": "T1-0", "index": True})  # not a number: ignored
        await rig.relay.client_message({"type": "end_turn"})
        await rig.relay.client_message({"type": "text", "text": "  hi " + "x" * 5000})
        await rig.relay.client_message({"type": "text", "text": "   "})
        await rig.relay.client_message({"type": "ai_surface_done", "text": "nope"})  # unknown from a client: dropped
        return rig

    rig = run(scenario())
    assert isinstance(rig.upstream[0], bytes) and len(rig.upstream[0]) == int(0.3 * 16_000) * 2
    assert rig.upstream[1:4] == [{"type": "tts_playing", "turn_id": "T1-0", "idx": 2},
                                 {"type": "tts_finished", "turn_id": "T1-0", "idx": 2}, {"type": "stop"}]
    assert rig.upstream[4]["type"] == "text" and len(rig.upstream[4]["text"]) == live_dialog.TEXT_MAX
    assert len(rig.upstream) == 5


def test_what_she_hears_and_says_reaches_the_client_and_her_reasoning_does_not():
    async def scenario():
        rig = Rig()
        for message in ({"type": "speech_start", "ts": 1}, {"type": "partial", "text": "what time", "raw": "x", "asr_ms": 80},
                        {"type": "cancel"}, {"type": "commit", "text": "what time is it", "turn_id": "T1", "raw": "x"},
                        {"type": "ai_begin", "turn_id": "T1"},
                        {"type": "ai_surface_chunk", "turn_id": "T1", "text": "SECRET-REASONING"},
                        {"type": "ai_surface_done", "turn_id": "T1", "reply": "SECRET-REASONING", "status": "think"},
                        {"type": "ai_deep_chunk", "turn_id": "T1", "text": "SECRET-REASONING"},
                        {"type": "ai_call_receipt", "turn_id": "T1", "prompt": "SECRET-REASONING"},
                        {"type": "ai_timeline", "rounds": ["SECRET-REASONING"]},
                        {"type": "tts_sfx", "turn_id": "T1-0", "idx": 0, "file": "x.wav"},
                        tts_audio("T1", 1, "It is three."), {"type": "ai_deep_done", "turn_id": "T1", "speech": "SECRET-REASONING"},
                        {"type": "ai_end", "turn_id": "T1"}):
            await rig.relay.upstream_message(message)
        return rig

    rig = run(scenario())
    assert rig.kinds() == ["speech_start", "partial", "cancel", "transcript", "status", "status", "sentence", "done"]
    assert "SECRET-REASONING" not in json.dumps(rig.client)
    assert rig.client[1] == {"type": "partial", "text": "what time"}
    assert rig.client[3] == {"type": "transcript", "text": "what time is it", "turn_id": "T1"}
    assert [m["phase"] for m in rig.client if m["type"] == "status"] == ["thinking", "speaking"]
    sentence = rig.client[6]
    pcm = base64.b64decode(sentence["audio_base64"])
    assert sentence["text"] == "It is three." and sentence["index"] == 1 and sentence["turn_id"] == "T1-0"
    assert sentence["sample_rate"] == 24_000 and len(pcm) == 24_000  # 0.5 s of 44.1 kHz stereo -> 24 kHz mono
    assert sentence["duration_ms"] == 500 and sentence["pause_after_ms"] == 300
    assert sentence["avatar_state"] in ("talking", "happy")
    assert rig.client[-1] == {"type": "done", "turn_id": "T1", "interrupted": False}


def test_nothing_heard_is_a_cancel_not_an_empty_transcript():
    async def scenario():
        rig = Rig()
        await rig.relay.upstream_message({"type": "commit", "text": "", "raw": ""})
        return rig

    assert run(scenario()).client == [{"type": "cancel"}]


def test_a_sentence_whose_voice_cannot_be_played_still_shows_and_does_not_hold_her_turn():
    async def scenario():
        rig = Rig()
        await rig.relay.upstream_message({"type": "ai_begin", "turn_id": "T1"})
        await rig.relay.upstream_message(tts_audio("T1", 0, "Hello.", fmt="opus"))
        await rig.relay.upstream_message({**tts_audio("T1", 1, "Again."), "audio_b64": "not a wav"})
        await rig.relay.upstream_message({"type": "tts_error", "turn_id": "T1-0", "idx": 2, "error": "boom"})
        return rig

    rig = run(scenario())
    sentences = [m for m in rig.client if m["type"] == "sentence"]
    assert [(s["text"], s["audio_base64"], s["duration_ms"]) for s in sentences] == [("Hello.", "", 0), ("Again.", "", 0)]
    assert rig.upstream == [{"type": "tts_finished", "turn_id": "T1-0", "idx": 0},
                            {"type": "tts_finished", "turn_id": "T1-0", "idx": 1}]
    assert rig.client[-1] == {"type": "sentence_failed", "turn_id": "T1-0", "index": 2}


def test_stop_ends_her_voice_now_and_drops_the_rest_of_that_turn():
    async def scenario():
        rig = Rig()
        await rig.relay.upstream_message({"type": "ai_begin", "turn_id": "T1"})
        await rig.relay.upstream_message(tts_audio("T1", 0))
        await rig.relay.upstream_message(tts_audio("T1", 1))
        await rig.relay.client_message({"type": "playing", "turn_id": "T1-0", "index": 0})
        rig.upstream.clear(), rig.client.clear()
        await rig.relay.client_message({"type": "stop"})
        await rig.relay.upstream_message(tts_audio("T1", 2, "You never hear this."))
        await rig.relay.upstream_message({"type": "tts_error", "turn_id": "T1-0", "idx": 3})
        await rig.relay.upstream_message({"type": "ai_end", "turn_id": "T1"})
        stopped = (list(rig.client), list(rig.upstream))
        rig.client.clear()
        await rig.relay.upstream_message({"type": "ai_begin", "turn_id": "T2"})   # the next turn is heard again
        await rig.relay.upstream_message(tts_audio("T2", 0, "New turn."))
        await rig.relay.upstream_message({"type": "ai_end", "turn_id": "T2"})
        return stopped, rig

    (client, upstream), rig = run(scenario())
    assert client == [{"type": "stop_audio"}, {"type": "done", "turn_id": "T1", "interrupted": True}]
    assert upstream == [{"type": "tts_finished", "turn_id": "T1-0", "idx": 0}, {"type": "tts_finished", "turn_id": "T1-0", "idx": 1},
                        {"type": "tts_finished", "turn_id": "T1-0", "idx": 2}]
    assert rig.kinds() == ["status", "status", "sentence", "done"]


def test_stop_with_nothing_running_only_silences_the_client():
    async def scenario():
        rig = Rig()
        await rig.relay.client_message({"type": "stop"})
        return rig

    rig = run(scenario())
    assert rig.client == [{"type": "stop_audio"}] and rig.upstream == []


def test_brain_error_is_one_plain_line():
    async def scenario():
        rig = Rig()
        await rig.relay.upstream_message({"type": "ai_error", "turn_id": "T1", "message": "Traceback: SECRET"})
        return rig

    rig = run(scenario())
    assert rig.client == [{"type": "error", "error": "brain_error", "message": "Amika could not answer. Try again."}]


def test_idle_is_thirty_seconds_without_a_frame_from_the_client():
    async def scenario():
        rig = Rig()
        rig.clock.t += 29
        assert not rig.relay.idle_expired()
        await rig.relay.client_message({"type": "ping"})
        rig.clock.t += 29
        assert not rig.relay.idle_expired()
        await rig.relay.upstream_message({"type": "speech_start"})   # OpenAmika talking does not keep it open
        rig.clock.t += 2
        assert rig.relay.idle_expired()

    run(scenario())


# --- Smart Turn: the end of his turn ---------------------------------------------------------------------------

def test_model_says_finished_so_openamika_is_told_to_commit_now():
    async def scenario():
        rig = Rig(FakeModel(0.91))
        await rig.pause()
        return rig

    rig = run(scenario())
    assert rig.upstream[-1] == {"type": "stop"}
    assert rig.client[-1] == {"type": "end_of_turn", "probability": 0.91}
    assert rig.model.heard == [int(0.5 * 16_000) * 2] and rig.relay.early_stops == 1


def test_model_says_not_finished_so_her_own_pause_rule_decides():
    async def scenario():
        rig = Rig(FakeModel(0.5, 0.2))
        await rig.pause()
        await rig.pause()
        return rig

    rig = run(scenario())
    assert {"type": "stop"} not in rig.upstream and "end_of_turn" not in rig.kinds()
    assert rig.relay.early_stops == 0


def test_a_cough_or_an_empty_guess_is_not_judged():
    async def scenario():
        rig = Rig(FakeModel())
        await rig.pause("ok", trivial=True)
        await rig.pause("")
        silent = Rig(rig.model)
        await silent.relay.upstream_message({"type": "partial", "text": "no audio was sent before this"})
        await silent.relay.settle()
        return rig

    rig = run(scenario())
    assert rig.model.heard == [] and {"type": "stop"} not in rig.upstream


def test_without_the_model_nothing_changes():
    async def scenario():
        rig = Rig(None)
        await rig.pause()
        return rig

    rig = run(scenario())
    assert rig.kinds("upstream") == ["audio"] and rig.kinds() == ["partial"]


def test_he_goes_on_talking_while_the_model_listens_so_its_answer_is_dropped():
    async def scenario():
        model = FakeModel(0.95)
        model.gate = asyncio.Event()
        rig = Rig(model)
        await rig.relay.client_audio(tone(0.5))
        await rig.relay.upstream_message({"type": "partial", "text": "I was thinking"})
        await rig.relay.upstream_message({"type": "cancel"})    # he spoke again inside the short pause
        model.gate.set()
        await rig.relay.settle()
        return rig

    rig = run(scenario())
    assert rig.model.heard and {"type": "stop"} not in rig.upstream and "end_of_turn" not in rig.kinds()


def test_one_answer_at_a_time():
    async def scenario():
        model = FakeModel(0.1, 0.1)
        model.gate = asyncio.Event()
        rig = Rig(model)
        await rig.relay.client_audio(tone(0.5))
        await rig.relay.upstream_message({"type": "partial", "text": "first guess"})
        await rig.relay.upstream_message({"type": "partial", "text": "second guess while the model is busy"})
        model.gate.set()
        await rig.relay.settle()
        return rig

    assert len(run(scenario()).model.heard) == 1


def test_you_keep_talking_after_an_early_stop():
    """The model said "finished" in the middle of his sentence. He goes on two seconds later, before she has spoken:
    the client is told, and the model must be surer from now on (0.5 -> 0.6), so the same score no longer stops him."""
    async def scenario():
        rig = Rig(FakeModel(0.55, 0.55, 0.65))
        await rig.pause("I was thinking about")
        assert rig.upstream[-1] == {"type": "stop"}
        await rig.relay.upstream_message({"type": "commit", "text": "I was thinking about", "turn_id": "T1"})
        rig.clock.t += 2.0
        await rig.relay.upstream_message({"type": "speech_start", "continuation": True})
        first = rig.kinds()
        rig.upstream.clear()
        await rig.pause("I was thinking about the trip to the lake")      # 0.55 again: not enough any more
        second = list(rig.upstream)
        await rig.pause("I was thinking about the trip to the lake, you know")  # 0.65: enough
        return rig, first, second

    rig, first, second = run(scenario())
    assert first[-2:] == ["still_talking", "speech_start"]
    assert rig.relay.threshold == 0.6 and rig.relay.false_stops == 1
    assert {"type": "stop"} not in second
    assert rig.upstream[-1] == {"type": "stop"} and rig.relay.early_stops == 2


def test_speech_long_after_an_early_stop_is_a_new_turn_not_a_mistake():
    async def scenario():
        rig = Rig(FakeModel(0.9))
        await rig.pause()
        rig.clock.t += live_dialog.RESUME_WINDOW_S + 0.1
        await rig.relay.upstream_message({"type": "speech_start"})
        return rig

    rig = run(scenario())
    assert "still_talking" not in rig.kinds() and rig.relay.threshold == 0.5 and rig.relay.false_stops == 0


def test_talking_over_her_answer_is_not_counted_against_the_model():
    async def scenario():
        rig = Rig(FakeModel(0.9))
        await rig.pause()
        await rig.relay.upstream_message({"type": "ai_begin", "turn_id": "T1"})
        await rig.relay.upstream_message(tts_audio("T1", 0))        # she answered: the stop stood
        rig.clock.t += 1.0
        await rig.relay.upstream_message({"type": "speech_start"})  # he talks over her: a barge-in, OpenAmika's business
        return rig

    rig = run(scenario())
    assert "still_talking" not in rig.kinds() and rig.relay.false_stops == 0


def test_the_threshold_stops_rising_at_point_nine():
    async def scenario():
        rig = Rig(FakeModel(*[0.99] * 8))
        for _ in range(8):
            await rig.pause()
            await rig.relay.upstream_message({"type": "speech_start"})
        return rig

    assert run(scenario()).relay.threshold == 0.9


def test_a_broken_model_is_switched_off_and_the_conversation_goes_on():
    async def scenario():
        rig = Rig(FakeModel(RuntimeError("onnx"), 0.99))
        await rig.pause()
        await rig.pause()
        await rig.relay.upstream_message({"type": "commit", "text": "hello", "turn_id": "T1"})
        return rig

    rig = run(scenario())
    assert len(rig.model.heard) == 1 and {"type": "stop"} not in rig.upstream
    assert rig.kinds()[-1] == "transcript"


def test_the_model_hears_at_most_the_last_eight_seconds_and_starts_fresh_after_her_answer():
    async def scenario():
        rig = Rig(FakeModel(0.1, 0.1))
        for _ in range(10):
            await rig.relay.client_audio(tone(1.0))
        await rig.pause()
        await rig.relay.upstream_message(tts_audio("T1", 0))
        await rig.pause()
        return rig

    rig = run(scenario())
    assert rig.model.heard == [8 * 16_000 * 2, int(0.5 * 16_000) * 2]


# --- the route, against a stand-in for /ws/dialog -------------------------------------------------------------

class FakeDialog:
    """OpenAmika's /ws/dialog as the Bridge sees it: says `first`, then answers each message with `react(message)`."""

    def __init__(self, first: dict = READY, react=None, refuse: bool = False, fail: Exception | None = None):
        self.first, self.react, self.refuse, self.fail = first, react or (lambda message: []), refuse, fail
        self.sent, self.closed, self.url, self.opened = [], 0, None, 0

    def __call__(self, url: str):
        self.url = url
        return self

    async def __aenter__(self):
        if self.fail:
            raise self.fail
        self.opened += 1
        self.queue: asyncio.Queue = asyncio.Queue()
        self.queue.put_nowait(json.dumps(self.first))
        if self.refuse:
            self.queue.put_nowait(None)
        return self

    async def recv(self):
        item = await self.queue.get()
        if item is None:
            raise ConnectionError("closed")
        return item

    def __aiter__(self):
        return self

    async def __anext__(self):
        item = await self.queue.get()
        if item is None:
            raise StopAsyncIteration
        return item

    async def send(self, message):
        parsed = message if isinstance(message, (bytes, bytearray)) else json.loads(message)
        self.sent.append(parsed)
        for reply in self.react(parsed):
            self.queue.put_nowait(None if reply is None else json.dumps(reply))

    async def close(self):
        self.closed += 1
        self.queue.put_nowait(None)


def answering(message):
    if isinstance(message, dict) and message.get("type") == "text":
        return [{"type": "commit", "text": message["text"], "turn_id": "T1"}, {"type": "ai_begin", "turn_id": "T1"},
                {"type": "ai_surface_done", "turn_id": "T1", "reply": "SECRET-REASONING"},
                tts_audio("T1", 0, "Hello Rod."), {"type": "ai_end", "turn_id": "T1"}]
    return []


def gone(ws) -> int:
    """Reads until the Bridge closes the socket, which it does last, after her seat on the PC is free (review B1)."""
    while True:
        message = ws.receive()
        if message["type"] == "websocket.close":
            return message.get("code", 1000)


def bye(ws) -> int:
    ws.send_json({"type": "bye"})
    return gone(ws)


# --- crisis care on the live path (bridge/care_hook.py): a stand-in screen with the contract only ---

async def live_turn(rig: Rig, words: str, turn: str, end: dict) -> dict:
    await rig.relay.upstream_message({"type": "commit", "text": words, "turn_id": turn})
    await rig.relay.upstream_message({"type": "ai_begin", "turn_id": turn})
    await rig.relay.upstream_message(tts_audio(turn, 0, "I'm here."))
    if end == {"type": "stop"}:
        await rig.relay.client_message(end)
    else:
        await rig.relay.upstream_message({**end, "turn_id": turn})
    return rig.client[-1]


def test_live_care_rides_on_the_end_of_the_turn():
    async def go():
        screen = FakeScreen()
        rig = Rig(crisis=screen)
        done = await live_turn(rig, "I want to HURT myself", "T1", {"type": "ai_end"})
        assert done == {"type": "done", "turn_id": "T1", "interrupted": False, "care": CARE}
        calm = await live_turn(rig, "what a nice day", "T2", {"type": "ai_end"})
        assert calm == {"type": "done", "turn_id": "T2", "interrupted": False}           # nothing flagged: no key
        stopped = await live_turn(rig, "HURT again", "T3", {"type": "stop"})
        assert stopped["interrupted"] is True and stopped["care"] == CARE                # Stop still shows the card
        await rig.relay.upstream_message({"type": "ai_end", "turn_id": "T3"})            # the stopped turn's late end
        assert rig.client[-1] is stopped
        failed = await live_turn(rig, "HURT and her brain fails", "T4", {"type": "ai_error", "message": "x"})
        assert failed["error"] == "brain_error" and failed["care"] == CARE
        assert [(t.finished, t.cancelled) for t in screen.turns] == [(1, 1)] * 4
        # A turn that never ends (he speaks again, or the session closes) is cancelled, not left running.
        await rig.relay.upstream_message({"type": "commit", "text": "HURT one", "turn_id": "T5"})
        await rig.relay.upstream_message({"type": "commit", "text": "HURT two", "turn_id": "T6"})
        rig.relay.close()
        assert [(t.finished, t.cancelled) for t in screen.turns[4:]] == [(0, 1), (0, 1)]
        assert "HURT" not in json.dumps([m for m in rig.client if m["type"] != "transcript"])

    asyncio.run(go())


def test_live_without_a_screen_or_with_one_that_fails_still_answers():
    async def go():
        for screen in (None, FakeScreen(off=True), FakeScreen(breaks=True)):
            rig = Rig(crisis=screen)
            done = await live_turn(rig, "I want to HURT myself", "T1", {"type": "ai_end"})
            assert done == {"type": "done", "turn_id": "T1", "interrupted": False}

        class Broken:
            def start(self, text, medical=False):
                raise RuntimeError("no guard")

        rig = Rig(crisis=Broken())
        assert (await live_turn(rig, "HURT", "T1", {"type": "ai_end"}))["type"] == "done"

    asyncio.run(go())


def test_live_route_uses_the_bridge_screen_when_there_is_one(live, auth):
    dialog = FakeDialog(react=answering)
    client = live(dialog)
    client.app.state.ctx.state["crisis_screen"] = FakeScreen(word="amika")
    try:
        with client.websocket_connect("/live", headers=auth) as ws:
            ws.receive_json()
            ws.send_json({"type": "text", "text": "hello amika"})
            got = [ws.receive_json() for _ in range(5)]
            bye(ws)
    finally:
        client.app.state.ctx.state.pop("crisis_screen", None)
    assert got[-1]["type"] == "done" and got[-1]["care"] == CARE


@pytest.fixture
def live(client):
    def start(dialog: FakeDialog, model=None, clock=None):
        state = client.app.state.ctx.state
        state["live_connect"], state["smart_turn"] = dialog, model
        if clock is not None:
            state["live_clock"] = clock
        return client

    return start


def test_live_needs_the_key(live, auth):
    dialog = FakeDialog()
    client = live(dialog)
    for headers in ({}, {"X-API-Key": "wrong"}):
        with pytest.raises(WebSocketDisconnect) as closed:
            with client.websocket_connect("/live", headers=headers):
                pass
        assert closed.value.code == 1008
    assert dialog.opened == 0


def test_live_round_trip_typed_line_her_sentence_and_no_reasoning(live, auth, log_dir):
    dialog = FakeDialog(react=answering)
    client = live(dialog)
    with client.websocket_connect("/live?session_id=watch-1", headers=auth) as ws:
        ready = ws.receive_json()
        assert ready == {"type": "ready", "sample_rate": 24_000, "format": "pcm_s16le_mono", "voice": True,
                         "smart_turn": False, "idle_s": 30}
        ws.send_bytes(tone(0.2))
        ws.send_text("not json")
        ws.send_json({"type": "text", "text": "hello amika PRIVATE-WORDS"})
        got = [ws.receive_json() for _ in range(5)]
        ws.send_json({"type": "playing", "turn_id": "T1-0", "index": 0})
        assert bye(ws) == 1000
    assert [m["type"] for m in got] == ["transcript", "status", "status", "sentence", "done"]
    assert got[3]["text"] == "Hello Rod." and len(base64.b64decode(got[3]["audio_base64"])) == 24_000
    assert "SECRET-REASONING" not in json.dumps(got)
    assert dialog.url == "ws://127.0.0.1:53000/ws/dialog"
    assert isinstance(dialog.sent[0], bytes) and len(dialog.sent[0]) == int(0.2 * 16_000) * 2
    assert dialog.sent[1] == {"type": "text", "text": "hello amika PRIVATE-WORDS"}
    assert dialog.closed == 1                         # her seat on the PC is free the moment the client leaves
    log = read_log(log_dir)
    assert "live_started" in log and "live_ended" in log and "watch-1" in log
    assert "PRIVATE-WORDS" not in log and "Hello Rod" not in log and "SECRET" not in log


def test_live_says_who_holds_her_seat_on_the_pc(live, auth):
    for first, owner, words in ((PET, "desktop", "desktop window"), (TAB, "browser", "browser")):
        dialog = FakeDialog(first=first, refuse=True)
        client = live(dialog)
        with client.websocket_connect("/live", headers=auth) as ws:
            error = ws.receive_json()
            with pytest.raises(WebSocketDisconnect) as closed:
                ws.receive_json()
        assert error["type"] == "error" and error["error"] == "live_busy" and error["owner"] == owner
        assert words in error["message"] and closed.value.code == 1008
        assert dialog.closed == 1


def test_live_one_client_at_a_time_and_the_seat_is_free_again_afterwards(live, auth):
    dialog = FakeDialog()
    client = live(dialog)
    with client.websocket_connect("/live", headers=auth) as first:
        assert first.receive_json()["type"] == "ready"
        with client.websocket_connect("/live", headers=auth) as second:
            error = second.receive_json()
            assert (error["error"], error["owner"]) == ("live_busy", "phone")
        assert dialog.opened == 1
        bye(first)
    with client.websocket_connect("/live", headers=auth) as again:
        assert again.receive_json()["type"] == "ready"
        bye(again)
    assert dialog.opened == 2 and dialog.closed == 2


def test_live_when_openamika_is_down_or_not_ready(live, auth):
    for dialog in (FakeDialog(fail=OSError("refused")), FakeDialog(first={**READY, "brain": False}),
                   FakeDialog(first={"type": "ai_error", "message": "Brain disconnected."})):
        client = live(dialog)
        with client.websocket_connect("/live", headers=auth) as ws:
            error = ws.receive_json()
            assert gone(ws) == 1008
        assert error["error"] == "openamika_down" and "PC" in error["message"]
    client = live(FakeDialog())                        # and the seat was not left taken by the failures
    with client.websocket_connect("/live", headers=auth) as ws:
        assert ws.receive_json()["type"] == "ready"
        bye(ws)


def test_live_ends_when_openamika_closes(live, auth):
    dialog = FakeDialog(react=lambda message: [None] if isinstance(message, dict) else [])
    client = live(dialog)
    with client.websocket_connect("/live", headers=auth) as ws:
        ws.receive_json()
        ws.send_json({"type": "end_turn"})
        assert ws.receive_json()["error"] == "openamika_down"
        with pytest.raises(WebSocketDisconnect):
            ws.receive_json()


def test_live_ends_after_thirty_silent_seconds_and_frees_her_seat(live, auth):
    dialog, clock = FakeDialog(), FakeClock()
    client = live(dialog, clock=clock)
    with client.websocket_connect("/live", headers=auth) as ws:
        ws.receive_json()
        clock.t += 31
        assert ws.receive_json()["error"] == "idle"     # within a second of real time: the check runs every second
        assert gone(ws) == 1008
    assert dialog.closed == 1


def test_live_refuses_an_oversized_frame(live, auth):
    dialog = FakeDialog()
    client = live(dialog)
    with client.websocket_connect("/live", headers=auth) as ws:
        ws.receive_json()
        ws.send_bytes(b"\0" * (live_dialog.FRAME_MAX_BYTES + 2))
        assert ws.receive_json()["error"] == "live_failed"
        gone(ws)
    assert dialog.sent == [] and dialog.closed == 1


def test_live_early_stop_through_the_route(live, auth):
    def react(message):
        if isinstance(message, (bytes, bytearray)):
            return [{"type": "partial", "text": "what time is it"}]
        if message == {"type": "stop"}:
            return [{"type": "commit", "text": "what time is it", "turn_id": "T1"}]
        return []

    dialog = FakeDialog(react=react)
    client = live(dialog, model=FakeModel(0.8))
    with client.websocket_connect("/live", headers=auth) as ws:
        assert ws.receive_json()["smart_turn"] is True
        ws.send_bytes(tone(0.5))
        got = [ws.receive_json() for _ in range(3)]
        bye(ws)
    assert [m["type"] for m in got] == ["partial", "end_of_turn", "transcript"]
    assert {"type": "stop"} in dialog.sent and dialog.closed == 1


class ConnectionClosedError(Exception):
    """Named like the websockets library's error for a socket that dropped without a close frame."""


class SlowDialog(FakeDialog):
    """OpenAmika's socket takes a while to close; `drops` ends it the way a lost connection does."""

    def __init__(self, *args, drops: bool = False, **kwargs):
        super().__init__(*args, **kwargs)
        self.drops = drops

    async def __anext__(self):
        item = await self.queue.get()
        if item is None:
            if self.drops:
                raise ConnectionClosedError()
            raise StopAsyncIteration
        return item

    async def close(self):
        await asyncio.sleep(0.2)
        await super().close()


def test_live_a_client_that_just_drops_never_leaves_the_seat_taken(live, auth):
    # Review r2 N1: the client vanishes without `bye` while OpenAmika's socket is slow to close; the test client
    # cancels the handler in the middle of that close. The seat must be free for the next connection all the same.
    dialog = SlowDialog()
    client = live(dialog)
    for _ in range(3):
        try:
            with client.websocket_connect("/live", headers=auth) as ws:
                assert ws.receive_json()["type"] == "ready"
        except BaseException as error:  # the test client may surface the handler's cancellation here
            assert type(error).__name__ == "CancelledError"
    with client.websocket_connect("/live", headers=auth) as ws:
        assert ws.receive_json()["type"] == "ready"   # not live_busy
        bye(ws)


def test_live_closes_the_client_only_after_her_seat_is_free(live, auth):
    # Review B1: with a slow close upstream, the client still sees its close after the seat is free, every time.
    dialog = SlowDialog()
    client = live(dialog)
    for n in (1, 2, 3):
        with client.websocket_connect("/live", headers=auth) as ws:
            assert ws.receive_json()["type"] == "ready"
            assert bye(ws) == 1000
            assert dialog.closed == n
    assert dialog.opened == 3


def test_live_a_dropped_openamika_socket_is_openamika_down(live, auth):
    dialog = SlowDialog(react=lambda message: [None] if isinstance(message, dict) else [], drops=True)
    client = live(dialog)
    with client.websocket_connect("/live", headers=auth) as ws:
        ws.receive_json()
        ws.send_json({"type": "end_turn"})
        assert ws.receive_json()["error"] == "openamika_down"
        assert gone(ws) == 1008
    assert dialog.closed == 1
