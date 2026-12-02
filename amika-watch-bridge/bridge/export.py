"""GET /export (spec 20.3: GDPR / CCPA "access" and "export"): one JSON of everything the Bridge keeps about the user.

What is in it, each section only when its feature runs on this Bridge (an empty list otherwise):
- chat_history: every line of the Phone's Chat (Watch, Phone and Lite turns), oldest first.
- digest_marks: the user's done / snooze / replied marks on threads, and muted senders (no message content: the
  digest itself is fetched live from Gmail/Outlook and never stored past its cache).
- settings: the user's settings as the Bridge holds them (defaults when never set).
- ideas, feedback: the user's own words, as kept (30 days each).
- journal: any `journal` table a later feature adds.
Not in it, because the Bridge never stores them: mail bodies, photos, audio, health values (only the latest, in RAM,
and only with Health Context on), and the mail tokens (secrets, not data about the user).

Authed with the API key, and like everything on the Bridge refused from a public address (BRIDGE_LAN_ONLY). The
answer is never logged: the log line holds the section names and row counts only.
"""
from __future__ import annotations

import json
import sqlite3
from typing import Any

from fastapi import FastAPI
from fastapi.responses import JSONResponse

from . import __version__
from .features import AppContext
from .logging_setup import log_event
from .schemas import BridgeSettings

EXPORT_FORMAT = 1

# section -> one fixed query. Only these columns: no internal payloads, no secrets.
QUERIES: dict[str, str] = {
    "chat_history": "SELECT id, session_id, role, text, at FROM chat_history ORDER BY id",
    "digest_marks": "SELECT source, thread_id, kind, active, until, updated_at FROM digest_marks ORDER BY updated_at",
    "muted_senders": "SELECT sender_email, muted, updated_at FROM muted_senders ORDER BY updated_at",
    "ideas": "SELECT id, text, source, created_at, received_at FROM ideas ORDER BY received_at",
    "feedback": "SELECT id, created_at, said, should_say, session_id FROM feedback ORDER BY created_at",
    "journal": "SELECT * FROM journal",
}
BOOL_COLUMNS = {"active", "muted"}


def _rows(ctx: AppContext, section: str) -> list[dict[str, Any]]:
    try:
        rows = ctx.storage.query(QUERIES[section])
    except sqlite3.Error:  # the feature that owns the table is not on this Bridge
        return []
    return [{c: (bool(r[c]) if c in BOOL_COLUMNS else r[c]) for c in r.keys()} for r in rows]


def build_export(ctx: AppContext) -> dict[str, Any]:
    current = ctx.state.get("bridge_settings")
    settings = (current if isinstance(current, BridgeSettings) else BridgeSettings()).model_dump()
    sections = {name: _rows(ctx, name) for name in QUERIES}
    return {
        "format": EXPORT_FORMAT,
        "exported_at": ctx.now().isoformat(timespec="seconds"),
        "bridge_version": __version__,
        "user_id": ctx.settings.user_id,
        "chat_history": sections["chat_history"],
        "digest_marks": sections["digest_marks"],
        "muted_senders": sections["muted_senders"],
        "settings": settings,
        "ideas": sections["ideas"],
        "feedback": sections["feedback"],
        "journal": sections["journal"],
        "not_included": ["mail bodies (never stored)", "photos (never stored)", "audio (never stored)",
                         "health values (never stored)", "mail tokens (secrets)"],
    }


def register(app: FastAPI, ctx: AppContext) -> None:
    @app.get("/export", dependencies=ctx.authed)
    async def export() -> JSONResponse:
        body = build_export(ctx)
        counts = {k: len(v) for k, v in body.items() if isinstance(v, list) and k != "not_included"}
        log_event(ctx.logger, "data export", event="export", component="export", store_counts=counts)
        # no-store: the answer holds the user's words; nothing on the way should keep a copy.
        return JSONResponse(json.loads(json.dumps(body, default=str)), headers={"Cache-Control": "no-store"})
