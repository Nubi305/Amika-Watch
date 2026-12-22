"""Her memory and her care for turns the iPhone answers itself (docs/PHONE_BRAIN.md, decision D-70).

The iPhone's on-device model may answer a live turn when the Mac is slow. She must still be herself there, so the
iPhone asks this Bridge for three things, each on its own route (X-API-Key):

- `POST /brain/recall` {text} -> {facts, moments, core, block, source, asks_ai}: what her brain's recall would put in her
  context for this message (amika-brain `POST /api/build_f/recall`, no model call). The iPhone waits 300 ms in all, so
  her brain gets RECALL_TIMEOUT_S; late, down, or a brain without the route (OpenAmika itself, mock mode): `source`
  "none" and nothing else, and the iPhone uses the core facts it kept from the last good answer. `asks_ai`: her
  brain's honesty rule (D-65) calls the message a sincere "are you an AI?"; the iPhone then leaves the turn to her.
- `POST /brain/turns` {turns: [{turn_id, session_id, user, amika, at}]} -> {filed, skipped, stored, brain}: after such
  a turn, his words and her reply. They join M4's chat history (as bridge/lite_history.py does, same table, a retried
  upload skipped line by line) and are filed in her brain as its own turns are (`POST /api/build_f/turns`, a known
  `turn_id` skipped). Her brain unreachable: 503, and the iPhone keeps the turns for the next try. A brain without
  the route: `brain` "none", and the turns are in the chat history only.
- `POST /brain/screen` {text} -> {care}: the crisis guard and the medical rule on his words (bridge/crisis.py through
  the same `start`/`finish` as /talk), for the card and the note beside a reply the Bridge never saw. The iPhone asks
  in parallel and never holds her words for it.

- `POST /brain/probe` {} -> {probed, first_word_ms, reason}: her brain's first token for a fixed short prompt
  (amika-brain `POST /api/build_f/probe`: no history, nothing filed or spoken). The iPhone asks it at most every 30
  minutes so Auto can tell a slow Mac got fast again without a slow turn of his. Not while a Talk is being answered
  here (studio's talk marker, bridge/fallback_voice.py `TalkMarker`) or there (her brain says 409): `reason` "talking"
  or "busy", and no number.

Nothing he or she said is logged: event names and counts only.
"""
from __future__ import annotations

import logging
from datetime import datetime
from pathlib import Path
from typing import Any, Awaitable, Callable, List, Optional

import httpx
from fastapi import FastAPI
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from . import chat_history
from .fallback_voice import TALK_MARKER
from .care_hook import care_json, medical_rule
from .features import AppContext
from .logging_setup import log_event

RECALL_TIMEOUT_S = 0.25
FILE_TIMEOUT_S = 5.0
RECALL_PATH = "/api/build_f/recall"
PROBE_PATH = "/api/build_f/probe"
PROBE_TIMEOUT_S = 28.0  # her brain gives up at 25 s; the iPhone waits 30
TURNS_PATH = "/api/build_f/turns"
MAX_TURNS = 50  # = PhoneTurnOutbox.capacity on the iPhone
MAX_TEXT = 2000
MAX_FACTS, MAX_MOMENTS, MAX_LINE = 12, 3, 420

# (path, json body, timeout) -> (status, json or None). Raises when her brain cannot be reached.
Poster = Callable[[str, dict, float], Awaitable[tuple[int, Any]]]


class RecallIn(BaseModel):
    text: str = Field(max_length=MAX_TEXT)


class RecallOut(BaseModel):
    facts: List[str] = []
    moments: List[str] = []
    core: List[str] = []
    block: str = ""
    source: str = "none"  # "brain" | "none"
    asks_ai: bool = False


class PhoneTurnIn(BaseModel):
    turn_id: str = Field(min_length=1, max_length=80)
    session_id: str = Field(min_length=1, max_length=128)
    user: str = Field(min_length=1, max_length=MAX_TEXT)
    amika: str = Field(min_length=1, max_length=MAX_TEXT)
    at: str = Field(max_length=40)
    forgot: Optional[List[str]] = Field(default=None, max_length=200)  # "Forget that.": the turns that went on the iPhone


class PhoneTurnsIn(BaseModel):
    turns: List[PhoneTurnIn] = Field(max_length=MAX_TURNS)


class PhoneTurnsOut(BaseModel):
    filed: int = 0  # turns her brain took
    skipped: int = 0  # turns her brain already had
    stored: int = 0  # chat-history lines written
    brain: str = "none"  # "filed" | "none" (no such route: OpenAmika itself, mock mode)
    error: str = ""


class ProbeOut(BaseModel):
    probed: bool = False
    first_word_ms: Optional[float] = None
    reason: str = ""  # "" | "talking" | "busy" | "no_route" | "unreachable"


class ScreenIn(BaseModel):
    text: str = Field(max_length=MAX_TEXT)


def http_poster(brain_url: str) -> Poster:
    async def post(path: str, body: dict, timeout: float) -> tuple[int, Any]:
        # A server-side request with no Origin header, as her brain expects (amika-brain brain.py `guard`).
        async with httpx.AsyncClient(timeout=timeout, follow_redirects=False) as client:
            response = await client.post(brain_url.rstrip("/") + path, json=body)
            try:
                data = response.json()
            except ValueError:
                data = None
            return response.status_code, data

    return post


def _lines(value: Any, most: int) -> list[str]:
    if not isinstance(value, list):
        return []
    return [" ".join(item.split())[:MAX_LINE] for item in value if isinstance(item, str) and item.strip()][:most]


