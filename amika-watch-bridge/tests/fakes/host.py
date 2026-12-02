"""Runs aiohttp apps on 127.0.0.1 in a background thread with its own event loop."""
from __future__ import annotations

import asyncio
import socket
import threading
from typing import Awaitable, Callable

from aiohttp import web


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class ServerHost:
    def __init__(self) -> None:
        self.loop = asyncio.new_event_loop()
        self._thread = threading.Thread(target=self.loop.run_forever, daemon=True, name="fake-openamika")
        self._thread.start()
        self._runners: dict[int, tuple[web.AppRunner, Callable[[], Awaitable[None]] | None]] = {}

    def run(self, coro, timeout: float = 10):
        return asyncio.run_coroutine_threadsafe(coro, self.loop).result(timeout)

    def start(self, app: web.Application, port: int | None = None,
              before_stop: Callable[[], Awaitable[None]] | None = None) -> str:
        """Serves `app`; returns its base URL. `before_stop` runs first on stop (e.g. drop Socket.IO clients)."""
        port = port or free_port()

        async def go() -> None:
            runner = web.AppRunner(app, handle_signals=False, shutdown_timeout=0.2)
            await runner.setup()
            await web.TCPSite(runner, "127.0.0.1", port, reuse_address=True).start()
            self._runners[port] = (runner, before_stop)

        self.run(go())
        return f"http://127.0.0.1:{port}"

    def running(self, url: str) -> bool:
        return int(url.rsplit(":", 1)[1]) in self._runners

    def stop(self, url: str, graceful: bool = True) -> None:
        """graceful: run `before_stop` (a Socket.IO server says goodbye); otherwise the connections just break,
        as when the process is killed."""
        port = int(url.rsplit(":", 1)[1])

        async def go() -> None:
            runner, before_stop = self._runners.pop(port)
            if graceful and before_stop is not None:
                await before_stop()
            await runner.cleanup()

        self.run(go())

    def close(self) -> None:
        for port in list(self._runners):
            self.stop(f"http://127.0.0.1:{port}")

        async def cancel_the_rest() -> None:
            tasks = [t for t in asyncio.all_tasks() if t is not asyncio.current_task()]
            for task in tasks:
                task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)

        self.run(cancel_the_rest())
        self.loop.call_soon_threadsafe(self.loop.stop)
        self._thread.join(5)
