"""GET /persona/summary: a SHORT summary of Amika's persona for Lite Amika on the iPhone (docs/LITE.md).

Her persona lives in OpenAmika (spec 18.2). The iPhone fetches this summary while the Bridge is up and caches it,
so that when the PC is asleep its on-device model can answer as a clearly labelled "lite" Amika. The summary is
made of short VERBATIM excerpts of her own persona (OpenAmika's `/api/build_f/persona/simple`, read-only GET on the
brain), cut to a length: never a rewritten personality. In mock mode, or before OpenAmika has ever answered, it is
a fixed neutral fallback that only says who she is.

The last good summary is kept in bridge.db, so a Bridge restart while OpenAmika is down still serves it.
"""
from __future__ import annotations

import hashlib
import json
import logging
import sqlite3
from datetime import datetime
from typing import Any, Awaitable, Callable

import httpx
from fastapi import FastAPI

from .logging_setup import log_event
from .sanitize import clean_untrusted
from .storage import StoreSpec

MAX_SUMMARY_CHARS = 600
# Section names of OpenAmika's surface template (brain/表层.txt) worth a lite reply, in order of use.
STORY_SECTIONS = ("WHO YOU ARE", "PERSONALITY", "YOUR DAYS HERE")
PIECE_CHARS = {"WHO YOU ARE": 260, "PERSONALITY": 200, "YOUR DAYS HERE": 120, "communication_style": 160}
FALLBACK_SUMMARY = "You are Amika, his companion from OpenAmika. Your full self lives on his Mac."
PERSONA_PATH = "/api/build_f/persona/simple"
FETCH_TIMEOUT_S = 3.0

Fetcher = Callable[[], Awaitable[dict[str, Any]]]

SCHEMA = """
CREATE TABLE IF NOT EXISTS persona_summary (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    body TEXT NOT NULL,
    fetched_at TEXT NOT NULL
);
"""


def _purge(conn: sqlite3.Connection, now: datetime) -> int:
    return 0  # one row, replaced on every live fetch; nothing ages out


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM persona_summary").rowcount


def _fill(text: str, names: dict[str, str]) -> str:
    for key, value in names.items():
        text = text.replace("{" + key + "}", value)
    return text


def summarize(simple: dict[str, Any], limit: int = MAX_SUMMARY_CHARS) -> dict[str, str]:
    """OpenAmika's /persona/simple answer -> {persona_name, user_name, summary}. Excerpts only, cut to `limit`."""
    persona = clean_untrusted(str(simple.get("persona_name") or "Amika"), 40) or "Amika"
    user = clean_untrusted(str(simple.get("user_name") or ""), 40)
    names = {"persona_name": persona, "user_name": user or "him", "city": "his city"}
    story = {str(s.get("key", "")).strip().upper(): str(s.get("text", "")) for s in simple.get("story") or [] if isinstance(s, dict)}
    about = simple.get("about") if isinstance(simple.get("about"), dict) else {}
    pieces = [(name, story.get(name, "")) for name in STORY_SECTIONS]
    pieces.append(("communication_style", str(about.get("communication_style") or "")))
    parts = [clean_untrusted(_fill(text, names), PIECE_CHARS[name]) for name, text in pieces]
    body = " ".join(p for p in parts if p)
    summary = clean_untrusted(f"You are {persona}. {body}" if body else FALLBACK_SUMMARY, limit)
    return {"persona_name": persona, "user_name": user, "summary": summary}


def http_fetcher(brain_url: str) -> Fetcher:
    async def fetch() -> dict[str, Any]:
        # A server-side GET with no Origin header, as the brain expects (docs/V15_DESIGN.md section 0).
        async with httpx.AsyncClient(timeout=FETCH_TIMEOUT_S, follow_redirects=False) as client:
            response = await client.get(brain_url.rstrip("/") + PERSONA_PATH)
            response.raise_for_status()
            data = response.json()
            if not isinstance(data, dict) or not data.get("ok", True):
                raise ValueError("persona answer not ok")
            return data

    return fetch


def register(app: FastAPI, ctx) -> None:
    ctx.storage.register(StoreSpec(name="persona_summary", schema=SCHEMA, purge=_purge, wipe=_wipe))
    fetcher: Fetcher | None = ctx.state.get("persona_fetcher")
    if fetcher is None and ctx.settings.openamika_mode != "mock":
        fetcher = http_fetcher(ctx.settings.openamika_brain_url)

    def cached() -> dict[str, Any] | None:
        rows = ctx.storage.query("SELECT body FROM persona_summary WHERE id = 1")
        return json.loads(rows[0]["body"]) if rows else None

    @app.get("/persona/summary", dependencies=ctx.authed)
    async def persona_summary():
        stamp = ctx.now().isoformat(timespec="seconds")
        body: dict[str, Any] | None = None
        error_kind = None
        if fetcher is not None:
            try:
                fresh = summarize(await fetcher())
                body = {**fresh, "source": "openamika", "fetched_at": stamp}
                ctx.storage.execute("INSERT OR REPLACE INTO persona_summary (id, body, fetched_at) VALUES (1, ?, ?)",
                                    (json.dumps(body), stamp))
            except Exception:
                error_kind = "persona_fetch_failed"
                body = cached()
        if body is None:
            body = {"persona_name": "Amika", "user_name": "", "summary": FALLBACK_SUMMARY, "source": "fallback", "fetched_at": stamp}
        body["stale"] = error_kind is not None and body["source"] == "openamika"
        body["max_chars"] = MAX_SUMMARY_CHARS
        body["summary_id"] = hashlib.sha256(body["summary"].encode()).hexdigest()[:12]
        log_event(ctx.logger, "persona summary", logging.WARNING if error_kind else logging.INFO, event="persona_summary",
                  source=body["source"], error_kind=error_kind)
        return body
