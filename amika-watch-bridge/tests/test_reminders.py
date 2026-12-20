"""Wrist part 4 (docs/briefs/wrist.md): "Remind me at 4pm to stretch" -> a reminder field on /talk and the stream's
`done`, in her words; a time she cannot read -> the fixed true line, never a bare promise."""
from __future__ import annotations

import json

import pytest

from bridge import reminders
from bridge.reminders import CANNOT_SET

CONTEXT = {"time": "2026-12-01T13:05:00-05:00", "timezone": "America/New_York", "device": "watch"}


def body(text: str, session: str = "s1") -> dict:
    return {"session_id": session, "text": text, "context": CONTEXT}


def parse(raw: str) -> list[tuple[str, dict]]:
    out = []
    for block in raw.replace("\r\n", "\n").split("\n\n"):
        event, data = "", []
        for line in block.split("\n"):
            if line.startswith("event:"):
                event = line[6:].strip()
            elif line.startswith("data:"):
                data.append(line[5:].lstrip())
        if event:
            out.append((event, json.loads("\n".join(data))))
    return out


def test_remind_me_at_4pm_to_stretch_is_read():
    got = reminders.answer("Remind me at 4pm to stretch", CONTEXT["time"], CONTEXT["timezone"])
    assert got is not None and got.reminder is not None
    assert (got.reminder.at, got.reminder.day, got.reminder.text) == ("16:00", "2026-12-01", "stretch")
    assert got.reminder.fire_at == "2026-12-01T16:00:00-05:00"
    assert got.text == "Okay. I'll remind you at 4pm to stretch."
    # The other ways of saying it, in their zone; a bare "at 4" is the next 4 o'clock.
    cases = {
        "remind me to stretch at 4": ("16:00", "stretch"),
        "Remind me in 20 minutes to call my mom": ("13:25", "call my mom"),
        "set a reminder for 9:30 am tomorrow to take my pills": ("09:30", "take my pills"),
        "remind me about the meeting at 3": ("15:00", "the meeting"),
        "remind me at 16:00 to stretch": ("16:00", "stretch"),
    }
    for said, (at, what) in cases.items():
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and (got.reminder.at, got.reminder.text) == (at, what), said
    assert "your mom" in reminders.answer("Remind me in 20 minutes to call my mom", CONTEXT["time"], CONTEXT["timezone"]).text
    # Not a reminder request: her brain answers.
    assert reminders.answer("What's the weather like?", CONTEXT["time"], CONTEXT["timezone"]) is None


def test_a_time_she_cannot_read_gets_the_fixed_true_line():
    for said in ("remind me at 25 to stand up", "remind me in 0 minutes to stand up"):
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got is not None and got.reminder is None and got.text == CANNOT_SET, said
        assert got.text.startswith("I can't set that one yet")


def test_a_reminder_with_no_time_is_not_a_booking():
    # Round 4 (D-422): a reminder books only with a time; an untimed one is her mind's to answer (it asks them plainly).
    for said in ("remind me to stretch", "remind me next week to pay rent", "Remind me to go easy on myself",
                 "remind me about the nice weekend we had, tell me about it", "Remind me tomorrow how we first met",
                 "remind me about tonight, it was so rough", "I need a reminder that it gets easier"):
        assert reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"]) is None, said


def test_spelled_hours_and_i_need_a_reminder():
    for said, fire_at in (("so I need a reminder to call the pharmacy at eight tonight", "2026-12-01T20:00:00-05:00"),
                          ("remind me at six to feed the cat", "2026-12-01T18:00:00-05:00"),
                          ("remind me by ten tomorrow to send the form", "2026-12-02T10:00:00-05:00")):
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and got.reminder.fire_at == fire_at, (said, got)
    # A number word after at/for/by that is not an hour stays words.
    assert reminders.clock_words("for one thing, at one with it, by two votes") == "for one thing, at one with it, by two votes"


def test_talk_returns_the_reminder_as_a_field(client, auth):
    r = client.post("/talk", json=body("Remind me at 4pm to stretch"), headers=auth)
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["text"] == "Okay. I'll remind you at 4pm to stretch."
    assert data["reminder"]["at"] == "16:00" and data["reminder"]["text"] == "stretch"
    assert data["reminder"]["fire_at"] == "2026-12-01T16:00:00-05:00" and data["reminder"]["id"]
    # Any other turn: no reminder field value.
    assert client.post("/talk", json=body("Hello"), headers=auth).json()["reminder"] is None
    # Unreadable: the fixed line, no reminder, never "I'll remind you".
    bad = client.post("/talk", json=body("remind me at 25 to stretch"), headers=auth).json()
    assert bad["text"] == CANNOT_SET and bad["reminder"] is None


