"""The PC's CPU and RAM for /debug (spec 21.1), from psutil (pinned in requirements.txt; works on Windows, macOS and
Linux). psutil missing: every value None and `source` "unavailable", never an error."""
from __future__ import annotations

import asyncio
from typing import Any, Awaitable, Callable

PcReader = Callable[[], Awaitable[dict[str, Any]]]


def _read() -> dict[str, Any]:
    try:
        import psutil
    except ImportError:
        return {"source": "unavailable"}
    memory = psutil.virtual_memory()
    return {"cpu_pct": round(float(psutil.cpu_percent(interval=0.2)), 1), "ram_pct": round(float(memory.percent), 1),
            "ram_used_mb": int((memory.total - memory.available) // 1_048_576), "ram_total_mb": int(memory.total // 1_048_576),
            "source": "psutil"}


async def read_pc() -> dict[str, Any]:
    try:
        return await asyncio.to_thread(_read)
    except Exception:
        return {"source": "unavailable"}
