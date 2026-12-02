"""Mac guard (spec 17.4 on a Mac laptop, D-52): when macOS says memory is critically short or the Mac is throttling
for heat, heavy routes wait, exactly as with the GPU guard (503 pc_busy; /talk and /audio are never refused).

A Mac has no nvidia-smi, so the GPU guard never fires there. What a Mac does tell, free and without root:
- memory pressure: `sysctl -n kern.memorystatus_vm_pressure_level` answers 1 (normal), 2 (warn) or 4 (critical).
  Unified memory: the model's "VRAM" is this memory.
- heat: `pmset -g therm`. An Intel Mac prints `CPU_Speed_Limit = <percent>` (100 = not throttled). Either kind may
  print a recorded thermal warning level; "No thermal warning level has been recorded" is the calm answer.
Busy: pressure critical, or CPU_Speed_Limit under MIN_SPEED_LIMIT, or a thermal warning level above 0.
Not a Mac, or neither command answers something readable: no guard, and /debug says why.
The two commands' real output on the user's Mac is not measured here: the parsers are tested on the formats above
and read anything else as "no reading" (never as busy).
"""
from __future__ import annotations

import asyncio
import logging
import re
import shutil
import sys
import time
from dataclasses import dataclass
from datetime import datetime
from typing import Any, Awaitable, Callable

from .logging_setup import log_event

READ_TTL_S = 15.0
READ_TIMEOUT_S = 3.0
MIN_SPEED_LIMIT = 60  # percent: below this the Mac is throttling hard for heat
PRESSURE_NAMES = {1: "normal", 2: "warn", 4: "critical"}
_SPEED = re.compile(r"CPU_Speed_Limit\s*=\s*(\d+)")
_WARNING = re.compile(r"thermal warning level[^\d\n]*(\d+)", re.IGNORECASE)
_NO_WARNING = re.compile(r"no thermal warning level", re.IGNORECASE)


@dataclass(frozen=True)
class MacReading:
    pressure: str | None  # normal | warn | critical
    speed_limit: int | None  # percent, Intel Macs
    thermal_warning: int | None  # 0 = none recorded

    @property
    def empty(self) -> bool:
        return self.pressure is None and self.speed_limit is None and self.thermal_warning is None

    @property
    def busy(self) -> bool:
        return (self.pressure == "critical" or (self.speed_limit is not None and self.speed_limit < MIN_SPEED_LIMIT)
                or bool(self.thermal_warning))


def parse_pressure(output: str | None) -> str | None:
    try:
        return PRESSURE_NAMES.get(int((output or "").strip()))
    except ValueError:
        return None


def parse_therm(output: str | None) -> tuple[int | None, int | None]:
    """(CPU speed limit percent, thermal warning level) from `pmset -g therm`; None for what it does not say."""
    text = output or ""
    speed = _SPEED.search(text)
    warning = _WARNING.search(text)
    if _NO_WARNING.search(text):
        level: int | None = 0
    else:
        level = int(warning.group(1)) if warning else None
    return (int(speed.group(1)) if speed else None), level


MacReader = Callable[[], Awaitable[tuple[str | None, str | None] | None]]  # (sysctl output, pmset output); None: not a Mac


async def _run(*argv: str) -> str | None:
    exe = shutil.which(argv[0])
    if exe is None:
        return None
    process = await asyncio.create_subprocess_exec(exe, *argv[1:], stdout=asyncio.subprocess.PIPE,
                                                   stderr=asyncio.subprocess.DEVNULL, stdin=asyncio.subprocess.DEVNULL)
    try:
        out, _ = await asyncio.wait_for(process.communicate(), READ_TIMEOUT_S)
    except asyncio.TimeoutError:
        process.kill()
        return None
    return out.decode("utf-8", "replace") if process.returncode == 0 else None


async def read_mac() -> tuple[str | None, str | None] | None:
    if sys.platform != "darwin":
        return None
    return (await _run("sysctl", "-n", "kern.memorystatus_vm_pressure_level"), await _run("pmset", "-g", "therm"))


class MacGuard:
    def __init__(self, reader: MacReader, logger: logging.Logger, now: Callable[[], datetime],
                 clock: Callable[[], float] = time.monotonic, ttl_s: float = READ_TTL_S):
        self.reader, self.logger, self.now, self.clock, self.ttl_s = reader, logger, now, clock, ttl_s
        self.reading: MacReading | None = None
        self.read_at: datetime | None = None
        self.state = "not_read"  # not_read | ok | busy | not_a_mac | read_failed
        self._read_clock: float | None = None
        self._lock = asyncio.Lock()
        self.busy_logged = False

    async def read(self) -> MacReading | None:
        async with self._lock:
            if self._read_clock is not None and self.clock() - self._read_clock < self.ttl_s:
                return self.reading
            self._read_clock = self.clock()
            try:
                outputs = await self.reader()
            except Exception:
                outputs, failed = None, True
            else:
                failed = False
            reading = None
            if outputs is not None:
                speed, warning = parse_therm(outputs[1])
                reading = MacReading(parse_pressure(outputs[0]), speed, warning)
                if reading.empty:
                    reading, failed = None, True
            self.reading, self.read_at = reading, self.now()
            if reading is None:
                self.state = "read_failed" if failed else "not_a_mac"
            else:
                self.state = "busy" if reading.busy else "ok"
            if self.state == "busy" and not self.busy_logged:
                log_event(self.logger, "Mac is short of memory or throttling for heat: heavy routes wait", logging.WARNING,
                          event="mac_busy", component="pc", pressure=reading.pressure, speed_limit=reading.speed_limit,
                          thermal_warning=reading.thermal_warning)
            elif self.state == "ok" and self.busy_logged:
                log_event(self.logger, "Mac is back to normal", event="mac_ok", component="pc", pressure=reading.pressure)
            self.busy_logged = self.state == "busy"
            return reading

    async def busy(self) -> bool:
        reading = await self.read()
        return reading is not None and reading.busy

    def summary(self) -> dict[str, Any]:
        r = self.reading
        return {"state": self.state, "guard": "on" if r is not None else "off",
                "memory_pressure": r.pressure if r else None, "cpu_speed_limit": r.speed_limit if r else None,
                "thermal_warning": r.thermal_warning if r else None, "min_speed_limit": MIN_SPEED_LIMIT,
                "read_at": self.read_at.isoformat(timespec="seconds") if self.read_at else None}
