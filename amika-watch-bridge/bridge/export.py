"""GET /export (spec 20.3: GDPR / CCPA "access" and "export"): one JSON of everything the Bridge keeps about the user.

What is in it, each section only when its feature runs on this Bridge (an empty list otherwise):
- chat_history: every line of the Phone's Chat (Watch, Phone and Lite turns), oldest first.
- digest_marks: the user's done / snooze / replied marks on threads, and muted senders (no message content: the
  digest itself is fetched live from Gmail/Outlook and never stored past its cache).
- settings: the user's settings as the Bridge holds them (defaults when never set).
- ideas, feedback: the user's own words, as kept (30 days each).
- journal: Our Story's entries (bridge/journal.py): day, text, when written, and whether a postcard exists. The
  postcard picture itself is not in the JSON (a PNG; the app shows it from the journal's own route).
- journal_day_events (what the day's entry is written from, kept until then), journal_settings (how long entries
  are kept).
- scheduled_tasks (the user's own prompts and times), alerts (what she alerted about, 7 days: every column, with
  where each one was delivered), proactive_claims (which check-ins were shown on which day), approvals (what she
  asked leave for and the answer), lab_runs (Amika Lab's timing reports).
Every column of an exported table is in it, except those in COLUMNS_LEFT_OUT, each with its reason (today one:
approvals.payload, the internal arguments of the action waiting for a yes, which can hold another person's
address and message text; its title and detail, which the user was shown, are exported).
- known_senders: one salted hash per address the user has written to (D-59 b, bridge/known_senders.py), and which
  account's Sent folder it came from. The Bridge keeps no address, so none can be listed.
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
    "journal": "SELECT day, body, created_at, postcard_status FROM journal_entries ORDER BY day",
    # v1.5 stores (other pieces' tables; an empty list on a Bridge without the feature)
    "scheduled_tasks": "SELECT id, cron, prompt, enabled, deliver, builtin, created_at, last_run_key, last_run_at, last_status "
                       "FROM scheduled_tasks ORDER BY created_at",
    "alerts": "SELECT id, kind, requested_kind, title, body, deep_link, category, data, proactive, local_day, created_at, "
              "channels FROM alerts ORDER BY created_at",
    "proactive_claims": "SELECT id, kind, local_day, created_at FROM proactive_claims ORDER BY created_at",
    "approvals": "SELECT id, kind, title, detail, risk, created_at, expires_at, decision, decided_at "
                 "FROM approvals ORDER BY created_at",
    "lab_runs": "SELECT run_id, received_at, body FROM lab_runs ORDER BY received_at",
    "known_senders": "SELECT source, address_hash FROM known_senders ORDER BY source, address_hash",
    "journal_day_events": "SELECT id, kind, detail, at FROM journal_day_events ORDER BY id",
    "journal_settings": "SELECT retention_days FROM journal_settings",
    # web-eyes (bridge/eyes/routes.py): what she found on the web for them, kept 7 days
    "eyes_notes": "SELECT at, tool, said, links FROM eyes_notes ORDER BY at",
}
BOOL_COLUMNS = {"active", "muted", "enabled", "builtin", "proactive"}
# The first eleven keys keep their place (format 1 as first shipped); later sections follow in this order.
LATER_SECTIONS = ("scheduled_tasks", "alerts", "proactive_claims", "approvals", "lab_runs", "known_senders",
                  "journal_day_events", "journal_settings", "eyes_notes")
# Columns of an exported table that are not exported, and why. tests/test_bridge_ops.py fails for a column that is
# in neither the query nor here.
COLUMNS_LEFT_OUT: dict[str, dict[str, str]] = {
    "approvals": {"payload": "the internal arguments of the waiting action (can hold another person's address and "
                             "message text); what the user was shown is in title and detail"},
    "journal_entries": {"postcard_job": "ComfyUI's id of the drawing job: internal",
                        "postcard_png": "the postcard picture: a PNG, not JSON; postcard_status says whether one exists"},
    "journal_settings": {"id": "always 1: the table has one row"},
}
# Every other table in bridge.db, and why it is not exported. tests/test_bridge_ops.py fails when a new table is
# in neither list, so a later feature has to decide.
NOT_EXPORTED: dict[str, str] = {
    "mail_tokens": "the Gmail/Outlook sign-in tokens: secrets, not data about the user",
    "bridge_settings": "exported as `settings`",
    "persona_summary": "Amika's persona as OpenAmika gave it: hers, not the user's",
    "ops_state": "OpenAmika's version and the hashes the version check compares",
    "journal_postcard_jobs": "which postcard drawing is queued in ComfyUI: internal, gone when the drawing is done",
    "known_senders_state": "the random salt of the known_senders hashes and when each Sent folder was last read",
    "outside_mark": "when other people's words last came into her conversation and how many turns ago: a time and a count, internal",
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
