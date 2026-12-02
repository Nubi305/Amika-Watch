"""Her speech gateway (OpenAmika speech/api.py), the parts the Bridge uses:

- `GET /health` -> {status: "ok", app, model, device, ...}
- `POST /api/v1/asr` (multipart: files, keys, lang, use_itn) -> {result: [{key, raw_text, clean_text, text}], meta}
- `GET /api/voice_map` -> {ok, enabled, voice, map, ...} (her voice adapter: which voice speaks, emotion -> tag)
- `WS /ws/camera`: binary JPEG frames, relayed to the vision service (vision.py).
- `POST /api/build_f/wipe`: her memory wipe (brain.py has the contract); only when the gateway was given `wipe`.
"""
from __future__ import annotations

import asyncio
import time
from typing import Callable, Optional, Protocol

from aiohttp import WSMsgType, web


class EarLike(Protocol):
    name: str

    def transcribe(self, wav: bytes) -> str: ...


class Gateway:
    def __init__(self, ear: EarLike, voice_name: str, on_frame: Optional[Callable[[bytes], None]] = None, wipe=None):
        self.ear, self.voice_name, self.on_frame = ear, voice_name, on_frame
        self.app = web.Application(client_max_size=32 * 1024 * 1024)
        self.app.router.add_get("/health", self.health)
        self.app.router.add_post("/api/v1/asr", self.asr)
        self.app.router.add_get("/api/voice_map", self.voice_map)
        self.app.router.add_get("/ws/camera", self.camera)
        if wipe is not None:  # the brain's handler: the same checks, the same answer
            self.app.router.add_post("/api/build_f/wipe", wipe)

    async def health(self, _request: web.Request) -> web.Response:
        return web.json_response({"status": "ok", "app": "openamika-standin", "model": self.ear.name, "device": "cpu",
                                  "cuda_available": False, "gpu_name": ""})

    async def asr(self, request: web.Request) -> web.Response:
        started = time.perf_counter()
        form = await request.post()
        uploads = form.getall("files", [])
        keys = str(form.get("keys") or "").split(",")
        if not uploads:
            return web.json_response({"detail": "no files"}, status=400)
        results = []
        for index, upload in enumerate(uploads):
            data = upload.file.read() if hasattr(upload, "file") else bytes(upload)
            try:
                text = await asyncio.to_thread(self.ear.transcribe, data)
            except Exception as exc:
                return web.json_response({"detail": f"Speech recognition failed: {type(exc).__name__}"}, status=500)
            key = keys[index].strip() if index < len(keys) and keys[index].strip() else f"audio{index}"
            if text:
                results.append({"key": key, "raw_text": f"<|en|><|NEUTRAL|><|Speech|><|withitn|>{text}",
                                "clean_text": text, "text": text})
        elapsed = round(time.perf_counter() - started, 3)
        return web.json_response({"result": results, "meta": {"inference_time": elapsed, "total_time": elapsed}})

    async def voice_map(self, _request: web.Request) -> web.Response:
        # Every emotion speaks with the same voice and tag: the stand-in's voice has no emotion styles.
        return web.json_response({"ok": True, "enabled": True, "voice": self.voice_name, "map": {}, "defaults": {},
                                  "v1_ids": [], "native_character": self.voice_name})

    async def camera(self, request: web.Request) -> web.WebSocketResponse:
        ws = web.WebSocketResponse(max_msg_size=4 * 1024 * 1024)
        await ws.prepare(request)
        async for msg in ws:
            if msg.type == WSMsgType.BINARY and self.on_frame is not None:
                self.on_frame(msg.data)
            elif msg.type in (WSMsgType.ERROR, WSMsgType.CLOSE):
                break
        return ws
