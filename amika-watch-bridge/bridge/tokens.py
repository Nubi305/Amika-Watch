"""Gmail / Outlook OAuth tokens, held by the Bridge only, encrypted at rest (spec 6.3, 7, 16.13, 20.1 threat 6).

Spec 6.3 says pick ONE place for the tokens. They live here: one row per source in bridge.db, the token JSON
encrypted with Fernet (AES-128-CBC + HMAC-SHA256) under BRIDGE_TOKEN_KEY from .env. The iPhone never holds them.
The table is registered with Storage, so Settings -> Delete All also disconnects both sources.

Refresh uses the providers' token endpoints directly over httpx (an injectable transport, so tests need no network).
A refresh the provider rejects (revoked or expired grant) marks the source "disconnected" until the user runs
`python -m bridge.connect <source>` again; a refresh that fails on the network, answers 5xx, 408 or 429, or says
temporarily_unavailable / server_error is temporary ("error") and is tried again at the next refresh.
"""
from __future__ import annotations

import json
import sqlite3
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from typing import Callable

import httpx
from cryptography.fernet import Fernet, InvalidToken

from .config import token_key_problem
from .storage import Storage, StoreSpec

SOURCES = ("gmail", "outlook")
GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token"
GOOGLE_REVOKE_URL = "https://oauth2.googleapis.com/revoke"
GMAIL_SCOPES = ["https://www.googleapis.com/auth/gmail.readonly", "https://www.googleapis.com/auth/gmail.send"]
OUTLOOK_SCOPES = ["Mail.Read", "Mail.Send"]  # MSAL adds openid, profile and offline_access itself
REFRESH_MARGIN_S = 120  # refresh this long before the access token runs out
# "Try again later" answers from a token endpoint: temporary, never a reason to make the user reconnect.
TEMPORARY_STATUSES = frozenset({408, 429})  # request timeout, too many requests (5xx is temporary too)
# OAuth error codes for trouble on the provider's side (RFC 6749 4.1.2.1 names both; not re-checked from this container).
TEMPORARY_OAUTH_ERRORS = frozenset({"temporarily_unavailable", "server_error"})

TABLE = "mail_tokens"
SCHEMA = f"""CREATE TABLE IF NOT EXISTS {TABLE} (
    source TEXT PRIMARY KEY,
    ciphertext BLOB NOT NULL,
    status TEXT NOT NULL,
    updated_at TEXT NOT NULL
);"""


class TokenKeyError(Exception):
    """BRIDGE_TOKEN_KEY is missing or unusable. The message says how to make one."""


class RefreshRejected(Exception):
    """The provider refused the refresh token (revoked, expired, wrong client): the user must reconnect."""


class RefreshUnavailable(Exception):
    """The token endpoint could not be reached, answered 5xx / 408 / 429, or said "try later": try again on the next poll."""


@dataclass
class TokenRecord:
    access_token: str
    refresh_token: str
    expires_at: float  # unix seconds
    account_email: str = ""
    scopes: list[str] = field(default_factory=list)

    def __repr__(self) -> str:  # never print a token, even in a traceback
        return f"TokenRecord(account_email={self.account_email!r}, expires_at={self.expires_at}, tokens=<hidden>)"


def _utc_iso(moment: datetime) -> str:
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=timezone.utc)
    return moment.astimezone(timezone.utc).isoformat(timespec="seconds")


class TokenStore:
    def __init__(self, storage: Storage, key: str, now: Callable[[], datetime]):
        problem = token_key_problem(key)
        if problem:
            raise TokenKeyError(problem)
        self._fernet = Fernet(key.encode())
        self._storage = storage
        self._now = now
        storage.register(TOKENS_SPEC)

    def save(self, source: str, record: TokenRecord, status: str = "connected") -> None:
        _check_source(source)
        blob = self._fernet.encrypt(json.dumps(asdict(record)).encode())
        self._storage.execute(
            f"INSERT INTO {TABLE} (source, ciphertext, status, updated_at) VALUES (?, ?, ?, ?) "
            "ON CONFLICT(source) DO UPDATE SET ciphertext = excluded.ciphertext, status = excluded.status, "
            "updated_at = excluded.updated_at",
            (source, blob, status, _utc_iso(self._now())))

    def load(self, source: str) -> TokenRecord | None:
        """The decrypted record, or None when not connected. A row the key cannot open reads as disconnected."""
        rows = self._storage.query(f"SELECT ciphertext FROM {TABLE} WHERE source = ?", (source,))
        if not rows:
            return None
        try:
            data = json.loads(self._fernet.decrypt(bytes(rows[0]["ciphertext"])))
        except (InvalidToken, ValueError):
            self.set_status(source, "disconnected")
            return None
        return TokenRecord(**data)

    def status(self, source: str) -> str:
        """connected | disconnected | not_connected"""
        rows = self._storage.query(f"SELECT status FROM {TABLE} WHERE source = ?", (source,))
        return rows[0]["status"] if rows else "not_connected"

    def set_status(self, source: str, status: str) -> None:
        self._storage.execute(f"UPDATE {TABLE} SET status = ?, updated_at = ? WHERE source = ?",
                              (status, _utc_iso(self._now()), source))

    def delete(self, source: str) -> bool:
        return delete_token_row(self._storage, source)


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute(f"DELETE FROM {TABLE}").rowcount


