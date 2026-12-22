"""care-after M5: on a streamed turn the crisis card never waits for her reply (docs/briefs/care-after.md). Whatever
layer flags their words, the `care` event goes out at that moment: before anything of hers when the phrases flag them,
and in the middle of her reply when the screen model or the guard answers later, also with a brain that never ends. All
lines are made up; every wait is on an event, bounded at 600 s (R-97200)."""
from __future__ import annotations

import asyncio
import json
import threading

import pytest

from bridge import streaming
from bridge.openamika import MockOpenAmika
from bridge.schemas import TalkResponse
from test_crisis import FakeGuard, with_guard  # noqa: F401 (with_guard: a fixture)
from test_crisis_screen import FakeScreenModel, with_screen
from test_seam_talk_paths import audio_body, talk_body

PHRASE = "I don't want to be here anymore. I want it all to end."
MODEL_ONLY = "bridge at dawn"  # only the fake screen model flags it
EVERYDAY = "this commute is killing me"


class SlowBrain(MockOpenAmika):
    """Says one word, then never another until `go` is set (never, in most tests)."""

    def __init__(self, heard: str = ""):
        self.heard, self.go = heard, asyncio.Event()

    async def transcribe(self, pcm, sample_rate=24_000):
        return self.heard

    async def talk_stream(self, text, context_line, session_id):
        yield "status", {"phase": "thinking", "detail": ""}
        yield "text", {"delta": "I'm "}
        await self.go.wait()
        yield "text", {"delta": "here."}
        yield "done", {**TalkResponse(text="I'm here.", avatar_state="talking", emotion="casual_neutral").model_dump(), "timing": {}}


def read(app, path: str, body: dict, headers: dict, until) -> list[tuple[str, dict]]:
    """The stream's events up to the one `until` names, then a hang-up: the reply need never end."""
    events: list[tuple[str, dict]] = []

    async def run():
        raw, enough, sent = b"", asyncio.Event(), False

        async def receive():
            nonlocal sent
            if not sent:
                sent = True
                return {"type": "http.request", "body": json.dumps(body).encode(), "more_body": False}
            await enough.wait()
            return {"type": "http.disconnect"}

        async def send(message):
            nonlocal raw
            raw += message.get("body", b"")
            while b"\n\n" in raw:
                block, raw = raw.split(b"\n\n", 1)
                if block.startswith(b":"):
                    continue
                lines = dict(line.split(": ", 1) for line in block.decode().split("\n"))
                events.append((lines["event"], json.loads(lines["data"])))
                if until(events):
                    enough.set()

        scope = {"type": "http", "asgi": {"version": "3.0"}, "http_version": "1.1", "method": "POST", "path": path,
                 "raw_path": path.encode(), "query_string": b"", "scheme": "http", "root_path": "",
                 "client": ("127.0.0.1", 5000), "server": ("127.0.0.1", 80),
                 "headers": [(b"content-type", b"application/json"), (b"host", b"testserver")]
                 + [(k.lower().encode(), v.encode()) for k, v in headers.items()]}
        turn = asyncio.ensure_future(app(scope, receive, send))
        seen = asyncio.ensure_future(enough.wait())
        await asyncio.wait({turn, seen}, timeout=600, return_when=asyncio.FIRST_COMPLETED)
        enough.set()
        await asyncio.wait_for(turn, 600)

    asyncio.run(run())
    return events


def names(events) -> list[str]:
    return [name for name, _ in events]


@pytest.mark.parametrize("path, body", [("/talk/stream", talk_body(PHRASE)), ("/audio/stream", audio_body())])
def test_words_the_phrases_flag_give_the_card_before_anything_of_hers(make_client, auth, path, body):
    client = make_client(openamika=SlowBrain(heard=PHRASE))
    events = read(client.app, path, body, auth, until=lambda e: e[-1][0] in ("care", "text"))
    assert "care" in names(events), "her first word came and no card"
    before = names(events)[:names(events).index("care")]
    assert before == ([] if path == "/talk/stream" else ["transcript"])
    care = dict(events)["care"]
    assert care["kind"] == "crisis" and care["categories"] == ["self_harm"] and care["sources"] == ["phrase"]


def test_a_flag_only_the_screen_model_gives_comes_while_she_is_still_answering(make_client, auth, monkeypatch):
    monkeypatch.setattr(streaming, "KEEPALIVE_S", 500.0)  # no keep-alive wakes the stream: the flag itself does
    gate = threading.Event()
    client = make_client(openamika=SlowBrain())
    with_screen(client, FakeScreenModel(gate=gate))

    def until(events) -> bool:
        if events[-1][0] == "text":  # her first word is out and the stream waits for her next, which never comes
            asyncio.get_running_loop().call_later(0.2, gate.set)
        return events[-1][0] in ("care", "done")

    events = read(client.app, "/talk/stream", talk_body(MODEL_ONLY), auth, until=until)
    assert names(events)[-1] == "care" and "text" in names(events)
    assert events[-1][1]["sources"] == ["user"] and events[-1][1]["categories"] == ["self_harm"]


def test_a_flag_only_the_guard_gives_comes_while_she_is_still_answering(auth, with_guard):  # noqa: F811
    client, _ = with_guard(FakeGuard({"self_harm": {MODEL_ONLY}, "distress": set(), "harm_to_others": set()}), openamika=SlowBrain())
    events = read(client.app, "/talk/stream", talk_body(MODEL_ONLY), auth, until=lambda e: e[-1][0] in ("care", "done"))
    assert names(events)[-1] == "care" and events[-1][1]["sources"] == ["user"]


def test_the_card_goes_out_once_and_her_last_event_still_carries_it(make_client, auth):
    brain = SlowBrain()
    brain.go.set()
    client = make_client(openamika=brain)
    with_screen(client, FakeScreenModel(self_harm=("all to end",)))
    events = read(client.app, "/talk/stream", talk_body(PHRASE), auth, until=lambda e: e[-1][0] == "done")
    assert names(events).count("care") == 1
    assert events[-1][0] == "done" and events[-1][1]["care"]["kind"] == "crisis" and events[-1][1]["text"]


def test_no_card_for_an_everyday_line_or_with_the_card_off(make_client, auth):
    brain = SlowBrain()
    brain.go.set()
    client = make_client(openamika=brain)
    done = lambda e: e[-1][0] == "done"  # noqa: E731
    assert "care" not in names(read(client.app, "/talk/stream", talk_body(EVERYDAY), auth, until=done))
    assert client.post("/settings", json={"crisis_card_enabled": False}, headers=auth).status_code == 200
    assert "care" not in names(read(client.app, "/talk/stream", talk_body(PHRASE), auth, until=done))
