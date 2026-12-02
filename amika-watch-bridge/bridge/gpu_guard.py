"""GPU guard (spec 17.4): when the PC's GPU is too hot or its memory nearly full, heavy routes wait.

- The reading comes from `nvidia-smi --query-gpu=memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits`
  when nvidia-smi is on PATH, at most once every READ_TTL_S (a burst of Looks does not start a burst of processes).
  Several GPUs: the hottest temperature and the fullest memory count.
- Above GPU_MAX_TEMP_C (default 83) or GPU_MAX_VRAM_PCT (default 95), a heavy route answers
  503 {"error": "pc_busy"} with Retry-After. Heavy routes: /look (vision) and any path another feature adds with
  `mark_heavy(ctx, path)`. /talk and /audio are never heavy: talking to her is never refused by the guard.
- No nvidia-smi, or a reading that fails: no guard (every route runs), and /debug says why.
- /debug shows the last reading (numbers only).
- On a Mac (no nvidia-smi) the same routes are guarded by bridge/mac_guard.py: memory pressure and heat (D-52).
"""
from __future__ import annotations

import asyncio
import hmac
import logging
import shutil
import time
from dataclasses import dataclass
from datetime import datetime
from typing import Any, Awaitable, Callable

from fastapi import FastAPI
from fastapi.responses import JSONResponse
from starlette.types import ASGIApp, Receive, Scope, Send

from .features import AppContext
from .logging_setup import log_event
from .mac_guard import MacGuard, read_mac

NVIDIA_SMI_ARGS = ("--query-gpu=memory.used,memory.total,temperature.gpu", "--format=csv,noheader,nounits")
READ_TTL_S = 15.0
READ_TIMEOUT_S = 3.0
RETRY_AFTER_S = 60
NEVER_HEAVY = frozenset({"/talk", "/audio"})
DEFAULT_HEAVY = ("/look",)


@dataclass(frozen=True)
class GpuReading:
    used_mb: int
    total_mb: int
    temp_c: int

    @property
    def vram_pct(self) -> float:
        return round(100.0 * self.used_mb / self.total_mb, 1) if self.total_mb else 0.0


def parse_nvidia_smi(output: str) -> GpuReading | None:
    """`used, total, temp` per line (MiB, MiB, C). The worst GPU wins. None when nothing parses."""
    readings = []
    for line in output.splitlines():
        parts = [p.strip() for p in line.split(",")]
        if len(parts) < 3:
            continue
        try:
            used, total, temp = (int(float(p)) for p in parts[:3])
        except ValueError:  # "[N/A]" on some boards
            continue
        if total > 0:
            readings.append(GpuReading(used, total, temp))
    if not readings:
        return None
    fullest = max(readings, key=lambda r: r.vram_pct)
    return GpuReading(fullest.used_mb, fullest.total_mb, max(r.temp_c for r in readings))


Reader = Callable[[], Awaitable[str | None]]  # nvidia-smi's output, or None when there is no nvidia-smi


async def nvidia_smi() -> str | None:
    exe = shutil.which("nvidia-smi")
    if exe is None:
        return None
    process = await asyncio.create_subprocess_exec(exe, *NVIDIA_SMI_ARGS, stdout=asyncio.subprocess.PIPE,
                                                   stderr=asyncio.subprocess.DEVNULL, stdin=asyncio.subprocess.DEVNULL)
    try:
        out, _ = await asyncio.wait_for(process.communicate(), READ_TIMEOUT_S)
    except asyncio.TimeoutError:
        process.kill()
        raise
    if process.returncode != 0:
        raise OSError(f"nvidia-smi exit {process.returncode}")
    return out.decode("utf-8", "replace")


