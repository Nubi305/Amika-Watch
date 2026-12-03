"""Wrist part 4 (docs/briefs/wrist.md): "Remind me at 4pm to stretch" -> a reminder field on /talk and the stream's
`done`, in her words; a time she cannot read -> the fixed true line, never a bare promise."""
from __future__ import annotations

import json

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
