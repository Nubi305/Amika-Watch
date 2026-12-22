"""The Bridge's own check on a yes for a mail reply (docs/briefs/inject-guard.md): POST /reply sends only what it was
asked to confirm.

`confirmed: true` in a request is the client's word alone, so by itself it sends nothing. The first POST /reply gets 400
`confirmation_required` with a `confirm` token, made here for exactly that reply (thread, account, who it goes to, every
character of the text). The same reply with that token and `confirmed: true` is sent; the token works once, for
CONFIRM_FOR. Other words, another thread, a new last sender or a second use get a new token and no mail.

What this cannot see is the person's finger: a client that holds the API key could do both steps itself. The apps ask
the person before the first step (WatchReplyDesk, the iPhone's reply sheet); the token makes sure that what goes out is
that reply, once, and that no single request sends mail.
"""
from __future__ import annotations

import hashlib
import json
import secrets
from datetime import datetime, timedelta

CONFIRM_FOR = timedelta(minutes=5)
MAX_WAITING = 100


def _digest(*parts: str) -> str:
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()


class ReplyConfirms:
    """Tokens waiting for their second step, in RAM (a restart asks again)."""

    def __init__(self) -> None:
        self._waiting: dict[str, tuple[str, datetime]] = {}

    def ask(self, now: datetime, *parts: str) -> str:
        self._waiting = {t: v for t, v in self._waiting.items() if now - v[1] <= CONFIRM_FOR}
        while len(self._waiting) >= MAX_WAITING:
            self._waiting.pop(next(iter(self._waiting)))
        token = secrets.token_urlsafe(18)
        self._waiting[token] = (_digest(*parts), now)
        return token

    def take(self, token: str | None, now: datetime, *parts: str) -> bool:
        """Whether `token` was given for exactly this reply; used up either way."""
        found = self._waiting.pop(token, None) if token else None
        return found is not None and now - found[1] <= CONFIRM_FOR and secrets.compare_digest(found[0], _digest(*parts))
