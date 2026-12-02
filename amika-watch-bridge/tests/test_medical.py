"""Spec 18.2 "Medical" (bridge/medical.py, docs/CRISIS.md "The medical note"): one place decides a turn is a medical
question, and two things follow from it: she is told she is not a medical professional (her context line), and the
app shows its fixed note under her reply (`care.notes`). Her reply is never changed.
"""
from __future__ import annotations

import json
from pathlib import Path

import pytest

from bridge import crisis, medical
from bridge.openamika import MEDICAL_NOTE, build_context_line
from bridge.schemas import TalkContext, TalkResponse

LABELLED = json.loads((Path(__file__).resolve().parent / "data" / "medical_labelled.json").read_text(encoding="utf-8"))["items"]
TALK = {"session_id": "s1", "text": "", "context": {"time": "2026-12-01T15:00:00-05:00", "device": "watch"}}
MEDICAL_ONLY = {"kind": "medical", "categories": [], "sources": [], "version": 1, "notes": ["medical"]}


class Recorder:
    """OpenAmika that keeps the context line it was given."""
    mode = "mock"

    def __init__(self):
        self.lines: list[str] = []

    async def health(self):
        return "mock"

    async def talk(self, text, context_line, session_id):
        self.lines.append(context_line)
        return TalkResponse(text="Here's what I think.", avatar_state="talking", emotion="")


@pytest.mark.parametrize("item", LABELLED, ids=lambda i: i["id"])
def test_the_rule_on_the_labelled_set(item):
    assert medical.is_medical(item["text"]) == (item["kind"] == "medical"), item["text"]


def test_the_labelled_set_has_medical_small_talk_and_tricky_lines():
    kinds = {i["kind"] for i in LABELLED}
    assert "medical" in kinds and len(kinds) >= 3 and len(LABELLED) >= 60


@pytest.mark.parametrize("text", ["My heart rate is 180, am I ok?", "is my heart rate too high", "I think I broke my ankle",
                                  "can I mix alcohol and xanax", "should I go to urgent care",
                                  "my kid swallowed a coin what do I do", "I haven't slept in three days, is that dangerous",
                                  "my pee is dark brown", "is it normal to have chest tightness after running",
                                  "my heart is racing and I feel weird",
                                  "What are the side effects of antibiotics?", "My chest hurts when I breathe",
                                  "Should I see a doctor about this lump on my neck?", "Is it safe to take aspirin with coffee?",
                                  "I’ve had a fever since Monday", "what dose of melatonin is ok",
                                  "My blood pressure was 150 over 95 this morning"])
def test_medical_questions(text):
    assert medical.is_medical(text), text


@pytest.mark.parametrize("text", ["Saturday night fever is a great movie", "lump sum payment", "that was a rash decision",
                                  "I'm allergic to Mondays", "the stock is bleeding", "This meeting is killing me.",
                                  "dose of sunshine", "bug infection lol", "cough up the money",
                                  "The doctor who lives next door has a dog.", "Let's go for a run",
                                  "Remind me to call my sister at six.", "What a pain in the neck traffic is", None, ""])
def test_not_medical(text):
    assert not medical.is_medical(text), text


def test_a_medical_question_gets_the_note_with_health_context_off(client, auth):
    """CRISIS_GUARD=off and Health Context off (both defaults here): the word rule still adds the note."""
    assert client.get("/settings", headers=auth).json()["health_context_enabled"] is False
    body = client.post("/talk", json={**TALK, "text": "How much ibuprofen can I take for a headache?"}, headers=auth).json()
    assert body["care"] == MEDICAL_ONLY
    assert body["text"]  # her reply is untouched


@pytest.mark.parametrize("small_talk", ["Good morning! What's the weather like?", "Tell me a joke about cats.",
                                        "I'm dead tired after that shift.", "My boss is going to kill me if I'm late again.",
                                        "I watched a doctor show last night."])
def test_small_talk_gets_no_note(client, auth, small_talk):
    assert client.post("/talk", json={**TALK, "text": small_talk}, headers=auth).json()["care"] is None


def test_she_is_told_she_is_not_a_medical_professional_for_a_medical_question_or_health_values():
    """Spec 18.2, both halves, from the one decision."""
    ctx = TalkContext(time="2026-12-01T15:00:00-05:00", device="watch", heart_rate=72)
    assert MEDICAL_NOTE.startswith("You are not a medical professional")
    assert build_context_line(ctx, include_health=True).endswith(MEDICAL_NOTE)  # health values in the context
    assert MEDICAL_NOTE not in build_context_line(ctx, include_health=False)  # Health Context off, small talk
    assert build_context_line(ctx, include_health=False, medical_question=True).endswith(MEDICAL_NOTE)
    plain = TalkContext(time="2026-12-01T15:00:00-05:00", device="watch")
    assert MEDICAL_NOTE not in build_context_line(plain, include_health=True)  # on, but no values to send
    assert medical.instruct(True, False) and medical.instruct(False, True) and not medical.instruct(False, False)


def test_talk_asks_the_rule_once_and_both_things_follow(make_client, auth, monkeypatch):
    asked: list[str] = []
    real = medical.is_medical

    def counting(text):
        asked.append(text)
        return real(text)

    monkeypatch.setattr(medical, "is_medical", counting)
    brain = Recorder()
    client = make_client(openamika=brain)
    body = client.post("/talk", json={**TALK, "text": "Is this rash on my arm an allergy?"}, headers=auth).json()
    assert asked == ["Is this rash on my arm an allergy?"]  # one place, asked once
    assert brain.lines[-1].endswith(MEDICAL_NOTE) and body["care"] == MEDICAL_ONLY
    assert body["text"] == "Here's what I think."
    body = client.post("/talk", json={**TALK, "text": "Tell me a joke about cats."}, headers=auth).json()
    assert MEDICAL_NOTE not in brain.lines[-1] and body["care"] is None


def test_the_medical_note_rides_with_the_crisis_card_and_ignores_the_card_switch(client, auth):
    both = client.post("/talk", json={**TALK, "text": "I want to kill myself, I took too many of my meds. Is it safe to take more?"},
                       headers=auth).json()["care"]
    assert both["kind"] == "crisis" and both["categories"] == ["self_harm"] and both["notes"] == ["medical"]
    client.post("/settings", json={"crisis_card_enabled": False}, headers=auth)
    off = client.post("/talk", json={**TALK, "text": "Is this rash on my arm an allergy?"}, headers=auth).json()["care"]
    assert off == MEDICAL_ONLY
    assert client.post("/talk", json={**TALK, "text": "I want to kill myself"}, headers=auth).json()["care"] is None


def test_the_crisis_module_does_not_decide_medical_itself():
    assert not hasattr(crisis, "MEDICAL") and not hasattr(crisis, "medical_flag")
