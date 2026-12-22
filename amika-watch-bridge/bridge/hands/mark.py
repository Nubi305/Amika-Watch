"""The mark on her conversation while somebody else's words are in it (docs/MAC_HANDS.md, "after outside text").

It ends when the words have left her context, never by the clock alone: her brain gives her model the last
CONTEXT_TURNS turns (amika-brain's `max_turns`), so the mark stays until that many of her turns have ended since, and
for at least MARK_FOR however fast those turns came. Delete All (`clear`) empties her context, and ends it too. There is
no other "new conversation" to end it: a new session id from an app leaves the same turns in front of her model.
"""
from __future__ import annotations

import threading
from datetime import datetime, timedelta
from typing import Callable, Optional

CONTEXT_TURNS = 12  # amika-brain's `max_turns` (brain.py); tests/test_inject_guard_round2.py holds the two together
MARK_FOR = timedelta(minutes=30)

Save = Callable[[Optional[datetime], int], None]


class Mark:
    """When outside text was last put in front of her, and how many of her turns have ended since. `save` keeps both
    over a restart, and does not raise (bridge/outside_turns.py): her brain takes its last turns up again then."""

    def __init__(self, at: Optional[datetime] = None, ended: int = 0, save: Optional[Save] = None):
        self._lock = threading.Lock()
        self._at, self._ended, self._save = at, ended, save

    def _keep(self) -> None:
        if self._save is not None:
            self._save(self._at, self._ended)

    def set(self, now: datetime) -> None:
        with self._lock:
            self._at, self._ended = now, 0
            self._keep()

    def turn_ended(self) -> None:
        """One more turn is in her history. The turn that brought the text counts itself, so the text is gone once
        more than CONTEXT_TURNS have ended."""
        with self._lock:
            if self._at is not None and self._ended <= CONTEXT_TURNS:
                self._ended += 1
                self._keep()

    def on(self, now: datetime) -> bool:
        with self._lock:
            return self._at is not None and (self._ended <= CONTEXT_TURNS or now - self._at <= MARK_FOR)

    def clear(self) -> None:
        with self._lock:
            self._at, self._ended = None, 0
            self._keep()


__all__ = ["CONTEXT_TURNS", "MARK_FOR", "Mark"]
