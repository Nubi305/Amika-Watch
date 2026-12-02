"""Her own voice on the CPU when her voice server is down (bridge/fallback_voice.py, D-32), against a fake Genie
worker (tests/fakes/genie.py): no genie_tts, no onnxruntime, no model."""
from __future__ import annotations

import asyncio
import json
import logging

import pytest

from bridge import fallback_voice as fv
from bridge.audio import SAMPLE_RATE
from conftest import read_log
from fakes.genie import fake_python
from test_openamika_live import AUTH, body, live_client, oa, host  # noqa: F401  (fixtures)


def make_voice_dir(tmp_path, language="Japanese"):
    folder = tmp_path / "voice"
    folder.mkdir()
    (folder / "voice.json").write_text(json.dumps({
        "schema": "amika-fallback-voice/1", "character": "Stand_In", "language": language, "onnx_dir": "onnx",
        "genie_data": "GenieData", "reference_audio": "reference.wav", "reference_text": "x", "genie_tts": "2.0.2",
        "sample_rate": 32000}))
    return folder


@pytest.fixture
def voice_env(tmp_path, monkeypatch):
    folder = make_voice_dir(tmp_path)
    monkeypatch.setenv("FALLBACK_VOICE_DIR", str(folder))
    monkeypatch.setenv("FALLBACK_VOICE_PYTHON", str(fake_python(tmp_path / "bin")))
    return folder


def voice(tmp_path, **kw) -> fv.FallbackVoice:
    folder = make_voice_dir(tmp_path)
    return fv.FallbackVoice(folder, [str(fake_python(tmp_path / "bin")), "-m", "studio.genie_worker"],
                            logging.getLogger("test"), **kw)


def seconds(pcm: bytes) -> float:
    return len(pcm) / 2 / SAMPLE_RATE


# ------------------------------------------------------------------------------------------------ the client
def test_synthesizes_24k_pcm_and_keeps_one_worker_warm(tmp_path):
    v = voice(tmp_path)

    async def go():
        a = await v.synthesize("hello")
        pid = v.proc.pid
        b = await v.synthesize("hello there, again")
        same = v.proc.pid == pid
        await v.close()
        return a, b, same

    a, b, same = asyncio.run(go())
    assert abs(seconds(a) - (0.1 + 0.05 * 5)) < 0.01 and seconds(b) > seconds(a)
    assert same and v.uses == 2 and v.failures == 0 and v.proc is None
    assert (v.folder / "Cache").is_dir() and not (fv.BRIDGE_DIR / "Cache").exists()  # Genie's scratch stays out of the repo


