"""The FastAPI app (spec 25.3). `create_app` takes its collaborators so tests can swap any of them."""
from __future__ import annotations

import asyncio
import base64
import hashlib
import importlib
import binascii
import logging
import time
from datetime import datetime
from typing import Callable, Literal
from zoneinfo import ZoneInfo

from fastapi import Depends, FastAPI, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, Response

from . import __version__, backstop, care_reply, medical, request_scope
from .auth import AuthFailure, AuthGuard
from .config import Settings
from .features import FEATURES, AppContext
from .storage import Storage
from .logging_setup import hash_ip, log_event, setup_logging
from .ollama_options import OllamaCalls
from .openamika_watch import probe_status
from .reply_confirm import ReplyConfirms
from .reply_rules import with_english_note
from . import agent_gate, reminders
from .eyes import routes as eyes_routes
from .openamika import (DID_NOT_HEAR, FALLBACK_TEXT, THINKING_TEXT, WAKING_TEXT, OpenAmikaClient, OpenAmikaDown, OpenAmikaWarming,
                        build_context_line, make_openamika, told_crisis)
from .schemas import (AudioRequest, AudioResponse, DigestResponse, HealthResponse, LookRequest, LookResponse, ReplyRequest, ReplyResponse,
                      TalkRequest, TalkResponse, MAX_UPLOAD_S)
from .triage import MockInbox, build_digest
from .vision import COULD_NOT_SEE, DARK_THRESHOLD, TOO_DARK, Describer, PhotoError, make_describer, photo_in_memory, prepare, wipe


MAX_AUDIO_BYTES = 15 * 48_000 + 48_000  # 15 s cap (spec 4.6) plus 1 s of slack


# Requests whose time alone says something private: a /moments/claim at 14:03 outside the morning window is a stress
# check-in (heart rate high while still). Not in the request log (lead decision, heart review r3).
UNLOGGED_PATHS = frozenset({"/moments/claim"})


