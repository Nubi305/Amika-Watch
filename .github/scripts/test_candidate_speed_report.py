"""tools/mind/candidate_speed_report.py: medians and the "no worse" bar, on made-up numbers."""
from __future__ import annotations

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("candidate_speed_report", ROOT / "tools" / "mind" / "candidate_speed_report.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def chat(first_ms: list[float], decode: list[float], rss: int = 3_000_000_000) -> dict:
    turns = [{"turn": i + 1, "first_token_ms": ms, "decode_tps": tps, "generated": 32} for i, (ms, tps) in enumerate(zip(first_ms, decode))]
    return {"turns": turns, "peak_rss_bytes": rss, "load_s": 12.5}


def test_turn_one_is_left_out_of_first_token():
    s = mod.summary(chat([90000, 4000, 5000, 6000], [8, 9, 10, 11]))
    assert s["first_token_ms"] == 5000
    assert s["decode_tps"] == 9.5


def test_no_worse_within_five_percent_only():
    base = mod.summary(chat([1, 4000, 4000, 4000], [10, 10, 10, 10]))
    assert mod.no_worse(base, mod.summary(chat([1, 4190, 4190, 4190], [9.6, 9.6, 9.6, 9.6])))
    assert not mod.no_worse(base, mod.summary(chat([1, 4300, 4300, 4300], [12, 12, 12, 12])))  # first token slower
    assert not mod.no_worse(base, mod.summary(chat([1, 3000, 3000, 3000], [9, 9, 9, 9])))  # decode slower


def test_a_missing_result_is_not_measured(tmp_path):
    p = tmp_path / "base.json"
    import json
    p.write_text(json.dumps(chat([1, 4000, 4000], [10, 10, 10])))
    lines = mod.report([("gemma3", json.loads(p.read_text())), ("gemma4-e4b", None)])
    assert any("| gemma3 |" in line and "| base |" in line for line in lines)
    assert any("gemma4-e4b | not measured" in line for line in lines)
    assert "not the phone" in lines[0]


def test_a_missing_decode_is_not_measured():
    base = mod.summary(chat([1, 4000], [10, 10]))
    empty = mod.summary({"turns": [{"turn": 1, "first_token_ms": 1, "decode_tps": 0, "generated": 1}]})
    assert mod.no_worse(base, empty) is None