def _when(at: str, fallback: datetime) -> str:
    try:
        return datetime.fromisoformat(at).isoformat(timespec="seconds")
    except ValueError:
        return fallback.isoformat(timespec="seconds")


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(chat_history.STORE)  # idempotent; the table is M4's
    table = chat_history.TABLE
    poster: Optional[Poster] = ctx.state.get("phone_brain_poster")
    if poster is None and ctx.settings.openamika_mode != "mock":
        poster = http_poster(ctx.settings.openamika_brain_url)

    @app.post("/brain/recall", response_model=RecallOut, dependencies=ctx.authed)
    async def recall(body: RecallIn) -> RecallOut:
        out, error_kind = RecallOut(), None
        if poster is not None:
            try:
                status, data = await poster(RECALL_PATH, {"message": body.text}, RECALL_TIMEOUT_S)
                if status == 200 and isinstance(data, dict) and data.get("ok", True):
                    out = RecallOut(facts=_lines(data.get("facts"), MAX_FACTS), moments=_lines(data.get("moments"), MAX_MOMENTS),
                                    core=_lines(data.get("core"), MAX_FACTS), source="brain",
                                    asks_ai=data.get("asks_ai") is True)
                    # Her brain's own block when nothing was cut from it, so the iPhone reads what her model would.
                    block = data.get("block")
                    whole = out.facts == data.get("facts") and out.moments == data.get("moments")
                    out.block = block if whole and isinstance(block, str) else ""
                else:
                    error_kind = "no_route" if status == 404 else "recall_refused"
            except Exception as exc:
                error_kind = "timeout" if isinstance(exc, httpx.TimeoutException) else "brain_unreachable"
        log_event(ctx.logger, "phone recall", logging.INFO, event="phone_recall", source=out.source, error_kind=error_kind,
                  count=len(out.facts) + len(out.moments))
        return out

    def add_line(session_id: str, role: str, text: str, at: str) -> bool:
        # `table` is chat_history.TABLE, a module constant; every value is a ? parameter (docs/SECURITY.md, B608).
        seen = ctx.storage.query(f"SELECT 1 FROM {table} WHERE session_id = ? AND role = ? AND text = ? AND at = ?",  # nosec B608
                                 (session_id, role, text, at))
        if seen:
            return False
        ctx.storage.execute(f"INSERT INTO {table} (session_id, role, text, at) VALUES (?, ?, ?, ?)",  # nosec B608
                            (session_id, role, text, at))
        return True

    @app.post("/brain/turns", response_model=PhoneTurnsOut, dependencies=ctx.authed)
    async def file_turns(body: PhoneTurnsIn):
        out = PhoneTurnsOut()
        turns = sorted(body.turns, key=lambda t: _when(t.at, ctx.now()))
        for turn in turns:
            at = _when(turn.at, ctx.now())
            out.stored += add_line(turn.session_id, "user", turn.user, at) + add_line(turn.session_id, "amika", turn.amika, at)
        ctx.storage.execute(chat_history._KEEP_NEWEST)
        status_code = 200
        if poster is not None and turns:
            try:
                payload = {"turns": [{"turn_id": t.turn_id, "user": t.user, "reply": t.amika,
                                      **({} if t.forgot is None else {"forgot": t.forgot})} for t in turns]}
                status, data = await poster(TURNS_PATH, payload, FILE_TIMEOUT_S)
                if status == 200 and isinstance(data, dict) and data.get("ok", True):
                    out.brain = "filed"
                    out.filed, out.skipped = int(data.get("filed") or 0), int(data.get("skipped") or 0)
                elif status in (404, 405):
                    out.error = "no_route"  # a brain that cannot be told (OpenAmika itself): nothing to retry
                else:
                    out.error, status_code = ("brain_busy" if status == 409 else "brain_refused"), 503
            except Exception:
                out.error, status_code = "brain_unreachable", 503
        log_event(ctx.logger, "phone turns", logging.INFO if status_code == 200 else logging.WARNING, event="phone_turns",
                  count=len(turns), filed=out.filed, brain=out.brain, error_kind=out.error or None)
        return out if status_code == 200 else JSONResponse(out.model_dump(), status_code=status_code)

    def talking() -> bool:
        voice = ctx.state.get("fallback_voice")
        folder = getattr(voice, "folder", None)
        return folder is not None and (Path(folder) / TALK_MARKER).exists()

    @app.post("/brain/probe", response_model=ProbeOut, dependencies=ctx.authed)
    async def probe() -> ProbeOut:
        out = ProbeOut(reason="no_route")
        if talking():
            out.reason = "talking"
        elif poster is not None:
            try:
                status, data = await poster(PROBE_PATH, {}, PROBE_TIMEOUT_S)
                ms = data.get("first_word_ms") if isinstance(data, dict) else None
                if status == 200 and isinstance(ms, (int, float)) and not isinstance(ms, bool) and 0 <= ms < 600_000:
                    out = ProbeOut(probed=True, first_word_ms=round(float(ms), 1))
                else:
                    out.reason = "busy" if status == 409 else "no_route" if status in (404, 405) else "unreachable"
            except Exception:
                out.reason = "unreachable"
        log_event(ctx.logger, "phone probe", logging.INFO, event="phone_probe", probed=out.probed, error_kind=out.reason or None,
                  ms=out.first_word_ms)
        return out

    @app.post("/brain/screen", dependencies=ctx.authed)
    async def screen(body: ScreenIn) -> dict:
        crisis = ctx.state.get("crisis_screen")
        care = None
        if crisis is not None:
            rule = medical_rule()
            screening = crisis.start(body.text, medical=bool(rule(body.text)) if rule else False)
            if screening is not None:
                care = care_json(await screening.finish())
        log_event(ctx.logger, "phone screen", logging.INFO, event="phone_screen", screened=crisis is not None)
        return {"care": care, "screened": crisis is not None}
