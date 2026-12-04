"""Scheduled tasks and her proactive turns (docs/V15_DESIGN.md section 6, steal list #15, #22, #33).

GET    /scheduled-tasks                 -> {tasks: [ScheduledTask]}
POST   /scheduled-tasks {cron, prompt, enabled?, deliver?}  -> 201 ScheduledTask
PATCH  /scheduled-tasks/{id} {cron?, prompt?, enabled?, deliver?}  -> ScheduledTask
DELETE /scheduled-tasks/{id}            -> {ok}
POST   /scheduled-tasks/{id}/run        -> {ok, delivery}   (run now, e.g. to try a new task)

ScheduledTask = {id, title, cron, prompt, enabled, deliver: "call"|"notify"|"digest", builtin, runs_on: "bridge"|"devices",
                 proactive, next_run, last_run_at, last_status}

`cron` is five fields (minute hour day-of-month month day-of-week; `*`, `*/n`, `a-b`, `a-b/n`, lists; Sunday 0 or 7),
read in the Bridge's TIMEZONE. On a DST night a wall time that happens twice runs once, a wall time that does not
happen is skipped (D-15). The runner sends `prompt` to her as an `inject` (she speaks first with that note) and
delivers her reply as an Alert: `call` and `notify` as those kinds, `digest` as `passive` (it waits in the app).
If her brain is down, the prompt itself goes out marked "(Amika is offline)", so a reminder still reaches the user.

Built in:
- `builtin-hourly`: the hourly digest. It belongs to the hourly piece (docs/HOURLY.md): the Watch and the iPhone
  book it themselves 12 hours ahead. It is listed here so the user sees it, runs_on "devices", and is never run or
  edited here (409 `owned_by_devices`).
- `builtin-daily-summary`: 21:00, a short summary of the day (steal list #22). Not proactive: the user can turn it off.
- `builtin-follow-up`: 17:40, her follow-up of something he told her, only when her memory has one due (FOLLOW_UP_NOTE,
  docs/FOLLOW_UP.md). Proactive (the 2-a-day cap, quiet hours, Focus); the user can turn it off.

API for other features (heart, story):  `scheduler = ctx.state["scheduler"]`
    scheduler.register_builtin(BuiltinTask(id="builtin-morning", title="Morning greeting", cron="30 7 * * *",
                                           prompt="...", deliver="notify", proactive=True))
    # or run=async def (now) -> Optional[Alert] for a task that makes its own alert (return None to send nothing)
Built-ins keep the user's enabled/cron edits across restarts; their prompt and code stay the feature's. A proactive
built-in's alert counts toward the 2-a-day cap (bridge/alerts.py); past the cap it is not sent.
"""
from __future__ import annotations

import asyncio
import dataclasses
import logging
import re
import sqlite3
import unicodedata
import uuid
from contextlib import asynccontextmanager, suppress
from dataclasses import dataclass
from datetime import date, datetime, timedelta, timezone
from typing import Awaitable, Callable, List, Literal, Optional
from zoneinfo import ZoneInfo

from fastapi import FastAPI
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

from .alerts import Alert, AlertHub, DeliveryResponse, _result
from .features import AppContext, add_lifespan
from .logging_setup import log_event
from .openamika import OpenAmikaDown
from .sanitize import UNTRUSTED_RULE, untrusted
from .schemas import EveningSummary
from .storage import StoreSpec

DELIVER_KIND = {"call": "call", "notify": "notify", "digest": "passive"}
MAX_PROMPT = 500
CATCH_UP = timedelta(minutes=5)  # minutes missed (a slow tick, a short sleep) still run; longer gaps are skipped
TICK_S = 20.0
INJECT_TIMEOUT_S = 90.0
HOURLY_ID = "builtin-hourly"
SUMMARY_ID = "builtin-daily-summary"
# Wrist part 5: the devices ring the 21:00 summary from a local notification booked ahead of time (EveningSummary on
# each digest), so the Bridge's own run of it at 21:00 is kept in the app as a passive alert and rings nothing.
EVENING_NONE = "Good evening. Nothing is waiting on you tonight."
EVENING_SOME = "Good evening. {count} still {verb} you; the rest can wait until tomorrow."
EVENING_NO_MAIL = "Good evening. No mail connected yet."  # mail-truth: nothing claimed about mail it cannot see

# follow-up (docs/FOLLOW_UP.md): something he told her that a friend would ask about (an open thread in her memory,
# amika-brain memory.py) whose time has come and that no morning brief or greeting has raised yet. Once a day the
# Bridge peeks (her recall route with FOLLOW_UP_PEEK: nothing marked, no model) and only when one is due, outside quiet
# hours and Focus, with a proactive slot left, gives her FOLLOW_UP_NOTE: her memory hears FOLLOW_UP_MARK, adds the
# thread and marks it asked. Proactive: it counts toward the 2-a-day cap.
FOLLOW_UP_ID = "builtin-follow-up"
FOLLOW_UP_CRON = "40 17 * * *"  # early evening: after his day, before the 21:00 summary
FOLLOW_UP_MARK = "ask him about it"      # amika-brain memory.py FOLLOW_UP_MARK (its tests check both)
FOLLOW_UP_PEEK = "(follow-up check)"     # amika-brain memory.py FOLLOW_UP_PEEK
FOLLOW_UP_NOTE = ("Your memory has something he told you that a friend would ask about now: ask him about it, once, in "
                  "your own words, as one short, warm question. Say nothing else.")
