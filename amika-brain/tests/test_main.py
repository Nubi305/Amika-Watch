"""The start command: `python -m amika_brain --check` says what is ready, the server starts and prints READY, the
settings come from the right places, and the launchd template is a valid plist."""
from __future__ import annotations

import json
import os
import plistlib
import subprocess
import sys
import time
from pathlib import Path

import httpx
import pytest

from amika_brain import config, hardware
from amika_brain.__main__ import main
from amika_brain.ollama import wire_keep_alive
from amika_brain.voice import choose_voice, openamika_voice_state, voice_server_answers
from conftest import free_port

THIS_TIER = hardware.tier_for(hardware.memory_gb(), hardware.chip())  # keep_alive: 30m, or -1 on Intel (D-71)

ROOT = Path(__file__).resolve().parents[1]


@pytest.fixture
def env(monkeypatch, home, fake_ollama):
    for key in [k for k in os.environ if k.startswith("AMIKA_BRAIN_")]:
        monkeypatch.delenv(key)
    monkeypatch.setenv("AMIKA_BRAIN_HOME", str(home))
    monkeypatch.setenv("AMIKA_BRAIN_OLLAMA_URL", fake_ollama.url)
    monkeypatch.setenv("AMIKA_BRAIN_MODEL", "qwen3:8b")
    monkeypatch.setenv("AMIKA_BRAIN_VOICE_URL", f"http://127.0.0.1:{free_port()}")
    return home


def ports() -> list[str]:
    return ["--brain-port", str(free_port()), "--gateway-port", str(free_port()), "--voice-port", str(free_port())]


def test_check_says_she_can_answer(env, capsys):
    assert main(["--check", "--json", *ports()]) == 0
    report = json.loads(capsys.readouterr().out)
    assert report["ready"] is True and report["model"] == "qwen3:8b" and report["home"] == str(env)
    items = report["items"]
    assert items["ollama"]["ok"] and "0.99.0-fake" in items["ollama"]["detail"]
    assert items["model"]["ok"] and f"keep_alive {THIS_TIER.keep_alive}" in items["model"]["detail"]
    assert items["persona"]["ok"] and items["memory"]["ok"] and "0 turns, 0 facts" in items["memory"]["detail"]
    assert items["ports"]["ok"]
    assert report["bridge_env"]["OPENAMIKA_MODE"] == "live" and report["bridge_env"]["OPENAMIKA_BRAIN_URL"].startswith("http://127.0.0.1:")


def test_check_names_the_fix_for_a_missing_model(env, monkeypatch, capsys):
    monkeypatch.setenv("AMIKA_BRAIN_MODEL", "gemma3:4b")
    assert main(["check", *ports()]) == 1
    out = capsys.readouterr().out
    assert "[--] model" in out and "fix: ollama pull gemma3:4b" in out and "She cannot answer yet" in out


def test_check_without_ollama(env, monkeypatch, capsys):
    monkeypatch.setenv("AMIKA_BRAIN_OLLAMA_URL", f"http://127.0.0.1:{free_port()}")
    assert main(["--check", "--json", *ports()]) == 1
    report = json.loads(capsys.readouterr().out)
    assert not report["ready"] and not report["items"]["ollama"]["ok"] and "ollama.com" in report["items"]["ollama"]["fix"]


def test_a_paid_or_remote_model_address_is_refused(env, monkeypatch, capsys):
    monkeypatch.setenv("AMIKA_BRAIN_OLLAMA_URL", "https://openrouter.ai/api/v1")
    assert main(["--check", "--json", *ports()]) == 1
    assert "must be this Mac" in json.loads(capsys.readouterr().out)["items"]["ollama"]["detail"]
    assert main(ports()) == 2  # and the server does not start


def test_she_listens_on_this_mac_only(env):
    with pytest.raises(SystemExit):
        main(["--host", "0.0.0.0", "--check"])


