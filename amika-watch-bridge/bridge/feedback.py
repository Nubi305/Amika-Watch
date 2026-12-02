"""POST /feedback: "Amika said X, should have said Y" (spec 25.3, 21.5).

Kept in bridge.db for RETENTION, then removed by the daily purge; Delete All removes it at once. The log gets counts
only. To read it on the PC (the monthly review, spec 21.5):

    python -m bridge.feedback            # JSON lines: when, said, should_say
"""
from __future__ import annotations

import json
import sqlite3
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

from fastapi import FastAPI

from .features import AppContext
from .logging_setup import log_event
from .schemas import FeedbackRequest, FeedbackResponse
from .storage import StoreSpec

RETENTION = timedelta(days=30)
SCHEMA = """CREATE TABLE IF NOT EXISTS feedback (
    id INTEGER PRIMARY KEY,
    created_at TEXT NOT NULL,
    said TEXT NOT NULL,
    should_say TEXT NOT NULL,
    session_id TEXT
);
CREATE INDEX IF NOT EXISTS feedback_created ON feedback (created_at);"""


def _utc(at: datetime) -> str:
    """Stored in UTC so the purge compares like with like, whatever the time zone was."""
    return at.astimezone(timezone.utc).isoformat(timespec="seconds")


def purge(conn: sqlite3.Connection, now: datetime) -> int:
    return conn.execute("DELETE FROM feedback WHERE created_at < ?", (_utc(now - RETENTION),)).rowcount


def wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM feedback").rowcount


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(StoreSpec("feedback", SCHEMA, purge=purge, wipe=wipe))

    @app.post("/feedback", response_model=FeedbackResponse, dependencies=ctx.authed)
    async def feedback(body: FeedbackRequest) -> FeedbackResponse:
        ctx.storage.execute("INSERT INTO feedback (created_at, said, should_say, session_id) VALUES (?, ?, ?, ?)",
                            (_utc(ctx.now()), body.said, body.should_say, body.session_id))
        held = ctx.storage.query("SELECT COUNT(*) AS n FROM feedback")[0]["n"]
        log_event(ctx.logger, "feedback", event="feedback", count=held)  # never the text
        return FeedbackResponse(received=True)


def export(db_path: Path, out=sys.stdout) -> int:
    """Writes every stored feedback entry as one JSON line; returns how many."""
    if not db_path.exists():
        return 0
    conn = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
    try:
        if not conn.execute("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'feedback'").fetchone():
            return 0
        rows = conn.execute("SELECT created_at, said, should_say FROM feedback ORDER BY created_at").fetchall()
    finally:
        conn.close()
    for created_at, said, should_say in rows:
        out.write(json.dumps({"created_at": created_at, "said": said, "should_say": should_say}, ensure_ascii=False) + "\n")
    return len(rows)


if __name__ == "__main__":  # pragma: no cover - thin wrapper, export() is tested
    from .config import ConfigError, load_settings

    try:
        settings = load_settings()
    except ConfigError as error:
        print(error, file=sys.stderr)
        raise SystemExit(2) from None
    count = export(settings.db_path) if settings.db_path else 0
    print(f"{count} feedback entr{'y' if count == 1 else 'ies'} (kept {RETENTION.days} days).", file=sys.stderr)
