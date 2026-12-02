"""OpenAmika version pin and persona-change check (spec 17.2, 24.3).

OpenAmika (pinned at commit eaf2a641, docs/OPENAMIKA_API.md) has no route that tells its version or commit: the
gateway's GET /health answers {status, app, model, device, cuda_available, gpu_name}, the brain's /api/evo/health
{app, component, status}. So the Bridge compares what it can:

1. The commit, when OPENAMIKA_DIR names OpenAmika's folder on this PC: read from its .git (HEAD, the branch ref or
   packed-refs; no git program needed). Compared with OPENAMIKA_PIN. Not a git clone (a ZIP install), or no
   OPENAMIKA_DIR: the version is "unknown" and `openamika_pinned` is null.
2. An API fingerprint: a hash of the field NAMES the two health routes answer (live mode). A changed fingerprint means
   OpenAmika's answers changed shape: `openamika_api_changed` is logged.
3. The persona: a hash of the persona summary the Bridge already caches (bridge/persona_cache.py). A change is
   logged (`openamika_persona_changed`); spec 24.3 wants the user to approve a new persona, which the apps can show
   from /debug's `persona_hash` (not built here).

Checked at startup and then once a day. What was seen last is kept in bridge.db (ops_state), so a change is noticed
across Bridge restarts; a change of commit is logged as `openamika_version_changed`.
"""
from __future__ import annotations

import asyncio
import hashlib
import json
import logging
import re
import sqlite3
from contextlib import asynccontextmanager, suppress
from datetime import datetime
from pathlib import Path
from typing import Any, Awaitable, Callable

import httpx
from fastapi import FastAPI

from .features import AppContext, add_lifespan
from .logging_setup import log_event
from .storage import StoreSpec

OPENAMIKA_PIN = "eaf2a641"  # docs/OPENAMIKA_API.md, README
CHECK_INTERVAL_S = 24 * 3600.0
COMPONENT = "openamika"
_HEX = re.compile(r"^[0-9a-f]{40}$")

SCHEMA = """CREATE TABLE IF NOT EXISTS ops_state (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TEXT NOT NULL
);"""

Fingerprinter = Callable[[], Awaitable[str | None]]


def _purge(conn: sqlite3.Connection, now: datetime) -> int:
    return 0  # three short hashes, replaced in place


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM ops_state").rowcount


def read_git_commit(folder: Path | None) -> str | None:
    """The commit checked out in `folder` (40 hex), or None. Reads .git directly: HEAD, then the ref it names."""
    if folder is None:
        return None
    git = folder / ".git"
    try:
        if git.is_file():  # a worktree or submodule: "gitdir: <path>"
            target = git.read_text(encoding="utf-8").strip()
            if not target.startswith("gitdir:"):
                return None
            git = (folder / target[len("gitdir:"):].strip()).resolve()
        head = (git / "HEAD").read_text(encoding="utf-8").strip()
        if _HEX.match(head):
            return head
        if not head.startswith("ref:"):
            return None
        ref = head[4:].strip()
        ref_file = git / ref
        if ref_file.is_file():
            value = ref_file.read_text(encoding="utf-8").strip()
            return value if _HEX.match(value) else None
        packed = git / "packed-refs"
        if packed.is_file():
            for line in packed.read_text(encoding="utf-8").splitlines():
                parts = line.split()
                if len(parts) == 2 and parts[1] == ref and _HEX.match(parts[0]):
                    return parts[0]
    except (OSError, UnicodeDecodeError):
        return None
    return None


def is_pinned(commit: str | None, pin: str = OPENAMIKA_PIN) -> bool | None:
    return None if commit is None else commit.startswith(pin)


def shape_hash(*answers: Any) -> str:
    """A hash of the field names (not values) of some JSON answers."""
    names = [sorted(a.keys()) if isinstance(a, dict) else type(a).__name__ for a in answers]
    return hashlib.sha256(json.dumps(names).encode()).hexdigest()[:12]


def http_fingerprinter(gateway_url: str, brain_url: str) -> Fingerprinter:
    async def fingerprint() -> str | None:
        async with httpx.AsyncClient(timeout=3.0, follow_redirects=False) as client:
            gateway = (await client.get(gateway_url.rstrip("/") + "/health")).json()
            brain = (await client.get(brain_url.rstrip("/") + "/api/evo/health")).json()
        return shape_hash(gateway, brain)

    return fingerprint


