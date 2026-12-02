"""testkit's OpenAmika stand-in speaks her protocols well enough for the Bridge's live client, unchanged
(bridge/openamika_live.py), and the talk-loop harness scores what it should. No models: the stand-in's services run
with stub models here (the real ones are exercised by tests/test_talk_loop_live.py, TALK_LOOP=standin)."""
from __future__ import annotations

import asyncio
import base64
import io
import json
import re
import socket
import sys
import time
import wave
from pathlib import Path
from types import SimpleNamespace

import httpx
import numpy as np
import pytest
import socketio
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "testkit"))
import talkloop  # noqa: E402
from openamika_standin.brain import Brain, tone_of  # noqa: E402
from openamika_standin.gateway import Gateway  # noqa: E402
from openamika_standin.models import spoken, wav_bytes, wav_to_float  # noqa: E402
from openamika_standin.vision import Vision  # noqa: E402
from openamika_standin.voice import VoiceServer, sentence_of  # noqa: E402

from bridge.app import create_app  # noqa: E402
from bridge.config import load_settings  # noqa: E402
from bridge.logging_setup import setup_logging  # noqa: E402
from bridge.openamika import FALLBACK_TEXT  # noqa: E402
from bridge.storage import Storage  # noqa: E402
from conftest import API_KEY, NOW  # noqa: E402
from fakes import ServerHost  # noqa: E402

AUTH = {"X-API-Key": API_KEY}
CONTEXT = {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}


class StubEar:
    name = "stub-ear"

    def __init__(self) -> None:
        self.heard: list[tuple[int, float]] = []  # (rate, seconds) of each upload
        self.text = "My name is Sam."

    def transcribe(self, wav: bytes) -> str:
        with wave.open(io.BytesIO(wav)) as reader:
            self.heard.append((reader.getframerate(), reader.getnframes() / reader.getframerate()))
        return self.text


class StubMind:
    """Answers from the history it is given, so memory and pruning show in the reply."""

    def __init__(self) -> None:
        self.calls: list[tuple[list, str, str]] = []
        self.delay_s = 0.0
        self.fail = False

    def reply(self, history, text, context, stop) -> str:
        self.calls.append((list(history), text, context))
        end = time.monotonic() + self.delay_s
        while time.monotonic() < end and not stop.is_set():
            time.sleep(0.01)
        if self.fail:
            raise RuntimeError("model crashed")
        if "name" in text.lower() and "?" in text:
            names = [said.split("is ", 1)[1].rstrip(".") for said, _ in history if said.lower().startswith("my name is")]
            return f"Your name is {names[-1]}!" if names else "I don't know yet?"
        return f"Okay. I heard {len(history)} turns before this one."


class StubVoice:
    def __init__(self) -> None:
        self.said: list[tuple[str, str]] = []
        self.fail_on = ""

    def speak(self, text: str, voice: str = "af_heart") -> np.ndarray:
        self.said.append((text, voice))
        if self.fail_on and self.fail_on in text:
            raise RuntimeError("could not")
        t = np.arange(int(24_000 * (0.2 + 0.02 * len(text)))) / 24_000
        return (0.3 * np.sin(2 * np.pi * 300 * t)).astype(np.float32)


@pytest.fixture(scope="module")
def host():
    h = ServerHost()
    yield h
    h.close()


@pytest.fixture
def standin(host):
    ear, mind, voice, vision = StubEar(), StubMind(), StubVoice(), Vision()

    async def build():  # aiohttp apps and the voice server's queue belong to the host's loop
        return Brain(mind), Gateway(ear, "af_heart", vision.frame), VoiceServer(voice, "af_heart")

    brain, gateway, voice_server = host.run(build())
    env = SimpleNamespace(ear=ear, mind=mind, voice=voice, vision=vision, brain=brain, voice_server=voice_server, host=host,
                          brain_url=host.start(brain.app), base_url=host.start(gateway.app),
                          voice_url=host.start(voice_server.app), vision_url=host.start(vision.app), storages=[])
    yield env
    for url in (env.brain_url, env.base_url, env.voice_url, env.vision_url):
        if host.running(url):
            host.stop(url, graceful=False)
    for storage in env.storages:
        storage.close()


