"""A Look as her turn (docs/LOOK.md): `POST /look/stream`, the body of /look, answered as /talk/stream answers.

/look (bridge/app.py) gives a describer's sentence that the apps read in the system voice. Here she answers:

1. The photo is checked, turned upright, shrunk and stripped of metadata in RAM as on /look (bridge/vision.py), and
   wiped when the turn ends, however it ends (spec 13.6). It is never written anywhere.
2. Her brain sees it when her model can (amika-brain with gemma3:4b): the photo rides on one `message` with
   SEE_FOR_YOURSELF (bridge/look_words.py), and her reply streams sentence by sentence with her voice, exactly as a
   Talk's (bridge/streaming.py: the same events, chat history, voice per sentence; the apps route her voice and
   honour the charger rule as for a Talk). Too dark (spec 16.5): she is told, and says so in her words.
3. When her model cannot see (her brain answers "cannot see", or says `sees: false`; OpenAmika on a PC; the mock),
   or LOOK_EYES=describer (a setting; docs/PERF.md has the Intel runner's numbers for small vision models), the
   describer looks within VISION_TIMEOUT_S and she is told what it saw (TOLD_WHAT_IS_THERE). Its words, writing in
   the photo included, are outside text: an UNTRUSTED field of her context line, never the turn's text, so nothing
   in a photo is learned as the person's own words. A Look also counts as outside text for her hands (bridge/hands):
   what a photo says can't have her act, or send anything out, without their yes.
4. VISION_TIMEOUT_S bounds the wait for her first sentence. Past LOOK_NOTICE_S without one, a `status` event says
   STILL_LOOKING (instead of "Amika is thinking..."); past VISION_TIMEOUT_S, an `error` event `look_timeout` with
   LOOK_TOO_SLOW as its fallback text. The Watch waits longer than VISION_TIMEOUT_S (AmikaCore LookTiming).

Events: as /talk/stream (`status`, `text`, `sentence`, `done`, `error`), plus `look` first: {route: "her_eyes" |
"describer" | "too_dark"} (how she saw it; no picture, no words of it).
"""
from __future__ import annotations

import asyncio
import base64
import contextlib
import logging
import time
from contextlib import aclosing
from typing import AsyncIterator, Optional

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse, StreamingResponse

from . import agent_gate
from .features import AppContext
from .logging_setup import log_event
from .look_words import SEE_FOR_YOURSELF, STILL_LOOKING, TOLD_WHAT_IS_THERE, TOO_DARK_FOR_HER, WHAT_YOUR_EYES_SAW
from .openamika import THINKING_TEXT, CannotSee
from .sanitize import UNTRUSTED_RULE, untrusted
from .schemas import LookStreamRequest, TalkContext
from .vision import COULD_NOT_SEE, DARK_THRESHOLD, DESCRIPTION_LIMIT, PhotoError, photo_in_memory, prepare, wipe

LOOK_NOTICE_S = 5.0  # no first sentence yet: "still looking" (the Watch shows and says it)
LOOK_TOO_SLOW = "I couldn't get a good look in time. Try again?"
COULD_NOT_SEE_FOR_HER = ("(He points his iPhone camera at something and asks you to look, but you could not see the "
                         "photo clearly. Tell him, as yourself, in one short sentence.)")
USER_LINE = "[Look]"  # what his chat history keeps for the turn (never the photo, never the instruction)
SSE_HEADERS = {"Cache-Control": "no-store", "X-Accel-Buffering": "no"}


def with_photo_words(line: str, description: str) -> str:
    """Her context line with what the describer saw, as outside text (withheld when it reads like orders to an AI)."""
    field = untrusted(WHAT_YOUR_EYES_SAW, description, DESCRIPTION_LIMIT)
    if not field:
        return line
    line = f"{line} [{field}]".strip()
    return line if UNTRUSTED_RULE in line else f"{line} {UNTRUSTED_RULE}"


_END = object()


async def _pump(stream: AsyncIterator[tuple[str, dict]], queue: asyncio.Queue) -> None:
    """Her turn's events into `queue`, then _END or the exception. Waiting on the queue with a timeout leaves her turn
    running (a timeout on the generator itself would cancel it)."""
    try:
        async with aclosing(stream) as turn:
            async for item in turn:
                queue.put_nowait(item)
        queue.put_nowait(_END)
    except asyncio.CancelledError:
        raise
    except BaseException as exc:
        queue.put_nowait(exc)