RECALL_PATH = "/api/build_f/recall"      # amika-brain phone_turns.py
PEEK_TIMEOUT_S = 3.0

SUMMARY_PROMPT = ("It is evening. In two or three short sentences, sum up his day for him and wish him a good evening. "
                  "Do not ask him to reply.")

SCHEMA = """
CREATE TABLE IF NOT EXISTS scheduled_tasks (
    id TEXT PRIMARY KEY,
    cron TEXT NOT NULL,
    prompt TEXT NOT NULL,
    enabled INTEGER NOT NULL,
    deliver TEXT NOT NULL,
    builtin INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    last_run_key TEXT,
    last_run_at TEXT,
    last_status TEXT
);
"""


# ------------------------------------------------------------------------------------------------ cron
class CronError(ValueError):
    pass


_FIELD = re.compile(r"^(\*|\d+(?:-\d+)?)(?:/(\d+))?$")
_BOUNDS = ((0, 59), (0, 23), (1, 31), (1, 12), (0, 7))
_NAMES = ("minute", "hour", "day of month", "month", "day of week")


@dataclass(frozen=True)
class Cron:
    minutes: frozenset
    hours: frozenset
    days: frozenset
    months: frozenset
    weekdays: frozenset  # 0 = Sunday
    any_day: bool
    any_weekday: bool

    @classmethod
    def parse(cls, text: str) -> "Cron":
        parts = text.split()
        if len(parts) != 5:
            raise CronError("cron needs 5 fields: minute hour day-of-month month day-of-week")
        sets = []
        for part, (low, high), name in zip(parts, _BOUNDS, _NAMES):
            values: set[int] = set()
            for item in part.split(","):
                match = _FIELD.match(item)
                if not match:
                    raise CronError(f"{name}: {item!r} is not understood")
                base, step = match.group(1), int(match.group(2) or 1)
                if step < 1:
                    raise CronError(f"{name}: step must be 1 or more")
                if base == "*":
                    start, end = low, high
                elif "-" in base:
                    start, end = (int(x) for x in base.split("-"))
                else:
                    start = end = int(base)
                    if match.group(2):
                        end = high
                if not (low <= start <= end <= high):
                    raise CronError(f"{name}: {item!r} is outside {low}-{high}")
                values.update(range(start, end + 1, step))
            sets.append(frozenset(values))
        weekdays = frozenset(0 if d == 7 else d for d in sets[4])
        # Vixie cron: a day field that starts with "*" (also "*/2") counts as unrestricted for the OR rule (review).
        return cls(sets[0], sets[1], sets[2], sets[3], weekdays, parts[2].startswith("*"), parts[4].startswith("*"))

    def day_matches(self, day: date) -> bool:
        if day.month not in self.months:
            return False
        weekday = (day.weekday() + 1) % 7  # Python: Monday 0 -> cron: Sunday 0
        dom, dow = day.day in self.days, weekday in self.weekdays
        if self.any_day or self.any_weekday:  # classic cron: both restricted means either may match
            return dom and dow
        return dom or dow

    def matches(self, local: datetime) -> bool:
        return local.minute in self.minutes and local.hour in self.hours and self.day_matches(local.date())

    def next_after(self, after: datetime, tz: ZoneInfo) -> Optional[datetime]:
        """The next instant (aware, in `tz`) strictly after `after` whose wall time matches; None within 400 days."""
        start = after.astimezone(tz)
        for offset in range(0, 400):
            day = start.date() + timedelta(days=offset)
            if not self.day_matches(day):
                continue
            for hour in sorted(self.hours):
                for minute in sorted(self.minutes):
                    wall = datetime(day.year, day.month, day.day, hour, minute)
                    if not exists(wall, tz):
                        continue  # spring forward: this wall time does not happen today
                    candidate = wall.replace(tzinfo=tz)  # fold=0: the first of a repeated time
                    if candidate.astimezone(timezone.utc) > after.astimezone(timezone.utc):
                        return candidate
        return None


def exists(wall: datetime, tz: ZoneInfo) -> bool:
    aware = wall.replace(tzinfo=tz)
    return aware.astimezone(timezone.utc).astimezone(tz).replace(tzinfo=None) == wall


def minute_key(local: datetime) -> str:
    """The wall-clock minute: a repeated hour (fall back) gives the same key twice, so it runs once."""
    return local.strftime("%Y-%m-%dT%H:%M")


