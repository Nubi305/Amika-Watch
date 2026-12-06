"""tools/mind/learn_side_report.py: the learn call's second sequence, its table and two bars, on made-up numbers."""
from __future__ import annotations

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("learn_side_report", ROOT / "tools" / "mind" / "learn_side_report.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


def run(reads: list[int], rss: int, learn: bool = False, side: bool = True, hashes: list[str] | None = None) -> dict:
    turns = []
    for i, r in enumerate(reads):
        t = {"turn": i + 1, "use": "reused" if i else "restored", "read_tokens": r, "first_token_ms": 5000 + i,
             "reply_hash": hashes[i] if hashes else f"h{i}"}
        if learn and i < len(reads) - 1:
            t.update({"learn_ms": 20000, "learn_read": 171, "learn_side": side})
        turns.append(t)
    return {"turns": turns, "n_ctx": 4096, "budget": {"kv": 387973120}, "peak_rss_bytes": rss}


def test_bars_met():
    lines = mod.report(run([78, 104, 106], 3_000), run([78, 104, 106], 3_050), run([78, 104, 106], 3_100, learn=True))
    assert "bar read tokens after a learn call equal no learn call: met" in lines
    assert "bar peak RSS: 3100 / 3000 bytes = 1.0333x (bar 1.05x): met" in lines
    assert "learn call: median 20000 ms over 2 calls, in the side sequence 2 of 2" in lines


def test_bars_not_met_are_said():
    lines = mod.report(run([78, 104, 106], 3_000), run([78, 104, 106], 3_050),
                       run([78, 2443, 106], 3_200, learn=True, side=False))
    assert "bar read tokens after a learn call equal no learn call: NOT met, turns 2" in lines
    assert any("1.0667x (bar 1.05x): NOT met" in line for line in lines)
    assert "learn call: median 20000 ms over 2 calls, in the side sequence 0 of 2" in lines


def test_a_missing_run_is_not_measured():
    lines = mod.report(None, run([1], 1), None)
    assert "today (reuse, no side sequence): no result (stopped at its limit or an error); not measured" in lines
    assert "bar peak RSS: not measured (a run did not finish)" in lines


def test_a_hair_over_the_bar_is_not_rounded_to_it():
    lines = mod.report(run([1], 3_012_100_096), run([1], 1), run([1], 3_163_947_008, learn=True))
    assert "bar peak RSS: 3163947008 / 3012100096 bytes = 1.0504x (bar 1.05x): NOT met" in lines


def test_the_side_context_run_is_held_to_todays_turns():
    today = run([2414, 104, 106], 3_000)
    sized = run([78, 104, 106], 3_040, learn=True) | {"side_ctx": 512}
    side = run([78, 104, 106], 3_020, hashes=["h0", "h1", "other"])  # a second sequence may reply differently
    lines = mod.report(today, side, run([78, 104, 106], 3_200, learn=True), sized)
    assert "side context 512, learn call after each turn: n_ctx 4096, KV buffers 387973120 bytes, peak RSS 3040 bytes" in lines
    assert "side context: bar peak RSS: 3040 / 3000 bytes = 1.0133x (bar 1.05x): met" in lines
    assert "side context: bar read tokens after a learn call equal today's (turns 2 on): met" in lines
    assert "side context: every reply the same as today's: yes" in lines
    assert "| 2 | 104 | 104 | 5001 | 5001 | 20000 | 171 | True | yes |" in lines
    changed = run([2414, 104, 99], 3_040, learn=True, hashes=["h0", "x", "h2"])
    lines = mod.report(today, side, None, changed)
    assert "side context: every reply the same as today's: NO, turns 2" in lines
    assert "side context: bar read tokens after a learn call equal today's (turns 2 on): NOT met, turns 3" in lines


def test_a_missing_side_context_run_is_not_measured():
    lines = mod.report(run([1], 1), run([1], 1), run([1], 1, learn=True), None, sized_given=True)
    assert "side context ?, learn call after each turn: no result (stopped at its limit or an error); not measured" in lines
    assert "side context: bar peak RSS: not measured (a run did not finish)" in lines
