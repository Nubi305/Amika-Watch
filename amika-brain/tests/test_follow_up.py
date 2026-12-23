"""Open threads (docs/FOLLOW_UP.md, docs/briefs/follow-up.md): what he said that a friend would ask about later, kept
with his memory as open, asked or settled; raised once, at its time, in a note that asks for it or a Talk he opens with
a greeting; never before, never again after he answered, never on words of crisis; cleared by Delete All and by
"forget that". All made up."""
from __future__ import annotations

import re
from datetime import date, datetime
from pathlib import Path

import pytest

from amika_brain import memory
from amika_brain.memory import (FOLLOW_UP_MARK, FOLLOW_UP_PEEK, MemoryStore, follow_up_moment, opens_with_greeting,
                                thread_of)

NOTE = "It is morning and he just raised his wrist. Greet him. If your memory gives you something he told you to " \
       "ask him about, ask him about it, once."
MON = "2026-11-16"  # a Monday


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
    s.learn_from(text, turn_id=f"{day}-{clock}")


def ask(s: MemoryStore, day: str, message: str, clock: str = "08:00") -> str:
    s.test_clock.set(day, clock)  # type: ignore[attr-defined]
    return s.recall(message).follow_up


def states(s: MemoryStore) -> dict[str, str]:
    return {t.text: t.state for t in s.threads()}


# ------------------------------------------------------------------------------------------------ what is a thread
@pytest.mark.parametrize("text, kind", [
    ("My job interview at the bakery is on Thursday.", "dated"),
    ("I've got my driving test next Friday.", "dated"),
    ("Dentist tomorrow at nine, the big filling.", "dated"),
    ("My mum's been ill all week.", "undated"),
    ("We're moving house soon and it's chaos.", "undated"),
    ("I fell out with my brother Joe.", "undated"),
    ("Still waiting to hear back from the landlord about the flat.", "undated"),
])
def test_a_thread_is_what_a_friend_would_ask_about(text, kind):
    found = thread_of(text, date.fromisoformat(MON))
    assert found is not None and found[1] == kind


@pytest.mark.parametrize("text", [
    "I had the dentist today.",               # over already
    "My dad was ill last year.",              # long ago
    "I play football on Tuesdays.",           # a habit, not an event
    "I like rice.",
    "I want to end it all. I'm moving out of my own life.",  # crisis: never a thread to chat about later
    "Tomorrow then.",
])
def test_not_a_thread(text):
    assert thread_of(text, date.fromisoformat(MON)) is None


@pytest.mark.parametrize("message, moment", [
    ("Hey Amika!", "greeting"), ("Morning.", "greeting"), ("Hi, how are you?", "greeting"), ("Evening Amika, I'm home.", "greeting"),
    ("Hey, what's my sister's name?", None),   # the rest asks something else
    ("Hey. Rough day.", None),                 # low: not the moment
    ("Hi. I don't want to be here anymore.", None),
    ("What did I say about Thursday?", None),
    (NOTE, "note"), (FOLLOW_UP_PEEK, "peek"),
])
def test_moments(message, moment):
    assert follow_up_moment(message) == moment


def test_the_bridge_notes_carry_the_mark():
    """bridge/moments.py and bridge/scheduler.py ask her with these words; this module listens for them."""
    root = Path(__file__).resolve().parents[2] / "amika-watch-bridge" / "bridge"
    moments = (root / "moments.py").read_text(encoding="utf-8")
    scheduler = (root / "scheduler.py").read_text(encoding="utf-8")
    ask_words = re.search(r"^FOLLOW_UP_ASK = \((.*?)\)\n", moments, re.S | re.M)
    assert ask_words and FOLLOW_UP_MARK in ask_words.group(1)
    for name in ("MORNING_NOTE", "BRIEF_NOTE", "AHEAD_NOTE"):
        assert re.search(rf"^{name} = \((?:(?!\n\n).)*?\+ FOLLOW_UP_ASK\)", moments, re.S | re.M), name
    assert f'FOLLOW_UP_MARK = "{FOLLOW_UP_MARK}"' in scheduler
    assert f'FOLLOW_UP_PEEK = "{FOLLOW_UP_PEEK}"' in scheduler