# ------------------------------------------------------------------------------------------------ API models
Deliver = Literal["call", "notify", "digest"]


def clean_prompt(text: str) -> str:
    # Cf too (bidi overrides, zero-width): they can make a prompt read differently than it runs (review of v15-alerts).
    return "".join(ch for ch in text if ch == "\n" or unicodedata.category(ch) not in ("Cc", "Cf", "Cs", "Co", "Cn")).strip()


class TaskCreate(BaseModel):
    cron: str = Field(min_length=9, max_length=120)
    prompt: str = Field(min_length=1, max_length=MAX_PROMPT)
    enabled: bool = True
    deliver: Deliver = "notify"

    @field_validator("cron")
    @classmethod
    def _cron(cls, value: str) -> str:
        Cron.parse(value)
        return " ".join(value.split())


class TaskUpdate(BaseModel):
    cron: Optional[str] = Field(default=None, min_length=9, max_length=120)
    prompt: Optional[str] = Field(default=None, min_length=1, max_length=MAX_PROMPT)
    enabled: Optional[bool] = None
    deliver: Optional[Deliver] = None

    @field_validator("cron")
    @classmethod
    def _cron(cls, value: Optional[str]) -> Optional[str]:
        if value is not None:
            Cron.parse(value)
            return " ".join(value.split())
        return value


class ScheduledTask(BaseModel):
    id: str
    title: str
    cron: str
    prompt: str
    enabled: bool
    deliver: Deliver
    builtin: bool
    runs_on: Literal["bridge", "devices"]
    proactive: bool
    next_run: Optional[str]
    last_run_at: Optional[str]
    last_status: Optional[str]


class TasksResponse(BaseModel):
    tasks: List[ScheduledTask]


class RunResponse(BaseModel):
    ok: bool
    status: str
    delivery: Optional[DeliveryResponse]


@dataclass
class BuiltinTask:
    """A task another feature owns (heart, story). `prompt` goes to her as an inject; or `run(now)` makes its own Alert."""
    id: str
    title: str
    cron: str
    deliver: str = "notify"
    prompt: str = ""
    proactive: bool = False
    enabled: bool = True
    runs_on: str = "bridge"
    run: Optional[Callable[[datetime], Awaitable[Optional[Alert]]]] = None
    context: Optional[Callable[[], Awaitable[str]]] = None  # extra context for the inject (e.g. the digest summary)
    # A schedule that follows settings (heart's bedtime = quiet-hours start): asked on every tick and listing, it wins
    # over `cron` and over the user's cron edit. A bad or failing answer falls back to the stored cron.
    cron_from: Optional[Callable[[], str]] = None
    # The devices ring it from a notification they booked (wrist part 5): the Bridge's alert is passive.
    rings_on_devices: bool = False