def test_settings_come_from_defaults_then_file_then_environment_then_command(home):
    base = {"AMIKA_BRAIN_HOME": str(home)}
    assert config.load(base).keep_alive == THIS_TIER.keep_alive and config.load(base).voice == "auto" and config.load(base).ear == config.load(base).tier.ear
    (home / "config.json").write_text(json.dumps({"model": "from-file", "voice": "kokoro", "user_name": "Sam", "learn": False}))
    assert (config.load(base).model, config.load(base).voice, config.load(base).user_name, config.load(base).learn) == \
        ("from-file", "kokoro", "Sam", False)
    with_env = {**base, "AMIKA_BRAIN_MODEL": "from-env", "AMIKA_BRAIN_VOICE": "openamika"}
    assert (config.load(with_env).model, config.load(with_env).voice) == ("from-env", "openamika")
    assert config.load(with_env, {"model": "from-cli", "voice": None}).model == "from-cli"
    (home / "config.json").write_text("{not json")
    broken = config.load({**base, "AMIKA_BRAIN_VOICE": "loud", "AMIKA_BRAIN_NUM_CTX": "many"})
    assert broken.voice == "auto" and len(broken.problems) == 3 and broken.num_ctx == broken.tier.num_ctx


def test_her_data_is_in_application_support_not_the_repository(monkeypatch):
    monkeypatch.setattr(sys, "platform", "darwin")
    assert config.data_dir({"HOME": "/Users/sam"}) == Path("/Users/sam/Library/Application Support/AmikaBrain")
    monkeypatch.setattr(sys, "platform", "linux")
    assert config.data_dir({"HOME": "/home/sam"}) == Path("/home/sam/.local/share/AmikaBrain")
    assert config.data_dir({"AMIKA_BRAIN_HOME": "/x/y"}) == Path("/x/y")


def test_the_voice_choice(host, monkeypatch):
    from openamika_protocol.voice import VoiceServer
    from conftest import _build

    nothing = f"http://127.0.0.1:{free_port()}"
    assert voice_server_answers(nothing) is None
    assert choose_voice("openamika", nothing) == "openamika" and choose_voice("none", nothing) == "none"
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: False)
    assert choose_voice("auto", nothing) == "none" and choose_voice("kokoro", nothing) == "none"
    monkeypatch.setattr("amika_brain.voice.kokoro_installed", lambda: True)
    assert choose_voice("auto", nothing) == "kokoro"
    server = host.run(_build(lambda: VoiceServer(object(), "x")))
    url = host.start(server.app)
    try:
        assert voice_server_answers(url) == "ok" and choose_voice("auto", url) == "openamika"
        assert choose_voice("kokoro", url) == "kokoro"
    finally:
        host.stop(url)


def test_openamikas_own_voice_map_file_is_laid_over_the_default(tmp_path):
    state = openamika_voice_state("MekaHime_Amika")
    assert state["enabled"] and state["voice"] == "MekaHime_Amika" and len(state["map"]) == 69 and len(state["v1_ids"]) == 67
    (tmp_path / "config").mkdir()
    (tmp_path / "config" / "voice_map.json").write_text(json.dumps({"enabled": True, "voice": "MyVoice", "map": {"casual_happy": "happy3"}}))
    mine = openamika_voice_state("MekaHime_Amika", str(tmp_path))
    assert mine["voice"] == "MyVoice" and mine["map"]["casual_happy"] == "happy3" and mine["map"]["casual_sad"] == state["map"]["casual_sad"]
    (tmp_path / "config" / "voice_map.json").write_text("{broken")
    assert openamika_voice_state("MekaHime_Amika", str(tmp_path)) == state


