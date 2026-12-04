"""Her own voice through Genie (genie_voice.py, decision D-63), against the studio's fake worker
(amika-watch-bridge/tests/fakes/genie.py: the same JSON-lines protocol as studio/genie_worker.py, no model)."""
from __future__ import annotations

import asyncio
import io
import json
import os
import subprocess
import sys
import wave
from pathlib import Path

import httpx
import pytest
import socketio

import numpy as np

from amika_brain import genie_voice
from amika_brain.emotion import VOICE_MAP
from amika_brain.genie_voice import GenieError, GenieVoice
from amika_brain.voice import choose_voice, genie_state, why_this_voice
from conftest import free_port

ROOT = Path(__file__).resolve().parents[1]
BRIDGE = ROOT.parent / "amika-watch-bridge"
sys.path.insert(0, str(BRIDGE / "tests" / "fakes"))
from genie import fake_python  # noqa: E402


@pytest.fixture
def studio(tmp_path, monkeypatch):
    """A converted voice as `amika-studio voice` leaves it, and a python that runs the fake worker."""
    folder = tmp_path / "AmikaStudio" / "voice"
    folder.mkdir(parents=True)
    (folder / "voice.json").write_text(json.dumps({"schema": "amika-fallback-voice/1", "language": "en", "onnx_dir": "onnx",
                                                   "genie_data": "GenieData", "reference_audio": "ref.wav", "reference_text": "x"}))
    for key in [k for k in os.environ if k.startswith(("FAKE_GENIE_", "AMIKA_BRAIN_", "FALLBACK_VOICE_"))]:
        monkeypatch.delenv(key)
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_DIR", str(folder))
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_PYTHON", str(fake_python(tmp_path / "bin")))
    return folder


def test_it_is_ready_only_with_a_converted_voice_the_worker_and_its_python(studio, tmp_path, monkeypatch):
    assert genie_voice.ready() == (True, f"her converted voice in {studio}")
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_PYTHON", str(tmp_path / "no-python"))
    assert genie_voice.ready() == (False, "the python named for Genie does not exist")
    monkeypatch.delenv("AMIKA_BRAIN_GENIE_PYTHON")
    assert genie_voice.ready(bridge_dir=tmp_path)[1].startswith("the studio's worker")
    (tmp_path / "studio").mkdir()
    (tmp_path / "studio" / "genie_worker.py").write_text("")
    assert genie_voice.ready(bridge_dir=tmp_path)[1].startswith("no voice venv")
    venv_python = tmp_path / "studio" / ".venv-voice" / "bin" / "python"
    venv_python.parent.mkdir(parents=True)
    venv_python.write_text("")
    assert genie_voice.ready(bridge_dir=tmp_path)[0] and genie_voice.voice_python(bridge_dir=tmp_path) == str(venv_python)
    (studio / "voice.json").unlink()
    assert genie_voice.ready()[1].startswith("no converted voice in")
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_DIR", "off")
    assert genie_voice.ready() == (False, "switched off (FALLBACK_VOICE_DIR=off)")


def test_the_bridges_own_settings_are_used_when_amika_brain_has_none(studio, monkeypatch):
    python = os.environ["AMIKA_BRAIN_GENIE_PYTHON"]
    monkeypatch.delenv("AMIKA_BRAIN_GENIE_DIR")
    monkeypatch.delenv("AMIKA_BRAIN_GENIE_PYTHON")
    monkeypatch.setenv("FALLBACK_VOICE_DIR", str(studio))
    monkeypatch.setenv("FALLBACK_VOICE_PYTHON", python)
    assert genie_voice.voice_dir() == studio and genie_voice.voice_python() == python and genie_voice.ready()[0]


def test_she_speaks_through_the_studios_worker_at_its_own_rate(studio):
    voice = GenieVoice()
    try:
        assert voice.rate == 32_000 and voice.starts == 1
        short, long = voice.speak("Hi."), voice.speak("Hello there, how are you?")
        assert short.dtype.name == "float32" and abs(len(short) / 32_000 - (0.1 + 0.05 * 3)) < 0.01
        assert len(long) > len(short) and 0.1 < float(abs(short).max()) <= 1.0
        assert voice.starts == 1 and (studio / "Cache").is_dir()  # one warm worker, running in the voice folder
        with pytest.raises(GenieError):
            voice.speak("   ")
    finally:
        voice.close()
    assert voice.proc is None


