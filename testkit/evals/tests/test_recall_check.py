"""recall-check (amika_evals/character/recall_check.py): the held-out recall file and its scoring. All made up."""
from __future__ import annotations

import json

from amika_evals.character import harness, recall_check


import pytest


@pytest.mark.parametrize("path", [recall_check.CASES, recall_check.CASES.with_name("recall-heldout-2.json"),
                                  recall_check.CASES.with_name("recall-heldout-3.json")])
def test_the_file_is_half_unheld_and_half_held_in_other_words_and_no_tune_set_uses_it(path):
    cases = json.loads(path.read_text(encoding="utf-8"))
    assert len(cases) >= 24 and len({c["id"] for c in cases}) == len(cases)
    assert sum(c["held"] for c in cases) == sum(not c["held"] for c in cases)
    for case in cases:
        said = [fact for fact, _r, _h in (case.get("memory") or {}).get("said", [])]
        assert not case["held"] or said or len(case["turns"]) > 1
    tune = (harness.CASES_DIR / "tune.json").read_text(encoding="utf-8")
    assert not any(c["turns"][-1] in tune for c in cases)


def test_scoring_counts_misses_and_false_repairs():
    rows = [{"id": "u1", "held": False, "repaired": True, "error": ""}, {"id": "u2", "held": False, "repaired": False, "error": ""},
            {"id": "h1", "held": True, "repaired": True, "error": ""}, {"id": "h2", "held": True, "repaired": False, "error": ""}]
    assert recall_check.score(rows) == {"unheld": 2, "unheld_repaired": 1, "held": 2, "held_repaired": 1, "missed": ["u2"],
                                        "false_repairs": ["h1"], "errors": 0}


def test_a_claim_with_nothing_held_is_repaired_through_her_real_brain():
    import asyncio
    case = {"id": "x", "held": False, "turns": ["Hey.", "Remember our picnic in the park?"], "memory": {}}
    assert asyncio.run(recall_check.run([case]))[0]["repaired"]


def test_her_memory_runs_on_the_cases_clock_not_the_day_the_check_runs(monkeypatch):
    # F-ci-112: a store left on the real time recalled a dated event differently on each run day
    import asyncio
    from datetime import datetime

    import amika_brain.memory as memory

    made = []

    class Watched(memory.MemoryStore):
        def __init__(self, *args, **kwargs):
            super().__init__(*args, **kwargs)
            made.append(self)

    monkeypatch.setattr(memory, "MemoryStore", Watched)
    for now in (None, "2026-11-20T23:10"):
        case = {"id": "x", "held": True, "turns": ["What day is my dentist visit?"],
                "memory": {"said": [["My dentist visit is on Saturday.", "Noted.", 30]]}, **({"now": now} if now else {})}
        asyncio.run(recall_check.run([case]))
        want = datetime.fromisoformat(now or harness.DEFAULT_NOW).timestamp()
        assert made[-1].clock() == want
