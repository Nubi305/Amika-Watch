"""What a question asks: its topic, the person it is about, its days, and which of two notes holds now (memory-max,
2026-12-23; memory.py `topics_asked`, `whose`, `names_of_roles`, `days_asked`, `_earlier`, `_done_since`). Made-up words,
and the store's own clock."""
from __future__ import annotations

from datetime import date, datetime

import pytest

from amika_brain import memory
from amika_brain.memory import MemoryStore, days_asked, is_anothers, names_of_roles, topics_asked, whose

MON = "2027-03-01"  # a Monday
AROUND = ("The kitchen tap drips all night.", "Corin borrowed my ladder in the autumn.", "I burnt the rice again on the new hob.",
          "The bins go out on the blue week.", "I bought a green raincoat in the sale.", "We watched the storm from the pier.",
          "My phone screen cracked on the stairs.", "The lift at the station is broken again.")


@pytest.fixture
def store(tmp_path):
    clock = {"t": datetime.fromisoformat("2027-02-22T08:00").timestamp()}
    s = MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["t"])
    s.now = clock  # type: ignore[attr-defined]
    for i, line in enumerate(AROUND):
        tell(s, "2027-02-22", line, f"{9 + i:02d}:00")
    yield s
    s.close()


def tell(store, day: str, text: str, at: str = "12:00") -> None:
    store.now["t"] = datetime.fromisoformat(f"{day}T{at}").timestamp()
    store.learn_from(text, turn_id=f"{day}-{at}")


def ask(store, day: str, question: str, at: str = "12:30", **kw) -> list[str]:
    store.now["t"] = datetime.fromisoformat(f"{day}T{at}").timestamp()
    return list(store.recall(question, 0, mark=False, **kw).facts)


def now_true(lines: list[str]) -> str:
    """What she is given as true now."""
    return "\n".join(line for line in lines if not line.startswith(("Earlier, on ", "No longer true")))


# ---------------------------------------------------------------------------------------------- by what it is about
@pytest.mark.parametrize("told, asked, holds", [
    ("I drive the night tram out of Garrow depot.", "What do I do for a living?", "Garrow"),
    ("My knee gives way on ladders, I'm petrified of them.", "What am I afraid of?", "petrified"),
    ("I sing alto with the Tidewater Chorale.", "Which choir am I in?", "Tidewater"),
    ("The spare key lives under the blue pot.", "Where did I put the spare key?", "blue pot"),
    ("I get the 14 bus to work, it's quicker than the train.", "How do I get to work?", "14 bus"),
    ("We've booked a cottage near Skerrow for the second week of June.", "Where am I going on holiday?", "Skerrow"),
    ("I'm knitting a cardigan with twelve buttons.", "What are my hobbies?", "cardigan"),
])
@pytest.mark.parametrize("day", ["2027-03-02", "2027-03-31", "2027-04-30"])
def test_what_they_said_is_found_by_its_topic_a_day_and_two_months_on(store, told, asked, holds, day):
    tell(store, MON, told)
    assert holds in now_true(ask(store, day, asked)), (asked, day)


def test_a_question_on_a_topic_nobody_spoke_of_finds_nothing_of_it():
    assert "#pet" in topics_asked("Do I have any pets?")
    assert "#job" in topics_asked("What do I do for a living?") and "#job" not in topics_asked("What do I do about the tap?")


def test_every_line_of_topics_reads():
    rows = [line for line in memory._TOPICS_FILE.read_text(encoding="utf-8").splitlines() if line.strip() and line[0] != "#"]
    assert len(memory._topics()) == len(rows) >= 45 and len({name for name, _a, _s in memory._topics()}) == len(rows)


# ---------------------------------------------------------------------------------------------- people
@pytest.mark.parametrize("told, pairs", [
    ("The plumber's called Des.", (("plumber", "des"),)),
    ("Mr Pellow finally came, my landlord that is.", (("landlord", "pellow"),)),
    ("Aunt Philippa's got a new hip.", (("aunt", "philippa"),)),
    ("Rosa is our vet.", (("vet", "rosa"),)),
    ("I'm seeing a counsellor on Friday, she's called Bettany.", (("counsellor", "bettany"),)),
    ("The plumber's coming on Monday.", ()),
])
def test_who_someone_is_is_read_from_the_words(told, pairs):
    assert names_of_roles(told) == tuple((memory.stem(a), memory.stem(b)) for a, b in pairs)