def register(app: FastAPI, ctx: AppContext) -> None:
    settings, logger, client = ctx.settings, ctx.logger, ctx.openamika
    events = ctx.state.get("talk_events")
    if events is None:  # bridge.streaming is not loaded: no streamed Look either
        return
    unknown_user = ctx.state["talk_unknown_user"]

    async def told(photo: bytearray, line: str) -> tuple[str, str, str]:
        """The describer looks (VISION_TIMEOUT_S); she is told what it saw (on her context line), or that she could
        not see clearly. (the turn's text, her context line, the route)."""
        try:
            description = await asyncio.wait_for(ctx.describer.describe(photo), settings.vision_timeout_s)
            return TOLD_WHAT_IS_THERE, with_photo_words(line, description), "describer"
        except Exception as exc:
            log_event(logger, "look describer failed", logging.WARNING, event="look", error_kind=type(exc).__name__)
            return COULD_NOT_SEE_FOR_HER, line, "describer_failed"

    def her_turn(text: str, line: str, session_id: str, image: Optional[str]) -> AsyncIterator[tuple[str, dict]]:
        if hasattr(client, "talk_stream"):
            return client.talk_stream(text, line, session_id, image=image) if image else client.talk_stream(text, line, session_id)
        return whole(text, line, session_id)

    async def whole(text: str, line: str, session_id: str) -> AsyncIterator[tuple[str, dict]]:
        """A client without talk_stream (the mock): her reply from talk(), as one sentence."""
        yield "status", {"phase": "thinking", "detail": ""}
        reply = await client.talk(text, line, session_id)
        if not reply.fallback:
            yield "text", {"delta": reply.text}
            yield "status", {"phase": "speaking", "detail": ""}
            sentence = {"index": 0, "text": reply.text, "emotion": reply.emotion, "avatar_state": reply.avatar_state}
            if reply.audio_base64:
                sentence["audio_base64"] = reply.audio_base64
            yield "sentence", sentence
        yield "done", {**reply.model_dump(exclude={"audio_base64"}), "audio_base64": None, "timing": {}}

    def look_events(photo: bytearray, brightness: float, session_id: str, started: float):
        """The Look's events from her context line. Owns `photo` (the prepared one) and wipes it at the end."""

        async def source(line: str) -> AsyncIterator[tuple[str, dict]]:
            loop = asyncio.get_running_loop()
            first_by = started + settings.vision_timeout_s
            notice_at: Optional[float] = started + min(LOOK_NOTICE_S, settings.vision_timeout_s)
            route = ""
            try:
                image: Optional[str] = None
                if brightness < DARK_THRESHOLD:
                    text, route = TOO_DARK_FOR_HER, "too_dark"
                elif settings.look_eyes == "her" and hasattr(client, "talk_stream") and await _sees() is not False:
                    text, route, image = SEE_FOR_YOURSELF, "her_eyes", base64.b64encode(photo).decode()
                else:
                    text, line, route = await told(photo, line)
                if route != "too_dark" and (hands := ctx.state.get("hands")) is not None:
                    hands.saw_outside(ctx.now())
                yield "look", {"route": "describer" if route.startswith("describer") else route}
                spoken = False
                while True:
                    queue: asyncio.Queue = asyncio.Queue()
                    pump = loop.create_task(_pump(her_turn(text, line, session_id, image), queue))
                    image = None  # handed on once: the Bridge keeps no copy
                    try:
                        while True:
                            wait = None if spoken else max(0.0, min(first_by, notice_at or first_by) - loop.time())
                            try:
                                item = await asyncio.wait_for(queue.get(), wait)
                            except asyncio.TimeoutError:
                                if notice_at is not None and loop.time() < first_by:
                                    notice_at = None  # said once
                                    yield "status", {"phase": "thinking", "detail": STILL_LOOKING}
                                    continue
                                log_event(logger, "look timeout", logging.WARNING, event="look", error_kind="look_timeout")
                                yield "error", {"error": "look_timeout", "fallback_text": LOOK_TOO_SLOW}
                                return
                            if item is _END:
                                return
                            if isinstance(item, BaseException):
                                raise item
                            event, data = item
                            if event == "status" and data.get("detail") == THINKING_TEXT:
                                data = {**data, "detail": STILL_LOOKING}  # she is looking, not stuck
                            if event in ("text", "sentence"):
                                spoken = True
                            yield event, data
                    except CannotSee:
                        if spoken or route != "her_eyes":
                            raise
                        # Her model cannot take the photo: the describer looks, and she says what it saw
                        text, line, route = await told(photo, line)
                        log_event(logger, "look via describer", event="look", error_kind="cannot_see")
                    finally:
                        if not pump.done():
                            pump.cancel()  # given up (a timeout, a hang-up): her turn ends as an interruption
                            with contextlib.suppress(BaseException):
                                await pump
            finally:
                wipe(photo)  # the photo is gone with the turn (spec 13.6)
                log_event(logger, "look", event="look", source="look_stream", photo_deleted=True, status=route or None)

        async def _sees() -> Optional[bool]:
            sees = getattr(client, "brain_sees", None)
            return await sees() if sees is not None else None

        return source

    @app.post("/look/stream", dependencies=ctx.authed)
    async def look_stream(body: LookStreamRequest, request: Request):
        started = asyncio.get_running_loop().time()
        if agent_gate.blocked(ctx.state, "look"):  # AGENT.md: look off (or ask first), no photo is described
            return JSONResponse({"error": agent_gate.TOOL_OFF}, status_code=403)
        if (refused := unknown_user(body.user_id)) is not None:
            return refused
        if body.mode != "single":  # spec 24.1: Desk Mode is v2
            return JSONResponse({"error": "not_in_v1"}, status_code=400)
        if not body.photo_base64:
            return JSONResponse({"error": "photo_required"}, status_code=400)
        try:
            with photo_in_memory(body.photo_base64, settings.max_photo_bytes) as raw:
                photo, brightness = prepare(raw)  # the received bytes are wiped here; `photo` by the turn
        except PhotoError as exc:
            log_event(logger, "look rejected", logging.WARNING, event="look", error_kind=exc.error, photo_deleted=True)
            return JSONResponse({"error": exc.error}, status_code=exc.status)
        session_id = body.session_id or f"look-{int(time.time())}"
        context = body.context or TalkContext(time=ctx.now().isoformat(timespec="seconds"), timezone=settings.timezone)
        source = look_events(photo, brightness, session_id, started)
        stream = events(request, session_id, SEE_FOR_YOURSELF, context, time.monotonic(), look=source, user_line=USER_LINE)

        async def guarded() -> AsyncIterator[bytes]:
            ran = False
            try:
                async for chunk in stream:
                    ran = True
                    yield chunk
            finally:
                if not ran:
                    wipe(photo)  # the client left before the turn began
        return StreamingResponse(guarded(), media_type="text/event-stream", headers=SSE_HEADERS)


__all__ = ["register", "LOOK_NOTICE_S", "LOOK_TOO_SLOW", "COULD_NOT_SEE", "USER_LINE"]
