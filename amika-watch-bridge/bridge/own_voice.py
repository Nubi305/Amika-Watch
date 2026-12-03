"""Lines made ahead of time in her own voice, rendered in the background (D-69, docs/briefs/own-voice.md).

On an Intel Mac (B-lite) her voice server on :8002 is amika-brain's Kokoro: a stock voice. Her own voice there is Genie
on the CPU (bridge/fallback_voice.py FallbackVoice), measured 1.5 to 3.8 times slower than the speech it makes (D-69),
so it cannot answer inside the iPhone's 10 s request. But the hourly line is asked for about 15 minutes before its
hour, and the spare time-only lines hours before theirs: there is time for her, just not inside one request.

`OwnLines` renders a line in her own voice as a background task the first time it is asked for, and keeps the result
in memory until it has been fetched or OWN_TTL_S has passed; the caller gives Kokoro's clip now, labelled "stock", with
`own_voice_pending`, and the device asks again and gets hers (bridge/hourly_voice.py, bridge/presence.py).

Rules it keeps:
- one line at a time (the worker is one process; FallbackVoice serialises), at most OWN_MAX_LINES waiting or kept;
- never starts a line while he talks to her (`<voice>/talk.busy`, bridge/fallback_voice.py TalkMarker): the CPU is
  his reply's; it waits up to TALK_WAIT_S for a quiet moment, else the line is dropped (asked again, it starts again);
- RAM only, never on disk; Delete All forgets them (a StoreSpec, as presence's clips); the text is never logged, only
  lengths and times, which GET /voice/fallback reports (`own_lines`) and the Lab reads.
"""
from __future__ import annotations

import asyncio
import hashlib
import logging
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Optional

from .audio import SAMPLE_RATE
from .logging_setup import log_event

OWN_TTL_S = 3 * 3600.0  # a spare time line is asked for up to 12 h ahead, but re-asked every pass: 3 h is plenty
OWN_MAX_LINES = 48
TALK_WAIT_S = 600.0
TALK_POLL_S = 0.5
OWN_RENDER_TIMEOUT_S = 240.0  # a whole line on a slow CPU, with the worker's first load (36-81 s measured)
# Before a line has been measured here: D-69's worst real-time factor on the Intel runner, and its load time.
DEFAULT_RTF = 3.8
CHARS_PER_SECOND = 14.0  # English speech, about: to guess a line's length before it is spoken


def key(text: str) -> str:
    return hashlib.sha256(" ".join(str(text).split()).encode("utf-8")).hexdigest()


@dataclass
class _Line:
    chars: int
    task: Optional[asyncio.Task] = None
    pcm: Optional[bytes] = None
    failed: bool = False
    asked_at: float = field(default_factory=time.monotonic)
    done_at: Optional[float] = None


