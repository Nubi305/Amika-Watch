"""Streamed talk (docs/V15_DESIGN.md section 1): her words and her voice go out sentence by sentence.

- `POST /talk/stream` (same body as /talk) and `POST /audio/stream` (same body as /audio) answer
  `text/event-stream`: one `event:` line and one JSON `data:` line per event.

  | event | data |
  |---|---|
  | `transcript` | `{text}`: what speech to text heard (/audio/stream only, first) |
  | `status` | `{phase: "thinking" | "tool" | "speaking", detail}`: a short safe line, never her private reasoning |
  | `text` | `{delta}`: her words as soon as her brain has them |
  | `sentence` | `{index, text, emotion, avatar_state, audio_base64?}`: 24 kHz mono PCM16; the Watch plays from index 0 |
  | `tool` | `{job_id, server, state, line}`: a helper job started or moved on during this turn (then `status` "tool") |
  | `approval` | an Approval (section 2): this turn parked a tool call or a helper asks for a yes |
  | `done` | TalkResponse fields (+ `transcript`) + `timing {stt_ms, brain_ms, tts_ms, first_audio_ms}`; always last |
  | `error` | `{error, fallback_text}`, then the stream ends |

  Lines starting with `:` are keep-alives (every KEEPALIVE_S of silence); a client skips them and any event it
  does not know.
- `POST /talk/stop {session_id, played_ms?}`: Stop from the Watch (spec 18.2). The turn in flight ends at once
  (`done` with `error: "interrupted"`), her remaining voice is dropped, and what he had heard is kept in the chat
  history as "... [User interrupted]". Closing the stream does the same; a Stop that comes up to 10 s after the
  stream closed still places the cut by `played_ms` (state "placed"). Her brain is told at once (amika-brain's
  `interrupt` event: her model stops and her history keeps only what he heard); OpenAmika learns of the cut with the
  next `message` (`my_partial`, `bridge/interruption.py`).
- Listen-ahead (docs/briefs/listen-ahead.md): `/audio/stream` with `provisional: true` is his clip at a short pause,
  before the Watch has confirmed that he finished. Her ears and her brain start on it at once, and the stream holds
  everything (`transcript` first) until `POST /talk/confirm {session_id}` (his end confirmed, no voice since the
  pause). Closing the held stream ("he went on") is a Stop of a turn nothing of which went out: her brain drops it
  without a trace, nothing is written to the chat history. A reminder or a held stream not confirmed within
  HOLD_S does nothing before the confirm.

With the live client her first sentence goes out as soon as her voice for it is ready (`LiveOpenAmika.talk_stream`).
Any other client (mock) answers through `talk()`: the same events, the whole reply as one sentence.
"""
from __future__ import annotations

import asyncio
import base64
import binascii
import contextlib
import inspect
import json
import logging
import time
from contextlib import aclosing
from typing import AsyncIterator, Optional

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, StreamingResponse
from pydantic import BaseModel, Field

from . import agent_gate, backstop, care_reply, medical
from .care_hook import care_json
from .features import AppContext
from .logging_setup import log_event
from .openamika import DID_NOT_HEAR, FALLBACK_TEXT, THINKING_TEXT, WAKING_TEXT, OpenAmikaDown, OpenAmikaWarming, build_context_line, told_crisis
from .reply_rules import with_english_note
from . import reminders
from .eyes import routes as eyes_routes
from .schemas import AudioRequest, TalkContext, TalkRequest
from .storage import StoreSpec

KEEPALIVE_S = 5.0
TOOLS_POLL_S = 1.0  # how often a turn in flight looks at her helper jobs and parked tool calls
STREAM_PATHS = frozenset({"/talk/stream", "/audio/stream"})
GONE = "amika.listener_gone"  # ASGI scope key: an asyncio.Event set when the client hangs up
INTERRUPTED_MARK = "[User interrupted]"  # spec 18.2
SSE_HEADERS = {"Cache-Control": "no-store", "X-Accel-Buffering": "no"}
_END = object()


class StopRequest(BaseModel):
    session_id: str = Field(min_length=1, max_length=128)
    played_ms: Optional[int] = Field(default=None, ge=0, le=600_000)  # how much of her voice the Watch had played


