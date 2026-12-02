"""Per-request stage timings, sent back as a `Server-Timing` header (stt, brain, tts in ms; numbers only).

The OpenAmika clients call `measure("brain")` / `record("tts", ms)`; `ServerTimingMiddleware` gives each request
on its paths a fresh dict to collect them, writes the header when the response starts and logs the numbers
(never what was said). Outside such a request the calls do nothing.
"""
from __future__ import annotations

import contextvars
import logging
import time
from contextlib import contextmanager
from typing import Iterator

from .logging_setup import log_event

STAGES = ("stt", "brain", "tts")
_current: contextvars.ContextVar[dict[str, float] | None] = contextvars.ContextVar("amika_timings", default=None)


def record(stage: str, ms: float) -> None:
    marks = _current.get()
    if marks is not None:
        marks[stage] = marks.get(stage, 0.0) + ms


@contextmanager
def measure(stage: str) -> Iterator[None]:
    started = time.perf_counter()
    try:
        yield
    finally:
        record(stage, (time.perf_counter() - started) * 1000)


def header_value(marks: dict[str, float]) -> str:
    """`stt;dur=812.4, brain;dur=2301.0, tts;dur=640.2`: known stage names and numbers only."""
    return ", ".join(f"{stage};dur={marks[stage]:.1f}" for stage in STAGES if stage in marks)


class ServerTimingMiddleware:
    """Pure ASGI, so the dict set here is the one the endpoint fills (a context copy shares the same object)."""

    def __init__(self, app, paths: tuple[str, ...], logger: logging.Logger):
        self.app = app
        self.paths = frozenset(paths)
        self.logger = logger

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http" or scope.get("path") not in self.paths:
            await self.app(scope, receive, send)
            return
        marks: dict[str, float] = {}
        token = _current.set(marks)

        async def send_with_timing(message):
            if message.get("type") == "http.response.start" and marks:
                headers = list(message.get("headers") or [])
                headers.append((b"server-timing", header_value(marks).encode("ascii")))
                message = {**message, "headers": headers}
            await send(message)

        try:
            await self.app(scope, receive, send_with_timing)
        finally:
            _current.reset(token)
            if marks:
                log_event(self.logger, "timing", event="timing", path=scope.get("path"),
                          **{f"{stage}_ms": round(marks[stage], 1) for stage in STAGES if stage in marks})
