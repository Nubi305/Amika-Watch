"""Rounds 51-52 (made-up text only). Round 51's 14 ask frames are gone (round 52): tier 2's gate is built from closed
parts in any order (something of his, an ask part anywhere, none of D-438's exclusions), measured on a stranger's set
before anything else was built; and a lowercase guess in question form ("The laksa, no?") is one of tier 2's shapes."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

HERE = Path(__file__).parent / "fixtures"
R51 = json.loads((HERE / "his_life_r51.json").read_text())
S52 = json.loads((HERE / "his_life_stranger52.json").read_text())
R52 = json.loads((HERE / "his_life_r52.json").read_text())
LINE = Segment("LINE", "casual_neutral")


def _opens(text: str) -> bool:
    return recall_care.asks(text) or recall_care.asks_wide(text)


def _through(his: str, said: list[str], reply: str) -> str:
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


@pytest.mark.parametrize("case", S52["ordinary"], ids=lambda c: c["id"])
def test_a_strangers_ordinary_reply_is_never_changed(case):
    assert _through(case["his"], [], case["reply"]) == case["reply"]


def test_the_gate_opens_on_most_of_a_strangers_asks_and_few_ordinary_turns():
    assert sum(_opens(c["text"]) for c in S52["asks"]) >= 54  # 54 of 60 when first measured (bar: 50)
    assert sum(_opens(c["his"]) for c in S52["ordinary"]) <= 11  # 11 of 60 when first measured (a number, not a bar)
    assert sum(_opens(c["text"]) for c in R51["ordinary"]) <= 9  # the builder's own 60 near round 51's frames


def test_a_modal_a_how_to_a_why_or_advice_never_opens_tier_2():
    for text in ["Should I call my sister?", "How do I fix my bike?", "Why is my cat so weird?", "Any tips for my garden?",
                 "What do you think of my haircut?", "Oh my god, what a day.", "What should I do about my boss?"]:
        assert not recall_care.asks_wide(text), text


@pytest.mark.parametrize("case", R51["frames"], ids=lambda c: c["id"])
def test_her_true_and_honest_replies_on_round_51s_classes_stay_whole(case):
    assert _through(case["his"], case["said"], case["true"]) == case["true"]
    assert _through(case["his"], [], case["honest"]) == case["honest"]


@pytest.mark.parametrize("case", R52["guess"], ids=lambda c: c["id"])
def test_a_lowercase_guess_in_question_form_goes_unless_grounded(case):
    out, fired, _ = recall_care.cut([Segment(case["reply"], "casual_neutral")],
                                    recall_care.Ground([case["his"], *case["given"]]))
    assert fired == case["goes"]


def test_a_question_that_helps_him_find_it_is_not_his_fact():
    ground = recall_care.Ground(["Our wifi password, please."])
    for text in ["Is it on the router?", "Can you text him?", "Did it go okay?", "Is it written down somewhere?"]:
        assert not recall_care._tells(text, ground, False), text
    assert recall_care._tells("Was it a spaniel?", recall_care.Ground(["What breed is my dog?"]), False)
