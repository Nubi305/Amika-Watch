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

from bridge import reminders, spoken_forms  # noqa: E402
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
# Real tasks step 2 (bridge/spoken_forms.py): shorthand, order-word typos, fractions and indirect orders. Made up.
SPOKEN = [
    # real tasks round 5: places' order words
    "nearst atm pls", "directons to the hospital", "the neatest garden in town", "which direction is north",
    "remnd me tmrw at 9 to water the ferns",
    "pls remind me in an hour and a half to move the car",
    "remind me in a quarter of an hour to flip the bread",
    "don't let me forget to call the plumber at 4",
    "can you make sure I remember to post the parcel tomorrow at noon",
    "give me a nudge in 20 minutes to drink some water",
    "I have to pick up the dry cleaning at 5pm, can you remind me",
    "I need to remember to book the vet at 3",
    "I need to remember to breathe",
    "it reminds me of home",
    "my cancer scare was last year",
    "the timer is broken",
    "time flies",
    "set an alrm for 7am tmrw",
    "set a tiemr for three quarters of an hour",
    "whats on my calender tmrw",
    "remind me 2nite at 8 to lock the shed",
    "u ok? I was thinking about ur trip",
    "cancle my alarm",
    "Hey, don’t let me forget about the bins tonight",
    "I need a reminder to call the garage",
    "wats on my schedule tmrw",
    "whats next on my calendar today",
    "can you set a reminder about the bins at 8pm",
]
# Real tasks round 3: a reminder order after another order reads from its own clause.
REMINDERS += [
    "add milk and bread to the shopping list and remind me at five to pick up the kids",
    "find a pharmacy near me and then remind me in an hour to take my meds",
    # Held-out review (made up): the reminder's own clause carries its own time, so the alarm's time stays the alarm's.
    "set an alarm for 6:10am and remind me at 9am tomorrow to call the plumber",
    "start a timer for 12 minutes and then remind me in two hours to feed the cat",
    # Review-48 (made up): an alarm or timer order after the reminder is its own; the reminder keeps its clause.
    "remind me at 5 to call mom and set an alarm at 6am",
    "remind me at 5pm to stretch and set an alarm for 6am tomorrow",
    "remind me at 4 to check the 20 minute timer and the oven",
    # Review-48 (made up): minutes to or past the hour, "from now", and a bare clock time after the order.
    "remind me at ten to seven to call Jo",
    "remind me at twenty past six to stretch",
    "remind me at 10 to 12 to eat",
    "remind me at ten to call Jo",
    "remind me 20 minutes from now to stir",
    "remind me 6:20pm tmrw to call Jo",
    "remind me 6:20 tmrw to call Jo",
    # review-48 re-check: the split only before a real order; zero-padded hours; spans; compact clocks
    "remind me at 5 to buy timers and alarms",
    "remind me at 5 to buy batteries and an alarm clock",
    "remind me at 5 to wash the car and a timer",
    "remind me at 5 to call Sam and set an alarm for tomorrow",
    "remind me at 5 to stretch and start a 10 minute timer",
    "remind me at 5 to stretch and wake me at 6",
    "remind me at 07:00 to stretch",
    "remind me at 09:15 to call Jo",
    "remind me at 0630 to run",
    "remind me at 630am to run",
    "remind me at 1230pm to eat",
    "remind me in 1 hour 30 minutes to stir",
    "remind me in an hour and 15 minutes to stir",
    "remind me in 2 and a half hours to stir",
    "remind me in 1h30 to stir",
    "call the vet tomorrow and remind me at 4 to buy dog food",
    "I'm so tired and remind me at 9 to rest",
]
REMINDERS += [t for t in SPOKEN if "remind" in t.lower() or "forget" in t.lower() or "nudge" in t.lower() or "remember" in t.lower()]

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
        "spoken_forms": [{"text": t, "canon": spoken_forms.canon(t)} for t in SPOKEN],
        "ask_back_cannot": reminders.ASK_BACK_CANNOT,
        "ask_backs": [ask_back_vector(t, now, zone) for now, zone in CLOCKS for t in ASK_BACKS],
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
