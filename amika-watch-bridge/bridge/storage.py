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
CountHook = Callable[[sqlite3.Connection], int]
ErrorHook = Callable[[str, Exception], None]  # (store name, error)


@dataclass(frozen=True)
class StoreSpec:
    name: str
    schema: str  # CREATE TABLE IF NOT EXISTS ... statements
    purge: PurgeHook
    wipe: WipeHook
    # Rows (or items, for a RAM store) held now, for GET /debug. None: COUNT(*) of the table named `name`, if any.
    count: CountHook | None = None


class Storage:
    def __init__(self, path: Path | str | None = None):
        """`None` keeps everything in memory (tests)."""
        self.path = None if path is None else Path(path)
        target = ":memory:" if path is None else str(path)
        if path is not None:
            Path(path).parent.mkdir(parents=True, exist_ok=True)
        self._conn = sqlite3.connect(target, check_same_thread=False, isolation_level=None)
        self._conn.row_factory = sqlite3.Row
        self._conn.execute("PRAGMA journal_mode=WAL" if path is not None else "PRAGMA journal_mode=MEMORY")
        self._lock = threading.RLock()
        self._stores: dict[str, StoreSpec] = {}
        self.wal_left = False  # True when the last purge/wipe could not truncate bridge.db-wal (see _each)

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

    def purge_all(self, now: datetime, on_error: ErrorHook | None = None) -> dict[str, int]:
        """Runs every store's retention rule; returns rows removed per store (counts only, never content).
        With `on_error`, a store whose hook raises is reported to it and left out, and the other stores still run."""
        return self._each(lambda spec: spec.purge(self._conn, now), on_error)

    def wipe_all(self, on_error: ErrorHook | None = None) -> dict[str, int]:
        """Delete All. Its checkpoint does not wait for another reader (it runs on the event loop): Delete All's own
        retries and background finisher wait instead, without holding the lock (red team re-review note 1)."""
        return self._each(lambda spec: spec.wipe(self._conn), on_error, checkpoint_busy_ms=0)

    def _each(self, hook: Callable[[StoreSpec], int], on_error: ErrorHook | None,
              checkpoint_busy_ms: int | None = None) -> dict[str, int]:
        with self._lock:
            counts: dict[str, int] = {}
            for name, spec in sorted(self._stores.items()):
                try:
                    counts[name] = hook(spec)
                except Exception as exc:
                    if on_error is None:
                        raise
                    on_error(name, exc)
            self._conn.execute("VACUUM")
            # In WAL mode the deleted rows (and VACUUM's rebuild) sit in bridge.db-wal until a checkpoint, and a
            # crash leaves them there: copy the WAL into bridge.db and truncate it to 0 bytes (no-op on :memory:).
            # Another reader (backup.sh at that moment) can hold it past the busy timeout: then `wal_left` says so,
            # and the next purge or wipe truncates it.
            if checkpoint_busy_ms is None:  # the daily purge: sqlite's usual busy timeout
                busy = self._conn.execute("PRAGMA wal_checkpoint(TRUNCATE)").fetchone()[0]
                self.wal_left = bool(busy)
            else:
                self.checkpoint(checkpoint_busy_ms)  # the lock is re-entrant
            return counts

    def checkpoint(self, busy_ms: int = 0) -> bool:
        """Copies bridge.db-wal into bridge.db and truncates it (RT-09: Delete All retries this while a reader holds
        it). Returns True when the WAL is still there, i.e. `wal_left`. It waits at most `busy_ms` for the other
        reader (default: not at all), so a retry never holds the lock, and every other request, for the 5 s busy
        timeout: the callers pause between tries instead, off the lock."""
        with self._lock:
            usual = int(self._conn.execute("PRAGMA busy_timeout").fetchone()[0])
            self._conn.execute(f"PRAGMA busy_timeout = {max(0, int(busy_ms))}")
            try:
                busy = self._conn.execute("PRAGMA wal_checkpoint(TRUNCATE)").fetchone()[0]
            finally:
                self._conn.execute(f"PRAGMA busy_timeout = {usual}")
            self.wal_left = bool(busy)
            return self.wal_left

    def count_all(self) -> dict[str, int | None]:
        """Rows held per store (counts only). None when a store has no count hook and no table of its name."""
        with self._lock:
            counts: dict[str, int | None] = {}
            for name, spec in sorted(self._stores.items()):
                if spec.count is not None:
                    counts[name] = spec.count(self._conn)
                elif self._conn.execute("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?", (name,)).fetchone():
                    counts[name] = self._conn.execute(f'SELECT COUNT(*) FROM "{name}"').fetchone()[0]
                else:
                    counts[name] = None
            return counts

    def close(self) -> None:
        with self._lock:
            self._conn.close()