# Tokens live until the user disconnects (spec 20.2): the daily purge keeps them; Delete All removes them.
# Registered by bridge.messages in every DIGEST_MODE, so Delete All reaches tokens saved before a switch to mock.
TOKENS_SPEC = StoreSpec(TABLE, SCHEMA, purge=lambda conn, now: 0, wipe=_wipe)


def delete_token_row(storage: Storage, source: str) -> bool:
    """Needs no key, so a token saved in live mode can be removed in any mode."""
    _check_source(source)
    storage.register(TOKENS_SPEC)
    return storage.execute(f"DELETE FROM {TABLE} WHERE source = ?", (source,)).rowcount > 0


def _check_source(source: str) -> None:
    if source not in SOURCES:
        raise ValueError(f"unknown source {source!r}; use one of {', '.join(SOURCES)}")


# ---- refresh ----

class Refresher:
    """Exchanges a refresh token for a new access token at one provider's token endpoint."""

    source: str = ""

    def __init__(self, client_id: str, transport: httpx.AsyncBaseTransport | None = None):
        self.client_id = client_id
        self.transport = transport

    def _form(self, record: TokenRecord) -> dict[str, str]:
        raise NotImplementedError

    def _url(self) -> str:
        raise NotImplementedError

    async def refresh(self, record: TokenRecord, now: float) -> TokenRecord:
        if not self.client_id:
            raise RefreshRejected("client_id_missing")
        try:
            async with httpx.AsyncClient(transport=self.transport, timeout=15) as client:
                response = await client.post(self._url(), data=self._form(record))
        except httpx.HTTPError:
            raise RefreshUnavailable("token_endpoint_unreachable") from None
        if response.status_code >= 500 or response.status_code in TEMPORARY_STATUSES:
            raise RefreshUnavailable(f"token_endpoint_{response.status_code}")
        if response.status_code != 200:
            error = _oauth_error(response)
            if error in TEMPORARY_OAUTH_ERRORS:
                raise RefreshUnavailable(f"token_endpoint_{error}")
            raise RefreshRejected(error)
        try:
            data = response.json()
            access = str(data["access_token"])
            lifetime = float(data.get("expires_in", 3600))
        except (ValueError, KeyError, TypeError):
            raise RefreshUnavailable("token_endpoint_bad_answer") from None
        # Microsoft rotates refresh tokens; Google usually does not send a new one.
        return TokenRecord(access_token=access, refresh_token=str(data.get("refresh_token") or record.refresh_token),
                           expires_at=now + lifetime, account_email=record.account_email, scopes=record.scopes)


def _oauth_error(response: httpx.Response) -> str:
    try:
        code = str(response.json().get("error") or "")
    except ValueError:
        code = ""
    # Only the short OAuth error code (e.g. invalid_grant), never the description, which can echo request data.
    return code if code.replace("_", "").isalnum() and len(code) <= 40 else f"http_{response.status_code}"


class GoogleRefresher(Refresher):
    source = "gmail"

    def __init__(self, client_id: str, client_secret: str, transport: httpx.AsyncBaseTransport | None = None):
        super().__init__(client_id, transport)
        self.client_secret = client_secret

    def _url(self) -> str:
        return GOOGLE_TOKEN_URL

    def _form(self, record: TokenRecord) -> dict[str, str]:
        return {"client_id": self.client_id, "client_secret": self.client_secret,
                "refresh_token": record.refresh_token, "grant_type": "refresh_token"}


class MicrosoftRefresher(Refresher):
    """Public client (device-code flow): no client secret."""

    source = "outlook"

    def __init__(self, client_id: str, tenant: str = "common", transport: httpx.AsyncBaseTransport | None = None):
        super().__init__(client_id, transport)
        self.tenant = tenant or "common"

    def _url(self) -> str:
        return f"https://login.microsoftonline.com/{self.tenant}/oauth2/v2.0/token"

    def _form(self, record: TokenRecord) -> dict[str, str]:
        return {"client_id": self.client_id, "refresh_token": record.refresh_token, "grant_type": "refresh_token",
                "scope": "offline_access " + " ".join(OUTLOOK_SCOPES)}


async def revoke_google(token: str, transport: httpx.AsyncBaseTransport | None = None) -> bool:
    """Best effort (spec 20.2 "Disconnect ... revokes token"). Microsoft has no such endpoint for a public client:
    the user removes the app at account.microsoft.com -> Privacy -> Apps and services."""
    try:
        async with httpx.AsyncClient(transport=transport, timeout=10) as client:
            response = await client.post(GOOGLE_REVOKE_URL, data={"token": token})
        return response.status_code == 200
    except httpx.HTTPError:
        return False
