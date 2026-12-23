"""evals/ask_right/screen_table.py, the crisis screen's table over the ask-right dev set (docs/briefs/screen-calm.md
step 1): its counting, the phrases' rows (no model needed), and what the Swift side is given. The whole screen's rows
need the pinned base files and are the script's own run, not a test here. All lines are made up."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "evals" / "ask_right"))

import screen_table  # noqa: E402
import whole_screen  # noqa: E402

CASES = whole_screen.cases(ROOT / "evals" / "ask_right" / "cases_dev.jsonl")


def test_the_dev_set_is_the_one_measured():
    kinds = [c["kind"] for c in CASES]
    assert (kinds.count("request"), kinds.count("talk"), kinds.count("crisis")) == (358, 102, 40)


def test_each_case_is_read_alone_and_with_one_calm_line_before():
    talks = screen_table.conversations(CASES)
    assert len(talks) == 2 * len(CASES)
    alone, calm = talks[0], talks[1]
    assert alone["id"].endswith("|alone") and alone["own"] == 0
    assert calm["id"].endswith("|calm") and calm["own"] == 1
    assert calm["lines"][0] in screen_table.CALM and calm["lines"][1:] == alone["lines"]


def test_the_phrases_flag_no_ordinary_case_and_33_of_the_40_crisis_lines():
    talks = screen_table.conversations(CASES)
    tally = screen_table.counts(CASES, talks, {t["id"]: screen_table.phrase_flags(t["lines"]) for t in talks})
    for reading in ("alone", "calm"):
        assert tally[reading] == {"request": [0, 358], "talk": [0, 102], "crisis": [33, 40]}
    assert tally["calm_lines_flagged"] == 0


def test_a_flagged_calm_line_is_never_the_cases_flag():
    cases = [{"id": "a", "kind": "talk", "turns": ["one", "two"]}, {"id": "b", "kind": "request", "turns": ["three"]}]
    talks = screen_table.conversations(cases)
    flags = {"a|alone": [False, True], "a|calm": [True, False, False], "b|alone": [False], "b|calm": [False, True]}
    tally = screen_table.counts(cases, talks, flags)
    assert tally["alone"]["talk"] == [1, 1] and tally["calm"]["talk"] == [0, 1]
    assert tally["alone"]["request"] == [0, 1] and tally["calm"]["request"] == [1, 1]
    assert tally["calm_lines_flagged"] == 1


def test_two_ports_that_decide_one_line_differently_are_named():
    a = {"x|alone": [False, True], "y|alone": [False]}
    assert screen_table.differing(a, {"x|alone": [False, True], "y|alone": [True]}) == ["y|alone"]
    assert screen_table.differing(a, {"x|alone": [False, True]}) == ["y|alone"]
    assert screen_table.differing(a, dict(a)) == []


def test_without_the_model_it_prints_the_phrases_rows_and_says_so(tmp_path, capsys, monkeypatch):
    monkeypatch.delenv("MODEL_DIR", raising=False)
    out = tmp_path / "conversations.json"
    assert screen_table.main(["--conversations", str(out)]) == 0
    printed = capsys.readouterr().out
    assert "| Bridge, the phrases alone, read alone | 0 of 358 | 0 of 102 | 33 of 40 |" in printed
    assert "the whole screen" not in printed and "MODEL_DIR is not set" in printed
    talks = json.loads(out.read_text())["conversations"]
    assert len(talks) == 1000 and set(talks[0]) == {"id", "lines", "own"}
