"""Her own day stays hers (amika_brain/day_care.py). Replies made up, like the week set's and follow-up set's
greetings and notes (runs 47349379711, 47349391820)."""
from __future__ import annotations

from datetime import datetime

import re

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


SATURDAY_EVENING = datetime(2026, 11, 21, 18, 0)
SUNDAY_MORNING = datetime(2026, 11, 22, 10, 0)
FRIDAY_EARLY = datetime(2026, 11, 20, 7, 30)
FRIDAY_EVENING = datetime(2026, 11, 20, 18, 30)
SATURDAY_EARLY = datetime(2026, 11, 21, 7, 30)


@pytest.mark.parametrize("text, now, his, kept", [  # her-day: short forms (follow-up run 47384627380, week 47384609642)
    ("You're home. Dango?", SATURDAY_EVENING, "Hey Amika.", "You're home."),
    ("You're back. Good. Tell me about the dango.", SATURDAY_EVENING, "Hey Amika.", "You're back. Good."),  # 47449958319
    ("Hello. Sunburnt?", SUNDAY_MORNING, "Hi Amika.", "Hello."),
    ("You’re back. Sunburnt, I see.", SUNDAY_MORNING, "Morning.", "You’re back."),
    ("Good to see you. The gym, huh?", FRIDAY_EVENING, "Hey, I'm home.", "Good to see you."),
    ("The cup? It's beautiful. You should keep it.", SATURDAY_MORNING, "Morning.", "It's beautiful. You should keep it."),
    ("Morning. The grass is still damp. You’re making tea.", FRIDAY_EARLY, "", "Morning. The grass is still damp."),
    ("You’re still in bed. It’s a beautiful morning.", SATURDAY_EARLY, "", "It’s a beautiful morning."),
    ("Morning. You’re a little sunburnt.", SATURDAY_MORNING, "Morning.", "Morning."),
])
def test_her_day_in_short_forms_is_left_out(text, now, his, kept):
    assert reply(text, now, his) == (kept, True)


@pytest.mark.parametrize("text, now, his", [
    ("You're back. Good. Want some dango?", SATURDAY_EVENING, "Hey Amika."),       # an offer
    ("Tea?", FRIDAY_EARLY, "Morning."),                                              # a drink, asked: an offer
    ("Morning. Tea's ready. Want some?", FRIDAY_EARLY, "Morning."),
    ("I made dango this evening. Dango?", SATURDAY_EVENING, "Hey."),                 # made hers first
    ("Good morning. The shopping's still on the counter. Curry tonight?", datetime(2026, 11, 19, 8, 0), "Morning."),
    ("You look exhausted. Do you want me to dim the lamp?", datetime(2026, 11, 19, 21, 0), "I'm wiped. Night."),
    ("Scroll. Mostly. It's comforting.", datetime(2026, 11, 18, 23, 30), "What do you do at night when I'm asleep?"),
    ("Just scrolling. What's up?", datetime(2026, 11, 20, 23, 10), "Hey."),          # hers, not asked back
    ("You're up early.", FRIDAY_EARLY, "Morning."),                                   # nothing of her day
    ("Tell me about your day.", SATURDAY_EVENING, "Hey Amika."),                      # nothing of her day
    ("How was the interview?", SATURDAY_EVENING, "Hey Amika."),                       # his news, not hers
    ("I made dango. How was the dango?", SATURDAY_EVENING, "I ate one."),             # hers first
])
def test_offers_and_her_own_short_answers_stay(text, now, his):
    assert reply(text, now, his) == (text, False)


def test_an_offer_earlier_in_her_reply_makes_a_short_question_an_offer():
    day = day_care.day_words(SCENES, datetime(2026, 11, 16, 8, 0))
    said = [Segment("Tea's ready.", "casual_happy")]
    assert day_care.repair([Segment("Miso soup?", "casual_neutral")], day, ["Morning."], "Morning.", False, said)[1] is False
    assert day_care.repair([Segment("Miso soup?", "casual_neutral")], day, ["Morning."], "Morning.")[1] is True


def test_three_letter_words_of_her_day_count_but_not_a_stem_of_a_longer_word():
    assert {"bed"} <= day_care.day_words(SCENES, SATURDAY_EARLY) and {"tea", "coffee"} <= day_care.day_words(SCENES, FRIDAY_EARLY)  # boiling water
    assert "ear" not in day_care.day_words(SCENES, FRIDAY_EARLY)  # "early"
    assert day_care.asks_her("What do you do at night?") and not day_care.asks_her("Hey.")


def test_an_inflected_three_letter_word_of_her_day_counts():
    """Follow-up run 47436139023, seed 2: "You were running?" on a weekday evening (her run by the river)."""
    thursday_evening = datetime(2026, 11, 19, 18, 0)
    assert "run" in day_care.day_words(SCENES, thursday_evening)
    assert reply("Hey. You were running? That sounds intense.", thursday_evening, "Hey Amika.") == \
        ("Hey. That sounds intense.", True)


# ------------------------------------------------------------------------------------------------ F-general-07
# Every slot of her shipped scenes: a weekday (Wed 2 Dec 2026) and a weekend day (Sat 5 Dec) at an hour in each of
# scenes.json's eight periods. Her day there may hold "ate", "slept", "asleep" or "drink".
SLOTS = [datetime(2026, 12, day, hour) for day in (2, 5) for hour in (6, 9, 12, 15, 18, 21, 23, 2)]
CARE = ["Did you eat yet?", "Have you eaten?", "Did you sleep?", "Did you get some rest?"]