@pytest.mark.parametrize("text, is_of", [
    ("My dentist's on 14 April.", "mine"), ("Mia and I are off to Skerrow.", "mine"), ("Gave Marguerite my key.", "mine"),
    ("My sister's got a red estate.", "sister"), ("Jory's got the dentist on Friday.", "jory"), ("The bins go out on Monday.", ""),
])
def test_whose_a_note_is(text, is_of):
    assert whose(text) == is_of


def test_a_note_with_a_word_of_their_own_in_it_is_not_only_someone_elses():
    assert is_anothers("Ines turns 36 on the 19th.") and is_anothers("My sister's got a red estate.")
    assert not is_anothers("Ines and I are off to Skerrow.") and not is_anothers("The bins go out on Monday.")


def test_a_person_is_found_by_name_and_by_what_they_are_and_the_newest_word_on_them_comes_as_now(store):
    tell(store, MON, "The plumber's called Des, he's fixing the boiler.")
    tell(store, "2027-03-10", "Des hurt his back, so he's off ladders till May.")
    for asked in ("What's the latest with Des?", "What's the latest with the plumber?", "How's the plumber doing?"):
        lines = ask(store, "2027-04-20", asked)
        assert "hurt his back" in now_true(lines), (asked, lines)
        assert "fixing the boiler" not in now_true(lines) and any("Earlier, on 1 March" in line for line in lines), (asked, lines)
    assert "Des" in now_true(ask(store, "2027-04-20", "What's the plumber called?"))


def test_he_or_she_in_the_next_note_is_whom_the_one_before_named_but_not_a_day_later(store):
    tell(store, MON, "My aunt lives in Skerrow above a bakery.", "10:00")
    tell(store, MON, "She keeps bees on the roof.", "10:20")
    tell(store, "2027-03-03", "She sings in the lift, that neighbour of ours.")
    lines = "\n".join(ask(store, "2027-04-01", "What did I say about my aunt?"))
    assert "Skerrow" in lines and "bees" in lines and "sings in the lift" not in lines


def test_someone_elses_thing_is_not_given_first_as_theirs(store):
    tell(store, MON, "Jory's got the dentist on Friday 12 March at 9.")
    tell(store, "2027-03-02", "My dentist's on 24 March at 4.")
    lines = ask(store, "2027-03-03", "When's my dentist appointment?")
    text = "\n".join(lines)
    assert "24 March" in text and (("Jory" not in text) or text.index("24 March") < text.index("Jory"))
    assert "12 March" in "\n".join(ask(store, "2027-03-03", "When's Jory's dentist?"))


def test_what_has_a_name_is_theirs_and_no_one(store):
    tell(store, MON, "My car's a yellow hatchback called Doris.")
    tell(store, "2027-03-02", "Doris failed her MOT on the brakes.")
    assert "brakes" in "\n".join(ask(store, "2027-03-20", "How did my car do in its MOT?"))


def test_a_weekday_with_an_s_is_no_ones_name(store):
    assert not memory._someone("Do I swim on Sundays?")
    assert memory._someone("Do I swim with Ines?") == {memory.stem("ines")}


# ---------------------------------------------------------------------------------------------- the days it asks about
@pytest.mark.parametrize("asked, first, last", [
    ("What's on this weekend?", "2027-03-06", "2027-03-07"), ("What have I got next week?", "2027-03-08", "2027-03-14"),
    ("What's on this week?", "2027-03-03", "2027-03-07"), ("Am I busy today?", "2027-03-03", "2027-03-03"),
    ("What have I got in June?", "2027-06-01", "2027-06-30"), ("What's on next month?", "2027-04-01", "2027-04-30"),
    ("What have I got on in February?", "2028-02-01", "2028-02-29"),
])
def test_the_days_a_question_asks_about(asked, first, last):
    assert days_asked(asked, date(2027, 3, 3)) == (date.fromisoformat(first), date.fromisoformat(last))


def test_no_days_where_none_are_asked_and_december_ends_on_the_31st():
    assert days_asked("What's my sister called?", date(2027, 3, 3)) is None
    assert days_asked("The weekend was lovely.", date(2027, 3, 3)) is None
    assert days_asked("What's on this month?", date(2027, 12, 5)) == (date(2027, 12, 5), date(2027, 12, 31))
    assert days_asked("What's on this week?", date(2027, 3, 7)) == (date(2027, 3, 7), date(2027, 3, 14))  # asked on a Sunday