# ------------------------------------------------------------------------------------------------ its time, once
def test_dated_raised_the_day_after_once_then_settled(store):
    tell(store, MON, "My job interview at the bakery is on Thursday.")  # Thu 19 Nov
    assert states(store) == {"My job interview at the bakery is on Thursday.": "open"}
    assert ask(store, "2026-11-17", "Hey Amika!") == ""           # before its time
    assert ask(store, "2026-11-19", NOTE) == ""                   # its day: not yet
    assert ask(store, "2026-11-19", "Hi!", "21:00") == ""
    line = ask(store, "2026-11-20", NOTE)                         # the day after: in the morning note
    assert "interview at the bakery" in line and "how it went" in line and "Thu 19 Nov, yesterday" in line
    assert list(states(store).values()) == ["asked"]
    assert ask(store, "2026-11-20", "Hey!", "18:00") == ""        # once
    tell(store, "2026-11-20", "It went really well, they want me back for a trial shift.", "18:01")
    assert list(states(store).values())[0] == "settled"
    assert ask(store, "2026-11-21", NOTE) == ""                   # never again
    assert ask(store, "2026-11-22", "Hello Amika") == ""


def test_undated_raised_within_two_days_in_a_greeting(store):
    tell(store, MON, "My mum's been ill all week, she's in bed.")
    assert ask(store, MON, "Hey Amika", "21:00") == ""            # the day he said it: not yet
    line = ask(store, "2026-11-17", "Hey Amika, how are you?")
    assert "mum's been ill" in line and "how it is going now" in line
    assert ask(store, "2026-11-18", NOTE) == ""


def test_undated_not_raised_after_two_days(store):
    tell(store, MON, "We're moving house soon and it's chaos.")
    assert ask(store, "2026-11-19", "Hey!") == ""
    assert states(store) == {"We're moving house soon and it's chaos.": "open"}


def test_not_raised_by_a_question_or_a_plain_talk(store):
    tell(store, MON, "My mum's been ill all week.")
    assert ask(store, "2026-11-17", "What's the weather doing?") == ""
    assert ask(store, "2026-11-17", "Hey, what's my sister's name?") == ""
    assert ask(store, "2026-11-17", "Hey. I feel awful today.") == ""     # low: not the moment
    assert list(states(store).values()) == ["open"]


def test_one_at_a_time_dated_first(store):
    tell(store, MON, "My mum's been ill all week.")
    tell(store, MON, "My driving test is on Tuesday.", "20:00")   # Tue 17 Nov
    first = ask(store, "2026-11-18", NOTE)
    assert "driving test" in first and "mum" not in first
    second = ask(store, "2026-11-18", "Hey Amika!", "19:00")
    assert "mum's been ill" in second
    assert ask(store, "2026-11-18", "Hi again!", "20:00") == ""


def test_he_settles_it_himself(store):
    tell(store, MON, "My driving test is on Tuesday.")
    tell(store, "2026-11-17", "I passed my driving test!", "18:00")  # he says how it went before she asks
    assert list(states(store).values())[0] == "settled"
    assert ask(store, "2026-11-18", NOTE) == ""


def test_his_answer_is_not_a_new_thread(store):
    tell(store, MON, "My driving test is on Tuesday.")
    assert ask(store, "2026-11-18", NOTE)
    tell(store, "2026-11-18", "The driving test went fine, I get my licence on Friday.", "09:00")
    assert [t.state for t in store.threads()] == ["settled"]


def test_peek_marks_nothing(store):
    tell(store, MON, "My mum's been ill all week.")
    store.test_clock.set("2026-11-17", "18:00")  # type: ignore[attr-defined]
    peek = store.recall(FOLLOW_UP_PEEK)
    assert "mum's been ill" in peek.block() and not peek.facts
    assert list(states(store).values()) == ["open"]
    assert "mum's been ill" in store.recall(NOTE).block()
    assert store.recall(FOLLOW_UP_PEEK).block() == ""


