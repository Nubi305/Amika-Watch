"""Our Story postcards (docs/STORY.md): an optional small illustration of the day, made on the user's own GPU.

Off unless `COMFYUI_URL` is set (in .env), and then only when it points at this PC or the home network (the same
rule as Ollama, D-01 / R-001): never a cloud service. When an entry is written, the Bridge queues one image on that
ComfyUI from a workflow JSON:

- `art/private/postcard_workflow.json`, if it exists (git-ignored, decision D-009): the user's own workflow, which
  may use the art pipeline's private reference to show Amika. It never enters the repository.
- otherwise the committed `bridge/postcard_workflow.json`: a plain text-to-image scene with NO person in it
  (people and faces are in its negative prompt), checkpoint `COMFYUI_CHECKPOINT` (default the art pipeline's base
  model, `animagine-xl-4.0.safetensors`).

The prompt is built from fixed words per kind of fact (a walk, ideas, messages...) and the workout type in plain
words; the user's own sentences never go into it. Placeholders in the workflow: "{{PROMPT}}", "{{NEGATIVE}}",
"{{SEED}}" (a number from the date), "{{CHECKPOINT}}".

No background task (the scheduler owns timing): `queue()` only submits. The image is fetched when the iPhone asks
(`GET /journal` or the postcard itself): one /history call per queued entry. The PNG is stored in bridge.db with the
entry (so the purge and Delete All remove it), its text chunks stripped (ComfyUI writes the whole workflow and
prompt into them), and served only to the authed iPhone. ComfyUI keeps its own copy in its output folder; that copy
is the user's, on their PC.
"""
from __future__ import annotations

import json
import logging
import os
import struct
import uuid
from datetime import date
from pathlib import Path
from typing import Any, Mapping, Optional
from urllib.parse import urlsplit

import httpx
from fastapi import FastAPI

from .features import AppContext
from .journal import JournalEntry, workout_word
from .logging_setup import log_event
from .triage_llm import _is_local_host

COMMITTED_WORKFLOW = Path(__file__).resolve().parent / "postcard_workflow.json"
PRIVATE_WORKFLOW = Path(__file__).resolve().parents[2] / "art" / "private" / "postcard_workflow.json"
DEFAULT_CHECKPOINT = "animagine-xl-4.0.safetensors"
MAX_PNG_BYTES = 8 * 1024 * 1024
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
_TEXT_CHUNKS = {b"tEXt", b"iTXt", b"zTXt", b"eXIf"}

BASE_PROMPT = "small illustrated postcard, soft watercolor, warm evening light, cozy, anime background art"
NEGATIVE = "person, people, human, face, portrait, girl, boy, man, woman, text, letters, watermark, signature"
SCENE_WORDS = {
    "talk_count": "two cups of tea on a table",
    "idea_count": "an open notebook with a pencil",
    "look_count": "a window with a view",
    "digest": "a small stack of envelopes",
}


def comfyui_problem(url: str) -> Optional[str]:
    parts = urlsplit(url or "")
    host = (parts.hostname or "").lower()
    if parts.scheme not in ("http", "https") or not host:
        return "COMFYUI_URL is not an http:// address"
    if not _is_local_host(host):
        return "COMFYUI_URL is not this PC or the home network"
    return None


def postcard_prompt(entry: JournalEntry) -> str:
    words = [SCENE_WORDS[f.kind] for f in entry.facts if f.kind in SCENE_WORDS]
    for f in entry.facts:
        if f.kind == "workout":
            kinds = f.text.removeprefix("Workouts:").rstrip(".").split(",")
            words += [f"{workout_word(k).lower()} shoes by the door" for k in kinds if workout_word(k)]
    if not words:
        words = ["a quiet room with a lamp"]
    return ", ".join([BASE_PROMPT, *dict.fromkeys(words)])


def fill(node: Any, values: Mapping[str, Any]) -> Any:
    if isinstance(node, dict):
        return {k: fill(v, values) for k, v in node.items()}
    if isinstance(node, list):
        return [fill(v, values) for v in node]
    if isinstance(node, str) and node in values:
        return values[node]
    return node


def strip_text_chunks(png: bytes) -> Optional[bytes]:
    """The PNG without text/EXIF chunks, or None when it is not a well-formed PNG."""
    if not png.startswith(PNG_SIGNATURE):
        return None
    out, pos = [PNG_SIGNATURE], len(PNG_SIGNATURE)
    while pos + 8 <= len(png):
        length, kind = struct.unpack(">I4s", png[pos:pos + 8])
        end = pos + 12 + length
        if end > len(png):
            return None
        if kind not in _TEXT_CHUNKS:
            out.append(png[pos:end])
        pos = end
        if kind == b"IEND":
            return b"".join(out)
    return None


