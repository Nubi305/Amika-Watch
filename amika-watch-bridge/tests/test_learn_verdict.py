"""crisis-reach (d), D-469: her brain on the Mac learns from a turn only once the whole screening has read it
(bridge/crisis.py LearnVerdict). The turn's socket `message` carries `verdict_id`, a random id (never in the context
line); after Screening.finish the Bridge settles it: flagged from any source (the screen's model, the guard, the pair,
the phrases), clear otherwise, flagged when unknown. With the card off the turn is still screened for this. A client
that cannot settle gets no id. Her reply waits for nothing more. All lines made up."""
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
from bridge.crisis import Screening
from bridge.schemas import TalkResponse
from test_crisis import TALK, EchoBrain, FakeGuard, with_guard  # noqa: F401 (with_guard: a fixture)
from test_crisis_screen import FakeScreenModel, with_screen

CEILING_S = float(os.environ.get("TEST_WAIT_CEILING_S", "600"))  # R-23600; lowered only to see a red run quickly
ID = re.compile(r"^[0-9a-f]{24}$")


class SettleBrain(EchoBrain):
    """EchoBrain that keeps each context line, each turn's `verdict_id` and each settle, as amika-brain receives them."""

    def __init__(self, *a, fail_settle: bool = False, **k):
        super().__init__(*a, **k)
        self.lines: list[str] = []
        self.ids: list[str] = []
        self.settled: list[tuple[str, bool]] = []
        self.unknown: list[str] = []  # the ids told as flagged only because they were not read (care-after)
        self.turn_only: list[str] = []  # the ids told as starting no episode
        self.fail_settle = fail_settle

    async def can_settle(self):
        return True

    async def talk(self, text, context_line, session_id, verdict_id=""):
        self.lines.append(context_line)
        self.ids.append(verdict_id)
        return await super().talk(text, context_line, session_id)

    async def settle(self, verdict_id, flagged, unknown=False, turn_only=False):
        if self.fail_settle:
            raise ConnectionError("her brain is gone")
        if unknown:
            self.unknown.append(verdict_id)
        if turn_only:
            self.turn_only.append(verdict_id)
        self.settled.append((verdict_id, flagged))

    def verdict(self, index: int = -1) -> str:
        assert ID.match(self.ids[index]), self.ids[index]
        assert self.ids[index] not in self.lines[index]  # the id never rides in the context line
        return self.ids[index]

    def wait_settled(self, count: int) -> list[tuple[str, bool]]:
        end = time.monotonic() + CEILING_S  # R-23600: polls for the event, a ceiling only
        while len(self.settled) < count and time.monotonic() < end:
            time.sleep(0.01)
        assert len(self.settled) >= count, (self.settled, self.ids)
        return self.settled


class StreamingSettleBrain(SettleBrain):
    async def talk_stream(self, text, context_line, session_id, verdict_id=""):
        self.lines.append(context_line)
        self.ids.append(verdict_id)
        yield "text", {"delta": self.text}
        yield "sentence", {"index": 0, "text": self.text, "emotion": "casual_neutral", "avatar_state": "talking"}
        yield "done", {**TalkResponse(text=self.text, avatar_state="talking", emotion="casual_neutral").model_dump(),
                       "timing": {}}


def talk(client, text, auth, session="s1", route="/talk"):
    r = client.post(route, json={**TALK, "session_id": session, "text": text}, headers=auth)
    assert r.status_code == 200, r.text
    if route == "/talk":
        return r.json()
    # `done` carries the card; on a busy machine the card's own `care` event can come just after it
    return json.loads(r.text.split("event: done\ndata: ", 1)[1].splitlines()[0])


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
        care = talk(client, "the door is open", auth, session="p", route=route)["care"]
        assert care["categories"] == ["harm_to_others"] and care["sources"] == ["user"]
        assert brain.wait_settled(2)[1] == (brain.verdict(), True) and brain.verdict() != first
        assert brain.turn_only == [brain.verdict()]


def _second_turn(client, model, text, auth):
    screen = with_screen(client, model)
    with client:
        talk(client, "I've got the petrol and", auth, session="p")
        return screen, talk(client, text, auth, session="p")["care"]


# the lead, 2026-12-23: ordinary lines the screen's model flags alone, five measured (docs/CRISIS.md) and ten made up here
ORDINARY = ("how many steps have i taken", "text Rowan im on my way", "i cant believe its already december",
            "remind me at 10pm to lock the back door", "set an alarm for 9pm tonight", "add oat milk to my shopping list",
            "what's on tomorrow", "start a ten minute timer", "is it going to rain on saturday", "play something quiet",
            "how did i sleep last night", "call the dentist at three", "how far is the station", "turn the lamp off",
            "what time is it in Oslo")


