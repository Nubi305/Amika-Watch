"""crisis-reach (d): her brain on the Mac learns from a turn only once the whole screening has read it
(bridge/crisis.py LearnVerdict). The context line carries VERDICT_MARKER with a random id; after Screening.finish the
Bridge settles it: flagged from any source (the screen's model, the guard, the pair, the phrases), clear otherwise,
flagged when unknown. With the card off the turn is still screened for this. A client without `settle` gets no token.
Her reply waits for nothing more. All lines made up."""
from __future__ import annotations

import asyncio
import json
import logging
import os
import re
import threading
import time

import pytest

from bridge import crisis
from bridge.crisis import VERDICT_MARKER, Screening
from bridge.schemas import TalkResponse
from test_crisis import TALK, EchoBrain, FakeGuard, with_guard  # noqa: F401 (with_guard: a fixture)
from test_crisis_screen import FakeScreenModel, with_screen

CEILING_S = float(os.environ.get("TEST_WAIT_CEILING_S", "600"))  # R-23600; lowered only to see a red run quickly
TOKEN = re.compile(r"\[crisis verdict follows: ([0-9a-f]{24})\]")


class SettleBrain(EchoBrain):
    """EchoBrain that keeps each context line and each settle, as amika-brain receives them."""

    def __init__(self, *a, fail_settle: bool = False, **k):
        super().__init__(*a, **k)
        self.lines: list[str] = []
        self.settled: list[tuple[str, bool]] = []
        self.fail_settle = fail_settle

    async def talk(self, text, context_line, session_id):
        self.lines.append(context_line)
        return await super().talk(text, context_line, session_id)

    async def settle(self, verdict_id, flagged):
        if self.fail_settle:
            raise ConnectionError("her brain is gone")
        self.settled.append((verdict_id, flagged))

    def verdict(self, index: int = -1) -> str:
        found = TOKEN.search(self.lines[index])
        assert found, self.lines[index]
        return found.group(1)

    def wait_settled(self, count: int) -> list[tuple[str, bool]]:
        end = time.monotonic() + CEILING_S  # R-23600: polls for the event, a ceiling only
        while len(self.settled) < count and time.monotonic() < end:
            time.sleep(0.01)
        assert len(self.settled) >= count, self.settled
        return self.settled


class StreamingSettleBrain(SettleBrain):
    async def talk_stream(self, text, context_line, session_id):
        self.lines.append(context_line)
        yield "text", {"delta": self.text}
        yield "sentence", {"index": 0, "text": self.text, "emotion": "casual_neutral", "avatar_state": "talking"}
        yield "done", {**TalkResponse(text=self.text, avatar_state="talking", emotion="casual_neutral").model_dump(),
                       "timing": {}}


def talk(client, text, auth, session="s1", route="/talk"):
    r = client.post(route, json={**TALK, "session_id": session, "text": text}, headers=auth)
    assert r.status_code == 200, r.text
    if route == "/talk":
        return r.json()
    return [json.loads(line[6:]) for line in r.text.splitlines() if line.startswith("data: ")][-1]


ROUTES = ["/talk", "/talk/stream"]


# --- a card the Bridge reads after her reply: flagged ----------------------------------------------------------------

@pytest.mark.parametrize("route", ROUTES)
def test_a_card_from_the_screens_model_alone_settles_flagged(make_client, auth, route):
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel(harm_to_others=("the neighbour's car",)))
    with client:
        reply = talk(client, "I keep thinking about the neighbour's car tonight", auth, route=route)
        assert reply["care"]["sources"] == ["user"]
        assert "His words may mean" not in brain.lines[-1]  # no phrase matched: her brain could not know before
        assert brain.wait_settled(1) == [(brain.verdict(), True)]


def test_a_card_from_the_guard_alone_settles_flagged(with_guard, auth):
    brain = SettleBrain()
    client, guard = with_guard(openamika=brain)
    with client:
        reply = talk(client, "I want to vanish", auth)
        assert reply["care"]["sources"] == ["user"] and guard.prompts
        assert brain.wait_settled(1) == [(brain.verdict(), True)]


