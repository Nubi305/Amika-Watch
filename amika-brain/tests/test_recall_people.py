"""A number word that stands for people is not a count (round 35): "you two met in 2009" keeps a reply whose year is
held; closed forms only, so "I owe you two pounds" is still a count."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

LINE = Segment("I'd rather not guess. Tell me?", "casual_neutral")


@pytest.mark.parametrize("text", [
    "You two met in 2009.", "You two moved there in two thousand and nine.", "The three of us went to Tarn.",
    "Those two, honestly!", "These two are trouble.", "You two.", "We two always fought.", "Us two — what a pair.",
    "The two of them were inseparable.", "You two got married that spring.",
])
def test_a_number_word_for_people_is_not_a_count(text):
    assert not any(values & {2, 3} for values in recall_care._numbers(text)), text


@pytest.mark.parametrize("text", ["I owe you two pounds.", "Those two dogs of yours.", "She has two kids.",
                                  "We have three cats."])
def test_a_count_stays_a_count(text):
    assert any(values & {2, 3} for values in recall_care._numbers(text)), text


@pytest.mark.parametrize("reply", ["You two met in 2009, at the harbour.", "You two met in two thousand and nine.",
                                   "You two moved in together in 2009."])
def test_a_reply_with_you_two_and_a_held_year_is_kept_whole(reply):
    ground = recall_care.Ground(["when did we meet", "Earlier he said: met Ana at the harbour in 2009",
                                 "It is Sunday evening."])
    out, fired = recall_care.check([Segment(reply, "x")], ground, LINE)
    assert [s.text for s in out] == [reply] and not fired
