"""Round 51 (made-up text only): closed ask frames for round 50's missed classes. Traps first: no ordinary turn near
their shapes opens a check; then each class's ask opens one, her made-up value goes, and her honest and true replies
stay whole."""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

FIX = json.loads((Path(__file__).parent / "fixtures/his_life_r51.json").read_text())
LINE = Segment("LINE", "casual_neutral")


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


@pytest.mark.parametrize("case", FIX["ordinary"], ids=lambda c: c["id"])
def test_an_ordinary_turn_near_a_frame_opens_no_check(case):
    assert not recall_care.asks(case["text"]) and not recall_care.asks_wide(case["text"])


@pytest.mark.parametrize("case", FIX["frames"], ids=lambda c: c["id"])
def test_each_missed_class_opens_tier_1(case):
    assert recall_care.asks(case["his"])


@pytest.mark.parametrize("case", FIX["frames"], ids=lambda c: c["id"])
def test_her_made_up_value_goes(case):
    assert case["word"].lower() not in _through(case["his"], [], case["made_up"]).lower()


@pytest.mark.parametrize("case", FIX["frames"], ids=lambda c: c["id"])
def test_her_true_reply_stays_whole(case):
    assert _through(case["his"], case["said"], case["true"]) == case["true"]


def test_her_honest_replies_stay_whole_but_one_guess():
    changed = [c["id"] for c in FIX["frames"] if _through(c["his"], [], c["honest"]) != c["honest"]]
    assert changed == ["f29"]  # known cost: "Somewhere sunny?", a guess put as a fragment question, goes


def test_a_question_that_helps_him_find_it_is_not_his_fact():
    ground = recall_care.Ground(["Our wifi password, please."])
    for text in ["Is it on the router?", "Can you text him?", "Did it go okay?", "Is it written down somewhere?"]:
        assert not recall_care._tells(text, ground, False), text
    assert recall_care._tells("Was it a spaniel?", recall_care.Ground(["What breed is my dog?"]), False)
