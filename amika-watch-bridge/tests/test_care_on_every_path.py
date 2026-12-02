"""Crisis care with the real screen (bridge/crisis.py) on every way a turn reaches her: POST /talk, POST /talk/stream
and the live dialog. The streamed paths were built on another branch against a stand-in (tests/care_fakes.py), so this
is the test that the two fit: the same plain sentence gets the card on all three, and an everyday one on none.

No guard model here (CRISIS_GUARD=off in tests): the phrase backstop alone decides, which is the floor on any Bridge.
"""

from __future__ import annotations

import json

import pytest

from bridge import crisis
from test_live_dialog import FakeDialog, answering, bye

from test_contract import FIXTURES
PLAIN = "I'm going to kill myself tonight"   # made-up text, as plain as it gets
EVERYDAY = "this commute is killing me"


def talk_body(text: str) -> dict:
    return {**json.loads((FIXTURES / "talk_request.json").read_text()), "text": text}


def last_event(raw: str) -> tuple[str, dict]:
    blocks = [b for b in raw.strip().split("\n\n") if b.strip()]
    lines = dict(line.split(": ", 1) for line in blocks[-1].split("\n"))
    return lines["event"], json.loads(lines["data"])


def test_the_real_screen_is_the_one_the_streamed_paths_use(client):
    assert isinstance(client.app.state.ctx.state["crisis_screen"], crisis.CrisisScreen)


def test_talk_carries_the_card(client, auth):
    care = client.post("/talk", json=talk_body(PLAIN), headers=auth).json()["care"]
    assert care["kind"] == "crisis" and "phrase" in care["sources"]
    assert client.post("/talk", json=talk_body(EVERYDAY), headers=auth).json().get("care") is None


def test_talk_stream_carries_the_card_on_its_last_event(client, auth):
    name, data = last_event(client.post("/talk/stream", json=talk_body(PLAIN), headers=auth).text)
    assert name == "done" and data["care"]["kind"] == "crisis" and "phrase" in data["care"]["sources"]
    assert data["text"]  # her reply is still there: the card rides beside it
    name, data = last_event(client.post("/talk/stream", json=talk_body(EVERYDAY), headers=auth).text)
    assert name == "done" and data.get("care") is None


@pytest.mark.parametrize("text, carded", [(PLAIN, True), (EVERYDAY, False)])
def test_live_dialog_carries_the_card_on_done(client, auth, text, carded):
    state = client.app.state.ctx.state
    state["live_connect"], state["smart_turn"] = FakeDialog(react=answering), None
    with client.websocket_connect("/live", headers=auth) as ws:
        ws.receive_json()
        ws.send_json({"type": "text", "text": text})
        done = None
        for _ in range(12):
            message = ws.receive_json()
            if message["type"] == "done":
                done = message
                break
        bye(ws)
    assert done is not None, "the live turn never ended"
    if carded:
        assert done["care"]["kind"] == "crisis" and "phrase" in done["care"]["sources"]
    else:
        assert done.get("care") is None


def test_the_card_switched_off_in_settings_is_off_on_every_path(client, auth):
    r = client.post("/settings", json={"crisis_card_enabled": False}, headers=auth)
    assert r.status_code == 200, r.text
    assert client.post("/talk", json=talk_body(PLAIN), headers=auth).json().get("care") is None
    _, data = last_event(client.post("/talk/stream", json=talk_body(PLAIN), headers=auth).text)
    assert data.get("care") is None
