"""The evals' judge as a local HTTP service (runs in testkit's venv, which has torch; the evals venv does not):
POST /generate {prompt, max_new_tokens?, temperature?, seed?, schema?} -> {text}  (schema: a JSON schema the answer must fit). GET /health -> {ok, model}."""
from __future__ import annotations

import asyncio
from typing import Protocol

from aiohttp import web


class JudgeLike(Protocol):
    name: str

    def generate(self, prompt: str, max_new_tokens: int = ..., temperature: float = ..., seed: int = ...,
                 schema: dict | None = ...) -> str: ...


class JudgeServer:
    def __init__(self, judge: JudgeLike):
        self.judge = judge
        self.calls = 0
        self.app = web.Application(client_max_size=4 * 1024 * 1024)
        self.app.router.add_post("/generate", self.generate)
        self.app.router.add_get("/health", self.health)

    async def health(self, _request: web.Request) -> web.Response:
        return web.json_response({"ok": True, "model": self.judge.name})

    async def generate(self, request: web.Request) -> web.Response:
        try:
            body = await request.json()
            prompt = str(body["prompt"])
            max_new = max(1, min(2048, int(body.get("max_new_tokens", 512))))
            temperature = max(0.0, min(2.0, float(body.get("temperature", 0.0))))
            seed = int(body.get("seed", 0))
            schema = body.get("schema")
            if schema is not None and not isinstance(schema, dict):
                raise TypeError("schema")
        except (ValueError, KeyError, TypeError):
            return web.json_response({"error": "bad_request"}, status=400)
        self.calls += 1
        text = await asyncio.to_thread(self.judge.generate, prompt, max_new, temperature, seed, schema)
        return web.json_response({"text": text})