# ------------------------------------------------------------------------------------------------ the scheduler
class Scheduler:
    def __init__(self, ctx: AppContext, hub: AlertHub):
        self.ctx = ctx
        self.hub = hub
        self.tz = ZoneInfo(ctx.settings.timezone)
        self.builtins: dict[str, BuiltinTask] = {}
        self.last_tick: Optional[datetime] = None
        self.running: set[str] = set()
        self.cron_from_failing: set[str] = set()  # built-ins whose cron_from failure is already logged

    # -- registry
    def register_builtin(self, task: BuiltinTask) -> None:
        Cron.parse(task.cron)
        if not task.id.startswith("builtin-"):
            raise ValueError("built-in task ids start with 'builtin-'")
        self.builtins[task.id] = task
        rows = self.ctx.storage.query("SELECT id FROM scheduled_tasks WHERE id = ?", (task.id,))
        if not rows:  # the user's later enabled/cron edits are kept across restarts
            self.ctx.storage.execute(
                "INSERT INTO scheduled_tasks (id, cron, prompt, enabled, deliver, builtin, created_at) VALUES (?, ?, '', ?, ?, 1, ?)",
                (task.id, task.cron, int(task.enabled), task.deliver, self.ctx.now().astimezone(timezone.utc).isoformat()))

    def rows(self) -> list[sqlite3.Row]:
        """Built-ins first, in the order features registered them; then the user's tasks, oldest first."""
        order = {task_id: n for n, task_id in enumerate(self.builtins)}
        rows = self.ctx.storage.query("SELECT * FROM scheduled_tasks ORDER BY created_at, rowid")
        return sorted(rows, key=lambda r: (0, order.get(r["id"], len(order))) if r["builtin"] else (1, 0))

    def cron_text(self, row: sqlite3.Row, builtin: Optional[BuiltinTask]) -> str:
        if builtin is not None and builtin.cron_from is not None:
            try:
                text = builtin.cron_from()
                Cron.parse(text)
                self.cron_from_failing.discard(builtin.id)
                return text
            except Exception as exc:  # a feature's bad schedule: the stored cron is used, and the log says why
                if builtin.id not in self.cron_from_failing:  # once until it works again, not every minute (re-review)
                    self.cron_from_failing.add(builtin.id)
                    log_event(self.ctx.logger, "built-in cron_from failed", logging.WARNING, event="scheduled_task",
                              task_id=builtin.id, error_kind=type(exc).__name__)
        return row["cron"]

    def cron_for(self, row: sqlite3.Row, builtin: Optional[BuiltinTask]) -> Cron:
        return Cron.parse(self.cron_text(row, builtin))

    def claim_proactive(self, now: datetime, kind: str, *, quiet_exempt: bool = False, private: bool = False) -> bool:
        """The one proactive counter (AlertHub.claim_proactive): for heart's moments and anything not sent as an
        Alert with proactive=True. An Alert sent after a successful claim goes with proactive=False (already counted)."""
        return self.hub.claim_proactive(kind, now, quiet_exempt=quiet_exempt, private=private)

    def wipe_rows(self, conn: sqlite3.Connection) -> int:
        """Delete All: the user's tasks go; every built-in is back at its default (enabled, cron) with no run history,
        so the hourly, the summary and heart's bedtime keep working without a restart. Returns the user's tasks deleted."""
        removed = conn.execute("DELETE FROM scheduled_tasks WHERE builtin = 0").rowcount
        conn.execute("DELETE FROM scheduled_tasks WHERE builtin = 1")
        stamp = self.ctx.now().astimezone(timezone.utc).isoformat()
        for task in self.builtins.values():
            conn.execute("INSERT INTO scheduled_tasks (id, cron, prompt, enabled, deliver, builtin, created_at) VALUES (?, ?, '', ?, ?, 1, ?)",
                         (task.id, task.cron, int(task.enabled), task.deliver, stamp))
        return removed

    def row(self, task_id: str) -> Optional[sqlite3.Row]:
        rows = self.ctx.storage.query("SELECT * FROM scheduled_tasks WHERE id = ?", (task_id,))
        return rows[0] if rows else None

    def describe(self, row: sqlite3.Row) -> Optional[ScheduledTask]:
        builtin = self.builtins.get(row["id"]) if row["builtin"] else None
        if row["builtin"] and builtin is None:
            return None  # a built-in whose feature is not loaded: hidden, kept for when it returns
        cron = self.cron_for(row, builtin)
        nxt = cron.next_after(self.ctx.now(), self.tz) if row["enabled"] else None
        return ScheduledTask(id=row["id"], title=builtin.title if builtin else "Scheduled prompt", cron=self.cron_text(row, builtin),
                             prompt=builtin.prompt if builtin else row["prompt"], enabled=bool(row["enabled"]),
                             deliver=row["deliver"], builtin=bool(row["builtin"]),
                             runs_on="devices" if builtin and builtin.runs_on == "devices" else "bridge",
                             proactive=bool(builtin and builtin.proactive),
                             next_run=nxt.isoformat() if nxt else None, last_run_at=row["last_run_at"], last_status=row["last_status"])

    # -- the clock
    async def tick(self, now: Optional[datetime] = None) -> list[str]:
        """Runs every task due in the minutes since the last tick (at most CATCH_UP back). Returns the ids started."""
        now = (now or self.ctx.now()).astimezone(timezone.utc).replace(second=0, microsecond=0)
        start = self.last_tick + timedelta(minutes=1) if self.last_tick else now
        start = max(start, now - CATCH_UP)
        self.last_tick = now
        started: list[str] = []
        minute = start
        while minute <= now:
            local = minute.astimezone(self.tz)
            key = minute_key(local)
            # The second pass of a fall-back hour (D-15): its wall times run here only for a task that did not run
            # since the first pass of the same time, i.e. the PC slept through it (re-review). The key alone did not
            # stop a second run: last_run_key holds only the latest minute (review of v15-alerts).
            first_pass = local.replace(fold=0).astimezone(timezone.utc) if local.fold else None
            for row in self.rows():
                if not row["enabled"] or row["last_run_key"] == key or row["id"] in self.running:
                    continue
                if first_pass is not None and _ran_since(row["last_run_at"], first_pass):
                    continue
                builtin = self.builtins.get(row["id"]) if row["builtin"] else None
                if row["builtin"] and (builtin is None or builtin.runs_on != "bridge"):
                    continue
                if self.cron_for(row, builtin).matches(local):
                    self.ctx.storage.execute("UPDATE scheduled_tasks SET last_run_key = ? WHERE id = ?", (key, row["id"]))
                    started.append(row["id"])
                    try:
                        await self.run(row["id"], local)
                    except Exception as exc:  # run() already isolates its parts; this is the last guard for the minute
                        log_event(self.ctx.logger, "scheduled task failed", logging.WARNING, event="scheduled_task",
                                  task_id=row["id"], error_kind=type(exc).__name__)
            minute += timedelta(minutes=1)
        return started

    async def run(self, task_id: str, local: Optional[datetime] = None) -> tuple[str, Optional[DeliveryResponse]]:
        row = self.row(task_id)
        if row is None:
            return "unknown_task", None
        local = local or self.ctx.now().astimezone(self.tz)
        if task_id in self.running:  # review r2 N11: a manual run while the clock's run is mid-inject sends nothing twice
            return "already_running", None
        builtin = self.builtins.get(task_id) if row["builtin"] else None
        self.running.add(task_id)
        delivery = None
        try:
            alert, status = await self._make_alert(row, builtin, local)
            if alert is not None:
                result = await self.hub.deliver(alert)
                delivery = _result(result)
                status = "capped" if result.capped else "held_quiet_hours" if result.held else status
        except Exception as exc:  # one task's bug must not stop the others or leave its status unwritten
            status = "failed"
            log_event(self.ctx.logger, "scheduled task failed", logging.WARNING, event="scheduled_task",
                      task_id=task_id, error_kind=type(exc).__name__)
        finally:
            self.running.discard(task_id)
        self.ctx.storage.execute("UPDATE scheduled_tasks SET last_run_at = ?, last_status = ? WHERE id = ?",
                                 (self.ctx.now().astimezone(timezone.utc).isoformat(timespec="seconds"), status, task_id))
        log_event(self.ctx.logger, "scheduled task ran", event="scheduled_task", task_id=task_id, status=status)
        return status, delivery

    async def _make_alert(self, row: sqlite3.Row, builtin: Optional[BuiltinTask], local: datetime) -> tuple[Optional[Alert], str]:
        kind = "passive" if builtin and builtin.rings_on_devices else DELIVER_KIND[row["deliver"]]
        proactive = bool(builtin and builtin.proactive)
        if proactive and self.hub.proactive_left() <= 0:
            return None, "capped"  # do not wake her brain for an alert that cannot go out
        if builtin and builtin.run is not None:
            try:
                made = await builtin.run(local)
            except Exception as exc:  # another feature's bug must not stop the tasks after it in this tick
                log_event(self.ctx.logger, "built-in task failed", logging.WARNING, event="scheduled_task",
                          task_id=builtin.id, error_kind=type(exc).__name__)
                return None, "failed"
            if made is None:
                return None, "nothing_to_send"
            made.proactive = made.proactive or proactive
            return made, "sent"
        if proactive and self.hub.quiet_now():
            return None, "held_quiet_hours"  # review r2 N3: do not wake her brain at night for an alert that is held
        prompt = builtin.prompt if builtin else row["prompt"]
        title = builtin.title if builtin else "Amika"
        try:
            extra = await builtin.context() if builtin and builtin.context else ""
        except Exception as exc:  # a feature's context bug: send without it
            extra = ""
            log_event(self.ctx.logger, "built-in context failed", logging.WARNING, event="scheduled_task",
                      task_id=row["id"], error_kind=type(exc).__name__)
        context = f"[Context: time {local.isoformat(timespec='minutes')}; timezone {self.tz.key}; this is a scheduled note" \
                  f" the user set up, your reply reaches him as a notification]" + (f" {extra}" if extra else "")
        if "UNTRUSTED" in extra:  # the label never goes without its rule (as openamika.build_context_line does)
            context += " " + UNTRUSTED_RULE
        inject = getattr(self.ctx.openamika, "inject", None)
        try:
            if inject is None:
                raise OpenAmikaDown("no inject")
            text = await asyncio.wait_for(inject(prompt, context), INJECT_TIMEOUT_S)
            status = "sent"
        except Exception:  # down, slow, or a socket error mid-call: the reminder still goes, marked offline
            text, status, title = prompt, "sent_offline", f"{title} (Amika is offline)"
        if not text.strip():
            return None, "empty_reply"
        return Alert(kind=kind, title=title, body=text, deep_link="amika://chat", proactive=proactive), status

    async def run_forever(self, sleep: Callable[[float], Awaitable[None]] = asyncio.sleep) -> None:
        while True:
            for step in (self.tick, self._watch):
                try:
                    await step()
                except Exception as exc:  # one bad tick must not stop the clock
                    log_event(self.ctx.logger, "scheduler tick failed", logging.WARNING, event="scheduled_task",
                              error_kind=type(exc).__name__)
            await sleep(TICK_S)

    async def _watch(self) -> None:
        watcher = self.ctx.state.get("work_watcher")
        if watcher is not None:
            await watcher.poll()


