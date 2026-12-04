"""tools/mind_bakeoff.py: the fast-mind bake-off's speed side, from made-up files of each tool's JSON shape."""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import mind_bakeoff  # noqa: E402


def _sound(model: str, base: float) -> dict:
    rows = []
    for i, way in enumerate(["none", "before", "during"] * 4):
        extra = {"none": 2.0, "before": 0.0, "during": 3.0}[way]
        rows.append({"way": way, "stt_s": 0.8, "first_sound_s": base + extra + (i % 2) * 0.2, "decode_tps": 3.2 if base > 5 else 7.0})
    return {"model": model, "rows": rows}


def _write(folder: Path, name: str, data: dict) -> None:
    (folder / name).write_text(json.dumps(data), encoding="utf-8")


def _files(folder: Path, cand_base: float) -> None:
    for model, base in (("gemma3:4b", 7.4), ("gemma3n:e2b", cand_base)):
        s = mind_bakeoff.slug(model)
        _write(folder, f"first-sound-{s}-1.json", _sound(model, base))
        _write(folder, f"first-sound-{s}-2.json", _sound(model, base))
        _write(folder, f"measure-{s}.json", {"models": [{"model": model, "load_s": 12.345, "loaded_gb": 3.1,
                                                         "summary": {"tokens_per_s": 3.21, "format_ok": "7/7", "persona_read_s": 90.0}}]})
    _write(folder, "gaps-gemma3-4b.json", {"model": "gemma3:4b", "judged": {"old": {"talks": 12, "talks_with_gap": 9,
                                                                                    "gap_worst_s": 2.1, "gap_s": 1.0, "dead_s": 9.0}}})


def test_slug_names_files_as_the_workflow_does():
    assert mind_bakeoff.slug("gemma3:4b") == "gemma3-4b" and mind_bakeoff.slug("qwen2.5:3b") == "qwen2-5-3b"


def test_a_faster_model_meets_the_bar_and_every_number_is_pooled_over_blocks(tmp_path):
    _files(tmp_path, cand_base=3.0)
    out = tmp_path / "out.json"
    assert mind_bakeoff.main([str(tmp_path), "--json", str(out), "--summary", str(tmp_path / "s.md")]) == 0
    got = json.loads(out.read_text())
    base, cand = got["models"]
    assert base["model"] == "gemma3:4b" and base["blocks"] == 2 and base["talks_before"] == 8
    assert base["first_sound_before_s"] == 8.3  # 0.8 + 7.4 (+0.2 on half): median of 8.2 and 8.4
    assert base["load_s"] == 12.35 and base["memory_gb"] == 3.1 and base["format_ok"] == "7/7"
    assert base["talks_with_gap"] == 9 and cand["talks_with_gap"] is None  # no gaps file: not measured
    assert cand["judged"]["speed_bar"] is True and cand["judged"]["before_lower"] >= 0.3
    text = (tmp_path / "s.md").read_text()
    assert "| gemma3n:e2b |" in text and "| met |" in text and "not measured" in text and "6-core" in text


def test_a_model_only_a_little_faster_misses_the_bar(tmp_path):
    _files(tmp_path, cand_base=6.5)
    got = mind_bakeoff.model_numbers(tmp_path, "gemma3n:e2b")
    judged = mind_bakeoff.judge(mind_bakeoff.model_numbers(tmp_path, "gemma3:4b"), got)
    assert judged["speed_bar"] is False and 0 < judged["before_lower"] < 0.3


def test_a_model_with_no_first_sound_is_not_measured_not_failed(tmp_path):
    _files(tmp_path, cand_base=3.0)
    for p in tmp_path.glob("first-sound-gemma3n-e2b-*.json"):
        p.unlink()
    got = mind_bakeoff.model_numbers(tmp_path, "gemma3n:e2b")
    assert got["first_sound_before_s"] is None and got["blocks"] == 0
    assert mind_bakeoff.judge(mind_bakeoff.model_numbers(tmp_path, "gemma3:4b"), got)["speed_bar"] is None


def test_a_file_of_another_model_is_not_read_as_this_ones(tmp_path):
    _files(tmp_path, cand_base=3.0)
    _write(tmp_path, "first-sound-gemma3n-e2b-3.json", _sound("gemma3:4b", 1.0))  # misnamed
    assert mind_bakeoff.model_numbers(tmp_path, "gemma3n:e2b")["blocks"] == 2


def test_the_screen_drops_a_model_that_breaks_her_format_or_writes_no_faster(tmp_path):
    _files(tmp_path, cand_base=3.0)
    assert mind_bakeoff.main([str(tmp_path), "--screen", "gemma3n:e2b"]) == 3  # same 3.21 tokens/s as the baseline
    measure = tmp_path / "measure-gemma3n-e2b.json"
    row = {"model": "gemma3n:e2b", "load_s": 5.0, "loaded_gb": 2.0, "summary": {"tokens_per_s": 6.0, "format_ok": "7/7"}}
    measure.write_text(json.dumps({"models": [row]}))
    assert mind_bakeoff.main([str(tmp_path), "--screen", "gemma3n:e2b", "--summary", str(tmp_path / "s.md")]) == 0
    assert "goes on" in (tmp_path / "s.md").read_text()
    row["summary"]["format_ok"] = "4/7"
    measure.write_text(json.dumps({"models": [row]}))
    base = mind_bakeoff.model_numbers(tmp_path, "gemma3:4b")
    assert "format kept 4/7" in mind_bakeoff.screen(base, mind_bakeoff.model_numbers(tmp_path, "gemma3n:e2b"))
    measure.write_text(json.dumps({"models": [{"model": "gemma3n:e2b", "error": "not pulled"}]}))
    assert "not pulled" in mind_bakeoff.screen(base, mind_bakeoff.model_numbers(tmp_path, "gemma3n:e2b"))
