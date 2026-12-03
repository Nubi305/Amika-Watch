"""Talk first: on B-lite her one model has one slot (OLLAMA_NUM_PARALLEL=1, D-72), so a Talk sent while the Bridge's
mail sorting or journal holds it waits for that call to finish (about 20 s for one mail-sorting call on the Intel
runner, run 47012242010). Here a Talk comes first:

- a background call to her model (mail sorting, the journal) does not start while a Talk is being answered;
- when a Talk starts during one, that call is cancelled: its HTTP request is closed, so Ollama stops working on it,
  and it runs again once no Talk is being answered. Nothing that matters is lost: mail sorting asks again about the
  same thread, the journal writes the same entry.

Look is his own request and the crisis guard is part of a Talk: neither goes through here, and neither is cancelled.
A Talk is a request to one of `TALK_PATHS` (the studio's talk marker uses the same set), from its first byte until its
last (a streamed reply until it ends, /live while the socket is open). Only calls to her model on B-lite wait
(`OllamaCalls.keeps_her`): anywhere else her brain's model is not the Bridge's and nothing waits.
"""
from __future__ import annotations

import asyncio
import time
from typing import Any, Awaitable, Callable, Optional, TypeVar

from .fallback_voice import TALK_PATHS
from .ollama_options import OllamaCalls

T = TypeVar("T")


class TalkWaitedTooLong(Exception):
    """A Talk was being answered for longer than the caller could wait; the call did not run (try it next time)."""


class TalkFirst:
    def __init__(self) -> None:
        self.talks = 0
        self._quiet: Optional[asyncio.Event] = None
        self._running: set[asyncio.Task[Any]] = set()
        self._cut: set[asyncio.Task[Any]] = set()
        self.cancelled = 0  # background calls cancelled for a Talk (for the tests and the logs)

    def _event(self) -> asyncio.Event:
        if self._quiet is None:
            self._quiet = asyncio.Event()
            if self.talks == 0:
                self._quiet.set()
        return self._quiet

    def talk_started(self) -> None:
        self.talks += 1
        self._event().clear()
        for task in list(self._running):
            if not task.done():
                self._cut.add(task)
                task.cancel()  # closes its HTTP request (httpx), so Ollama stops writing the answer

    def talk_ended(self) -> None:
        self.talks = max(0, self.talks - 1)
        if self.talks == 0:
            self._event().set()

    async def _wait_quiet(self, deadline: Optional[float]) -> None:
        while self.talks:
            if deadline is None:
                await self._event().wait()
                continue
            left = deadline - time.monotonic()
            if left <= 0:
                raise TalkWaitedTooLong()
            try:
                await asyncio.wait_for(self._event().wait(), left)
            except asyncio.TimeoutError:
                raise TalkWaitedTooLong() from None

    async def run(self, call: Callable[[], Awaitable[T]], wait_s: Optional[float] = None) -> T:
        """`call()` once no Talk is being answered; again (from the start) whenever a Talk cancels it. `wait_s` bounds
        the whole wait for Talks to end (None: no bound); past it, TalkWaitedTooLong."""
        deadline = None if wait_s is None else time.monotonic() + wait_s
        while True:
            await self._wait_quiet(deadline)
            task = asyncio.ensure_future(call())
            self._running.add(task)
            try:
                return await task
            except asyncio.CancelledError:
                if task not in self._cut:
                    raise  # the caller itself was cancelled: not ours to retry
                self.cancelled += 1
                current = asyncio.current_task()
                if current is not None and current.cancelling():
                    raise
            finally:
                self._running.discard(task)
                self._cut.discard(task)


async def her_call(gate: Optional[TalkFirst], calls: Optional[OllamaCalls], model: str,
                   call: Callable[[], Awaitable[T]], wait_s: Optional[float] = None) -> T:
    """A background call to Ollama: through `gate` when it is to her model on B-lite, else as it is."""
    if gate is None or calls is None or not calls.keeps_her(model):
        return await call()
    return await gate.run(call, wait_s=wait_s)


class TalkFirstMiddleware:
    """Pure ASGI middleware: tells the gate when a Talk request starts and when its last byte has gone."""

    def __init__(self, app, gate: TalkFirst) -> None:
        self.app, self.gate = app, gate

    async def __call__(self, scope, receive, send):
        if scope.get("type") not in ("http", "websocket") or scope.get("path") not in TALK_PATHS:
            return await self.app(scope, receive, send)
        self.gate.talk_started()
        try:
            return await self.app(scope, receive, send)
        finally:
            self.gate.talk_ended()
