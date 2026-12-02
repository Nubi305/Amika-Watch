"""POST /hourly/clip: the hourly line in her voice, as a notification-sound file (docs/HOURLY.md, spec 4.4 step 6).

The iPhone composes the line ("It's 3pm. You have 2 that need you: Sarah about dinner.") with AmikaCore's
TimeText, because the iPhone knows the user's 12h/24h setting and time zone. The Bridge only renders it:

- her TTS: `ctx.state["tts"]` when one is plugged in, else `ctx.openamika.synthesize`, an async callable taking the
  text and returning 24 kHz mono PCM16. In live mode that is `LiveOpenAmika.synthesize` (docs/VOICE.md): her voice
  server over the same path Talk uses, resampled to 24 kHz mono there. Mock mode has none. Without one, or when it
  fails, a short two-note tone with `voice: "tone"`. The apps treat a tone as no clip
  (docs/reviews/v15-hourly.md B1): the Watch then reads the line with the system voice, the iPhone uses the
  default notification sound;
- first of all, a line made ahead of time in her own voice (`amika-studio lines`, bridge/fallback_voice.py
  PremadeLines) when the text is exactly one of them, e.g. "It's 3pm." with nothing to report: no TTS runs;
- as a WAV file (RIFF, Linear PCM 16-bit, mono, 24 kHz): a format Apple lists for notification sounds, kept under
  their 30-second limit (MAX_SECONDS) with a short fade-out when her line runs long.

Nothing is stored: the clip exists only in this response. The text is never logged: only the voice used, the
duration and an error kind.
"""
from __future__ import annotations

import asyncio
import base64
import logging
import math
import struct
from typing import Any, Awaitable, Callable, Literal, Optional

from fastapi import FastAPI
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from .audio import SAMPLE_RATE, tone_pcm16
from .features import AppContext
from .logging_setup import log_event
from .sanitize import clean_untrusted

MAX_TEXT = 300  # the spoken summary only: time + count + first names and subjects, never message bodies
MAX_SECONDS = 29.0  # Apple: notification sounds must be under 30 s, else the default sound plays
FADE_SECONDS = 0.15
TTS_TIMEOUT_S = 8.0
CLIP_FORMAT = "wav_pcm16_24k_mono"

Synthesize = Callable[[str], Awaitable[bytes]]


class HourlyClipRequest(BaseModel):
    text: str = Field(min_length=1, max_length=MAX_TEXT)
    # The top of the hour the line is for, ISO 8601 with offset ("2026-12-01T15:00:00-05:00"). Echoed back so the
    # iPhone can match the clip to its notification; the Bridge does not schedule anything.
    hour: str = Field(min_length=1, max_length=40)


class HourlyClipResponse(BaseModel):
    hour: str
    audio_base64: str
    audio_format: Literal["wav_pcm16_24k_mono"] = CLIP_FORMAT
    sample_rate: int = SAMPLE_RATE
    duration_ms: int
    voice: Literal["amika", "tone"]  # "tone": her TTS was not available, the mock chime stands in
    truncated: bool = False
    error: str = ""


def wav_bytes(pcm: bytes, rate: int = SAMPLE_RATE) -> bytes:
    """A canonical 44-byte-header WAV: RIFF/WAVE, fmt (PCM=1, mono, 16-bit), data."""
    if len(pcm) % 2:
        pcm = pcm[:-1]
    header = b"RIFF" + struct.pack("<I", 36 + len(pcm)) + b"WAVE"
    fmt = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16)
    return header + fmt + b"data" + struct.pack("<I", len(pcm)) + pcm


def chime_pcm16() -> bytes:
    """The mock voice: two soft notes (E5 then A5), 0.6 s. Distinct from the default notification sound."""
    return tone_pcm16(659.25, 0.25, volume=0.25) + bytes(int(SAMPLE_RATE * 0.05) * 2) + tone_pcm16(880.0, 0.3, volume=0.25)


def fit_to_limit(pcm: bytes, rate: int = SAMPLE_RATE, limit_s: float = MAX_SECONDS) -> tuple[bytes, bool]:
    """Cuts PCM16 mono to `limit_s` with a linear fade-out over the last FADE_SECONDS. Returns (pcm, truncated)."""
    if len(pcm) % 2:
        pcm = pcm[:-1]
    max_samples = int(rate * limit_s)
    count = len(pcm) // 2
    if count <= max_samples:
        return pcm, False
    samples = list(struct.unpack(f"<{max_samples}h", pcm[: max_samples * 2]))
    fade = max(1, int(rate * FADE_SECONDS))
    for i in range(fade):
        index = max_samples - fade + i
        samples[index] = int(samples[index] * (1 - (i + 1) / fade))
    return struct.pack(f"<{max_samples}h", *samples), True


def find_tts(ctx: AppContext) -> Optional[Synthesize]:
    tts: Any = ctx.state.get("tts")
    if tts is not None:
        return getattr(tts, "synthesize", tts)
    return getattr(ctx.openamika, "synthesize", None)


def register(app: FastAPI, ctx: AppContext) -> None:
    @app.post("/hourly/clip", response_model=HourlyClipResponse, dependencies=ctx.authed)
    async def hourly_clip(body: HourlyClipRequest):
        # Names and subjects in the line come from emails: one line, no control characters, capped.
        text = clean_untrusted(body.text, MAX_TEXT)
        if not text:
            return JSONResponse({"error": "text_required"}, status_code=400)
        synthesize = find_tts(ctx)
        pcm, voice, error = b"", "tone", ""
        premade: Any = ctx.state.get("premade_lines")  # the exact line made ahead of time in her own voice (D-69)
        ready = premade.get(text) if premade is not None else None
        if ready:
            pcm, voice = bytes(ready), "amika"
        elif synthesize is None:
            error = "tts_unavailable"
        else:
            try:
                pcm = bytes(await asyncio.wait_for(synthesize(text), TTS_TIMEOUT_S))
                voice = "amika"
            except asyncio.TimeoutError:
                error = "tts_timeout"
            except Exception:
                error = "tts_failed"
            if voice == "amika" and len(pcm) < 2:
                pcm, voice, error = b"", "tone", "tts_empty"
        if voice == "tone":
            pcm = chime_pcm16()
        pcm, truncated = fit_to_limit(pcm)
        duration_ms = math.floor(len(pcm) / 2 / SAMPLE_RATE * 1000)
        wav = wav_bytes(pcm)
        level = logging.INFO if not error or error == "tts_unavailable" else logging.WARNING
        log_event(ctx.logger, "hourly clip", level, event="hourly_clip", mode=voice, duration_ms=duration_ms,
                  error_kind=error or None)
        return HourlyClipResponse(hour=body.hour, audio_base64=base64.b64encode(wav).decode(), duration_ms=duration_ms,
                                  voice=voice, truncated=truncated, error=error)