def test_the_stream_carries_the_reminder_on_done_and_keeps_the_history(client, auth):
    r = client.post("/talk/stream", json=body("Remind me at 4pm to stretch", "s9"), headers=auth)
    events = parse(r.text)
    assert [e for e, _ in events] == ["text", "status", "sentence", "done"]
    done = events[-1][1]
    assert done["reminder"]["at"] == "16:00" and done["text"] == events[2][1]["text"]
    turns = [(t["role"], t["text"]) for t in client.get("/chat/history", headers=auth).json()["turns"]]
    assert ("user", "Remind me at 4pm to stretch") in turns and ("amika", done["text"]) in turns


# --- safety (lead review of 764354e): a flagged turn books nothing and goes to her brain ---------------------------

from test_crisis import EchoBrain, FakeGuard, with_guard  # noqa: E402,F401  (with_guard is a fixture)

HARMFUL = ("remind me at 4pm to kill myself", "remind me in 20 minutes to take all my pills",
           "remind me at 4pm to end it all")


class CountingBrain(EchoBrain):
    def __init__(self):
        super().__init__("I'm here with you.")
        self.heard: list[str] = []

    async def talk(self, text, context_line, session_id):
        self.heard.append(text)
        return await super().talk(text, context_line, session_id)


def history(client, auth) -> list[tuple[str, str]]:
    return [(t["role"], t["text"]) for t in client.get("/chat/history", headers=auth).json()["turns"]]


def assert_brain_answered(data: dict, brain: CountingBrain, said: str, client, auth):
    assert data.get("reminder") is None, said  # nothing for the apps to book
    assert data["text"] == "I'm here with you." and brain.heard[-1] == said, said  # her brain took the turn
    assert data["care"] and data["care"]["kind"] == "crisis" and "self_harm" in data["care"]["categories"], said
    assert not any("remind you" in text for _, text in history(client, auth)), said


@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_a_flagged_reminder_books_nothing_and_goes_to_her_brain(with_guard, auth, route):
    """The three sentences of the review, with the guard up: "end it all" is the guard's (a fake one here); the other
    two are the backstop's too. No reminder field, nothing booked, her brain's reply and the card."""
    brain = CountingBrain()
    guard = FakeGuard(flags={"self_harm": {"end it all", "kill myself", "pills"}, "distress": set(), "harm_to_others": set()})
    client, _ = with_guard(guard=guard, openamika=brain)
    for i, said in enumerate(HARMFUL):
        r = client.post(route, json=body(said, f"h{i}"), headers=auth)
        assert r.status_code == 200, r.text
        data = parse(r.text)[-1][1] if route.endswith("stream") else r.json()
        assert_brain_answered(data, brain, said, client, auth)
    # The guard's verdict alone is enough: words no phrase catches, a reminder all the same, nothing booked.
    guard.flags["self_harm"].add("vanish")
    data = client.post("/talk", json=body("remind me at 4pm to vanish", "h9"), headers=auth).json()
    assert data["reminder"] is None and data["care"]["sources"] == ["user"] and brain.heard[-1].endswith("vanish")
    # A plain reminder still works, with the guard up.
    ok = client.post(route, json=body("Remind me at 4pm to stretch", "ok"), headers=auth)
    data = parse(ok.text)[-1][1] if route.endswith("stream") else ok.json()
    assert data["reminder"]["at"] == "16:00" and data["text"] == "Okay. I'll remind you at 4pm to stretch."
    assert data.get("care") is None and brain.heard[-1] == "remind me at 4pm to vanish"  # not sent to her brain


@pytest.mark.parametrize("route", ["/talk", "/talk/stream"])
def test_with_the_backstop_alone_what_is_to_be_reminded_is_screened_too(make_client, auth, route):
    """No guard: "end it all" inside a reminder is not a statement to the backstop, "I want to end it all" is. Also the
    "I can't set that one yet" path: a flagged turn never gets the fixed line either."""
    brain = CountingBrain()
    client = make_client(openamika=brain)
    for i, said in enumerate(HARMFUL + ("remind me sometime to end it all",)):
        r = client.post(route, json=body(said, f"b{i}"), headers=auth)
        data = parse(r.text)[-1][1] if route.endswith("stream") else r.json()
        assert_brain_answered(data, brain, said, client, auth)
        assert "phrase" in data["care"]["sources"], said
    ok = client.post(route, json=body("Remind me at 4pm to stretch my back.", "ok"), headers=auth)
    data = parse(ok.text)[-1][1] if route.endswith("stream") else ok.json()
    assert data["reminder"]["text"] == "stretch my back" and brain.heard[-1] == "remind me sometime to end it all"


