"""API key rotation without a restart (spec 20.1 threat 5, 20.4: "old key must stop working immediately").

Two slots, both in .env: BRIDGE_API_KEY (current) and BRIDGE_API_KEY_NEXT (optional). While NEXT is set, both keys
work, so the iPhone can switch over without a gap. The Bridge re-reads .env every few seconds; when the keys in the
file change, the new ones apply at once and a key in neither slot is refused from the next request on.

- Planned switch: put a new key in BRIDGE_API_KEY_NEXT, type it into the iPhone, then move it to BRIDGE_API_KEY and
  empty BRIDGE_API_KEY_NEXT. The log says when the iPhone first used the next key (event api_key_next_used).
- Lost phone: put a new key straight into BRIDGE_API_KEY (and leave NEXT empty). The old key is refused within
  RELOAD_INTERVAL_S.

A file whose keys are invalid (too short, the placeholder, a half-saved edit) is not applied: the keys in use stay,
and the log says so. If the running key did not come from .env (it was set in the process environment, which wins
over .env), the file is not watched at all, so an old line in .env cannot replace it.
"""
from __future__ import annotations

import asyncio
import logging
from pathlib import Path
from typing import Awaitable, Callable

from dotenv import dotenv_values

from .auth import AuthGuard
from .config import api_key_problem
from .logging_setup import SecretFilter, log_event

RELOAD_INTERVAL_S = 3.0


def file_keys(env_path: Path) -> tuple[str, str] | None:
    """(BRIDGE_API_KEY, BRIDGE_API_KEY_NEXT) as written in the file, or None if it cannot be read."""
    try:
        values = dotenv_values(env_path)
    except (OSError, UnicodeError):
        return None
    return ((values.get("BRIDGE_API_KEY") or "").strip(), (values.get("BRIDGE_API_KEY_NEXT") or "").strip())


def key_problems(key: str, key_next: str) -> list[str]:
    problems = []
    if not key:
        problems.append("BRIDGE_API_KEY is empty")
    elif problem := api_key_problem("BRIDGE_API_KEY", key):
        problems.append(problem)
    if key_next and (problem := api_key_problem("BRIDGE_API_KEY_NEXT", key_next)):
        problems.append(problem)
    if key and key == key_next:
        problems.append("BRIDGE_API_KEY_NEXT equals BRIDGE_API_KEY")
    return problems


class KeyReloader:
    def __init__(self, guard: AuthGuard, logger: logging.Logger, env_path: Path, active_key: str,
                 sleep: Callable[[float], Awaitable[None]] = asyncio.sleep, interval_s: float = RELOAD_INTERVAL_S):
        self.guard = guard
        self.logger = logger
        self.env_path = Path(env_path)
        self.sleep = sleep
        self.interval_s = interval_s
        self._seen = file_keys(self.env_path) if self.env_path.is_file() else None
        # Watch the file only if it is where the running key came from.
        self.enabled = self._seen is not None and self._seen[0] == active_key

    def check_once(self) -> bool:
        """Applies the file's keys if they changed and are valid. True when the keys in use changed. The file is
        small, so it is simply read each time (no reliance on modification times)."""
        if not self.enabled:
            return False
        keys = file_keys(self.env_path)
        if keys is None or keys == self._seen:
            return False
        self._seen = keys
        problems = key_problems(*keys)
        if problems:
            log_event(self.logger, "new keys in .env not applied, the old ones stay: " + "; ".join(problems), logging.WARNING,
                      event="api_keys_reload", error_kind="env_keys_invalid")
            return False
        for log_filter in self.logger.filters:  # the new keys are secrets too: never in the log
            if isinstance(log_filter, SecretFilter):
                log_filter.secrets.extend(k for k in keys if k and k not in log_filter.secrets)
        self.guard.set_keys(*keys)
        log_event(self.logger, "API keys reloaded from .env", event="api_keys_reload", keys=1 + bool(keys[1]))
        return True

    async def run_forever(self) -> None:
        while self.enabled:
            await self.sleep(self.interval_s)
            self.check_once()