def test_worker_that_died_is_restarted_once(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_DIE_AFTER", "1")
    v = voice(tmp_path)

    async def go():
        await v.synthesize("one")
        first = v.proc.pid
        await asyncio.sleep(0.2)
        await v.synthesize("two")
        second = v.proc.pid
        await v.close()
        return first != second

    assert asyncio.run(go()) and v.uses == 2


def test_failure_raises_and_counts(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_FAIL", "1")
    v = voice(tmp_path)

    async def go():
        try:
            with pytest.raises(fv.FallbackVoiceError):
                await v.synthesize("hello")
        finally:
            await v.close()

    asyncio.run(go())
    assert v.failures == 1 and v.uses == 0


def test_hung_worker_is_killed_after_the_timeout(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_HANG", "1")
    v = voice(tmp_path, say_timeout_s=0.5)

    async def go():
        with pytest.raises(fv.FallbackVoiceError):
            await v.synthesize("hello")
        return v.proc

    assert asyncio.run(go()) is None and v.failures == 1


def test_worker_that_never_gets_ready_is_not_used(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_NOT_READY", "1")
    v = voice(tmp_path, start_timeout_s=0.5)
    with pytest.raises(fv.FallbackVoiceError):
        asyncio.run(v.synthesize("hello"))


def test_empty_text_is_refused_without_a_worker(tmp_path):
    v = voice(tmp_path)
    with pytest.raises(fv.FallbackVoiceError):
        asyncio.run(v.synthesize("   "))
    assert v.proc is None


def test_status_reports_only_numbers(tmp_path):
    v = voice(tmp_path)
    (v.folder / "voice_report.json").write_text(json.dumps({"first_chunk_ms_mean": 300, "rtf_mean": 0.4,
                                                            "similarity_mean": 0.8, "lines": [{"text": "secret"}]}))
    s = v.status()
    assert s == {"available": True, "language": "Japanese", "running": False, "uses": 0, "failures": 0,
                 "measured": {"first_chunk_ms_mean": 300, "rtf_mean": 0.4, "similarity_mean": 0.8}}


def test_from_env(tmp_path):
    log = logging.getLogger("test")
    assert fv.from_env(log, {"FALLBACK_VOICE_DIR": "off"}) is None
    assert fv.from_env(log, {"FALLBACK_VOICE_DIR": str(tmp_path / "none")}) is None
    folder = make_voice_dir(tmp_path)
    got = fv.from_env(log, {"FALLBACK_VOICE_DIR": str(folder), "FALLBACK_VOICE_PYTHON": "/x/python"})
    assert got is not None and got.cmd == ["/x/python", "-m", "studio.genie_worker"] and got.language == "Japanese"
    (folder / "voice.json").write_text("{not json")
    assert fv.from_env(log, {"FALLBACK_VOICE_DIR": str(folder)}) is None


def test_default_dir_is_outside_the_repository():
    assert fv.default_dir().parts[-2:] == ("AmikaStudio", "voice")
    assert fv.BRIDGE_DIR not in fv.default_dir().parents


# ------------------------------------------------------------------------------------------------ in the Bridge
def test_status_endpoint_without_and_with_a_fallback_voice(make_client, voice_env, monkeypatch):
    with make_client() as c:
        r = c.get("/voice/fallback", headers=AUTH)
        assert r.status_code == 200 and r.json()["available"] is True and r.json()["language"] == "Japanese"
        assert c.get("/voice/fallback").status_code == 401
    monkeypatch.setenv("FALLBACK_VOICE_DIR", "off")
    with make_client() as c:
        assert c.get("/voice/fallback", headers=AUTH).json() == {"available": False}


def test_voice_server_down_speaks_in_the_fallback_voice(oa, log_dir, voice_env):  # noqa: F811
    oa.host.stop(oa.voice_url)
    client, app = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
        status = client.get("/voice/fallback", headers=AUTH).json()
    assert r.status_code == 200 and r.json()["text"] == "Hi! You said: Hello there"
    assert r.json()["audio_base64"], "the fallback voice spoke"
    assert status["uses"] >= 1 and status["running"] in (True, False)
    log = read_log(log_dir)
    assert "fallback_voice" in log and "Hello there" not in log and "You said" not in log


def test_voice_server_error_and_fallback_failing_gives_text_without_audio(oa, log_dir, voice_env, monkeypatch):  # noqa: F811
    oa.voice.fail = True
    monkeypatch.setenv("FAKE_GENIE_FAIL", "1")
    client, _ = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
    assert r.status_code == 200 and r.json()["audio_base64"] is None and r.json()["error"] == "tts_failed"
    assert "fallback_voice_failed" in read_log(log_dir)


def test_working_voice_server_does_not_touch_the_fallback(oa, log_dir, voice_env):  # noqa: F811
    client, app = live_client(oa, log_dir)
    with client:
        r = client.post("/talk", json=body("Hello there"), headers=AUTH)
        status = client.get("/voice/fallback", headers=AUTH).json()
    assert r.json()["audio_base64"] and status["uses"] == 0 and status["running"] is False


def test_hourly_clip_speaks_in_the_fallback_voice_in_mock_mode(make_client, voice_env):
    with make_client() as c:
        r = c.post("/hourly/clip", json={"text": "It's three o'clock.", "hour": "2026-12-01T15:00:00-05:00"}, headers=AUTH)
    assert r.status_code == 200 and r.json()["voice"] == "amika", r.json()


def test_hourly_clip_without_a_fallback_voice_is_a_tone(make_client):
    with make_client() as c:
        r = c.post("/hourly/clip", json={"text": "It's three o'clock.", "hour": "2026-12-01T15:00:00-05:00"}, headers=AUTH)
    assert r.json()["voice"] == "tone"


def test_hourly_clip_prefers_her_voice_server_then_the_fallback(oa, log_dir, voice_env):  # noqa: F811
    client, app = live_client(oa, log_dir)
    with client:
        up = client.post("/hourly/clip", json={"text": "It's three o'clock.", "hour": "2026-12-01T15:00:00-05:00"}, headers=AUTH).json()
        used_while_up = client.get("/voice/fallback", headers=AUTH).json()["uses"]
        oa.voice.fail = True
        down = client.post("/hourly/clip", json={"text": "It's four o'clock.", "hour": "2026-12-01T15:00:00-05:00"}, headers=AUTH).json()
        used_while_down = client.get("/voice/fallback", headers=AUTH).json()["uses"]
    assert up["voice"] == "amika" and used_while_up == 0
    assert down["voice"] == "amika" and used_while_down == 1


def test_a_caller_that_gives_up_during_the_load_leaves_it_running_for_the_next_line(tmp_path, monkeypatch):
    """The hourly clip waits 8 s; Genie loads for longer. The load must survive the first caller's timeout."""
    monkeypatch.setenv("FAKE_GENIE_READY_DELAY", "1.0")
    v = voice(tmp_path)

    async def go():
        with pytest.raises(asyncio.TimeoutError):
            await asyncio.wait_for(v.synthesize("hello"), 0.3)
        pcm = await asyncio.wait_for(v.synthesize("hello"), 5)
        await v.close()
        return pcm

    assert asyncio.run(go()) and v.starts == 1 and v.uses == 1


def test_close_during_a_load_leaves_no_process(tmp_path, monkeypatch):
    monkeypatch.setenv("FAKE_GENIE_NOT_READY", "1")
    v = voice(tmp_path)

    async def go():
        with pytest.raises(asyncio.TimeoutError):
            await asyncio.wait_for(v.synthesize("hello"), 0.3)
        await v.close()

    asyncio.run(go())
    assert v.proc is None and v.starts == 0


def test_a_line_given_up_on_mid_synthesis_keeps_the_worker_and_its_late_answer_is_skipped(tmp_path, monkeypatch):
    v = voice(tmp_path)

    async def go():
        await v.synthesize("warm up")
        pid = v.proc.pid
        with pytest.raises(asyncio.TimeoutError):
            await asyncio.wait_for(v.synthesize("x" * 400), 0.001)
        pcm = await v.synthesize("hi")
        same = v.proc.pid == pid
        await v.close()
        return pcm, same

    pcm, same = asyncio.run(go())
    assert same and abs(seconds(pcm) - (0.1 + 0.05 * 2)) < 0.01  # the answer to "hi", not the abandoned line
