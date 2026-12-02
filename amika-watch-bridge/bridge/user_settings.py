"""GET/POST /settings: the Bridge's copy of the user's settings (spec 25.3, 4.1 screen 5, 16.8).

The iPhone is the source of truth (spec 16.8): it POSTs what the user changed, and can read the Bridge's copy back
(e.g. after reinstalling the app). The Bridge itself acts on `health_context_enabled`: it sets
`ctx.state["health_opt_in"]`, which /talk reads before any health value reaches OpenAmika's prompt (spec 2.7, D-12).
Other features read the rest from `ctx.state["bridge_settings"]` (a BridgeSettings).

One row in bridge.db. The daily purge keeps it; Delete All removes it, which puts the defaults back.
"""
from __future__ import annotations

import json
import sqlite3
from datetime import datetime

from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from pydantic import ValidationError

from .features import AppContext
from .logging_setup import log_event
from .schemas import BridgeSettings, SettingsRequest, SettingsResponse
from .storage import StoreSpec

SCHEMA = """CREATE TABLE IF NOT EXISTS bridge_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    body TEXT NOT NULL,
    updated_at TEXT NOT NULL
);"""


class SettingsStore:
    def __init__(self, ctx: AppContext):
        self.ctx = ctx
        ctx.storage.register(StoreSpec("bridge_settings", SCHEMA, purge=lambda conn, now: 0, wipe=self._wipe))
        self.current, self.updated_at = self._load()
        self._publish()

    def _load(self) -> tuple[BridgeSettings, str | None]:
        rows = self.ctx.storage.query("SELECT body, updated_at FROM bridge_settings WHERE id = 1")
        if not rows:
            return BridgeSettings(), None
        try:
            stored = json.loads(rows[0]["body"])
            known = {k: v for k, v in stored.items() if k in BridgeSettings.model_fields}
            return BridgeSettings.model_validate(known, strict=True), rows[0]["updated_at"]
        except (ValueError, ValidationError, AttributeError):
            # A damaged row must not stop the Bridge, and must not switch Health Context on: back to the defaults.
            log_event(self.ctx.logger, "stored settings unreadable; using defaults", event="settings", error_kind="settings_unreadable")
            return BridgeSettings(), None

    def _publish(self, forget_health: bool = True) -> None:
        self.ctx.state["bridge_settings"] = self.current
        self.ctx.state["health_opt_in"] = self.current.health_context_enabled
        if forget_health and not self.current.health_context_enabled:
            for forget in self.ctx.state.get("health_opt_out_hooks", ()):  # bridge/health_context.py drops its value
                forget()
        # Other features act on their own switch (bridge/day_context.py forgets events and location when turned off).
        # Not during Delete All: each of those stores wipes itself there, and counts what it held.
        if forget_health:
            for hook in self.ctx.state.get("settings_hooks", ()):
                hook(self.current)

    def _wipe(self, conn: sqlite3.Connection) -> int:
        removed = conn.execute("DELETE FROM bridge_settings").rowcount
        self.current, self.updated_at = BridgeSettings(), None
        self._publish(forget_health=False)  # Delete All wipes the health store itself, and counts it
        return removed

    def update(self, changes: dict, now: datetime) -> list[str]:
        """Applies `changes` (already validated); returns the names of the settings whose value changed."""
        merged = self.current.model_copy(update=changes)
        changed = sorted(k for k in changes if getattr(self.current, k) != getattr(merged, k))
        stamp = now.isoformat(timespec="seconds")
        self.ctx.storage.execute(
            "INSERT INTO bridge_settings (id, body, updated_at) VALUES (1, ?, ?) "
            "ON CONFLICT(id) DO UPDATE SET body = excluded.body, updated_at = excluded.updated_at",
            (merged.model_dump_json(), stamp))
        self.current, self.updated_at = merged, stamp
        self._publish()
        return changed

    def response(self, ignored: list[str] | None = None) -> SettingsResponse:
        return SettingsResponse(**self.current.model_dump(), updated_at=self.updated_at, ignored=ignored or [])


def validate_changes(current: BridgeSettings, sent: dict) -> tuple[dict, list[str]]:
    """(known changes, ignored key names). Raises RequestValidationError, shaped like any other 422 of the Bridge."""
    known = {k: v for k, v in sent.items() if k in BridgeSettings.model_fields}
    ignored = sorted(k for k in sent if k not in BridgeSettings.model_fields)
    try:
        checked = BridgeSettings.model_validate({**current.model_dump(), **known}, strict=True)
    except ValidationError as exc:
        raise RequestValidationError([{**e, "loc": ("body", *e["loc"])} for e in exc.errors()]) from None
    return {k: getattr(checked, k) for k in known}, ignored


def register(app: FastAPI, ctx: AppContext) -> None:
    store = SettingsStore(ctx)
    ctx.state["settings_store"] = store

    @app.get("/settings", response_model=SettingsResponse, dependencies=ctx.authed)
    async def get_settings() -> SettingsResponse:
        return store.response()

    @app.post("/settings", response_model=SettingsResponse, dependencies=ctx.authed)
    async def post_settings(body: SettingsRequest) -> SettingsResponse:
        changes, ignored = validate_changes(store.current, body.model_dump())
        changed = store.update(changes, ctx.now())
        # Setting names only, never values (a value could say when he sleeps).
        log_event(ctx.logger, "settings", event="settings", changed=changed, count=len(ignored))
        return store.response(ignored)