class WorkWatcher:
    """Steal list #1, "Amika calls you when done": a new approval, or a helper job that finished, failed or waits for
    the user, becomes a `call` alert (quiet hours and Focus make it a notification). Polled on the scheduler's clock.
    The first look only learns what is already there: nothing old rings at startup. Not proactive (the user started
    the job), so never capped."""

    def __init__(self, ctx: AppContext, hub: AlertHub):
        self.ctx = ctx
        self.hub = hub
        self.approvals: Optional[set[str]] = None
        self.brain_baseline = False  # the brain's pending ones at startup are known (it answered a poll)
        self.jobs: Optional[dict[str, str]] = None

    async def poll(self) -> list[str]:
        """Returns the alert ids it made."""
        made: list[str] = []
        if "approvals" in self.ctx.state and "brain_tools" in self.ctx.state:
            made += await self._approvals()
        if "brain_tools" in self.ctx.state:
            made += await self._jobs()
        return made

    async def _approvals(self) -> list[str]:
        from .approvals import list_approvals

        response = await list_approvals(self.ctx)
        down = response.openamika == "down"
        now = {a.id: a for a in response.approvals}
        brain_ids = {i for i, a in now.items() if a.source != "bridge"}
        known = self.approvals
        if known is None or (not down and not self.brain_baseline):
            # The first poll only learns what is already pending (it rang before the Bridge started). The brain's
            # half is learnt at the first poll it answers, so a brain down at startup does not ring its old ones
            # later (review r2 N1).
            self.approvals = (known or set()) | (set(now) if known is None else brain_ids)
            self.brain_baseline = not down
            if known is None:
                return []
            known = self.approvals
        if down:
            # The brain's list is missing, not answered: keep its ids, but still ring the Bridge's own (review r2 N1).
            now = {i: a for i, a in now.items() if a.source == "bridge"}
            keep = {i for i in known if not i.startswith("br-")}
        else:
            keep = set()
        rung = (known & set(now)) | keep  # answered ones drop out
        made = []
        for approval_id in [i for i in now if i not in known]:
            a = now[approval_id]
            try:
                result = await self.hub.deliver(Alert(kind="call", title=a.title, body=a.detail or "Amika needs your Yes.",
                                                      deep_link="amika://approvals", category="amika-approval",
                                                      data={"approval_id": a.id}))
            except Exception as exc:  # not remembered, so the next poll tries again
                log_event(self.ctx.logger, "approval alert failed", logging.WARNING, event="alert", error_kind=type(exc).__name__)
                continue
            rung.add(approval_id)
            made += [result.alert_id] if result.alert_id else []
        self.approvals = rung
        return made

    async def _jobs(self) -> list[str]:
        from .jobs import to_job
        from .openamika_tools import BrainUnavailable

        try:
            raw = (await self.ctx.state["brain_tools"].status())["jobs"]
        except BrainUnavailable:
            return []  # her brain is away: keep what we knew, so nothing rings twice when it is back
        jobs = [to_job(j, self.ctx.now().tzinfo) for j in raw]
        now = {f"{j.server}/{j.id}": j for j in jobs}
        known = self.jobs
        states = {k: j.state + ("+you" if j.needs_you else "") for k, j in now.items()}
        if known is None:
            self.jobs = states
            return []
        self.jobs = {k: v for k, v in known.items() if k in states}  # each new state is remembered once it rang
        made = []
        for key, job in now.items():
            state = states[key]
            if known.get(key) == state:
                continue
            if job.state == "done":
                title, body = f"{job.server} is done", job.result or job.task
            elif job.state == "failed":
                title, body = f"{job.server} stopped", job.error or job.task
            elif job.needs_you and job.question:  # an approval of a job rings through _approvals instead
                title, body = f"{job.server} has a question", job.question
            else:
                self.jobs[key] = state
                continue
            try:
                result = await self.hub.deliver(Alert(kind="call", title=title, body=body, deep_link="amika://sparks",
                                                      category="amika-job", data={"server": job.server, "job": job.id}))
            except Exception as exc:  # not remembered, so the next poll tries again
                log_event(self.ctx.logger, "job alert failed", logging.WARNING, event="alert", error_kind=type(exc).__name__)
                continue
            self.jobs[key] = state
            made += [result.alert_id] if result.alert_id else []
        return made


