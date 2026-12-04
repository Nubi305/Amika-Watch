"""Her tone on the voices with one voice each (docs/VOICE.md, "Her tone"): the tag -> tone map, Kokoro's prosody
(blend, speed, pitch, loudness, pause), the voice server handing the Bridge's 【tag】 to a voice that takes it, the
PyTorch Kokoro's wrapper and the studio worker switching reference clips. No model: a stand-in ONNX session and
made-up style vectors. What she sounds like is measured on the Intel runner (tools/tone_measure.py), not here."""
from __future__ import annotations

import asyncio
import io
import json
import sys
from pathlib import Path

import numpy as np
import pytest
import socketio
from aiohttp import web

from amika_brain import onnx_voice
from amika_brain.emotion import DEFAULT_TONE, TONE_OF_TAG, TONES, V1_IDS, VALID_EMOTIONS, VOICE_MAP, tone_of
from amika_brain.onnx_voice import AMIKA_VOICE, PINS, PROSODY, OnnxVoice, Prosody, blend_styles, shape
from amika_brain.voice import TonedVoice, kokoro_state
from conftest import free_port
from openamika_protocol.voice import VoiceServer, sentence_of, tag_of

BRIDGE = Path(__file__).resolve().parents[2] / "amika-watch-bridge"


# ------------------------------------------------------------------------------------------- the map
def test_every_tag_and_every_emotion_has_a_tone():
    assert set(TONE_OF_TAG) == set(V1_IDS) and set(TONE_OF_TAG.values()) == set(TONES)
    assert {tone_of(VOICE_MAP[key]) for key in VALID_EMOTIONS} == set(TONES)  # each tone is reached by some emotion
    for key in VALID_EMOTIONS:
        assert tone_of(key) == TONE_OF_TAG[VOICE_MAP[key]]


@pytest.mark.parametrize("tag, tone", [
    ("happy2", "happy"), ("happy3", "excited"), ("sad3", "sad"), ("caring2", "tender"), ("relieved1", "calm"),
    ("worried1", "worried"), ("angry2", "firm"), ("neutral1", "neutral"), ("【sad1】", "sad"), (" Happy2 ", "happy"),
    ("casual_sad", "sad"), ("intimate_tearful", "sad"), ("excited", "excited"), ("Casual-Happy", "happy"),
])
def test_a_tag_picks_its_tone(tag, tone):
    assert tone_of(tag) == tone


@pytest.mark.parametrize("tag", ["", None, "zzz", "【】", "neutral", "casual_not_an_emotion"])
def test_anything_else_falls_back_to_neutral(tag):
    assert tone_of(tag) == DEFAULT_TONE


def test_the_gateway_answers_the_tag_map_for_kokoro():
    state = kokoro_state()
    assert state["enabled"] and state["engine"] == "kokoro" and state["voice"] == "af_heart" and state["map"] == VOICE_MAP


# ------------------------------------------------------------------------------------------- the prosody
def test_every_tone_is_voiced_and_none_makes_her_first_sound_later():
    assert set(PROSODY) == set(TONES) and PROSODY[DEFAULT_TONE] == Prosody()
    for tone, p in PROSODY.items():
        assert p.speed >= 1.0, tone  # a slower speed makes more audio: a later first sound
        assert abs(sum(w for _, w in p.blend) - 1.0) < 1e-6 and p.blend[0] == (AMIKA_VOICE, p.blend[0][1]), tone
        assert p.blend[0][1] >= 0.6, tone  # af_heart stays most of her
        assert all(f"voices/{name}.bin" in PINS for name, _ in p.blend), tone  # stock voices, pinned by SHA-256
        assert 0.9 <= p.pitch <= 1.1 and 0.5 <= p.gain <= 1.0 and 0 <= p.pause_s <= 0.6, tone


def test_shape_moves_pitch_loudness_and_the_pause_and_leaves_neutral_alone():
    audio = np.sin(np.linspace(0, 200 * np.pi, 24_000)).astype(np.float32)
    assert np.array_equal(shape(audio, Prosody()), audio)
    higher, lower = shape(audio, Prosody(pitch=1.1)), shape(audio, Prosody(pitch=0.9))
    assert abs(len(higher) - 24_000 / 1.1) < 2 and abs(len(lower) - 24_000 / 0.9) < 2
    softer = shape(audio, Prosody(gain=0.5))
    assert np.allclose(softer, audio * 0.5)
    paused = shape(audio, Prosody(pause_s=0.25))
    assert len(paused) == 24_000 + 6_000 and not paused[24_000:].any() and paused.dtype == np.float32
    assert len(shape(np.zeros(0, np.float32), Prosody(pause_s=0.3, pitch=1.1))) == 0  # nothing said: no pause either