class VersionCheck:
    def __init__(self, ctx: AppContext, fingerprinter: Fingerprinter | None):
        self.ctx = ctx
        self.fingerprinter = fingerprinter
        self.commit: str | None = None
        self.fingerprint: str | None = None
        self.persona_hash: str | None = None
        self.checked_at: datetime | None = None

    # ---- what was seen last, kept in bridge.db ----
    def _seen(self, key: str) -> str | None:
        rows = self.ctx.storage.query("SELECT value FROM ops_state WHERE key = ?", (key,))
        return rows[0]["value"] if rows else None

    def _remember(self, key: str, value: str) -> None:
        self.ctx.storage.execute("INSERT OR REPLACE INTO ops_state (key, value, updated_at) VALUES (?, ?, ?)",
                                 (key, value, self.ctx.now().isoformat(timespec="seconds")))

    def _cached_persona_hash(self) -> str | None:
        try:
            rows = self.ctx.storage.query("SELECT body FROM persona_summary WHERE id = 1")
        except sqlite3.Error:  # bridge.persona_cache not registered
            return None
        if not rows:
            return None
        try:
            summary = str(json.loads(rows[0]["body"]).get("summary") or "")
        except (ValueError, AttributeError):
            return None
        return hashlib.sha256(summary.encode()).hexdigest()[:12] if summary else None

    async def check(self) -> None:
        logger = self.ctx.logger
        self.checked_at = self.ctx.now()
        self.commit = await asyncio.to_thread(read_git_commit, self.ctx.settings.openamika_dir)
        if self.commit is not None:
            before = self._seen("openamika_commit") or OPENAMIKA_PIN
            if not self.commit.startswith(before) and not before.startswith(self.commit):
                log_event(logger, "OpenAmika's version changed: test the Bridge before using it (spec 24.3)",
                          logging.WARNING, event="openamika_version_changed", component=COMPONENT,
                          version=self.commit[:12], pinned=bool(is_pinned(self.commit)))
            self._remember("openamika_commit", self.commit)
        if self.fingerprinter is not None:
            try:
                self.fingerprint = await self.fingerprinter()
            except Exception:
                self.fingerprint = None
            if self.fingerprint:
                before = self._seen("openamika_api")
                if before is not None and before != self.fingerprint:
                    log_event(logger, "OpenAmika's health answers changed shape: its API may have changed", logging.WARNING,
                              event="openamika_api_changed", component=COMPONENT, fingerprint=self.fingerprint)
                self._remember("openamika_api", self.fingerprint)
        self.persona_hash = self._cached_persona_hash()
        if self.persona_hash:
            before = self._seen("persona_hash")
            if before is not None and before != self.persona_hash:
                log_event(logger, "Amika's persona summary changed in OpenAmika", logging.WARNING,
                          event="openamika_persona_changed", component=COMPONENT, fingerprint=self.persona_hash)
            self._remember("persona_hash", self.persona_hash)

    def summary(self) -> dict[str, Any]:
        if self.checked_at is None and self.commit is None:  # before the first check (or with no lifespan running)
            self.commit = read_git_commit(self.ctx.settings.openamika_dir)
        return {"openamika_version": self.commit[:12] if self.commit else None, "openamika_pinned": is_pinned(self.commit),
                "openamika_pin": OPENAMIKA_PIN, "openamika_api_fingerprint": self.fingerprint,
                "persona_hash": self.persona_hash}

    async def run_forever(self, sleep: Callable[[float], Awaitable[Any]] = asyncio.sleep) -> None:
        while True:
            try:
                await self.check()
            except Exception:
                log_event(self.ctx.logger, "OpenAmika version check failed", logging.WARNING, event="openamika_version",
                          component=COMPONENT, error_kind="check_failed")
            await sleep(CHECK_INTERVAL_S)


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(StoreSpec(name="ops_state", schema=SCHEMA, purge=_purge, wipe=_wipe))
    fingerprinter = ctx.state.get("openamika_fingerprinter")
    if fingerprinter is None and ctx.settings.openamika_mode == "live":
        fingerprinter = http_fingerprinter(ctx.settings.openamika_base_url, ctx.settings.openamika_brain_url)
    check = VersionCheck(ctx, fingerprinter)
    ctx.state["version_check"] = check

    @asynccontextmanager
    async def checking(_app: FastAPI):
        task = asyncio.create_task(check.run_forever(ctx.state.get("version_check_sleep", asyncio.sleep)))
        try:
            yield
        finally:
            task.cancel()
            with suppress(asyncio.CancelledError):
                await task

    add_lifespan(app, checking)