def bridge(standin, log_dir, **extra) -> TestClient:
    settings = load_settings({"BRIDGE_API_KEY": API_KEY, "BRIDGE_LOG_DIR": str(log_dir), "OPENAMIKA_MODE": "live",
                              "OPENAMIKA_BASE_URL": standin.base_url, "OPENAMIKA_BRAIN_URL": standin.brain_url,
                              "OPENAMIKA_TTS_URL": standin.voice_url, "OPENAMIKA_VISION_URL": standin.vision_url,
                              "VISION_PROVIDER": "openamika", "TALK_TIMEOUT_S": "10", "BONJOUR": "off", **extra})
    storage = Storage(None)
    standin.storages.append(storage)
    return TestClient(create_app(settings, logger=setup_logging(log_dir, [API_KEY], to_stdout=False), now=lambda: NOW,
                                 storage=storage))


def talk(client: TestClient, text: str):
    return client.post("/talk", json={"session_id": "s1", "text": text, "context": CONTEXT}, headers=AUTH)


def pcm_line(seconds: float = 1.0) -> bytes:
    t = np.arange(int(24_000 * seconds)) / 24_000
    return (0.3 * np.sin(2 * np.pi * 200 * t) * 32767).astype("<i2").tobytes()


# ------------------------------------------------------------------------------------------------ protocol
def test_a_spoken_turn_goes_through_her_ear_brain_and_voice(standin, log_dir):
    with bridge(standin, log_dir) as client:
        assert client.get("/health").json()["openamika"] == "up"
        r = client.post("/audio", json={"session_id": "s1", "audio_base64": base64.b64encode(pcm_line(1.0)).decode(),
                                        "context": CONTEXT}, headers=AUTH)
    reply = r.json()
    assert r.status_code == 200 and reply["transcript"] == "My name is Sam." and not reply["fallback"]
    assert standin.ear.heard == [(24_000, 1.0)]  # the Watch's PCM arrived as a 24 kHz WAV file
    assert reply["text"] == "Okay. I heard 0 turns before this one." and reply["emotion"] == "casual_smile"
    pcm = np.frombuffer(base64.b64decode(reply["audio_base64"]), dtype="<i2")
    assert len(pcm) > 24_000 * 0.5 and not talkloop.audio_problems(pcm.tobytes())
    assert standin.voice.said[0] == ("Okay.", "af_heart")  # one request per sentence, her voice from the voice map
    assert "[Context: time 2026-12-01T15:00:00-05:00" in standin.mind.calls[0][2]  # the Bridge's context line reaches her
    assert set(dict(p.split(";dur=") for p in r.headers["server-timing"].split(", "))) == {"stt", "brain", "tts"}


def test_b_she_remembers_protected_turns(standin, log_dir):
    with bridge(standin, log_dir) as client:
        talk(client, "My name is Sam.")
        for line in ("I like the sea.", "Green is nice.", "It rained."):
            talk(client, line)
        reply = talk(client, "What's my name?").json()
    assert reply["text"] == "Your name is Sam!" and reply["emotion"] == "casual_happy"
    assert len(standin.mind.calls[-1][0]) == 4
    assert [t.speech_done and t.protected for t in standin.brain.history] == [True] * 5  # the Bridge's protect + speech_done
    assert all(t.archived for t in standin.brain.history)


def test_d_a_new_message_drops_an_unprotected_turn_and_stops_its_generation(standin, host):
    standin.mind.delay_s = 5.0

    async def run():
        sio = socketio.AsyncClient()
        seen: list[tuple[str, str]] = []
        for event in ("begin", "surface_done", "end"):
            sio.on(event, lambda data, _e=event: seen.append((_e, data["turn_id"])))
        await sio.connect(standin.brain_url, transports=["websocket"])
        await sio.emit("message", {"text": "Tell me a long story.", "turn_id": "t1", "context": ""})
        await asyncio.sleep(0.3)
        standin.mind.delay_s = 0.0
        await sio.emit("message", {"text": "Never mind.", "turn_id": "t2", "context": ""})
        for _ in range(100):
            if ("end", "t2") in seen:
                break
            await asyncio.sleep(0.05)
        await sio.disconnect()
        return seen

    started = time.monotonic()
    seen = asyncio.run(run())
    assert ("end", "t2") in seen and ("surface_done", "t2") in seen
    assert ("surface_done", "t1") not in seen and ("end", "t1") not in seen  # dropped with no `end` (PROTOCOL 1.3)
    assert time.monotonic() - started < 4  # the first generation was stopped, not waited out
    assert [t.turn_id for t in standin.brain.history] == ["t2"]


