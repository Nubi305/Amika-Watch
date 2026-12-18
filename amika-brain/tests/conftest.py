"""Shared pieces for amika-brain's tests: no models and no Ollama. A fake Ollama server speaks its native API
(/api/version, /api/tags, /api/show, /api/chat as an NDJSON stream), and aiohttp apps run in a background thread."""
from __future__ import annotations

import asyncio
import json
import re
import socket
import sys
import threading
from pathlib import Path
from typing import Callable, Optional

import pytest
from aiohttp import web

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class ServerHost:
    """Runs aiohttp apps on 127.0.0.1 in a background thread with its own event loop."""

    def __init__(self) -> None:
        self.loop = asyncio.new_event_loop()
        self._thread = threading.Thread(target=self.loop.run_forever, daemon=True, name="amika-brain-tests")
        self._thread.start()
        self._runners: dict[int, web.AppRunner] = {}

    def run(self, coro, timeout: float = 15):
        return asyncio.run_coroutine_threadsafe(coro, self.loop).result(timeout)

    def start(self, app: web.Application, port: Optional[int] = None) -> str:
        port = port or free_port()

        async def go() -> None:
            runner = web.AppRunner(app, handle_signals=False, shutdown_timeout=0.2)
            await runner.setup()
            await web.TCPSite(runner, "127.0.0.1", port, reuse_address=True).start()
            self._runners[port] = runner

        self.run(go())
        return f"http://127.0.0.1:{port}"

    def stop(self, url: str) -> None:
        runner = self._runners.pop(int(url.rsplit(":", 1)[1]), None)
        if runner is not None:
            self.run(runner.cleanup())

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


