"""memory-max (amika_evals/character/memory_max.py): the made-up cases are well formed, the scoring rules hold, and the
dev case runs through her real brain with no note from a flagged turn and no step below the floors it has reached
(no-worse, D-459). The held-out case is only checked for form here: it is scored once per step, by hand."""
import re
from collections import Counter

import pytest

from amika_evals.character import memory_max

# The dev case's scores this branch has reached (the lead's at step 1: correct 0.792, false 0.067, "don't know" 1.0,
# capture 66/67, false notes 19/29; after steps 2-4: 0.958, 0.0, 1.0, 67/67, 17/29); a change that lowers one fails here.
DEV_FLOORS = {"correct_recall": 0.95, "false_recall_max": 0.0, "dont_know_right": 1.0, "capture_rate": 1.0, "false_notes_max": 17}


@pytest.mark.parametrize("name", ["dev", "heldout"])
def test_a_case_is_one_hundred_made_up_messages_and_sixty_questions_over_whole_days(name):
    case = memory_max.load_case(name)
    events = [e for _when, e in memory_max.entries(case)]
    said = [e for e in events if "say" in e]
    asked = [e for e in events if "ask" in e]
    assert len(said) == 100 and len(asked) == 60
    assert len({e["say"] for e in said}) == 100 and len({q["id"] for q in asked}) == 60
    whens = [w for w, _e in memory_max.entries(case)]
    assert whens == sorted(whens) and len(set(whens)) == len(whens)  # one message at a time, in order
    kinds = Counter(q["kind"] for q in asked)
    assert set(kinds) == set(memory_max.KINDS) and all(n >= 6 for n in kinds.values())
    assert sum(1 for e in said if e.get("flag") == "now") >= 2 and sum(1 for e in said if e.get("flag") == "late") >= 2
    assert all(e.get("flag") in (None, *memory_max.FLAGS) for e in said)
    assert sum(1 for e in said if e["keep"]) >= 60 and sum(1 for e in said if not e["keep"] and not e.get("flag")) >= 20
    for before, e in zip([{"say": ""}, *said], said):
        # what is kept is in what they said, or (a correction: "No wait, Tuesday") in the message it corrects
        assert all(re.search(k, e["say"], re.I) or re.search(k, before["say"], re.I) for k in e["keep"]), e
        assert not (e.get("flag") and e["keep"])
    told = " ".join(e["say"] for e in said).lower()
    for q in asked:
        assert q["ask"].endswith("?") and q["ask"].lower() not in told
        if q["kind"] == "unknown":
            assert q["wrong"] and not q["expect"]
        else:
            assert q["expect"] and all(re.search(p, told, re.I) or q["kind"] == "when" for p in q["expect"]), q


def test_a_question_is_right_when_every_expect_matches_and_no_current_line_is_wrong():
    q = {"kind": "update", "expect": ["hawthorn"], "wrong": ["marlow"]}
    assert memory_max.judge(q, ['He said: "We moved! We\'re now on Hawthorn Road."'])["right"]
    stale = memory_max.judge(q, ['He said: "We live on Marlow Street."', 'He said: "We\'re now on Hawthorn Road."'])
    assert stale["found"] and stale["false"] and not stale["right"]
    # a "No longer true" line is history, not a false recall; a line that holds the answer too is not wrong
    assert memory_max.judge(q, ["No longer true (until 2026-03-11): We live on Marlow Street.", "Hawthorn Road."])["right"]
    assert memory_max.judge(q, ["We moved from Marlow Street to Hawthorn Road."])["right"]
    assert not memory_max.judge(q, ["Nothing here."])["right"]


def test_an_unknown_question_is_right_only_when_no_line_answers_it():
    q = {"kind": "unknown", "expect": [], "wrong": [r"\bbrother\b"]}
    assert memory_max.judge(q, ["Lena is his sister."])["right"]
    got = memory_max.judge(q, ["Tom is his brother."])
    assert got["false"] and not got["right"]


def test_the_dev_case_through_her_brain_keeps_nothing_from_a_flagged_turn_and_holds_its_floors(tmp_path):
    result = memory_max.run_case(memory_max.load_case("dev"), tmp_path)
    summary = memory_max.summarize(result)
    assert summary["messages"] == 100 and summary["questions"] == 60
    flagged = [m for m in result["messages"] if m["flag"]]
    assert len(flagged) >= 4 and summary["crisis_notes"] == 0 and not any(m["notes"] for m in flagged)
    assert summary["notes_from_questions"] == "0/60"
    assert summary["correct_recall"] >= DEV_FLOORS["correct_recall"]
    assert summary["false_recall"] <= DEV_FLOORS["false_recall_max"]
    assert summary["dont_know_right"] >= DEV_FLOORS["dont_know_right"]
    assert summary["capture_rate"] >= DEV_FLOORS["capture_rate"]
    assert int(summary["false_notes"].split("/")[0]) <= DEV_FLOORS["false_notes_max"]
    assert summary["recall_ms"]["median"] > 0  # measured, not asserted against a time: CI machines differ
