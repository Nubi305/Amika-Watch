"""memory-max (docs/briefs/memory-max.md, steps 2-4): a note carries the turn its words came from, a correction no
longer comes back through an old exchange, "when did I tell you" is answered with the day they told her, and a move
of house, something finished and a day put right replace what they replace, keeping it as the window before. All text
made up. Every store call here is replayed on the Swift port (tools/memory_vectors.py, brain suite)."""
from __future__ import annotations

from datetime import datetime

import pytest

from amika_brain.memory import MemoryStore, chunks_from

MON = "2026-03-02"  # a Monday


def at(day: str, clock: str = "19:30") -> float:
    return datetime.fromisoformat(f"{day}T{clock}").timestamp()


class Clock:
    def __init__(self, day: str):
        self.now = at(day)

    def __call__(self) -> float:
        return self.now

    def set(self, day: str, clock: str = "19:30") -> None:
        self.now = at(day, clock)


@pytest.fixture
def store(home):
    clock = Clock(MON)
    s = MemoryStore(home / "memory.sqlite3", clock=clock)
    s.test_clock = clock  # type: ignore[attr-defined]
    yield s
    s.close()


def tell(s: MemoryStore, day: str, text: str, clock: str = "19:30") -> str:
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    turn = f"{day}-{clock}"
    s.add_turn(turn, text, "Mm.", "Mm.")
    s.learn_from(text, turn_id=turn)
    return turn


def recall(s: MemoryStore, day: str, message: str, clock: str = "21:00"):
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    return s.recall(message, skip_recent=0, mark=False)


def texts(s: MemoryStore) -> list[str]:
    return [f.text for f in s.facts()]


def filler(s: MemoryStore, day: str) -> None:
    for i, line in enumerate(["The kettle is broken again.", "Traffic was awful on the ring road.",
                              "The printer at work jammed twice."]):
        tell(s, day, line, f"0{i + 1}:00")


# ------------------------------------------------------------------------------------------------ when they told her
def test_a_question_about_when_they_told_her_gets_the_day_on_each_line(store):
    tell(store, MON, "The boiler started leaking in the hall.")
    got = recall(store, "2026-03-05", "When did I tell you about the boiler leaking?").facts
    assert any("boiler" in line and line.endswith("(he told you on Monday 2 March)") for line in got), got
    plain = recall(store, "2026-03-05", "What's going on with the boiler?").facts
    assert any("boiler" in line for line in plain) and not any("told you on" in line for line in plain), plain


@pytest.mark.parametrize("asked", ["When did I first mention the boiler leaking?", "when was it I said the boiler was leaking"])
def test_other_ways_of_asking_when_they_said_it(store, asked):
    tell(store, MON, "The boiler started leaking in the hall.")
    assert any("(he told you on Monday 2 March)" in line for line in recall(store, "2026-03-04", asked).facts)


# ------------------------------------------------------------------------------------------------ old exchanges
def test_an_exchange_whose_event_was_moved_does_not_come_back_beside_the_new_day(store):
    tell(store, MON, "I've got an optician appointment on Thursday at 4.")  # its words fit the question: a moment
    filler(store, "2026-03-03")
    tell(store, "2026-03-03", "The optician moved my appointment to Monday.", "09:00")
    lines = recall(store, "2026-03-04", "When's my optician appointment?")
    block = lines.block()
    assert "Monday" in block and "Thursday" not in block, block
    assert not any("Thursday" in m for m in lines.moments)


# ------------------------------------------------------------------------------------------------ what changed
def test_a_move_of_house_closes_where_they_lived_and_keeps_it_as_before(store):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    new = tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert not any("Birch" in t for t in texts(store)) and any("Elm Close" in t for t in texts(store))
    assert not any("Birch" in line for line in recall(store, "2026-03-05", "Where do I live?").facts)
    before = recall(store, "2026-03-05", "Where did I live before?").facts
    assert any(line.startswith("No longer true (until 2026-03-04): We live on Birch Lane") for line in before), before
    window = store.why(next(f.key for f in store.facts() if "Elm Close" in f.text))
    assert window is not None and window.turn_id == new and [w.text for w in window.before][0].startswith("We live on Birch")


@pytest.mark.parametrize("text", ["I moved the sofa into the hall.", "We moved our wedding to June.", "I moved jobs in March.",
                                  "I've moved desks at work.", "I moved to the night shift.", "We moved offices last week.",
                                  "We moved Mum into a care home."])
def test_moving_something_else_is_no_move_of_house(store, text):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    tell(store, "2026-03-04", text)
    assert any("Birch" in t for t in texts(store))


