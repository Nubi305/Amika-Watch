"""Small shared helpers: atomic files, hashes, JSON, the output folder, printing."""
from __future__ import annotations

import hashlib
import json
import os
import sys
from pathlib import Path
from typing import Any, Callable, TextIO

DEFAULT_OUT = Path.home() / "AmikaStudio"


class StudioError(Exception):
    """A problem the user can fix; printed without a traceback, exit code 2."""


def sha256_file(path: Path, chunk: int = 8 << 20) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            block = f.read(chunk)
            if not block:
                return h.hexdigest()
            h.update(block)


def atomic_write_bytes(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".part")
    with open(tmp, "wb") as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def atomic_write_json(path: Path, value: Any) -> None:
    atomic_write_bytes(path, (json.dumps(value, indent=2, ensure_ascii=False, sort_keys=False) + "\n").encode())


def read_json(path: Path) -> Any:
    return json.loads(path.read_text(encoding="utf-8-sig"))


class Out:
    """Where a job prints. Tests pass a StringIO; the CLI uses stdout."""

    def __init__(self, stream: TextIO | None = None, clock: Callable[[], float] | None = None) -> None:
        import time

        self.stream = stream or sys.stdout
        self.clock = clock or time.monotonic

    def say(self, line: str) -> None:
        print(line, file=self.stream, flush=True)
