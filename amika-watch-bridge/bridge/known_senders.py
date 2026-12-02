"""Who the user has written to (D-59 b): the second defence against a mail that talks to the model.

The phrase list in sanitize.py is a net with holes: a rewrite it has never seen gets through to the triage model,
and an obedient model then calls it urgent and writes the reply the mail asked for. So what a stranger can gain from
that is cut down: for mail from an address the user has never written to,
- its subject is never part of what she says aloud (she says "a message from <first name>"), and
- it gets no model-written suggested reply.
It is still listed, still sorted and counted by the model, and the user can still dictate a reply of their own.

"Known" = the address is among the recipients (To, Cc, Bcc) of the user's own sent mail: the newest
KNOWN_SENT_MAX messages of each connected account's Sent folder (Gmail label SENT, Outlook Sent Items), read with
the read scopes the Bridge already has. Someone the user last wrote to longer ago than that counts as unknown.
A reply sent through the Bridge adds its recipient at once.

Kept: one keyed hash per address (blake2b, a random 16-byte salt per bridge.db, made on first use), never an
address. The salt is in the same file, so this is no secret from someone who has the file and a list of addresses
to try; it only keeps a plain list of the user's contacts off the disk. Refreshed at most once a day per account
(a failed refresh is tried again after an hour); Delete All removes hashes, salt and times; /export lists the
hashes. Before the first refresh has finished, or while the Sent folder cannot be read, every sender is unknown.

Quota (not measured; the per-call units are Google's published table as recalled, not re-checked from here): Gmail
messages.list 5 units and messages.get 5 units, so a refresh is at most 2 lists + 200 gets = 1,010 units, paced at
40 gets a second (200 units) under the 250 units/user/second limit. Outlook: at most 2 requests.
"""
from __future__ import annotations

import hashlib
import secrets
import sqlite3
from datetime import datetime, timedelta, timezone

from .storage import Storage, StoreSpec

KNOWN_SENT_MAX = 200  # the newest sent messages read per account
REFRESH_EVERY = timedelta(hours=24)
RETRY_AFTER = timedelta(hours=1)

SCHEMA = """CREATE TABLE IF NOT EXISTS known_senders (
    source TEXT NOT NULL,        -- gmail | outlook: whose Sent folder it came from
    address_hash TEXT NOT NULL,  -- blake2b(lower-cased address, key = the salt in known_senders_state)
    PRIMARY KEY (source, address_hash)
);
CREATE TABLE IF NOT EXISTS known_senders_state (
    key TEXT PRIMARY KEY,        -- 'salt' | 'refreshed:<source>'
    value TEXT NOT NULL
);"""


def _wipe(conn: sqlite3.Connection) -> int:
    count = conn.execute("DELETE FROM known_senders").rowcount
    conn.execute("DELETE FROM known_senders_state")  # the salt too: the next set is hashed with a new one
    return count


class KnownSenders:
    def __init__(self, storage: Storage):
        self._storage = storage
        storage.register(StoreSpec("known_senders", SCHEMA, purge=lambda conn, now: 0, wipe=_wipe))

    def _salt(self) -> bytes:
        rows = self._storage.query("SELECT value FROM known_senders_state WHERE key = 'salt'")
        if rows:
            return bytes.fromhex(rows[0]["value"])
        self._storage.execute("INSERT OR IGNORE INTO known_senders_state (key, value) VALUES ('salt', ?)", (secrets.token_hex(16),))
        return bytes.fromhex(self._storage.query("SELECT value FROM known_senders_state WHERE key = 'salt'")[0]["value"])

    def _hash(self, address: str) -> str:
        return hashlib.blake2b(address.strip().lower().encode(), key=self._salt(), digest_size=16).hexdigest()

    def known(self, address: str | None) -> bool:
        """True only when the user has written to this address. No address, or no set built yet: False."""
        if not address or "@" not in address:
            return False
        return bool(self._storage.query("SELECT 1 FROM known_senders WHERE address_hash = ? LIMIT 1", (self._hash(address),)))

    def refreshed_at(self, source: str) -> datetime | None:
        rows = self._storage.query("SELECT value FROM known_senders_state WHERE key = ?", (f"refreshed:{source}",))
        try:
            return datetime.fromisoformat(rows[0]["value"]) if rows else None
        except ValueError:
            return None

    def due(self, source: str, now: datetime) -> bool:
        last = self.refreshed_at(source)
        return last is None or now.astimezone(timezone.utc) - last >= REFRESH_EVERY or last > now.astimezone(timezone.utc)

    def replace(self, source: str, addresses: set[str], now: datetime) -> int:
        """This account's set becomes exactly `addresses` (what its Sent folder holds now)."""
        hashes = {self._hash(a) for a in addresses if a and "@" in a}
        self._storage.execute("DELETE FROM known_senders WHERE source = ?", (source,))
        for value in sorted(hashes):
            self._storage.execute("INSERT OR IGNORE INTO known_senders (source, address_hash) VALUES (?, ?)", (source, value))
        self._storage.execute("INSERT INTO known_senders_state (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                              (f"refreshed:{source}", now.astimezone(timezone.utc).isoformat(timespec="seconds")))
        return len(hashes)

    def add(self, source: str, address: str) -> None:
        """The user just wrote to this address through the Bridge."""
        if address and "@" in address:
            self._storage.execute("INSERT OR IGNORE INTO known_senders (source, address_hash) VALUES (?, ?)", (source, self._hash(address)))

    def forget(self, source: str) -> None:
        """The account was disconnected: what its Sent folder told goes with it."""
        self._storage.execute("DELETE FROM known_senders WHERE source = ?", (source,))
        self._storage.execute("DELETE FROM known_senders_state WHERE key = ?", (f"refreshed:{source}",))

    def count(self) -> int:
        return self._storage.query("SELECT COUNT(*) AS n FROM known_senders")[0]["n"]