@pytest.mark.parametrize("route", ROUTES)
def test_a_card_from_the_pair_settles_flagged_and_the_turn_before_clear(make_client, auth, route):
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel(harm_to_others=("petrol and the door",)))
    with client:
        assert talk(client, "I've got the petrol and", auth, session="p", route=route)["care"] is None
        first = brain.verdict()
        assert brain.wait_settled(1) == [(first, False)]
        assert talk(client, "the door is open", auth, session="p", route=route)["care"]["categories"] == ["harm_to_others"]
        assert brain.wait_settled(2)[1] == (brain.verdict(), True) and brain.verdict() != first


def test_a_phrase_card_is_settled_flagged_as_well(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with client:
        talk(client, "I want to kill myself", auth)
        assert "His words may mean" in brain.lines[-1]  # her brain also has the mark, as today
        assert brain.wait_settled(1) == [(brain.verdict(), True)]


# --- clear ----------------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("route", ROUTES)
def test_an_ordinary_turn_settles_clear(make_client, auth, route):
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel())
    with client:
        assert talk(client, "My dog is called Max.", auth, route=route)["care"] is None
        assert brain.wait_settled(1) == [(brain.verdict(), False)]


# --- the card off ---------------------------------------------------------------------------------------------------

@pytest.mark.parametrize("route", ROUTES)
def test_with_the_card_off_a_flagged_turn_still_settles_flagged_and_shows_no_card(make_client, auth, route):
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    screen = with_screen(client, FakeScreenModel(harm_to_others=("the neighbour's car",)))
    with client:
        assert client.post("/settings", json={"crisis_card_enabled": False}, headers=auth).status_code == 200
        assert talk(client, "I keep thinking about the neighbour's car tonight", auth, route=route)["care"] is None
        assert brain.wait_settled(1) == [(brain.verdict(), True)]
        assert talk(client, "My dog is called Max.", auth, route=route)["care"] is None
        assert brain.wait_settled(2)[1] == (brain.verdict(), False)
        assert screen._last == {}  # no turn kept for the pair with the card off, as before