def _wipe(conn: sqlite3.Connection) -> int:
    # Delete All removes the user's own tasks; built-ins return to their defaults on the next start.
    return conn.execute("DELETE FROM scheduled_tasks").rowcount


STORE = StoreSpec(name="scheduled_tasks", schema=SCHEMA, purge=lambda conn, now: 0, wipe=_wipe)


def _ran_since(last_run_at: Optional[str], since: datetime) -> bool:
    if not last_run_at:
        return False
    try:
        return datetime.fromisoformat(last_run_at) >= since
    except (ValueError, TypeError):  # unreadable, or a stamp without an offset (hand-edited): never stop the tick
        return False


def _error(status: int, error: str) -> JSONResponse:
    return JSONResponse({"error": error}, status_code=status)


def evening_text(needs_reply: int, mail: bool = True) -> str:
    """The summary's words for the devices' 21:00 notification: counts only, no names or subjects (they rest on the
    Watch's lock screen). Her own summary, from her brain at 21:00, waits in the app. `mail=False`: no mail account is
    connected, so it does not say that nothing is waiting (mail-truth)."""
    if not mail:
        return EVENING_NO_MAIL
    if needs_reply <= 0:
        return EVENING_NONE
    if needs_reply == 1:
        return EVENING_SOME.format(count="1 message", verb="needs")
    return EVENING_SOME.format(count=f"{needs_reply} messages", verb="need")


