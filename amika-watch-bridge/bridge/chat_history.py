"""Chat history for the Phone's Chat view (spec 18.2, 20.2, 25.3): `GET /chat/history?limit=50`.

Every turn is kept in bridge.db as two lines, `user` (what he said or typed; for a spoken turn, the transcript)
and `amika` (her reply), each with its session_id and time. Mock and live mode alike: the recorder wraps the
OpenAmika client's `talk`, which both `/talk` and `/audio` go through. A reply that is a fallback ("Amika is
sleeping…") is not hers, so only his line is kept for that turn. Her line is written once the response has gone
out, and only if it went out within TALK_TIMEOUT_S of the request's arrival (after that the app had given up on it,
and her brain is not told she said it either: bridge/openamika_live.py).

At most 500 lines (spec 20.2 "Bridge (SQLite, max 500)"): every insert drops lines past the newest 500, and the
daily purge does the same. Delete All wipes them. The text is never logged; the log gets counts only.
"""
from __future__ import annotations

import inspect
import logging
from typing import Any

from fastapi import FastAPI, Query

from . import request_scope
from .features import AppContext
from .logging_setup import log_event
from .schemas import ChatHistoryResponse, ChatTurn
from .storage import StoreSpec

MAX_LINES = 500
TABLE = "chat_history"
SCHEMA = f"""
CREATE TABLE IF NOT EXISTS {TABLE} (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    session_id TEXT NOT NULL,
    role TEXT NOT NULL,
    text TEXT NOT NULL,
    at TEXT NOT NULL
);
"""
_KEEP_NEWEST = f"DELETE FROM {TABLE} WHERE id NOT IN (SELECT id FROM {TABLE} ORDER BY id DESC LIMIT {MAX_LINES})"


def _purge(conn, _now) -> int:
    return conn.execute(_KEEP_NEWEST).rowcount


def _wipe(conn) -> int:
    removed = conn.execute(f"DELETE FROM {TABLE}").rowcount
    conn.execute("DELETE FROM sqlite_sequence WHERE name = ?", (TABLE,))  # ids start again from 1
    return removed


STORE = StoreSpec(TABLE, SCHEMA, _purge, _wipe)


class ChatHistory:
    def __init__(self, ctx: AppContext):
        self.storage, self.now = ctx.storage, ctx.now

    def add(self, session_id: str, role: str, text: str) -> None:
        if not text.strip():
            return
        self.storage.execute(f"INSERT INTO {TABLE} (session_id, role, text, at) VALUES (?, ?, ?, ?)",
                             (session_id, role, text, self.now().isoformat(timespec="seconds")))
        self.storage.execute(_KEEP_NEWEST)

    def latest(self, limit: int) -> list[ChatTurn]:
        rows = self.storage.query(f"SELECT id, session_id, role, text, at FROM {TABLE} ORDER BY id DESC LIMIT ?", (limit,))
        return [ChatTurn(**dict(row)) for row in reversed(rows)]


def record_turns(client: Any, history: ChatHistory, budget_s: float) -> None:
    """Wraps `client.talk` on this instance (the routes in app.py call it), so every turn lands in the history.
    `budget_s`: TALK_TIMEOUT_S; her line is kept only if the response went out within it."""
    inner = client.talk
    try:  # crisis-reach (d), D-469, D-27848: a talk that takes the turn's `verdict_id` and `crisis` still gets them here
        takes = [name for name in ("verdict_id", "crisis") if name in inspect.signature(inner).parameters]
    except (TypeError, ValueError):
        takes = []

    async def recorded(text: str, context_line: str, session_id: str, **id_kw):
        history.add(session_id, "user", text)
        reply = await inner(text, context_line, session_id, **id_kw)
        if not reply.fallback:
            async def keep_if_delivered(scope: request_scope.RequestScope) -> None:
                if scope.delivered_within(budget_s):
                    history.add(session_id, "amika", reply.text)

            if not request_scope.after_response(keep_if_delivered):
                history.add(session_id, "amika", reply.text)  # not inside a request: handed back right now
        return reply

    async def talk(text: str, context_line: str, session_id: str, **told):
        return await recorded(text, context_line, session_id, **told)

    # the wrapper says what the talk under it takes (LearnVerdict.follow and told_crisis read the signature)
    given = [inspect.Parameter(name, inspect.Parameter.POSITIONAL_OR_KEYWORD) for name in ("text", "context_line", "session_id")]
    talk.__signature__ = inspect.Signature(given + [inspect.Parameter(name, inspect.Parameter.KEYWORD_ONLY) for name in takes])
    client.talk = talk


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(STORE)
    history = ChatHistory(ctx)
    ctx.state["chat_history"] = history
    record_turns(ctx.openamika, history, ctx.settings.talk_timeout_s)

    @app.get("/chat/history", response_model=ChatHistoryResponse, dependencies=ctx.authed)
    async def chat_history(limit: int = Query(50, ge=1, le=MAX_LINES)) -> ChatHistoryResponse:
        turns = history.latest(limit)
        log_event(ctx.logger, "chat history", logging.INFO, event="chat_history", count=len(turns))
        return ChatHistoryResponse(turns=turns)
