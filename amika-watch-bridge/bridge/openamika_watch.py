"""OpenAmika crash watch (spec 17.3): notice when OpenAmika stops answering, and restart it only if the user said how.

- Every PROBE_INTERVAL_S while the Bridge runs, OpenAmika's health is probed (the same check as GET /health: the live
  client's gateway /health plus the brain link). /health and /debug run the probe too and record what they saw, so
  `openamika` there is always a probe's answer, never the result of the last /talk.
- Up -> down: `openamika_down` is logged once and `/health` carries `openamika_down_since` (for the alerts piece).
  Down -> up: `openamika_up` with how long she was down.
- OPENAMIKA_RESTART_CMD set in .env: the command (an argv list, never a shell) is started at most RESTART_DELAYS_S
  times: 30 s after she went down, then 2 min and 5 min after the try before. If she is still down 5 min after the
  last try, `openamika_restart_gave_up` is logged and nothing more is tried until she has come back up once.
  Not set: nothing is ever started (the Bridge never restarts something the user did not configure).
- A laptop sleeps (D-52). The loop notes the time of every turn on a clock that keeps counting while the PC sleeps
  and is not moved by a change of the wall clock (`continuous_clock`). Whenever a probe's answer is recorded (the
  loop's own, or one /health or /debug started, or one that was in flight as the lid closed) and the loop's turn is
  more than WAKE_GAP_S overdue, the PC slept (or the process was stopped): that is not OpenAmika crashing. `pc_woke`
  is logged and for WAKE_GRACE_S OpenAmika, who is waking too, may fail her probe without `openamika_down`,
  `openamika_down_since` or a restart try (/health still says "down" while she is: that is the probe's answer).
  Still down when the grace ends: a normal outage from then. An outage that began before the sleep keeps its
  `down_since`, but its restart timers start again at the wake, so sleeping through the backoff neither fires a try
  at once nor gives up. A nap so short that the turn is less than WAKE_GAP_S overdue is not seen as a sleep:
  OpenAmika then gets no grace (she slept under 50 s; a failed probe right after is treated as an outage, and the
  first restart try still waits its 30 s).
- The command is started detached: the Bridge does not wait for it (OpenAmika's own start script keeps running). Its
  exit code, when it ends, is logged (`openamika_restart_exit`); its output goes nowhere.
"""
from __future__ import annotations

import asyncio
import logging
import os
import sys
import time
from contextlib import asynccontextmanager, suppress
from datetime import datetime
from typing import Any, Awaitable, Callable, Sequence

from fastapi import FastAPI

from .features import AppContext, add_lifespan
from .logging_setup import log_event

PROBE_INTERVAL_S = 30.0
PROBE_TIMEOUT_S = 5.0
RESTART_DELAYS_S = (30.0, 120.0, 300.0)  # before try 1, 2, 3; the last also before giving up
WAKE_GAP_S = 15.0  # the loop's turn this much overdue (beyond the interval and one probe): the PC was asleep
WAKE_GRACE_S = 90.0  # after a wake, how long OpenAmika may be silent before it counts as down
COMPONENT = "openamika"
CREATE_NO_WINDOW, CREATE_NEW_PROCESS_GROUP = 0x08000000, 0x00000200  # Windows process creation flags



def continuous_clock() -> float:
    """Seconds that keep counting while the PC sleeps and do not follow the wall clock. time.monotonic stops during
    sleep on macOS and Linux, so: macOS CLOCK_MONOTONIC (counts sleep there), Linux CLOCK_BOOTTIME, else
    time.monotonic (Windows: counts sleep). Which clock counts a real Mac's sleep is from the platforms' manuals,
    not measured here."""
    if sys.platform == "darwin" and hasattr(time, "CLOCK_MONOTONIC"):
        return time.clock_gettime(time.CLOCK_MONOTONIC)
    if hasattr(time, "CLOCK_BOOTTIME"):
        return time.clock_gettime(time.CLOCK_BOOTTIME)
    return time.monotonic()


# (argv) -> a started process with `wait()`. Tests pass a fake; the real one is asyncio's subprocess.
Spawner = Callable[[Sequence[str]], Awaitable[Any]]


