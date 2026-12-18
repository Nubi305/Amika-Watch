"""Data lifecycle (spec 20.2, 16.8, 21.2): Delete All, the daily purge, the backup reminder.

- DELETE /data {"confirm": "DELETE"}: every store's wipe hook (storage.wipe_all: tables and RAM stores alike), the
  backups in BACKUP_DIR (D-29), then, in OPENAMIKA_MODE=live, OpenAmika's memory (bridge/openamika_wipe.py). Answers
  with counts and statuses only. While another program holds bridge.db open, the deleted text can survive in
  bridge.db-wal: the answer is then 202 {"deleted": false, "error": "finishing"}, never "deleted", and the Bridge
  keeps retrying the checkpoint until it is gone (RT-09).
- The purge runs once when the Bridge starts (a PC that is off at night would otherwise never purge) and then every
  day at 03:00 in TIMEZONE, as a background task of the app's lifespan. It calls every store's purge hook and
  vacuums bridge.db; the log gets counts per store, never content.
- The same job warns in the log when the newest backup in BACKUP_DIR (backup.sh / backup.bat) is older than 7 days.
"""
from __future__ import annotations

import asyncio
import logging
import re
import shutil
from contextlib import asynccontextmanager, suppress
from datetime import datetime, time, timedelta, timezone
from pathlib import Path
from typing import Awaitable, Callable
from zoneinfo import ZoneInfo

from fastapi import Body, FastAPI
from fastapi.responses import JSONResponse

from . import agent_gate
from .hands import routes as hands_routes
from .features import AppContext, add_lifespan
from .logging_setup import log_event
from .openamika_wipe import OpenAmikaWiper, WipeResult
from .schemas import DeleteRequest, DeleteResponse

PURGE_HOUR = 3  # spec 20.2: "daily at 3am"
MAX_SLEEP_S = 900.0  # wake at least every 15 min to re-read the wall clock (PC sleep, clock changes)
BACKUP_MAX_AGE_DAYS = 7.0  # spec 21.2: "Backup these files weekly"
CONFIRM_WORD = "DELETE"  # spec 20.2: "type DELETE to confirm"
# D-29, word for word; the iPhone shows AmikaCore's DeleteAll.confirmation, and a test keeps the two equal.
CONFIRMATION_TEXT = "This deletes everything Amika keeps, including backups. It cannot be undone."
BACKUP_NAME = re.compile(r"^\d{8}-\d{6}(-\d+)?$")  # backup.sh / backup.bat: 20261202-031500, or -1, -2 when taken
WAL_RETRIES = 3  # RT-09: quick retries inside the request (a backup copy takes a moment) ...
WAL_RETRY_PAUSE_S = 0.5
WAL_FINISH_EVERY_S = 5.0  # ... then in the background until the WAL is gone (and the daily purge, as before)
WAL_FINISH_FOR_S = 3600.0
# HTTP status per OpenAmika outcome when the memory wipe did not complete (the Bridge's own data is gone either way).
WIPE_STATUS = {"busy": 409, "unreachable": 503}


def next_run(now: datetime, tz: ZoneInfo, hour: int = PURGE_HOUR) -> datetime:
    """The next `hour`:00 in `tz` strictly after `now`, in UTC. Compared in UTC, so DST days are right (spec 16.7)."""
    now_utc = now.astimezone(timezone.utc)
    day = now.astimezone(tz).date()
    for offset in range(3):
        # A local time in a spring-forward gap is normalized by the round trip through UTC.
        candidate = datetime.combine(day + timedelta(days=offset), time(hour), tzinfo=tz).astimezone(timezone.utc)
        if candidate > now_utc:
            return candidate
    raise AssertionError("unreachable: a day always has an hour:00 within three days")  # pragma: no cover


def backup_age_days(backup_dir: Path, now: datetime) -> float | None:
    """Age of the newest backup folder (one holding bridge.db or .env), or None if there is none."""
    try:
        times = [p.stat().st_mtime for p in backup_dir.iterdir()
                 if p.is_dir() and ((p / "bridge.db").exists() or (p / ".env").exists())]
    except OSError:
        return None
    return max(0.0, (now.timestamp() - max(times)) / 86_400) if times else None


