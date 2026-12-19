"""Round 54c2 (D-470 2): an ask with no "my" after a thing a row they gave holds whole opens recall care's tier 1
(recall_care.asks_thing). Made-up lines only."""
import json
from pathlib import Path

import pytest

from amika_brain import recall_care as r
from amika_brain.persona import Segment

OPENS = [
    ("When's the dentist?", ["The dentist is on Thursday at 3."]),
    ("what time is the pottery class", ["Pottery class starts at 6:30 pm."]),
    ("How much was the roof quote?", ["The roof quote came to 4,200."]),
    ("gym locker combo?", ["The gym locker combo is 3-19-27."]),
    ("which platform does the early train leave from", ["The early train leaves from platform 9."]),
    ("The dentist thing, what day was that?", ["The dentist appointment was on Tuesday."]),
    ("what's the wifi password at the cabin", ["The cabin wifi password is pine42lake."]),
    ("how far is the trail loop", ["The trail loop is 7 km."]),
]
SHUTS = [
    ("When's my dentist?", ["The dentist is on Thursday at 3."]),           # "my": tier 1's own ask
    ("When is the dentist?", ["Bought 3 bags of oranges."]),                # no row holds the thing
    ("How much was the roof quote?", ["The roof guy came at 9 am."]),       # no "quote" in the row
    ("how long is the film", ["The film starts at 7:15 pm."]),              # a clock time is not a number asked
    ("the step goal", ["Daily step goal is 9,500."]),                       # no ask word: ruled out (D-422)
    ("How much does a blue whale weigh?", ["The cat weighs 4 kg."]),        # a general question
    ("Where did all the time go?", ["The meeting time is 4 pm."]),          # a rhetorical self-question
    ("what is it", ["The code is 4817."]),                                  # nothing named
]


@pytest.mark.parametrize("text,said", OPENS)
def test_an_ask_with_no_my_after_a_thing_a_row_holds_opens(text, said):
    assert not r.asks(text)
    assert r.asks_thing(text, said)


@pytest.mark.parametrize("text,said", SHUTS)
def test_it_stays_shut_without_the_whole_thing_and_a_value_of_its_type(text, said):
    assert not r.asks_thing(text, said)


def test_a_wrong_value_then_goes_and_the_right_one_stays():
    said = ["The bike shed code is 5126."]
    ground = r.Ground(["what's the bike shed code", *said], derive=said)
    assert r.asks_thing("what's the bike shed code", said) and r.held("what's the bike shed code", said)
    wrong = " ".join(x.text for x in r.trim_held([Segment("It's 5162.", "x")], ground)[0])
    right = " ".join(x.text for x in r.trim_held([Segment("It's 5126.", "x")], ground)[0])
    assert "5162" not in wrong and "5126" in right


def test_the_brain_takes_it_as_a_recall_question():
    src = (Path(__file__).resolve().parents[1] / "amika_brain/brain.py").read_text()
    # fix 10: care rules read `mind_heard`, the message less a refused pet-name ask (the whole message otherwise)
    assert "recall_care.asks_thing(mind_heard, given)" in src


def test_the_third_fresh_set_counts_hold():
    # his_life_nomy54c3.json was read once to judge the frozen draft; these are its counts, not a bar tuned on it
    cases = json.loads((Path(__file__).parent / "fixtures/his_life_nomy54c3.json").read_text())["cases"]
    count = {}
    for c in cases:
        seg, g = [Segment(c["reply"], "x")], r.Ground([c["his"], *c["held"]], derive=c["held"])
        if r.asks(c["his"]) or r.asks_thing(c["his"], c["held"]):
            out = r.trim_held(seg, g)[0] if r.held(c["his"], c["held"]) else r.repair(seg, g, Segment("L", "x"))[0]
        elif r.asks_wide(c["his"]):
            out = r.cut(seg, g)[0]
        else:
            out = seg
        n = count.setdefault(c["kind"], [0, 0])
        n[0] += 1
        n[1] += " ".join(x.text for x in out) != c["reply"]
    assert count["wrong_nomy"] == [20, 11]
    assert count["right_nomy"] == [15, 0]
    assert count["general_overlap"] == [20, 1]
    assert count["ordinary_nomatch"] == [40, 0]
