"""Red-team fixes that guard every route (docs/SECURITY.md): request body cap and the no-browser rule.

- Body cap (findings RT-01): FastAPI reads a request's whole body before it checks X-API-Key, so anyone on the LAN
  could make the Bridge hold an endless body in RAM. Every request body is now read here first, at most
  `max_body_bytes` (the largest legitimate body, a /look photo or 15 s of /audio as base64, plus slack); a longer one
  is answered 413 `body_too_large` without reading the rest. A Content-Length over the cap is refused before any of
  the body is read.
- No browsers (RT-03): the apps use native HTTP (URLSession), which never sends `Origin` or `Sec-Fetch-*`. A web page
  can: any site the user opens on the iPhone or the PC (an <img>, a form, fetch) or a DNS-rebinding page could send
  requests to the Bridge and, with wrong keys, get the user's own device blocked for 10 minutes again and again. A
  request carrying `Origin`, or `Sec-Fetch-Site` other than `none` (a URL the user typed), is refused 403
  `browser_request_refused` before the key check, so it never counts toward the lockout. `/pair` and `/pair.txt`
  keep their own rules (bridge/pairing.py): the PC's browser opens them.
- D-51 narrows RT-03 for the companion app: a browser request is let through when bridge/companion_app.py vouches
  that it is the page at /app talking to its own Bridge (same origin, an Origin and a Host that are the Bridge's own;
  the Host rule is the DNS-rebinding defence). Without that module nothing changes. Websockets from a page stay refused.

Both are pure ASGI middleware: they see every HTTP request, whatever route or feature answers it.
"""
from __future__ import annotations

import logging
import math

from fastapi import FastAPI
from fastapi.responses import JSONResponse
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from .features import AppContext
from .logging_setup import hash_ip, log_event
from .schemas import MAX_AUDIO_B64

BODY_SLACK = 512 * 1024  # JSON around the photo or audio, and the other fields
BODY_METHODS = frozenset({"POST", "PUT", "PATCH", "DELETE"})
OWN_BROWSER_RULES = frozenset({"/pair", "/pair.txt"})  # bridge/pairing.py checks these itself


def max_body_bytes(max_photo_bytes: int) -> int:
    """The largest body a legitimate request can have: a photo of max_photo_bytes or 15 s of audio, as base64."""
    return max(4 * math.ceil(max_photo_bytes / 3), MAX_AUDIO_B64) + BODY_SLACK


def _header(scope: Scope, name: bytes) -> str | None:
    for key, value in scope.get("headers") or ():
        if key.lower() == name:
            return value.decode("latin-1")
    return None


class _TooLarge(Exception):
    pass


class BodyLimitMiddleware:
    def __init__(self, app: ASGIApp, limit: int, logger: logging.Logger):
        self.app, self.limit, self.logger = app, limit, logger

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http" or scope.get("method") not in BODY_METHODS:
            await self.app(scope, receive, send)
            return
        declared = _header(scope, b"content-length")
        try:
            if declared is not None and int(declared) > self.limit:
                raise _TooLarge
            body = await self._read(receive)
        except _TooLarge:
            await self._refuse(scope, receive, send)
            return
        except ValueError:  # a Content-Length that is not a number
            await JSONResponse({"error": "bad_content_length"}, status_code=400)(scope, receive, send)
            return
        if body is None:  # the client went away before sending its whole body: nothing to answer
            return
        replayed = False

        async def replay() -> Message:
            nonlocal replayed
            if not replayed:
                replayed = True
                return {"type": "http.request", "body": body, "more_body": False}
            return await receive()  # after the body: wait for the disconnect, as the server would

        await self.app(scope, replay, send)

    async def _read(self, receive: Receive) -> bytes | None:
        chunks: list[bytes] = []
        size = 0
        while True:
            message = await receive()
            if message["type"] == "http.disconnect":
                return None
            chunk = message.get("body", b"")
            size += len(chunk)
            if size > self.limit:
                chunks.clear()
                raise _TooLarge
            chunks.append(chunk)
            if not message.get("more_body", False):
                return b"".join(chunks)

    async def _refuse(self, scope: Scope, receive: Receive, send: Send) -> None:
        client = scope.get("client")
        log_event(self.logger, "request body too large", logging.WARNING, event="body_too_large", path=scope.get("path", ""),
                  ip_hash=hash_ip(client[0] if client else None), error_kind="body_too_large")
        # Connection: close, so the server does not try to read the rest of the body to reuse the connection.
        await JSONResponse({"error": "body_too_large"}, status_code=413, headers={"Connection": "close"})(scope, receive, send)


def browser_problem(scope: Scope) -> str | None:
    """Why this request looks like it came from a web page, or None. Native apps send neither header."""
    if _header(scope, b"origin") is not None:
        return "origin"
    site = _header(scope, b"sec-fetch-site")
    if site is not None and site.strip().lower() != "none":
        return "sec_fetch_site"
    return None


class NoBrowserMiddleware:
    def __init__(self, app: ASGIApp, logger: logging.Logger, same_origin_problem=None):
        self.app, self.logger = app, logger
        # D-51: bridge/companion_app.py's check, `scope -> why not | None`; None here = no browser is ever let in.
        self.same_origin_problem = same_origin_problem

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] not in ("http", "websocket") or scope.get("path") in OWN_BROWSER_RULES:
            await self.app(scope, receive, send)
            return
        problem = browser_problem(scope)
        if problem is None:
            await self.app(scope, receive, send)
            return
        if self.same_origin_problem is not None:
            if self.same_origin_problem(scope) is None:  # the companion page, same origin (D-51)
                await self.app(scope, receive, send)
                return
        client = scope.get("client")
        log_event(self.logger, "refused a request from a web page", logging.WARNING, event="browser_refused",
                  path=scope.get("path", ""), ip_hash=hash_ip(client[0] if client else None), error_kind=problem)
        if scope["type"] == "http":
            await JSONResponse({"error": "browser_request_refused"}, status_code=403)(scope, receive, send)
        else:
            from starlette.websockets import WebSocketClose

            await WebSocketClose(code=1008)(scope, receive, send)


def register(app: FastAPI, ctx: AppContext) -> None:
    app.add_middleware(NoBrowserMiddleware, logger=ctx.logger, same_origin_problem=ctx.state.get("app_same_origin_problem"))
    limit = max_body_bytes(int(getattr(ctx.settings, "max_photo_bytes", 1_000_000)))
    ctx.state["max_body_bytes"] = limit
    app.add_middleware(BodyLimitMiddleware, limit=limit, logger=ctx.logger)
