"""One SQLite file for everything the Bridge keeps (spec 16.8, 20.2): bridge.db, never message bodies past 24 h.

Each feature registers its tables plus two hooks: `purge(conn, now)` (the daily 3am retention job, spec 20.2) and
`wipe(conn)` (Settings -> Delete All, spec 16.8). The data-lifecycle code calls every hook, so a new store cannot be
forgotten by "Delete All".
"""
from __future__ import annotations

import sqlite3
import threading
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any, Callable, Iterable

PurgeHook = Callable[[sqlite3.Connection, datetime], int]
WipeHook = Callable[[sqlite3.Connection], int]


@dataclass(frozen=True)
class StoreSpec:
    name: str
    schema: str  # CREATE TABLE IF NOT EXISTS ... statements
    purge: PurgeHook
    wipe: WipeHook


class Storage:
    def __init__(self, path: Path | str | None = None):
        """`None` keeps everything in memory (tests)."""
        target = ":memory:" if path is None else str(path)
        if path is not None:
            Path(path).parent.mkdir(parents=True, exist_ok=True)
        self._conn = sqlite3.connect(target, check_same_thread=False, isolation_level=None)
        self._conn.row_factory = sqlite3.Row
        self._conn.execute("PRAGMA journal_mode=WAL" if path is not None else "PRAGMA journal_mode=MEMORY")
        self._lock = threading.RLock()
        self._stores: dict[str, StoreSpec] = {}

    def register(self, spec: StoreSpec) -> None:
        with self._lock:
            self._conn.executescript(spec.schema)
            self._stores[spec.name] = spec

    @property
    def store_names(self) -> list[str]:
        return sorted(self._stores)

    def execute(self, sql: str, params: Iterable[Any] = ()) -> sqlite3.Cursor:
        with self._lock:
            return self._conn.execute(sql, tuple(params))

    def query(self, sql: str, params: Iterable[Any] = ()) -> list[sqlite3.Row]:
        with self._lock:
            return self._conn.execute(sql, tuple(params)).fetchall()

    def purge_all(self, now: datetime) -> dict[str, int]:
        """Runs every store's retention rule; returns rows removed per store (counts only, never content)."""
        with self._lock:
            counts = {name: spec.purge(self._conn, now) for name, spec in sorted(self._stores.items())}
            self._conn.execute("VACUUM")
            return counts

    def wipe_all(self) -> dict[str, int]:
        with self._lock:
            counts = {name: spec.wipe(self._conn) for name, spec in sorted(self._stores.items())}
            self._conn.execute("VACUUM")
            return counts

    def close(self) -> None:
        with self._lock:
            self._conn.close()
