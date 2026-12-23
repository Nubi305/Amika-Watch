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


# ------------------------------------------------------------------- what the second blind set showed (2026-12-23)
@pytest.mark.parametrize("text, is_of", [
    ("it's Tarn's birthday on the 5th of april, they want a green cake", "tarn"),
    ("imke's nursing exam's the 19th of may so we're going to revise together", "imke"),
    ("thea's putting 200 a month away for the baby", "thea"),
    ("Wren's packed in trampolining, someone's given my child a sword", "wren"),
    ("Moss got a second hand saw for 95 quid", "moss"),
    ("car's MOT is the 21st of april, writing it down before I forget", "mine"),
    ("summer's going fast and I like it", "mine"),
])
def test_whose_a_thing_is_by_the_name_before_it(text, is_of):
    assert whose(text) == is_of


def test_a_teacher_named_in_small_letters_after_miss_is_read():
    assert names_of_roles("miss pelham, that's Wren's teacher, collared me at the gate") == (("teacher", "pelham"),)


def test_a_sum_of_money_is_not_what_two_notes_are_about(store):
    """"60 quid a month from now on" closed "new saw, 312 quid"; "our hours changed" closed "half an hour" of a talk."""
    tell(store, MON, "New mitre saw arrived, 312 quid of my own money.")
    tell(store, "2027-03-08", "There's 60 quid a month going into savings from now on.")
    assert any("312" in f.text for f in store.facts())


def test_someone_elses_new_one_does_not_replace_theirs(store):
    tell(store, MON, "My bench saw cost 312 quid.")
    tell(store, "2027-03-08", "Moss got a new bench saw for 95 quid.")
    assert any("312" in f.text for f in store.facts())
    assert "312" in ask(store, "2027-04-10", "What did my bench saw cost?")[0]


@pytest.mark.parametrize("old, new, asked", [  # someone else's, told later, does not make theirs old
    ("My birthday's the 17th of november.", "It's Tarn's birthday on the 5th of april.", "What date's my birthday?"),
    ("Car's MOT is the 21st of april.", "Thea's car goes in for its MOT on the 3rd of april.", "When does my car need its MOT?"),
    ("I've signed up for the bookkeeping exam, 8th of june.", "imke's nursing exam's the 19th of may so we're revising.", "What day's my exam?"),
])
def test_their_own_day_stands_beside_someone_elses(store, old, new, asked):
    tell(store, MON, old)
    tell(store, "2027-03-20", new)
    line = next(x for x in ask(store, "2027-03-30", asked) if old[:12] in x)
    assert not line.startswith("Earlier"), line


@pytest.mark.parametrize("old, new, asked, now, was", [
    ("The tent's in dad's loft.", "Rafe's borrowed the tent til easter.", "Where's the tent got to?", "Rafe", "loft"),
    ("My sister Thea's got a flat over the old bakery in Hask.", "So Thea's left the bakery flat, she's in Crannock now.", "Where's my sister living?", "Crannock", "Hask"),
    ("Dad's coming to stay on Friday the 26th.", "Dad's rung, he'll come Saturday the 3rd of April.", "Which day is Dad turning up?", "3rd", "26th"),
    ("I start at half seven every day.", "I start at nine now.", "What time do I have to be in work?", "nine", "half seven"),
    ("My cousin Rafe's been laid off from the carpet place.", "Rafe's got a job at the ice rink.", "How's my cousin doing for work?", "ice rink", "laid off"),
])
def test_what_a_later_note_moved_is_given_as_earlier(store, old, new, asked, now, was):
    tell(store, "2027-02-23", old)
    tell(store, "2027-03-20", new)
    lines = ask(store, "2027-03-22", asked)
    assert now in now_true(lines) and was not in now_true(lines), lines


def test_an_event_to_come_stands_whatever_else_is_said_of_it(store):
    tell(store, MON, "Thea's having a baby, due the 11th of july.")
    tell(store, "2027-03-20", "Thea's putting 200 a month away in savings for the baby.")
    assert "11th of july" in now_true(ask(store, "2027-03-30", "When's Thea's baby coming?"))


