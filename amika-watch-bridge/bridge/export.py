"""GET /export (spec 20.3: GDPR / CCPA "access" and "export"): one JSON of everything the Bridge keeps about the user.

What is in it, each section only when its feature runs on this Bridge (an empty list otherwise):
- chat_history: every line of the Phone's Chat (Watch, Phone and Lite turns), oldest first.
- digest_marks: the user's done / snooze / replied marks on threads, and muted senders (no message content: the
  digest itself is fetched live from Gmail/Outlook and never stored past its cache).
- settings: the user's settings as the Bridge holds them (defaults when never set).
- ideas, feedback: the user's own words, as kept (30 days each).
- journal: any `journal` table a later feature adds.
- scheduled_tasks (the user's own prompts and times), alerts (what she alerted about, 7 days), proactive_claims (which
  check-ins were shown on which day), approvals (what she asked leave for and the answer, without the internal
  payload), lab_runs (Amika Lab's timing reports).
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
    # v1.5 stores (other pieces' tables; an empty list on a Bridge without the feature)
    "scheduled_tasks": "SELECT id, cron, prompt, enabled, deliver, builtin, created_at, last_run_at, last_status "
                       "FROM scheduled_tasks ORDER BY created_at",
    "alerts": "SELECT id, kind, title, body, category, proactive, created_at FROM alerts ORDER BY created_at",
    "proactive_claims": "SELECT id, kind, local_day, created_at FROM proactive_claims ORDER BY created_at",
    "approvals": "SELECT id, kind, title, detail, risk, created_at, expires_at, decision, decided_at "
                 "FROM approvals ORDER BY created_at",
    "lab_runs": "SELECT run_id, received_at, body FROM lab_runs ORDER BY received_at",
}
BOOL_COLUMNS = {"active", "muted", "enabled", "builtin", "proactive"}
# The first eleven keys keep their place (format 1 as first shipped); later sections follow in this order.
LATER_SECTIONS = ("scheduled_tasks", "alerts", "proactive_claims", "approvals", "lab_runs")
# Every other table in bridge.db, and why it is not exported. tests/test_bridge_ops.py fails when a new table is
# in neither list, so a later feature has to decide.
NOT_EXPORTED: dict[str, str] = {
    "mail_tokens": "the Gmail/Outlook sign-in tokens: secrets, not data about the user",
    "bridge_settings": "exported as `settings`",
    "persona_summary": "Amika's persona as OpenAmika gave it: hers, not the user's",
    "ops_state": "OpenAmika's version and the hashes the version check compares",
}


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
        **{name: sections[name] for name in LATER_SECTIONS},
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
