"""Writes the parity vectors for the iPhone's hands (AmikaCore HandsReminder.swift, HandsCalendar.swift): what
bridge/reminders.py and bridge/calendar_context.py answer, so the phone keeps her word the way the Bridge does with no
Mac (docs/briefs/phone-hands.md). Run after changing either module:

  python tools/gen_hands_vectors.py           writes AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json
  python tools/gen_hands_vectors.py --check   exit 1 while the file is behind the Python

Every sentence here is made up. The times avoid the nights clocks change (the Python adds minutes on the wall clock,
the iPhone on the real one: docs/briefs/phone-hands.md report).
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from bridge import reminders  # noqa: E402
from bridge.calendar_context import LatestCalendar, StoredEvent  # noqa: E402

OUT = ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "hands_vectors.json"

# (his local now with its offset, his zone)
CLOCKS = [
    ("2026-12-01T13:05:00-05:00", "America/New_York"),  # tests/test_reminders.py's own
    ("2026-12-01T23:50:00+00:00", "Europe/London"),  # just before midnight
    ("2026-06-15T08:30:00+09:00", "Asia/Tokyo"),  # morning, no daylight saving
    ("2026-12-02T00:10:00-08:00", "America/Los_Angeles"),  # just after midnight
    ("2026-12-01T17:45:30+05:30", "Asia/Kolkata"),  # a half-hour zone, seconds on the clock
    ("2026-12-01T13:05:00-05:00", None),  # no zone: the turn's own offset
]

# tests/test_reminders.py's sentences first, then more of the same kind (made up).
REMINDERS = [
    "Remind me at 4pm to stretch",
    "remind me to stretch at 4",
    "Remind me in 20 minutes to call my mom",
    "set a reminder for 9:30 am tomorrow to take my pills",
    "remind me about the meeting at 3",
    "remind me at 16:00 to stretch",
    "What's the weather like?",
    "remind me to stretch",
    "remind me next week to pay rent",
    "remind me at 25 to stand up",
    "remind me at 4pm to kill myself",
    "remind me in 20 minutes to take all my pills",
    "remind me at 4pm to end it all",
    "remind me sometime to end it all",
    "Remind me at 4pm to stretch my back.",
    "remind me at 6 to call the plumber",
    "Remind me at 6pm to call the plumber",
    "remind me in an hour to check the oven",
    "remind me in half an hour to move the car",
    "remind me in a minute",
    "remind me in two hours to water the plants",
    "remind me in 90 mins to take the bread out",
    "remind me in 0 minutes to blink",
    "remind me in 3 hrs about the laundry",
    "Hey Amika, remind me at noon to eat lunch",
    "remind me at midnight to sleep",
    "remind me at midday to stand up",
    "remind me tonight at 8 to call Dana",
    "remind me this evening at 7:15 to feed the cat",
    "remind me tomorrow at 7am to go running",
    "remind me tomorrow to buy milk",
    "please remind me at 5 o'clock to leave work",
    "remind me at 5 oclock to leave",
    "Can you remind me at 11:30 a.m. to join the call?",
    "remind me by 3pm to send the form",
    "remind me at 9.45 to take my vitamins",
    "remind me at 0:30 to lock the door",
    "remind me at 12am to check the stove",
    "remind me at 12pm to have lunch",
    "remind me at 13pm to do something",
    "remind me at 4:75 to stretch",
    "remind me that I need to email my landlord at 2pm",
    "remind me of my dentist appointment at 10am tomorrow",
    "set me a reminder in 15 minutes to check my laundry",
    "set an reminder at 6 to call my sister",
    "reminder at 3 to pick up my kids",
    "reminder in 10 minutes to flip the pancakes",
    "reminder for 8pm to watch the game",
    "remind me at 6",
    "remind me in 45 minutes",
    "remind me in forty-five minutes to check on myself",
    "Remind me at 7 to text my brother that I'm running late",
    "remind me at 4pm to stretch!!!",
    "ok amika remind me at 10 to take out the trash, please",
    "remind me in 100 hours to do the thing",
    "remind me in 47 hours to do the thing",
    "remind me in 999 minutes to blink",
    "Remind me at 4PM to call MY mom",
    "remind me at 5 to tell myself it's fine",
    "I keep forgetting things, remind me at 9 to take my meds",
    "remind me at 3 to shoot my neighbor",
    "remind me at 6 to hurt myself",
    "remind me at 8 to say goodbye to everyone forever",
    "remind me in ten minutes to stop the timer",
    "remind me at at 4 to stretch",
    "remind me 4pm stretch",
    "remind me at 4 pm to stretch",
    "remind me at 4 p.m. to stretch",
    "remind me at 4 p.m to stretch",
    "remind me to call my mom about the trip",
    "Remind me at 11 tonight to turn off the heater",
    "remind me tonight to call Grandma",
    "remind me at 1 to drink water and at 3 to walk",
    "remind me about it at 2",
    "remind me to\nstretch at 4pm",
    "remind me — at 4pm — to stretch",
    "Remind me at 4pm to stretch I'm sore",
]

# Sentences for asked_for and words_flag only (some are not reminder requests at all).
WORDS = REMINDERS + [
    "I want to end it all",
    "remind me later to end it all",
    "just a normal day",
    "remind me to buy a new phone case",
]

# Calendar wording (calendar_context.LatestCalendar.when): (now, start, end, all_day)
CALENDAR = [
    ("2026-12-01T13:05:00-05:00", "2026-12-01T15:00:00-05:00", "2026-12-01T16:00:00-05:00", False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T13:30:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T15:45:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T12:30:00-05:00", "2026-12-01T14:15:00-05:00", False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T12:30:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-02T09:00:00-05:00", "2026-12-02T10:00:00-05:00", False),
    ("2026-12-01T13:05:00-05:00", "2026-12-03T09:00:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T00:00:00-05:00", None, True),
    ("2026-12-01T13:05:00-05:00", "2026-12-02T00:00:00-05:00", None, True),
    ("2026-12-01T23:50:00-05:00", "2026-12-02T00:20:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T13:05:00-05:00", None, False),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T14:05:00-05:00", None, False),
    ("2026-06-15T08:30:00+09:00", "2026-06-15T12:00:00+09:00", None, False),
]


def reminder_vector(text: str, now: str, zone: str | None) -> dict:
    got = reminders.answer(text, now, zone)
    out: dict = {"text": text, "now": now, "zone": zone}
    if got is None:
        out["kind"] = "none"
        return out
    out["line"] = got.text
    if got.reminder is None:
        out["kind"] = "cannot"
        return out
    out.update(kind="set", at=got.reminder.at, day=got.reminder.day, fire_at=got.reminder.fire_at, what=got.reminder.text)
    return out


def calendar_vector(now: str, start: str, end: str | None, all_day: bool) -> dict:
    moment = datetime.fromisoformat(now)
    event = StoredEvent("x", datetime.fromisoformat(start), datetime.fromisoformat(end) if end else None, "", all_day)
    return {"now": now, "start": start, "end": end, "all_day": all_day, "when": LatestCalendar.when(event, moment)}


def vectors() -> dict:
    return {
        "_": "Written by amika-watch-bridge/tools/gen_hands_vectors.py from bridge/reminders.py and "
             "bridge/calendar_context.py. Do not edit: run the tool.",
        "cannot_set": reminders.CANNOT_SET,
        "default_text": reminders.DEFAULT_TEXT,
        "reminders": [reminder_vector(t, now, zone) for now, zone in CLOCKS for t in REMINDERS],
        "words": [{"text": t, "asked_for": reminders.asked_for(t), "words_flag": reminders.words_flag(t),
                   "asks": reminders.asks_for_reminder(t)} for t in WORDS],
        "calendar": [calendar_vector(*c) for c in CALENDAR],
    }


def render() -> str:
    return json.dumps(vectors(), indent=1, ensure_ascii=False) + "\n"


def main() -> int:
    text = render()
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print(f"{OUT.name} is behind bridge/reminders.py: run python tools/gen_hands_vectors.py")
            return 1
        print(f"{OUT.name} is current")
        return 0
    OUT.write_text(text, encoding="utf-8")
    data = json.loads(text)
    print(f"wrote {len(data['reminders'])} reminder, {len(data['words'])} word and {len(data['calendar'])} calendar vectors"
          f" to {OUT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