class StopResponse(BaseModel):
    stopped: bool
    state: str  # "in_flight" | "playing" | "placed" | "none"


class ConfirmRequest(BaseModel):
    session_id: str = Field(min_length=1, max_length=128)


class ConfirmResponse(BaseModel):
    confirmed: bool  # False: no held turn for this session (it was dropped, timed out, or never provisional)


HOLD_S = 15.0  # a held (provisional) turn not confirmed by then ends with nothing sent


class Hold:
    """A provisional turn's gate: `go` when his end is confirmed, `off` when another turn, a Stop or a newer clip of
    his replaces it (its stream then ends with nothing sent, and her brain is told it was dropped)."""

    def __init__(self) -> None:
        self.go, self.off = asyncio.Event(), asyncio.Event()

    @property
    def open(self) -> bool:
        return self.go.is_set() and not self.off.is_set()

    async def wait(self, *also: asyncio.Event, timeout: Optional[float] = None) -> bool:
        """Until confirmed, replaced, any of `also`, or `timeout`; True only when confirmed."""
        if not self.go.is_set() and not self.off.is_set():
            waits = {asyncio.ensure_future(e.wait()) for e in (self.go, self.off, *also)}
            try:
                await asyncio.wait(waits, timeout=timeout, return_when=asyncio.FIRST_COMPLETED)
            finally:
                for w in waits:
                    w.cancel()
        return self.open and not any(e.is_set() for e in also)