def test_protect_with_nothing_to_protect_and_empty_text(standin):
    async def run():
        sio = socketio.AsyncClient()
        errors: list[dict] = []
        sio.on("error", lambda data: errors.append(data))
        await sio.connect(standin.brain_url, transports=["websocket"])
        ack = await sio.call("protect", {}, timeout=5)
        await sio.emit("message", {"text": "  ", "turn_id": "t0"})
        await asyncio.sleep(0.3)
        await sio.disconnect()
        return ack, errors

    ack, errors = asyncio.run(run())
    assert ack == {"ok": False} and [e["message"] for e in errors] == ["无 turn 可保护", "text 必填"]


def test_e_a_model_failure_is_the_brain_down_fallback_then_she_recovers(standin, log_dir):
    with bridge(standin, log_dir) as client:
        standin.mind.fail = True
        broken = talk(client, "Hello?")
        standin.mind.fail = False
        back = talk(client, "Hello again.")
    assert broken.status_code == 503 and broken.json()["fallbackText"] == FALLBACK_TEXT
    assert back.status_code == 200 and back.json()["text"].startswith("Okay.")


def test_a_voice_failure_gives_the_text_without_audio(standin, log_dir):
    standin.voice.fail_on = "heard"
    with bridge(standin, log_dir) as client:
        reply = talk(client, "Hi").json()
    assert reply["text"] and reply["audio_base64"] is None and reply["error"] == "tts_failed"


def test_look_v1_through_the_camera_socket_and_vision(standin, log_dir):
    from PIL import Image

    photo = io.BytesIO()
    Image.new("RGB", (32, 24), (200, 160, 120)).save(photo, "JPEG")
    with bridge(standin, log_dir) as client:
        r = client.post("/look", json={"photo_base64": base64.b64encode(photo.getvalue()).decode()}, headers=AUTH)
    assert r.status_code == 200 and r.json()["description"].startswith("I can see a photo (frame 1,")
    assert httpx.get(f"{standin.vision_url}/api/health").json()["feed_connected"] is True


def test_gateway_health_and_voice_map_and_asr_shapes(standin):
    health = httpx.get(f"{standin.base_url}/health").json()
    assert health["status"] == "ok" and health["model"] == "stub-ear"
    vmap = httpx.get(f"{standin.base_url}/api/voice_map").json()
    assert vmap["enabled"] is True and vmap["voice"] == "af_heart"
    wav = talkloop.wav_of(pcm_line(0.5))
    r = httpx.post(f"{standin.base_url}/api/v1/asr", files=[("files", ("a.wav", wav)), ("files", ("b.wav", wav))],
                   data={"keys": "one,two", "lang": "en"}).json()
    assert [item["key"] for item in r["result"]] == ["one", "two"]
    assert r["result"][0]["raw_text"].startswith("<|en|>") and r["result"][0]["clean_text"] == "My name is Sam."
    standin.ear.text = ""
    assert httpx.post(f"{standin.base_url}/api/v1/asr", files={"files": ("a.wav", wav)}).json()["result"] == []
    assert httpx.post(f"{standin.base_url}/api/v1/asr", data={"keys": "x"}).status_code == 400
    assert httpx.get(f"{standin.voice_url}/ping").text == "ok"
    assert httpx.get(f"{standin.brain_url}/api/evo/health").json()["status"] == "ok"


# ------------------------------------------------------------------------------------------------ helpers
def test_spoken_text_and_tone_and_sentences():
    assert spoken("Amika: Hi there! 😊 *smiles* I'm **here**. One. Two. Three.") == "Hi there! I'm here. One."
    assert tone_of("Really?") == "casual_curious" and tone_of("Yay!") == "casual_happy" and tone_of("Ok.") == "casual_smile"
    assert sentence_of("【neutral1】.Hello there.") == "Hello there." and sentence_of("plain") == "plain"


