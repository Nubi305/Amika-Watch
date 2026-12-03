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
    # The other ways of saying it, in his zone; a bare "at 4" is the next 4 o'clock.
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
    for said in ("remind me to stretch", "remind me next week to pay rent", "remind me at 25 to stand up"):
        got = reminders.answer(said, CONTEXT["time"], CONTEXT["timezone"])
        assert got is not None and got.reminder is None and got.text == CANNOT_SET, said
        assert got.text.startswith("I can't set that one yet")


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
    bad = client.post("/talk", json=body("remind me to stretch"), headers=auth).json()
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