def evening_summary(scheduler: "Scheduler", needs_reply: int, now: Optional[datetime] = None,
                    mail: bool = True) -> Optional[EveningSummary]:
    """The next summary for the devices to book, or None when it is off or not once a day at a fixed time."""
    row = scheduler.row(SUMMARY_ID)
    if row is None or not row["enabled"]:
        return None
    fields = scheduler.cron_text(row, scheduler.builtins.get(SUMMARY_ID)).split()
    if len(fields) != 5 or fields[2:] != ["*", "*", "*"] or not fields[0].isdigit() or not fields[1].isdigit():
        return None
    hour, minute = int(fields[1]), int(fields[0])
    if hour > 23 or minute > 59:
        return None
    local = (now or scheduler.ctx.now()).astimezone(scheduler.tz)
    when = local.replace(hour=hour, minute=minute, second=0, microsecond=0)
    if when <= local:
        when = (when.replace(tzinfo=None) + timedelta(days=1)).replace(tzinfo=scheduler.tz)
    return EveningSummary(at=f"{hour:02d}:{minute:02d}", fire_at=when.isoformat(timespec="seconds"),
                          text=evening_text(needs_reply, mail))


def _digest_context(ctx: AppContext) -> Callable[[], Awaitable[str]]:
    """The digest summary line (already counts and names only), marked UNTRUSTED like every mail-derived text."""
    async def line() -> str:
        feed = ctx.state.get("digest_feed")
        if feed is None:
            return ""
        try:
            digest = await feed.digest("phone")
        except Exception:
            return ""
        summary = getattr(digest, "summary", None)
        return untrusted("messages waiting for him", summary, 200) if isinstance(summary, str) else ""
    return line


Poster = Callable[[str, dict, float], Awaitable[tuple[int, object]]]


def brain_poster(ctx: AppContext) -> Optional[Poster]:
    """POST to her brain (the recall route), as bridge/phone_brain.py does; None in mock mode. Tests set
    ctx.state["phone_brain_poster"]."""
    poster = ctx.state.get("phone_brain_poster")
    if poster is not None or getattr(ctx.settings, "openamika_mode", "mock") == "mock":
        return poster
    from .phone_brain import http_poster
    return http_poster(ctx.settings.openamika_brain_url)