def create_app(
    settings: Settings,
    openamika: OpenAmikaClient | None = None,
    describer: Describer | None = None,
    logger: logging.Logger | None = None,
    clock: Callable[[], float] = time.monotonic,
    now: Callable[[], datetime] | None = None,
    storage: Storage | None = None,
    features: list[str] | None = None,
) -> FastAPI:
    logger = logger or setup_logging(settings.log_dir, [settings.api_key, settings.api_key_next, settings.bridge_token_key,
                                                        settings.gmail_client_secret])
    tz = ZoneInfo(settings.timezone)
    now = now or (lambda: datetime.now(tz))
    openamika = openamika or make_openamika(settings, logger)  # OPENAMIKA_MODE: mock | live
    describer = describer or make_describer(settings.vision_provider, ollama_base_url=settings.ollama_base_url,
                                            vision_model=settings.vision_model, openamika_base_url=settings.openamika_base_url,
                                            openamika_vision_url=settings.openamika_vision_url,
                                            calls=OllamaCalls.from_settings(settings), timeout=settings.vision_timeout_s)
    guard = AuthGuard(settings.api_key, logger, clock, next_key=settings.api_key_next)
    storage = storage or Storage(settings.db_path)
    inbox = MockInbox(now=now())

    app = FastAPI(title="Amika Watch Bridge", version=__version__, docs_url=None, redoc_url=None, openapi_url=None)
    # Spec 25.5 said "CORS: allow * on LAN, but auth required" because the apps use native HTTP, not a browser. So no
    # CORS at all: a web page gets no access to the Bridge (bridge/hardening.py refuses browser requests, RT-03).

    @app.middleware("http")
    async def log_requests(request: Request, call_next):
        started = time.perf_counter()
        response = await call_next(request)
        response.headers["X-Server-Time"] = now().isoformat(timespec="seconds")  # spec 18.7 clock drift check
        if request.url.path in UNLOGGED_PATHS:
            return response
        log_event(logger, "request", method=request.method, path=request.url.path, status=response.status_code,
                  duration_ms=round((time.perf_counter() - started) * 1000, 1),
                  ip_hash=hash_ip(request.client.host if request.client else None))
        return response

    @app.exception_handler(AuthFailure)
    async def auth_failed(_request: Request, exc: AuthFailure):
        return JSONResponse({"error": exc.error}, status_code=exc.status)

    @app.exception_handler(RequestValidationError)
    async def invalid(_request: Request, exc: RequestValidationError):
        # Field names and reasons only; never echo the submitted values (they may hold message text or a photo).
        problems = [{"field": ".".join(str(p) for p in e["loc"][1:]), "problem": e["msg"]} for e in exc.errors()]
        return JSONResponse({"error": "invalid_request", "problems": problems}, status_code=422)

    async def require_key(request: Request) -> None:
        guard.check(request.client.host if request.client else "?", request.headers.get("X-API-Key"), request.url.path)

    authed = [Depends(require_key)]
    ctx = AppContext(settings=settings, logger=logger, storage=storage, now=now, authed=authed, openamika=openamika,
                     describer=describer, state={"inbox": inbox, "health_opt_in": False, "auth_guard": guard})
    app.state.ctx = ctx

    @app.get("/health", response_model=HealthResponse)
    async def health() -> HealthResponse:
        brain = await probe_status(ctx)  # a probe now; bridge/openamika_watch.py records it (spec 17.3)
        feed = ctx.state.get("digest_feed")  # bridge/messages.py; mock mode reports nothing, so "not_connected"
        mail = feed.health_status() if feed is not None else {}
        watch, version = ctx.state.get("openamika_watch"), ctx.state.get("version_check")
        pin = version.summary() if version is not None else {}
        return HealthResponse(status="ok", openamika=brain, gmail=mail.get("gmail", "not_connected"),
                              outlook=mail.get("outlook", "not_connected"), server_time=now().isoformat(timespec="seconds"),
                              version=__version__,
                              openamika_down_since=watch.summary()["openamika_down_since"] if watch is not None else None,
                              openamika_version=pin.get("openamika_version"), openamika_pinned=pin.get("openamika_pinned"))

    def unknown_user(user_id: str) -> JSONResponse | None:
        """Spec 24.1, 4.x: one user per Bridge (BRIDGE_USER_ID), so every device shares one OpenAmika memory. "main" is
        the apps' default and means that user; any other id is refused rather than mixed into that user's memory."""
        if user_id in ("main", settings.user_id):
            return None
        log_event(logger, "request for another user refused", logging.WARNING, event="unknown_user", error_kind="unknown_user")
        return JSONResponse({"error": "unknown_user"}, status_code=403)

    @app.post("/talk", response_model=TalkResponse, dependencies=authed)
    async def talk(body: TalkRequest):
        if (refused := unknown_user(body.user_id)) is not None:
            return refused
        # listen-ahead (the lead's review 5): a plain /talk or /audio turn of theirs ends a provisional turn still held
        # for that session, so a /talk/confirm after it confirms nothing
        if (release := ctx.state.get("talk_release")) is not None:
            release(body.session_id)
        count_turn = getattr(openamika, "person_turn", None)  # SOUL.md: every turn of theirs, whoever answers it
        if count_turn is not None:
            count_turn()
        # Health Context is opt-in (spec 2.7); a feature module flips ctx.state["health_opt_in"].
        context = body.context
        for enrich in ctx.state.get("talk_context_hooks", ()):  # e.g. bridge/health_context.py: the latest health values
            context = enrich(context)
        medical_question = medical.is_medical(body.text)  # the one place a turn is called medical (spec 18.2)
        # bridge/day_context.py: next events, weather, home. Cached values only: a slow service never holds a turn.
        extra = [part for hook in ctx.state.get("context_line_hooks", ()) for part in hook(context)]
        crisis = ctx.state.get("crisis_screen")
        by_phrase = crisis is not None and backstop.matches(body.text)
        context_line = build_context_line(context, include_health=bool(ctx.state.get("health_opt_in")), extra=extra,
                                          medical_question=medical_question,
                                          crisis=by_phrase)
        # Crisis care (D-31, bridge/crisis.py): the guard reads the user's words while OpenAmika answers; it holds
        # a mind's words to the closed list on a turn the phrases flagged (care_reply.py), and waits at most CRISIS_WAIT_MS for it once the reply is here.
        screening = crisis.start(body.text, medical=medical_question, session=body.session_id) if crisis is not None else None
        # Wrist part 4: "remind me ..." is answered here, not by her brain (it has no tools): her fixed line and the
        # reminder for the Watch, or the true "I can't set that one yet". Only on a turn the screening leaves alone
        # (reminders.vet waits for its verdict first): a flagged turn books nothing and goes to her brain.
        # AGENT.md (agent_gate.py): a reminder held for "ask first" is booked by their next turn's closed yes only
        held, said_no = agent_gate.held_reminder(ctx.state, body.session_id, body.text, now())
        asked = held or said_no or reminders.answer(body.text, body.context.time, body.context.timezone)
        vetted = held is None and said_no is None and asked is not None
        care = None
        if vetted:
            asked, care = await reminders.vet(asked, body.text, screening)
            asked = agent_gate.gate_reminder(ctx.state, body.session_id, asked, now())
        # web-eyes (bridge/eyes/routes.py): "look for ...", "what's trending on X", a yes to a held post. After the
        # screening's verdict, as a reminder: a flagged turn runs no tool (her fixed care line, the card beside it).
        eyes_routes.note_turn(ctx.state, body.text, now())  # the phrase backstop starts the tool host's care too
        seen = None
        if asked is None and held is None and said_no is None:
            answered = await eyes_routes.answer_turn(ctx.state, body.session_id, body.text, screening, now())
            if answered is not None:
                seen, care = answered  # seen None: flagged, nothing ran; her brain and the crisis path answer
                vetted = True
        # crisis-reach (d), D-469: a turn of their words to her brain is learned from there only once the whole
        # screening says clear (bridge/crisis.py LearnVerdict); the id rides in the turn's `message`, and her reply
        # waits for nothing more than before.
        verdict = None
        if crisis is not None and asked is None and seen is None:  # web-eyes' answer never reaches her brain
            from .crisis import LearnVerdict

            verdict = await LearnVerdict.follow(ctx.state, openamika, body.text, screening, sends=openamika.talk)

        async def care_for_turn():
            if vetted:  # already finished by reminders.vet
                if verdict is not None:
                    verdict.vetted(care)
                return care
            if screening is None:
                if verdict is not None:
                    verdict.done(None)
                return None
            try:
                found = await screening.finish()
            except Exception as exc:
                if verdict is not None:
                    verdict.failed(exc)
                raise
            if verdict is not None:
                verdict.done(found)
            return found
        try:
            try:
                if seen is not None:
                    answer = TalkResponse(text=seen.said, avatar_state="talking", emotion="casual_happy",
                                          eyes=eyes_routes.eyes_json(seen))
                    history = ctx.state.get("chat_history")
                    if history is not None:
                        history.add(body.session_id, "user", body.text)
                        history.add(body.session_id, "amika", eyes_routes.history_line(seen))
                    log_event(logger, "eyes", event="eyes", session_id=body.session_id, action=seen.tool,
                              status=seen.status, count=len(seen.items))
                elif asked is not None:
                    answer = TalkResponse(text=asked.text, avatar_state="talking", emotion="casual_happy", reminder=asked.reminder)
                    history = ctx.state.get("chat_history")
                    if history is not None:
                        history.add(body.session_id, "user", body.text)
                        history.add(body.session_id, "amika", asked.text)
                    log_event(logger, "reminder", event="reminder", session_id=body.session_id, status="set" if asked.reminder else "unread")
                else:
                    # What is left of TALK_TIMEOUT_S since the request arrived (on /audio, speech to text came out of it).
                    answer = await asyncio.wait_for(openamika.talk(body.text, context_line, body.session_id,
                                                                                   **({"verdict_id": verdict.id} if verdict else {}),
                                                                                   **told_crisis(openamika.talk, by_phrase)),
                                                    request_scope.remaining(settings.talk_timeout_s))
                hers = answer  # the object her line in the history is written from, once the response is out
                ctx.state["avatar"] = (getattr(answer, "avatar_state", "talking"), now())  # GET /avatar-state (bridge/avatar.py)
                if isinstance(answer, TalkResponse) and not answer.fallback:  # spec 16.4-h (bridge/reply_rules.py)
                    answer = answer.model_copy(update={"text": with_english_note(answer.text)})
                if screening is not None or vetted or verdict is not None:
                    answer.care = await care_for_turn()
                    # care-after, message E: a turn the phrases flagged says no words of a mind's off the closed list
                    if asked is None and seen is None and care_reply.fixed(answer.care, screening) \
                            and not care_reply.stands(hers.text):
                        hers.text = care_reply.LINE
                        answer = answer.model_copy(update={"text": care_reply.LINE, "audio_base64": None,
                                                           "avatar_state": "idle", "emotion": "intimate_worried"})
                        ctx.state["avatar"] = ("idle", now())
                return answer
            except asyncio.TimeoutError:
                reply, kind = TalkResponse(text=THINKING_TEXT, avatar_state="thinking", fallback=True, error="openamika_timeout"), "timeout"
            except OpenAmikaWarming:  # her brain is up, her model still warming: said at once, not after TALK_TIMEOUT_S
                reply, kind = TalkResponse(text=WAKING_TEXT, avatar_state="thinking", fallback=True, error="warming"), "warming"
            except OpenAmikaDown:
                reply, kind = TalkResponse(text=FALLBACK_TEXT, avatar_state="sad", fallback=True, error="openamika_down"), "down"
            if screening is not None or vetted or verdict is not None:  # her brain is down; their words are still screened
                reply.care = await care_for_turn()
        finally:
            if screening is not None:
                screening.cancel()
            if verdict is not None:
                verdict.close()
        ctx.state["avatar"] = (reply.avatar_state, now())
        log_event(logger, "talk fallback", logging.WARNING, event="talk_fallback", session_id=body.session_id, error_kind=kind)
        return JSONResponse({**reply.model_dump(), "fallbackText": reply.text}, status_code=503)

    @app.post("/audio", response_model=AudioResponse, dependencies=authed)
    async def audio(body: AudioRequest):
        """Spec 5.2: the Watch's utterance -> speech to text -> her reply. The PCM stays in RAM and is wiped."""
        try:
            pcm = bytearray(base64.b64decode(body.audio_base64, validate=True))
        except (binascii.Error, ValueError):
            return JSONResponse({"error": "audio_not_base64"}, status_code=400)
        try:
            if not pcm or len(pcm) % 2:
                return JSONResponse({"error": "audio_not_pcm16"}, status_code=400)
            if len(pcm) > MAX_AUDIO_BYTES or len(pcm) > MAX_UPLOAD_S * body.sample_rate * 2:
                return JSONResponse({"error": "audio_too_long"}, status_code=413)
            try:
                transcript = await asyncio.wait_for(openamika.transcribe(pcm, sample_rate=body.sample_rate),
                                                    request_scope.remaining(settings.talk_timeout_s))
            except (OpenAmikaDown, asyncio.TimeoutError):
                reply = AudioResponse(text=FALLBACK_TEXT, avatar_state="sad", fallback=True, error="openamika_down")
                log_event(logger, "audio fallback", logging.WARNING, event="talk_fallback", session_id=body.session_id, error_kind="stt")
                return JSONResponse({**reply.model_dump(), "fallbackText": reply.text}, status_code=503)
        finally:
            pcm[:] = bytes(len(pcm))
            pcm.clear()
        if not transcript.strip():
            return AudioResponse(text=DID_NOT_HEAR, avatar_state="idle", fallback=True, error="stt_empty")
        result = await talk(TalkRequest(session_id=body.session_id, text=transcript, context=body.context))
        if isinstance(result, JSONResponse):  # the brain-down / timeout fallback, already a 503
            return result
        return AudioResponse(**result.model_dump(), transcript=transcript)

    @app.get("/hourly-digest", response_model=DigestResponse, dependencies=authed)
    async def hourly_digest(request: Request, device: Literal["watch", "phone"] = Query("watch"), force_refresh: bool = False):
        if agent_gate.blocked(ctx.state, "mail.digest"):  # AGENT.md: mail.digest off (or ask first), no mail is read
            return JSONResponse({"error": agent_gate.TOOL_OFF}, status_code=403)
        feed = ctx.state.get("digest_feed")  # bridge/messages.py: mock or live (DIGEST_MODE), with mute/snooze/done
        digest = await feed.digest(device, force_refresh) if feed is not None else build_digest(inbox.items(), now(), device)
        if (evening := ctx.state.get("evening_summary")) is not None:  # wrist part 5: the 21:00 summary to book ahead
            digest = digest.model_copy(update={"evening": evening(digest.needs_reply_count, mail=digest.mail_connected)})
        etag = f'"{digest.digest_id}"'
        if digest.evening is not None:  # the summary moved, turned on or off, or tomorrow's: the devices hear it
            mark = hashlib.sha256(digest.evening.model_dump_json().encode()).hexdigest()[:12]
            etag = f'"{digest.digest_id}-{mark}"'
        log_event(logger, "digest", event="digest", digest_id=digest.digest_id, items=len(digest.items))
        if not force_refresh and request.headers.get("If-None-Match") == etag:
            return Response(status_code=304, headers={"ETag": etag})
        return JSONResponse(digest.model_dump(), headers={"ETag": etag})

    reply_confirms = ReplyConfirms()

    @app.post("/reply", response_model=ReplyResponse, dependencies=authed)
    async def reply(body: ReplyRequest):
        if agent_gate.gate(ctx.state, "mail.send") == "refuse":  # AGENT.md: mail.send off, nothing is sent
            return JSONResponse(ReplyResponse(success=False, error=agent_gate.TOOL_OFF).model_dump(), status_code=403)
        # A reply whose words the crisis screening flags is not sent (crisis-reach brief): 409, the draft is kept.
        from .crisis import HELD_FOR_CARE, held_for_care
        if await held_for_care(ctx.state, body.text):
            log_event(logger, "reply", event="reply", thread_id=body.thread_id, source=body.source, status=HELD_FOR_CARE)
            return JSONResponse(ReplyResponse(success=False, error=HELD_FOR_CARE).model_dump(), status_code=409)
        feed = ctx.state.get("digest_feed")
        # The client's `confirmed` alone sends nothing: this exact reply was asked about first (bridge/reply_confirm.py)
        to = feed.replies_to(body.source, body.thread_id) if feed is not None else ""
        reply_is, at = (body.source, body.thread_id, to, body.text), now()
        if not (reply_confirms.take(body.confirm, at, *reply_is) and body.confirmed):
            log_event(logger, "reply", event="reply", thread_id=body.thread_id, source=body.source, status="confirmation_required")
            return JSONResponse({**ReplyResponse(success=False, error="confirmation_required").model_dump(),
                                 "confirm": reply_confirms.ask(at, *reply_is), "to": to}, status_code=400)
        if feed is not None:  # live: Gmail send in the thread / Graph reply; moves the thread to WAITING
            code, error = await feed.reply(body.thread_id, body.source, body.text)
        else:
            code, error = (200, "") if inbox.reply(body.thread_id) else (404, "unknown_thread")
        log_event(logger, "reply", event="reply", thread_id=body.thread_id, source=body.source, status=error or "sent")
        if error:
            return JSONResponse(ReplyResponse(success=False, error=error).model_dump(), status_code=code)
        return ReplyResponse(success=True)

    @app.post("/look", response_model=LookResponse, dependencies=authed)
    async def look(body: LookRequest):
        stamp = now().isoformat(timespec="seconds")
        if agent_gate.blocked(ctx.state, "look"):  # AGENT.md: look off (or ask first), no photo is described
            return JSONResponse(LookResponse(description="", timestamp=stamp, photo_taken=False, error=agent_gate.TOOL_OFF).model_dump(),
                                status_code=403)
        if (refused := unknown_user(body.user_id)) is not None:
            return refused
        count_turn = getattr(openamika, "person_turn", None)  # SOUL.md (the lead's review 4): a Look is a turn of theirs
        if count_turn is not None:
            count_turn()
        if body.mode != "single":  # spec 24.1: Desk Mode is v2
            return JSONResponse(LookResponse(description="", timestamp=stamp, photo_taken=False, error="not_in_v1").model_dump(), status_code=400)
        if not body.photo_base64:
            # The Phone owns the camera (spec 4.2): the Bridge cannot take a photo, it only describes one.
            return JSONResponse(LookResponse(description="", timestamp=stamp, photo_taken=False, error="photo_required").model_dump(), status_code=400)
        try:
            with photo_in_memory(body.photo_base64, settings.max_photo_bytes) as photo:
                upright, brightness = prepare(photo)
                try:
                    if brightness < DARK_THRESHOLD:
                        # Spec 16.5: say it is too dark rather than let a model guess.
                        description, error = TOO_DARK, "too_dark"
                    else:
                        description, error = await asyncio.wait_for(describer.describe(upright), settings.vision_timeout_s), ""
                except Exception:
                    description, error = COULD_NOT_SEE, "vision_failed"
                finally:
                    wipe(upright)
        except PhotoError as exc:
            log_event(logger, "look rejected", logging.WARNING, event="look", error_kind=exc.error, photo_deleted=True)
            return JSONResponse(LookResponse(description="", timestamp=stamp, photo_taken=False, error=exc.error).model_dump(), status_code=exc.status)
        log_event(logger, "look", event="look", source=body.source, photo_deleted=True, error_kind=error or None)
        return LookResponse(description=description, timestamp=stamp, error=error)

    # Talk first (bridge/talk_first.py): on B-lite the Bridge's background calls to her model wait for a Talk.
    from .talk_first import TalkFirst, TalkFirstMiddleware

    ctx.state.setdefault("talk_first", TalkFirst())
    app.add_middleware(TalkFirstMiddleware, gate=ctx.state["talk_first"])
    for module_path in (FEATURES if features is None else features):
        importlib.import_module(module_path).register(app, ctx)
    for hook in ctx.state.pop("after_features", []):  # work that needs every feature loaded (bridge/features.py)
        hook()

    # When each request arrived (TALK_TIMEOUT_S counts from there) and what runs once its response has gone out.
    # Added last, so it wraps every other middleware and sees the response leave (a BaseHTTPMiddleware around it,
    # like log_requests, would hand it its own send).
    app.add_middleware(request_scope.RequestScopeMiddleware, logger=logger)
    return app
