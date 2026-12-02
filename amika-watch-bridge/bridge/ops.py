"""Operations: GET /debug, the LAN-only guard, file permissions, key reloading (spec 16.12, 17.13, 21.1, 20.1).

- GET /debug (authed): what the iPhone's Debug screen and bug report show. Times, counts, statuses and error kinds
  only, gathered by watching the Bridge's own log records (ActivityTracker): no message text, no photo, no audio, no
  health value, no key, no IP.
- LAN only (threat 1, BRIDGE_LAN_ONLY=on by default): a request from a public IP address is refused with 403 before
  the key is even checked. Loopback, private LAN ranges, link-local and Tailscale (100.64.0.0/10, fd7a:115c:a1e0::/48)
  are allowed. The Bridge must never be port-forwarded to the internet (spec 17.5).
- File permissions (threat 6), on Mac/Linux: bridge.db is set to owner-only (600) at start; a .env that other users
  can read gets a warning in the log (it is the user's file, so it is not changed). On Windows: README (icacls).
- Key reloading (threat 5): bridge/keys.py, run in the app's lifespan.
"""
from __future__ import annotations

import asyncio
import ipaddress
import logging
import os
import stat
from collections import deque
from contextlib import asynccontextmanager, suppress
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Callable

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

from . import __version__
from .config import ENV_PATH
from .data_lifecycle import backup_age_days
from .features import AppContext, add_lifespan
from .keys import KeyReloader
from .logging_setup import hash_ip, log_event
from .schemas import DebugResponse

TAILSCALE_V4 = ipaddress.ip_network("100.64.0.0/10")  # CGNAT range Tailscale hands out
BENIGN_ERROR_KINDS = frozenset({"too_dark", "stt_empty"})  # answers, not failures
DAY = timedelta(hours=24)
MAX_TRACKED = 10_000


def is_local_address(host: str | None) -> bool:
    """True for a client that is not on the public internet. A host that is not an IP address at all (a Unix socket,
    the test client) is local by construction."""
    if not host:
        return True
    try:
        ip = ipaddress.ip_address(host.split("%", 1)[0])
    except ValueError:
        return True
    if isinstance(ip, ipaddress.IPv6Address) and ip.ipv4_mapped is not None:
        ip = ip.ipv4_mapped
    if isinstance(ip, ipaddress.IPv4Address) and ip in TAILSCALE_V4:
        return True
    return ip.is_private or ip.is_loopback or ip.is_link_local


def _utc(at: datetime) -> datetime:
    return at.astimezone(timezone.utc)


def _stamp(at: datetime | None) -> str | None:
    return None if at is None else at.isoformat(timespec="seconds")


class ActivityTracker(logging.Handler):
    """Learns last-activity times and error counts from the Bridge's log records (whitelisted fields only)."""

    def __init__(self, now: Callable[[], datetime]):
        super().__init__(level=logging.INFO)
        self.now = now
        self.last: dict[str, datetime] = {}
        self.last_error: tuple[str, datetime] | None = None
        self.errors: deque[datetime] = deque(maxlen=MAX_TRACKED)
        self.auth_failures: deque[datetime] = deque(maxlen=MAX_TRACKED)

    def emit(self, record: logging.LogRecord) -> None:
        try:
            fields = getattr(record, "fields", None) or {}
            at = self.now()
            event = fields.get("event")
            if event is None and record.getMessage() == "request":
                status, path = int(fields.get("status") or 0), fields.get("path")
                if status < 400:
                    activity = {"/talk": "talk", "/audio": "talk", "/hourly-digest": "digest", "/look": "look"}.get(path)
                    if activity:
                        self.last[activity] = at
            if event == "auth_failed":
                self.auth_failures.append(at)
            kind = fields.get("error_kind")
            if kind and kind not in BENIGN_ERROR_KINDS:
                self.last_error = (str(kind)[:64], at)
                self.errors.append(at)
        except Exception:  # pragma: no cover - a tracker must never break logging
            pass

    @staticmethod
    def count_since(times: deque[datetime], since: datetime) -> int:
        cutoff = _utc(since)
        return sum(1 for t in list(times) if _utc(t) >= cutoff)