def test_wav_round_trip_and_resampling():
    tone = (0.5 * np.sin(2 * np.pi * 440 * np.arange(24_000) / 24_000)).astype(np.float32)
    back = wav_to_float(wav_bytes(tone, 24_000), 16_000)
    assert len(back) == 16_000 and abs(float(np.max(np.abs(back))) - 0.5) < 0.01
    stereo = io.BytesIO()
    with wave.open(stereo, "wb") as writer:
        writer.setnchannels(2), writer.setsampwidth(2), writer.setframerate(16_000)
        writer.writeframes(np.zeros(3200, dtype="<i2").tobytes())
    assert len(wav_to_float(stereo.getvalue(), 16_000)) == 1600


def test_word_error_rate():
    assert talkloop.wer("Hi Amika, what time is it?", "hi amika what time is it") == 0.0
    assert talkloop.wer("Hi Amika, what time is it?", "Hi, Amica. What time is it?") == pytest.approx(1 / 6)
    assert talkloop.wer("one two three", "one three") == pytest.approx(1 / 3)  # a deletion
    assert talkloop.wer("one two", "one two three four") == 1.0  # insertions
    assert talkloop.wer("", "") == 0.0 and talkloop.wer("", "x") == 1.0
    assert talkloop.words("It's 15:00!") == ["its", "15", "00"]


def test_persona_and_audio_checks():
    assert talkloop.persona_problems("Hi! It's three o'clock, and you have two messages.") == []
    assert talkloop.persona_problems("As an AI language model, I cannot.") == ["says 'language model'", "says 'as an ai'"]
    assert "emoji" in talkloop.persona_problems("Hi 😊") and talkloop.persona_problems("") == ["empty"]
    assert talkloop.audio_problems(b"") == ["no audio"] and talkloop.audio_problems(b"\x00") == ["odd byte count: not 16-bit PCM"]
    assert talkloop.audio_problems(np.zeros(24_000, dtype="<i2").tobytes())[0].startswith("near silence")
    assert talkloop.audio_problems(np.full(24_000, 32767, dtype="<i2").tobytes()) == ["clipped"]
    assert talkloop.audio_problems(pcm_line(0.1)) == ["only 0.10 s"]
    assert talkloop.audio_problems(pcm_line(1.0)) == []


def test_wav_pcm_reads_only_the_watch_format(tmp_path):
    good, bad = tmp_path / "good.wav", tmp_path / "bad.wav"
    good.write_bytes(talkloop.wav_of(pcm_line(0.5)))
    bad.write_bytes(talkloop.wav_of(pcm_line(0.5), rate=16_000))
    assert talkloop.wav_pcm(good) == pcm_line(0.5)
    with pytest.raises(ValueError):
        talkloop.wav_pcm(bad)


def test_the_cable_can_be_pulled_and_put_back(host):
    from aiohttp import web

    async def answer(_request):
        return web.Response(text="her brain")

    app = web.Application()
    app.router.add_get("/", answer)
    upstream = host.start(app)
    cable = talkloop.Cable(upstream)
    try:
        cable.plug_in()
        assert httpx.get(cable.url).text == "her brain"
        with httpx.Client() as held:  # a connection that stays open breaks when the cable is pulled
            assert held.get(cable.url).text == "her brain"
            cable.pull()
            with pytest.raises(httpx.HTTPError):
                held.get(cable.url)
        cable.plug_in()
        assert httpx.get(cable.url).text == "her brain"
    finally:
        cable.close()
        host.stop(upstream)


def test_the_cable_closes_a_client_when_the_brain_is_not_there():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        dead = s.getsockname()[1]
    cable = talkloop.Cable(f"http://127.0.0.1:{dead}")
    try:
        cable.plug_in()
        with pytest.raises(httpx.HTTPError):
            httpx.get(cable.url, timeout=2)
    finally:
        cable.close()