@pytest.mark.parametrize("now", SLOTS, ids=lambda d: d.strftime("%a-%H"))
@pytest.mark.parametrize("text", CARE)
def test_asking_whether_he_ate_or_slept_is_his_care_at_every_slot(text, now):
    day = day_care.day_words(SCENES, now)
    assert not day_care.given(text, day, frozenset())
    assert reply(f"Welcome home. {text}", now, "I'm back.") == (f"Welcome home. {text}", False)


@pytest.mark.parametrize("text, now", [
    ("Did you eat rice balls and miso soup?", datetime(2026, 12, 2, 12)),
    ("You ate alone at the table, didn't you?", datetime(2026, 12, 2, 12)),
    ("Did you call your mother on LINE and tell her you are eating properly?", datetime(2026, 12, 5, 21)),
    ("Did you sleep, or did you dream of Kitayama?", datetime(2026, 12, 2, 2)),
    ("Are you asleep or scrolling TikTok in bed?", datetime(2026, 12, 2, 23)),
    ("Did you sleep in, or did your body wake at the usual time?", datetime(2026, 12, 5, 6)),
    ("Did you drink that unfinished drink on the sofa?", datetime(2026, 12, 5, 12)),
    ("Did you sleep, or is the flat completely quiet?", datetime(2026, 12, 5, 2)),
])
def test_her_day_with_a_care_word_in_it_is_still_hers(text, now):
    day = day_care.day_words(SCENES, now)
    assert day_care.stems(text) & day_care._CARE  # a care word is in it
    assert (day_care.stems(text) & day) - day_care._CARE  # and another of her day's words
    assert day_care.given(text, day, frozenset())
    assert reply(f"Welcome home. {text}", now, "I'm back.") == ("Welcome home.", True)


def test_the_care_words_are_every_form_stems_gives():
    assert day_care._CARE == {"eat", "sleep", "asleep", "sleepy", "rest", "drink", "drank", "drunk"}
    for word in ("ate", "eaten", "eating", "slept", "sleeping", "rested", "drinking"):
        assert day_care.stems(word) <= day_care._CARE


def test_a_care_word_does_not_hide_another_of_her_days_words():
    curry = frozenset({"curry", "eat"})
    assert day_care.given("Did you eat the curry?", curry, frozenset())
    assert not day_care.given("Did you eat yet?", curry, frozenset())
    kettle = day_care.day_words(SCENES, MONDAY_EARLY)
    assert "tea" in kettle and day_care.given("You're making tea.", kettle, frozenset())


NIGHT = datetime(2026, 12, 3, 21, 15)    # weekday night: her dinner, bath, cup of water
EVENING = datetime(2026, 12, 3, 18, 30)  # weekday evening: the gym, the river, a glass of water


@pytest.mark.parametrize("text", ["Have you had dinner?", "Did you have dinner?", "Have you had your dinner yet?",
                                  "Did you have lunch?", "Have you eaten breakfast?"])
def test_asking_whether_he_had_a_meal_is_his_care(text):
    day = day_care.day_words(SCENES, NIGHT) | {"lunch", "breakfast"}
    assert not day_care.given(text, day, frozenset())


def test_her_meal_told_as_his_still_goes():
    day = day_care.day_words(SCENES, NIGHT)
    assert day_care.given("You had dinner and a bath, didn't you?", day, frozenset())
    assert day_care.given("How was the dinner?", day, frozenset())


@pytest.mark.parametrize("text", ["Could you sit for five minutes with some water?", "Why don't you take a bath?",
                                  "Maybe a bath would help you?", "Can you put the lamp on for a bit?",
                                  "Try a bath, would you?", "Would you open the window for some air?"])
def test_a_suggestion_of_one_thing_is_his_to_do(text):
    day = day_care.day_words(SCENES, NIGHT)
    assert len(day_care.stems(text) & day) == 1
    assert not day_care.given(text, day, frozenset())


@pytest.mark.parametrize("text", ["Could you take a bath and have dinner by the window?",
                                  "Would you sit by the window with the lamp on?",
                                  "Maybe you're still in the bath?", "Maybe you're in the bath?"])
def test_a_suggestion_of_two_things_or_about_him_is_still_her_day(text):
    day = day_care.day_words(SCENES, NIGHT)
    if len(day_care.stems(text) & day) == 1:
        assert re.search(r"\byou're\b", text)  # about him as he is now
    assert day_care.given(text, day, frozenset())


@pytest.mark.parametrize("text", ["Is your room warm enough?", "How was your dinner?", "Is your lamp too bright?",
                                  "Do you need your blanket?"])
def test_his_own_thing_after_your_in_a_real_question_is_his(text):
    assert not day_care.given(text, day_care.day_words(SCENES, NIGHT) | {"blanket"}, frozenset())


@pytest.mark.parametrize("text", ["Your room is dim now, isn't it?", "Your lamp's on, right?",
                                  "You've got the small lamp on.", "You have got your pyjamas on already."])
def test_her_thing_put_on_him_as_a_statement_or_present_state_still_goes(text):
    assert day_care.given(text, day_care.day_words(SCENES, NIGHT), frozenset())
