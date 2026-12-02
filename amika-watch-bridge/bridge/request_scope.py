"""When a request reached the Bridge, and what to do once its response has gone out.

`/talk` and `/audio` have one budget, `TALK_TIMEOUT_S`, counted from the moment the request reached the Bridge (the
app's own 10 s timer started even earlier): on `/audio` speech to text, her brain and her voice all come out of it.
`remaining(budget_s)` is what is left of it.

`after_response(hook)` runs `hook(scope)` once the response has been handed to the server, e.g. to tell her brain
that her reply was delivered (`speech_done`, which archives the turn into her memory). The hook gets the request's
`RequestScope` and decides from `delivered_within(budget_s)` whether the reply went out in time to count.

`RequestScopeMiddleware` (pure ASGI, added by `create_app`) opens a scope for every HTTP request. Outside one,
`remaining` gives the whole budget and `after_response` returns False, so the caller acts at once.
"""
from __future__ import annotations

import asyncio
import contextvars
import logging
import time
from dataclasses import dataclass, field
from typing import Awaitable, Callable, Optional

from .logging_setup import log_event

HOOK_TIMEOUT_S = 2.0
Hook = Callable[["RequestScope"], Awaitable[None]]


@dataclass
class RequestScope:
    started: float  # time.monotonic() when the request reached the Bridge
    status: Optional[int] = None  # the response's status code, once it starts
    sent_at: Optional[float] = None  # time.monotonic() once the last byte of the response was handed to the server
    hooks: list[Hook] = field(default_factory=list)

    def delivered_within(self, budget_s: float) -> bool:
        """A 2xx response went out completely within `budget_s` of the request's arrival."""
        return (self.status is not None and 200 <= self.status < 300 and self.sent_at is not None
                and self.sent_at - self.started <= budget_s)


_current: contextvars.ContextVar[Optional[RequestScope]] = contextvars.ContextVar("amika_request_scope", default=None)


def current() -> Optional[RequestScope]:
    return _current.get()


def remaining(budget_s: float) -> float:
    """Seconds left of `budget_s`, counted from the request's arrival (all of it outside a request; never < 0)."""
    scope = _current.get()
    if scope is None:
        return budget_s
    return max(0.0, scope.started + budget_s - time.monotonic())


def after_response(hook: Hook) -> bool:
    """Queues `hook` to run once the response has gone out. False outside a request: the caller does it now."""
    scope = _current.get()
    if scope is None:
        return False
    scope.hooks.append(hook)
    return True


class RequestScopeMiddleware:
    """Pure ASGI, so the scope set here is the very object the endpoint sees (a context copy shares it), and it sees
    the response's own `send` calls. The hooks run after the last byte was handed to the server, before the request
    is finished (each at most HOOK_TIMEOUT_S)."""

    def __init__(self, app, logger: Optional[logging.Logger] = None):
        self.app = app
        self.logger = logger

    async def __call__(self, scope, receive, send):
        if scope.get("type") != "http":
            await self.app(scope, receive, send)
            return
        request = RequestScope(time.monotonic())
        token = _current.set(request)

        async def send_noting(message):
            if message.get("type") == "http.response.start":
                request.status = int(message.get("status") or 0)
            await send(message)
            if message.get("type") == "http.response.body" and not message.get("more_body", False):
                request.sent_at = time.monotonic()

        try:
            await self.app(scope, receive, send_noting)
        finally:
            _current.reset(token)
            for hook in request.hooks:
                try:
                    await asyncio.wait_for(hook(request), HOOK_TIMEOUT_S)
                except Exception:
                    if self.logger is not None:
                        log_event(self.logger, "after-response step failed", logging.WARNING, event="request",
                                  path=scope.get("path"), error_kind="after_response_failed")