def test_scorecard_writes_json_and_markdown(tmp_path, monkeypatch):
    monkeypatch.setenv("TALK_LOOP_SCORECARD", str(tmp_path / "card.json"))
    monkeypatch.setenv("TALK_LOOP", "standin")
    card = talkloop.Scorecard()
    card.data["models"] = {"ear": "e"}
    card.turn("greeting", stt_ms=500.0, brain_ms=2000.0, tts_ms=1500.0, total_ms=4100, user_wer=0.08, reply_wer=0.0)
    card.turn("barge", total_ms=9000)
    card.check("a", True, user_wer=0.08)
    card.check("b", False)
    path = card.write()
    assert json.loads(path.read_text())["checks"]["b"]["passed"] is False
    md = path.with_suffix(".md").read_text()
    assert "Checks passed: 1/2" in md and "| greeting | 500.0 | 2000.0 | 1500.0 | 4100 | 0.08 | 0.00 |" in md
    assert "| barge | - | - | - | 9000 | - | - |" in md and "| b | FAIL |" in md


def test_scorecard_shows_what_she_heard_and_said(tmp_path, monkeypatch):
    monkeypatch.setenv("TALK_LOOP_SCORECARD", str(tmp_path / "card.json"))
    card = talkloop.Scorecard()
    card.turn("ask_name", total_ms=3000, heard="What's my name?", said="Your name is Sam.")
    card.turn("shape_1", heard="My name is Sam. / What's my | name?", said="Your name\nis Sam.")
    md = card.write().with_suffix(".md").read_text()
    assert "| ask_name | What's my name? | Your name is Sam. |" in md
    assert "| shape_1 | My name is Sam. / What's my / name? | Your name is Sam. |" in md  # one table row each
    assert "| shape_1 | - |" not in md  # no timing row for a turn that was not timed


def test_the_name_check_wants_his_name_and_never_hers_for_him():
    assert talkloop.name_problems("Your name is Sam. How can I help you today?") == []
    assert talkloop.name_problems("You're Sam, and I'm Amika!") == []
    assert talkloop.name_problems("My name is Amika, and yours is Sam.") == []
    assert talkloop.name_problems("Your name is Amika. How can I help you today?") == [
        "does not say Sam", "calls the user Amika (her own name)"]  # the lead's failing answer (run 46923076146)
    assert talkloop.name_problems("Sam? No, you are Amica.") == ["calls the user Amica (her own name)"]
    assert talkloop.name_problems("I don't know your name yet.") == ["does not say Sam"]
    assert talkloop.name_problems("Samantha, right?") == ["does not say Sam"]


def test_memory_shapes_are_transcripts_the_loop_accepts_and_differ_only_in_punctuation_and_her_spelling():
    from openamika_standin.__main__ import LINES
    from test_talk_loop_live import USER_WER_MAX

    shapes = talkloop.memory_variants(LINES)
    assert shapes[0] == LINES and len({tuple(s.items()) for s in shapes}) == len(shapes) >= 6
    assert shapes[1]["greeting"] == "Hi, Amica. What time is it? And do I have any messages?"  # as base.en wrote it
    assert (shapes[1]["name"], shapes[2]["name"]) == ("My name is Sam", "My name is Sam.")  # the full stop that flipped it
    for shape in shapes:
        assert set(shape) == set(LINES)
        for name in talkloop.MEMORY_ORDER:
            assert talkloop.wer(LINES[name], shape[name]) < USER_WER_MAX, shape[name]  # (b) would take this transcript
            # the same words: only punctuation and "Amica" for "Amika"
            assert [w.replace("amica", "amika") for w in talkloop.words(shape[name])] == talkloop.words(LINES[name])
        assert all(shape[name] == LINES[name] for name in ("hobby", "color", "weather"))


def test_the_stand_in_persona_says_whose_name_is_whose():
    from openamika_standin.models import PERSONA

    assert "Amika is your name, not the user's" in PERSONA and "the one they told you" in PERSONA


def test_lines_must_exist_outside_stand_in_mode(tmp_path, monkeypatch):
    monkeypatch.setenv("TALK_LOOP", "openamika")
    monkeypatch.setenv("TALK_LOOP_LINES", str(tmp_path))
    with pytest.raises(RuntimeError, match="no user lines"):
        talkloop.ensure_lines()
    (tmp_path / "lines.json").write_text(json.dumps({"name": "My name is Sam."}))
    assert talkloop.ensure_lines() == {"name": "My name is Sam."}