class OwnLines:
    def __init__(self, voice: Any, logger: logging.Logger, talk_marker: Optional[Path] = None,
                 ttl_s: float = OWN_TTL_S, max_lines: int = OWN_MAX_LINES, talk_wait_s: float = TALK_WAIT_S,
                 render_timeout_s: float = OWN_RENDER_TIMEOUT_S) -> None:
        self.voice = voice  # .synthesize(text) -> 24 kHz mono PCM16, her own voice
        self.logger = logger
        self.talk_marker = talk_marker
        self.ttl_s, self.max_lines = ttl_s, max_lines
        self.talk_wait_s, self.render_timeout_s = talk_wait_s, render_timeout_s
        self.lines: dict[str, _Line] = {}
        self.renders = self.failures = self.served = 0
        self.timings: list[tuple[int, int]] = []  # (audio ms, render ms) of the last renders, newest last

    # -- what callers use

    def get(self, text: str) -> Optional[bytes]:
        """Her clip for exactly this line, if it is ready."""
        self._expire()
        line = self.lines.get(key(text))
        if line is None or line.pcm is None:
            return None
        self.served += 1
        return line.pcm

    def start(self, text: str) -> Optional[asyncio.Task]:
        """Starts her render of this line (once; again after a failure). None when full of other lines."""
        self._expire()
        k = key(text)
        line = self.lines.get(k)
        if line is not None and (line.pcm is not None or (line.task is not None and not line.task.done())):
            return line.task
        if line is None and len(self.lines) >= self.max_lines:
            return None
        line = _Line(chars=len(" ".join(str(text).split())))
        self.lines[k] = line
        line.task = asyncio.ensure_future(self._render(k, text, line))
        return line.task

    async def wait(self, text: str, timeout_s: float) -> Optional[bytes]:
        """Starts the line if needed and waits up to `timeout_s` for it; the render goes on after a timeout."""
        ready = self.get(text)
        if ready is not None:
            return ready
        task = self.start(text)
        if task is None or timeout_s <= 0:
            return None
        try:
            await asyncio.wait_for(asyncio.shield(task), timeout_s)
        except (asyncio.TimeoutError, Exception):
            return None
        return self.get(text)

    def pending(self, text: str) -> bool:
        line = self.lines.get(key(text))
        return line is not None and line.pcm is None and line.task is not None and not line.task.done()

    def eta_s(self, text: str) -> int:
        """About when to ask again: the line's spoken length times the real-time factor measured here (D-69's worst
        until one is), plus what is queued before it. At least 5 s."""
        rtf = self.rtf_mean() or DEFAULT_RTF
        queued = sum(l.chars for l in self.lines.values() if l.pcm is None and l.task is not None and not l.task.done())
        chars = max(queued, len(text))
        return max(5, int(round(chars / CHARS_PER_SECOND * rtf + 2)))

    def rtf_mean(self) -> Optional[float]:
        pairs = [(a, r) for a, r in self.timings if a > 0]
        if not pairs:
            return None
        return round(sum(r for _, r in pairs) / sum(a for a, _ in pairs), 2)

    def forget(self) -> int:
        """Delete All: every line, and every render under way."""
        n = len(self.lines)
        for line in self.lines.values():
            if line.task is not None and not line.task.done():
                line.task.cancel()
        self.lines.clear()
        return n

    def purge(self) -> int:
        before = len(self.lines)
        self._expire()
        return before - len(self.lines)

    def status(self) -> dict:
        ready = sum(1 for l in self.lines.values() if l.pcm is not None)
        rendering = sum(1 for l in self.lines.values() if l.pcm is None and l.task is not None and not l.task.done())
        last = self.timings[-1] if self.timings else None
        return {"ready": ready, "rendering": rendering, "renders": self.renders, "failures": self.failures,
                "served": self.served, "rtf_mean": self.rtf_mean(),
                "last_audio_ms": last[0] if last else None, "last_render_ms": last[1] if last else None}

    # -- inside

    def _expire(self) -> None:
        now = time.monotonic()
        for k, line in list(self.lines.items()):
            if line.task is not None and not line.task.done():
                continue
            if line.failed or now - (line.done_at or line.asked_at) > self.ttl_s:
                del self.lines[k]

    def _talking(self) -> bool:
        return self.talk_marker is not None and self.talk_marker.exists()

    async def _render(self, k: str, text: str, line: _Line) -> None:
        waited = 0.0
        while self._talking():  # his reply comes first
            if waited >= self.talk_wait_s:
                line.failed, line.done_at = True, time.monotonic()
                log_event(self.logger, "own voice line", logging.INFO, event="own_voice", error_kind="talk_busy")
                return
            await asyncio.sleep(TALK_POLL_S)
            waited += TALK_POLL_S
        began = time.perf_counter()
        try:
            pcm = bytes(await asyncio.wait_for(self.voice.synthesize(text), self.render_timeout_s))
            if len(pcm) < 2:
                raise ValueError("empty")
        except asyncio.CancelledError:
            raise
        except Exception as exc:  # her voice failed: the stock clip stays what was given
            self.failures += 1
            line.failed, line.done_at = True, time.monotonic()
            log_event(self.logger, "own voice line", logging.WARNING, event="own_voice", error_kind=type(exc).__name__)
            return
        render_ms = int((time.perf_counter() - began) * 1000)
        audio_ms = int(len(pcm) / 2 / SAMPLE_RATE * 1000)
        line.pcm, line.done_at = pcm, time.monotonic()
        self.renders += 1
        self.timings = (self.timings + [(audio_ms, render_ms)])[-20:]
        log_event(self.logger, "own voice line", event="own_voice", mode="genie", duration_ms=audio_ms,
                  tts_ms=render_ms)
