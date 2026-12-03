"""Presence: her acknowledgment clips ("Mm.", "Okay.", a breath) while a reply is on its way (docs/briefs/presence.md).

On an Intel Mac her first words take about 8 s. Within half a second of his message the device that will speak her
reply plays one short clip in her voice, chosen on the device by AmikaCore `Presence` (never an answer, never on a
crisis, never in quiet hours...). The clips are made ahead of time and kept on the devices; the Bridge only lists and
serves them:

- GET /presence/clips (authed): {"schema": "amika-presence/1", "clips": [{id, text, sha256, bytes, duration_ms,
  voice, source}]}. `voice` says which voice made it: "own" (a recorded file, or a line `amika-studio lines` made in
  her own voice) or "stock" (a TTS the Bridge cannot vouch for). The iPhone downloads what changed, checks each hash
  and hands the Watch its copies.
- GET /presence/clip/{id} (authed): the WAV (RIFF, PCM16, mono, 24 kHz).

Where each clip comes from, first that works (the approved design):
1. PRESENCE_DIR (default ~/AmikaStudio/presence) `<id>.wav`: recorded or made by hand. The breath exists only this
   way: there is no synthetic breath.
2. A line made ahead of time in her own voice, `ctx.state["premade_lines"].get(text)` (bridge/fallback_voice.py),
   for the exact texts "Mm.", "Hmm.", "Okay.", "Let me think.", "Let me see." (a Look's).
3. Her TTS (`ctx.state["tts"]`, else `ctx.openamika.synthesize`), as the hourly clip does (bridge/hourly_voice.py
   render_line): "own" only when it vouches for her voice, else "stock". With her CPU voice set up (bridge/own_voice.py)
   a stock clip is made hers in the background and replaced in the listing once it is ready.
A clip longer than MAX_SECONDS is not an acknowledgment and is left out. Rendered clips are kept in memory only
(a RAM store, so Delete All forgets them); nothing is written to disk. Text is never logged (it is fixed anyway).
"""
from __future__ import annotations

import asyncio
import hashlib
import logging
import math
import os
from pathlib import Path
from typing import Any, Mapping, Optional

from fastapi import FastAPI
from fastapi.responses import JSONResponse, Response

from .audio import SAMPLE_RATE, wav_to_pcm16_24k_mono
from .features import AppContext
from .hourly_voice import render_line, wav_bytes
from .logging_setup import log_event
from .storage import StoreSpec

SCHEMA = "amika-presence/1"
# (id, text). The breath has no text: only a recorded file can be it.
CLIPS: tuple[tuple[str, Optional[str]], ...] = (
    ("mm", "Mm."), ("hmm", "Hmm."), ("okay", "Okay."), ("think", "Let me think."),
    ("see", "Let me see."),  # a Look's only (AmikaCore LookPresence, docs/LOOK.md)
    ("breath", None))
CLIP_IDS = frozenset(cid for cid, _ in CLIPS)
MAX_SECONDS = 3.0  # longer than this is a sentence, not an acknowledgment
MAX_FILE_BYTES = 2_000_000
TTS_TIMEOUT_S = 8.0
CACHE_KEY = "presence_cache"


def default_dir() -> Path:
    return Path.home() / "AmikaStudio" / "presence"


def presence_dir(env: Mapping[str, str] | None = None) -> Optional[Path]:
    env = os.environ if env is None else env
    raw = (env.get("PRESENCE_DIR") or "").strip()
    if raw.lower() == "off":
        return None
    return Path(raw).expanduser() if raw else default_dir()


def _file_signature(path: Path) -> Optional[str]:
    try:
        st = path.stat()
    except OSError:
        return None
    return f"file:{st.st_mtime_ns}:{st.st_size}"


def _read_file(path: Path) -> Optional[bytes]:
    """The file as 24 kHz mono PCM16, or None when it is missing, too big or not a WAV."""
    try:
        if path.stat().st_size > MAX_FILE_BYTES:
            return None
        data = path.read_bytes()
        pcm = wav_to_pcm16_24k_mono(data)
    except Exception:  # unreadable, not a WAV, numpy/scipy refusing it: no clip from this file
        return None
    return pcm if len(pcm) >= 2 else None


