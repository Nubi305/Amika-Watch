"""honest-week (docs/briefs/honest-week.md): what her memory keeps of his life comes only from what he said, a
correction replaces the old fact and closes its event, and what she said never becomes his. Causes found in the week
run 47288326401; all text made up."""
from __future__ import annotations

from datetime import date, datetime

import pytest

from amika_brain.memory import MemoryStore, event_date, event_day, thread_of, unsaid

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


def tell(s: MemoryStore, day: str, text: str, clock: str = "19:30") -> None:
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    s.add_turn(f"{day}-{clock}", text, "Mm.", "Mm.")
    s.learn_from(text)


def recall(s: MemoryStore, day: str, message: str, clock: str = "12:00", note: bool = False):
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    return s.recall(message, note=note)


def texts(s: MemoryStore) -> list[str]:
    return [f.text for f in s.facts()]


# ------------------------------------------------------------------------------------------------ out of an event
@pytest.mark.parametrize("out", [
    "I hurt my knee at football. I'm out of the half marathon, I can't run on it.",
    "The half marathon is off for me, they cancelled my place.",
    "I pulled out of the half marathon.",
])
def test_out_of_an_event_closes_it_and_its_thread(store, out):
    tell(store, MON, "I'm running the Lakeside half marathon on Saturday. Been training for months.")
    tell(store, "2026-03-04", out)
    assert not any("Been training" in t for t in texts(store))
    assert [t.state for t in store.threads() if "Lakeside" in t.text] == ["settled"]
    got = recall(store, "2026-03-07", "Am I running today?")
    assert "Lakeside" not in got.block() and "half marathon" in got.block()  # what he said last is what she has
    assert recall(store, "2026-03-08", "Morning!", "08:00").follow_up == ""  # not "how did the race go?"


def test_out_of_something_else_leaves_the_event(store):
    tell(store, MON, "I'm running the Lakeside half marathon on Saturday.")
    tell(store, "2026-03-03", "I'm out of milk, by the way.")
    assert any("Lakeside" in t for t in texts(store))


# ------------------------------------------------------------------------------------------------ a moved day
def test_a_moved_event_keeps_what_he_said_of_it_with_the_new_day(store):
    tell(store, MON, "I've got a job interview at Marlowe Labs on Wednesday. Junior engineer.")
    tell(store, "2026-03-03", "Marlowe moved my interview. It's Thursday morning now, not Wednesday.")
    facts = {f.text: f.event_on for f in store.facts()}
    # their new words, then what the old ones said of it without their day (week-sim M5/S1: never the old sentence
    # with the new day put in)
    assert facts["Marlowe moved my interview. It's Thursday morning now, not Wednesday. (earlier: I've got a job "
                 "interview at Marlowe Labs. Junior engineer.)"] == "2026-03-05"
    assert [f.text for f in store.history()] == ["I've got a job interview at Marlowe Labs on Wednesday. Junior engineer."]
    threads = store.threads()  # one thread, on the new day: not a second one for his correcting words
    assert [(t.event_on, t.state) for t in threads] == [("2026-03-05", "open")]
    assert "Marlowe Labs" in recall(store, "2026-03-09", "What was the company I interviewed with?").block()
    assert recall(store, "2026-03-05", "Morning!", "08:00").follow_up == ""  # not on the day itself
    assert "Marlowe Labs" in recall(store, "2026-03-06", "Morning!", "08:00").follow_up


def test_a_day_he_says_it_is_not_is_not_its_day():
    assert event_date("It's Friday afternoon now, not Thursday.", date(2026, 3, 2)) == date(2026, 3, 6)
    assert event_date("Not Thursday, it's on Friday now.", date(2026, 3, 2)) == date(2026, 3, 6)


# ------------------------------------------------------------------------------------------------ what is a thread
@pytest.mark.parametrize("text", [
    "My brain is mush today.", "Tomas beat me at darts again tonight.", "I'm getting pizza tonight.",
])
def test_today_without_a_plan_is_no_event(text):
    assert event_day(text, date(2026, 3, 2)) is None and thread_of(text, date(2026, 3, 2)) is None


@pytest.mark.parametrize("text", [
    "I've got my driving test today.", "I'm seeing the dentist tonight.", "My flight is at six tonight.",
])
def test_a_plan_for_today_is_an_event(text):
    assert event_day(text, date(2026, 3, 2)) == date(2026, 3, 2)


@pytest.mark.parametrize("text", ["I twisted my ankle on the stairs.", "I sprained my wrist at climbing."])
def test_an_injury_is_something_a_friend_asks_about(text):
    assert thread_of(text, date(2026, 3, 2)) == (None, "undated")


# ------------------------------------------------------------------------------------------------ her own notes
def test_on_her_own_note_his_threads_wait_for_their_time(store):
    tell(store, MON, "My sister Rosa is coming to stay on Friday.")
    tell(store, MON, "Rosa moved her visit. It's Saturday now, not Friday.", "20:00")
    note = "Greet him warmly and give him a short morning brief from the context."
    assert "Rosa" not in recall(store, "2026-03-05", note, "07:10", note=True).block()
    assert "Rosa" in recall(store, "2026-03-05", "Who's coming to stay?").block()



def test_say_in_a_note_does_not_bring_up_what_he_said(store):
    # his words are kept as They said: "..."; a note's "Say nothing about his life" fits none of them by "said"
    tell(store, MON, "I'm allergic to shellfish, by the way.")
    tell(store, MON, "My uncle Petr is in hospital, he had a fall.", "20:00")
    note = ("Greet him warmly. Do not say the clock time. Say nothing about his life that your memory does not give "
            "you. Only when your memory gives you something to ask him about, ask him about it, once.")
    block = recall(store, "2026-03-03", note, "07:10", note=True).block()
    assert "shellfish" not in block and "Petr" in block and block.startswith("Something he told you")
    assert "shellfish" in recall(store, "2026-03-04", "What did I say I'm allergic to?").block()
    assert "shellfish" in recall(store, "2026-03-04", "Anything I can't eat at the seafood place?").block()

# ------------------------------------------------------------------------------------------------ her words are not his
def test_an_earlier_exchange_comes_back_only_by_what_he_stated(store):
    for day in range(2, 20):  # enough turns that the first ones are older than her history
        store.test_clock.set(f"2026-03-{day:02d}")  # type: ignore[attr-defined]
        store.add_turn(f"f{day}", "Okay, bed.", "Night.", "Night.")
    store.add_turn("q", "What's my brother's name again?", "Halden. Your brother, Halden.", "x", at=at(MON))
    for day in range(2, 16):
        store.add_turn(f"g{day}", "Okay, bed.", "Night.", "Night.")
    got = recall(store, "2026-03-20", "Is my brother coming to the party?")
    assert "Halden" not in got.block()


def test_what_only_her_reply_held_is_not_learned(store):
    said = "I'm nervous about the interview."
    assert unsaid("He has an interview at Sterling Dynamics on Friday.", said) == ["Sterling", "Dynamics", "Friday"]
    assert unsaid("He has an interview on 2026-03-06.", said) == []
    kept = store.learn_inferred(["He is nervous about the interview.", "His interview is with Sterling Dynamics.",
                                 {"text": "He has a brother.", "person": "Halden", "relation": "brother"}], said=said)
    assert kept == 1 and texts(store) == ["They are nervous about the interview."]  # a person only she named: none of it
    assert "halden" not in store.people()
