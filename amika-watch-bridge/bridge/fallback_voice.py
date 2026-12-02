"""Her own voice on the CPU when her voice server is down (D-32, docs/STUDIO.md).

`amika-studio voice` converts her GPT-SoVITS model to ONNX with Genie-TTS and writes `voice.json` into
FALLBACK_VOICE_DIR (default ~/AmikaStudio/voice). When that file exists, this feature:

- puts a `FallbackVoice` in `ctx.state["fallback_voice"]` and on the live OpenAmika client (`fallback_voice`), which
  uses it for a turn's sentences when her voice server cannot be reached or fails (bridge/openamika_live.py `_speak`);
- fills `ctx.state["tts"]` for the hourly clip (bridge/hourly_voice.py) when nothing else has: her voice server first
  (the live client's own sentence path), this voice when that fails;
- serves `GET /voice/fallback` (authed): whether it is set up and its last measured numbers (no text, no audio).

Genie runs in its own process and venv (`python -m studio.genie_worker serve`, FALLBACK_VOICE_PYTHON), started on first
use and kept warm: the Bridge never imports onnxruntime or torch, and a crash there costs one sentence, not the
Bridge. Requests go one at a time (Genie's player is a single global). Text is never logged.
"""
from __future__ import annotations

import asyncio
import base64
import json
import logging
import os
import sys
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Mapping, Optional

from fastapi import FastAPI

from .audio import wav_to_pcm16_24k_mono
from .features import AppContext, add_lifespan
from .logging_setup import log_event

BRIDGE_DIR = Path(__file__).resolve().parent.parent
SAY_TIMEOUT_S = 20.0
START_TIMEOUT_S = 120.0  # loading the ONNX model and her reference clip
MAX_TEXT = 400


def default_dir() -> Path:
    return Path.home() / "AmikaStudio" / "voice"


VOICE_VENV_PYTHONS = ("studio/.venv-voice/Scripts/python.exe", "studio/.venv-voice/bin/python")  # = studio/common.py


def default_python() -> str:
    """The studio's voice venv if the installer made one, else this Python (which then needs genie-tts)."""
    for rel in VOICE_VENV_PYTHONS:
        p = BRIDGE_DIR / rel
        if p.is_file():
            return str(p)
    return sys.executable


class FallbackVoiceError(Exception):
    pass


class FallbackVoice:
    def __init__(self, folder: Path, cmd: list[str], logger: logging.Logger,
                 say_timeout_s: float = SAY_TIMEOUT_S, start_timeout_s: float = START_TIMEOUT_S) -> None:
        self.folder = Path(folder)
        self.voice_json = self.folder / "voice.json"
        self.cmd = cmd
        self.logger = logger
        self.say_timeout_s = say_timeout_s
        self.start_timeout_s = start_timeout_s
        self.proc: Optional[asyncio.subprocess.Process] = None
        self._lock: Optional[asyncio.Lock] = None
        self._loop: Optional[asyncio.AbstractEventLoop] = None
        self._n = 0
        self._starting: Optional[asyncio.Future] = None
        self.starts = 0
        self.uses = 0
        self.failures = 0
        info = json.loads(self.voice_json.read_text(encoding="utf-8"))
        self.language = str(info.get("language") or "")

    def _lock_for_loop(self) -> asyncio.Lock:
        loop = asyncio.get_running_loop()
        if self._loop is not loop:
            # a process from another loop is unusable
            self._lock, self._loop, self.proc, self._starting = asyncio.Lock(), loop, None, None
        if self._lock is None:  # first use on this loop
            self._lock = asyncio.Lock()
        return self._lock

    async def _start(self) -> asyncio.subprocess.Process:
        """The running worker, or one being started. Loading takes seconds (about 11 s measured on a 4-core cloud CPU),
        longer than a caller like the hourly clip waits: a caller that gives up leaves the load running (shielded), so
        the next line finds the worker ready instead of starting over."""
        if self.proc is not None and self.proc.returncode is None:
            return self.proc
        if self._starting is None or self._starting.done():
            self._starting = asyncio.ensure_future(self._spawn())
        return await asyncio.shield(self._starting)

    async def _spawn(self) -> asyncio.subprocess.Process:
        env = dict(os.environ)  # the worker runs in the voice folder (Genie writes a Cache folder there), finds studio/
        env["PYTHONPATH"] = os.pathsep.join([str(BRIDGE_DIR)] + ([env["PYTHONPATH"]] if env.get("PYTHONPATH") else []))
        proc = await asyncio.create_subprocess_exec(*self.cmd, "serve", "--voice", str(self.voice_json), cwd=str(self.folder),
                                                    env=env, stdin=asyncio.subprocess.PIPE, stdout=asyncio.subprocess.PIPE,
                                                    stderr=asyncio.subprocess.DEVNULL, limit=64 * 1024 * 1024)
        try:
            first = await asyncio.wait_for(proc.stdout.readline(), self.start_timeout_s)  # type: ignore[union-attr]
            if not json.loads(first or b"{}").get("ready"):
                raise FallbackVoiceError("worker not ready")
        except (asyncio.TimeoutError, ValueError, FallbackVoiceError) as exc:
            await self._kill(proc)
            raise FallbackVoiceError("the fallback voice did not start") from exc
        except BaseException:  # the Bridge is shutting down mid-load: never leave the process behind
            proc.kill()
            raise
        self.proc = proc
        self.starts += 1
        return proc

    async def _kill(self, proc: Optional[asyncio.subprocess.Process]) -> None:
        if proc is not None and proc.returncode is None:
            proc.kill()
            try:
                await asyncio.wait_for(proc.wait(), 5)
            except asyncio.TimeoutError:
                pass

    async def synthesize(self, text: str) -> bytes:
        """One line in her voice as 24 kHz mono PCM16 (the format her voice server's audio is turned into)."""
        text = " ".join(str(text).split())[:MAX_TEXT]
        if not text:
            raise FallbackVoiceError("empty text")
        async with self._lock_for_loop():
            for attempt in (1, 2):  # a worker that died since the last line is restarted once
                try:
                    proc = await self._start()
                    self._n += 1
                    rid = str(self._n)
                    proc.stdin.write((json.dumps({"id": rid, "cmd": "say", "text": text}) + "\n").encode())  # type: ignore[union-attr]
                    await proc.stdin.drain()  # type: ignore[union-attr]
                    while True:
                        line = await asyncio.wait_for(proc.stdout.readline(), self.say_timeout_s)  # type: ignore[union-attr]
                        if not line:
                            raise FallbackVoiceError("worker stopped")
                        answer = json.loads(line)
                        if answer.get("id") == rid:  # a line a caller gave up on answers late: skipped
                            break
                    if not answer.get("ok"):
                        self.failures += 1
                        raise FallbackVoiceError(str(answer.get("error") or "failed"))
                    pcm = await asyncio.to_thread(wav_to_pcm16_24k_mono, base64.b64decode(answer["wav_base64"]))
                    self.uses += 1
                    return pcm
                except (asyncio.TimeoutError, ConnectionError, BrokenPipeError, ValueError) as exc:
                    await self._kill(self.proc)  # a hung or broken worker: never reuse it
                    self.proc = None
                    if attempt == 2:
                        self.failures += 1
                        raise FallbackVoiceError("the fallback voice failed") from exc
                except FallbackVoiceError as exc:
                    if str(exc) == "worker stopped" and attempt == 1:
                        self.proc = None
                        continue
                    raise
        raise FallbackVoiceError("unreachable")

    async def close(self) -> None:
        if self._starting is not None and not self._starting.done():
            self._starting.cancel()
            try:
                await self._starting
            except BaseException:  # noqa: BLE001 - it was being cancelled
                pass
        self._starting = None
        proc, self.proc = self.proc, None
        if proc is not None and proc.returncode is None:
            try:
                proc.stdin.close()  # type: ignore[union-attr]
                await asyncio.wait_for(proc.wait(), 5)
            except (asyncio.TimeoutError, OSError):
                await self._kill(proc)

    def status(self) -> dict:
        report = {}
        path = self.folder / "voice_report.json"
        if path.is_file():
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
                report = {k: data[k] for k in ("first_chunk_ms_mean", "rtf_mean", "similarity_mean") if k in data}
            except (OSError, ValueError):
                report = {}
        return {"available": True, "language": self.language, "running": self.proc is not None and self.proc.returncode is None,
                "uses": self.uses, "failures": self.failures, "measured": report}


