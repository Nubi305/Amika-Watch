"""Round 40: the answer to "Morning or evening?" (round 39) completes the order (reminders.with_part), read whole in a
closed grammar. The tune set (made up, Fixtures/hands_part_tune.json) is the one HandsRound40Tests.swift reads; it is
never the reported set (D-450)."""
import json
from pathlib import Path

import pytest

from bridge import reminders

SET = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                  / "hands_part_tune.json").read_text(encoding="utf-8"))
NOW, ZONE = SET["now"], SET["zone"]


def _booked(text):
    got = reminders.answer(text, NOW, ZONE) or reminders.ask_back(text, NOW, ZONE)
    if got is None:
        return None
    if got.reminder is not None:
        return f"{got.reminder.day} {got.reminder.at}"
    if got.ask_back is not None:
        return f"{got.ask_back.day} {got.ask_back.at}"
    return None


def test_every_first_turn_asks():
    for row in SET["answers"]:
        got = reminders.answer(row["first"], NOW, ZONE) or reminders.ask_back(row["first"], NOW, ZONE)
        assert got is not None and got.text == reminders.MORNING_OR_EVENING, row["first"]


@pytest.mark.parametrize("row", SET["answers"], ids=lambda r: f'{r["first"]} / {r["answer"]}')
def test_an_answer_books_the_right_wall_time(row):
    order = reminders.with_part(row["first"], row["answer"])
    assert order is not None
    assert _booked(order) == row["want"]


@pytest.mark.parametrize("row", SET["look_alikes"], ids=lambda r: f'{r["first"]} / {r["answer"]}')
def test_a_look_alike_completes_nothing(row):
    assert reminders.with_part(row["first"], row["answer"]) is None


@pytest.mark.parametrize("said", ["8pm", "8 pm", "7:30pm", "evening, 8", "7pm and 8pm", "am or pm", "the 7pm one", ""])
def test_another_clock_or_both_parts_completes_nothing(said):
    assert reminders.with_part("remind me on Saturday at 7 to feed the cat", said) is None


def test_no_bare_six_or_seven_completes_nothing():
    assert reminders.with_part("remind me tomorrow at 9 to stretch", "pm") is None
    assert reminders.with_part("remind me tomorrow at 7pm to stretch", "am") is None
