"""Talk first (bridge/talk_first.py): on B-lite a Talk does not wait behind the Bridge's mail sorting or journal on her
one model slot. A background call waits while a Talk is answered; a Talk that starts during one closes its request,
and it runs again once the Talk is over."""
from __future__ import annotations

import asyncio
import json
from datetime import date, datetime, timezone

import httpx
import pytest

from bridge.journal import JournalFact, OllamaJournalWriter
from bridge.mail_sources import MailThread
from bridge.ollama_options import OllamaCalls
from bridge.talk_first import TalkFirst, TalkFirstMiddleware, TalkWaitedTooLong, her_call
from bridge.triage_llm import OUT_OF_TIME, OllamaTriage

B_LITE = OllamaCalls("b-lite", "gemma3:4b")
NOW = datetime(2026, 12, 3, 19, 0, tzinfo=timezone.utc)
THREAD = MailThread(source="gmail", thread_id="t1", message_id="m1", sender_name="Ana", sender_email="ana@example.com",
                    subject="Dinner", snippet="Are you free on Friday?", received_at=datetime(2026, 12, 3, 18, 0, tzinfo=timezone.utc),
                    last_from_user=False)
ANSWER = {"status": "NEEDS_REPLY", "summary": "Asks about Friday", "urgency": "medium", "suggested_reply": "Yes!"}


class SlowOllama:
    """/api/chat that takes `first_s` to answer the first request (a model writing) and answers the rest at once.
    `closed` counts requests whose client went away before the answer (Ollama stops writing those)."""

    def __init__(self, first_s: float = 30.0, content: str = json.dumps(ANSWER)) -> None:
        self.first_s, self.content = first_s, content
        self.started = asyncio.Event()
        self.requests = 0
        self.closed = 0
        self.answered = 0

    async def __call__(self, request: httpx.Request) -> httpx.Response:
        self.requests += 1
        n = self.requests
        self.started.set()
        try:
            await asyncio.sleep(self.first_s if n == 1 else 0)
        except asyncio.CancelledError:
            self.closed += 1
            raise
        self.answered += 1
        return httpx.Response(200, json={"message": {"role": "assistant", "content": self.content}, "done": True})

    def transport(self) -> httpx.MockTransport:
        return httpx.MockTransport(self)


def talk_app(gate: TalkFirst, log: list[str]):
    """A Bridge stand-in: /talk answers after a moment (her brain), wrapped in the real middleware."""
    async def app(scope, receive, send):
        log.append("talk answered" if scope["path"] == "/talk" else scope["path"])
        await asyncio.sleep(0.05)
        await send({"type": "http.response.start", "status": 200, "headers": [(b"content-type", b"application/json")]})
        await send({"type": "http.response.body", "body": b'{"text": "Hi!"}'})
    return TalkFirstMiddleware(app, gate)


def test_a_talk_arriving_mid_triage_closes_it_is_answered_and_the_triage_is_asked_again():
    async def scene():
        gate, ollama, log = TalkFirst(), SlowOllama(), []
        triage = OllamaTriage("http://127.0.0.1:11434", "gemma3:4b", transport=ollama.transport(), calls=B_LITE, talk_first=gate)
        sorting = asyncio.ensure_future(triage.classify(THREAD, NOW))
        await ollama.started.wait()  # the model is writing the triage answer
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=talk_app(gate, log)), base_url="http://bridge") as bridge:
            talk = await asyncio.wait_for(bridge.post("/talk", json={"text": "hey"}), 1)
            log.append(f"talk done; triage requests so far {ollama.requests}")
        result = await asyncio.wait_for(sorting, 2)
        return gate, ollama, log, talk, result

    gate, ollama, log, talk, result = asyncio.run(scene())
    assert talk.status_code == 200 and talk.json() == {"text": "Hi!"}
    assert ollama.closed == 1 and gate.cancelled == 1  # the triage request was closed when the Talk came
    assert log == ["talk answered", "talk done; triage requests so far 1"]  # not asked again during the Talk
    assert ollama.requests == 2 and ollama.answered == 1  # asked again after it, about the same thread
    assert (result.status, result.by, result.reason) == ("NEEDS_REPLY", "llm", "Asks about Friday")


def test_no_background_call_starts_while_a_talk_is_answered():
    async def scene():
        gate, ollama = TalkFirst(), SlowOllama(first_s=0)
        writer = OllamaJournalWriter("http://127.0.0.1:11434", "gemma3:4b", transport=ollama.transport(), calls=B_LITE,
                                     talk_first=gate)
        gate.talk_started()
        writing = asyncio.ensure_future(writer.write([JournalFact(id="f1", kind="talk", text="He cooked.")], date(2026, 12, 3)))
        await asyncio.sleep(0.1)
        before = ollama.requests
        gate.talk_ended()
        content = await asyncio.wait_for(writing, 1)
        return before, ollama.requests, content

    before, after, content = asyncio.run(scene())
    assert (before, after) == (0, 1) and json.loads(content) == ANSWER


