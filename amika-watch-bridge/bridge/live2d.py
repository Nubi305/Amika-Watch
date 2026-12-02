"""Live2D switch (D-28): the iPhone can show OpenAmika's own Live2D model instead of our Amika. Off by default.

Nothing Live2D is bundled in the app or this repository. Everything comes from the user's own OpenAmika install on
this PC, read through its speech gateway (OPENAMIKA_BASE_URL), only for an authed client:

GET /live2d/models                     -> {openamika: "up"|"down"|"mock", models: [{id, name, model3_path,
                                           mouth_open_param, mouth_form_param}]}
GET /live2d/files/{model_id}/{path}    -> one file of that model (model3.json, .moc3, textures, motions...)
GET /live2d/runtime/{name}             -> one of OpenAmika's own vendor scripts: Live2D Cubism Core for Web,
                                          pixi-live2d-display (MIT) and PixiJS (MIT)

Why this shape (licenses as OpenAmika's THIRD_PARTY_NOTICES.md states them; Live2D's own pages were not reachable
from the build container on 2026-12-02, see docs/ALIVE.md):
- Her model (MekaHime_Amika) is personal use, no redistribution (OpenAmika THIRD_PARTY_NOTICES.md). It never leaves
  the user's own devices: the PC serves it to the user's own iPhone, which keeps it in memory only (a non-persistent web
  view store) and never writes it to disk or to git. Every response here is `Cache-Control: no-store`.
- Live2D Cubism Core for Web is under the Live2D Proprietary Software License; the file is its "Redistributable
  Code". We do not redistribute it at all: the iPhone loads the copy the user's OpenAmika already has. Whether
  Live2D's SDK release license applies is about publishing an app; this app is sideloaded for personal use (spec 1.1).
- Only agent-safe fields go out: no stage config, banks or paths beyond the model's own folder.

Paths are checked before anything is fetched: one model id segment, no "..", no absolute path, no backslash, and
only Live2D runtime file types. Agent ("helper") models are not listed: the switch shows Amika only.
"""
from __future__ import annotations

import json
import logging
import re
from typing import Any, Awaitable, Callable
from urllib.parse import quote

import httpx
from fastapi import FastAPI
from fastapi.responses import JSONResponse, Response

from .logging_setup import log_event
from .sanitize import clean_untrusted

RUNTIME_FILES = ("live2dcubismcore.min.js", "cubism4.min.js", "pixi-legacy.min.js")
ALLOWED_SUFFIXES = (".model3.json", ".moc3", ".physics3.json", ".pose3.json", ".cdi3.json", ".userdata3.json",
                    ".motion3.json", ".exp3.json", ".png", ".jpg", ".jpeg", ".webp")
MAX_FILE_BYTES = 64 * 1024 * 1024
FETCH_TIMEOUT_S = 10.0
_MODEL_ID = re.compile(r"^[A-Za-z0-9][A-Za-z0-9 _.\-]{0,63}$")
_SEGMENT = re.compile(r"^[A-Za-z0-9 _.\-()\[\]@+]{1,128}$")