def test_the_server_starts_answers_and_keeps_her_memory_out_of_the_repository(env, fake_ollama):
    brain, gateway, voice = free_port(), free_port(), free_port()
    process = subprocess.Popen([sys.executable, "-m", "amika_brain", "--voice", "none", "--ear", "none", "--brain-port", str(brain),
                                "--gateway-port", str(gateway), "--voice-port", str(voice)], cwd=ROOT,
                               stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=dict(os.environ))
    try:
        line = process.stdout.readline()
        assert line.startswith("READY "), line + process.stderr.read()
        ready = json.loads(line[6:])
        assert ready["brain"] == f"http://127.0.0.1:{brain}" and ready["gateway"] == f"http://127.0.0.1:{gateway}"
        assert ready["models"] == {"ear": "none", "mind": "ollama:qwen3:8b", "voice": "none"} and "voice" not in ready
        assert httpx.get(ready["brain"] + "/api/evo/health").json()["mind"] == "ollama:qwen3:8b"
        assert httpx.get(ready["gateway"] + "/health").json()["app"] == "amika-brain"
        assert httpx.get(ready["gateway"] + "/api/voice_map").json()["enabled"] is False
        assert httpx.get(ready["gateway"] + "/ws/camera").status_code == 404
        assert httpx.post(ready["gateway"] + "/api/build_f/wipe", headers={"X-Build-F-Action": "wipe-memory", "Origin": ready["gateway"]},
                          json={"confirmation": "WIPE"}).json()["ok"] is True
        deadline = time.monotonic() + 5
        while not fake_ollama.warms and time.monotonic() < deadline:
            time.sleep(0.05)
        assert fake_ollama.loads and fake_ollama.loads[0]["keep_alive"] == wire_keep_alive(THIS_TIER.keep_alive)  # the model is loaded at start
        # ... and has read her persona before he says anything: the same system message a turn sends, one token asked
        warm = fake_ollama.warms[0]
        assert "Amika" in warm["messages"][0]["content"] and "[THESE MONTHS]" in warm["messages"][0]["content"]
        assert (warm["options"]["num_predict"], warm["keep_alive"]) == (1, wire_keep_alive(THIS_TIER.keep_alive)) and warm["options"]["num_ctx"] >= 4096
        deadline = time.monotonic() + 5
        while not httpx.get(ready["brain"] + "/api/evo/health").json()["mind_ready"] and time.monotonic() < deadline:
            time.sleep(0.05)
        assert httpx.get(ready["brain"] + "/api/evo/health").json()["mind_ready"] is True
        assert (env / "memory.sqlite3").is_file() and oct((env / "memory.sqlite3").stat().st_mode & 0o777) == "0o600"
    finally:
        process.terminate()
        process.wait(10)
    assert not list(ROOT.rglob("*.sqlite3"))


def test_the_launchd_template_is_a_plist_that_starts_her(env):
    text = (ROOT / "com.amika.brain.plist").read_text(encoding="utf-8")
    plist = plistlib.loads(text.replace("__BRAIN_DIR__", "/Users/sam/Amika-Watch/amika-brain").replace("__HOME__", "/Users/sam").encode())
    assert plist["Label"] == "com.amika.brain" and plist["RunAtLoad"] is True and plist["KeepAlive"] is True
    assert plist["ProgramArguments"] == ["/Users/sam/Amika-Watch/amika-brain/.venv/bin/python", "-m", "amika_brain"]
    assert plist["WorkingDirectory"] == "/Users/sam/Amika-Watch/amika-brain"
    assert plist["StandardErrorPath"].startswith("/Users/sam/Library/Logs/AmikaBrain/")
    assert "__" not in json.dumps(plist) and plist["ThrottleInterval"] >= 10
    assert all(key.startswith("AMIKA_BRAIN_") or key == "PATH" for key in plist.get("EnvironmentVariables", {}))


# ------------------------------------------------------------------------------------------------ review fixes
def test_delete_all_also_takes_his_name_and_city_out_of_the_settings_file(home):
    (home / "config.json").write_text(json.dumps({"model": "gemma3:4b", "user_name": "Sam", "city": "Larkhaven"}))
    assert config.forget_him(home) is True
    assert json.loads((home / "config.json").read_text()) == {"model": "gemma3:4b"}
    assert config.forget_him(home) is False and config.forget_him(home / "nowhere") is False
    (home / "config.json").write_text("not json")
    assert config.forget_him(home) is False and (home / "config.json").read_text() == "not json"