class HourlyVoice:
    """The hourly clip's voice: her voice server through the live client (which itself falls back to this voice), or
    this voice alone when the Bridge has no live client (mock mode)."""

    def __init__(self, ctx: AppContext, voice: FallbackVoice) -> None:
        self.ctx = ctx
        self.voice = voice
        self._n = 0

    async def synthesize(self, text: str) -> bytes:
        speak = getattr(self.ctx.openamika, "_speak", None)
        if speak is None:
            return await self.voice.synthesize(text)
        self._n += 1
        parts = await speak(f"hourly-{self._n}", 0, [(text, "neutral")])
        if not parts:
            raise FallbackVoiceError("no voice")
        return b"".join(parts)


def from_env(logger: logging.Logger, env: Mapping[str, str] | None = None) -> Optional[FallbackVoice]:
    env = os.environ if env is None else env
    raw = (env.get("FALLBACK_VOICE_DIR") or "").strip()
    if raw.lower() == "off":
        return None
    folder = Path(raw).expanduser() if raw else default_dir()
    if not (folder / "voice.json").is_file():
        return None
    python = (env.get("FALLBACK_VOICE_PYTHON") or "").strip() or default_python()
    try:
        return FallbackVoice(folder, [python, "-m", "studio.genie_worker"], logger)
    except (OSError, ValueError):
        log_event(logger, "fallback voice unreadable", logging.WARNING, event="fallback_voice", error_kind="bad_voice_json")
        return None


def register(app: FastAPI, ctx: AppContext) -> None:
    voice = ctx.state.get("fallback_voice", "unset")
    if voice == "unset":  # tests may put one (or None) in ctx.state before the app is built
        voice = from_env(ctx.logger)
    ctx.state["fallback_voice"] = voice
    if voice is not None:
        if hasattr(ctx.openamika, "fallback_voice"):
            ctx.openamika.fallback_voice = voice
        ctx.state.setdefault("tts", HourlyVoice(ctx, voice))
        log_event(ctx.logger, "fallback voice ready", event="fallback_voice", mode="genie")

        @asynccontextmanager
        async def stop_worker(_app: FastAPI):
            try:
                yield
            finally:
                await voice.close()

        add_lifespan(app, stop_worker)

    @app.get("/voice/fallback", dependencies=ctx.authed)
    async def fallback_status():
        v = ctx.state.get("fallback_voice")
        return v.status() if v is not None else {"available": False}
