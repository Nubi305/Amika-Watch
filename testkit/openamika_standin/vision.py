"""Her vision service (OpenAmika vision/vlm_service.py): `GET /api/latest` -> {description, fps, ok}, `GET /api/health`.
No vision model: each new camera frame gets a canned English description that names the frame's number and size,
so a client waiting for the description to change sees it change."""
from __future__ import annotations

from aiohttp import web


class Vision:
    def __init__(self) -> None:
        self.frames = 0
        self.description = ""
        self.app = web.Application()
        self.app.router.add_get("/api/latest", self.latest)
        self.app.router.add_get("/api/health", self.health)

    def frame(self, data: bytes) -> None:
        self.frames += 1
        self.description = (f"I can see a photo (frame {self.frames}, {len(data)} bytes). "
                            "It looks like a tidy desk with a cup of tea and a notebook.")

    async def latest(self, _request: web.Request) -> web.Response:
        return web.json_response({"description": self.description, "fps": 0.0, "ok": True})

    async def health(self, _request: web.Request) -> web.Response:
        return web.json_response({"ok": True, "model_loaded": True, "running": True, "feed_connected": self.frames > 0})
