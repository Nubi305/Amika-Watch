"""tools/look_check.py (task look-her, step 1) against the fake Ollama: every row is filled, the images are drawn
(never photos), her turn carries the photo and her Look words."""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

import look_check  # noqa: E402
from bridge.look_words import SEE_FOR_YOURSELF  # noqa: E402
from bridge.vision import VISION_PROMPT  # noqa: E402


def test_the_describer_prompt_is_the_bridges():
    assert look_check.VISION_PROMPT == VISION_PROMPT


def test_three_drawn_images_at_each_size():
    drawn = look_check.images()
    assert sorted(drawn) == ["desk", "shapes", "sign"]
    for image in drawn.values():
        for edge in (1024, 768, 512):
            data, (w, h) = look_check.jpeg(image, edge)
            assert max(w, h) == edge and data[:2] == b"\xff\xd8"


def test_a_run_against_ollama(fake_ollama, tmp_path, monkeypatch):
    fake_ollama.models, fake_ollama.vision = ["gemma3:4b"], {"gemma3:4b"}
    fake_ollama.script = lambda body: '[casual_happy]"Ooh, shapes!"[casual_smile]"A red circle, mostly."'
    monkeypatch.setattr(look_check, "Ollama", lambda timeout_s: _ollama(fake_ollama.url, timeout_s))
    out, summary = tmp_path / "look.json", tmp_path / "summary.md"
    assert look_check.main(["--sizes", "768,512", "--json", str(out), "--summary", str(summary)]) == 0
    result = json.loads(out.read_text())
    assert result["sees"] is True
    rows = result["rows"]
    assert len(rows) == 12 and {r["route"] for r in rows} == {"describer", "her turn"}
    assert all(not r.get("error") for r in rows)
    her = [r for r in rows if r["route"] == "her turn"]
    assert all(r["first_sentence_s"] is not None and r["text"].startswith("Ooh, shapes!") for r in her)
    looks = [c for c in fake_ollama.chats if c["messages"][-1].get("images")]
    assert len(looks) == 6 and all(SEE_FOR_YOURSELF in c["messages"][-1]["content"] for c in looks)
    assert len(fake_ollama.generates) == 7  # the cold first Look, then 3 images x 2 sizes
    assert "| desk | 512 | 512x384 |" in summary.read_text()


def _ollama(url, timeout_s):
    from amika_brain.ollama import Ollama
    return Ollama(url, timeout_s=timeout_s)
