"""Writes the parity vectors for place reminders (docs/briefs/place-remind.md): what bridge/place_remind.py reads and
says, which AmikaCore's HandsPlaceRemind.swift must read and say too (HandsPlaceRemindTests). Run after changing either:

  python tools/gen_place_remind_vectors.py           writes AmikaCore/Tests/AmikaCoreTests/Fixtures/place_remind_vectors.json
  python tools/gen_place_remind_vectors.py --check   exit 1 while the file is behind the Python

Every sentence and place here is made up.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import place_remind  # noqa: E402

OUT = ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "place_remind_vectors.json"

# Asks she takes (home, work, a named place; arrive and leave; the place clause first or last).
ASKS = [
    "remind me to call my mom when I get home",
    "Remind me to take out the trash when I leave work.",
    "remind me to buy milk next time I\u2019m at the store",
    "When I get to work, remind me to email Sam",
    "remind me when I get home to water the plants",
    "Amika, can you remind me about the package when I get home?",
    "set a reminder to grab coffee for when I get to the office",
    "remind me to buy stamps when I get to the post office tonight",
    "remind me to buy eggs once I am at Zephyr Market",
    "when I leave the gym remind me to stretch",
    "remind me to lock up when I leave home",
    "hey amika please remind me to feed Biscuit as soon as I get back home",
    "could you remind me to drop off the library books when I get to Quillfield Library please",
    "remind me to pick up the dry cleaning next time I go to Main Street Cleaners",
    "once I'm at work remind me to call the plumber",
    "remind me to charge my laptop when I'm leaving the office",
    "remind me to text Jo when I arrive at Larkspur Station",
    "When I'm home, could you remind me to take my vitamins",
    "remind me to return the drill when I leave my place",
    "remind me to check the mail when I get in to work",
    "remind me to put the bins out when I come back home later",
    "Set me a reminder to buy batteries next time I'm at Hollowmere Hardware",
    "okay amika remind me to grab the umbrella when I head out of the house",
    "remind me to ask about the refund when I get to 12 Fernwood Lane",
    "remind me about the parking permit after I get to work",
]
# Asks she answers with a line (no place she can find, or nothing to remind of).
LINES = [
    "remind me when I get home",
    "remind me to call when I get there",
    "remind me to bring the cake when I get to my mom's",
    "remind me to drop the keys when I get to her place",
    "remind me when I leave work",
]
# Talk and other asks: never a place reminder.
NOT = [
    "remind me to rest when I get to sleep",
    "I wish someone would remind me when I get home",
    "remind me at 4pm to stretch",
    "remind me to stretch",
    "dont remind me when I get home",
    "my mom always reminds me to call when I get home",
    "when I get home I just want to sleep",
    "remind me why I bother when I get to work",
    "remind me to tell her when I get to know her better",
    "what should I do when I get home",
    "remind me in 20 minutes to call Jo",
    "coffee near me",
    "how long to drive to the airport",
    "I got home late and forgot to remind myself",
    "remind me to call Jo when I get home and also tomorrow at 9",
    "when you get home remind me to call",
]

# A time as well as the place (review-53): read, and she says one reminder is one or the other.
TIMED = [
    "remind me to call Jo at 5 when I get home",
    "remind me tomorrow when I get to work to email Sam",
    "when I leave work tomorrow remind me to buy bread",
    "remind me when I get home to call Jo at 5pm",
    "remind me in 20 minutes when I get to Zephyr Market to buy eggs",
    "remind me on Friday when I leave the office to water the plants",
]

FOUND = "Zephyr Market"
DISTANCE = "0.4 miles"
ADDRESS = "12 Fernwood Lane"


def _vector(text: str) -> dict:
    got = place_remind.read(text)
    out: dict = {"text": text, "read": None}
    if got is None:
        return out
    if got.ask is None:
        out["read"] = {"not_a_place": got.not_a_place}
        return out
    ask = got.ask
    out["read"] = {"trigger": ask.trigger, "place": ask.place, "name": ask.name, "what": ask.what, "joiner": ask.joiner,
                   "with_time": got.with_time}
    if ask.what is None or got.with_time:
        return out
    out["lines"] = {
        "set": place_remind.set_line(ask),
        "set_found": place_remind.set_line(ask, FOUND),
        "confirm": place_remind.confirm_line(ask),
        "read_back": place_remind.read_back(ask, FOUND, DISTANCE),
        "anchor_read_back": place_remind.anchor_read_back(ask, ADDRESS) if ask.place != "named" else None,
        "fire": place_remind.fire_line(ask),
        "fire_found": place_remind.fire_line(ask, FOUND),
        "fire_plain": place_remind.fire_line(ask, plain=True),
    }
    return out


def vectors() -> dict:
    return {
        "found": FOUND, "distance": DISTANCE, "address": ADDRESS,
        "not_a_place": place_remind.NOT_A_PLACE, "no_what": place_remind.NO_WHAT,
        "with_time": place_remind.WITH_TIME,
        "need_anchor": {p: place_remind.need_anchor(p) for p in ("home", "work")},
        "cases": [_vector(t) for t in ASKS + LINES + TIMED + NOT],
    }


def main() -> int:
    text = json.dumps(vectors(), indent=1, ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print(f"{OUT} is behind bridge/place_remind.py: run python tools/gen_place_remind_vectors.py")
            return 1
        return 0
    OUT.write_text(text, encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