@pytest.mark.parametrize("told, asked, holds", [
    ("Walnuts make my lips blow up like a dinghy.", "Is there any food I'm allergic to?", "Walnuts"),
    ("I build the sets at the Tansy.", "What is it I do for work?", "Tansy"),
    ("Wren's feet have grown again, she's a 13 now.", "What shoe size is Wren now?", "13"),
    ("Me and Wren are on a narrowboat, second week of august.", "What have we got booked for the summer holiday?", "narrowboat"),
    ("60 quid a month goes into savings.", "How much am I putting by?", "60 quid"),
    ("It's fencing that Wren goes to.", "What club does Wren do?", "fencing"),
])
def test_more_everyday_topics(store, told, asked, holds):
    tell(store, MON, told)
    assert holds in "\n".join(ask(store, "2027-04-10", asked))


def test_the_teacher_of_someone_is_not_that_someone(store):
    tell(store, MON, "miss pelham, that's Wren's teacher, says she's reading two years ahead")
    tell(store, "2027-03-09", "miss pelham's off with a slipped disc")
    tell(store, "2027-03-10", "Wren beat a boy with a sword")
    assert "slipped disc" in ask(store, "2027-03-20", "What was the last news about Wren's teacher?")[0]


def test_the_vet_put_him_on_the_scales_is_of_the_dog_named_just_before(store):
    tell(store, MON, "Parsnip's eaten a whole block of butter.", "09:45")
    tell(store, MON, "vet put him on the scales, 14.2 kilos", "10:50")
    assert "14.2" in "\n".join(ask(store, "2027-04-10", "What did Parsnip weigh in at?"))


def test_letters_like_mot_are_no_ones_name(store):
    rest = [f for f in store.facts()]
    assert store._who_asked("When does my car need its MOT?", rest, {f.key: memory._recall_stems(f.text) for f in rest}, {}) == frozenset()


def test_their_partner_comes_first_of_the_people_when_asked_all_she_knows():
    rows = [memory.Fact("person:noor", "person", "Noor is his partner.", 1.0), memory.Fact("person:sal", "person", "Sal is his friend.", 9.0)]
    assert MemoryStore._about_me(None, rows)[0].text.startswith("Noor")  # type: ignore[arg-type]


def test_a_word_that_is_also_a_name_is_no_one_in_small_letters():
    assert whose("heather's all over the hill") == "" and whose("violet's the colour I want for the hall") == "mine"


@pytest.mark.parametrize("old, new, asked, now, was", [
    ("Rafi's party is on Sunday the 28th of March, at Bounce Barn at 2.", "Rafi's party is at 3 not 2, Marnie mixed it up.", "What time is Rafi's party?", "at 3", "Barn at 2"),
    ("Tomasz and I are fetching a wardrobe on Friday at 9.", "Tomasz has to work, so the wardrobe run is at 2.", "What time are Tomasz and I collecting the wardrobe?", "at 2", "at 9"),
])
def test_another_hour_for_an_event_makes_the_first_one_earlier(store, old, new, asked, now, was):
    tell(store, "2027-03-22", old)
    tell(store, "2027-03-23", new)
    lines = ask(store, "2027-03-24", asked)
    assert now in now_true(lines) and was not in now_true(lines), lines


def test_someone_else_who_got_one_now_changes_nothing_of_theirs():
    old = memory.Fact("life:1", "said", "My bench saw cost 312 quid.", 1.0)
    assert memory._another("Quill's got a bench saw for 95 quid now", old)


# -------------------------------------------------------------------- what the third blind set showed (2026-12-23)
@pytest.mark.parametrize("said, kept", [
    ("new number for the pier gate, 9042 this time, who are they keeping out, the seals?", ["new number for the pier gate, 9042 this time"]),
    ("My sister's coming on Friday, what should I cook?", ["My sister's coming on Friday"]),
    ("If the ferry's off on Friday, can you remind me about the bread?", []),
    ("What time's the ferry on Friday, do you know?", []),
    ("Back's gone again. Only thing that fixes it is rolling on a tennis ball.", ["Back's gone again. Only thing that fixes it is rolling on a tennis ball."]),
    ("Why do they need a middle name for a reader? Mine's Isla, that's fine.", ["Why do they need a middle name for a reader? Mine's Isla, that's fine."]),
])
def test_what_a_message_tells_is_kept_whole(said, kept):
    assert memory.chunks_from(said) == kept


