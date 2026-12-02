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

No background task (the scheduler owns timing): `queue()` only submits, on the nightly run. The image is fetched
when the iPhone asks (`GET /journal`, with a 2 s timeout that stops at the first failure so a sleeping ComfyUI
does not hold the list, or the postcard itself). A postcard still "queued" 6 hours after it was submitted becomes
"failed". The PNG is stored in bridge.db with the entry (so the purge and Delete All remove it), its text chunks
stripped (ComfyUI writes the whole workflow and prompt into them), and served only to the authed iPhone.

ComfyUI also keeps its own copy in its output folder (`amika_postcard_*.png`) and the job in its history. Delete All
asks ComfyUI to forget the jobs it made (POST /history, best effort) and deletes `amika_postcard_*` files in
`COMFYUI_OUTPUT_DIR` when that is set; if a file there cannot be deleted, Delete All reports `store_wipe_failed`.
Without `COMFYUI_OUTPUT_DIR` the Bridge cannot reach those files: the log says so (`error_kind:
"output_not_deleted"`) and PRIVACY.md tells the user where they are.
"""
from __future__ import annotations

import json
import logging
import os
import struct
import uuid
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Any, Callable, Mapping, Optional
from urllib.parse import urlsplit

import httpx
from fastapi import FastAPI

from .features import AppContext
from .journal import JournalEntry, workout_word
from .logging_setup import log_event
from .storage import StoreSpec
from .triage_llm import _is_local_host

COMMITTED_WORKFLOW = Path(__file__).resolve().parent / "postcard_workflow.json"
PRIVATE_WORKFLOW = Path(__file__).resolve().parents[2] / "art" / "private" / "postcard_workflow.json"
DEFAULT_CHECKPOINT = "animagine-xl-4.0.safetensors"
MAX_PNG_BYTES = 8 * 1024 * 1024
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"
_TEXT_CHUNKS = {b"tEXt", b"iTXt", b"zTXt", b"eXIf"}
FILE_PREFIX = "amika_postcard"  # SaveImage's filename_prefix in the committed workflow
QUEUED_FOR_AT_MOST = timedelta(hours=6)
LIST_TIMEOUT = 2.0  # GET /journal checks queued postcards with this, and stops at the first failure

SCHEMA = """
CREATE TABLE IF NOT EXISTS journal_postcard_jobs (
    job TEXT PRIMARY KEY,
    day TEXT NOT NULL,
    queued_at TEXT NOT NULL
);
"""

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
        return "COMFYUI_URL is not this Mac or the home network"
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
                 timeout: float = 10.0, output_dir: Optional[Path] = None,
                 sync_transport: httpx.BaseTransport | None = None):
        self.ctx, self.url, self.checkpoint = ctx, url.rstrip("/"), checkpoint
        self.transport, self.private_workflow, self.timeout = transport, private_workflow, timeout
        self.output_dir, self.sync_transport = output_dir, sync_transport

    def workflow(self) -> tuple[dict, str]:
        path = self.private_workflow if self.private_workflow.is_file() else COMMITTED_WORKFLOW
        return json.loads(path.read_text(encoding="utf-8")), ("private" if path == self.private_workflow else "committed")

    def _set(self, day: str, status: str, job: Optional[str] = None, png: Optional[bytes] = None) -> None:
        self.ctx.storage.execute("UPDATE journal_entries SET postcard_status = ?, postcard_job = ?, postcard_png = ? WHERE day = ?",
                                 (status, job, png, day))

    def _client(self, timeout: Optional[float] = None) -> httpx.AsyncClient:
        return httpx.AsyncClient(transport=self.transport, timeout=timeout or self.timeout)

    async def queue(self, entry: JournalEntry, still_current: Callable[[], bool] = lambda: True) -> None:
        """Submits the day's postcard. `still_current()` false after the submit (Delete All ran meanwhile): the job
        is taken back out of ComfyUI and nothing is recorded."""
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
        if isinstance(job, str) and job and not still_current():
            await self._forget_async([job])
            log_event(self.ctx.logger, "postcard", event="postcard", status="wiped")
            return
        if not isinstance(job, str) or not job:
            self._set(entry.date, "failed")
            log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="queue_failed")
            return
        self.ctx.storage.execute("INSERT OR REPLACE INTO journal_postcard_jobs (job, day, queued_at) VALUES (?, ?, ?)",
                                 (job, entry.date, self.ctx.now().isoformat(timespec="seconds")))
        self._set(entry.date, "queued", job=job)
        log_event(self.ctx.logger, "postcard", event="postcard", status="queued", mode=which)

    def _expired(self, job: str) -> bool:
        rows = self.ctx.storage.query("SELECT queued_at FROM journal_postcard_jobs WHERE job = ?", (job,))
        try:
            queued_at = datetime.fromisoformat(rows[0]["queued_at"]) if rows else None
        except ValueError:
            queued_at = None
        return queued_at is None or self.ctx.now() - queued_at > QUEUED_FOR_AT_MOST

    async def _check(self, day: str, client: httpx.AsyncClient) -> str:
        """One check of a queued postcard; returns its status. Raises httpx.HTTPError when ComfyUI is away."""
        rows = self.ctx.storage.query("SELECT postcard_status, postcard_job FROM journal_entries WHERE day = ?", (day,))
        if not rows:
            return "none"
        status, job = rows[0]["postcard_status"], rows[0]["postcard_job"]
        if status != "queued" or not job:
            return status
        if self._expired(job):
            self._set(day, "failed")
            log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="timed_out")
            return "failed"
        try:
            history = await client.get(f"{self.url}/history/{job}")
            record = history.json().get(job) if history.status_code == 200 else None
        except (ValueError, AttributeError):
            record = None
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
        png = strip_text_chunks(view.content) if view.status_code == 200 and len(view.content) <= MAX_PNG_BYTES else None
        if png is None:
            self._set(day, "failed")
            log_event(self.ctx.logger, "postcard", logging.WARNING, event="postcard", status="failed", error_kind="bad_image")
            return "failed"
        self._set(day, "ready", job=None, png=png)
        log_event(self.ctx.logger, "postcard", event="postcard", status="ready", count=len(png))
        return "ready"

    async def refresh(self, day: str) -> str:
        try:
            async with self._client() as client:
                return await self._check(day, client)
        except httpx.HTTPError:
            rows = self.ctx.storage.query("SELECT postcard_status FROM journal_entries WHERE day = ?", (day,))
            return rows[0]["postcard_status"] if rows else "none"  # ComfyUI away: try again next time

    async def refresh_queued(self, timeout: float = LIST_TIMEOUT) -> None:
        """For GET /journal: a short timeout, and the first network failure ends the round."""
        days = [r["day"] for r in self.ctx.storage.query("SELECT day FROM journal_entries WHERE postcard_status = 'queued'")]
        if not days:
            return
        try:
            async with self._client(timeout) as client:
                for day in days:
                    await self._check(day, client)
        except httpx.HTTPError:
            log_event(self.ctx.logger, "postcard", event="postcard", status="away")

    async def image(self, day: str) -> Optional[bytes]:
        if await self.refresh(day) != "ready":
            return None
        rows = self.ctx.storage.query("SELECT postcard_png FROM journal_entries WHERE day = ?", (day,))
        return bytes(rows[0]["postcard_png"]) if rows and rows[0]["postcard_png"] else None

    # ---- Delete All ----

    async def _forget_async(self, jobs: list[str]) -> None:
        try:
            async with self._client(LIST_TIMEOUT) as client:
                await client.post(f"{self.url}/queue", json={"delete": jobs})
                await client.post(f"{self.url}/history", json={"delete": jobs})
        except httpx.HTTPError:
            pass

    def wipe(self, conn) -> int:
        """Delete All (runs after the journal's own wipe): forgets this Bridge's jobs in ComfyUI's history (best
        effort), deletes amika_postcard_* in COMFYUI_OUTPUT_DIR when set (raises if one cannot be deleted, so Delete
        All says so), and logs when the output folder is not known."""
        jobs = [r[0] for r in conn.execute("SELECT job FROM journal_postcard_jobs").fetchall()]
        removed = conn.execute("DELETE FROM journal_postcard_jobs").rowcount
        if jobs:
            try:
                with httpx.Client(transport=self.sync_transport, timeout=LIST_TIMEOUT) as client:
                    client.post(f"{self.url}/history", json={"delete": jobs})
            except httpx.HTTPError:
                log_event(self.ctx.logger, "postcard history not cleared", logging.WARNING, event="postcard",
                          error_kind="history_not_cleared", count=len(jobs))
        if self.output_dir is None:
            if jobs:
                log_event(self.ctx.logger, "postcard files left in ComfyUI's output folder (COMFYUI_OUTPUT_DIR not set)",
                          logging.WARNING, event="postcard", error_kind="output_not_deleted", count=len(jobs))
            return removed
        left = 0
        for path in sorted(self.output_dir.glob(f"{FILE_PREFIX}_*")):
            try:
                path.unlink()
                removed += 1
            except FileNotFoundError:
                pass
            except OSError:
                left += 1
        if left:
            log_event(self.ctx.logger, "postcard files not deleted", logging.WARNING, event="postcard",
                      error_kind="output_not_deleted", count=left)
            raise OSError("postcard files could not be deleted")
        return removed

    @staticmethod
    def count(conn) -> int:
        return conn.execute("SELECT COUNT(*) FROM journal_postcard_jobs").fetchone()[0]

    def register_store(self) -> None:
        self.ctx.storage.register(StoreSpec("postcard", SCHEMA, purge=lambda conn, now: 0, wipe=self.wipe, count=self.count))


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
    output = (env.get("COMFYUI_OUTPUT_DIR") or "").strip()
    postcards = Postcards(ctx, url, checkpoint, output_dir=Path(output).expanduser() if output else None)
    postcards.register_store()
    ctx.state["postcard"] = postcards
