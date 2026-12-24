"""bridge/place_remind.py: place reminders as the Python port reads them (docs/briefs/place-remind.md). AmikaCore's
HandsPlaceRemindTests holds the Swift port to the same vectors. Every sentence and place is made up."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import pytest

from bridge import place_remind, reminders

ROOT = Path(__file__).resolve().parents[1]


def _ask(text):
    got = place_remind.read(text)
    assert got is not None and got.ask is not None, text
    return got.ask


@pytest.mark.parametrize("text,trigger,place,name,what", [
    ("remind me to call my mom when I get home", "arrive", "home", None, "call my mom"),
    ("Remind me to take out the trash when I leave work.", "leave", "work", None, "take out the trash"),
    ("remind me to buy milk next time I\u2019m at the store", "arrive", "named", "the store", "buy milk"),
    ("When I get to work, remind me to email Sam", "arrive", "work", None, "email Sam"),
    ("remind me when I get home to water the plants", "arrive", "home", None, "water the plants"),
    ("when I leave the gym remind me to stretch", "leave", "named", "the gym", "stretch"),
    ("remind me to buy stamps when I get to the post office tonight", "arrive", "named", "the post office", "buy stamps"),
])
def test_reads_the_ask(text, trigger, place, name, what):
    ask = _ask(text)
    assert (ask.trigger, ask.place, ask.name, ask.what) == (trigger, place, name, what)


@pytest.mark.parametrize("text", [
    "remind me to rest when I get to sleep",
    "I wish someone would remind me when I get home",
    "dont remind me when I get home",
    "my mom always reminds me to call when I get home",
    "remind me why I bother when I get to work",
    "remind me to tell her when I get to know her better",
    "remind me at 4pm to stretch",
])
def test_talk_and_time_reminders_are_not_place_reminders(text):
    assert place_remind.read(text) is None


def test_a_place_she_cannot_find_gets_her_line():
    for text in ("remind me to call when I get there", "remind me to bring the cake when I get to my mom's"):
        got = place_remind.read(text)
        assert got is not None and got.not_a_place and got.ask is None


def test_her_lines():
    ask = _ask("remind me to call my mom when I get home")
    assert place_remind.set_line(ask) == "Okay. When you get home, I'll remind you to call your mom. It's listed in Settings, What she can do, Place reminders."
    assert place_remind.fire_line(ask) == "You're home. You wanted me to remind you to call your mom."
    assert place_remind.fire_line(ask, plain=True) == "You're home. Reminder: call your mom."
    named = _ask("remind me to buy eggs next time I'm at the store")
    assert place_remind.read_back(named, "Zephyr Market", "0.4 miles") == (
        "Zephyr Market, 0.4 miles from here? Say yes and I'll remind you to buy eggs when you get there.")


def test_the_bridge_books_no_time_for_a_place_ask():
    """The Mac never knows where the iPhone is: a place ask is no time reminder on the Bridge."""
    for text in ("remind me to call my mom when I get home", "when I leave work remind me to buy bread"):
        assert reminders.answer(text, "2026-12-01T13:05:00-05:00", "America/New_York") is None


def test_vectors_are_current():
    run = subprocess.run([sys.executable, str(ROOT / "tools" / "gen_place_remind_vectors.py"), "--check"],
                         capture_output=True, text=True, timeout=120)
    assert run.returncode == 0, run.stdout + run.stderr


def test_a_time_as_well_as_the_place_is_read_and_said():
    # review-53: the time is never dropped, and "tomorrow when I get to work" is not left to nothing
    for text in ["remind me to call Jo at 5 when I get home", "remind me tomorrow when I get to work to email Sam",
                 "when I leave work tomorrow remind me to buy bread"]:
        got = place_remind.read(text)
        assert got is not None and got.with_time and got.ask is not None, text
    got = place_remind.read("when I leave work tomorrow remind me to buy bread")
    assert got.ask.place == "work" and got.ask.what == "buy bread"
    assert not place_remind.read("remind me about the package when I get home tonight").with_time
    assert "not both" in place_remind.WITH_TIME