def test_the_voice_address_must_be_this_mac(home):
    settings = config.load({"AMIKA_BRAIN_HOME": str(home), "AMIKA_BRAIN_VOICE_URL": "http://voice.example.com:8002"})
    assert settings.voice_url == "http://127.0.0.1:8002" and any("voice_url" in problem for problem in settings.problems)
    settings = config.load({"AMIKA_BRAIN_HOME": str(home), "AMIKA_BRAIN_VOICE_URL": "http://localhost:9002"})
    assert settings.voice_url == "http://localhost:9002" and not settings.problems


def test_her_kokoro_voice_server_refuses_a_web_page(host):
    import numpy as np

    from amika_brain.brain import guard
    from openamika_protocol.voice import VoiceServer

    class Quiet:
        def speak(self, text, voice=""):
            return np.zeros(2400, dtype=np.float32)

    def build():
        server = VoiceServer(Quiet(), "af_heart")
        server.app.middlewares.append(guard)
        return server.app

    url = host.start(host.run(_make(build)))
    try:
        assert httpx.get(url + "/ping").status_code == 200
        assert httpx.get(url + "/ping", headers={"Origin": "https://evil.example"}).status_code == 403
        assert httpx.get(url + "/ping", headers={"Host": "evil.example"}).status_code == 403
        assert httpx.get(url + "/socket.io/?EIO=4&transport=polling", headers={"Origin": "https://evil.example"}).status_code == 403
    finally:
        host.stop(url)


async def _make(build):
    return build()


def test_check_does_not_take_its_own_kokoro_for_openamikas_voice(env, fake_ollama, monkeypatch, capsys):
    """With `voice: auto`, an amika-brain that is already running answers on the voice port itself."""
    import amika_brain.__main__ as cli

    monkeypatch.setattr("amika_brain.voice.voice_server_answers", lambda url, timeout_s=1.5: "ok")
    monkeypatch.setattr(cli, "_own_voice_runs", lambda args: "kokoro")
    assert main(["--check", "--json", *ports()]) == 0
    report = json.loads(capsys.readouterr().out)
    assert report["voice"] == "kokoro" and "not her own voice" in report["items"]["voice"]["detail"]
    monkeypatch.setattr(cli, "_own_voice_runs", lambda args: "")
    main(["--check", "--json", *ports()])
    report = json.loads(capsys.readouterr().out)
    assert report["voice"] == "openamika" and "her own voice" in report["items"]["voice"]["detail"]


def test_on_an_intel_mac_her_model_stays_loaded_while_ollama_runs(home, monkeypatch):
    """D-71: reading her persona after a load takes about 100 s on a 4-core Intel Mac, so there her brain asks Ollama
    to keep the model loaded (keep_alive -1) in every load, warm-up and chat; Apple Silicon keeps 30 minutes. A
    config.json or AMIKA_BRAIN_KEEP_ALIVE still wins."""
    base = {"AMIKA_BRAIN_HOME": str(home)}
    monkeypatch.setattr(config, "chip", lambda: "x86_64")
    monkeypatch.setattr(config, "memory_gb", lambda: 16.0)
    assert (config.load(base).tier.name, config.load(base).keep_alive) == ("Intel", "-1")
    assert config.load({**base, "AMIKA_BRAIN_KEEP_ALIVE": "45m"}).keep_alive == "45m"
    (home / "config.json").write_text(json.dumps({"keep_alive": "10m"}))
    assert config.load(base).keep_alive == "10m"
    (home / "config.json").unlink()
    monkeypatch.setattr(config, "chip", lambda: "arm64")
    assert config.load(base).keep_alive == "30m" and all(t.keep_alive == "30m" for t in hardware.TIERS)


