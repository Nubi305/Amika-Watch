"""tools/mind/chat_reuse_report.py: the cross-turn reuse table and its three bars, on made-up numbers."""
from __future__ import annotations

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("chat_reuse_report", ROOT / "tools" / "mind" / "chat_reuse_report.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def run(reuse: bool, first_ms: list[float], hashes: list[str], rss: int) -> dict:
    turns = [{"turn": i + 1, "use": ("reused" if reuse and i else "built" if not i else "restored"),
              "window_turns": min(i, 12), "kept_tokens": 2400 if reuse and i else 0, "read_tokens": 120,
              "first_token_ms": ms, "prefill_tps": 18.0, "reply_hash": h} for i, (ms, h) in enumerate(zip(first_ms, hashes))]
    return {"turns": turns, "n_ctx": 4096, "budget": {"kv": 266338304}, "kv_held_bytes_at_end": 172509120,
            "peak_rss_bytes": rss, "load_s": 27.8, "retokenize_mismatches": 0}


def test_all_bars_met():
    hashes = [f"h{i}" for i in range(14)]
    off = run(False, [128000] + [30000] * 13, hashes, 3_000_000_000)
    on = run(True, [128000, 8000] + [9000] * 12, hashes, 3_100_000_000)
    lines = mod.report(off, on)
    assert "bar first token: turn 12 9000 ms / turn 2 8000 ms = 1.12x (bar 1.5x): met" in lines
    assert "bar greedy identical: met" in lines
    assert any(line.startswith("bar peak RSS:") and line.endswith("met") and "NOT" not in line for line in lines)
    assert sum(line.startswith("| ") for line in lines) == 14 + 1


def test_bars_not_met_are_said():
    off = run(False, [1] * 14, [f"h{i}" for i in range(14)], 1000)
    on = run(True, [1, 1000] + [2000] * 12, [f"h{i}" for i in range(13)] + ["other"], 1200)
    lines = mod.report(off, on)
    assert any("2.00x (bar 1.5x): NOT met" in line for line in lines)
    assert "bar greedy identical: NOT met, turns 14" in lines
    assert any(line.startswith("bar peak RSS:") and "NOT met" in line for line in lines)


def test_a_stopped_mode_is_not_measured():
    lines = mod.report(None, run(True, [1] * 14, ["h"] * 14, 1))
    assert "without reuse: no result (stopped at its limit or an error); not measured" in lines
    assert "bar greedy identical: not measured (a mode did not finish)" in lines
    assert "bar peak RSS: not measured (a mode did not finish)" in lines