def test_a_worker_that_died_is_started_again_once(studio, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_DIE_AFTER", "1")
    voice = GenieVoice()
    try:
        assert len(voice.speak("One.")) and len(voice.speak("Two.")) and len(voice.speak("Three."))
        assert voice.starts == 3 and voice.failures == 0
    finally:
        voice.close()


def test_a_line_the_worker_refuses_is_an_error_and_the_worker_stays(studio, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_FAIL", "1")
    voice = GenieVoice()
    try:
        with pytest.raises(GenieError, match="worker answered: RuntimeError"):
            voice.speak("Hello.")
        assert voice.starts == 1 and voice.failures == 1 and voice.proc.poll() is None
    finally:
        voice.close()


def test_a_worker_that_hangs_is_killed_and_the_line_fails(studio, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_HANG", "1")
    voice = GenieVoice(say_timeout_s=0.4)
    try:
        with pytest.raises(GenieError, match="did not answer in time"):
            voice.speak("Hello.")
        assert voice.starts == 2 and voice.failures == 1 and voice.proc is None
    finally:
        voice.close()


def test_a_worker_that_never_gets_ready_does_not_start(studio, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_NOT_READY", "1")
    with pytest.raises(GenieError, match="did not start"):
        GenieVoice(start_timeout_s=0.5)
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_DIR", "off")
    with pytest.raises(GenieError, match="switched off"):
        GenieVoice()


def test_auto_takes_openamika_then_genie_then_kokoro_then_nothing(studio, host, monkeypatch):
    from aiohttp import web

    nothing = f"http://127.0.0.1:{free_port()}"
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: True)
    assert choose_voice("auto", nothing) == "genie" and choose_voice("genie", nothing) == "genie"
    assert choose_voice("kokoro", nothing) == "kokoro" and choose_voice("none", nothing) == "none"
    assert "nothing answers at" in why_this_voice("auto", "genie", nothing) and "her converted voice in" in why_this_voice("auto", "genie", nothing)
    # D-69, an Intel Mac (own_voice_live off): live replies take Kokoro before her own voice; asked for by name, Genie stays
    assert choose_voice("auto", nothing, own_voice_live=False) == "kokoro" and choose_voice("genie", nothing, own_voice_live=False) == "genie"
    why = why_this_voice("auto", "kokoro", nothing, own_voice_live=False)
    assert "too slow to talk with" in why and "own_voice_live is off" in why and "her converted voice in" in why
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: False)  # ... and without Kokoro, her own voice beats silence
    assert choose_voice("auto", nothing, own_voice_live=False) == "genie"
    assert why_this_voice("auto", "genie", nothing, own_voice_live=False).endswith("Kokoro is not installed")
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: True)

    async def app():
        a = web.Application()
        async def ping(_request):
            return web.Response(text="ok")

        a.router.add_get("/ping", ping)
        return a

    url = host.start(host.run(app()))
    try:
        assert choose_voice("auto", url) == "openamika" and choose_voice("genie", url) == "genie"
        assert why_this_voice("auto", "openamika", url) == f"OpenAmika's voice server answers at {url}"
    finally:
        host.stop(url)
    (studio / "voice.json").unlink()
    assert choose_voice("auto", nothing) == "kokoro" and choose_voice("genie", nothing) == "kokoro"
    assert "no converted voice in" in why_this_voice("auto", "kokoro", nothing) and "voice is set to genie" in why_this_voice("genie", "kokoro", nothing)
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: False)
    assert choose_voice("auto", nothing) == "none" and why_this_voice("auto", "none", nothing).endswith("Kokoro is not installed")


def test_the_voice_map_names_her_own_voice_and_carries_the_tag_map():
    state = genie_state()
    assert state["enabled"] and state["voice"] == "MekaHime_Amika" and state["engine"] == "genie"
    assert state["map"] == VOICE_MAP and state["map"]["casual_sad"] == "sad2"  # so each sentence's tag reaches Genie


def _pitch(audio) -> float:
    """The made-up tone's frequency, from its zero crossings: 220 Hz neutral1, 330 Hz another reference (fakes/genie.py)."""
    return np.count_nonzero(np.diff(np.signbit(audio[: int(0.1 * 32_000)]))) / 2 / 0.1


def _tone_clip(folder, tone, line="A made-up line for this tone."):
    (folder / "tones").mkdir(exist_ok=True)
    with wave.open(str(folder / "tones" / f"{tone}.wav"), "wb") as w:  # made-up audio: never her clips
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(32_000), w.writeframes(b"\0\0" * 3200)
    (folder / "tones" / f"{tone}.txt").write_text(line)