def test_on_an_intel_mac_she_uses_the_physical_cores_never_the_logical(home, monkeypatch):
    """On the 4-core Intel runner 4 threads beat Ollama's default (first word 6.8 vs 8.7 s, persona 60 vs 141 s) and 6
    threads on its 4 CPUs never finished (run 46999575919). His Mac: 6 cores, 12 threads -> 6 (not measured there)."""
    base = {"AMIKA_BRAIN_HOME": str(home)}
    monkeypatch.setattr(config, "chip", lambda: "x86_64")
    monkeypatch.setattr(config, "memory_gb", lambda: 16.0)
    monkeypatch.setattr(config, "physical_cores", lambda: 6)
    assert config.load(base).num_thread == 6
    assert config.load({**base, "AMIKA_BRAIN_NUM_THREAD": "4"}).num_thread == 4
    bad = config.load({**base, "AMIKA_BRAIN_NUM_THREAD": "-2"})
    assert bad.num_thread == 6 and any("num_thread" in p for p in bad.problems)
    monkeypatch.setattr(config, "physical_cores", lambda: None)
    assert config.load(base).num_thread is None  # not readable: Ollama's own choice
    monkeypatch.setattr(config, "physical_cores", lambda: 8)
    monkeypatch.setattr(config, "chip", lambda: "arm64")
    assert config.load(base).num_thread is None  # Apple Silicon: Ollama's own (Metal)


def test_physical_cores_reads_the_mac_or_proc_cpuinfo(monkeypatch, tmp_path):
    import subprocess
    from types import SimpleNamespace

    monkeypatch.setattr(hardware.platform, "system", lambda: "Darwin")
    monkeypatch.setattr(hardware.subprocess, "run", lambda *a, **k: SimpleNamespace(stdout="6\n"))
    assert hardware.physical_cores() == 6
    monkeypatch.setattr(hardware.subprocess, "run", lambda *a, **k: (_ for _ in ()).throw(subprocess.SubprocessError()))
    assert hardware.physical_cores() is None


def test_her_voice_over_the_websocket_holds_her_reading_ahead(host, home):
    """The Bridge reaches her voice over a Socket.IO websocket, which no middleware sees: the server main builds wraps
    her voice so her brain knows she is speaking (without it, the reading ahead began during her later sentences)."""
    import asyncio
    import threading

    import numpy
    import socketio
    from conftest import _build
    from openamika_protocol.voice import VoiceServer

    from amika_brain.__main__ import voice_server
    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import MemoryStore
    from test_brain_protocol import StubMind
    from amika_brain.persona import Persona

    store = MemoryStore(home / "memory.sqlite3")
    brain = host.run(_build(lambda: AmikaBrain(StubMind(), store, Persona(user_name="Sam", city="Larkhaven"))))
    seen: list[int] = []
    speaking = threading.Event()

    class SlowVoice:  # a fake voice: it takes a while, as Kokoro does, and records whether her brain saw it speaking
        def speak(self, text, voice=None):
            speaking.set()
            time.sleep(0.3)
            seen.append(brain.busy)
            return numpy.zeros(2400, dtype=numpy.float32)  # 0.1 s of silence at 24 kHz

    server = host.run(_build(lambda: voice_server(brain, SlowVoice(), VoiceServer, "x")))
    url = host.start(server.app)

    async def ask() -> dict:
        client = socketio.AsyncClient(reconnection=False)
        got: asyncio.Future = asyncio.get_running_loop().create_future()
        client.on("audio_ready", lambda data: got.done() or got.set_result(data))
        client.on("error", lambda data: got.done() or got.set_result({"error": data}))
        await client.connect(url, transports=["websocket"])  # as the Bridge connects (openamika_live.py)
        try:
            await client.emit("tts_request_gateway", {"task_id": "k1", "turn_id": "t1", "text": "Hello there."})
            return await asyncio.wait_for(got, 15)
        finally:
            await client.disconnect()

    try:
        answer = asyncio.run(ask())
        assert "error" not in answer and answer["audio_duration"] == 0.1, answer
        assert speaking.is_set() and seen == [1]  # busy while her voice spoke
        assert brain.busy == 0 and time.monotonic() - brain.quiet_since < 5  # quiet again, counted from her voice's end
    finally:
        host.stop(url)
        store.close()
