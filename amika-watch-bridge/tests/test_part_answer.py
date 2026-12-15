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


def test_a_midnight_between_the_two_turns_keeps_the_day():
    """The lead's ruling 3: the day words are read by the order turn's clock (answer's day_from); her line by now."""
    order = reminders.with_part("remind me tomorrow at 7 to take my pills", "evening")
    assert order == "remind me tomorrow at 7pm to take my pills"
    got = reminders.answer(order, "2026-12-02T00:01:00-05:00", "America/New_York",
                           day_from="2026-12-01T23:59:00-05:00")
    assert got.reminder.fire_at == "2026-12-02T19:00:00-05:00"
    assert got.text == "Okay. I'll remind you at 7pm to take your pills."
    plain = reminders.answer(order, "2026-12-02T00:01:00-05:00", "America/New_York")
    assert plain.reminder.day == "2026-12-03"  # the day it must not book
    friday = reminders.answer(reminders.with_part("remind me on Friday at 7 to call Jo", "morning"),
                              "2026-12-04T00:00:20-05:00", "America/New_York", day_from="2026-12-03T23:58:30-05:00")
    assert friday.reminder.fire_at == "2026-12-04T07:00:00-05:00"


def test_day_from_changes_nothing_without_a_midnight():
    for text in ("remind me tomorrow at 7pm to call Jo", "remind me at 4pm to stretch", "remind me in 20 minutes to eat"):
        a = reminders.answer(text, "2026-12-01T13:05:40-05:00", "America/New_York")
        b = reminders.answer(text, "2026-12-01T13:05:40-05:00", "America/New_York", day_from="2026-12-01T13:05:00-05:00")
        if "minutes" in text:
            continue  # a length is read from the order turn: 40 s earlier, by design
        assert (a.text, a.reminder.fire_at) == (b.text, b.reminder.fire_at)