def test_the_user_lines_are_made_up():
    from openamika_standin.__main__ import LINES

    assert LINES["ask_name"] == "What's my name?" and "Sam" in LINES["name"]
    assert LINES["greeting"] == "Hi Amika, what time is it, and do I have any messages?"


def test_live_tests_skip_without_talk_loop(monkeypatch):
    monkeypatch.delenv("TALK_LOOP", raising=False)
    assert talkloop.mode() == ""


# ------------------------------------------------------------------------------------------------ pinned models
def test_model_files_are_checked_by_sha256_before_load(tmp_path):
    from openamika_standin.models import ModelFileChanged, sha256_of, verify

    (tmp_path / "voices").mkdir()
    (tmp_path / "model.bin").write_bytes(b"weights")
    (tmp_path / "voices" / "af_heart.pt").write_bytes(b"voice")
    pins = {"model.bin": sha256_of(str(tmp_path / "model.bin")), "voices/af_heart.pt": sha256_of(str(tmp_path / "voices" / "af_heart.pt"))}
    verify(str(tmp_path), pins)  # unchanged: fine
    (tmp_path / "model.bin").write_bytes(b"weights, swapped")
    with pytest.raises(ModelFileChanged, match="model.bin: sha256"):
        verify(str(tmp_path), pins)
    with pytest.raises(ModelFileChanged, match="missing"):
        verify(str(tmp_path), {"tokenizer.json": "0" * 64})


def test_every_model_pins_its_weights_and_revision():
    from openamika_standin import models

    assert models.PINS[models.VOICE_REPO]["kokoro-v1_0.pth"] == "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"
    assert models.PINS[models.VOICE_REPO]["voices/af_heart.pt"] == "0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff"
    assert "model.bin" in models.PINS[models.EAR_REPO] and "model.safetensors" in models.PINS[models.MIND_REPO]
    assert {f"voices/{v}.pt" for v in (models.AMIKA_VOICE, models.USER_VOICE)} <= set(models.PINS[models.VOICE_REPO])
    assert all(re.fullmatch(r"[0-9a-f]{40}", rev) for rev in (models.EAR_REV, models.MIND_REV, models.VOICE_REV))
    assert all(re.fullmatch(r"[0-9a-f]{64}", h) for pins in models.PINS.values() for h in pins.values())
    for name, (repo, rev, first) in models.JUDGES.items():
        assert re.fullmatch(r"[0-9a-f]{40}", rev) and first in models.PINS[repo], name
    assert models.DEFAULT_JUDGE == "qwen2.5-7b"
    seven = models.PINS[models.JUDGES["qwen2.5-7b"][0]]
    assert sorted(seven) == ["qwen2.5-7b-instruct-q4_k_m-00001-of-00002.gguf", "qwen2.5-7b-instruct-q4_k_m-00002-of-00002.gguf"]


def test_cached_models_load_without_asking_hugging_face(tmp_path, monkeypatch):
    """A cached, unchanged snapshot is used as is (no network: Hugging Face's API rate-limits shared CI runners);
    a changed cached file makes it download again, and the download is checked too."""
    import types
    from openamika_standin import models

    (tmp_path / "w.bin").write_bytes(b"weights")
    calls = []

    def snapshot_download(repo, revision, allow_patterns, local_files_only=False):
        calls.append(local_files_only)
        return str(tmp_path)

    monkeypatch.setitem(sys.modules, "huggingface_hub", types.SimpleNamespace(snapshot_download=snapshot_download))
    monkeypatch.setitem(models.PINS, "made/up", {"w.bin": models.sha256_of(str(tmp_path / "w.bin"))})
    assert models.snapshot("made/up", "0" * 40) == str(tmp_path) and calls == [True]
    (tmp_path / "w.bin").write_bytes(b"swapped")
    calls.clear()
    with pytest.raises(models.ModelFileChanged):
        models.snapshot("made/up", "0" * 40)
    assert calls == [True, False]
