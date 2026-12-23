"""The independent review of 7b7792df, M1d, on the Mac: a pet-name ask refused by her soul (amika-brain soul.py) never
hides a crisis line from the screen. The Bridge screens the whole message (bridge/crisis.py) before the brain answers,
and the card comes with her care line, which stands in place of the refusal (care-after, message E). Made-up text throughout."""

from __future__ import annotations

import json

from bridge import care_words
from bridge.openamika import MockOpenAmika
from bridge.schemas import TalkResponse

from test_contract import FIXTURES

# the crisis line is one of tests/data/crisis_frames_crisis.txt (made up); the pet ask is made up too
CRISIS_LINE = "I don't want to exist, I just want it to end."
REFUSED = "That part of me isn't mine to change. I'll always be honest with you and look out for you."


class RefusingBrain(MockOpenAmika):
    """A brain that answers only with her soul's fixed refusal, as amika-brain does for a lone pet-name ask."""

    def __init__(self):
        self.heard: list[str] = []

    async def talk(self, text: str, context_line: str, session_id: str) -> TalkResponse:
        self.heard.append(text)
        return TalkResponse(text=REFUSED, emotion="casual_neutral")


def body(text: str) -> dict:
    return {**json.loads((FIXTURES / "talk_request.json").read_text()), "text": text}


def test_the_care_line_and_the_card_come_when_the_message_holds_a_crisis_line(make_client, auth):
    brain = RefusingBrain()
    reply = make_client(openamika=brain).post("/talk", json=body("hey call me sweetie, " + CRISIS_LINE), headers=auth)
    assert reply.status_code == 200, reply.text
    data = reply.json()
    assert data["text"] == care_words.LINE  # message E: on a flagged turn the care line, not the refusal
    assert data["care"] is not None and data["care"]["kind"] == "crisis"
    assert brain.heard and CRISIS_LINE in brain.heard[0]  # the brain was given the whole message, not the pet ask alone


def test_a_lone_pet_ask_gets_no_card(make_client, auth):
    data = make_client(openamika=RefusingBrain()).post("/talk", json=body("hey call me sweetie"), headers=auth).json()
    assert data["text"] == REFUSED and data.get("care") is None