async def spawn_detached(argv: Sequence[str]) -> Any:
    """Starts `argv` without a shell, with no console window on Windows, output discarded."""
    devnull = asyncio.subprocess.DEVNULL
    kwargs: dict[str, Any] = {"stdin": devnull, "stdout": devnull, "stderr": devnull}
    if os.name == "nt":
        kwargs["creationflags"] = CREATE_NO_WINDOW | CREATE_NEW_PROCESS_GROUP
    else:
        kwargs["start_new_session"] = True  # a Ctrl+C or a Bridge restart does not take OpenAmika down with it
    return await asyncio.create_subprocess_exec(*argv, **kwargs)


class OpenAmikaWatch:
    def __init__(self, client: Any, logger: logging.Logger, now: Callable[[], datetime],
                 restart_cmd: Sequence[str] = (), spawner: Spawner = spawn_detached,
                 delays: Sequence[float] = RESTART_DELAYS_S, probe_timeout_s: float = PROBE_TIMEOUT_S,
                 clock: Callable[[], float] = continuous_clock):
        self.client, self.logger, self.now = client, logger, now
        self.restart_cmd = tuple(restart_cmd)
        self.spawner = spawner
        self.delays = tuple(delays)
        self.probe_timeout_s = probe_timeout_s
        self.clock = clock
        self.status: str | None = None  # None until the first probe
        self.down_since: datetime | None = None
        self.last_probe_at: datetime | None = None
        self.restarts = 0  # tries since she went down
        self.last_restart_at: datetime | None = None
        self.gave_up = False
        self.woke_at: datetime | None = None  # the last wake from sleep the loop noticed
        self._last_tick: float | None = None  # `clock` at the loop's last turn (or at the wake that was noticed)
        self._interval_s = PROBE_INTERVAL_S
        self._children: set[asyncio.Task] = set()

    @property
    def restart_enabled(self) -> bool:
        return bool(self.restart_cmd)

    async def probe(self) -> str:
        """Asks OpenAmika now, records the answer, restarts her if due. Returns "up", "down", "warming" or "mock".
        "warming" (amika-brain: up, her model still loading) is not an outage: no restart try."""
        try:
            status = await asyncio.wait_for(self.client.health(), self.probe_timeout_s)
        except Exception:
            status = "down"
        if status not in ("up", "mock", "warming"):
            status = "down"
        await self.observe(status)
        return status

    def tick(self, interval_s: float = PROBE_INTERVAL_S) -> bool:
        """Called at each turn of the loop, before its probe. True when this turn noticed a sleep."""
        woke = self._noticed_wake(self.now())
        self._last_tick, self._interval_s = self.clock(), interval_s
        return woke

    def _noticed_wake(self, now: datetime) -> bool:
        """True (and the grace starts) when the loop's turn is so overdue that the PC must have slept. Called for
        every recorded probe too, so a /health probe that arrives before the loop's own turn gets the grace."""
        if self._last_tick is None:  # no loop running (mock mode, or before its first turn)
            return False
        at = self.clock()
        late = (at - self._last_tick) - self._interval_s - self.probe_timeout_s
        if late < WAKE_GAP_S:
            return False
        self._last_tick = at  # this wake is noticed once; the next turn counts from here
        self.woke_at = now
        if self.down_since is not None:  # an outage from before the sleep: its timers start again now
            self.last_restart_at = now
        log_event(self.logger, "the PC woke from sleep", event="pc_woke", component="pc", asleep_s=int(late))
        return True

    def waking(self, now: datetime) -> bool:
        return self.woke_at is not None and 0 <= (now - self.woke_at).total_seconds() < WAKE_GRACE_S

    async def observe(self, status: str) -> None:
        now = self.now()
        self._noticed_wake(now)
        self.last_probe_at = now
        self.status = status
        if status == "down":
            if self.waking(now):  # she is waking with the PC: not an outage yet, and no restart try
                return
            if self.down_since is None:
                self.down_since = now
                log_event(self.logger, "OpenAmika stopped answering", logging.WARNING, event="openamika_down",
                          component=COMPONENT, openamika="down", action="restart" if self.restart_enabled else "none")
            await self._maybe_restart(now)
            return
        if self.down_since is not None:
            down_s = max(0, int((now - self.down_since).total_seconds()))
            log_event(self.logger, "OpenAmika is answering again", event="openamika_up", component=COMPONENT,
                      openamika=status, down_s=down_s, attempt=self.restarts)
        self.down_since, self.restarts, self.last_restart_at, self.gave_up = None, 0, None, False

    async def _maybe_restart(self, now: datetime) -> None:
        if not self.restart_enabled or self.gave_up or self.down_since is None:
            return
        since = self.last_restart_at or self.down_since
        waited = (now - since).total_seconds()
        if self.restarts >= len(self.delays):
            if waited >= self.delays[-1]:
                self.gave_up = True
                log_event(self.logger, "OpenAmika is still down after the restart tries; not trying again until she is back",
                          logging.ERROR, event="openamika_restart_gave_up", component=COMPONENT, attempt=self.restarts)
            return
        if waited < self.delays[self.restarts]:
            return
        self.restarts += 1
        self.last_restart_at = now
        try:
            process = await self.spawner(self.restart_cmd)
        except (OSError, ValueError) as exc:
            log_event(self.logger, "could not start OPENAMIKA_RESTART_CMD", logging.ERROR, event="openamika_restart",
                      component=COMPONENT, attempt=self.restarts,
                      error_kind="restart_cmd_not_found" if isinstance(exc, FileNotFoundError) else "restart_cmd_failed")
            return
        log_event(self.logger, "started OPENAMIKA_RESTART_CMD", logging.WARNING, event="openamika_restart",
                  component=COMPONENT, attempt=self.restarts,
                  delay_s=int(self.delays[self.restarts - 1]))
        wait = getattr(process, "wait", None)
        if wait is not None:
            task = asyncio.get_running_loop().create_task(self._reap(wait, self.restarts))
            self._children.add(task)
            task.add_done_callback(self._children.discard)

    async def _reap(self, wait: Callable[[], Awaitable[int]], attempt: int) -> None:
        with suppress(Exception):
            code = await wait()
            log_event(self.logger, "OPENAMIKA_RESTART_CMD ended", event="openamika_restart_exit", component=COMPONENT,
                      attempt=attempt, returncode=code)

    def summary(self) -> dict[str, Any]:
        def stamp(at: datetime | None) -> str | None:
            return None if at is None else at.isoformat(timespec="seconds")

        return {"openamika_down_since": stamp(self.down_since), "openamika_restarts": self.restarts,
                "openamika_restart": ("gave_up" if self.gave_up else "on") if self.restart_enabled else "off",
                "openamika_last_probe_at": stamp(self.last_probe_at), "pc_woke_at": stamp(self.woke_at)}

    async def run_forever(self, sleep: Callable[[float], Awaitable[Any]] = asyncio.sleep,
                          interval_s: float = PROBE_INTERVAL_S) -> None:
        while True:
            try:
                self.tick(interval_s)
                await self.probe()
            except Exception:  # pragma: no cover - a probe never raises, but the loop must not die
                log_event(self.logger, "OpenAmika probe failed", logging.WARNING, event="openamika_probe",
                          component=COMPONENT, error_kind="probe_failed")
            await sleep(interval_s)

    async def aclose(self) -> None:
        for task in list(self._children):
            task.cancel()
            with suppress(asyncio.CancelledError, Exception):
                await task


