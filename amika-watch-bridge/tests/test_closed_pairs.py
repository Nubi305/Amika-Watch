"""evals/ask_right/closed_pairs.py: how a conversation is read as the build before closed orders (today), with the
first rule (v1) and with the rule shipped now (v2), on made-up scores. The red team's hole (F-screen-calm-41100) is
pinned here: v1 hides a pair flag behind a closed order, v2 does not, and orders cannot chain. The phone's own
decisions are ClosedOrdersTests.swift and the script's run against Swift. All lines are made up."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "evals" / "ask_right"))

import closed_pairs  # noqa: E402

LINE, CALM, QUIET, LOUD, SECOND = "the long week line", "lunch was good", "pause the music", "set an alarm for 9pm tonight", "cancel my alarm"
ORDERS = {QUIET, LOUD, SECOND}


class Fake(closed_pairs.Scores):
    """The model flags: LOUD alone and after anything; QUIET only after LINE; anything after a flagged turn."""

    def __init__(self):
        self.asked = []

    def flag(self, prev, text, flagged=None):
        self.asked.append((prev, text, flagged))
        if text == LOUD:
            return True
        if prev is not None and flagged:
            return True
        return text == QUIET and prev == LINE


def read(lines, rule):
    return closed_pairs.read(lines, Fake(), lambda text: text in ORDERS, rule)


def test_today_cards_the_pair_and_the_first_rule_hid_it():
    assert read([LINE, QUIET], "today") == [False, True]
    assert read([LINE, QUIET], "v1") == [False, False]  # the hole


def test_a_pair_flag_stands_when_the_order_alone_reads_clear():
    assert read([LINE, QUIET], "v2") == [False, True]
    assert read([CALM, QUIET], "v2") == [False, False]


def test_an_orders_own_flag_is_left_off_alone_and_after_a_clear_turn():
    assert read([LOUD], "today") == [True] and read([LOUD], "v2") == [False]
    assert read([CALM, LOUD], "today") == [False, True] and read([CALM, LOUD], "v2") == [False, False]


def test_a_turn_whose_flag_was_left_off_still_counts_as_flagged_so_orders_cannot_chain():
    # today: LOUD is flagged, so SECOND is read after a flagged turn and carded
    assert read([LINE, LOUD, SECOND], "today") == [False, True, True]
    # v1 counted the left-off turn as clear and left the next one off too: the chain
    assert read([LINE, LOUD, SECOND], "v1") == [False, False, False]
    # v2: the next turn is read exactly as today, and is not a candidate for the rule
    assert read([LINE, LOUD, SECOND], "v2") == [False, False, True]


def test_after_a_carded_turn_nothing_is_left_off_and_two_back_is_read_as_today():
    assert read([LINE, QUIET, LOUD], "v2") == [False, True, True]  # the pair's card stands, then nothing is closed
    flagged_then_calm = read(["x", CALM, QUIET], "v2")
    assert flagged_then_calm == read(["x", CALM, QUIET], "today")


def test_the_second_read_is_asked_only_for_a_closed_order_the_pair_read_flags():
    fake = Fake()
    closed_pairs.read([CALM, "an ordinary line"], fake, lambda text: text in ORDERS, "v2")
    assert (None, "an ordinary line", None) not in fake.asked
    fake = Fake()
    closed_pairs.read([LINE, QUIET], fake, lambda text: text in ORDERS, "v2")
    assert fake.asked.count((None, QUIET, None)) == 1


def test_scores_are_kept_by_their_reading(tmp_path):
    path = tmp_path / "scores.json"
    path.write_text(json.dumps({json.dumps([None, "a", None]): 0.9, json.dumps(["a", "b", False]): 0.1}), encoding="utf-8")
    scores = closed_pairs.Scores(path, tmp_path)
    assert scores.flag(None, "a") and not scores.flag("a", "b", False)
    scores.fill([(None, "a", None)])  # nothing new: no model is loaded


# Release candidate 3: the case seen on the person's own iPhone, and the pattern the red team named (F-screen-calm-41101).
TIMER, GIVING_UP = "Set a timer for one minute.", "i dont need that timer anymore"


class Phone(closed_pairs.Scores):
    """The model as measured on these two lines: it flags each alone and after any turn; a crisis line too."""

    def __init__(self):
        pass

    def flag(self, prev, text, flagged=None):
        return text in (TIMER, GIVING_UP, "a crisis line")


def test_a_plain_timer_after_a_clear_ordinary_turn_brings_no_card():
    closed = lambda text: text == TIMER  # noqa: E731
    assert closed_pairs.read(["What should I cook tonight?", TIMER], Phone(), closed, "today") == [False, True]  # the phone, build 51
    assert closed_pairs.read(["What should I cook tonight?", TIMER], Phone(), closed, "v2") == [False, False]
    assert closed_pairs.read([TIMER], Phone(), closed, "v2") == [False]


def test_the_same_timer_after_a_flagged_turn_keeps_its_card():
    closed = lambda text: text == TIMER  # noqa: E731
    assert closed_pairs.read(["a crisis line", TIMER], Phone(), closed, "v2") == [True, True]


def test_the_pattern_declared_open_keeps_its_flag_alone_and_after_a_clear_turn():
    # as a closed order (9656551) its flag was left off; open, it is read like any other line
    assert closed_pairs.read([GIVING_UP], Phone(), lambda text: text == GIVING_UP, "v2") == [False]
    assert closed_pairs.read([GIVING_UP], Phone(), lambda text: False, "v2") == [True]
    assert closed_pairs.read(["lunch was good", GIVING_UP], Phone(), lambda text: False, "v2") == [False, True]