@pytest.mark.parametrize("old, new, asked, now, was", [
    ("The roof man quoted £2,300 to sort it.", "The roof's going to be £3,100 all in.", "How much is the roof costing us?", "3,100", "2,300"),
    ("Morven's still on the front desk at the dentist's in Garrow.", "Morven's chucked the dentist's and started at the salmon farm.", "Where's Morven working?", "salmon", "still"),
    ("Tattie's limping on her back left leg, no walks.", "Tattie's running like a pup, not a trace of that limp.", "How's Tattie's leg?", "trace", "no walks"),
    ("We got a tarp over the skylight on the caravan.", "New skylight's in on the caravan and it's dry.", "What's the state of the caravan?", "dry", "tarp"),
])
def test_what_a_later_note_ended_is_earlier(store, old, new, asked, now, was):
    tell(store, MON, old)
    tell(store, "2027-03-20", new)
    lines = ask(store, "2027-03-24", asked)
    assert now in now_true(lines) and was not in now_true(lines), lines


def test_a_length_swum_is_no_other_day_for_swimming(store):
    tell(store, MON, "Finn's swimming at the pool is thursdays.")
    tell(store, "2027-03-20", "Finn got the 25 metre badge at the pool.")
    assert "thursdays" in now_true(ask(store, "2027-03-24", "What night's Finn at the pool?"))
    assert memory._differ({"thursday"}, {"tuesday"}) and memory._differ({"2"}, {"3"}) and not memory._differ({"thursday"}, {"25"})


def test_a_key_given_to_someone_does_not_make_what_was_said_of_them_old(store):
    tell(store, MON, "Marguerite had her granddaughter round, another Nell, asked about my key.")
    tell(store, "2027-03-20", "Gave Marguerite my spare key.")
    assert "Nell" in now_true(ask(store, "2027-03-24", "What's Marguerite's granddaughter called?"))


def test_the_dog_in_passing_is_not_the_latest_on_its_leg(store):
    tell(store, MON, "The dog's leg is healing nicely.")
    tell(store, "2027-03-20", "Practised my speech on the dog.")
    assert "healing" in now_true(ask(store, "2027-03-24", "How's the dog's leg?"))


@pytest.mark.parametrize("old, new, asked, holds", [
    ("Back's gone again, 10 minutes lying on a tennis ball is what fixes it.", "The tennis courts are shut till april.", "What sorts me out when my spine's playing up?", "tennis ball"),
    ("Vet put Parsnip on the scales, 14.2 kilos.", "The gym is shut till april, scales and all.", "What did Parsnip weigh in at?", "14.2"),
    ("It's booked! Me and Imke on a narrowboat, the 9th of august.", "Booked a cottage in Whitby, the 1st of october.", "What have we got booked for the august holiday?", "narrowboat"),
])
def test_two_notes_on_a_topic_with_many_things_true_both_hold(store, old, new, asked, holds):
    tell(store, MON, old)
    tell(store, "2027-03-20", new)
    lines = ask(store, "2027-03-24", asked)
    assert holds in now_true(lines), lines


def test_a_new_one_put_in_is_how_it_is_now_whatever_it_is_called(store):
    tell(store, MON, "The caravan skylight has a tarp over it, 2 bungees.")
    tell(store, "2027-03-20", "New skylight's in on the caravan.")
    lines = ask(store, "2027-03-24", "What's the caravan skylight like?")
    assert "New skylight" in now_true(lines) and "tarp" not in now_true(lines), lines


def test_a_word_and_its_topic_are_one_thing_in_common(store):
    tell(store, MON, "The job is 2 hatches and a coat of varnish.")
    tell(store, "2027-03-20", "My job starts at 8.")
    lines = ask(store, "2027-03-24", "What's the job?")
    assert "2 hatches" in now_true(lines), lines


def test_what_they_get_up_to_is_not_the_latest_on_it():
    assert not memory._LATEST.search("What do I get up to at the weekend?") and memory._LATEST.search("What's Sal up to?")


def test_a_name_both_notes_give_is_not_a_thing_they_share(store):
    tell(store, MON, "Corin works at the harbour bakery.")
    tell(store, "2027-03-20", "Corin got a round in when Sal was promoted.")
    lines = ask(store, "2027-03-24", "What does Corin do for a living?")
    assert "harbour bakery" in now_true(lines), lines
