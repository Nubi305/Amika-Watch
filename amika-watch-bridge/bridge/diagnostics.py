"""Amika Lab reports (docs/LAB.md): POST /diagnostics stores one run, GET /diagnostics lists them.

A report holds counts and timings only: which check, on which device, pass/fail, sample counts, milliseconds,
%/hour, dBFS. Never audio, text or a photo. The schema forbids any field it does not name, so a report carrying a
transcript or a message is refused (422) rather than stored. The one free-text field, a battery run's label
("Always Listening on"), is sanitized and cut to 60 characters.

Retention: 90 days (purge hook), and Settings > Delete All wipes the table (wipe hook).
"""
from __future__ import annotations

import json
import sqlite3
from datetime import datetime, timedelta
from typing import List, Literal, Optional

from fastapi import FastAPI
from pydantic import BaseModel, ConfigDict, Field, ValidationError, field_validator, model_validator

from .features import AppContext
from .logging_setup import log_event
from .sanitize import clean_untrusted
from .storage import StoreSpec

# The same list as AmikaCore LabCheck (Lab.swift); the contract fixtures keep the two in step.
CHECKS = (
    "speaker", "mic_level", "haptics", "wc_round_trip",
    "talk_watch_to_phone", "talk_phone_wait", "talk_bridge", "talk_stt", "talk_brain", "talk_tts", "talk_phone_to_watch", "talk_playback_start", "talk_total",
    "digest_fetch", "look_end_to_end",
    "battery_watch", "battery_phone", "battery_watch_extra_4h", "battery_phone_extra_4h", "battery_watch_8h",
    "wake_word_test", "wake_false", "mcp_read", "crisis_guard",
    "voice_at_hour", "battery_companion",
    "alive_frame_watch", "alive_cpu_watch", "alive_frame_phone", "alive_cpu_phone",  # alive Amika (D-27)
    "snippets_per_hour_ungated", "snippets_per_hour_gated", "speech_gate_chunk_ms", "speech_gate_cpu_ms",
    "wake_false_analyzer", "wake_false_sfspeech",
    "kokoro_synthesis_ms",
    "talk_first_sound", "talk_answered",  # watch-link step 5: every Watch Talk turn
)
Check = Literal[CHECKS]  # type: ignore[valid-type]

RETENTION_DAYS = 90
MAX_RUNS_LISTED = 20
LABEL_MAX = 60
MAX_MS = 3_600_000.0  # an hour: no Lab timing is longer
# Talk legs that subtract the Watch's and the iPhone's clocks (AmikaCore LabCheck.crossesClocks). Within the clock
# offset's error a short leg can be negative; it is a real measurement, so these accept signed values.
# voice_at_hour (docs/VOICE.md): her audio start minus the top of the hour; a start just before :00 is real too.
SIGNED_CHECKS = frozenset({"talk_watch_to_phone", "talk_phone_to_watch", "voice_at_hour"})
_MS_FIELDS = ("min_ms", "p50_ms", "p95_ms", "max_ms", "mean_ms")
_ID = r"^[A-Za-z0-9._:-]{1,64}$"