CONTENT_TYPES = {".json": "application/json", ".moc3": "application/octet-stream", ".png": "image/png",
                 ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp", ".js": "text/javascript"}

# (status, body bytes). Raises on a connection failure.
Fetcher = Callable[[str], Awaitable[tuple[int, bytes]]]

NO_STORE = {"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"}


def http_fetcher(base_url: str) -> Fetcher:
    async def fetch(path: str) -> tuple[int, bytes]:
        async with httpx.AsyncClient(timeout=FETCH_TIMEOUT_S, follow_redirects=False) as client:
            async with client.stream("GET", base_url + path) as response:
                body = bytearray()
                async for chunk in response.aiter_bytes():
                    body.extend(chunk)
                    if len(body) > MAX_FILE_BYTES:
                        return 413, b""
                return response.status_code, bytes(body)

    return fetch


def safe_model_id(model_id: str) -> bool:
    return bool(_MODEL_ID.match(model_id)) and ".." not in model_id


def safe_file_path(path: str) -> bool:
    if not path or path.startswith("/") or "\\" in path or len(path) > 512:
        return False
    parts = path.split("/")
    if any(p in ("", ".", "..") or not _SEGMENT.match(p) for p in parts):
        return False
    return path.lower().endswith(ALLOWED_SUFFIXES)


def content_type(path: str) -> str:
    lower = path.lower()
    for suffix, kind in CONTENT_TYPES.items():
        if lower.endswith(suffix):
            return kind
    return "application/octet-stream"


def public_models(payload: Any) -> list[dict[str, str]]:
    """OpenAmika's /api/avatar/models reduced to what the iPhone needs, with paths rewritten to this Bridge."""
    models = payload.get("models") if isinstance(payload, dict) else None
    out: list[dict[str, str]] = []
    for m in models if isinstance(models, list) else []:
        if not isinstance(m, dict) or m.get("role") == "agent":
            continue
        model_id = m.get("id")
        url = m.get("model3_url")
        if not isinstance(model_id, str) or not isinstance(url, str) or not safe_model_id(model_id):
            continue
        prefix = f"/avatar_models/{model_id}/"
        prefix_quoted = f"/avatar_models/{quote(model_id, safe='')}/"
        rel = url[len(prefix):] if url.startswith(prefix) else url[len(prefix_quoted):] if url.startswith(prefix_quoted) else None
        if rel is None or not safe_file_path(rel) or not rel.lower().endswith(".model3.json"):
            continue
        out.append({
            "id": model_id,
            "name": clean_untrusted(str(m.get("name") or model_id), 60),
            "model3_path": f"/live2d/files/{quote(model_id, safe='')}/{quote(rel)}",
            "mouth_open_param": clean_untrusted(str(m.get("mouth_open_param") or "ParamMouthOpenY"), 60),
            "mouth_form_param": clean_untrusted(str(m.get("mouth_form_param") or "ParamMouthForm"), 60),
        })
    return out


def register(app: FastAPI, ctx) -> None:
    fetcher: Fetcher | None = ctx.state.get("live2d_fetcher")
    if fetcher is None and ctx.settings.openamika_mode != "mock":
        fetcher = http_fetcher(ctx.settings.openamika_base_url)

    def error(status: int, kind: str) -> JSONResponse:
        log_event(ctx.logger, "live2d", logging.WARNING, event="live2d", status=status, error_kind=kind)
        return JSONResponse({"error": kind}, status_code=status, headers=NO_STORE)

    async def proxied(path: str, kind: str) -> Response:
        if fetcher is None:
            return error(404, "live2d_mock")
        try:
            status, body = await fetcher(path)
        except Exception:
            return error(502, "openamika_down")
        if status == 404:
            return error(404, "not_found")
        if status == 413 or len(body) > MAX_FILE_BYTES:
            return error(413, "too_large")
        if status != 200:
            return error(502, "openamika_refused")
        return Response(content=body, media_type=kind, headers=NO_STORE)

    @app.get("/live2d/models", dependencies=ctx.authed)
    async def live2d_models():
        if fetcher is None:
            return JSONResponse({"openamika": "mock", "models": []}, headers=NO_STORE)
        try:
            status, body = await fetcher("/api/avatar/models")
            models = public_models(json.loads(body)) if status == 200 else None
        except Exception:
            models = None
        state = "up" if models is not None else "down"
        log_event(ctx.logger, "live2d models", event="live2d_models", openamika=state, count=len(models or []))
        return JSONResponse({"openamika": state, "models": models or []}, headers=NO_STORE)

    @app.get("/live2d/files/{model_id}/{file_path:path}", dependencies=ctx.authed)
    async def live2d_file(model_id: str, file_path: str):
        if not safe_model_id(model_id) or not safe_file_path(file_path):
            return error(400, "bad_path")
        upstream = f"/avatar_models/{quote(model_id, safe='')}/{quote(file_path)}"
        return await proxied(upstream, content_type(file_path))

    @app.get("/live2d/runtime/{name}", dependencies=ctx.authed)
    async def live2d_runtime(name: str):
        if name not in RUNTIME_FILES:
            return error(404, "not_found")
        return await proxied(f"/ui/vendor/{name}", "text/javascript")
