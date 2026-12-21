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
    tell(store, MON, "I've got the optician on Thursday at 4.")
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


@pytest.mark.parametrize("text", ["I moved the sofa into the hall.", "We moved our wedding to June."])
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
    tell(store, MON, "The van is being valeted on Thursday.", "08:00")
    tell(store, MON, "No wait, Tuesday, not Thursday.", "08:05")
    assert [(f.text, f.event_on) for f in store.facts() if f.event_on] == [("The van is being valeted on Tuesday.", "2026-03-03")]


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