def delete_backups(backup_dir: Path) -> int:
    """D-29: Delete All deletes the backups too. Only folders backup.sh / backup.bat made: a stamped name, holding
    bridge.db or .env, not a link. Nothing else in BACKUP_DIR is touched (it may be a folder the user keeps other
    things in). Returns how many went; an OSError (permissions) propagates, and Delete All then says it failed."""
    try:
        entries = list(backup_dir.iterdir())
    except (FileNotFoundError, NotADirectoryError):  # no backups there (a BACKUP_DIR naming a file holds none)
        return 0
    removed = 0
    for entry in sorted(entries):
        if entry.is_symlink() or not entry.is_dir() or not BACKUP_NAME.match(entry.name):
            continue
        if not ((entry / "bridge.db").exists() or (entry / ".env").exists()):
            continue
        shutil.rmtree(entry)
        removed += 1
    return removed


async def finish_wal(ctx: AppContext, sleep: Callable[[float], Awaitable[None]] = asyncio.sleep,
                     every_s: float = WAL_FINISH_EVERY_S, for_s: float = WAL_FINISH_FOR_S) -> bool:
    """RT-09: after a Delete All answered "finishing", truncates bridge.db-wal as soon as the other reader lets go.
    Returns True when done (logged), False when it gave up (the daily purge tries again)."""
    for _ in range(max(1, int(for_s // every_s))):
        await sleep(every_s)
        if not await asyncio.to_thread(ctx.storage.checkpoint):
            log_event(ctx.logger, "delete all finished: bridge.db-wal truncated", event="wal_checkpoint", status="done")
            return True
    report_wal_left(ctx)
    return False


def check_backups(ctx: AppContext) -> float | None:
    age = backup_age_days(ctx.settings.backup_dir, ctx.now())
    ctx.state["backup_age_days"] = age
    if age is None or age > BACKUP_MAX_AGE_DAYS:
        log_event(ctx.logger, "no backup of .env and bridge.db in the last 7 days: run backup.bat (Windows) or ./backup.sh",
                  logging.WARNING, event="backup_reminder", age_days=None if age is None else round(age, 1))
    return age


def report_wal_left(ctx: AppContext) -> None:
    """After a purge or wipe: the deleted rows are still in bridge.db-wal when another program (backup.sh at that
    moment) kept the write-ahead log from being truncated. Logged; the next purge or wipe truncates it."""
    if getattr(ctx.storage, "wal_left", False):
        log_event(ctx.logger, "bridge.db-wal not truncated: another program had bridge.db open; the next purge does it",
                  logging.WARNING, event="wal_checkpoint", error_kind="wal_busy")


class DailyPurge:
    def __init__(self, ctx: AppContext, sleep: Callable[[float], Awaitable[None]] = asyncio.sleep, hour: int = PURGE_HOUR):
        self.ctx = ctx
        self.sleep = sleep
        self.hour = hour
        self.tz = ZoneInfo(ctx.settings.timezone)

    def run_once(self) -> dict[str, int]:
        now = self.ctx.now()
        failed: list[str] = []

        def report(store: str, exc: Exception) -> None:  # one bad hook must not stop the other stores' purge
            failed.append(store)
            log_event(self.ctx.logger, "purge failed for a store", logging.ERROR, event="purge", stores=[store],
                      error_kind=type(exc).__name__)

        try:
            counts = self.ctx.storage.purge_all(now, on_error=report)
        except Exception as exc:  # e.g. VACUUM on a locked or damaged file: try again tomorrow
            log_event(self.ctx.logger, "purge failed", logging.ERROR, event="purge", error_kind=type(exc).__name__)
            counts = {}
        else:
            total = sum(counts.values())
            self.ctx.state["last_purge"] = (now, total)
            log_event(self.ctx.logger, "purge", event="purge", count=total, store_counts=counts, stores=failed or None)
            report_wal_left(self.ctx)
        check_backups(self.ctx)
        return counts

    async def run_forever(self) -> None:
        target = next_run(self.ctx.now(), self.tz, self.hour)
        while True:
            # Short sleeps against the wall clock: a PC asleep at 3am purges as soon as it wakes.
            while (remaining := (target - self.ctx.now().astimezone(timezone.utc)).total_seconds()) > 0:
                await self.sleep(min(remaining, MAX_SLEEP_S))
            self.run_once()
            target = next_run(max(self.ctx.now().astimezone(timezone.utc), target), self.tz, self.hour)


def register(app: FastAPI, ctx: AppContext) -> None:
    settings = ctx.settings

    @app.delete("/data", response_model=DeleteResponse, dependencies=ctx.authed)
    async def delete_all(body: DeleteRequest | None = Body(default=None)):
        if body is None or body.confirm != CONFIRM_WORD:
            return JSONResponse(DeleteResponse(deleted=False, openamika_memory="not_attempted",
                                               error="confirmation_required").model_dump(), status_code=400)
        failed: list[str] = []
        agent_gate.forget_held(ctx.state)  # a reminder held for "ask first" is not booked by a yes after Delete All
        # The Mac tool host: held calls dropped, a recording stopped, captures deleted, presence gone.
        failed += [f"hands_{kind}" for kind in hands_routes.forget(ctx.state)]
        counts = ctx.storage.wipe_all(on_error=lambda store, exc: failed.append(store))
        try:
            counts["backups"] = await asyncio.to_thread(delete_backups, settings.backup_dir)
        except OSError:
            failed.append("backups")
        ctx.state["backup_age_days"] = backup_age_days(settings.backup_dir, ctx.now())
        pause = ctx.state.get("wal_retry_sleep", asyncio.sleep)
        for _ in range(WAL_RETRIES):
            if not getattr(ctx.storage, "wal_left", False):
                break
            await pause(WAL_RETRY_PAUSE_S)
            await asyncio.to_thread(ctx.storage.checkpoint)
        wal_left = bool(getattr(ctx.storage, "wal_left", False))
        if wal_left:
            report_wal_left(ctx)
        if settings.openamika_mode == "live":
            wiper = ctx.state.get("openamika_wiper") or OpenAmikaWiper(settings.openamika_base_url, settings.openamika_brain_url)
            result = await wiper.wipe(force=body.force)
        else:
            result = WipeResult("skipped_mock")  # the mock brain keeps no memory
        memory_gone = result.status in ("wiped", "skipped_mock")
        if failed:  # a store's wipe hook raised: say so rather than "All Amika data deleted"; a retry is safe
            status, error = 500, "store_wipe_failed"
        elif not memory_gone:
            status, error = WIPE_STATUS.get(result.status, 502), f"openamika_{result.status}"
        elif wal_left:  # RT-09: the text is still in bridge.db-wal; say so (it is finished in the background below)
            status, error = 202, "finishing"
        else:
            status, error = 200, ""
        if wal_left:  # on every path (a 409 busy OpenAmika or a 500 store failure too): the wiped rows must not wait
            previous = ctx.state.get("wal_finisher")  # in bridge.db-wal for the 03:00 purge
            if previous is None or previous.done():
                ctx.state["wal_finisher"] = asyncio.create_task(
                    finish_wal(ctx, sleep=ctx.state.get("wal_finish_sleep", asyncio.sleep)))
        log_event(ctx.logger, "delete all", logging.INFO if status == 200 else logging.WARNING, event="delete_all",
                  count=sum(counts.values()), store_counts=counts, stores=failed or None, openamika=result.status,
                  status=status, error_kind=error or None)
        reply = DeleteResponse(deleted=status == 200, counts=counts, openamika_memory=result.status,
                               openamika_backup_id=result.backup_id, error=error)
        return JSONResponse(reply.model_dump(), status_code=status)

    @asynccontextmanager
    async def purge_job(_app: FastAPI):
        job = DailyPurge(ctx, sleep=ctx.state.get("scheduler_sleep", asyncio.sleep))
        ctx.state["purge_job"] = job
        job.run_once()
        task = asyncio.create_task(job.run_forever())
        try:
            yield
        finally:
            tasks = [task, ctx.state.get("wal_finisher")]  # a Delete All still finishing stops with the Bridge too
            for running in filter(None, tasks):
                running.cancel()
            for running in filter(None, tasks):
                with suppress(asyncio.CancelledError):
                    await running

    add_lifespan(app, purge_job)