class FakeOllama:
    """Ollama's native API, enough of it. `script(body) -> str` writes each chat reply (default: one tagged line);
    replies are streamed a few characters per NDJSON line, `delay_s` apart. Every request body is kept in `chats`."""

    def __init__(self) -> None:
        self.models = ["qwen3:8b"]
        self.thinking: set[str] = set()
        self.vision: set[str] = set()  # models that take images (Ollama's capability "vision")
        self.chats: list[dict] = []
        self.generates: list[dict] = []
        self.loads: list[dict] = []
        self.forgot = False  # as after a restart: nothing is loaded any more
        self.warms: list[dict] = []  # the read of her persona at start: a chat that may write one token
        self.script: Callable[[dict], str] = lambda body: '[casual_happy]"Hi there."'
        self.facts: Callable[[dict], list] = lambda body: []
        self.delay_s = 0.0
        self.warm_s = 0.0  # how long reading her persona takes (on an Intel Mac's CPU, a minute or more)
        self.ps_s = 0.0  # how long GET /api/ps takes (a busy CPU: longer than the brain's 5 s check)
        self.status = 200
        self.error = ""
        self.cut_short = False
        self.aborted = 0
        self.app = web.Application()
        self.app.router.add_get("/api/version", self.version)
        self.app.router.add_get("/api/tags", self.tags)
        self.app.router.add_get("/api/ps", self.ps)
        self.app.router.add_post("/api/show", self.show)
        self.app.router.add_post("/api/chat", self.chat)
        self.app.router.add_post("/api/generate", self.generate)

    async def version(self, _request: web.Request) -> web.Response:
        return web.json_response({"version": "0.99.0-fake"})

    async def tags(self, _request: web.Request) -> web.Response:
        return web.json_response({"models": [{"name": name, "model": name, "size": 5_200_000_000,
                                              "details": {"parameter_size": "8B", "quantization_level": "Q4_K_M"}}
                                             for name in self.models]})

    async def ps(self, _request: web.Request) -> web.Response:
        if self.ps_s:
            await asyncio.sleep(self.ps_s)
        return web.json_response({"models": [{"name": body.get("model"), "model": body.get("model")} for body in self.loads[-1:] if not self.forgot]})

    async def show(self, request: web.Request) -> web.Response:
        model = (await request.json()).get("model")
        if model not in self.models:
            return web.json_response({"error": f"model '{model}' not found"}, status=404)
        return web.json_response({"capabilities": ["completion"] + (["thinking"] if model in self.thinking else [])
                                  + (["vision"] if model in self.vision else [])})

    async def generate(self, request: web.Request) -> web.Response:
        """A raw prompt (tools/slot_check.py counts tokens with it): its words as tokens, and a start token."""
        body = await request.json()
        keep = body.get("keep_alive")
        if isinstance(keep, str) and re.fullmatch(r"\s*-?\d+(\.\d+)?\s*", keep) and keep.strip() != "0":
            return web.json_response({"error": f'time: missing unit in duration "{keep}"'}, status=400)  # as /api/chat
        self.generates.append(body)
        if body.get("images"):  # the Bridge's describer (tools/look_check.py, tools/eyes_check.py streams it)
            lines = [{"response": "A red circle", "done": False}, {"response": " and a blue square.", "done": False},
                     {"response": "", "done": True, "prompt_eval_count": 300, "prompt_eval_duration": 2_000_000_000,
                      "load_duration": 1_000_000, "eval_count": 9}]
            return web.Response(body=b"".join(json.dumps(line).encode() + b"\n" for line in lines),
                                content_type="application/x-ndjson")
        return web.json_response({"model": body.get("model"), "response": ".", "done": True,
                                  "prompt_eval_count": len(body.get("prompt", "").split()) + 1})

    async def chat(self, request: web.Request) -> web.StreamResponse:
        body = await request.json()
        keep = body.get("keep_alive")
        if isinstance(keep, str) and re.fullmatch(r"\s*-?\d+(\.\d+)?\s*", keep) and keep.strip() != "0":
            # as Ollama 0.40.19 (Intel run 47005251901): a string is parsed as a Go duration, which needs a unit
            return web.json_response({"error": f'time: missing unit in duration "{keep}"'}, status=400)
        if not body.get("messages"):
            self.loads.append(body)
            self.forgot = False  # loaded again: in memory (GET /api/ps) from now on, as in Ollama
            return web.json_response({"model": body.get("model"), "done": True, "done_reason": "load"})
        if (body.get("options") or {}).get("num_predict") == 1 and self.status == 200 and body.get("model") in self.models:
            self.warms.append(body)
            if self.warm_s:
                await asyncio.sleep(self.warm_s)
            return web.Response(body=json.dumps({"model": body["model"], "message": {"role": "assistant", "content": ""},
                                                 "done": True, "prompt_eval_count": 880,
                                                 "prompt_eval_duration": int(self.warm_s * 1e9)}).encode() + b"\n",
                                content_type="application/x-ndjson")
        self.chats.append(body)
        if self.status != 200:
            return web.json_response({"error": self.error or "boom"}, status=self.status)
        if body.get("model") not in self.models:
            return web.json_response({"error": f"model '{body.get('model')}' not found"}, status=404)
        text = json.dumps({"facts": self.facts(body)}) if body.get("format") == "json" else self.script(body)
        response = web.StreamResponse(headers={"Content-Type": "application/x-ndjson"})
        await response.prepare(request)
        try:
            for start in range(0, len(text), 7):
                line = {"model": body["model"], "message": {"role": "assistant", "content": text[start:start + 7]}, "done": False}
                await response.write(json.dumps(line).encode() + b"\n")
                if self.delay_s:
                    await asyncio.sleep(self.delay_s)
            if not self.cut_short:
                await response.write(json.dumps({"model": body["model"], "message": {"role": "assistant", "content": ""},
                                                 "done": True, "done_reason": "stop", "prompt_eval_count": 900,
                                                 "eval_count": 30}).encode() + b"\n")
            await response.write_eof()
        except (ConnectionResetError, asyncio.CancelledError, ConnectionError):
            self.aborted += 1  # the brain hung up: a newer message, or a wipe
            raise
        return response

    def system_of(self, index: int = -1) -> str:
        return self.chats[index]["messages"][0]["content"]


@pytest.fixture(scope="session")
def host():
    h = ServerHost()
    yield h
    h.close()


@pytest.fixture
def fake_ollama(host):
    fake = host.run(_build(FakeOllama))
    fake.url = host.start(fake.app)
    yield fake
    host.stop(fake.url)