def test_asked_of_a_day_far_off_its_event_is_there_and_so_is_what_they_do_every_week(store):
    tell(store, MON, "The regatta's on 24 April.")
    tell(store, "2027-03-02", "Pottery's every Tuesday at seven.")
    assert "regatta" in "\n".join(ask(store, "2027-03-03", "What have I got on 24 April?"))
    assert "Pottery" in "\n".join(ask(store, "2027-03-08", "What have I got on this week?"))
    assert "Pottery" not in "\n".join(ask(store, "2027-03-10", "What have I got on today?"))


# ---------------------------------------------------------------------------------------------- what holds now
@pytest.mark.parametrize("old, new, asked, now, was", [
    ("I take my tea with two sugars.", "No sugar in my tea any more, for good.", "How do I take my tea?", "No sugar", "two sugars"),
    ("The bike lock code is 4417.", "Oh wait, the bike lock code is 7741.", "What's my bike lock code?", "7741", "4417"),
])
def test_an_older_word_beside_a_later_one_is_given_with_its_day(store, old, new, asked, now, was):
    tell(store, MON, old)
    tell(store, "2027-03-20", new)
    lines = ask(store, "2027-04-15", asked)
    assert now in now_true(lines) and was not in now_true(lines), lines


def test_two_notes_on_a_thing_that_are_both_true_stay_so(store):
    tell(store, MON, "My sister Imke plays the cello.")
    tell(store, "2027-03-12", "My brother Tarn plays the drums.")
    lines = now_true(ask(store, "2027-04-01", "What do my brother and sister play?"))
    assert "cello" in lines and "drums" in lines


def test_a_thing_said_done_takes_the_place_of_its_plan(store):
    tell(store, MON, "The dentist is on Wednesday at 3.")
    assert "Wednesday" in now_true(ask(store, "2027-03-02", "When's the dentist?"))
    tell(store, "2027-03-03", "The dentist is done.", "17:00")
    lines = ask(store, "2027-03-04", "How did the dentist go?")
    assert "done" in now_true(lines) and "Wednesday" not in now_true(lines), lines


def test_off_on_a_trip_calls_nothing_off_and_a_count_is_no_topic(store):
    tell(store, MON, "Tilly's party is on 24 April from three.")
    tell(store, "2027-03-05", "Aunt Philippa's off on a cruise, she bought three hats.")
    assert "from three" in now_true(ask(store, "2027-04-20", "When's Tilly's party?"))
    tell(store, "2027-04-21", "Tilly's party is off.")
    assert "Tilly's party is on 24 April" not in now_true(ask(store, "2027-04-22", "When's Tilly's party?"))


def test_all_she_knows_of_them_is_theirs_first(store):
    tell(store, MON, "I drive the night tram out of Garrow depot.")
    tell(store, "2027-03-02", "Jory drives a lorry for a dairy.")
    lines = "\n".join(ask(store, "2027-03-20", "What do you know about me?"))
    assert "Garrow" in lines and "lorry" not in lines


# ---------------------------------------------------------------------------------------------- each rule, by itself
def test_a_note_with_we_in_it_is_of_both_when_asked_of_the_two_of_them(store):
    tell(store, MON, "Mia's got a loud laugh and a trip horn.")
    tell(store, "2027-03-04", "We've booked the ferry to Skerrow for the trip in June.")
    assert "Skerrow" in now_true(ask(store, "2027-04-10", "Where are Mia and I going on our trip?")).split("\n")[0]


def test_the_word_for_the_slot_asked_is_not_what_is_looked_for(store):
    tell(store, MON, "I sing with the Tidewater lot on Mondays.")
    tell(store, "2027-03-04", "Friday night was the night of the big storm.")
    assert "storm" not in "\n".join(ask(store, "2027-04-10", "What night do I sing?"))


def test_when_they_are_somewhere_is_less_than_what_is_asked(store):
    tell(store, MON, "The office kettle is haunted.")
    tell(store, "2027-03-03", "I paint little boats.")
    lines = ask(store, "2027-04-10", "What do I paint when I'm not at the office?")
    assert "boats" in lines[0] and "haunted" not in lines[0], lines


def test_a_note_of_someone_else_comes_after_theirs_and_theirs_after_someone_elses_when_that_is_asked(store):
    tell(store, MON, "My violin teacher has a violin from Cremona.")
    tell(store, "2027-03-02", "I rent my violin from Penhale's.")
    assert "Penhale" in ask(store, "2027-04-10", "Where's my violin from?")[0]
    tell(store, "2027-03-03", "Ines plays the violin in Garrow.")
    assert "Garrow" in ask(store, "2027-04-10", "Where does Ines play the violin?")[0]


