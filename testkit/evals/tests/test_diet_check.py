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


def test_her_memory_runs_on_the_cases_clock_not_the_day_the_check_runs(monkeypatch, tmp_path):
    # F-ci-112: a store left on the real time recalled a dated event differently on each run day
    import time
    from datetime import datetime

    import amika_brain.memory as memory

    made = []

    class Watched(memory.MemoryStore):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            made.append(self)

    monkeypatch.setattr(memory, "MemoryStore", Watched)
    monkeypatch.setattr(time, "time", lambda: 2_000_000_000.0)  # 2033: a real-clock read would show
    case = {"id": "d", "should": True, "fact": "I can't eat peanuts.", "ask": "What should I cook tonight?",
            "in_prompt": "peanut"}
    diet_check.check(case, tmp_path)
    assert len(made) == 1 and made[0].clock() == datetime.fromisoformat(harness.DEFAULT_NOW).timestamp()
