"""Her own day stays hers (amika_brain/day_care.py). Replies made up, like the week set's and follow-up set's
greetings and notes (runs 47349379711, 47349391820)."""
from __future__ import annotations

from datetime import datetime

import pytest

from amika_brain import day_care
from amika_brain.persona import Persona, Segment

SCENES = Persona(user_name="Sam", city="Larkhaven").scenes
MONDAY_EARLY = datetime(2026, 11, 16, 7, 10)
SATURDAY_MORNING = datetime(2026, 11, 21, 9, 0)


def reply(text: str, now: datetime, his: str = "Morning.") -> tuple[str, bool]:
    segments, fired = day_care.repair([Segment(text, "casual_neutral")], day_care.day_words(SCENES, now), [his],
                                      day_care.greeting_for(his, now))
    return " ".join(s.text for s in segments), fired


@pytest.mark.parametrize("text, now, kept", [
    ("Good morning. The sky is lightening. You're boiling water - want me to help?", MONDAY_EARLY,
     "Good morning. The sky is lightening."),
    ("You walked around the block, didn't you?", MONDAY_EARLY, "Morning."),
    ("The flea market found you something interesting?", SATURDAY_MORNING, "Morning."),
    ("The sun is warm. Did you find something at the flea market?", SATURDAY_MORNING, "The sun is warm."),
])
def test_her_day_said_as_his_is_left_out(text, now, kept):
    assert reply(text, now) == (kept, True)


@pytest.mark.parametrize("text, now", [
    ("Morning. I walked around the block, the grass was still wet.", MONDAY_EARLY),  # hers, said as hers
    ("Did you sleep okay?", MONDAY_EARLY),                                          # nothing of her day
    ("How's your ankle feeling?", MONDAY_EARLY),
    ("Drink some water, you look pale.", MONDAY_EARLY),
    ("I found a little cup at the flea market. You'd like it.", SATURDAY_MORNING),
])
def test_her_day_said_as_hers_and_other_words_stay(text, now):
    assert reply(text, now) == (text, False)


def test_what_he_said_himself_is_his():
    assert reply("You walked around the block? Good for you.", MONDAY_EARLY,
                 "I walked around the block this morning.") == ("You walked around the block? Good for you.", False)


def test_the_words_are_her_persona_s_for_the_moment():
    assert {"boil", "water", "block"} <= day_care.day_words(SCENES, MONDAY_EARLY)
    assert "flea" in day_care.day_words(SCENES, SATURDAY_MORNING) and "flea" not in day_care.day_words(SCENES, MONDAY_EARLY)
    assert day_care.greeting_for("Hey, I'm home.", MONDAY_EARLY) == "Hey." and day_care.greeting_for("", MONDAY_EARLY) == "Morning."