def test_a_look_that_does_not_mark_leaves_her_the_line(store):
    tell(store, MON, "My mum's been ill all week.")
    store.test_clock.set("2026-11-17", "07:10")  # type: ignore[attr-defined]
    assert "mum's been ill" in store.recall(NOTE, mark=False).follow_up
    assert list(states(store).values()) == ["open"]
    assert "mum's been ill" in store.recall(NOTE).follow_up
    assert store.recall(NOTE).follow_up == ""

def test_a_note_does_not_bring_up_a_thread_before_its_time(store):
    """A dated event is in her recall from two days before (memory-life); on a note or greeting a thread comes up
    only through its follow-up line, so she does not raise it early, or again after he answered."""
    tell(store, MON, "My job interview at the bakery is on Thursday.")
    store.test_clock.set("2026-11-18", "08:00")  # type: ignore[attr-defined]
    assert "bakery" not in store.recall(NOTE).block()
    assert "bakery" in store.recall("What have I got on this week?").block()  # asked, she still knows


def test_crisis_words_make_no_thread_and_no_follow_up(store):
    tell(store, MON, "My mum's been ill all week.")
    assert ask(store, "2026-11-17", "Hey Amika. I want to end it all.") == ""
    tell(store, "2026-11-17", "I don't want to be here anymore, I'm in the hospital car park.", "07:00")
    assert len(store.threads()) == 1
    # a day of crisis words: no thread in a note or a greeting that day, nor in the Bridge's peek
    assert ask(store, "2026-11-17", NOTE, "09:00") == ""
    assert ask(store, "2026-11-17", FOLLOW_UP_PEEK, "18:00") == ""
    assert "mum's been ill" in ask(store, "2026-11-18", "Hey Amika!", "08:00")


# ------------------------------------------------------------------------------------------------ forgetting
def test_forget_that_deletes_the_thread_and_its_words(store):
    tell(store, MON, "My mum's been ill all week.")
    assert store.forget_thread()
    assert store.threads() == []
    assert not any("ill" in f.text for f in store.facts())
    assert ask(store, "2026-11-17", "Hey Amika!") == ""


def test_dont_bring_it_up_deletes_nothing_and_she_does_not_ask_again(store):
    """Only "Forget that" deletes, and only on a yes. A thread she asked about is settled by their answer anyway."""
    tell(store, MON, "My job interview at the bakery is on Thursday.")
    tell(store, MON, "My mum's been ill all week.", "20:00")
    assert "bakery" in ask(store, "2026-11-20", NOTE)
    tell(store, "2026-11-20", "Please don't bring it up again.", "08:05")
    assert any("bakery" in f.text for f in store.facts())
    assert "bakery" not in ask(store, "2026-11-20", NOTE, "12:00") + ask(store, "2026-11-21", NOTE)


def test_delete_all_clears_threads(store):
    tell(store, MON, "My mum's been ill all week.")
    assert store.threads()
    store.wipe()
    assert store.threads() == []
    assert ask(store, "2026-11-17", "Hey!") == ""


def test_an_older_memory_file_gets_the_table(home):
    import sqlite3
    path = home / "old.sqlite3"
    db = sqlite3.connect(path)
    db.executescript(memory.SCHEMA.split("CREATE TABLE IF NOT EXISTS threads")[0])
    db.close()
    s = MemoryStore(path, clock=lambda: at(MON))
    s.learn_from("My mum's been ill all week.")
    assert len(s.threads()) == 1
    s.close()


def test_threads_are_capped(store):
    for n in range(memory.MAX_THREADS + 5):
        tell(store, MON, f"I'm worried about project number {n} at work.", f"10:{n % 60:02d}")
    assert len(store.threads()) <= memory.MAX_THREADS


@pytest.mark.parametrize("text, forgets", [
    ("Actually, forget that.", True), ("Please don't bring it up again.", False), ("Drop it.", False),
    ("Forget I said that.", True), ("Never mind that, Amika.", False),
    ("Don't forget that my mum is coming.", False), ("I'll drop it off tomorrow.", False),
    ("I always forget that song.", False),
])
def test_forget_words(text, forgets):
    assert memory.asks_forget(text) is forgets
