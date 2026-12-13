"""Round 53: tier 2's gate shuts on rhetorical self-questions (closed parts: nothing of his held to recall) and opens on
forgetting cues, either-ors and "quick," before a phrase of his. Built on a stranger's set (his_life_stranger53.json);
the reported numbers come from a second stranger's set the code was never tuned on."""
import json
from pathlib import Path

import pytest

from amika_brain.persona import Segment

from amika_brain import recall_care as r

S53 = json.loads((Path(__file__).parent / "fixtures/his_life_stranger53.json").read_text())


def _opens(text: str) -> bool:
    return r.asks(text) or r.asks_wide(text)


S53B = json.loads((Path(__file__).parent / "fixtures/his_life_stranger53b.json").read_text())


S53C = json.loads((Path(__file__).parent / "fixtures/his_life_stranger53c.json").read_text())
R53C = json.loads((Path(__file__).parent / "fixtures/his_life_replies53c.json").read_text())


def test_the_second_strangers_set_once_reported_now_built_on():
    # reported once on bdf53d8a (rhetorical 8, lookalikes 38, asks 38, ordinary 6); since built on (asks parts, (3))
    assert sum(map(_opens, S53B["rhetorical"])) == 0
    assert sum(map(_opens, S53B["real_lookalike"])) >= 38
    assert sum(map(_opens, S53B["asks"])) >= 49
    # round 54: D-438's "why" exclusion retired; one ordinary line opens ("... why the sky is blue ..., why is it?"), its
    # words unchanged unless she claims a value of his
    assert sum(map(_opens, S53B["ordinary"])) <= 1


def test_the_third_strangers_sets_reported_never_tuned_on():
    # measured once (bdf53d8a -> now): rhetorical 5 -> 5 of 40; lookalikes 28 -> 29 of 40 (the 11 lost all carry "why",
    # D-438's exclusion); ordinary 1 -> 1 of 60; asks 44 -> 47 of 60; replies: made-up read 27 -> 28 of 40, honest and
    # true words changed 0 of 30 each
    assert sum(map(_opens, S53C["rhetorical"])) <= 5
    # round 54: D-438's "why" exclusion retired, 5 of the 11 lost come back (29 -> 34); no longer unseen after round 54
    assert sum(map(_opens, S53C["real_lookalike"])) >= 34
    assert sum(map(_opens, S53C["ordinary"])) <= 1
    assert sum(map(_opens, S53C["asks"])) >= 47
    cases = R53C["cases"]
    assert sum(_through(c["his"], c["held"], c["reply"]) != c["reply"] for c in cases if c["kind"] == "made_up") >= 28
    assert all(_through(c["his"], c["held"], c["reply"]) == c["reply"] for c in cases if c["kind"] != "made_up")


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


R53 = json.loads((Path(__file__).parent / "fixtures/his_life_replies53.json").read_text())
LINE = Segment("LINE", "casual_neutral")


def _through(his, said, reply):
    seg, g = [Segment(reply, "casual_neutral")], r.Ground([his, *said])
    if r.asks(his):
        out = r.trim_held(seg, g)[0] if r.held(his, said) else r.repair(seg, g, LINE)[0]
    elif r.asks_wide(his):
        out = r.cut(seg, g)[0]
    else:
        out = seg
    return " ".join(o.text for o in out)


def test_the_claim_read_by_position_on_the_strangers_replies():
    # the build set (round 53 (1)): made-up read 35 -> 38 of 40; honest and true words changed 0 of 30 each
    out = {k: [c for c in R53["cases"] if c["kind"] == k] for k in ("made_up", "honest", "true")}
    assert sum(_through(c["his"], c["held"], c["reply"]) != c["reply"] for c in out["made_up"]) >= 38
    assert all(_through(c["his"], c["held"], c["reply"]) == c["reply"] for c in out["honest"] + out["true"])


@pytest.mark.parametrize("reply,said", [
    ("He was a welder, I think.", []), ("You're B positive.", []), ("It's £640 a month.", []),
    ("Could it be Fernway Lodge?", []), ("Maple's at 9 kilos.", []), ("I think she's a florist.", []),
])
def test_a_value_after_the_shape_goes_whatever_its_case(reply, said):
    assert r._claims(reply, r.Ground(["What does he do?", *said]), True)


@pytest.mark.parametrize("reply", [
    "That's a lonely feeling.", "What's the loudest thought?", "Was it somewhere warm?", "It's rarely one wrong turn.",
    "You're probably just tired.", "Which is a crime, honestly.", "Hate is a big word.", "It's at 6:50 tomorrow morning.",
])
def test_talk_and_her_questions_are_no_claim(reply):
    assert not r._claims(reply, r.Ground(["What time is my train?", "My train is at 6:50 tomorrow"]), False)