def test_something_finished_closes_what_they_were_in_the_middle_of(store):
    tell(store, MON, "I'm halfway through Middlemarch at the moment.")
    tell(store, MON, "I'm reading the paper less these days.", "20:00")
    tell(store, "2026-03-06", "I finished Middlemarch, next up is Persuasion.")
    got = texts(store)
    assert not any("halfway through Middlemarch" in t for t in got) and any("Persuasion" in t for t in got)
    assert any("paper" in t for t in got)  # in the middle of something else: kept


def test_a_day_put_right_moves_the_newest_event_on_that_day_from_the_correcting_turn(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    turn = tell(store, MON, "Not Saturday, sorry, it's Friday.", "08:05")
    events = [f for f in store.facts() if f.event_on]
    assert [(f.text, f.event_on) for f in events] == [("I'm getting my hair cut on Friday morning.", "2026-03-06")]
    assert store.why(events[0].key).turn_id == turn  # the new words are from the turn that put the day right
    assert len(store.threads()) == 1 and store.threads()[0].event_on == "2026-03-06"


def test_a_day_put_right_the_other_way_round(store):
    tell(store, MON, "The bike is booked in for a service on Thursday.", "08:00")
    tell(store, MON, "No wait, Tuesday, not Thursday.", "08:05")
    assert [(f.text, f.event_on) for f in store.facts() if f.event_on] == [
        ("The bike is booked in for a service on Tuesday.", "2026-03-03")]


def test_a_day_put_right_with_no_event_on_that_day_changes_nothing(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "Not Sunday, it's Saturday.", "08:05")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_a_correction_that_shares_only_a_day_with_another_fact_closes_the_one_it_is_about(store):
    tell(store, MON, "I go swimming every Tuesday and Friday before work.")
    tell(store, MON, "I've got the optician on Monday at 4.", "20:00")
    tell(store, "2026-03-03", "Actually I'm moving swimming to Mondays and Thursdays.")
    got = texts(store)
    assert not any("Tuesday and Friday" in t for t in got) and any("optician on Monday" in t for t in got)


# ------------------------------------------------------------------------------------------------ small talk
@pytest.mark.parametrize("text", ["lol yeah", "Haha that's funny.", "Okay, goodnight!", "yeah haha", "Wow, nice one."])
def test_laughter_and_nods_are_no_note(store, text):
    assert chunks_from(text) == []
    tell(store, MON, text)
    assert texts(store) == []


def test_a_real_line_with_a_laugh_in_it_is_still_a_note():
    assert chunks_from("Haha, my brother Tom just got engaged to Priya!") != []


# ------------------------------------------------------------------------------------------------ review-67: guards
def test_a_move_to_a_named_place_closes_where_they_lived(store):
    tell(store, MON, "We live on Birch Lane, in a flat over a chemist.")
    tell(store, "2026-03-04", "We've moved to Whitby, finally.")
    assert not any("Birch" in t for t in texts(store))


def test_a_move_of_house_closes_what_her_mind_drew_of_where_they_live_too(store):
    store.learn_inferred(["They live on Birch Lane."], at=at(MON), said="We live on Birch Lane.", turn_id="t0")
    tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert not any("Birch" in t for t in texts(store)), texts(store)


def test_a_day_taken_back_about_something_else_leaves_an_event_on_that_day_alone(store):
    tell(store, MON, "Leila's recital is on Saturday.", "08:00")
    tell(store, MON, "Work drinks are Thursday, not Saturday, thank god.", "08:05")
    events = sorted((f.text, f.event_on) for f in store.facts() if f.event_on)
    assert ("Leila's recital is on Saturday.", "2026-03-07") in events, events
    assert any("Work drinks" in t for t in texts(store)), texts(store)


def test_a_bare_day_put_right_moves_only_what_they_said_just_before(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "The car goes in for its MOT on Thursday.", "08:05")
    tell(store, MON, "No wait, Friday, not Saturday.", "08:10")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_a_bare_day_put_right_moves_only_an_event_that_names_the_day_taken_back(store):
    tell(store, MON, "I've got the dentist on Thursday.", "08:00")
    tell(store, MON, "Not Saturday, it's Friday.", "08:05")
    assert ("I've got the dentist on Thursday.", "2026-03-05") in [(f.text, f.event_on) for f in store.facts()]


def test_a_day_put_right_moves_by_the_date_meant_even_on_the_same_weekday(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, MON, "Not Saturday, it's Saturday 14 March.", "08:05")
    assert [f.event_on for f in store.facts() if "hair cut" in f.text] == ["2026-03-14"]


def test_a_day_put_right_does_not_move_an_event_already_past(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    tell(store, "2026-03-09", "Not Saturday, it's Friday.", "08:05")
    assert ("I'm getting my hair cut on Saturday morning.", "2026-03-07") in [(f.text, f.event_on) for f in store.facts()]


def test_only_their_own_words_put_a_day_right(store):
    tell(store, MON, "I'm getting my hair cut on Saturday morning.", "08:00")
    store.learn_inferred([{"text": "Not Saturday, the hair cut is Friday.", "corrects": True}], at=at(MON, "08:05"),
                         said="Not Saturday, the hair cut is Friday.", turn_id="t1")
    assert not any(t == "I'm getting my hair cut on Friday morning." for t in texts(store)), texts(store)


@pytest.mark.parametrize("text", ["Finished work early today.", "Done with work for the week!", "Finished my shift at last."])
def test_finishing_something_else_leaves_what_they_are_in_the_middle_of(store, text):
    tell(store, MON, "I'm working through a backlog of invoices at work.")
    tell(store, "2026-03-03", text)
    assert any("invoices" in t for t in texts(store)), texts(store)


def test_finished_closes_nothing_when_two_things_in_progress_share_it(store):
    tell(store, MON, "I'm halfway through Dune at the moment.")
    tell(store, MON, "I'm reading Dune aloud to my nephew at bedtime.", "20:00")
    tell(store, "2026-03-06", "I finished Dune last night.")
    assert sum("Dune" in t for t in texts(store)) >= 3, texts(store)


def test_a_message_that_moves_an_event_keeps_what_else_it_says(store):
    tell(store, MON, "I've got a job interview at Halden on Thursday.", "08:00")
    tell(store, "2026-03-03", "Halden moved my interview to Friday. The interview is with Priya Nair, the head of design, "
                              "at their Leeds office.", "09:00")
    got = recall(store, "2026-03-04", "Who is my interview with?")
    assert any("Priya Nair" in line for line in [*got.facts, *got.moments]), got.facts
    assert [f.event_on for f in store.facts() if f.event_on and "Halden" in f.text] == ["2026-03-06"]


def test_the_day_they_told_her_is_not_put_on_what_her_mind_drew(store):
    tell(store, MON, "The boiler started leaking in the hall.")
    store.learn_inferred(["The boiler is in the hall cupboard."], at=at(MON, "19:31"), said="The boiler is in the hall.",
                         turn_id="t2")
    got = recall(store, "2026-03-05", "When did I tell you about the boiler?").facts
    drawn = [line for line in got if "cupboard" in line]
    assert drawn and not any("told you on" in line for line in drawn), got


def test_a_move_of_house_leaves_a_friend_s_home_alone(store):
    store.learn_inferred([{"text": "Tom is his friend from school.", "person": "Tom", "relation": "friend, he lives on Birch Lane"}],
                         at=at(MON), said="My friend Tom lives on Birch Lane.", turn_id="t0")
    tell(store, "2026-03-04", "We moved! We're now on Elm Close.")
    assert any("birch lane" in t.lower() for t in texts(store)), texts(store)


def test_a_day_put_right_to_the_day_it_already_has_moves_nothing(store):
    tell(store, MON, "Book club is on Saturday, or maybe Sunday.", "08:00")
    tell(store, MON, "Book club is not Sunday, it's Saturday.", "08:05")
    assert not any("moved to" in t for t in texts(store)), texts(store)


@pytest.mark.parametrize("text", ["The garage pushed the MOT to Friday.", "The garage has pushed my MOT back to Friday.",
                                  "They've rescheduled the MOT for Friday.", "The MOT's been brought forward to Friday."])
def test_pushed_rescheduled_and_brought_forward_move_an_event(store, text):
    tell(store, MON, "I've got the car's MOT on Thursday.", "08:00")
    filler(store, "2026-03-03")
    tell(store, "2026-03-03", text, "09:00")
    assert [f.event_on for f in store.facts() if f.event_on and "MOT" in f.text] == ["2026-03-06"], texts(store)


def test_pushing_something_is_no_change_of_day(store):
    tell(store, MON, "I've got the car's MOT on Thursday.", "08:00")
    tell(store, "2026-03-03", "I pushed myself hard at the gym, then took the car to the garage for a wash.", "09:00")
    assert [f.event_on for f in store.facts() if f.event_on and "MOT" in f.text] == ["2026-03-05"], texts(store)