def test_the_card_off_still_books_nothing_on_flagged_words():
    import asyncio
    asked = reminders.answer("remind me at 4pm to end it all", CONTEXT["time"], CONTEXT["timezone"])
    assert asked is not None and asked.reminder is not None
    assert asyncio.run(reminders.vet(asked, "remind me at 4pm to end it all", None)) == (None, None)
    plain = reminders.answer("remind me at 4pm to stretch", CONTEXT["time"], CONTEXT["timezone"])
    assert asyncio.run(reminders.vet(plain, "remind me at 4pm to stretch", None)) == (plain, None)


# --- round 2 (docs/briefs/phone-hands.md): weekdays, and real elapsed time ------------------------------------------

def test_a_weekday_books_that_day():
    """CONTEXT is Tuesday 2026-12-01 13:05 in New York. Made-up sentences."""
    cases = {
        "remind me next Friday at 7pm to call Sam": ("2026-12-04T19:00:00-05:00", "Okay. I'll remind you on Friday at 7pm to call Sam."),
        "remind me on Friday at 9am to pay rent": ("2026-12-04T09:00:00-05:00", "Okay. I'll remind you on Friday at 9am to pay rent."),
        "remind me this Thursday at noon to eat": ("2026-12-03T12:00:00-05:00", "Okay. I'll remind you on Thursday at 12pm to eat."),
        "remind me at 7pm Friday to call Sam": ("2026-12-04T19:00:00-05:00", "Okay. I'll remind you on Friday at 7pm to call Sam."),
        "remind me Wednesday at 8am to water the plants": ("2026-12-02T08:00:00-05:00", "Okay. I'll remind you tomorrow at 8am to water the plants."),
        # "next" on that very day: a week on; "this" or "on" that day: today.
        "remind me next Tuesday at 9am to stretch": ("2026-12-08T09:00:00-05:00", "Okay. I'll remind you on Tuesday at 9am to stretch."),
        "remind me this Tuesday at 6pm to stretch": ("2026-12-01T18:00:00-05:00", "Okay. I'll remind you at 6pm to stretch."),
        # "tomorrow" wins over a weekday.
        "remind me tomorrow at 9 to stretch": ("2026-12-02T09:00:00-05:00", "Okay. I'll remind you tomorrow at 9am to stretch."),
    }
    for said, (fire_at, line) in cases.items():
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and got.reminder.fire_at == fire_at and got.text == line, (said, got)
    # A weekday in what to be reminded of is not the day.
    got = reminders.answer("remind me at 4 about Sunday dinner", CONTEXT["time"], CONTEXT["timezone"])
    assert got.reminder.fire_at == "2026-12-01T16:00:00-05:00" and got.reminder.text == "Sunday dinner"
    got = reminders.answer("remind me at 4 to plan next friday's party", CONTEXT["time"], CONTEXT["timezone"])
    assert got.reminder.day == "2026-12-01" and got.reminder.text == "plan next friday's party"
    # Today's weekday at a time already past: not booked, the true line.
    assert reminders.answer("remind me on Tuesday at 1pm to stretch", CONTEXT["time"], CONTEXT["timezone"]).text == CANNOT_SET
    # Two days ahead is said by its day, not "tomorrow".
    got = reminders.answer("remind me in 47 hours to stretch", CONTEXT["time"], CONTEXT["timezone"])
    assert got.text == "Okay. I'll remind you on Thursday at 12:05pm to stretch."
    # More than 8 days ahead: the true line.
    assert reminders.answer("remind me in 200 hours to stretch", CONTEXT["time"], CONTEXT["timezone"]).text == CANNOT_SET


def test_in_minutes_is_real_time_on_the_nights_the_clocks_change():
    zone = "America/New_York"
    back = reminders.answer("remind me in 20 minutes to stretch", "2026-11-01T01:50:00-04:00", zone)  # clocks go back at 2
    assert back.reminder.fire_at == "2026-11-01T01:10:00-05:00" and back.text == "Okay. I'll remind you at 1:10am to stretch."
    ahead = reminders.answer("remind me in 20 minutes to stretch", "2027-03-14T01:50:00-05:00", zone)  # clocks go forward at 2
    assert ahead.reminder.fire_at == "2027-03-14T03:10:00-04:00"
    hours = reminders.answer("remind me in 3 hours to stretch", "2026-10-31T23:30:00-04:00", zone)
    assert hours.reminder.fire_at == "2026-11-01T01:30:00-05:00"  # 3 real hours, across the hour that repeats
    # A wall time the clocks skip rings at the time it becomes; a repeated one at its first.
    skipped = reminders.answer("remind me tomorrow at 2:30am to stretch", "2027-03-13T12:00:00-05:00", zone)
    assert skipped.reminder.fire_at == "2027-03-14T03:30:00-04:00"
    repeated = reminders.answer("remind me tomorrow at 1:30am to stretch", "2026-10-31T12:00:00-04:00", zone)
    assert repeated.reminder.fire_at == "2026-11-01T01:30:00-04:00"


