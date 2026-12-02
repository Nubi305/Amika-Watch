"""POST /chat/history: the iPhone hands over what was said with Lite Amika while the PC was asleep (docs/LITE.md).

Lite turns are answered on the iPhone and wait there. Once the Bridge answers again, the iPhone posts them here and
they join M4's chat history (bridge/chat_history.py, same table, same 500-line cap, wiped by Delete All), so the
Phone's Chat and the history show what was said in lite too. Each turn keeps its own time. A turn already stored
(same session, words and time: a retried upload) is skipped. The text is never logged; the log gets counts only.

The history table has no column for the mode, so a stored lite line is an ordinary "user"/"amika" line; the lite
label stays on the devices that showed it. OpenAmika's own memory is not told (no write API is used): not measured
whether she should be.
"""
from __future__ import annotations

import logging
from datetime import datetime
from typing import List, Literal

from fastapi import FastAPI
from pydantic import BaseModel, Field

from . import chat_history
from .features import AppContext
from .logging_setup import log_event

MAX_TURNS = 50  # = LiteHistory.maxTurns on the iPhone
MAX_TEXT = 2000


class LiteTurnIn(BaseModel):
    session_id: str = Field(min_length=1, max_length=128)
    user: str = Field(max_length=MAX_TEXT)
    amika: str = Field(max_length=MAX_TEXT)
    at: str = Field(max_length=40)
    mode: Literal["lite"] = "lite"


class LiteHistoryIn(BaseModel):
    turns: List[LiteTurnIn] = Field(max_length=MAX_TURNS)


class LiteHistoryOut(BaseModel):
    stored: int  # lines written (a turn is up to two lines)
    skipped: int  # lines already there


def _when(at: str, fallback: datetime) -> str:
    try:
        return datetime.fromisoformat(at).isoformat(timespec="seconds")
    except ValueError:
        return fallback.isoformat(timespec="seconds")


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(chat_history.STORE)  # idempotent; the table is M4's
    table = chat_history.TABLE

    def add(session_id: str, role: str, text: str, at: str) -> bool:
        if not text.strip():
            return False
        seen = ctx.storage.query(f"SELECT 1 FROM {table} WHERE session_id = ? AND role = ? AND text = ? AND at = ?",
                                 (session_id, role, text, at))
        if seen:
            return False
        ctx.storage.execute(f"INSERT INTO {table} (session_id, role, text, at) VALUES (?, ?, ?, ?)",
                            (session_id, role, text, at))
        return True

    @app.post("/chat/history", response_model=LiteHistoryOut, dependencies=ctx.authed)
    async def add_lite_history(body: LiteHistoryIn) -> LiteHistoryOut:
        stored = skipped = 0
        for turn in sorted(body.turns, key=lambda t: _when(t.at, ctx.now())):
            at = _when(turn.at, ctx.now())
            for role, text in (("user", turn.user), ("amika", turn.amika)):
                if not text.strip():
                    continue
                if add(turn.session_id, role, text, at):
                    stored += 1
                else:
                    skipped += 1
        ctx.storage.execute(chat_history._KEEP_NEWEST)
        log_event(ctx.logger, "lite history", logging.INFO, event="lite_history", count=stored)
        return LiteHistoryOut(stored=stored, skipped=skipped)
