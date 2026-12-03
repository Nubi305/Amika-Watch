"""tools/first_evening.py, which the Intel Mac workflow runs against her real brain: here against her brain with the
Ollama fake, whose persona read is slowed down so that Talks arrive while she warms."""
from __future__ import annotations

import asyncio
import importlib.util
import threading
from pathlib import Path

from amika_brain.ollama import Ollama, OllamaMind
from test_brain_protocol import start  # noqa: F401  (the fixture: her brain on a port, its memory in the test folder)
from amika_brain.persona import Persona

TOOL = Path(__file__).resolve().parents[1] / "tools" / "first_evening.py"


def tool():
    spec = importlib.util.spec_from_file_location("first_evening", TOOL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_talks_while_she_warms_are_answered_at_once_and_the_first_after_it_is_timed(start, fake_ollama):
    fake_ollama.models.append("gemma3:4b")
    fake_ollama.warm_s = 2.0
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(user_name="Sam", city="Larkhaven"))
    stop = threading.Event()
    threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05}, daemon=True).start()
    try:
        _brain, url, _store = start(mind)
        evening = tool()
        out = asyncio.run(evening.evening(url, talks_while_warming=3, wait_s=20, poll_s=0.05))
    finally:
        stop.set()
    assert out["warming_seen"] and [s["state"] for s in out["states"]][-1] == "ready"
    assert [row["error"] for row in out["while_warming"]] == ["warming"] * 3
    assert all(row["end_s"] < evening.AT_ONCE_S for row in out["while_warming"]) and not out["slow_while_warming"]
    assert len(out["after_ready"]) == 3 and all("error" not in row and row["surface_done_s"] is not None for row in out["after_ready"])
    assert out["persona_read"]["tokens"] == 880
    text = evening.report(out, 20)
    assert "| while warming | Hey Amika, are you there? |" in text and "within TALK_TIMEOUT_S 20 s" in text and "FAILED" not in text


def test_a_talk_that_waited_behind_the_warm_up_fails_the_run():
    evening = tool()
    out = {"states": [{"state": "warming", "at_s": 0}], "while_warming": [{"said": "Hi", "end_s": 19.99, "error": "model failed"}],
           "after_ready": [], "warming_seen": True}
    out["slow_while_warming"] = [row for row in out["while_warming"] if row["end_s"] > evening.AT_ONCE_S]
    assert "FAILED" in evening.report(out, 20)


def test_she_never_becoming_ready_fails_the_run(start, fake_ollama, monkeypatch):
    """Intel run 47005251901: Ollama refused every load (keep_alive sent as the string "-1"), her brain stayed
    "waiting", and the first evening passed. Now it fails: here every load is refused the same way."""
    fake_ollama.models.append("gemma3:4b")
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), keep_alive="-1")
    monkeypatch.setattr("amika_brain.ollama.wire_keep_alive", lambda keep: keep)  # the old code: "-1" as a string
    stop = threading.Event()
    threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05}, daemon=True).start()
    try:
        _brain, url, _store = start(mind)
        evening = tool()
        out = asyncio.run(evening.evening(url, talks_while_warming=1, wait_s=1.5, poll_s=0.05))
    finally:
        stop.set()
    assert not out["ready_seen"] and "never became ready" in evening.report(out, 20)
    assert evening.main.__code__  # main returns 1 on not ready_seen (checked below without a brain)
    monkeypatch.setattr(evening, "evening", lambda *a, **k: asyncio.sleep(0, out))
    assert evening.main(["--brain", url, "--wait", "1"]) == 1