def test_a_tone_with_its_own_clip_speaks_from_it_and_the_others_from_neutral1(studio, tmp_path):
    _tone_clip(studio, "sad")
    _tone_clip(studio, "happy", line="")  # no line: not used
    _tone_clip(tmp_path, "excited")  # outside the voice folder: never used, even when voice.json names it
    _tone_clip(tmp_path, "calm")
    (studio / "tones" / "worried.wav").symlink_to(tmp_path / "tones" / "calm.wav")  # a link out of the folder
    (studio / "tones" / "worried.txt").write_text("A made-up line.")
    meta = json.loads((studio / "voice.json").read_text())
    meta["tones"] = {"excited": {"audio": "../../tones/excited.wav", "text": "x"}, "bogus": {"audio": "tones/sad.wav", "text": "x"},
                     "calm": {"audio": str(tmp_path / "tones" / "calm.wav"), "text": "x"},
                     "firm": {"audio": "tones/../tones/sad.wav", "text": "x"}}
    (studio / "voice.json").write_text(json.dumps(meta))
    assert genie_voice.tone_references(studio) == {"sad": {"audio": "tones/sad.wav", "text": "A made-up line for this tone."}}
    voice = GenieVoice()
    try:
        voice.warming.join(10)
        assert voice.takes_tag and voice.tones == {"sad": {"audio": "tones/sad.wav", "text": "A made-up line for this tone."}}
        assert voice.warmed == {"sad"} and voice.starts == 1
        neutral, sad, happy = voice.speak("Hello there.", "", "neutral1"), voice.speak("Hello there.", "", "sad1"), voice.speak("Hello there.", "", "casual_happy")
        assert abs(_pitch(neutral) - 220) < 15 and abs(_pitch(sad) - 330) < 15 and abs(_pitch(happy) - 220) < 15
        spoken = 0.1 + 0.05 * len("Hello there.")
        assert abs(len(neutral) / 32_000 - spoken) < 0.01  # neutral: no pause, as before
        assert abs(len(sad) / 32_000 - (spoken + 0.45)) < 0.01 and not sad[-int(0.4 * 32_000):].any()  # sad: its pause after
        assert abs(_pitch(voice.speak("Hello there.")) - 220) < 15  # no tag: neutral1
    finally:
        voice.close()


def test_warming_the_clips_does_not_delay_her_start(studio, monkeypatch):
    for tone in ("sad", "happy", "calm"):
        _tone_clip(studio, tone)
    monkeypatch.setenv("FAKE_GENIE_SAY_DELAY", "0.5")  # each warm-up line takes 0.5 s
    import time

    started = time.perf_counter()
    voice = GenieVoice()
    try:
        assert time.perf_counter() - started < 1.0 and voice.warmed == set()  # ready before any clip is warmed
        voice.warming.join(10)
        assert voice.warmed == {"sad", "happy", "calm"}
    finally:
        voice.close()


def test_a_clip_the_worker_refuses_at_start_leaves_that_tone_on_neutral1(studio, monkeypatch):
    _tone_clip(studio, "sad")
    found = genie_voice.tone_references(studio)
    (studio / "tones" / "sad.wav").unlink()  # gone between finding it and the worker's first use: the worker refuses it
    monkeypatch.setattr(genie_voice, "tone_references", lambda _folder: dict(found))
    voice = GenieVoice()
    try:
        voice.warming.join(10)
        assert voice.tones == {} and voice.warmed == set() and voice.starts == 1  # dropped after start, the worker kept
        assert abs(_pitch(voice.speak("Hello there.", "", "sad1")) - 220) < 15
    finally:
        voice.close()


def _ask_for_a_sentence(url: str) -> dict:
    async def go() -> dict:
        client = socketio.AsyncClient()
        got: asyncio.Future = asyncio.get_running_loop().create_future()
        client.on("audio_ready", lambda data: got.done() or got.set_result(data))
        client.on("error", lambda data: got.done() or got.set_result({"error": data}))
        await client.connect(url)
        try:
            await client.emit("tts_request_gateway", {"task_id": "k1", "turn_id": "t1", "text": "【neutral】.Hello there."})
            return await asyncio.wait_for(got, 15)
        finally:
            await client.disconnect()

    return asyncio.run(go())