class GpuGuard:
    def __init__(self, reader: Reader, logger: logging.Logger, now: Callable[[], datetime], max_temp_c: int = 83,
                 max_vram_pct: int = 95, clock: Callable[[], float] = time.monotonic, ttl_s: float = READ_TTL_S):
        self.reader, self.logger, self.now, self.clock = reader, logger, now, clock
        self.max_temp_c, self.max_vram_pct, self.ttl_s = max_temp_c, max_vram_pct, ttl_s
        self.reading: GpuReading | None = None
        self.read_at: datetime | None = None
        self.state = "not_read"  # not_read | ok | busy | no_nvidia_smi | read_failed
        self._read_clock: float | None = None
        self._lock = asyncio.Lock()
        self.busy_logged = False

    def over(self, reading: GpuReading) -> bool:
        return reading.temp_c > self.max_temp_c or reading.vram_pct > self.max_vram_pct

    async def read(self) -> GpuReading | None:
        async with self._lock:
            if self._read_clock is not None and self.clock() - self._read_clock < self.ttl_s:
                return self.reading
            self._read_clock = self.clock()
            try:
                output = await self.reader()
            except Exception:
                output, failed = None, True
            else:
                failed = False
            reading = parse_nvidia_smi(output) if output else None
            self.reading, self.read_at = reading, self.now()
            if reading is None:
                self.state = "read_failed" if failed or output is not None else "no_nvidia_smi"
            else:
                self.state = "busy" if self.over(reading) else "ok"
            if self.state == "busy" and not self.busy_logged:
                log_event(self.logger, "GPU is too hot or its memory is nearly full: heavy routes wait", logging.WARNING,
                          event="gpu_busy", component="gpu", temp_c=reading.temp_c, vram_pct=reading.vram_pct)
            elif self.state == "ok" and self.busy_logged:
                log_event(self.logger, "GPU is back under its limits", event="gpu_ok", component="gpu",
                          temp_c=reading.temp_c, vram_pct=reading.vram_pct)
            self.busy_logged = self.state == "busy"
            return reading

    async def busy(self) -> bool:
        reading = await self.read()
        return reading is not None and self.over(reading)

    def summary(self) -> dict[str, Any]:
        r = self.reading
        return {"state": self.state, "guard": "on" if r is not None else "off",
                "temp_c": r.temp_c if r else None, "vram_used_mb": r.used_mb if r else None,
                "vram_total_mb": r.total_mb if r else None, "vram_pct": r.vram_pct if r else None,
                "max_temp_c": self.max_temp_c, "max_vram_pct": self.max_vram_pct,
                "read_at": self.read_at.isoformat(timespec="seconds") if self.read_at else None}


def mark_heavy(ctx: AppContext, path: str) -> None:
    """Other features call this for their GPU-heavy routes. /talk and /audio cannot be marked."""
    if path in NEVER_HEAVY:
        raise ValueError(f"{path} is never refused by the GPU guard")
    ctx.state.setdefault("heavy_paths", set()).add(path)


class GpuGuardMiddleware:
    def __init__(self, app: ASGIApp, ctx: AppContext):
        self.app, self.ctx = app, ctx

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        # Only a caller with the key learns that the PC is busy; anyone else gets the route's own 401.
        if (scope["type"] == "http" and scope.get("method") != "GET"
                and scope.get("path") in self.ctx.state.get("heavy_paths", ()) and scope.get("path") not in NEVER_HEAVY
                and self._has_key(scope) and (which := await self._busy()) is not None):
            log_event(self.ctx.logger, "heavy route refused: PC busy", logging.WARNING, event=f"{which}_refused",
                      component="gpu" if which == "gpu" else "pc", path=scope.get("path"), error_kind="pc_busy",
                      retry_after_s=RETRY_AFTER_S)
            response = JSONResponse({"error": "pc_busy", "retry_after_s": RETRY_AFTER_S}, status_code=503,
                                    headers={"Retry-After": str(RETRY_AFTER_S)})
            await response(scope, receive, send)
            return
        await self.app(scope, receive, send)

    async def _busy(self) -> str | None:
        """"gpu" or "mac" when that guard says busy (bridge/mac_guard.py is the one that matters on a Mac)."""
        for name in ("gpu", "mac"):
            guard = self.ctx.state.get(f"{name}_guard")
            if guard is not None and await guard.busy():
                return name
        return None

    def _has_key(self, scope: Scope) -> bool:
        sent = next((v for k, v in scope.get("headers") or () if k.lower() == b"x-api-key"), b"")
        auth = self.ctx.state.get("auth_guard")  # holds the keys as reloaded from .env (bridge/keys.py)
        keys = [k for k, _ in auth._keys] if auth is not None else [self.ctx.settings.api_key.encode()]
        return any(hmac.compare_digest(sent, k) for k in keys)


def register(app: FastAPI, ctx: AppContext) -> None:
    guard = GpuGuard(ctx.state.get("gpu_reader", nvidia_smi), ctx.logger, ctx.now, ctx.settings.gpu_max_temp_c,
                     ctx.settings.gpu_max_vram_pct)
    ctx.state["gpu_guard"] = guard
    ctx.state["mac_guard"] = MacGuard(ctx.state.get("mac_reader", read_mac), ctx.logger, ctx.now)
    for path in DEFAULT_HEAVY:
        mark_heavy(ctx, path)
    app.add_middleware(GpuGuardMiddleware, ctx=ctx)