def test_the_journal_cut_by_a_talk_is_written_again():
    async def scene():
        gate, ollama = TalkFirst(), SlowOllama()
        writer = OllamaJournalWriter("http://127.0.0.1:11434", "gemma3:4b", transport=ollama.transport(), calls=B_LITE,
                                     talk_first=gate)
        writing = asyncio.ensure_future(writer.write([JournalFact(id="f1", kind="talk", text="He cooked.")], date(2026, 12, 3)))
        await ollama.started.wait()
        gate.talk_started()
        await asyncio.sleep(0.05)
        gate.talk_ended()
        return await asyncio.wait_for(writing, 1), ollama

    content, ollama = asyncio.run(scene())
    assert json.loads(content) == ANSWER and (ollama.requests, ollama.closed, ollama.answered) == (2, 1, 1)


def test_mail_sorting_that_cannot_wait_for_a_long_talk_is_left_for_next_time():
    async def scene():
        gate, ollama = TalkFirst(), SlowOllama(first_s=0)
        triage = OllamaTriage("http://127.0.0.1:11434", "gemma3:4b", transport=ollama.transport(), calls=B_LITE, talk_first=gate)
        gate.talk_started()  # /live open the whole time
        return await triage.classify(THREAD, NOW, wait_s=0.05), ollama.requests

    result, requests = asyncio.run(scene())
    assert requests == 0 and result.by != "llm" and result.reason == OUT_OF_TIME  # not cached: asked next refresh


@pytest.mark.parametrize("calls, model", [(OllamaCalls("", "gemma3:4b"), "gemma3:4b"), (OllamaCalls("b-hybrid", "qwen3:8b"), "qwen3:8b"),
                                          (B_LITE, "qwen2.5vl:7b"), (None, "gemma3:4b")])
def test_elsewhere_nothing_waits_for_a_talk(calls, model):
    async def scene():
        gate = TalkFirst()
        gate.talk_started()
        return await asyncio.wait_for(her_call(gate, calls, model, lambda: asyncio.sleep(0, "ran")), 1)

    assert asyncio.run(scene()) == "ran"


def test_a_caller_cancelled_on_its_own_is_not_run_again():
    async def scene():
        gate, runs = TalkFirst(), []

        async def call():
            runs.append(1)
            await asyncio.sleep(30)

        outer = asyncio.ensure_future(gate.run(call))
        await asyncio.sleep(0.01)
        outer.cancel()
        with pytest.raises(asyncio.CancelledError):
            await outer
        await asyncio.sleep(0.01)
        return runs, gate.cancelled

    assert asyncio.run(scene()) == ([1], 0)


def test_wait_s_bounds_the_wait():
    async def scene():
        gate = TalkFirst()
        gate.talk_started()
        with pytest.raises(TalkWaitedTooLong):
            await gate.run(lambda: asyncio.sleep(0), wait_s=0.02)
        gate.talk_ended()
        return await gate.run(lambda: asyncio.sleep(0, "after"), wait_s=0.02)

    assert asyncio.run(scene()) == "after"


def test_only_talk_paths_count_and_two_talks_end_together():
    async def scene():
        gate, log = TalkFirst(), []
        app = talk_app(gate, log)
        seen = []

        async def watch(scope, receive, send):
            seen.append(gate.talks)
            await send({"type": "http.response.start", "status": 200, "headers": []})
            await send({"type": "http.response.body", "body": b""})

        middleware = TalkFirstMiddleware(watch, gate)
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=middleware), base_url="http://bridge") as client:
            await client.get("/look")
            await client.post("/talk/stream")
            await client.post("/audio")
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://bridge") as client:
            await asyncio.gather(client.post("/talk"), client.post("/talk"))
        return seen, gate.talks, gate._event().is_set()

    assert asyncio.run(scene()) == ([0, 1, 1], 0, True)


def test_the_bridge_puts_the_gate_on_every_talk_and_hands_it_to_mail_sorting_and_the_journal(make_client):
    with make_client() as client:
        ctx = client.app.state.amika_ctx
        gate = ctx.state["talk_first"]
        assert isinstance(gate, TalkFirst)
        assert ctx.state["journal"].writer.talk_first is gate
        assert any(m.cls is TalkFirstMiddleware for m in client.app.user_middleware)


def test_live_mail_sorting_gets_the_gate(settings, log_dir):
    from mail_fakes import TOKEN_KEY, Clock
    from test_messages import build

    from bridge.messages import build_live_feed

    app, _ = build(settings, log_dir, Clock(NOW), digest_mode="live", bridge_token_key=TOKEN_KEY, gmail_client_id="cid",
                   gmail_client_secret="csecret", outlook_client_id="oid")
    ctx = app.state.ctx
    assert build_live_feed(ctx).llm.talk_first is ctx.state["talk_first"]