async def _build(factory):
    return factory()


@pytest.fixture
def home(tmp_path):
    """Her data folder for one test (outside the repository, as on his Mac)."""
    folder = tmp_path / "Application Support" / "AmikaBrain"
    folder.mkdir(parents=True)
    return folder


class _Calls:
    """The sync face of the async client: emit(...) and call(...) from the test's thread."""

    def __init__(self, client: "Client"):
        self.client = client

    def emit(self, event: str, data=None) -> None:
        self.client.run(self.client.aio.emit(event, data))

    def call(self, event: str, data=None, timeout: float = 5):
        return self.client.run(self.client.aio.call(event, data, timeout=timeout), timeout + 2)


class Client:
    """A Socket.IO client like the Bridge's (the async client, on a loop of its own): collects (event, payload)."""

    def __init__(self, url: str):
        import socketio

        self.events: list[tuple[str, dict]] = []
        self.times: dict[str, float] = {}
        self.ended = threading.Event()
        self.loop = asyncio.new_event_loop()
        self._thread = threading.Thread(target=self.loop.run_forever, daemon=True, name="amika-brain-test-client")
        self._thread.start()
        self.aio = self.run(_build(lambda: socketio.AsyncClient(reconnection=False)))
        for name in ("begin", "surface_done", "deep_done", "error", "end", "soul_proposal"):
            self.aio.on(name, self._keep(name))
        # The Bridge's `screen` (bridge/openamika_live.py), made up: the texts it reads, and the words that flag
        # (`screen_flags`); `screen_on` False answers as a Bridge with no screen does.
        self.screened: list[str] = []
        self.screen_flags: tuple[str, ...] = ()
        self.screen_on = True

        async def screen(data=None):
            text = str((data or {}).get("text") or "")
            self.screened.append(text)
            if not self.screen_on:
                return {"screened": False}
            return {"screened": True, "flagged": any(w in text.lower() for w in self.screen_flags)}
        self.aio.on("screen", screen)
        self.run(self.aio.connect(url, transports=["websocket"], wait_timeout=5))
        self.sio = _Calls(self)

    def run(self, coro, timeout: float = 10):
        return asyncio.run_coroutine_threadsafe(coro, self.loop).result(timeout)

    def _keep(self, name: str):
        import time

        async def handler(data=None):
            self.events.append((name, data or {}))
            self.times.setdefault(name, time.monotonic())
            if name == "end":
                self.ended.set()
        return handler

    def names(self) -> list[str]:
        return [name for name, _ in self.events]

    def say(self, text: str, turn_id: str, context: str = "", wait: bool = True, keep: bool = True,
            image: Optional[str] = None, verdict_id: Optional[str] = None, **fields) -> list[tuple[str, dict]]:
        """One whole turn as the Bridge runs it: message, wait for `end`, then protect and speech_done. `image`: a
        Look's photo (base64 JPEG). `verdict_id`: the Bridge's crisis verdict follows for this turn (D-469)."""
        self.events.clear(); self.times.clear(); self.ended.clear()
        message = {"text": text, "turn_id": turn_id, "context": context, "channel": "voice", "voice": True}
        if image is not None:
            message["image"] = image
        if verdict_id is not None:
            message["verdict_id"] = verdict_id
        message.update(fields)  # more of what the Bridge sends (person_turn)
        self.sio.emit("message", message)
        if wait:
            assert self.ended.wait(10), f"no end: {self.names()}"
            if keep:
                assert self.sio.call("protect", {}, timeout=5) == {"ok": True}
                self.sio.call("speech_done", {"turn_id": turn_id}, timeout=5)
        return list(self.events)

    def close(self) -> None:
        if self._thread.is_alive():
            try:
                self.run(self.aio.disconnect())
            except Exception:
                pass
            self.loop.call_soon_threadsafe(self.loop.stop)
            self._thread.join(3)


@pytest.fixture
def clients():
    made: list[Client] = []

    def connect(url: str) -> Client:
        made.append(Client(url))
        return made[-1]

    yield connect
    for client in made:
        client.close()
