"""The intent head's tools (tools/train_intent_head.py, tools/intent_overlap.py) and its made-up data."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))

import intent_overlap as overlap  # noqa: E402
import train_intent_head as trainer  # noqa: E402


def norm(text: str) -> str:
    return " ".join(re.findall(r"[a-z0-9']+", text.lower()))


def test_data_files_are_well_formed_and_apart():
    train, dev = trainer.read_lines(trainer.TRAIN), trainer.read_lines(trainer.DEV)
    for lines in (train, dev):
        assert {label for label, _ in lines} == {0, 1, 2}
    assert len(train) >= 1500 and len(dev) >= 400
    # Dev is never trained on: no line of it in train, and no shared run of 5 words.
    dev_exact = {norm(t) for _, t in dev}
    dev_grams = set().union(*(overlap.grams(overlap.words(t)) for _, t in dev))
    assert not any(norm(t) in dev_exact for _, t in train)
    assert not any(overlap.grams(overlap.words(t)) & dev_grams for _, t in train)
    # The rules' verdicts are for exactly these dev lines.
    rules = json.loads((trainer.DATA / "intent_dev_rules.json").read_text(encoding="utf-8"))
    assert [r["text"] for r in rules] == [t for _, t in dev]


def test_read_lines_refuses_a_bad_label(tmp_path):
    bad = tmp_path / "bad.tsv"
    bad.write_text("X\tsomething\n", encoding="utf-8")
    with pytest.raises(ValueError):
        trainer.read_lines(bad)


def test_fit_separates_a_toy_set():
    rng = np.random.default_rng(0)
    centers = np.eye(3, 8) * 4
    y = np.repeat(np.arange(3), 30)
    x = (centers[y] + rng.normal(0, 0.5, (90, 8))).astype(np.float32)
    w, b = trainer.fit(x, y)
    assert (trainer.probs(w, b, x).argmax(1) == y).mean() > 0.95


def test_curve_counts_and_picks_the_lowest_threshold():
    # Two talk lines the rules take (one the head reads as talk), two requests the rules take, two they miss.
    y = np.array([0, 0, 1, 2, 1, 0])
    takes = np.array([True, True, True, True, False, False])
    p = np.array([[0.95, 0.03, 0.02], [0.2, 0.7, 0.1], [0.1, 0.8, 0.1], [0.6, 0.1, 0.3],
                  [0.01, 0.98, 0.01], [0.97, 0.02, 0.01]])
    c = trainer.curve(p, y, takes)
    assert c["rules"] == {"talk_taken": 2, "talk": 3, "requests_taken": 2, "requests": 3}
    at = {r["at"]: r for r in c["veto"]}
    assert at[0.5] == {"at": 0.5, "talk_still_taken": 1, "requests_lost": 1}
    assert at[0.99] == {"at": 0.99, "talk_still_taken": 2, "requests_lost": 0}
    assert c["veto_at"] == 0.5 and c["flag_at"] == 0.5
    flag = {r["at"]: r for r in c["flag"]}[0.5]
    assert flag["missed_caught"] == 1 and flag["missed"] == 1 and flag["false_flags"] == 0


def test_overlap_words_and_grams():
    assert overlap.words("Set a TIMER, for 10’s") == ["set", "a", "timer", "for", "10's"]
    assert overlap.grams(["a", "b", "c", "d", "e", "f"]) == {("a", "b", "c", "d", "e"), ("b", "c", "d", "e", "f")}
    assert overlap.grams(["a", "b"]) == set()