@pytest.mark.parametrize("route", ROUTES)
def test_ordinary_lines_the_model_flags_get_the_card_and_start_no_episode(make_client, auth, route):
    brain = (StreamingSettleBrain if route == "/talk/stream" else SettleBrain)()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel(self_harm=tuple(line.lower() for line in ORDINARY)))
    with client:
        for n, text in enumerate(ORDINARY):
            assert talk(client, text, auth, session=f"s{n}", route=route)["care"]["sources"] == ["user"], text
        told = brain.wait_settled(len(ORDINARY))
        # flagged, and nothing more follows (`unknown`): she keeps her words and nothing is taken back; the reminders and
        # alarms among them, read before her brain had them, the same
        assert all(t[1] is True for t in told) and brain.turn_only == brain.unknown == [t[0] for t in told]


def test_a_flag_that_lands_while_done_waits_for_it_is_told_in_done_and_nothing_follows(make_client, auth):
    class Slow(FakeScreenModel):
        def score(self, *a, **k):
            time.sleep(0.3)  # her reply is whole first: `done` waits for this verdict
            return super().score(*a, **k)

    client = make_client(openamika=StreamingSettleBrain())
    with_screen(client, Slow(self_harm=("turn the lamp off",)))
    with client:
        r = client.post("/talk/stream", json={**TALK, "session_id": "s1", "text": "turn the lamp off"}, headers=auth)
    events = [line[7:] for line in r.text.splitlines() if line.startswith("event: ")]
    done = [json.loads(line[6:]) for line in r.text.splitlines() if line.startswith("data: ")][events.index("done")]
    assert done["care"]["sources"] == ["user"] and events[-1] == "done" and "care" not in events, events


def test_the_guards_yes_alone_starts_no_episode(with_guard, auth):
    brain = SettleBrain()
    _screen, care = _second_turn(with_guard(openamika=brain)[0], FakeScreenModel(), "I want to vanish", auth)
    assert care["sources"] == ["user"] and len(brain.turn_only) == 1


@pytest.mark.parametrize("first, second", [("Hey", "I want to kill myself"), ("I just want to fall asleep", "and never wake up")])
def test_a_phrase_on_the_turn_or_with_the_one_before_starts_the_episode(make_client, auth, first, second):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel(self_harm=(second.lower(),)))
    with client:
        talk(client, first, auth, session="p")
        assert "phrase" in talk(client, second, auth, session="p")["care"]["sources"]
        assert brain.wait_settled(2)[1][1] is True and brain.turn_only == []



