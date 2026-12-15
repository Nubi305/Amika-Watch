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


CAT = "remind me on Saturday at 7 to feed the cat"


@pytest.mark.parametrize("said", ["8", "eight", "evening, 8", "7pm and 8pm", "am or pm", "the 7pm one", "",
                                  "Evening. 7am.", "morning, 7pm", "19pm", "8:30"])
def test_a_bare_other_number_or_both_parts_completes_nothing(said):
    assert reminders.with_part(CAT, said) is None


# The lead's classes on the stranger set (the rows here are made up, a tune set only: D-450).
@pytest.mark.parametrize("said,want", [
    # B: a full clock with am/pm books that clock on the pending day.
    ("8pm", "at 8pm"), ("8 pm", "at 8pm"), ("7:30pm", "at 7:30pm"), ("quarter past 7 in the evening", "at 7:15pm"),
    ("half past six in the morning", "at 6:30am"), ("twenty to eight pm", "at 7:40pm"), ("6 45 pm", "at 6:45pm"),
    ("eight in the evening", "at 8pm"), ("make it 9am", "at 9am"),
    # A: a part word and a closed reason clause.
    ("evening, once I'm off work", "at 7pm"), ("morning please, before I leave", "at 7am"),
    ("evening, after work", "at 7pm"), ("the morning, because I'm out later", "at 7am"),
    # C: a typo of a part word.
    ("evning", "at 7pm"), ("mornig", "at 7am"), ("eveninng", "at 7pm"), ("afternon", "at 7pm"),
    # D: an apology or an abbreviated please.
    ("sorry, evening", "at 7pm"), ("evening pls", "at 7pm"), ("oops, morning", "at 7am"), ("evening thx", "at 7pm"),
    # E: the part, a full stop, the clock.
    ("Evening. 7pm.", "at 7pm"), ("Morning. 7am", "at 7am"), ("evening. 7", "at 7pm"),
])
def test_the_leads_classes_book(said, want):
    assert reminders.with_part(CAT, said) == f"remind me on Saturday {want} to feed the cat"


@pytest.mark.parametrize("said", [
    "evening, but not tomorrow", "evening, once I've cancelled the other one", "evening, when I get home at 6",
    "evening, before tomorrow", "evening, so actually never mind", "evening, when I want to die",
    "evening, because I don't care", "evening, once morning comes", "evening, and also call mum",
    "light", "eight", "nightt",
])
def test_a_clause_that_carries_more_or_a_near_word_completes_nothing(said):
    assert reminders.with_part(CAT, said) is None


@pytest.mark.parametrize("said", ["evening, but not tomorrow", "8", "um 7", "evening, when I get home at 6",
                                  "at 9 maybe", "not the morning", "7:30", "no, evening I said, the other one"])
def test_a_turn_with_a_part_or_a_clock_that_does_not_parse_is_asked_again(said):
    assert reminders.with_part(CAT, said) is None
    assert reminders.part_asks_again(said)


@pytest.mark.parametrize("said", ["what's the weather like?", "never mind", "thanks", "I have 2 kids", "ok",
                                  "cancel that", "remind me to call mum", "I want to die", "how was your morning?",
                                  "is it evening there yet", "I feel like nothing matters at night anymore",
                                  "honestly I could not sleep at all last night and it was awful"])
def test_a_look_alike_with_no_part_or_clock_is_not_asked_again(said):
    assert not reminders.part_asks_again(said)


def test_the_backstop_is_never_asked_again():
    assert not reminders.part_asks_again("evening, when I want to die")
    assert not reminders.part_asks_again("I want to kill myself tonight")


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


# The lead's rulings on the second stranger set (rows made up: D-450).
@pytest.mark.parametrize("said,want", [
    ("move it to 8pm", "at 8pm"), ("make it 7:30pm", "at 7:30pm"), ("8pm instead", "at 8pm"), ("actually 8 pm", "at 8pm"),
    ("7.30pm", "at 7:30pm"), ("8pm sharp", "at 8pm"), ("7pm on the dot", "at 7pm"), ("change it to 8 am exactly", "at 8am"),
    ("switch it to 6:45pm", "at 6:45pm"), ("let's do 9am", "at 9am"), ("no, evening", "at 7pm"),
    ("evening, once I am off work and have picked up the kids from school", "at 7pm"),
])
def test_a_move_to_another_clock_and_a_long_reason_book(said, want):
    assert reminders.with_part(CAT, said) == f"remind me on Saturday {want} to feed the cat"


@pytest.mark.parametrize("said", ["actually evening", "evening instead", "move it to 8", "8 instead", "move it to evening",
                                  "evening, once I am off work and have picked up the kids from the school after the long practice",
                                  "evening, once I am off work, picked up the kids and not tomorrow"])
def test_the_correction_words_are_for_a_full_clock_only(said):
    assert reminders.with_part(CAT, said) is None


@pytest.mark.parametrize("said", ["never mind", "nevermind", "cancel", "cancel that", "forget it", "scratch that",
                                  "don't bother", "don't remind me", "evening, actually cancel it", "never mind, evening",
                                  "Never mind 8pm", "dont remind me"])
def test_a_cancel_phrase_is_honoured_not_asked_again(said):
    assert reminders.part_cancels(said)
    assert not reminders.part_asks_again(said)


def test_no_is_not_a_cancel():
    assert not reminders.part_cancels("no, evening") and not reminders.part_cancels("no")


def test_a_turn_opening_with_a_part_or_clock_is_answer_shaped_at_any_length():
    long_ = "evening, once I am off work and have picked up the kids from the school after the long practice"
    assert reminders.with_part(CAT, long_) is None and reminders.part_asks_again(long_)
    assert reminders.part_asks_again("8 or maybe 9 depending on how long the meeting runs today")
    assert not reminders.part_asks_again("honestly I could not sleep at all last night and it was awful")
