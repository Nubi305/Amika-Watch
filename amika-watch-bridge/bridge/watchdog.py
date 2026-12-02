"""Event-loop watchdog (docs/REUSE.md section 1 item 9).

A supervisor (start-bridge.bat, launchd, systemd, the WinSW service) restarts a Bridge that has exited, but not one
that is still running with its event loop stuck: every request would then hang while the process looks alive. Here a
coroutine on the event loop beats once a second, and a plain thread checks the beat. When the loop has not run for
WATCHDOG_STALL_S seconds (default 60, 0 = off), the thread logs `watchdog_stall` and ends the process with exit code 3
(not 2: start-bridge.bat does not retry 2, which means a configuration problem), so the supervisor starts a fresh one.

System sleep: if the clock counts the time the PC slept, the first check after waking would see a huge age before the
loop had a chance to beat. The checking thread runs every check_s, so when its own gap since the last check is far
longer than that (more than check_s + stall_s / 2), the whole process was suspended, not the loop: the check then
starts counting again instead of exiting.
"""
from __future__ import annotations

import asyncio
import logging
import os
import threading
import time
from contextlib import asynccontextmanager, suppress
from typing import Callable

from fastapi import FastAPI

from .features import AppContext, add_lifespan
from .logging_setup import log_event

EXIT_STALL = 3


class LoopWatchdog:
    def __init__(self, stall_s: float, on_stall: Callable[[float], None], clock: Callable[[], float] = time.monotonic,
                 beat_s: float = 1.0, check_s: float | None = None) -> None:
        self.stall_s = stall_s
        self.on_stall = on_stall
        self.clock = clock
        self.beat_s = beat_s
        self.check_s = check_s if check_s is not None else max(0.05, min(5.0, stall_s / 4))
        self.last_beat = clock()
        self.last_check = self.last_beat
        self.resumes = 0
        self.fired = False
        self._stop = threading.Event()
        self._thread: threading.Thread | None = None

    def beat(self) -> None:
        self.last_beat = self.clock()

    def check(self) -> bool:
        """True (and on_stall called, once) when the loop has not beaten for longer than stall_s."""
        if self.fired:
            return True
        now = self.clock()
        gap, self.last_check = now - self.last_check, now
        if gap > self.check_s + self.stall_s / 2:  # the process itself was not running (sleep): not a loop stall
            self.resumes += 1
            self.last_beat = now
            return False
        age = now - self.last_beat
        if age > self.stall_s:
            self.fired = True
            self.on_stall(age)
            return True
        return False

    async def heartbeat(self) -> None:
        while True:
            self.beat()
            await asyncio.sleep(self.beat_s)

    def _watch(self) -> None:
        while not self._stop.wait(self.check_s):
            if self.check():
                return

    def start_thread(self) -> None:
        self.beat()
        self.last_check = self.last_beat
        self._thread = threading.Thread(target=self._watch, name="amika-watchdog", daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop.set()
        if self._thread is not None:
            self._thread.join(timeout=2)


def exit_on_stall(logger: logging.Logger, exit_fn: Callable[[int], None] = os._exit) -> Callable[[float], None]:
    def on_stall(age: float) -> None:
        log_event(logger, "event loop stalled: exiting so the supervisor restarts the Bridge", logging.CRITICAL,
                  event="watchdog_stall", duration_ms=int(age * 1000))
        for handler in logger.handlers:
            with suppress(Exception):
                handler.flush()
        exit_fn(EXIT_STALL)  # os._exit: the loop is stuck, so a normal shutdown would hang too
    return on_stall


def register(app: FastAPI, ctx: AppContext) -> None:
    stall_s = getattr(ctx.settings, "watchdog_stall_s", 0)
    if not stall_s or stall_s <= 0:
        return

    @asynccontextmanager
    async def watch(_app: FastAPI):
        # Tests may put a "watchdog_factory" in ctx.state before the app starts.
        factory = ctx.state.get("watchdog_factory") or (lambda: LoopWatchdog(stall_s, exit_on_stall(ctx.logger)))
        dog = factory()
        ctx.state["watchdog"] = dog
        task = asyncio.create_task(dog.heartbeat())
        dog.start_thread()
        try:
            yield
        finally:
            dog.stop()
            task.cancel()
            with suppress(asyncio.CancelledError):
                await task

    add_lifespan(app, watch)