class DiagnosticResult(BaseModel):
    model_config = ConfigDict(extra="forbid")

    check: Check
    device: Literal["watch", "phone", "bridge"]
    status: Literal["pass", "fail", "info", "not_measured"]
    samples: int = Field(ge=0, le=1_000_000)
    lost: int = Field(default=0, ge=0, le=1_000_000)
    min_ms: Optional[float] = Field(default=None, ge=-MAX_MS, le=MAX_MS)
    p50_ms: Optional[float] = Field(default=None, ge=-MAX_MS, le=MAX_MS)
    p95_ms: Optional[float] = Field(default=None, ge=-MAX_MS, le=MAX_MS)
    max_ms: Optional[float] = Field(default=None, ge=-MAX_MS, le=MAX_MS)
    mean_ms: Optional[float] = Field(default=None, ge=-MAX_MS, le=MAX_MS)
    value: Optional[float] = Field(default=None, ge=-1_000, le=1_000_000)
    unit: Literal["ms", "pct_per_hour", "pct", "dbfs", "count", "per_hour"]
    budget: Optional[float] = Field(default=None, ge=0, le=MAX_MS)
    budget_source: Optional[str] = Field(default=None, pattern=r"^[0-9.]{1,8}$")
    label: Optional[str] = Field(default=None, max_length=500)
    measured_at: float = Field(ge=0, le=10_000_000_000)

    @model_validator(mode="after")
    def _signed_only_across_clocks(self) -> "DiagnosticResult":
        if self.check not in SIGNED_CHECKS:
            for name in _MS_FIELDS:
                value = getattr(self, name)
                if value is not None and value < 0:
                    raise ValueError(f"{name} must be >= 0 for {self.check}")
        return self

    @field_validator("label")
    @classmethod
    def _clean_label(cls, value: Optional[str]) -> Optional[str]:
        cleaned = clean_untrusted(value, LABEL_MAX)
        return cleaned or None


class DiagnosticsRun(BaseModel):
    model_config = ConfigDict(extra="forbid")

    run_id: str = Field(pattern=_ID)
    created_at: str = Field(min_length=1, max_length=40, pattern=r"^[0-9T:+\-.Z]+$")
    app_version: str = Field(max_length=32, pattern=r"^[A-Za-z0-9 ._()-]*$")
    phone_os: Optional[str] = Field(default=None, max_length=32, pattern=r"^[A-Za-z0-9 ._()-]*$")
    watch_os: Optional[str] = Field(default=None, max_length=32, pattern=r"^[A-Za-z0-9 ._()-]*$")
    results: List[DiagnosticResult] = Field(max_length=len(CHECKS) * 3)


class DiagnosticsStored(BaseModel):
    ok: bool
    run_id: str
    stored: int


class DiagnosticsList(BaseModel):
    runs: List[DiagnosticsRun]


SCHEMA = """
CREATE TABLE IF NOT EXISTS lab_runs (
    run_id TEXT PRIMARY KEY,
    received_at TEXT NOT NULL,
    body TEXT NOT NULL
);
"""


def _purge(conn: sqlite3.Connection, now: datetime) -> int:
    cutoff = (now - timedelta(days=RETENTION_DAYS)).isoformat()
    return conn.execute("DELETE FROM lab_runs WHERE received_at < ?", (cutoff,)).rowcount


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM lab_runs").rowcount


STORE = StoreSpec(name="lab_runs", schema=SCHEMA, purge=_purge, wipe=_wipe)


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(STORE)

    @app.post("/diagnostics", response_model=DiagnosticsStored, dependencies=ctx.authed)
    async def store_run(run: DiagnosticsRun) -> DiagnosticsStored:
        # Same run_id again (a re-send after a timeout) replaces the earlier copy: one row per run.
        ctx.storage.execute("INSERT OR REPLACE INTO lab_runs (run_id, received_at, body) VALUES (?, ?, ?)",
                            (run.run_id, ctx.now().isoformat(), run.model_dump_json()))
        log_event(ctx.logger, "diagnostics_stored", count=len(run.results),
                  items=sum(1 for r in run.results if r.status != "not_measured"))
        return DiagnosticsStored(ok=True, run_id=run.run_id, stored=len(run.results))

    @app.get("/diagnostics", response_model=DiagnosticsList, dependencies=ctx.authed)
    async def list_runs() -> DiagnosticsList:
        rows = ctx.storage.query("SELECT body FROM lab_runs ORDER BY received_at DESC, rowid DESC LIMIT ?", (MAX_RUNS_LISTED,))
        runs: List[DiagnosticsRun] = []
        skipped = 0
        for row in rows:
            # A row stored under an older schema (say a check since renamed) is skipped, not a 500 for the whole list.
            try:
                runs.append(DiagnosticsRun.model_validate(json.loads(row["body"])))
            except (ValidationError, ValueError):
                skipped += 1
        if skipped:
            log_event(ctx.logger, "diagnostics_skipped", count=skipped)
        return DiagnosticsList(runs=runs)
