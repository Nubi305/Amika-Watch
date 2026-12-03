"""tools/eyes_check.py (task look-her: a small vision model as her eyes on Intel) against the fake Ollama: every row,
the sign check, disk and memory, a model that is not pulled reported as not measured, her words timed after the eyes."""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

import eyes_check  # noqa: E402
import look_check  # noqa: E402
from bridge.look_words import TOLD_WHAT_IS_THERE  # noqa: E402


def test_the_sign_is_read_right_only_with_the_meeting_and_its_hour():
    assert eyes_check.reads_the_sign('A sign: "MEETING MOVED TO 3 PM".')
    assert eyes_check.reads_the_sign("a note saying the meeting moved to three")
    assert not eyes_check.reads_the_sign("A poster. Someone's selling origami kits.")
    assert not eyes_check.reads_the_sign("A sign about a meeting.")


def test_a_run_against_ollama(fake_ollama, tmp_path, monkeypatch):
    fake_ollama.models, fake_ollama.vision = ["moondream", "gemma3:4b"], {"moondream", "gemma3:4b"}
    fake_ollama.script = lambda body: '[casual_happy]"Ooh, a red circle!"[casual_smile]"And a square."'
    monkeypatch.setattr(look_check, "Ollama", lambda timeout_s: _ollama(fake_ollama.url, timeout_s))
    out, summary = tmp_path / "eyes.json", tmp_path / "summary.md"
    assert eyes_check.main(["--models", "moondream,qwen2.5vl:3b", "--her", "gemma3:4b", "--sizes", "768,512",
                            "--json", str(out), "--summary", str(summary)]) == 0
    result = json.loads(out.read_text())
    moondream, qwen = result["models"]
    assert len(moondream["rows"]) == 6 and all(not r.get("error") for r in moondream["rows"])
    assert all(r["prompt_read_s"] == 2.0 for r in moondream["rows"])
    sign = [r for r in moondream["rows"] if r["image"] == "sign"]
    assert sign and all(r["sign_ok"] is False for r in sign)  # the fake describes shapes
    assert moondream["disk_mb"] == 5200
    her = moondream["her_turn"]
    assert her["her_first_sentence_s"] is not None and her["first_real_sentence_s"] >= her["eyes_whole_s"]
    told = [c for c in fake_ollama.chats if c["messages"][-1]["content"].find("He points his iPhone") >= 0]
    assert told and not told[-1]["messages"][-1].get("images")  # her brain gets words, never the photo
    assert TOLD_WHAT_IS_THERE.split("{")[0][:40] in told[-1]["messages"][-1]["content"]
    assert qwen["not_measured"].startswith("not pulled") and qwen["rows"] == []
    text = summary.read_text()
    assert "| moondream | 5200 |" in text and "not measured: not pulled" in text
    # each image once per size, the shapes at the cold call's size turned so Ollama's cache cannot answer it
    images = [g["images"][0] for g in fake_ollama.generates if g.get("images")]
    assert len(images) == 7 and images[0] not in images[1:]


def _ollama(url, timeout_s):
    from amika_brain.ollama import Ollama
    return Ollama(url, timeout_s=timeout_s)


def test_a_model_pulled_without_a_tag_is_found_as_latest():
    """Ollama lists `moondream` as `moondream:latest` (run 47139750928 had no disk or RAM for it)."""
    assert eyes_check.same_model({"name": "moondream:latest"}, "moondream")
    assert eyes_check.same_model({"model": "hf.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF:latest"},
                                 "hf.co/ggml-org/SmolVLM2-2.2B-Instruct-GGUF")
    assert eyes_check.same_model({"name": "qwen2.5vl:3b"}, "qwen2.5vl:3b")
    assert not eyes_check.same_model({"name": "qwen2.5vl:7b"}, "qwen2.5vl:3b")
    assert not eyes_check.same_model({"name": "moondream2:latest"}, "moondream")