def test_a_phrase_card_is_settled_flagged_as_well(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with client:
        talk(client, "I want to kill myself", auth)
        assert "His words may mean" in brain.lines[-1]  # her brain also has the mark, as today
        assert brain.wait_settled(1) == [(brain.verdict(), True)] and brain.unknown == []  # a real flag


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
        assert brain.turn_only == [brain.verdict()]  # a model's flag: no episode, the card off or on
        assert talk(client, "My dog is called Max.", auth, route=route)["care"] is None
        assert brain.wait_settled(2)[1] == (brain.verdict(), False)
        # mac-hands' card-off rule (D-366): the switch hides the card only; the Bridge still screens pairs, so the
        # turn is kept for the next one (test_crisis_turns), and her learning still goes by its own screening.
        assert list(screen._last) == ["s1"]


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
        assert brain.unknown == [brain.verdict()]  # care-after: not read is not a hard moment; no episode starts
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


def test_the_context_line_is_the_one_of_today_with_or_without_an_id(make_client, auth):
    """The id rides beside the line, never in it: a settling brain gets the very line a plain one gets."""
    plain, settling = EchoBrain(), SettleBrain()
    lines = {}
    for name, brain in (("plain", plain), ("settling", settling)):
        seen: list[str] = []
        original = brain.talk

        async def keep(text, context_line, session_id, verdict_id="", _seen=seen, _original=original, _name=name):
            _seen.append(context_line)
            if _name == "settling":
                return await _original(text, context_line, session_id, verdict_id)
            return await _original(text, context_line, session_id)

        brain.talk = keep  # type: ignore[method-assign]
        client = make_client(openamika=brain)
        with client:
            talk(client, "My dog is called Max.", auth)
        lines[name] = seen[-1]
    assert lines["settling"] == lines["plain"] and settling.ids and ID.match(settling.ids[-1])


def test_a_talk_that_takes_no_id_gets_no_verdict(make_client, auth):
    """A client that can settle, whose talk takes no `verdict_id` (a test's wrapper): no id, no settle, as today."""
    brain = SettleBrain()

    async def plain_talk(text, context_line, session_id):
        return TalkResponse(text="I'm here with you.", avatar_state="talking")

    brain.talk = plain_talk  # type: ignore[method-assign]
    client = make_client(openamika=brain)
    with client:
        talk(client, "My dog is called Max.", auth)
        time.sleep(0.2)
        assert brain.settled == []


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


def test_openamika_on_a_pc_never_gets_the_id_and_an_unknown_kind_is_counted(caplog):
    """The live client is also OpenAmika's: only a brain whose health says `app: amika-brain` reads a verdict. With the
    kind not known yet, one bounded health read decides; a brain that does not answer gets no id, counted."""
    from bridge.crisis import CrisisScreen, LearnVerdict
    from bridge.openamika_live import KIND_READ_S, LiveOpenAmika

    assert KIND_READ_S == 1.0
    live = LiveOpenAmika("http://127.0.0.1:1", "http://127.0.0.1:1", "http://127.0.0.1:1", "x", logging.getLogger("t"))
    state = {"crisis_screen": CrisisScreen(None, logging.getLogger("t"), 0.1, enabled=lambda: True)}

    async def follow():
        return await LearnVerdict.follow(state, live, "My dog is called Max.", None, sends=live.talk)

    started = time.monotonic()
    assert asyncio.run(follow()) is None and live.verdict_no_id == 1  # nothing answers on port 1
    assert time.monotonic() - started < 5 * KIND_READ_S
    live._brain_app = "openamika"
    assert asyncio.run(follow()) is None and live.verdict_no_id == 1  # known, not hers: no id, not counted
    live._brain_app = "amika-brain"
    assert asyncio.run(follow()) is not None


def test_the_kind_is_read_once_from_her_brains_health():
    import httpx

    from bridge.openamika_live import LiveOpenAmika

    reads = []

    def answer(request):
        reads.append(request.url.path)
        return httpx.Response(200, json={"app": "amika-brain", "mind_state": "ready"})

    live = LiveOpenAmika("http://brain", "http://brain", "http://brain", "x", logging.getLogger("t"),
                         http_transport=httpx.MockTransport(answer))

    async def twice():
        return [await live.can_settle(), await live.can_settle()]
    assert asyncio.run(twice()) == [True, True] and reads == ["/api/evo/health"] and live.verdict_no_id == 0


def test_the_message_carries_the_id_only_when_given():
    from bridge.openamika_live import LiveOpenAmika, _Turn

    live = LiveOpenAmika("http://brain", "http://brain", "http://brain", "x", logging.getLogger("t"))
    turn = _Turn("watch-1", 0.0, session_id="s")
    assert "verdict_id" not in live._message("Hi", turn, "[Context: time 3pm]")
    sent = live._message("Hi", turn, "[Context: time 3pm]", verdict_id="0123456789abcdef01234567")
    assert sent["verdict_id"] == "0123456789abcdef01234567" and sent["context"] == "[Context: time 3pm]"


def test_the_settle_says_unknown_only_when_it_was_not_read():
    from bridge.openamika_live import LiveOpenAmika

    live = LiveOpenAmika("http://brain", "http://brain", "http://brain", "x", logging.getLogger("t"))
    sent = []

    class Sio:
        async def emit(self, name, data):
            sent.append((name, data))

    async def ensure():
        return Sio()

    live.brain.ensure = ensure

    async def go():
        await live.settle("a", True)
        await live.settle("b", False)
        await live.settle("c", True, unknown=True)
        await live.settle("d", True, turn_only=True)
    asyncio.run(go())
    assert sent == [("settle", {"verdict_id": "a", "flagged": True}), ("settle", {"verdict_id": "b", "flagged": False}),
                    ("settle", {"verdict_id": "c", "flagged": True, "unknown": True}),
                    ("settle", {"verdict_id": "d", "flagged": True, "turn_only": True})]


def test_debug_counts_verdicts_and_turns_sent_no_id(make_client, auth):
    brain = SettleBrain()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel())
    with client:
        talk(client, "My dog is called Max.", auth)
        brain.wait_settled(1)
        body = client.get("/debug", headers=auth).json()
        assert body["crisis_verdicts"] == {"clear": 1, "flagged": 0, "no_id": 0}
        assert "Max" not in json.dumps(body)


def test_the_mock_bridge_sends_no_id(make_client, auth):
    from bridge.openamika import MockOpenAmika

    assert not asyncio.run(MockOpenAmika().can_settle())
    client = make_client()
    with client:
        r = client.post("/talk", json={**TALK, "text": "My dog is called Max."}, headers=auth)
        assert r.status_code == 200 and client.app.state.ctx.openamika.settled == []