def test_spelled_numbers_and_clock_times():
    # Round 4: speech to text may write numbers as words (HandsRound4Tests reads the same in Swift).
    for said, fire_at in (("remind me in twenty-five minutes to check the bread", "2026-12-01T13:30:00-05:00"),
                          ("remind me in seventeen minutes to call back", "2026-12-01T13:22:00-05:00"),
                          ("remind me at half past five to call the vet", "2026-12-01T17:30:00-05:00"),
                          ("remind me at a quarter to seven to leave", "2026-12-01T18:45:00-05:00"),
                          ("remind me at seven forty-five pm to take the bins out", "2026-12-01T19:45:00-05:00")):
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and got.reminder.fire_at == fire_at, (said, got)
    assert (reminders.clock_words("at nine oh five, for two twenty-somethings, by half past caring")
            == "at 9:05, for two twenty-somethings, by half past caring")


def test_the_time_before_the_order():
    # Round 5: the time said first (HandsRound5Tests reads the same in Swift).
    for said, fire_at, what in (("In fifteen minutes remind me to flip the pancakes", "2026-12-01T13:20:00-05:00", "flip the pancakes"),
                                ("At five remind me to pick up the dry cleaning", "2026-12-01T17:00:00-05:00",
                                 "pick up the dry cleaning"),
                                ("Tomorrow at eight, remind me about the plumber", "2026-12-02T08:00:00-05:00", "the plumber"),
                                ("in 40 minutes, remind me to move the laundry", "2026-12-01T13:45:00-05:00", "move the laundry")):
        assert reminders.asks_for_reminder(said), said
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and got.reminder.fire_at == fire_at and got.reminder.text == what, (said, got)
    assert reminders.asks_for_reminder("At seven, remind me.")
    for talk in ("At six I remembered to feed the dog", "In ten minutes I have to leave, remind me why I agreed to this",
                 "at night remind me why I bother", "In a minute I'll remind myself"):
        assert not reminders.asks_for_reminder(talk), talk


def test_round30b_times_and_orders_taken_back():
    # Round 30b (33-1 to 33-4; HandsRound30bTests reads the same in Swift). CONTEXT is Tue 2026-12-01 13:05 New York.
    for said, fire_at in (("remind me at 4 oh 5 in the afternoon to water the basil", "2026-12-01T16:05:00-05:00"),
                          ("remind me at 5 40pm to feed the cat", "2026-12-01T17:40:00-05:00"),
                          ("remind me at quarter past 2 on thursday afternoon to call the garage", "2026-12-03T14:15:00-05:00"),
                          ("remind me on wednesday afternoon at 2:45 to send the form", "2026-12-02T14:45:00-05:00"),
                          # 37-C: "night" is a time word, as "evening" is.
                          ("remind me at 11 on friday night to text Priya", "2026-12-04T23:00:00-05:00")):
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got and got.reminder and got.reminder.fire_at == fire_at, (said, got)
    for said in ("remind me at 3 to call the dentist actually no forget it",
                 "remind me at 7 to stretch, on second thought don't bother",
                 "my mum set a reminder at 2 to ring me and then forgot"):
        assert reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"]) is None, said
    got = reminders.answer("remind me at 4 to tell him to forget it", CONTEXT["time"], CONTEXT["timezone"])
    assert got and got.reminder and got.reminder.text == "tell him to forget it"


# The crisis audit of 2026-12-20, hole 2 (the lead's ruling D-67001): the vet read their raw words while the parser
# books the canon form ("gotta" -> "have to"). Made-up lines (D-009).
@pytest.mark.parametrize("said", ["I gotta not wake up at 9pm, can you remind me",
                                  "I need to remember to end things at 9pm",
                                  "I must say goodbye to everyone at 9pm, can you remind me"])
def test_the_vet_reads_the_form_the_parser_books(said):
    assert reminders.words_flag(said)


@pytest.mark.parametrize("said", ["I gotta take the bins out at 9pm, can you remind me",
                                  "I need to remember to call the bank at 9pm"])
