"""Writes the parity vectors for the iPhone's hands (AmikaCore HandsReminder.swift, HandsCalendar.swift): what
bridge/reminders.py and bridge/calendar_context.py answer, so the phone keeps her word the way the Bridge does with no
Mac (docs/briefs/phone-hands.md). Run after changing either module:

  python tools/gen_hands_vectors.py           writes AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json
  python tools/gen_hands_vectors.py --check   exit 1 while the file is behind the Python

Every sentence here is made up. The clocks include the nights the clocks change (New York and London) and every
weekday, so "in N minutes" (real elapsed time) and "on Friday at 7" are held on both sides.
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

# (their local now with its offset, their zone)
CLOCKS = [
    ("2026-12-01T13:05:00-05:00", "America/New_York"),  # tests/test_reminders.py's own
    ("2026-12-01T23:50:00+00:00", "Europe/London"),  # just before midnight
    ("2026-06-15T08:30:00+09:00", "Asia/Tokyo"),  # morning, no daylight saving
    ("2026-12-02T00:10:00-08:00", "America/Los_Angeles"),  # just after midnight
    ("2026-12-01T17:45:30+05:30", "Asia/Kolkata"),  # a half-hour zone, seconds on the clock
    ("2026-12-01T13:05:00-05:00", None),  # no zone: the turn's own offset
    ("2026-11-01T01:50:00-04:00", "America/New_York"),  # 10 minutes before the clocks go back
    ("2026-10-31T23:30:00-04:00", "America/New_York"),  # the evening before
    ("2027-03-14T01:50:00-05:00", "America/New_York"),  # 10 minutes before the clocks go forward
    ("2027-03-13T12:00:00-05:00", "America/New_York"),  # the day before: "tomorrow at 2:30am" does not exist
    ("2026-03-29T00:45:00+00:00", "Europe/London"),  # 15 minutes before London's clocks go forward
    ("2026-10-25T00:30:00+01:00", "Europe/London"),  # London's clocks go back at 2 BST
    ("2026-12-04T09:00:00-05:00", "America/New_York"),  # a Friday
    ("2026-12-06T22:15:00+01:00", "Europe/Berlin"),  # a Sunday night
]

# tests/test_reminders.py's sentences first, then more of the same kind (made up).
REMINDERS = [
    # Round 39: a bare clock with a day: 1-5 pm, 6-7 she asks, 8-11 am, 12 noon; a part of the day or am/pm wins.
    "remind me tomorrow at 3 to call the dentist",
    "remind me on Friday at 7 to feed the cat",
    "remind me tomorrow at 9 to take my pills",
    "remind me tomorrow at 12 to eat lunch",
    "remind me tomorrow evening at 6 to call Jo",
    "remind me tomorrow at 6pm to call Jo",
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
    "remind me next Friday at 7 to call Sam",
    "remind me next Friday at 7pm to call Sam",
    "remind me on Friday at 9am to pay rent",
    "remind me this Thursday at noon to eat",
    "remind me at 7pm Friday to call Sam",
    "remind me Wednesday at 8am to water the plants",
    "remind me next Tuesday at 9am to stretch",
    "remind me this Tuesday at 6pm to stretch",
    "remind me on sunday at 10 to call grandma",
    "remind me Monday by 5pm to send the invoice",
    "remind me Saturday at midnight to sleep",
    "remind me next sunday at noon to cook",
    "remind me at 4 about Sunday dinner",
    "remind me at 4 to plan next friday's party",
    "remind me on Friday to pay rent",
    "remind me tomorrow at 2:30am to check the stove",
    "remind me tomorrow at 1:30am to check the stove",
    "remind me tonight at 2 to check the stove",
    "remind me in 3 hours to stretch",
    "remind me in 200 hours to stretch",
    "remind me in 150 hours to stretch",
    "remind me at 2:30 to stretch",
    "remind me at 1:15am to stretch",
    # round 5: the time before the order
    "In fifteen minutes remind me to flip the pancakes",
    "At five remind me to pick up the dry cleaning",
    "Tomorrow at eight, remind me about the plumber",
    "okay at 4pm remind me to call the bank",
    "At seven, remind me.",
    "At six I remembered to feed the dog",
    "In ten minutes I have to leave, remind me why I agreed to this",
    # Round 30 (29-a): a time said as two numbers.
    "remind me at 3 45 to take the bins out",
    "remind me at 6 05 tomorrow to water the tomatoes",
    "remind me at 11 30 pm to lock the shed",
    "remind me at 2 10 in the afternoon to stretch", "remind me at 4 oh 5 in the afternoon to water the basil",
    "remind me at 5 40pm to feed the cat", "remind me at quarter past 2 on saturday afternoon to call the garage",
    "remind me on wednesday afternoon at 2:45 to send the form", "remind me at 11 on friday night to text Priya",
    "remind me at 3 to call the dentist actually no forget it",
    "my mum set a reminder at 2 to ring me and then forgot",
    "remind me at 7 in the morning to take my pills",
    "remind me at 6:45 in the evening to call dad",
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
        out["kind"] = "ask" if got.text == reminders.MORNING_OR_EVENING else "cannot"
        return out
    out.update(kind="set", at=got.reminder.at, day=got.reminder.day, fire_at=got.reminder.fire_at, what=got.reminder.text)
    return out


# Round 38: orders to ask them later, the made-up set's lines and a few more edges, on every clock.
ASK_SET = json.loads((OUT.parent / "hands_ask_back_set.json").read_text(encoding="utf-8"))
ASK_BACKS = ([r["said"] for r in ASK_SET["asks"]] + ASK_SET["look_alikes"] + ASK_SET["cannot"] + [
    "ask me at nine thirty tonight how the show was",
    "check on me at 7 a.m. tomorrow",
    "ask me at 5 and at 6 how it went",
    "check in with me today",
    "check on me in the morning",
    "ask me after 5 how the interview went",
    "follow up with me on Friday at 2 about the car",
    "ask me in half an hour if the bread is done",
    "Can you check in with me tomorrow? I'm nervous about the scan.",
    "I've had a rough week. Check in with me on Saturday morning",
    "ask me tomorrow how I did today",
    "check on me at 2:30am",
    # Round 39: a bare clock with a day.
    "ask me tomorrow at 7 how the run went",
    "check on me on Friday at 4",
    "ask me tomorrow at 10 how the call went",
    "check in with me tomorrow morning at 6",
])
ASK_R39 = json.loads((OUT.parent / "hands_ask_back_round39.json").read_text(encoding="utf-8"))
ASK_BACKS += [r["said"] for r in ASK_R39["asks"]] + [r["said"] for r in ASK_R39["talk"]]
ASK_TAKEN = ([r["said"] for r in ASK_SET["taken_back"]] + ASK_SET["taken_back_look_alikes"]
             + [r["said"] for r in ASK_R39["talk"]] + [r["said"] for r in ASK_R39["taken_back"]])


def ask_back_vector(text: str, now: str, zone: str | None) -> dict:
    got = reminders.ask_back(text, now, zone)
    out: dict = {"text": text, "now": now, "zone": zone}
    if got is None:
        out["kind"] = "none"
        return out
    out["line"] = got.text
    if got.ask_back is None:
        out["kind"] = "ask" if got.text == reminders.MORNING_OR_EVENING else "cannot"
        return out
    out.update(kind="set", **got.ask_back.model_dump())
    return out


# Round 40: the answer to "Morning or evening?" completes the order (with_part), every first turn with every answer.
PART_SET = json.loads((OUT.parent / "hands_part_tune.json").read_text(encoding="utf-8"))
PART_ORDERS = sorted({r["first"] for r in PART_SET["answers"] + PART_SET["look_alikes"]}) + [
    "remind me tomorrow at 7 o'clock to call Jo",
    "remind me on Friday at seven to call Jo",
    "remind me tomorrow at 6 05 to water the tomatoes",
    "remind me at 7 to call Sam",
]
PART_SAID = sorted({r["answer"] for r in PART_SET["answers"] + PART_SET["look_alikes"]}) + [
    "8pm", "8 pm", "7:30pm", "6 30 pm", "7pm and 8pm", "am or pm", "not the morning", "the 7pm one", "evening, 8",
    "six in the morning", "seven thirty pm", "at 7 pm", "6:05 pm", "Evening!", "tonight", "in the afternoon", "",
    # Round 40, the lead's classes (made up): a reason clause, another full clock, a typo, an apology or "pls", "part. clock".
    "evening, once I'm off work", "morning please, before I leave", "evening, after work", "evening, but not tomorrow",
    "evening, when I get home at 6", "evening, so actually never mind", "evening, because I don't care",
    "quarter past 7 in the evening", "half past six in the morning", "twenty to eight pm", "6 45 pm", "eight in the evening",
    "make it 9am", "19pm", "8:30", "8", "eight", "evning", "mornig", "eveninng", "afternon", "light", "nightt",
    "sorry, evening", "evening pls", "oops, morning", "evening thx", "Evening. 7pm.", "Evening. 7am.", "evening. 7",
    "morning, 7pm", "um 7", "at 9 maybe", "not the morning", "7:30", "no, evening I said, the other one",
    "what's the weather like?", "never mind", "thanks", "I have 2 kids", "cancel that",
    # The lead's second-set rulings (made up): a move wrapped in a correction, a long reason, a cancel phrase.
    "move it to 8pm", "make it 7:30pm", "8pm instead", "actually 8 pm", "7.30pm", "8pm sharp", "7pm on the dot",
    "change it to 8 am exactly", "switch it to 6:45pm", "let's do 9am", "no, evening", "actually evening",
    "evening instead", "move it to 8", "8 instead",
    "evening, once I am off work and have picked up the kids from school",
    "evening, once I am off work and have picked up the kids from the school after the long practice",
    "8 or maybe 9 depending on how long the meeting runs today", "8, whatever, it doesn't matter",
    "honestly I could not sleep at all last night and it was awful", "nevermind", "forget it", "scratch that",
    "don't bother", "don't remind me", "evening, actually cancel it", "never mind, evening", "Never mind 8pm",
]


# Round 40 (the lead's ruling 3): the day words are read by the order turn's clock, across a midnight and not.
PART_DAY_ORDERS = [
    "remind me tomorrow at 7 to take my pills",
    "remind me on Friday at 7 to call Jo",
    "remind me Saturday at 6 to water the tomatoes",
    "remind me next Friday at 6:30 to call Jo",
]
PART_DAY_SAID = ["evening", "morning", "7pm"]
PART_DAY_CLOCKS = [  # (the order turn, the answer turn, zone)
    ("2026-12-01T23:59:00-05:00", "2026-12-02T00:01:00-05:00", "America/New_York"),
    ("2026-12-03T23:58:30-05:00", "2026-12-04T00:00:20-05:00", "America/New_York"),
    ("2026-12-04T23:59:00-05:00", "2026-12-05T00:00:30-05:00", "America/New_York"),
    ("2026-12-01T13:05:00-05:00", "2026-12-01T13:05:40-05:00", "America/New_York"),
    ("2026-12-31T23:59:00+00:00", "2027-01-01T00:01:00+00:00", "UTC"),
]


def part_day_vector(order: str, said: str, ordered_at: str, now: str, zone: str) -> dict:
    completed = reminders.with_part(order, said)
    out: dict = {"order": order, "said": said, "ordered_at": ordered_at, "now": now, "zone": zone, "completed": completed}
    got = reminders.answer(completed, now, zone, day_from=ordered_at) if completed else None
    if got is not None:
        out["line"] = got.text
        out["fire_at"] = got.reminder.fire_at if got.reminder else None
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
        "morning_or_evening": reminders.MORNING_OR_EVENING,
        "reminders": [reminder_vector(t, now, zone) for now, zone in CLOCKS for t in REMINDERS],
        "words": [{"text": t, "asked_for": reminders.asked_for(t), "words_flag": reminders.words_flag(t),
                   "asks": reminders.asks_for_reminder(t)} for t in WORDS],
        "calendar": [calendar_vector(*c) for c in CALENDAR],
        "ask_back_cannot": reminders.ASK_BACK_CANNOT,
        "ask_backs": [ask_back_vector(t, now, zone) for now, zone in CLOCKS for t in ASK_BACKS],
        "part_again": reminders.PART_AGAIN,
        "parts": [{"order": o, "said": t, "completed": reminders.with_part(o, t), "asks_again": reminders.part_asks_again(t),
                   "cancels": reminders.part_cancels(t)}
                  for o in PART_ORDERS for t in PART_SAID],
        "part_days": [part_day_vector(o, t, a, n, z) for a, n, z in PART_DAY_CLOCKS for o in PART_DAY_ORDERS
                      for t in PART_DAY_SAID],
        "ask_back_taken": [{"text": t, "taken": (g := reminders.ask_back_taken_back(t)) is not None,
                            "thing": g.thing if g else None} for t in ASK_TAKEN],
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
    print(f"wrote {len(data['reminders'])} reminder, {len(data['words'])} word, {len(data['calendar'])} calendar and"
          f" {len(data['ask_backs'])} ask-back vectors"
          f" to {OUT.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
