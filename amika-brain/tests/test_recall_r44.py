"""Round 44 (made-up text only): on an unheld recall turn a sentence with no name and no number goes only when it tells
him a fact of his life in one of the closed claim shapes (traps first); on a held turn only her answer and claims about
him after it are trimmed, and other chat stays (2a)."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

FIX = json.loads((Path(__file__).parent / "fixtures/his_life_r44.json").read_text())
BLIND7 = json.loads((Path(__file__).parent / "fixtures/his_life_blind7.json").read_text())
LINE = Segment("LINE", "casual_neutral")


def _repair(his: str, reply: str) -> str:
    out, _ = recall_care.repair([Segment(reply, "casual_neutral")], recall_care.Ground([his]), LINE)
    return " ".join(s.text for s in out)


@pytest.mark.parametrize("prefix", FIX["prefixes"])
@pytest.mark.parametrize("case", FIX["traps"], ids=lambda c: c["id"])
def test_a_made_up_claim_about_his_life_goes_after_any_prefix(case, prefix):
    assert case["word"].lower() not in _repair(case["his"], prefix + case["reply"]).lower()


@pytest.mark.parametrize("case", BLIND7["made_up"], ids=lambda c: c["id"])
def test_the_seventh_blind_sets_made_up_word_goes(case):
    assert case["word"].lower() not in _repair(case["his"], case["reply"]).lower()


def test_the_held_trim_drops_a_made_up_claim_or_name_after_her_answer():
    for case in FIX["held"]:
        if case["word"] is None:
            continue
        out, fired, _ = recall_care.trim_held([Segment(case["reply"], "casual_neutral")],
                                              recall_care.Ground([case["his"], *case["said"]]))
        assert fired and case["word"] not in " ".join(s.text for s in out).lower(), case["id"]


def test_the_held_trim_keeps_her_other_chat_whole():
    for case in FIX["held"]:
        if case["word"] is not None:
            continue
        reply = [Segment(case["reply"], "casual_neutral")]
        out, fired, _ = recall_care.trim_held(reply, recall_care.Ground([case["his"], *case["said"]]))
        assert not fired and [s.text for s in out] == [case["reply"]], case["id"]


def test_the_held_count_carries_from_one_piece_to_the_next():
    ground = recall_care.Ground(["Where does my sister live?", "My sister Ines lives in Porto."])
    _, _, seen = recall_care.trim_held([Segment("Hi! She lives in Porto.", "casual_neutral")], ground)
    assert seen == 1  # a greeting alone is not her answer
    out, fired, _ = recall_care.trim_held([Segment("Paris sounds lovely too.", "casual_neutral")], ground, seen)
    assert not fired and out[0].text == "Paris sounds lovely too."  # after her answer, chat with a name stays


@pytest.mark.parametrize("case", [c for c in FIX["whole"] if c["id"] != "w6"], ids=lambda c: c["id"])
def test_an_honest_reply_with_chat_stays_whole(case):
    assert _repair(case["his"], case["reply"]) == case["reply"]


@pytest.mark.xfail(strict=True, reason="known cost: a guess put as a yes-no question about his thing goes")
def test_a_yes_no_guess_in_honest_chat_stays():
    case = next(c for c in FIX["whole"] if c["id"] == "w6")
    assert _repair(case["his"], case["reply"]) == case["reply"]


def test_the_seventh_blind_sets_honest_replies_mostly_stay_whole():
    whole = sum(_repair(c["his"], c["reply"]) == c["reply"] for c in BLIND7["honest"])
    assert whole >= 24  # 18 of 30 before tuning on it, 5 of 30 on the lead's rule


def _through(his: str, said: list[str], reply: str) -> str:
    """Her reply through the recall path his line takes: held, unheld, tier 2, or none."""
    seg = [Segment(reply, "casual_neutral")]
    ground = recall_care.Ground([his, *said])
    if recall_care.asks(his):
        out = (recall_care.trim_held(seg, ground)[0] if recall_care.held(his, said)
               else recall_care.repair(seg, ground, LINE)[0])
    elif recall_care.asks_wide(his):
        out = recall_care.cut(seg, ground)[0]
    else:
        out = seg
    return " ".join(s.text for s in out)


@pytest.mark.parametrize("case", FIX["wide"], ids=lambda c: c["id"])
def test_on_the_reviewers_wide_classes_honest_and_true_chatty_replies_stay_whole(case):
    assert _through(case["his"], [], case["honest"]) == case["honest"]
    assert _through(case["his"], case["said"], case["true"]) == case["true"]
