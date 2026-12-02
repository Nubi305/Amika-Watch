"""X-API-Key check, failed-auth rate limit, IP block (spec 25.3, 25.5, 20.1 threat 1)."""
from __future__ import annotations

import hmac
import logging
import time
from collections import defaultdict, deque
from typing import Callable

from .logging_setup import hash_ip, log_event

MAX_FAILS = 10
WINDOW_S = 60.0
BLOCK_S = 600.0


class AuthFailure(Exception):
    def __init__(self, status: int, error: str):
        self.status, self.error = status, error
        super().__init__(error)


class AuthGuard:
    def __init__(self, api_key: str, logger: logging.Logger, clock: Callable[[], float] = time.monotonic):
        self._key = api_key.encode()
        self._logger = logger
        self._clock = clock
        self._fails: dict[str, deque[float]] = defaultdict(deque)
        self._blocked_until: dict[str, float] = {}

    def is_blocked(self, ip: str) -> bool:
        until = self._blocked_until.get(ip)
        if until is None:
            return False
        if self._clock() >= until:
            del self._blocked_until[ip]
            return False
        return True

    def check(self, ip: str, presented: str | None, path: str) -> None:
        """Returns if the key is right; raises AuthFailure(401 or 429) otherwise. The key is never logged."""
        if self.is_blocked(ip):
            raise AuthFailure(429, "too_many_attempts")
        if presented is not None and hmac.compare_digest(presented.encode(), self._key):
            return
        now = self._clock()
        fails = self._fails[ip]
        fails.append(now)
        while fails and now - fails[0] > WINDOW_S:
            fails.popleft()
        log_event(self._logger, "auth failed", logging.WARNING, event="auth_failed", ip_hash=hash_ip(ip), path=path, count=len(fails))
        if len(fails) >= MAX_FAILS:
            self._blocked_until[ip] = now + BLOCK_S
            fails.clear()
            log_event(self._logger, "ip blocked", logging.WARNING, event="ip_blocked", ip_hash=hash_ip(ip), blocked_for_s=int(BLOCK_S))
            raise AuthFailure(429, "too_many_attempts")
        raise AuthFailure(401, "unauthorized")

    def record_failure(self, ip: str, path: str) -> None:
        """A wrong credential that is not an API key (a pairing token): counts toward the same lockout.
        Always raises AuthFailure (401, or 429 once the IP is blocked)."""
        self.check(ip, None, path)