def check_permissions(ctx: AppContext, env_path: Path = ENV_PATH) -> None:
    if os.name == "nt":  # POSIX mode bits mean nothing there; README gives the icacls steps
        return
    db_path = getattr(ctx.storage, "path", None)
    if db_path is not None:
        for path in (db_path, db_path.with_name(db_path.name + "-wal"), db_path.with_name(db_path.name + "-shm")):
            if path.exists() and stat.S_IMODE(path.stat().st_mode) & 0o077:
                was = stat.S_IMODE(path.stat().st_mode)
                os.chmod(path, 0o600)
                log_event(ctx.logger, "made bridge.db readable by its owner only", event="file_permissions", file=path.name,
                          file_mode=oct(was))
    if env_path.exists() and stat.S_IMODE(env_path.stat().st_mode) & 0o077:
        log_event(ctx.logger, ".env can be read by other users of this computer: run  chmod 600 .env", logging.WARNING,
                  event="file_permissions", file=env_path.name, file_mode=oct(stat.S_IMODE(env_path.stat().st_mode)),
                  error_kind="env_readable_by_others")


def register(app: FastAPI, ctx: AppContext) -> None:
    settings = ctx.settings
    started = ctx.now()
    tracker = ActivityTracker(ctx.now)
    ctx.logger.addHandler(tracker)
    ctx.state["activity"] = tracker
    check_permissions(ctx, ctx.state.get("env_path", ENV_PATH))

    if settings.lan_only:
        @app.middleware("http")
        async def lan_only(request: Request, call_next):
            host = request.client.host if request.client else None
            if not is_local_address(host):
                log_event(ctx.logger, "refused a client from a public address (the Bridge is LAN/Tailscale only)",
                          logging.WARNING, event="lan_only_refused", ip_hash=hash_ip(host), path=request.url.path,
                          error_kind="public_ip")
                return JSONResponse({"error": "forbidden"}, status_code=403)
            return await call_next(request)

    @app.get("/debug", response_model=DebugResponse, dependencies=ctx.authed)
    async def debug() -> DebugResponse:
        now = ctx.now()
        try:
            brain = await asyncio.wait_for(ctx.openamika.health(), 3)
        except Exception:
            brain = "down"
        guard = ctx.state.get("auth_guard")
        rotation = "none"
        if guard is not None and guard.rotating:
            rotation = "next_key_in_use" if guard.next_key_seen else "next_key_set"
        purge_at, purge_rows = ctx.state.get("last_purge") or (None, None)
        error_kind, error_at = tracker.last_error or (None, None)
        health = ctx.state.get("health_latest")
        age = backup_age_days(settings.backup_dir, now)
        return DebugResponse(
            version=__version__, started_at=_stamp(started), uptime_s=max(0, int((_utc(now) - _utc(started)).total_seconds())),
            server_time=_stamp(now), timezone=settings.timezone, openamika_mode=settings.openamika_mode, openamika=brain,
            last_talk_at=_stamp(tracker.last.get("talk")), last_digest_at=_stamp(tracker.last.get("digest")),
            last_look_at=_stamp(tracker.last.get("look")), last_error_kind=error_kind, last_error_at=_stamp(error_at),
            errors_24h=tracker.count_since(tracker.errors, now - DAY),
            auth_failures_24h=tracker.count_since(tracker.auth_failures, now - DAY),
            blocked_ips=guard.blocked_ips if guard is not None else 0,
            last_purge_at=_stamp(purge_at), last_purge_rows=purge_rows,
            backup_age_days=None if age is None else round(age, 1),
            bonjour=ctx.state.get("bonjour", "starting" if settings.bonjour else "off"), lan_only=settings.lan_only,
            api_key_rotation=rotation, health_context_enabled=bool(ctx.state.get("health_opt_in")),
            health_context_age_s=health.age_s(now) if health is not None else None,
            store_counts=ctx.storage.count_all())

    @asynccontextmanager
    async def key_reloading(_app: FastAPI):
        guard = ctx.state.get("auth_guard")
        reloader = None if guard is None else KeyReloader(guard, ctx.logger, ctx.state.get("env_path", ENV_PATH),
                                                          settings.api_key, sleep=ctx.state.get("scheduler_sleep", asyncio.sleep))
        ctx.state["key_reloader"] = reloader
        task = asyncio.create_task(reloader.run_forever()) if reloader is not None and reloader.enabled else None
        try:
            yield
        finally:
            if task is not None:
                task.cancel()
                with suppress(asyncio.CancelledError):
                    await task

    add_lifespan(app, key_reloading)
