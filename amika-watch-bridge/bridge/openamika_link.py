"""OpenAmika around the routes: `Server-Timing` on /talk and /audio (stt, brain, tts in ms, numbers only), the
link to OpenAmika checked at startup (spec 25.5: log "Bridge started, OpenAmika: up/down") and closed at shutdown.
"""
from __future__ import annotations

import asyncio
import logging

from fastapi import FastAPI

from .features import AppContext
from .logging_setup import log_event
from .timing import ServerTimingMiddleware

TIMED_PATHS = ("/talk", "/audio")


def register(app: FastAPI, ctx: AppContext) -> None:
    app.add_middleware(ServerTimingMiddleware, paths=TIMED_PATHS, logger=ctx.logger)
    client = ctx.openamika
    pending: set[asyncio.Task] = set()

    async def check() -> None:
        # The live client also loads its audio libraries and opens its links here (warm_up), off the first turn.
        probe = getattr(client, "warm_up", None) or client.health
        try:
            status = await asyncio.wait_for(probe(), 10)
        except Exception:
            status = "down"
        log_event(ctx.logger, f"Bridge started, OpenAmika: {status}", event="startup", openamika=status,
                  mode=getattr(client, "mode", None))

    async def startup() -> None:
        # In the background: a brain that is down must not hold up the Bridge (its link retries on the next call).
        task = asyncio.get_running_loop().create_task(check())
        pending.add(task)
        task.add_done_callback(pending.discard)

    async def shutdown() -> None:
        for task in list(pending):
            task.cancel()
        close = getattr(client, "aclose", None)
        if close is not None:
            try:
                await close()
            except Exception:
                log_event(ctx.logger, "OpenAmika link close failed", logging.WARNING, event="shutdown", error_kind="close_failed")

    app.router.on_startup.append(startup)
    app.router.on_shutdown.append(shutdown)