class HangUpWatch:
    """Pure ASGI: sets `scope[GONE]` the moment the client of a stream hangs up (the iPhone closes the stream on a
    Stop). Starlette's own check (`request.is_disconnected`) does not see it behind app.py's logging middleware,
    and a quiet stream ("thinking") sends nothing that could fail."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http" or scope.get("path") not in STREAM_PATHS:
            await self.app(scope, receive, send)
            return
        gone, body_read = asyncio.Event(), asyncio.Event()
        scope[GONE] = gone

        async def receive_noting():
            message = await receive()
            if message.get("type") == "http.disconnect":
                gone.set()
            elif message.get("type") == "http.request" and not message.get("more_body", False):
                body_read.set()
            return message

        async def watch() -> None:
            await body_read.wait()  # never take the request's own body messages
            while (await receive()).get("type") != "http.disconnect":
                pass
            gone.set()

        watcher = asyncio.get_running_loop().create_task(watch())
        try:
            await self.app(scope, receive_noting, send)
        finally:
            watcher.cancel()


def encode(event: str, data: dict) -> bytes:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False, separators=(',', ':'))}\n\n".encode()


def register(app: FastAPI, ctx: AppContext) -> None:
    client, logger, settings = ctx.openamika, ctx.logger, ctx.settings
    app.add_middleware(HangUpWatch)
    held: dict[str, Hold] = {}  # listen-ahead: each session's provisional turn waiting for /talk/confirm

    def release(session_id: str) -> None:
        gate = held.pop(session_id, None)
        if gate is not None and not gate.go.is_set():
            gate.off.set()

    def forget_cut_replies(_conn) -> int:
        """Delete All: what he had heard of a reply he cut off waits in RAM (`client.last_cut`) for /talk/stop."""
        held = getattr(client, "last_cut", None)
        count = len(held) if held else 0
        if held:
            held.clear()
        return count

    # RAM only, registered like a table so Delete All reaches it (as bridge/day_context.py does).
    ctx.storage.register(StoreSpec("cut_replies", "", purge=lambda conn, now: 0, wipe=forget_cut_replies,
                                   count=lambda conn: len(getattr(client, "last_cut", None) or {})))

    def context_line(context: TalkContext, medical_question: bool, crisis: bool = False) -> str:
        """Her per-turn context, built as /talk builds it (bridge/app.py): health values when opted in, the day
        context (bridge/day_context.py: cached values only) and the medical instruction (bridge/medical.py)."""
        for enrich in ctx.state.get("talk_context_hooks", ()):  # bridge/health_context.py
            context = enrich(context)
        extra = [part for hook in ctx.state.get("context_line_hooks", ()) for part in hook(context)]
        return build_context_line(context, include_health=bool(ctx.state.get("health_opt_in")), extra=extra,
                                  medical_question=medical_question, crisis=crisis)

    def unknown_user(user_id: str) -> Optional[JSONResponse]:
        """Spec 24.1, as on /talk: one user per Bridge; another id is refused, never mixed into that user's memory."""
        if user_id in ("main", settings.user_id):
            return None
        log_event(logger, "request for another user refused", logging.WARNING, event="unknown_user", error_kind="unknown_user")
        return JSONResponse({"error": "unknown_user"}, status_code=403)

    def remember(session_id: str, role: str, text: str) -> None:
        history = ctx.state.get("chat_history")
        if history is not None:
            history.add(session_id, role, text)

    def mark_interrupted(session_id: str, heard: str) -> None:
        """Her last line of this session becomes what he had heard of it (spec 18.2)."""
        ctx.storage.execute(
            "UPDATE chat_history SET text = ? WHERE id = (SELECT MAX(id) FROM chat_history WHERE session_id = ? AND role = 'amika')",
            (f"{heard} {INTERRUPTED_MARK}".strip(), session_id))

    async def watch_tools(queue: asyncio.Queue) -> None:
        """What her helpers do while this turn runs: a job that starts or moves on becomes a `tool` event and a
        "tool" status line, a newly parked call an `approval`. What was already there when the turn began is not
        repeated. Only names, states and the helper's own step line, cleaned as on GET /jobs; never tool arguments
        beyond the approval's own detail line, never her reasoning."""
        from .approvals import call_approval, job_approvals
        from .jobs import to_job
        from .openamika_tools import BrainUnavailable

        tools = ctx.state.get("brain_tools")
        if tools is None or getattr(tools, "mode", "mock") == "mock":
            return
        jobs_seen: Optional[dict] = None
        approvals_seen: set[str] = set()
        while True:
            try:
                status = await tools.status()
            except BrainUnavailable:
                return
            tz, stamp = ctx.now().tzinfo, ctx.now().isoformat(timespec="seconds")
            jobs = [to_job(j, tz) for j in status["jobs"]]
            approvals = [call_approval(p, tz, stamp) for p in status["pending"]] + [a for _, a in job_approvals(status["jobs"], tz, stamp)]
            first = jobs_seen is None
            jobs_seen = jobs_seen or {}
            for job in jobs:
                key, shown = (job.server, job.id), (job.state, job.step)
                if not first and jobs_seen.get(key) != shown:
                    line = job.step or job.task
                    queue.put_nowait(("tool", {"job_id": job.id, "server": job.server, "state": job.state, "line": line}))
                    if job.state == "running":
                        queue.put_nowait(("status", {"phase": "tool", "detail": line}))
                jobs_seen[key] = shown
            for approval in approvals:
                if not first and approval.id not in approvals_seen:
                    queue.put_nowait(("approval", approval.model_dump()))
                approvals_seen.add(approval.id)
            await asyncio.sleep(TOOLS_POLL_S)

    async def whole_reply(text: str, line: str, session_id: str, **told) -> AsyncIterator[tuple[str, dict]]:
        """A client without `talk_stream` (mock): the same events from `talk()`, which also keeps the history."""
        yield "status", {"phase": "thinking", "detail": ""}
        reply = await asyncio.wait_for(client.talk(text, line, session_id, **told), settings.talk_timeout_s)
        if not reply.fallback:
            yield "text", {"delta": reply.text}
            yield "status", {"phase": "speaking", "detail": ""}
            sentence = {"index": 0, "text": reply.text, "emotion": reply.emotion, "avatar_state": reply.avatar_state}
            if reply.audio_base64:
                sentence["audio_base64"] = reply.audio_base64
            yield "sentence", sentence
        yield "done", {**reply.model_dump(exclude={"audio_base64"}), "audio_base64": None, "timing": {}}

    async def reminder_reply(text: str, session_id: str, asked: reminders.ReminderAnswer) -> AsyncIterator[tuple[str, dict]]:
        """Wrist part 4: a reminder request answered by the Bridge (her brain has no tools), as one sentence; the
        reminder rides on `done`. Both lines go into the chat history here."""
        remember(session_id, "user", text)
        remember(session_id, "amika", asked.text)
        log_event(logger, "reminder", event="reminder", session_id=session_id, status="set" if asked.reminder else "unread")
        yield "text", {"delta": asked.text}
        yield "status", {"phase": "speaking", "detail": ""}
        yield "sentence", {"index": 0, "text": asked.text, "emotion": "casual_happy", "avatar_state": "talking"}
        yield "done", {"text": asked.text, "audio_base64": None, "audio_format": "pcm16_24k_mono", "avatar_state": "talking",
                       "fallback": False, "error": "", "emotion": "casual_happy", "care": None,
                       "reminder": asked.reminder.model_dump() if asked.reminder else None, "timing": {}}

    async def eyes_reply(text: str, session_id: str, seen) -> AsyncIterator[tuple[str, dict]]:
        """web-eyes: her line from what the tool did, as one sentence; what she looked at rides on `done` (`eyes`)."""
        remember(session_id, "user", text)
        remember(session_id, "amika", eyes_routes.history_line(seen))  # history.recent's answer is never kept
        log_event(logger, "eyes", event="eyes", session_id=session_id, action=seen.tool, status=seen.status,
                  count=len(seen.items))
        yield "text", {"delta": seen.said}
        yield "status", {"phase": "speaking", "detail": ""}
        yield "sentence", {"index": 0, "text": seen.said, "emotion": "casual_happy", "avatar_state": "talking"}
        yield "done", {"text": seen.said, "audio_base64": None, "audio_format": "pcm16_24k_mono", "avatar_state": "talking",
                       "fallback": False, "error": "", "emotion": "casual_happy", "care": None, "reminder": None,
                       "eyes": eyes_routes.eyes_json(seen), "timing": {}}

    async def events(request: Request, session_id: str, text: str, context: TalkContext, started: float,
                     transcript: Optional[str] = None, stt_ms: Optional[float] = None,
                     look=None, user_line: Optional[str] = None,
                     gate: Optional[Hold] = None) -> AsyncIterator[bytes]:
        """`look(line)`: a Look (bridge/look_turn.py) gives the turn's events itself from her context line; `text` is
        then not his words (it is not screened, and is never read as a reminder) and `user_line` is what his chat
        history keeps. `gate`: a provisional turn (listen-ahead); nothing goes out, and nothing is written, until it is
        set (`/talk/confirm`)."""
        gone: asyncio.Event = request.scope.get(GONE) or asyncio.Event()
        # SOUL.md (the lead's review 2): every turn of theirs is counted, whoever answers it (a reminder here too), so
        # a soul proposal never outlives a turn in between; a provisional one counts once confirmed.
        # The lead's review 4: a provisional turn her brain answers is counted by talk_stream itself once confirmed,
        # with its turn id (`held`), so her brain takes only that turn's confirm as one; any other is counted here.
        count_turn = getattr(client, "person_turn", None)
        if count_turn is not None and gate is None:
            count_turn()

        def count_when_confirmed() -> None:
            if count_turn is None or gate is None:
                return

            async def counting_task() -> None:
                if await gate.wait(timeout=HOLD_S):
                    count_turn()
            counting = asyncio.ensure_future(counting_task())
            request.scope.setdefault("amika_counting", []).append(counting)  # held until it ends

        async def confirmed() -> bool:
            """Waits for the confirm; False when he went on (the stream closed) or HOLD_S passed."""
            return gate is None or await gate.wait(gone, timeout=HOLD_S)

        medical_question = look is None and medical.is_medical(text)  # asked once per turn, as on /talk (spec 18.2)
        by_phrase = look is None and ctx.state.get("crisis_screen") is not None and backstop.matches(text)
        line = context_line(context, medical_question, crisis=by_phrase)
        # Crisis care (bridge/crisis.py, when loaded): his words are screened while she answers, as on /talk; the
        # `care` object rides on the last event (`done`, or `error` when her brain is down), and (care-after M5) goes
        # out alone as a `care` event the moment any layer flags them: the card never waits for her reply. Her
        # words from then on: care_reply.py.
        screening = None
        crisis = ctx.state.get("crisis_screen")
        if crisis is not None and look is None:
            try:
                screening = crisis.start(text, medical=medical_question, session=session_id)
            except Exception as exc:
                log_event(logger, "crisis screen failed", logging.WARNING, event="talk_fallback", session_id=session_id,
                          error_kind=type(exc).__name__)
        # Wrist part 4, as on /talk: a reminder only on a turn the screening leaves alone (reminders.vet waits for its
        # verdict first); a flagged turn books nothing and goes to her brain like any other.
        # AGENT.md (agent_gate.py): a reminder held for "ask first" is booked by their next turn's closed yes only
        held, said_no = agent_gate.held_reminder(ctx.state, session_id, text, ctx.now()) if look is None else (None, None)
        asked = held or said_no or (reminders.answer(text, context.time, context.timezone) if look is None else None)
        vetted = held is None and said_no is None and asked is not None
        vetted_care = None
        if vetted:
            try:
                asked, vetted_care = await reminders.vet(asked, text, screening)
                asked = agent_gate.gate_reminder(ctx.state, session_id, asked, ctx.now())
            except Exception as exc:  # never a reminder on a screening that could not finish
                asked = None
                log_event(logger, "crisis screen failed", logging.WARNING, event="talk_fallback", session_id=session_id,
                          error_kind=type(exc).__name__)
        if asked is not None and not await confirmed():  # a reminder is booked at once: only on his confirmed end
            if screening is not None:
                with contextlib.suppress(Exception):
                    screening.cancel()
            return
        # web-eyes (bridge/eyes/routes.py), as on /talk: only on their confirmed end (a listen-ahead turn runs no
        # tool), after the screening's verdict (a flagged turn runs none, and starts the tool host's care episode).
        if look is None:
            eyes_routes.note_turn(ctx.state, text, ctx.now())
        seen = None
        if look is None and asked is None and held is None and said_no is None and eyes_routes.matches(ctx.state, session_id, text):
            if not await confirmed():
                if screening is not None:
                    with contextlib.suppress(Exception):
                        screening.cancel()
                return
            try:
                answered = await eyes_routes.answer_turn(ctx.state, session_id, text, screening, ctx.now(),
                                                         origin="voice")
            except Exception as exc:  # never a tool on a screening that could not finish
                answered = None
                log_event(logger, "crisis screen failed", logging.WARNING, event="talk_fallback", session_id=session_id,
                          error_kind=type(exc).__name__)
            if answered is not None:
                seen, vetted_care = answered  # seen None: flagged, nothing ran; her brain and the crisis path answer
                vetted = True
        # crisis-reach (d), as on /talk: her brain learns from this turn only on a clear verdict after the screening
        # (made once web-eyes has had the turn: a turn it answers never reaches her brain)
        verdict = None
        if crisis is not None and look is None and asked is None and seen is None and hasattr(client, "talk_stream"):
            from .crisis import LearnVerdict

            try:
                verdict = await LearnVerdict.follow(ctx.state, client, text, screening, sends=client.talk_stream)
            except Exception as exc:
                log_event(logger, "crisis screen failed", logging.WARNING, event="talk_fallback", session_id=session_id,
                          error_kind=type(exc).__name__)
        # A reminder turn keeps its own history (reminder_reply) and starts no helper-job watch: as a non-streamed one.
        streamed = hasattr(client, "talk_stream") and asked is None and seen is None
        if look is not None:
            source = look(line)
            count_when_confirmed()
        elif seen is not None:
            source = eyes_reply(text, session_id, seen)
            count_when_confirmed()
        elif asked is not None:
            source = reminder_reply(text, session_id, asked)
            count_when_confirmed()
        else:
            # her brain is told a turn is provisional (it leaves no trace when dropped) by a client that can say so
            told = gate is not None and "provisional" in inspect.signature(client.talk_stream).parameters
            holds = told and streamed and "held" in inspect.signature(client.talk_stream).parameters
            extra = {"provisional": True} if told else {}
            if holds:
                extra["held"] = gate
            if verdict is not None:  # the id rides in the turn's `message` (D-469 H2)
                extra["verdict_id"] = verdict.id
            extra.update(told_crisis(client.talk_stream if streamed else client.talk, by_phrase))
            source = (client.talk_stream(text, line, session_id, **extra)
                      if streamed else whole_reply(text, line, session_id, **extra))
            if not holds:
                count_when_confirmed()
        queue: asyncio.Queue = asyncio.Queue()
        flag = getattr(screening, "flag", None)  # care-after M5 (a stand-in screen may have none: the last event only)

        async def care_for_turn() -> Optional[dict]:
            if vetted:  # already finished by reminders.vet
                if verdict is not None:
                    verdict.vetted(vetted_care)
                return care_json(vetted_care)
            if screening is None:
                if verdict is not None:
                    verdict.done(None)
                return None
            try:
                found = await screening.finish()
            except Exception as exc:
                if verdict is not None:
                    verdict.failed(exc)
                log_event(logger, "crisis screen failed", logging.WARNING, event="talk_fallback", session_id=session_id,
                          error_kind=type(exc).__name__)
                return None
            if verdict is not None:
                verdict.done(found)
            return care_json(found)

        async def pump() -> None:
            try:
                async with aclosing(source) as stream:
                    async for item in stream:
                        queue.put_nowait(item)
                        if gate is not None and not gate.open:
                            # held: her brain and her voice go on, but nothing is taken further (her first sentence
                            # would be kept in her history once taken: `protect`) until his end is confirmed; a turn
                            # replaced or not confirmed in time is closed here, which tells her brain to drop it
                            if not await gate.wait(gone, timeout=HOLD_S):
                                break
                queue.put_nowait(_END)
            except asyncio.CancelledError:
                raise
            except BaseException as exc:  # OpenAmikaDown, a timeout: becomes the `error` event
                queue.put_nowait(exc)

        user_kept = not streamed

        def keep_user_line() -> None:
            # Written when her answer starts, not before: a turn that fails with nothing sent is asked again by the
            # iPhone through POST /talk or /audio, which writes the line itself (review: no duplicate user line).
            nonlocal user_kept
            if not user_kept:
                user_kept = True
                remember(session_id, "user", text if user_line is None else user_line)

        task = asyncio.get_running_loop().create_task(pump())
        tools_task = asyncio.get_running_loop().create_task(watch_tools(queue)) if streamed else None
        first_audio_ms: Optional[float] = None
        finished = False
        # care-after, message E: a mind's words on this turn (not a reminder line, a tool's or a Look's). From the flag on
        # they are held until the reply is whole and has passed the care check. A model's flag alone: the card, her words go on.
        minds = look is None and seen is None and asked is None
        care_turn, went_out, held_back = False, "", []
        hung_up = asyncio.ensure_future(gone.wait())
        flagging = None if flag is None else asyncio.ensure_future(flag.wait())
        try:
            if not await confirmed():  # he went on, or no confirm came: the turn ends with nothing sent or written
                return
            if transcript is not None:
                yield encode("transcript", {"text": transcript})
            while True:
                if flag is not None and flag.is_set():  # before anything of hers that waits in the queue
                    flag, care_turn = None, care_reply.fixed(None, screening)
                    early = care_json(screening.flagged_now())
                    if early:
                        yield encode("care", early)
                if queue.empty():
                    getter = asyncio.ensure_future(queue.get())
                    waits = {getter, hung_up} if flag is None else {getter, hung_up, flagging}
                    await asyncio.wait(waits, timeout=KEEPALIVE_S, return_when=asyncio.FIRST_COMPLETED)
                    if not getter.done():
                        getter.cancel()
                        if gone.is_set():
                            return
                        if flag is not None and flag.is_set():
                            continue
                        yield b": keepalive\n\n"
                        continue
                    item = getter.result()
                else:
                    item = queue.get_nowait()
                if item is _END:
                    return
                if isinstance(item, BaseException):
                    finished = True
                    timeout = isinstance(item, asyncio.TimeoutError)
                    if not timeout and not isinstance(item, OpenAmikaDown):
                        raise item
                    warming = isinstance(item, OpenAmikaWarming)  # her model is still warming: said at once
                    ctx.state["avatar"] = ("thinking" if timeout or warming else "sad", ctx.now())
                    log_event(logger, "talk fallback", logging.WARNING, event="talk_fallback", session_id=session_id,
                              error_kind="timeout" if timeout else "warming" if warming else "down")
                    failed = {"error": "openamika_timeout" if timeout else "warming" if warming else "openamika_down",
                              "fallback_text": THINKING_TEXT if timeout else WAKING_TEXT if warming else FALLBACK_TEXT}
                    care = await care_for_turn()  # her brain is down, but his words are still screened
                    if care:
                        failed["care"] = care
                    yield encode("error", failed)
                    return
                event, data = item
                if event in ("text", "sentence", "done"):
                    keep_user_line()
                if care_turn and minds and event in ("text", "sentence"):
                    held_back.append((event, data))
                    continue
                if event == "text":
                    went_out += str(data.get("delta") or "")
                if event == "sentence":
                    ctx.state["avatar"] = (data.get("avatar_state", "talking"), ctx.now())
                    if first_audio_ms is None and data.get("audio_base64"):
                        first_audio_ms = round((time.monotonic() - started) * 1000, 1)
                elif event == "done":
                    finished = True
                    flag = None  # `done` waits for the verdict and carries the card: no `care` after it
                    timing = dict(data.get("timing") or {})
                    if stt_ms is not None:
                        timing["stt_ms"] = stt_ms
                    if first_audio_ms is not None:
                        timing["first_audio_ms"] = first_audio_ms
                    data = {**data, "timing": timing}
                    if transcript is not None:
                        data["transcript"] = transcript
                    care = await care_for_turn()
                    if care:
                        data["care"] = care
                    replaced = False
                    if minds and (care_turn or care_reply.fixed(care, screening)):
                        if care_reply.may_go_on(went_out, data.get("text") or ""):
                            for waiting in held_back:
                                yield encode(*waiting)
                        else:
                            replaced = True
                            data.update(text=care_reply.LINE, avatar_state="idle", emotion="intimate_worried", audio_base64=None)
                    ctx.state["avatar"] = (data.get("avatar_state", "idle"), ctx.now())
                    if streamed:
                        if replaced:
                            remember(session_id, "amika", care_reply.LINE)
                        elif data.get("error") == "interrupted":
                            if data.get("text"):
                                remember(session_id, "amika", f"{data['text']} {INTERRUPTED_MARK}")
                        elif not data.get("fallback"):
                            remember(session_id, "amika", data.get("text", ""))
                    if not data.get("fallback") and data.get("text"):  # spec 16.4-h, as on /talk (bridge/reply_rules.py)
                        data["text"] = with_english_note(data["text"])
                    log_event(logger, "timing", event="timing", path=request.url.path,
                              **{k: v for k, v in timing.items() if k in ("stt_ms", "brain_ms", "tts_ms", "first_audio_ms")})
                yield encode(event, data)
        finally:
            if screening is not None:
                with contextlib.suppress(Exception):
                    screening.cancel()
            if verdict is not None:
                verdict.close()
            hung_up.cancel()
            if flagging is not None:
                flagging.cancel()
            if tools_task is not None:
                tools_task.cancel()
            if not task.done():
                task.cancel()
                try:
                    await task  # the turn is given up before the next one starts
                except BaseException:
                    pass
            if streamed and not finished and (gate is None or gate.open):  # the listener hung up mid-reply: what he had heard stays in the history
                heard = getattr(client, "last_cut", {}).pop(session_id, "")
                if heard:
                    keep_user_line()
                    unsaid = minds and (care_turn or care_reply.fixed(None, screening)) and not care_reply.passes(heard)
                    remember(session_id, "amika", care_reply.LINE if unsaid else f"{heard} {INTERRUPTED_MARK}")

    ctx.state["talk_events"] = events  # POST /look/stream (bridge/look_turn.py) streams a Look as her turn through it
    ctx.state["talk_unknown_user"] = unknown_user
    ctx.state["talk_release"] = release  # the lead's review 5: plain /talk and /audio end a held turn too

    @app.post("/talk/stream", dependencies=ctx.authed)
    async def talk_stream(body: TalkRequest, request: Request):
        if (refused := unknown_user(body.user_id)) is not None:
            return refused
        release(body.session_id)
        return StreamingResponse(events(request, body.session_id, body.text, body.context, time.monotonic()),
                                 media_type="text/event-stream", headers=SSE_HEADERS)

    @app.post("/audio/stream", dependencies=ctx.authed)
    async def audio_stream(body: AudioRequest, request: Request):
        """/audio's checks and speech to text, then the reply as a stream. The PCM stays in RAM and is wiped."""
        from .app import MAX_AUDIO_BYTES
        from .schemas import MAX_UPLOAD_S

        started = time.monotonic()
        try:
            pcm = bytearray(base64.b64decode(body.audio_base64, validate=True))
        except (binascii.Error, ValueError):
            return JSONResponse({"error": "audio_not_base64"}, status_code=400)
        try:
            if not pcm or len(pcm) % 2:
                return JSONResponse({"error": "audio_not_pcm16"}, status_code=400)
            if len(pcm) > MAX_AUDIO_BYTES or len(pcm) > MAX_UPLOAD_S * body.sample_rate * 2:
                return JSONResponse({"error": "audio_too_long"}, status_code=413)
            release(body.session_id)  # a held turn of his gives way to this clip (a newer one, or his whole turn)
            give_way = getattr(client, "give_way", None)
            if give_way is not None:  # he is talking again: the turn in flight gives way while his words are read
                give_way()
            try:
                transcript = await asyncio.wait_for(client.transcribe(pcm, sample_rate=body.sample_rate), settings.talk_timeout_s)
                problem = ""
            except (OpenAmikaDown, asyncio.TimeoutError):
                transcript, problem = "", "openamika_down"
        finally:
            pcm[:] = bytes(len(pcm))
            pcm.clear()
        stt_ms = round((time.monotonic() - started) * 1000, 1)

        async def no_turn() -> AsyncIterator[bytes]:
            if problem:
                log_event(logger, "audio fallback", logging.WARNING, event="talk_fallback", session_id=body.session_id, error_kind="stt")
                yield encode("error", {"error": problem, "fallback_text": FALLBACK_TEXT})
            else:
                yield encode("transcript", {"text": ""})
                yield encode("done", {"text": DID_NOT_HEAR, "audio_base64": None, "audio_format": "pcm16_24k_mono",
                                      "avatar_state": "idle", "fallback": True, "error": "stt_empty", "emotion": "",
                                      "transcript": "", "timing": {"stt_ms": stt_ms}})

        if problem or not transcript.strip():
            return StreamingResponse(no_turn(), media_type="text/event-stream", headers=SSE_HEADERS)
        gate = None
        if body.provisional:
            gate = Hold()
            held[body.session_id] = gate

        async def turn() -> AsyncIterator[bytes]:
            try:
                async for chunk in events(request, body.session_id, transcript, body.context, started, transcript, stt_ms,
                                          gate=gate):
                    yield chunk
            finally:
                if gate is not None and held.get(body.session_id) is gate:
                    del held[body.session_id]

        return StreamingResponse(turn(), media_type="text/event-stream", headers=SSE_HEADERS)

    @app.post("/talk/confirm", response_model=ConfirmResponse, dependencies=ctx.authed)
    async def talk_confirm(body: ConfirmRequest) -> ConfirmResponse:
        """Listen-ahead: his end is confirmed (the Watch's 1.5 s of quiet and its stop tail, no voice since the pause):
        the held turn may speak."""
        gate = held.get(body.session_id)
        if gate is not None:
            gate.go.set()
        log_event(logger, "talk confirm", event="talk_confirm", session_id=body.session_id,
                  status="confirmed" if gate is not None else "none")
        return ConfirmResponse(confirmed=gate is not None)

    @app.post("/talk/stop", response_model=StopResponse, dependencies=ctx.authed)
    async def talk_stop(body: StopRequest) -> StopResponse:
        release(body.session_id)
        interrupt = getattr(client, "interrupt", None)
        state = interrupt(body.session_id, body.played_ms) if interrupt is not None else "none"
        # "playing": her whole reply had gone out and is in the history; "placed": the stream had closed a moment
        # before this Stop. Either way her line in the history is cut to what he heard.
        if state in ("playing", "placed"):
            mark_interrupted(body.session_id, getattr(client, "last_cut", {}).pop(body.session_id, ""))
        log_event(logger, "talk stop", event="talk_stop", session_id=body.session_id, status=state)
        return StopResponse(stopped=state != "none", state=state)
