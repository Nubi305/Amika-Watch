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
    def __init__(self, api_key: str, logger: logging.Logger, clock: Callable[[], float] = time.monotonic, next_key: str = ""):
        self._logger = logger
        self._clock = clock
        self._fails: dict[str, deque[float]] = defaultdict(deque)
        self._blocked_until: dict[str, float] = {}
        self._current: str | None = None
        self._next: str | None = None
        self.next_key_seen = False
        self.set_keys(api_key, next_key)

    def set_keys(self, api_key: str, next_key: str = "") -> None:
        """Key rotation (spec 20.1 threat 5). `next_key` works too while the iPhone switches over; a key that is in
        neither slot stops working at once (bridge/keys.py calls this when .env changes)."""
        if (api_key, next_key) != (self._current, self._next):
            self.next_key_seen = False
        self._current, self._next = api_key, next_key
        self._keys = [(api_key.encode(), False)] + ([(next_key.encode(), True)] if next_key else [])

    @property
    def rotating(self) -> bool:
        return bool(self._next)

    @property
    def blocked_ips(self) -> int:
        """How many IPs are blocked right now (for GET /debug; the IPs themselves are not shown)."""
        return sum(1 for ip in list(self._blocked_until) if self.is_blocked(ip))

    def is_blocked(self, ip: str) -> bool:
        until = self._blocked_until.get(ip)
        if until is None:
            return False
        if self._clock() >= until:
            del self._blocked_until[ip]
            return False
        return True

    def matches(self, presented: bytes) -> bool:
        """True when `presented` is one of the keys in force. No lockout count, no log: for code that only needs
        to tell a caller with a key from one without (the busy guard's 503), not to let a request in."""
        return any([hmac.compare_digest(presented, key) for key, _ in self._keys])  # no early exit

    def check(self, ip: str, presented: str | None, path: str) -> None:
        """Returns if the key is right; raises AuthFailure(401 or 429) otherwise. The key is never logged."""
        if self.is_blocked(ip):
            raise AuthFailure(429, "too_many_attempts")
        if presented is not None:
            given = presented.encode()
            matched = [is_next for key, is_next in self._keys if hmac.compare_digest(given, key)]  # no early exit
            if matched:
                if all(matched) and not self.next_key_seen:
                    self.next_key_seen = True
                    log_event(self._logger, "the next API key is in use; move it to BRIDGE_API_KEY and empty BRIDGE_API_KEY_NEXT",
                              event="api_key_next_used")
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

    @property
    def pairing_key(self) -> str:
        """The key /pair/verify hands to a newly paired iPhone: the next key while a rotation is under way (the one
        that will stay), else the current one. Follows bridge/keys.py reloads, so pairing never gives a dead key."""
        return self._next or self._current or ""