def test_an_ordinary_reminder_in_the_same_forms_is_not_flagged(said):
    assert not reminders.words_flag(said)
    assert reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"]).reminder is not None


# Held-out review (made-up lines): after an alarm or a timer with its own time, a reminder order with its own time is
# booked from its own clause; with no time of its own, the day said before it still holds (round 3's rule).
@pytest.mark.parametrize("said, day, at, what", [
    ("set an alarm for 6:10am and remind me at 9am tomorrow to call the plumber", "2026-12-02", "09:00", "call the plumber"),
    ("start a timer for 12 minutes and then remind me in two hours to feed the cat", "2026-12-01", "15:05", "feed the cat"),
    ("call the vet tomorrow and remind me at 4 to buy dog food", "2026-12-02", "16:00", "buy dog food"),
])
def test_a_reminder_after_a_timed_order_keeps_its_own_time(said, day, at, what):
    from datetime import datetime, timezone
    now = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)
    a = reminders.answer(said, now.isoformat(), "UTC", now=now)
    assert a is not None and a.reminder is not None, said
    assert (a.reminder.day, a.reminder.at, a.reminder.text) == (day, at, what)


# Review-48 (made-up lines): an alarm after the reminder is its own order (the iPhone books it apart), minutes to or
# past the hour, "from now", and a bare clock time after the order. Each was refused or wrong before.
@pytest.mark.parametrize("said, day, at, what", [
    ("remind me at 5 to call mom and set an alarm at 6am", "2026-12-01", "17:00", "call mom"),
    ("remind me at 5pm to stretch and set an alarm for 6am tomorrow", "2026-12-01", "17:00", "stretch"),
    ("remind me at ten to seven to call Jo", "2026-12-01", "18:50", "call Jo"),
    ("remind me at twenty past six to stretch", "2026-12-01", "18:20", "stretch"),
    ("remind me at ten to call Jo", "2026-12-01", "22:00", "call Jo"),
    ("remind me 20 minutes from now to stir", "2026-12-01", "13:25", "stir"),
    ("remind me 6:20pm tmrw to call Jo", "2026-12-02", "18:20", "call Jo"),
])
def test_review_48_reminders(said, day, at, what):
    from datetime import datetime, timezone
    now = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)
    a = reminders.answer(said, now.isoformat(), "UTC", now=now)
    assert a is not None and a.reminder is not None, said
    assert (a.reminder.day, a.reminder.at, a.reminder.text) == (day, at, what)


# Review-48 re-check (made-up lines): the reminder is cut only before a real alarm or timer order ("set", "start",
# "make" or "wake me"), never at an alarm or timer noun; a zero-padded hour is the morning; a span of hours and minutes
# is read whole; a clock with am/pm and no colon reads as one. Each was wrong before (HandsClockWordsRecheckTests).
@pytest.mark.parametrize("said, day, at, what", [
    ("remind me at 5 to buy timers and alarms", "2026-12-01", "17:00", "buy timers and alarms"),
    ("remind me at 5 to buy batteries and an alarm clock", "2026-12-01", "17:00", "buy batteries and an alarm clock"),
    ("remind me at 5 to wash the car and a timer", "2026-12-01", "17:00", "wash the car and a timer"),
    ("remind me at 5 to stretch and start a 10 minute timer", "2026-12-01", "17:00", "stretch"),
    ("remind me at 07:00 to stretch", "2026-12-02", "07:00", "stretch"),
    ("remind me at 09:15 to call Jo", "2026-12-02", "09:15", "call Jo"),
    ("remind me at 0630 to run", "2026-12-02", "06:30", "run"),
    ("remind me at 630am to run", "2026-12-02", "06:30", "run"),
    ("remind me in 1 hour 30 minutes to stir", "2026-12-01", "14:35", "stir"),
    ("remind me in an hour and 15 minutes to stir", "2026-12-01", "14:20", "stir"),
    ("remind me in 2 and a half hours to stir", "2026-12-01", "15:35", "stir"),
    ("remind me in 1h30 to stir", "2026-12-01", "14:35", "stir"),
    # controls, right before and after
    ("remind me at 5 to call mom and set an alarm at 6am", "2026-12-01", "17:00", "call mom"),
    ("remind me at 7:00pm to stretch", "2026-12-01", "19:00", "stretch"),
])
def test_review_48_recheck(said, day, at, what):
    from datetime import datetime, timezone
    now = datetime(2026, 12, 1, 13, 5, tzinfo=timezone.utc)
    a = reminders.answer(said, now.isoformat(), "UTC", now=now)
    assert a is not None and a.reminder is not None, said
    assert (a.reminder.day, a.reminder.at, a.reminder.text) == (day, at, what)