class PresenceClips:
    """Renders and keeps the clips in memory. `listing()` renders what is missing; `wav(id)` serves one."""

    def __init__(self, ctx: AppContext, folder: Optional[Path]) -> None:
        self.ctx = ctx
        self.folder = folder
        self._lock = asyncio.Lock()

    @property
    def cache(self) -> dict[str, dict[str, Any]]:
        return self.ctx.state.setdefault(CACHE_KEY, {})

    async def _render(self, cid: str, text: Optional[str]) -> Optional[dict[str, Any]]:
        # 1. A file in PRESENCE_DIR.
        if self.folder is not None:
            path = self.folder / f"{cid}.wav"
            sig = _file_signature(path)
            if sig is not None:
                kept = self.cache.get(cid)
                if kept and kept["signature"] == sig:
                    return kept
                pcm = _read_file(path)
                if pcm is not None:
                    return self._keep(cid, text, pcm, voice="own", source="file", signature=sig)
        if text is None:
            return None  # the breath: no file, no breath (no synthetic one)
        own: Any = self.ctx.state.get("own_lines")  # her CPU voice, rendering in the background (bridge/own_voice.py)
        kept = self.cache.get(cid)
        if kept and kept["source"] != "file":
            if kept["voice"] == "own" or own is None:
                return kept  # made once from a line or TTS: kept until Delete All or a restart
            ready = own.get(text)  # a stock clip is replaced as soon as hers is made
            if ready:
                return self._keep(cid, text, bytes(ready), voice="own", source="own_lines", signature="own_lines")
            own.start(text)
            return kept
        # 2. A line made ahead of time in her own voice.
        premade: Any = self.ctx.state.get("premade_lines")
        ready = premade.get(text) if premade is not None else None
        if ready:
            return self._keep(cid, text, bytes(ready), voice="own", source="premade", signature="premade")
        # 3. Her TTS: "own" only when it vouches for her voice (bridge/hourly_voice.py render_line, which also asks her
        # CPU voice, ahead of the TTS when it already made the line, and in the background when the TTS is stock).
        pcm, voice, error, _pending = await render_line(self.ctx, text, TTS_TIMEOUT_S)
        if voice == "tone" or len(pcm) < 2:
            if error and error != "tts_unavailable":  # timeout or a failed voice: this clip is simply not offered
                log_event(self.ctx.logger, "presence clip", logging.WARNING, event="presence_clip", mode="tts",
                          error_kind=error)
            return None
        return self._keep(cid, text, pcm, voice="own" if voice == "amika" else "stock", source="tts", signature="tts")

    def _keep(self, cid: str, text: Optional[str], pcm: bytes, voice: str, source: str, signature: str
              ) -> Optional[dict[str, Any]]:
        if len(pcm) % 2:
            pcm = pcm[:-1]
        seconds = len(pcm) / 2 / SAMPLE_RATE
        if seconds > MAX_SECONDS:
            self.cache.pop(cid, None)
            log_event(self.ctx.logger, "presence clip too long", logging.WARNING, event="presence_clip", mode=source,
                      error_kind="too_long", duration_ms=math.floor(seconds * 1000))
            return None
        wav = wav_bytes(pcm)
        entry = {"id": cid, "text": text or "", "wav": wav, "sha256": hashlib.sha256(wav).hexdigest(),
                 "bytes": len(wav), "duration_ms": math.floor(seconds * 1000), "voice": voice, "source": source,
                 "signature": signature}
        self.cache[cid] = entry
        return entry

    async def listing(self) -> list[dict[str, Any]]:
        async with self._lock:  # one render at a time (Genie's player is a single global)
            out = []
            for cid, text in CLIPS:
                entry = await self._render(cid, text)
                if entry is None:
                    self.cache.pop(cid, None)
                    continue
                out.append({k: entry[k] for k in ("id", "text", "sha256", "bytes", "duration_ms", "voice", "source")})
            return out

    async def wav(self, cid: str) -> Optional[bytes]:
        if cid not in CLIP_IDS:
            return None
        async with self._lock:
            entry = await self._render(cid, dict(CLIPS)[cid])
        return entry["wav"] if entry else None


def register(app: FastAPI, ctx: AppContext) -> None:
    clips = PresenceClips(ctx, ctx.state.get("presence_dir", presence_dir()))
    ctx.state["presence"] = clips

    def forget(_conn) -> int:
        return len(ctx.state.pop(CACHE_KEY, None) or {})

    # RAM only; registered so Delete All forgets the rendered clips (the devices delete theirs in their Delete All).
    ctx.storage.register(StoreSpec("presence_clips", "", purge=lambda conn, now: 0, wipe=forget,
                                   count=lambda conn: len(ctx.state.get(CACHE_KEY) or {})))

    @app.get("/presence/clips", dependencies=ctx.authed)
    async def presence_list():
        listed = await clips.listing()
        log_event(ctx.logger, "presence clips", event="presence_clips", count=len(listed))
        return {"schema": SCHEMA, "clips": listed}

    @app.get("/presence/clip/{clip_id}", dependencies=ctx.authed)
    async def presence_clip(clip_id: str):
        wav = await clips.wav(clip_id)
        if wav is None:
            return JSONResponse({"error": "no_clip"}, status_code=404)
        return Response(content=wav, media_type="audio/wav")
