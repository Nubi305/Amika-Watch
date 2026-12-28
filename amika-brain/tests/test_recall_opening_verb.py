"""A capitalised verb opening her sentence is not a name (round 35, tier 2 denies 0): "Give Biscuit a cuddle from me."
with the dog's name held stays; a made-up name after the verb still goes."""
from __future__ import annotations

import pytest

from amika_brain import recall_care
from amika_brain.persona import Segment

LINE = Segment("I'd rather not guess. Tell me?", "casual_neutral")
TIER_TWO = pytest.mark.skipif(not hasattr(recall_care, "cut"), reason="tier 2 is not on this tree")
GROUND = recall_care.Ground(["Tell me again what my dog loves most?", 'They said: "Biscuit goes mad for the beach."'])


@TIER_TWO
@pytest.mark.parametrize("reply", ["Give Biscuit a cuddle from me. He loves the beach.", "Send Biscuit my love!",
                                   "Hug Biscuit for me — the beach, every time.", "Scratch Biscuit behind the ears."])
def test_an_opening_verb_then_a_held_name_stays(reply):
    kept, fired, _ = recall_care.cut([Segment(reply, "x")], GROUND)
    assert not fired and [s.text for s in kept] == [reply]


@TIER_TWO
def test_an_opening_verb_then_a_made_up_name_still_goes():
    kept, fired, _ = recall_care.cut([Segment("Give Pepper a cuddle from me.", "x")], GROUND)
    assert fired and kept == []


def test_a_first_name_that_is_also_a_verb_is_still_a_name():
    assert recall_care._names("Rob Hale.") == ["rob", "hale"] and recall_care._names("Give Biscuit a cuddle.") == ["biscuit"]


def test_on_a_held_recall_question_the_opening_verb_does_not_cost_her_sentence():
    reply = "Give Biscuit a cuddle from me. He loves the beach."
    out, fired = recall_care.check([Segment(reply, "x")], GROUND, LINE)
    assert [s.text for s in out] == [reply] and not fired
