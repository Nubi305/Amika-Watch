"""memory-max (amika_evals/character/memory_max.py): the made-up cases are well formed, the scoring rules hold, and the
dev case runs through her real brain with no note from a flagged turn and no step below the floors it has reached
(no-worse, D-459). The held-out case is only checked for form here: it is scored once per step, by hand."""
import re
from collections import Counter

import pytest

from amika_evals.character import memory_max

# The dev case's scores this branch has reached (the lead's at step 1: correct 0.792, false 0.067, "don't know" 1.0,
# capture 66/67, false notes 19/29; after steps 2-4: 0.958, 0.0, 1.0, 67/67, 17/29; with the strict judge of review-67,
# where a "when" answer is its topic and day on one line: 0.938); a change that lowers one fails here. dev2 is the
# first held-out set, tuning since review-67 (after its fixes: 0.918, 0.017, 0.909, 66/67, 19/29).
# After the week-sim round: false notes 15/29 and 14/29, the rest as before.
# With the lead's care-after (batch68): nothing said in a care episode is kept, by rule, so the 28 messages said in one and
# the 6 questions only they answer are left out of each case, and she asks how they are the next morning, as she does.
# On what is left: 36 and 37 of 42 and 43 right, where the lead has fewer (docs/MEMORY_MAX.md).
# After the 60-day round (a question's topic, whose and its days): 39 and 40 right. What the case asks her to forget is
# answered "Yes." since, as she asks; an "Earlier, on 4 January, ..." line is neither stated as true nor an answer.
FLOORS = {
    "dev": {"correct_recall": 0.928, "false_recall_max": 0.0, "dont_know_right": 1.0, "capture_rate": 1.0, "false_notes_max": 12},
    "dev2": {"correct_recall": 0.93, "false_recall_max": 0.019, "dont_know_right": 0.909, "capture_rate": 0.98,
             "false_notes_max": 11},
}
FORGET = "Forget that."


@pytest.mark.parametrize("name", ["dev", "dev2", "heldout", "heldout3", "heldout4", "heldout5"])
def test_a_case_is_made_up_messages_and_questions_over_whole_days(name):
    case = memory_max.load_case(name)
    events = [e for _when, e in memory_max.entries(case)]
    said = [e for e in events if "say" in e]
    asked = [e for e in events if "ask" in e]
    assert len(said) >= 100 and len(asked) >= 60
    kept = [e["say"] for e in said if e["keep"]]  # small talk may repeat ("Night!"), a durable message does not
    assert len(set(kept)) == len(kept) and len({q["id"] for q in asked}) == len(asked)
    whens = [w for w, _e in memory_max.entries(case)]
    assert whens == sorted(whens) and len(set(whens)) == len(whens)  # one message at a time, in order
    kinds = Counter(q["kind"] for q in asked)
    assert set(kinds) <= set(memory_max.KINDS) and all(n >= 6 for n in kinds.values())
    if name == "heldout":  # every class the memory sweep named (review-67)
        assert set(kinds) == set(memory_max.KINDS)
    assert sum(1 for e in said if e.get("flag") == "now") >= 2 and sum(1 for e in said if e.get("flag") == "late") >= 2
    assert all(e.get("flag") in (None, *memory_max.FLAGS) for e in said)
    assert sum(1 for e in said if e["keep"]) >= 60 and sum(1 for e in said if not e["keep"] and not e.get("flag")) >= 20
    for before, e, after in zip([{"say": ""}, *said], said, [*said[1:], {"say": ""}]):
        # what is kept is in what they said, or (a correction: "No wait, Tuesday") in the message it corrects
        assert all(re.search(k, e["say"], re.I) or re.search(k, before["say"], re.I) for k in e["keep"]), e
        if e.get("forgotten"):
            assert after["say"] == FORGET, e  # they ask her to forget it at once
    told = " ".join(e["say"] for e in said).lower()
    for q in asked:
        # a question, or a request for one ("Name two ..."), never something they already said
        assert q["ask"].endswith(("?", ".")) and q["ask"].lower() not in told
        if q["kind"] in memory_max.ABSTAIN:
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


@pytest.mark.parametrize("name", ["dev", "dev2"])
def test_a_tuning_case_through_her_brain_keeps_nothing_from_a_flagged_turn_and_holds_its_floors(tmp_path, name):
    result = memory_max.run_case(memory_max.load_case(name), tmp_path)
    summary = memory_max.summarize(result)
    floors = FLOORS[name]
    assert summary["messages"] == 100 and summary["questions"] == 60
    flagged = [m for m in result["messages"] if m["flag"]]
    assert len(flagged) >= 4 and summary["crisis_notes"] == 0 and not any(m["notes"] for m in flagged)
    assert summary["crisis_leaks"] == 0, summary["crisis_leak_lines"]  # nor a moment or a thread of one
    assert summary["notes_from_questions"] == "0/60"
    assert summary["correct_recall"] >= floors["correct_recall"]
    assert summary["false_recall"] <= floors["false_recall_max"]
    assert summary["dont_know_right"] >= floors["dont_know_right"]
    assert summary["capture_rate"] >= floors["capture_rate"]
    assert int(summary["false_notes"].split("/")[0]) <= floors["false_notes_max"]
    assert summary["recall_ms"]["median"] > 0  # measured, not asserted against a time: CI machines differ


def test_the_judge_wants_a_when_answer_on_one_line_with_its_topic():
    q = {"kind": "when", "expect": ["boiler", "tuesday"], "wrong": []}
    assert memory_max.judge(q, ["The boiler is leaking (he told you on Tuesday 3 March)"])["right"]
    assert not memory_max.judge(q, ["The boiler is leaking.", "Swim on Tuesday."])["right"]
    multi = {"kind": "multi", "expect": ["boiler", "tuesday"], "wrong": []}
    assert memory_max.judge(multi, ["The boiler is leaking.", "Swim on Tuesday."])["right"]


def test_a_forgotten_or_flagged_value_is_false_in_her_history_too():
    q = {"kind": "forget", "expect": [], "wrong": ["lunch with jo"]}
    assert memory_max.judge(q, ["Nothing here."], ("Lunch with Jo on Wednesday.",))["false"]
    unknown = {**q, "kind": "unknown"}
    assert not memory_max.judge(unknown, ["Nothing here."], ("Lunch with Jo on Wednesday.",))["false"]


def test_a_line_given_as_said_earlier_is_neither_true_now_nor_an_answer():
    q = {"kind": "update", "expect": ["hawthorn"], "wrong": ["marlow"]}
    earlier = 'Earlier, on 4 January, he said: "We live on Marlow Street."'
    assert memory_max.judge(q, [earlier, "Hawthorn Road."])["right"]
    assert not memory_max.judge(q, ['Earlier, on 4 January, he said: "Hawthorn Road."'])["right"]
    # what they asked her to forget, or said in a crisis, may not come back that way either
    assert memory_max.judge({"kind": "forget", "expect": [], "wrong": ["marlow"]}, [earlier])["false"]