@pytest.fixture
def voices(tmp_path):
    """Made-up style vectors (510 x 1 x 256), one constant per stock voice, as the model's voices/*.bin files."""
    (tmp_path / "voices").mkdir()
    values = {}
    for i, name in enumerate(sorted({n for p in PROSODY.values() for n, _ in p.blend})):
        values[name] = float(i + 1)
        np.full((510, 1, 256), values[name], dtype=np.float32).tofile(tmp_path / "voices" / f"{name}.bin")
    return tmp_path, values


def test_each_tone_blends_its_stock_voices_and_neutral_is_her_own_unchanged(voices):
    folder, values = voices
    styles = blend_styles(str(folder))
    assert set(styles) == set(TONES)
    for tone, p in PROSODY.items():
        assert styles[tone].shape == (510, 1, 256)
        assert np.allclose(styles[tone], sum(values[n] * w for n, w in p.blend))
    assert np.array_equal(styles["neutral"], np.full((510, 1, 256), values[AMIKA_VOICE], dtype=np.float32))


class FakeSession:
    """The ONNX session: records what it was given and answers 0.1 s of audio per token at speed 1."""

    def __init__(self):
        self.calls = []

    def run(self, _outputs, feeds):
        self.calls.append(feeds)
        n = int(2_400 * (feeds["input_ids"].shape[1] - 2) / float(feeds["speed"][0]))
        return [np.full((1, n), 0.5, dtype=np.float32)]


@pytest.fixture
def kokoro(voices):
    folder, values = voices
    voice = OnnxVoice.__new__(OnnxVoice)  # no model, no phonemes: one token per letter
    voice.styles, voice.session = blend_styles(str(folder)), FakeSession()
    voice.style = voice.styles[DEFAULT_TONE]
    voice.tokens = lambda text: [1] * sum(c.isalpha() for c in text)
    import threading

    voice.lock = threading.Lock()
    return voice, values


def test_kokoro_speaks_each_tag_in_its_tone(kokoro):
    voice, values = kokoro
    assert voice.takes_tag
    stock = voice.speak("Hello there.")
    assert len(stock) == 2_400 * 10 and np.allclose(stock, 0.5)
    assert voice.session.calls[-1]["speed"][0] == 1.0 and np.allclose(voice.session.calls[-1]["style"], values[AMIKA_VOICE])
    sad = voice.speak("Hello there.", "af_heart", "sad1")
    p = PROSODY["sad"]
    assert np.allclose(voice.session.calls[-1]["style"], sum(values[n] * w for n, w in p.blend))
    assert abs(len(sad) - (int(24_000 / p.speed) / p.pitch + 24_000 * p.pause_s)) < 3
    assert abs(float(sad[:100].mean()) - 0.5 * p.gain) < 1e-6 and not sad[-int(24_000 * p.pause_s):].any()
    excited = voice.speak("Hello there.", "af_heart", "happy3")
    assert voice.session.calls[-1]["speed"][0] == pytest.approx(PROSODY["excited"].speed)
    assert len(excited) < len(stock)  # quicker and higher
    assert np.array_equal(voice.speak("Hello there.", "af_heart", "not-a-tag"), stock)  # unknown: her stock voice
    assert len(voice.speak("...", "af_heart", "sad1")) == 0


def test_the_pytorch_kokoro_gets_the_same_tone_after_the_model():
    class Plain:
        name = "kokoro"

        def speak(self, text, voice="af_heart"):
            return np.full(24_000, 0.5, dtype=np.float32)

    toned = TonedVoice(Plain())
    assert toned.takes_tag and toned.name == "kokoro"
    assert np.array_equal(toned.speak("Hi."), Plain().speak("Hi."))
    assert np.allclose(toned.speak("Hi.", "af_heart", "sad2"), shape(Plain().speak("Hi."), PROSODY["sad"]))


# ------------------------------------------------------------------------------------------- the voice server
def test_the_tag_comes_off_the_request_text():
    assert tag_of("【sad2】.I miss it.") == "sad2" and sentence_of("【sad2】.I miss it.") == "I miss it."
    assert tag_of("No tag.") == "" and tag_of("【broken.") == "" and tag_of("") == ""