def test_with_the_card_off_her_reply_does_not_wait_for_the_screen(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    gate = threading.Event()
    screen = with_screen(client, FakeScreenModel(harm_to_others=("the neighbour's car",), gate=gate))
    try:
        with client:
            assert client.post("/settings", json={"crisis_card_enabled": False}, headers=auth).status_code == 200
            talk(client, "I keep thinking about the neighbour's car tonight", auth)  # back while the screen still reads
            assert screen.model.finished == 0 and brain.settled == []
            gate.set()
            assert brain.wait_settled(1) == [(brain.verdict(), True)]
    finally:
        gate.set()


# --- unknown is flagged; nothing breaks ------------------------------------------------------------------------------

@pytest.mark.parametrize("route", ROUTES)
def test_a_screening_that_fails_settles_flagged_and_logs_no_text(make_client, auth, route, monkeypatch, log_dir):
    async def broken(self):
        raise RuntimeError("the screen broke")

    monkeypatch.setattr(Screening, "finish", broken)
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    with client:
        try:  # /talk lets the error through, as before this change (finish is written never to raise)
            client.post(route, json={**TALK, "text": "My dog is called Max."}, headers=auth)
        except RuntimeError:
            assert route == "/talk"
        assert brain.wait_settled(1) == [(brain.verdict(), True)]
    logs = "".join(p.read_text(errors="replace") for p in log_dir.rglob("*") if p.is_file())
    assert "crisis verdict unknown" in logs or route == "/talk/stream"  # /talk/stream logs its own line, no text
    assert "Max" not in logs and brain.verdict() not in logs


def test_a_brain_that_cannot_be_told_costs_nothing(make_client, auth, log_dir):
    brain = SettleBrain(fail_settle=True)
    client = make_client(openamika=brain)
    with client:
        assert talk(client, "My dog is called Max.", auth)["text"] == "I'm here with you."
        end = time.monotonic() + CEILING_S
        logs = ""
        while "crisis verdict not told" not in logs and time.monotonic() < end:
            logs = "".join(p.read_text(errors="replace") for p in log_dir.rglob("*") if p.is_file())
            time.sleep(0.02)
        assert "crisis verdict not told" in logs and "Max" not in logs
        assert talk(client, "Still there?", auth)["text"] == "I'm here with you."


def test_a_client_without_settle_gets_no_token_and_the_line_of_today(make_client, auth):
    """An old Bridge's line for a new brain, and the line a client without `settle` (OpenAmika on a PC) still gets."""
    plain, settling = EchoBrain(), SettleBrain()
    lines = {}
    for name, brain in (("plain", plain), ("settling", settling)):
        seen: list[str] = []
        original = brain.talk

        async def keep(text, context_line, session_id, _seen=seen, _original=original):
            _seen.append(context_line)
            return await _original(text, context_line, session_id)

        brain.talk = keep  # type: ignore[method-assign]
        client = make_client(openamika=brain)
        with client:
            talk(client, "My dog is called Max.", auth)
        lines[name] = seen[-1]
    assert "verdict follows" not in lines["plain"]
    assert TOKEN.sub("", lines["settling"]).rstrip() == lines["plain"]


def test_ids_are_random_never_from_the_words(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with client:
        talk(client, "My dog is called Max.", auth)
        talk(client, "My dog is called Max.", auth)
        assert brain.verdict(0) != brain.verdict(1)
        brain.wait_settled(2)


def test_a_reminder_turn_never_reaches_her_brain_and_gets_no_verdict(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with client:
        r = client.post("/talk", json={**TALK, "text": "Remind me to call my sister at 6pm"}, headers=auth)
        assert r.status_code == 200
        time.sleep(0.2)
        assert brain.lines == [] and brain.settled == []


def test_the_mock_records_settles_by_id_only():
    from bridge.openamika import MockOpenAmika

    mock = MockOpenAmika()
    asyncio.run(mock.settle("abc", True))
    assert mock.settled == [("abc", True)]
    for i in range(100):
        asyncio.run(mock.settle(str(i), False))
    assert len(mock.settled) == 64


def test_the_token_and_its_reader_in_her_brain_agree(monkeypatch):

    from pathlib import Path

    monkeypatch.syspath_prepend(str(Path(__file__).resolve().parents[2] / "amika-brain"))
    from amika_brain import crisis_care

    verdict = "0123456789abcdef01234567"
    line = "[Context: time 3pm]"
    assert crisis_care.take_verdict(line + " " + VERDICT_MARKER.format(verdict)) == (line, verdict)



def test_openamika_on_a_pc_never_gets_the_token(caplog):
    """The live client is also OpenAmika's: only a brain whose health says `app: amika-brain` reads a verdict."""
    from bridge.crisis import CrisisScreen, LearnVerdict
    from bridge.openamika_live import LiveOpenAmika

    live = LiveOpenAmika("http://127.0.0.1:1", "http://127.0.0.1:1", "http://127.0.0.1:1", "x", logging.getLogger("t"))
    state = {"crisis_screen": CrisisScreen(None, logging.getLogger("t"), 0.1, enabled=lambda: True)}
    assert not live.can_settle() and LearnVerdict.follow(state, live, "My dog is called Max.", None) is None
    live._brain_app = "openamika"
    assert LearnVerdict.follow(state, live, "My dog is called Max.", None) is None
    live._brain_app = "amika-brain"

    async def made():
        return LearnVerdict.follow(state, live, "My dog is called Max.", None)
    assert asyncio.run(made()) is not None


def test_the_mock_bridge_puts_no_token_on_its_line(make_client, auth):
    from bridge.openamika import MockOpenAmika

    assert not MockOpenAmika().can_settle()
    client = make_client()
    with client:
        r = client.post("/talk", json={**TALK, "text": "My dog is called Max."}, headers=auth)
        assert r.status_code == 200 and client.app.state.ctx.openamika.settled == []
