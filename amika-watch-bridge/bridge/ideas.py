"""Quick Idea (steal list #17, docs/V15_DESIGN.md section 7): short ideas dictated on the Watch, kept for 30 days.

POST /ideas {text, id?, created_at?, source}  -> 201 {idea, duplicate: false}; the same `id` again -> 200 {idea, duplicate: true}
GET  /ideas?since=<ISO time>&limit=          -> {ideas: [...]} oldest first, received after `since`

The Watch queues ideas while the iPhone or the Bridge is away and sends them again later, so the client's `id`
makes a resend harmless (idempotent). Times are stored and returned in UTC. The text is the user's own words: it is
kept as dictated, minus control characters, and never written to the log.
"""
from __future__ import annotations

import logging
import re
import sqlite3
import unicodedata
import uuid
from datetime import datetime, timedelta, timezone
from typing import List, Literal, Optional

from fastapi import FastAPI, Query
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

from .features import AppContext
from .logging_setup import log_event
from .storage import StoreSpec

RETENTION = timedelta(days=30)
MAX_IDEA_TEXT = 1000
_ID = re.compile(r"^[A-Za-z0-9-]{1,64}$")

SCHEMA = """
CREATE TABLE IF NOT EXISTS ideas (
    id TEXT PRIMARY KEY,
    text TEXT NOT NULL,
    source TEXT NOT NULL,
    created_at TEXT NOT NULL,
    received_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS ideas_received ON ideas (received_at);
"""


class IdeaRequest(BaseModel):
    text: str = Field(min_length=1, max_length=MAX_IDEA_TEXT)
    id: Optional[str] = Field(default=None, max_length=64)
    created_at: Optional[str] = Field(default=None, max_length=64)
    source: Literal["watch", "phone"] = "watch"

    @field_validator("id")
    @classmethod
    def _id_shape(cls, value: Optional[str]) -> Optional[str]:
        if value is not None and not _ID.match(value):
            raise ValueError("id must be 1-64 letters, digits or dashes")
        return value

    @field_validator("created_at")
    @classmethod
    def _iso_time(cls, value: Optional[str]) -> Optional[str]:
        if value is not None:
            parse_time(value)
        return value


class Idea(BaseModel):
    id: str
    text: str
    source: str
    created_at: str
    received_at: str


class IdeaResponse(BaseModel):
    idea: Idea
    duplicate: bool


class IdeasResponse(BaseModel):
    ideas: List[Idea]


def parse_time(text: str) -> datetime:
    """ISO 8601 -> aware UTC datetime. A time without an offset is refused (it would be ambiguous)."""
    try:
        value = datetime.fromisoformat(text.replace("Z", "+00:00"))
        if value.tzinfo is None:
            raise ValueError("time needs an offset, e.g. 2026-12-01T15:00:00-05:00")
        return value.astimezone(timezone.utc)
    except OverflowError as exc:  # e.g. 0001-01-01T00:00:00+05:00 falls before year 1 in UTC: a 422, not a 500
        raise ValueError("time out of range") from exc


def utc_text(value: datetime) -> str:
    return value.astimezone(timezone.utc).isoformat(timespec="seconds")


def received_stamp(value: datetime) -> str:
    """received_at: UTC with microseconds, so it can serve as the GET /ideas `since` cursor."""
    return value.astimezone(timezone.utc).isoformat(timespec="microseconds")


def clean_idea(text: str) -> str:
    """Drops control characters (Cc, keeps newlines), unassigned and private-use characters, trims. Format characters
    (Cf: zero-width joiner and non-joiner) stay: they hold emoji sequences and Persian or Indic words together.
    Brackets and wording stay: these are the user's own words."""
    kept = "".join(ch for ch in text if ch == "\n" or unicodedata.category(ch) not in ("Cc", "Cs", "Co", "Cn"))
    return kept.strip()


def _purge(conn: sqlite3.Connection, now: datetime) -> int:
    return conn.execute("DELETE FROM ideas WHERE received_at < ?", (received_stamp(now - RETENTION),)).rowcount


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM ideas").rowcount


STORE = StoreSpec(name="ideas", schema=SCHEMA, purge=_purge, wipe=_wipe)


def _row(row: sqlite3.Row) -> Idea:
    return Idea(id=row["id"], text=row["text"], source=row["source"], created_at=row["created_at"], received_at=row["received_at"])


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(STORE)

    @app.post("/ideas", response_model=IdeaResponse, status_code=201, dependencies=ctx.authed)
    async def add_idea(body: IdeaRequest):
        text = clean_idea(body.text)
        if not text:
            return JSONResponse({"error": "invalid_request", "problems": [{"field": "text", "problem": "empty"}]}, status_code=422)
        # A note whose words the crisis screening flags is not kept (crisis-reach brief). 422: the Watch's relay
        # drops it rather than sending it again (AmikaCore Ideas.swift).
        from .crisis import HELD_FOR_CARE, held_for_care
        if await held_for_care(ctx.state, text):
            log_event(ctx.logger, "idea", event="idea", status=HELD_FOR_CARE, source=body.source)
            return JSONResponse({"error": HELD_FOR_CARE}, status_code=422)
        idea_id = body.id or str(uuid.uuid4())
        existing = ctx.storage.query("SELECT * FROM ideas WHERE id = ?", (idea_id,))
        if existing:
            log_event(ctx.logger, "idea", event="idea", status="duplicate", source=body.source)
            return JSONResponse(IdeaResponse(idea=_row(existing[0]), duplicate=True).model_dump(), status_code=200)
        # Strictly increasing, so ideas received in the same instant still page correctly with `since`.
        received_at = ctx.now()
        latest = ctx.storage.query("SELECT MAX(received_at) AS m FROM ideas")
        if latest and latest[0]["m"]:
            received_at = max(received_at, parse_time(latest[0]["m"]) + timedelta(microseconds=1))
        received = received_stamp(received_at)
        created = utc_text(parse_time(body.created_at)) if body.created_at else utc_text(received_at)
        ctx.storage.execute("INSERT INTO ideas (id, text, source, created_at, received_at) VALUES (?, ?, ?, ?, ?)",
                            (idea_id, text, body.source, created, received))
        log_event(ctx.logger, "idea", event="idea", status="saved", source=body.source)
        return IdeaResponse(idea=Idea(id=idea_id, text=text, source=body.source, created_at=created, received_at=received),
                            duplicate=False)

    @app.get("/ideas", response_model=IdeasResponse, dependencies=ctx.authed)
    async def list_ideas(since: Optional[str] = Query(None, max_length=64), limit: int = Query(100, ge=1, le=500)):
        floor = ""
        if since:
            try:
                floor = received_stamp(parse_time(since))
            except ValueError:
                return JSONResponse({"error": "invalid_request", "problems": [{"field": "since", "problem": "not an ISO time with offset"}]},
                                    status_code=422)
        rows = ctx.storage.query("SELECT * FROM ideas WHERE received_at > ? ORDER BY received_at, id LIMIT ?", (floor, limit))
        log_event(ctx.logger, "ideas listed", logging.INFO, event="ideas", count=len(rows))
        return IdeasResponse(ideas=[_row(r) for r in rows])