def follow_up_task(ctx: AppContext, hub: AlertHub) -> Callable[[datetime], Awaitable[Optional[Alert]]]:
    """The follow-up's run: None (nothing sent, no slot used, nothing marked in her memory) in quiet hours, in Focus,
    with the day's cap spent, when her brain has no thread due or cannot be reached, or when she does not answer."""
    async def run(local: datetime) -> Optional[Alert]:
        if hub.quiet_now() or hub.focus_now() or hub.proactive_left() <= 0:
            return None
        poster = brain_poster(ctx)
        inject = getattr(ctx.openamika, "inject", None)
        if poster is None or inject is None:
            return None
        try:
            status, data = await poster(RECALL_PATH, {"message": FOLLOW_UP_PEEK}, PEEK_TIMEOUT_S)
        except Exception:  # her brain is away: nothing to ask today
            return None
        if status != 200 or not isinstance(data, dict) or not str(data.get("block") or "").strip():
            log_event(ctx.logger, "follow-up: none due", event="scheduled_task", task_id=FOLLOW_UP_ID, status="none_due")
            return None
        context = f"[Context: time {local.isoformat(timespec='minutes')}; your reply reaches him as a notification on his Apple Watch]"
        try:
            text = await asyncio.wait_for(inject(FOLLOW_UP_NOTE, context), INJECT_TIMEOUT_S)
        except Exception:  # down or slow: unlike a reminder, a question of hers is not sent in her absence
            return None
        text = text if isinstance(text, str) else getattr(text, "text", "")
        if not text or not text.strip():
            return None
        return Alert(kind="notify", title="Amika", body=text.strip(), deep_link="amika://chat", proactive=True)
    return run


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(STORE)
    hub: AlertHub = ctx.state["alerts"]  # bridge.alerts registers first (bridge/features.py)
    scheduler = Scheduler(ctx, hub)
    # Delete All keeps the built-ins (lead review of heart): this app's wipe restores them from the registry.
    # Its count (GET /debug, Delete All checks) is the user's tasks: built-ins are configuration, not the user's data.
    ctx.storage.register(dataclasses.replace(
        STORE, wipe=scheduler.wipe_rows,
        count=lambda conn: conn.execute("SELECT COUNT(*) FROM scheduled_tasks WHERE builtin = 0").fetchone()[0]))
    ctx.state["scheduler"] = scheduler
    ctx.state["work_watcher"] = WorkWatcher(ctx, hub)
    scheduler.register_builtin(BuiltinTask(id=HOURLY_ID, title="Hourly digest", cron="0 * * * *", deliver="notify",
                                           prompt="", runs_on="devices"))
    scheduler.register_builtin(BuiltinTask(id=SUMMARY_ID, title="Daily summary", cron="0 21 * * *", deliver="notify",
                                           prompt=SUMMARY_PROMPT, context=_digest_context(ctx), rings_on_devices=True))
    scheduler.register_builtin(BuiltinTask(id=FOLLOW_UP_ID, title="Follow-up", cron=FOLLOW_UP_CRON, deliver="notify",
                                           proactive=True, run=follow_up_task(ctx, hub)))
    ctx.state["evening_summary"] = lambda needs_reply, mail=True: evening_summary(scheduler, needs_reply, mail=mail)

    @app.get("/scheduled-tasks", response_model=TasksResponse, dependencies=ctx.authed)
    async def list_tasks():
        return TasksResponse(tasks=[t for t in (scheduler.describe(r) for r in scheduler.rows()) if t is not None])

    @app.post("/scheduled-tasks", response_model=ScheduledTask, status_code=201, dependencies=ctx.authed)
    async def create_task(body: TaskCreate):
        prompt = clean_prompt(body.prompt)
        if not prompt:
            return JSONResponse({"error": "invalid_request", "problems": [{"field": "prompt", "problem": "empty"}]}, status_code=422)
        task_id = f"st-{uuid.uuid4().hex[:12]}"
        ctx.storage.execute("INSERT INTO scheduled_tasks (id, cron, prompt, enabled, deliver, builtin, created_at) VALUES (?, ?, ?, ?, ?, 0, ?)",
                            (task_id, body.cron, prompt, int(body.enabled), body.deliver,
                             ctx.now().astimezone(timezone.utc).isoformat(timespec="microseconds")))
        log_event(ctx.logger, "scheduled task created", event="scheduled_task", task_id=task_id, status="created")
        return scheduler.describe(scheduler.row(task_id))

    @app.patch("/scheduled-tasks/{task_id}", response_model=ScheduledTask, dependencies=ctx.authed)
    async def update_task(task_id: str, body: TaskUpdate):
        row = scheduler.row(task_id)
        if row is None or (row["builtin"] and task_id not in scheduler.builtins):
            return _error(404, "unknown_task")
        builtin = scheduler.builtins.get(task_id)
        if builtin and builtin.runs_on == "devices":
            return _error(409, "owned_by_devices")  # the hourly lives on the Watch and the iPhone (docs/HOURLY.md)
        if builtin and (body.prompt is not None or body.deliver is not None):
            return _error(409, "builtin_prompt_fixed")
        prompt = clean_prompt(body.prompt) if body.prompt is not None else row["prompt"]
        if not prompt and not builtin:
            return JSONResponse({"error": "invalid_request", "problems": [{"field": "prompt", "problem": "empty"}]}, status_code=422)
        ctx.storage.execute("UPDATE scheduled_tasks SET cron = ?, prompt = ?, enabled = ?, deliver = ? WHERE id = ?",
                            (body.cron or row["cron"], prompt, int(body.enabled if body.enabled is not None else row["enabled"]),
                             body.deliver or row["deliver"], task_id))
        log_event(ctx.logger, "scheduled task changed", event="scheduled_task", task_id=task_id, status="updated")
        return scheduler.describe(scheduler.row(task_id))

    @app.delete("/scheduled-tasks/{task_id}", dependencies=ctx.authed)
    async def delete_task(task_id: str):
        row = scheduler.row(task_id)
        if row is None:
            return _error(404, "unknown_task")
        if row["builtin"]:
            return _error(409, "builtin_cannot_be_deleted")  # turn it off instead (enabled: false)
        ctx.storage.execute("DELETE FROM scheduled_tasks WHERE id = ?", (task_id,))
        log_event(ctx.logger, "scheduled task deleted", event="scheduled_task", task_id=task_id, status="deleted")
        return {"ok": True}

    @app.post("/scheduled-tasks/{task_id}/run", response_model=RunResponse, dependencies=ctx.authed)
    async def run_task(task_id: str):
        row = scheduler.row(task_id)
        if row is None or (row["builtin"] and task_id not in scheduler.builtins):
            return _error(404, "unknown_task")
        builtin = scheduler.builtins.get(task_id)
        if builtin and builtin.runs_on == "devices":
            return _error(409, "owned_by_devices")
        status, delivery = await scheduler.run(task_id)
        if status == "already_running":
            return _error(409, "already_running")
        return RunResponse(ok=delivery is not None and delivery.delivered, status=status, delivery=delivery)

    @asynccontextmanager
    async def clock(_app: FastAPI):
        task = asyncio.create_task(scheduler.run_forever(ctx.state.get("alerts_scheduler_sleep", asyncio.sleep)))
        try:
            yield
        finally:
            task.cancel()
            with suppress(asyncio.CancelledError):
                await task

    add_lifespan(app, clock)