def test_two_questions_in_one_message_each_get_their_answer(store):
    tell(store, MON, "I work at the Garrow bakery, I work the early shift at work.")
    tell(store, "2027-03-02", "They moved badminton to Thursdays.")
    lines = now_true(ask(store, "2027-04-10", "Where do I work, and when is badminton?"))
    assert "Garrow" in lines and "Thursdays" in lines


@pytest.mark.parametrize("told", ["They moved badminton to Thursdays.", "It's got my name on it."])
def test_they_and_it_open_a_note_of_no_one(told):
    assert whose(told) in ("", "mine") and not is_anothers(told)


# Each rule by itself: with the rule off, the wrong line comes first, or the right one is missing.
SOON = (("The boiler man comes on 12 March at 9.", "13:00"), ("The choir concert is on 13 March at 7.", "14:00"))


@pytest.mark.parametrize("told, day, asked, first", [
    ([("2027-03-01", "I dance salsa at the Corn Hall."), ("2027-03-03", "The office is moving to Garrow.")],
     "2027-04-10", "Where do I dance when I am not at the office?", "Corn Hall"),
    ([("2027-03-01", "My car's a yellow hatchback called Doris."), ("2027-03-02", "Doris failed on the brakes."),
      ("2027-03-03", "My car park pass costs forty a month.")], "2027-03-20", "Did my car fail on the brakes?", "Doris failed"),
    ([("2027-03-01", "Ines plays the violin in Garrow."), ("2027-03-02", "I practise the violin and the violin hurts my chin.")],
     "2027-04-10", "Where does Ines practise the violin?", "Garrow"),
    ([("2027-03-01", "Jory's got a dentist appointment on Friday 12 March at 9."), ("2027-03-02", "My dentist's on 24 March at 4.")],
     "2027-03-03", "When's my dentist appointment?", "24 March"),
    ([("2027-03-01", "The poster for the fair is due on Wednesday."), ("2027-03-04", "The poster is finished.")],
     "2027-03-05", "When's the poster due?", "finished"),
    ([("2027-03-01", "Easter eggs give Ines a rash."), ("2027-03-04", "We've booked a cottage in Skerrow for the break.")],
     "2027-03-10", "Where are we going for the Easter break?", "Skerrow"),
])
def test_what_answers_the_question_is_the_first_line(store, told, day, asked, first):
    for when, text in told:
        tell(store, when, text)
    assert first in ask(store, day, asked)[0], ask(store, day, asked)


@pytest.mark.parametrize("told, asked, both, budget", [
    ([("2027-03-01", "She would love a record player, Noor would."), ("2027-03-02", "Noor's birthday is 3 May.")],
     "What should I get Noor for her birthday in May?", ("3 May", "record player"), 50),
    ([("2027-03-01", "I work the early shift at the Garrow bakery, the work is hard work."), ("2027-03-02", "The badminton is in Penhale now.")],
     "Where do I work the early shift, and where is the badminton?", ("Garrow", "Penhale"), 62),
    ([("2027-03-01", "The climbing wall opens at six."), ("2027-03-02", "I see Tarn at the climbing wall.")],
     "When does the climbing wall open?", ("Tarn", "opens at six"), 40),
])
def test_all_that_answers_it_goes_before_the_events_of_these_days(store, told, asked, both, budget):
    for when, text in told:
        tell(store, when, text)
    for text, at in SOON:
        tell(store, "2027-03-02", text, at)
    lines = "\n".join(ask(store, "2027-03-11", asked, budget_tokens=budget))
    assert all(b in lines for b in both), lines


def test_a_team_lead_is_the_boss_and_an_old_one_is_not(store):
    tell(store, MON, "First day done. My team lead is called Oswin.")
    tell(store, "2027-03-02", "My old boss was a shouter.")
    assert "Oswin" in ask(store, "2027-04-10", "Who's my boss now?")[0]


def test_asked_what_to_eat_on_a_day_what_they_cannot_eat_is_there_too(store):
    tell(store, MON, "I'm allergic to sesame.")
    tell(store, "2027-03-02", "We've the neighbours over on Friday.")
    assert "sesame" in "\n".join(ask(store, "2027-03-03", "What can I cook for dinner on Friday?"))


def test_asked_of_someone_never_named_our_notes_are_not_of_them(store):
    tell(store, MON, "We've booked the ferry to Skerrow.")
    ask(store, "2027-03-03", "Where are Lisbet and I off to?")  # no one she knows: no error, nothing of theirs