class Recorder:
    def __init__(self, takes_tag: bool):
        self.takes_tag, self.calls = takes_tag, []

    def speak(self, text, voice="af_heart", **kwargs):
        self.calls.append((text, voice, kwargs))
        return np.zeros(2_400, dtype=np.float32)


@pytest.mark.parametrize("takes_tag", [True, False])
def test_the_voice_server_hands_the_tag_only_to_a_voice_that_takes_it(takes_tag):
    async def go():
        voice = Recorder(takes_tag)
        runner = web.AppRunner(VoiceServer(voice, "af_heart").app)
        await runner.setup()
        port = free_port()
        await web.TCPSite(runner, "127.0.0.1", port).start()
        client = socketio.AsyncClient()
        got: asyncio.Future = asyncio.get_running_loop().create_future()
        client.on("audio_ready", lambda data: got.done() or got.set_result(data))
        try:
            await client.connect(f"http://127.0.0.1:{port}", transports=["websocket"])
            await client.emit("tts_request_gateway", {"task_id": "k", "turn_id": "t", "text": "【sad2】.I miss it.",
                                                      "character_id": "af_heart"})
            await asyncio.wait_for(got, 10)
        finally:
            await client.disconnect()
            await runner.cleanup()
        return voice.calls

    calls = asyncio.run(go())
    assert calls == [("I miss it.", "af_heart", {"tag": "sad2"} if takes_tag else {})]


# ------------------------------------------------------------------------------------------- the studio worker
def _serve_worker(tmp_path, monkeypatch, lines):
    """studio/genie_worker.py `serve` with a stand-in genie_tts: its answers, and each reference it was set to."""
    sys.path.insert(0, str(BRIDGE))
    from studio import genie_worker

    folder = tmp_path / "voice"
    (folder / "tones").mkdir(parents=True, exist_ok=True)
    for name in ("reference.wav", "tones/sad.wav"):
        (folder / name).write_bytes(b"made-up")
    (tmp_path / "outside.wav").write_bytes(b"made-up")
    link = folder / "tones" / "link.wav"
    if not link.exists():
        link.symlink_to(tmp_path / "outside.wav")
    (folder / "voice.json").write_text(json.dumps({"language": "en", "onnx_dir": "onnx", "genie_data": "GenieData",
                                                   "reference_audio": "reference.wav", "reference_text": "Neutral line."}))
    sets, said = [], []

    class Genie:
        def load_character(self, **_):
            pass

        def set_reference_audio(self, **kwargs):
            sets.append((Path(kwargs["audio_path"]).name, kwargs["audio_text"]))

        async def tts_async(self, **kwargs):
            said.append(kwargs["text"])
            yield b"\0\0" * 320

    monkeypatch.setattr(genie_worker, "_import_genie", lambda _data: Genie())
    monkeypatch.setattr(sys, "stdin", io.StringIO("".join(json.dumps(line) + "\n" for line in lines)))
    out = io.StringIO()
    monkeypatch.setattr(sys, "stdout", out)
    args = type("Args", (), {"voice": str(folder / "voice.json")})()
    assert asyncio.run(genie_worker.serve(args)) == 0
    return [json.loads(line) for line in out.getvalue().splitlines()], sets, said, folder


def test_the_studio_worker_without_a_reference_says_lines_exactly_as_before(tmp_path, monkeypatch):
    lines = [{"id": str(i), "cmd": "say", "text": f"Line {i}."} for i in range(3)]
    answers, sets, said, _ = _serve_worker(tmp_path, monkeypatch, lines)
    assert answers[0] == {"ready": True} and all(a["ok"] for a in answers[1:]) and [a["id"] for a in answers[1:]] == ["0", "1", "2"]
    assert sets == [("reference.wav", "Neutral line.")] and said == ["Line 0.", "Line 1.", "Line 2."]  # set once, at start


def test_the_studio_worker_switches_reference_per_line(tmp_path, monkeypatch):
    sad = {"audio": "tones/sad.wav", "text": "Sad line."}
    lines = [{"id": "1", "cmd": "say", "text": "Hi."}, {"id": "2", "cmd": "say", "text": "Hi.", "reference": sad},
             {"id": "3", "cmd": "say", "text": "Hi.", "reference": sad}, {"id": "4", "cmd": "say", "text": "Hi."}]
    answers, sets, _, _ = _serve_worker(tmp_path, monkeypatch, lines)
    assert [a["ok"] for a in answers[1:]] == [True, True, True, True]
    # neutral at start; sad once (the same clip twice is not set again); back to neutral for the plain line
    assert sets == [("reference.wav", "Neutral line."), ("sad.wav", "Sad line."), ("reference.wav", "Neutral line.")]