def test_the_server_starts_with_her_genie_voice_and_check_says_which_and_why(studio, home, fake_ollama, monkeypatch):
    monkeypatch.setenv("AMIKA_BRAIN_HOME", str(home))
    monkeypatch.setenv("AMIKA_BRAIN_OWN_VOICE_LIVE", "true")  # as on Apple Silicon, or the switch on an Intel Mac
    monkeypatch.setenv("AMIKA_BRAIN_OLLAMA_URL", fake_ollama.url)
    monkeypatch.setenv("AMIKA_BRAIN_MODEL", "qwen3:8b")
    brain, gateway, voice = free_port(), free_port(), free_port()
    monkeypatch.setenv("AMIKA_BRAIN_VOICE_URL", f"http://127.0.0.1:{voice}")
    ports = ["--brain-port", str(brain), "--gateway-port", str(gateway), "--voice-port", str(voice)]
    before = subprocess.run([sys.executable, "-m", "amika_brain", "--check", "--json", *ports], cwd=ROOT, capture_output=True, text=True)
    report = json.loads(before.stdout)
    assert report["voice"] == "genie" and report["bridge_env"]["OPENAMIKA_TTS_URL"] == f"http://127.0.0.1:{voice}"
    detail = report["items"]["voice"]["detail"]
    assert "her own voice on the CPU through Genie" in detail and "nothing answers at" in detail and str(studio) in detail
    process = subprocess.Popen([sys.executable, "-m", "amika_brain", "--ear", "none", *ports], cwd=ROOT,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=dict(os.environ))
    try:
        line = process.stdout.readline()
        assert line.startswith("READY "), line + process.stderr.read()
        ready = json.loads(line[6:])
        assert ready["models"]["voice"] == "genie" and ready["voice"] == f"http://127.0.0.1:{voice}"
        assert httpx.get(ready["voice"] + "/ping").text == "ok"
        assert httpx.get(ready["voice"] + "/ping", headers={"Origin": "https://evil.example"}).status_code == 403
        assert httpx.get(ready["gateway"] + "/api/voice_map").json()["engine"] == "genie"
        answer = _ask_for_a_sentence(ready["voice"])
        assert answer.get("sample_rate") == 32_000 and answer["audio_format"] == "wav", answer
        with wave.open(io.BytesIO(answer["audio"])) as clip:
            assert clip.getframerate() == 32_000 and abs(clip.getnframes() / 32_000 - (0.1 + 0.05 * len("Hello there."))) < 0.01
        # --check beside the running brain: the voice on the port is its own Genie, not OpenAmika's voice server
        beside = subprocess.run([sys.executable, "-m", "amika_brain", "--check", "--json", *ports], cwd=ROOT, capture_output=True, text=True)
        report = json.loads(beside.stdout)
        assert report["voice"] == "genie" and "served by the amika-brain that is running" in report["items"]["voice"]["detail"]
    finally:
        process.terminate()
        process.wait(10)


def test_a_genie_voice_that_does_not_start_leaves_her_the_next_voice(studio, home, fake_ollama, monkeypatch):
    monkeypatch.setenv("AMIKA_BRAIN_HOME", str(home))
    monkeypatch.setenv("AMIKA_BRAIN_OLLAMA_URL", fake_ollama.url)
    monkeypatch.setenv("AMIKA_BRAIN_MODEL", "qwen3:8b")
    monkeypatch.setenv("AMIKA_BRAIN_GENIE_PYTHON", "/bin/false")
    brain, gateway, voice = free_port(), free_port(), free_port()
    process = subprocess.Popen([sys.executable, "-m", "amika_brain", "--voice", "genie", "--ear", "none", "--brain-port", str(brain),
                                "--gateway-port", str(gateway), "--voice-port", str(voice)], cwd=ROOT,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=dict(os.environ))
    try:
        line = process.stdout.readline()
        assert line.startswith("READY "), line + process.stderr.read()
        assert json.loads(line[6:])["models"]["voice"] in ("kokoro", "none")  # whichever is installed where this runs
    finally:
        process.terminate()
        process.wait(10)


def test_the_switch_follows_the_machine_and_can_be_set(home):
    from amika_brain import config, hardware

    assert hardware.INTEL.own_voice_live is False and all(t.own_voice_live for t in hardware.TIERS)
    base = {"AMIKA_BRAIN_HOME": str(home)}
    assert config.load(base).own_voice_live is config.load(base).tier.own_voice_live
    assert config.load({**base, "AMIKA_BRAIN_OWN_VOICE_LIVE": "true"}).own_voice_live is True
    assert config.load({**base, "AMIKA_BRAIN_OWN_VOICE_LIVE": "false"}).own_voice_live is False
