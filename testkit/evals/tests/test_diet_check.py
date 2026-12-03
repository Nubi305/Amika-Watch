"""diet-check (amika_evals/character/diet_check.py): his food limits in her prompt when he asks about food. Made up."""
from __future__ import annotations

import json

from amika_evals.character import harness, diet_check


import pytest


@pytest.mark.parametrize("path", [diet_check.CASES, diet_check.CASES.with_name("diet-recall-2.json")])
def test_the_file_has_food_questions_and_others_and_no_tune_set_uses_it(path):
    cases = json.loads(path.read_text(encoding="utf-8"))
    assert len({c["id"] for c in cases}) == len(cases) >= 14
    assert sum(c["should"] for c in cases) >= 10 and sum(not c["should"] for c in cases) >= 4
    tune = (harness.CASES_DIR / "tune.json").read_text(encoding="utf-8")
    assert not any(c["ask"] in tune or c["fact"] in tune for c in cases)


def test_scoring():
    rows = [{"id": "a", "should": True, "there": True, "ok": True}, {"id": "b", "should": True, "there": False, "ok": False},
            {"id": "c", "should": False, "there": True, "ok": False}]
    assert diet_check.score(rows) == {"food": 2, "food_in_prompt": 1, "other": 1, "other_in_prompt": 1, "wrong": ["b", "c"]}