class Postcards:
    def __init__(self, ctx: AppContext, url: str, checkpoint: str = DEFAULT_CHECKPOINT,
                 transport: httpx.AsyncBaseTransport | None = None, private_workflow: Path = PRIVATE_WORKFLOW,
                 timeout: float = 10.0):
        self.ctx, self.url, self.checkpoint = ctx, url.rstrip("/"), checkpoint
        self.transport, self.private_workflow, self.timeout = transport, private_workflow, timeout

    def workflow(self) -> tuple[dict, str]:
        path = self.private_workflow if self.private_workflow.is_file() else COMMITTED_WORKFLOW
        return json.loads(path.read_text(encoding="utf-8")), ("private" if path == self.private_workflow else "committed")

    def _set(self, day: str, status: str, job: Optional[str] = None, png: Optional[bytes] = None) -> None:
        self.ctx.storage.execute("UPDATE journal_entries SET postcard_status = ?, postcard_job = ?, postcard_png = ? WHERE day = ?",
                                 (status, job, png, day))

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(transport=self.transport, timeout=self.timeout)

    async def queue(self, entry: JournalEntry) -> None:
        try:
            graph, which = self.workflow()
            seed = int(date.fromisoformat(entry.date).strftime("%Y%m%d"))
            graph = fill(graph, {"{{PROMPT}}": postcard_prompt(entry), "{{NEGATIVE}}": NEGATIVE, "{{SEED}}": seed,
                                 "{{CHECKPOINT}}": self.checkpoint})
            async with self._client() as client:
                response = await client.post(f"{self.url}/prompt", json={"prompt": graph, "client_id": str(uuid.uuid4())})
            job = response.json().get("prompt_id") if response.status_code == 200 else None
        except (httpx.HTTPError, ValueError, OSError, AttributeError):
            job, which = None, "none"
        if not isinstance(job, str) or not job:
            self._set(entry.date, "failed")
            log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="queue_failed")
            return
        self._set(entry.date, "queued", job=job)
        log_event(self.ctx.logger, "postcard", event="postcard", status="queued", mode=which)

    async def refresh(self, day: str) -> str:
        """One check of a queued postcard; returns its status."""
        rows = self.ctx.storage.query("SELECT postcard_status, postcard_job FROM journal_entries WHERE day = ?", (day,))
        if not rows:
            return "none"
        status, job = rows[0]["postcard_status"], rows[0]["postcard_job"]
        if status != "queued" or not job:
            return status
        try:
            async with self._client() as client:
                history = await client.get(f"{self.url}/history/{job}")
                record = history.json().get(job) if history.status_code == 200 else None
                if not record:
                    return "queued"  # not finished yet
                image = None
                for output in (record.get("outputs") or {}).values():
                    images = output.get("images") or []
                    if images:
                        image = images[0]
                        break
                if image is None:
                    self._set(day, "failed")
                    log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="no_image")
                    return "failed"
                view = await client.get(f"{self.url}/view", params={"filename": str(image.get("filename", "")),
                                                                    "subfolder": str(image.get("subfolder", "")),
                                                                    "type": str(image.get("type", "output"))})
        except (httpx.HTTPError, ValueError, AttributeError):
            return "queued"  # ComfyUI away: try again next time
        png = strip_text_chunks(view.content) if view.status_code == 200 and len(view.content) <= MAX_PNG_BYTES else None
        if png is None:
            self._set(day, "failed")
            log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="bad_image")
            return "failed"
        self._set(day, "ready", job=None, png=png)
        log_event(self.ctx.logger, "postcard", event="postcard", status="ready", count=len(png))
        return "ready"

    async def refresh_queued(self) -> None:
        for row in self.ctx.storage.query("SELECT day FROM journal_entries WHERE postcard_status = 'queued'"):
            await self.refresh(row["day"])

    async def image(self, day: str) -> Optional[bytes]:
        if await self.refresh(day) != "ready":
            return None
        rows = self.ctx.storage.query("SELECT postcard_png FROM journal_entries WHERE day = ?", (day,))
        return bytes(rows[0]["postcard_png"]) if rows and rows[0]["postcard_png"] else None


def register(app: FastAPI, ctx: AppContext, env: Mapping[str, str] | None = None) -> None:
    """Must come after bridge.journal in FEATURES. Off without COMFYUI_URL."""
    env = os.environ if env is None else env
    url = (env.get("COMFYUI_URL") or "").strip()
    if not url:
        return
    problem = comfyui_problem(url)
    if problem:
        # Never a cloud service: the postcard stays off, and the log says why (no URL in it).
        log_event(ctx.logger, f"postcards off: {problem}", logging.WARNING, event="postcard", error_kind="not_local")
        return
    checkpoint = (env.get("COMFYUI_CHECKPOINT") or DEFAULT_CHECKPOINT).strip()
    ctx.state["postcard"] = Postcards(ctx, url, checkpoint)