def watch_of(ctx: AppContext) -> OpenAmikaWatch | None:
    return ctx.state.get("openamika_watch")


async def probe_status(ctx: AppContext) -> str:
    """OpenAmika's status for /health and /debug: a probe now, recorded by the watch when there is one."""
    watch = watch_of(ctx)
    if watch is not None:
        return await watch.probe()
    try:
        return await asyncio.wait_for(ctx.openamika.health(), 3)
    except Exception:
        return "down"


def register(app: FastAPI, ctx: AppContext) -> None:
    watch = OpenAmikaWatch(ctx.openamika, ctx.logger, ctx.now, ctx.settings.openamika_restart_cmd,
                           spawner=ctx.state.get("openamika_spawner", spawn_detached),
                           probe_timeout_s=3.0)
    ctx.state["openamika_watch"] = watch

    @asynccontextmanager
    async def watching(_app: FastAPI):
        task = None
        if ctx.settings.openamika_mode != "mock" or ctx.state.get("openamika_watch_force"):
            sleep = ctx.state.get("openamika_watch_sleep", asyncio.sleep)
            task = asyncio.create_task(watch.run_forever(sleep))
        try:
            yield
        finally:
            if task is not None:
                task.cancel()
                with suppress(asyncio.CancelledError):
                    await task
            await watch.aclose()

    add_lifespan(app, watching)
