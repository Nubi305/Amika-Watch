"""Round 53: tier 2's gate shuts on rhetorical self-questions (closed parts: nothing of his held to recall) and opens on
forgetting cues, either-ors and "quick," before a phrase of his. Built on a stranger's set (his_life_stranger53.json);
the reported numbers come from a second stranger's set the code was never tuned on."""
import json
from pathlib import Path

import pytest

from amika_brain import recall_care as r

S53 = json.loads((Path(__file__).parent / "fixtures/his_life_stranger53.json").read_text())


def _opens(text: str) -> bool:
    return r.asks(text) or r.asks_wide(text)


S53B = json.loads((Path(__file__).parent / "fixtures/his_life_stranger53b.json").read_text())


def test_the_reported_sets_counts_do_not_slip():
    # measured once, never tuned on: rhetorical 8 of 40 open (round 52: 12), real asks 38 of 40, asks 38 of 60
    assert sum(map(_opens, S53B["rhetorical"])) <= 8
    assert sum(map(_opens, S53B["real_lookalike"])) >= 38
    assert sum(map(_opens, S53B["asks"])) >= 38
    assert sum(map(_opens, S53B["ordinary"])) <= 6


def test_the_build_sets_counts_hold():
    assert sum(map(_opens, S53["rhetorical"])) <= 2
    assert sum(map(_opens, S53["real_lookalike"])) >= 38
    assert sum(map(_opens, S53["asks"])) >= 57
    assert sum(map(_opens, S53["ordinary"])) <= 3


@pytest.mark.parametrize("text", [
    "where did all my thirties go", "Where's my patience gone lately?", "what was I expecting honestly",
    "who were we fooling", "what am I doing with my time", "how did we get ourselves into this one",
    "when will I ever get it right", "how many times do I have to tell him", "what did I do to deserve a Monday like this",
    "where did we go wrong", "when did my knees get so creaky", "who even am I these days",
])
def test_rhetorical_self_questions_stay_shut(text):
    assert not _opens(text)


@pytest.mark.parametrize("text", [
    "where did my reading glasses go", "what was I meant to get for my cousin's party", "where did I put the car keys",
    "who was I supposed to call back about the gutter", "where did I leave my bike lock",
    "drawing a blank on my aunt's postcode", "my brother's shoe size, it's gone", "quick, our vet's phone number",
    "was it march or april we moved in", "how tall is my son now, what did I tell you",
])
def test_real_asks_still_open(text):
    assert _opens(text)