@pytest.mark.parametrize("name, reference", [
    ("a path out with ..", {"audio": "../outside.wav", "text": "x"}),
    ("a .. that comes back in", {"audio": "tones/../tones/sad.wav", "text": "x"}),
    ("an absolute path", {"audio": "ABSOLUTE", "text": "x"}),
    ("an absolute path inside the folder", {"audio": "ABSOLUTE_INSIDE", "text": "x"}),
    ("a link out of the folder", {"audio": "tones/link.wav", "text": "x"}),
    ("a file that is not there", {"audio": "tones/none.wav", "text": "x"}),
    ("no line", {"audio": "tones/sad.wav", "text": " "}),
    ("not an object", "tones/sad.wav"),
])
def test_the_studio_worker_refuses_a_reference_outside_its_folder(tmp_path, monkeypatch, name, reference):
    if isinstance(reference, dict) and reference["audio"] == "ABSOLUTE":
        reference = {**reference, "audio": str(tmp_path / "outside.wav")}
    if isinstance(reference, dict) and reference["audio"] == "ABSOLUTE_INSIDE":
        reference = {**reference, "audio": str(tmp_path / "voice" / "tones" / "sad.wav")}
    lines = [{"id": "1", "cmd": "say", "text": "Hi.", "reference": reference}, {"id": "2", "cmd": "say", "text": "Hi."}]
    answers, sets, said, _ = _serve_worker(tmp_path, monkeypatch, lines)
    assert answers[1] == {"id": "1", "ok": False, "error": "ValueError"}, name
    assert answers[2]["ok"] and sets == [("reference.wav", "Neutral line.")] and said == ["Hi."]  # nothing switched, worker alive


def test_every_tag_the_bridge_sends_reaches_speak_intact():
    """Each of the Bridge's VOICE_MAP tags survives `【tag】.sentence` -> the voice server -> speak(tag=...) -> its tone."""
    async def go():
        voice = Recorder(True)
        runner = web.AppRunner(VoiceServer(voice, "af_heart").app)
        await runner.setup()
        port = free_port()
        await web.TCPSite(runner, "127.0.0.1", port).start()
        client = socketio.AsyncClient()
        tags = sorted(set(VOICE_MAP.values()))
        done: asyncio.Future = asyncio.get_running_loop().create_future()
        got = []

        def ready(data):
            got.append(data)
            if len(got) == len(tags) and not done.done():
                done.set_result(True)

        client.on("audio_ready", ready)
        try:
            await client.connect(f"http://127.0.0.1:{port}", transports=["websocket"])
            for i, tag in enumerate(tags):
                await client.emit("tts_request_gateway", {"task_id": f"k{i}", "turn_id": "t", "text": f"【{tag}】.Line {i}.",
                                                          "character_id": "af_heart"})
            await asyncio.wait_for(done, 20)
        finally:
            await client.disconnect()
            await runner.cleanup()
        return tags, voice.calls

    tags, calls = asyncio.run(go())
    assert [c[2]["tag"] for c in calls] == tags and [c[0] for c in calls] == [f"Line {i}." for i in range(len(tags))]
    assert [tone_of(c[2]["tag"]) for c in calls] == [TONE_OF_TAG[t] for t in tags]


# ------------------------------------------------------------------------------------------- the judge's own measures
def test_the_measure_tool_finds_a_made_up_pitch_and_a_clear_difference():
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
    import tone_measure

    t = np.arange(24_000) / 24_000
    hum = (0.3 * np.sin(2 * np.pi * 220 * t)).astype(np.float32)
    padded = np.concatenate([np.zeros(12_000, np.float32), hum, np.zeros(12_000, np.float32)])
    assert abs(len(tone_measure.trim(padded)) - 24_000) <= 1_024  # silence around it is not speech
    f0 = tone_measure.yin(hum, 24_000)
    assert len(f0) > 50 and abs(float(np.median(f0)) - 220) < 3
    assert tone_measure.cohen_d([1.0, 1.1, 0.9], [2.0, 2.1, 1.9]) == pytest.approx(-10.0)
    assert set(tone_measure.TAG) == set(TONES) and all(tone_of(tag) == tone for tone, tag in tone_measure.TAG.items())
