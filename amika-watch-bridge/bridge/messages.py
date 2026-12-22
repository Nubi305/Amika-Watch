"""Message triage feature (M5): the digest feed behind /hourly-digest and /reply, plus mute / snooze / done.

DIGEST_MODE=none (default) has no mail: the digest says to connect mail, both sources read "not_connected" (so the
apps make the hourly time-only), and nothing made up is ever shown or spoken. DIGEST_MODE=mock serves MockInbox for
development and tests, every line of it labelled sample (SAMPLE). DIGEST_MODE=live reads Gmail and Outlook with the tokens the Bridge
holds (bridge/tokens.py), sorts them with rules then the local model (bridge/triage_llm.py), and caches the result
in RAM for 15 minutes (spec 16.11). A refresh runs in the background: a digest request waits for it at most
DIGEST_WAIT_S (under the iPhone's 10 s timeout) and otherwise gets the last digest.

Mute, snooze and done are local to the Bridge (spec 16.6: Gmail/Outlook are not changed), kept in bridge.db with
the time of the user's action; the newest write wins (spec 16.8). They apply in both modes.

Routes (all need X-API-Key):
  POST /digest/mute        {sender_email, muted, updated_at?}        -> DigestActionResponse
  POST /digest/snooze      {thread_id, source, minutes, updated_at?} -> DigestActionResponse
  POST /digest/done        {thread_id, source, done, updated_at?}    -> DigestActionResponse
  GET  /digest/sources                                               -> MailSourcesResponse
  POST /digest/disconnect  {source}                                  -> DigestActionResponse
"""
from __future__ import annotations

import asyncio
import hashlib
import logging
import secrets
import sqlite3
import time
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from email.utils import parseaddr
from typing import Any, Awaitable, Callable, Iterable

import httpx
from fastapi import FastAPI
from fastapi.responses import JSONResponse

from .features import AppContext
from .known_senders import RETRY_AFTER, KnownSenders
from .logging_setup import log_event
from .ollama_options import OllamaCalls
from .mail_sources import GmailSource, MailSource, MailThread, OutlookSource, SourceDisconnected, SourceError, SourceNotConnected, SourceThrottled
from .sanitize import steers
from .schemas import (DigestActionResponse, DigestItem, DigestResponse, DisconnectRequest, DoneRequest, MailSourceStatus,
                      MailSourcesResponse, MuteRequest, SnoozeRequest)
from .storage import Storage, StoreSpec
from .tokens import TOKENS_SPEC, GoogleRefresher, MicrosoftRefresher, TokenKeyError, TokenStore, delete_token_row, revoke_google
from .triage import MockInbox, build_digest, order_items, summary_line
from .triage_llm import (OFFLINE, OUT_OF_TIME, Classification, ModelNotLocal, OllamaTriage, TriageLLMDown, fallback,
                         local_model_problem, rule_for)

CACHE_TTL = timedelta(minutes=15)  # spec 16.11: "Cache digest for 15 min"
DIGEST_WAIT_S = 8.0
LLM_BUDGET_S = 180.0  # per refresh; what is left gets NEEDS_REPLY/low and is tried again next time
MEMORY_MAX_AGE = timedelta(hours=24)  # spec 16.8 / 20.2: snippets stay at most 24 h on the Bridge
MARK_MAX_AGE = timedelta(hours=48)  # a done/replied mark is moot once its thread left the 24 h window
UNMUTE_MAX_AGE = timedelta(days=7)
REPLY_RETRY_WINDOW = timedelta(minutes=10)  # the same text to the same thread within this is a retry, not a new reply
SYNCING = "Checking your messages. Ask me again in a minute."
NOTHING_CONNECTED = "No mail is connected yet. Connect Gmail or Outlook on the Mac."
SAMPLE = "Sample mail, not yours."  # DIGEST_MODE=mock: what starts its spoken line, so made-up mail is never taken as real
SOURCES = ("gmail", "outlook")
LABELS = {"gmail": "Gmail", "outlook": "Outlook"}
ReplyOutcome = tuple[int, str]  # (HTTP status, error code or "")


def _utc(moment: datetime) -> datetime:
    return (moment if moment.tzinfo else moment.replace(tzinfo=timezone.utc)).astimezone(timezone.utc)


def _iso(moment: datetime) -> str:
    return _utc(moment).isoformat(timespec="seconds")


def _parse(text: str | None) -> datetime | None:
    if not text:
        return None
    try:
        return _utc(datetime.fromisoformat(text.replace("Z", "+00:00")))
    except ValueError:
        return None


# ---- mute / snooze / done / replied, last write wins ----

MARKS_SCHEMA = """CREATE TABLE IF NOT EXISTS digest_marks (
    source TEXT NOT NULL,
    thread_id TEXT NOT NULL,
    kind TEXT NOT NULL,          -- snooze | done | replied
    active INTEGER NOT NULL,
    until TEXT,                  -- snooze end, UTC ISO
    updated_at TEXT NOT NULL,    -- the user's action, UTC ISO
    PRIMARY KEY (source, thread_id, kind)
);"""
MUTES_SCHEMA = """CREATE TABLE IF NOT EXISTS muted_senders (
    sender_email TEXT PRIMARY KEY,
    muted INTEGER NOT NULL,
    updated_at TEXT NOT NULL
);"""


@dataclass(frozen=True)
class Mark:
    active: bool
    until: datetime | None
    updated_at: datetime


class MarksStore:
    def __init__(self, storage: Storage):
        self._storage = storage
        storage.register(StoreSpec("digest_marks", MARKS_SCHEMA, purge=self._purge_marks, wipe=self._wipe_marks))
        storage.register(StoreSpec("muted_senders", MUTES_SCHEMA, purge=self._purge_mutes, wipe=self._wipe_mutes))

    def set_mark(self, source: str, thread_id: str, kind: str, active: bool, until: datetime | None,
                 at: datetime) -> tuple[bool, Mark]:
        """Returns (applied, the mark now in force). An older write than the stored one is ignored."""
        self._storage.execute(
            "INSERT INTO digest_marks (source, thread_id, kind, active, until, updated_at) VALUES (?, ?, ?, ?, ?, ?) "
            "ON CONFLICT(source, thread_id, kind) DO UPDATE SET active = excluded.active, until = excluded.until, "
            "updated_at = excluded.updated_at WHERE excluded.updated_at >= digest_marks.updated_at",
            (source, thread_id, kind, int(active), _iso(until) if until else None, _iso(at)))
        row = self._storage.query("SELECT active, until, updated_at FROM digest_marks WHERE source = ? AND thread_id = ? AND kind = ?",
                                  (source, thread_id, kind))[0]
        mark = Mark(bool(row["active"]), _parse(row["until"]), _parse(row["updated_at"]) or _utc(at))
        return row["updated_at"] == _iso(at) and mark.active == active, mark

    def set_mute(self, sender_email: str, muted: bool, at: datetime) -> tuple[bool, datetime]:
        self._storage.execute(
            "INSERT INTO muted_senders (sender_email, muted, updated_at) VALUES (?, ?, ?) "
            "ON CONFLICT(sender_email) DO UPDATE SET muted = excluded.muted, updated_at = excluded.updated_at "
            "WHERE excluded.updated_at >= muted_senders.updated_at",
            (sender_email, int(muted), _iso(at)))
        row = self._storage.query("SELECT muted, updated_at FROM muted_senders WHERE sender_email = ?", (sender_email,))[0]
        return row["updated_at"] == _iso(at) and bool(row["muted"]) == muted, _parse(row["updated_at"]) or _utc(at)

    def marks(self) -> dict[tuple[str, str, str], Mark]:
        rows = self._storage.query("SELECT source, thread_id, kind, active, until, updated_at FROM digest_marks")
        return {(r["source"], r["thread_id"], r["kind"]): Mark(bool(r["active"]), _parse(r["until"]), _parse(r["updated_at"]) or datetime.min.replace(tzinfo=timezone.utc))
                for r in rows}

    def muted(self) -> set[str]:
        return {r["sender_email"] for r in self._storage.query("SELECT sender_email FROM muted_senders WHERE muted = 1")}

    @staticmethod
    def _purge_marks(conn: sqlite3.Connection, now: datetime) -> int:
        return conn.execute("DELETE FROM digest_marks WHERE updated_at < ? OR (kind = 'snooze' AND (active = 0 OR until < ?))",
                            (_iso(now - MARK_MAX_AGE), _iso(now))).rowcount

    @staticmethod
    def _wipe_marks(conn: sqlite3.Connection) -> int:
        return conn.execute("DELETE FROM digest_marks").rowcount

    @staticmethod
    def _purge_mutes(conn: sqlite3.Connection, now: datetime) -> int:
        """Muted senders stay until unmuted; an unmute is kept a week (so a late, older mute cannot win), then dropped."""
        return conn.execute("DELETE FROM muted_senders WHERE muted = 0 AND updated_at < ?", (_iso(now - UNMUTE_MAX_AGE),)).rowcount

    @staticmethod
    def _wipe_mutes(conn: sqlite3.Connection) -> int:
        return conn.execute("DELETE FROM muted_senders").rowcount


def apply_marks(items: Iterable[DigestItem], marks: dict[tuple[str, str, str], Mark], muted: set[str],
                now: datetime) -> list[DigestItem]:
    """Snoozed -> hidden until the snooze ends. Muted sender -> DONE (unless the user wrote last). Replied / marked
    done -> WAITING / DONE, until a newer message arrives in the thread (then it is sorted afresh)."""
    shown = []
    for item in items:
        key = (item.source, item.id)
        snooze = marks.get((*key, "snooze"))
        if snooze and snooze.active and snooze.until and snooze.until > _utc(now):
            continue
        received = _parse(item.received_at) or _utc(now)
        update: dict[str, Any] = {}
        if item.sender_email.lower() in muted and item.urgency != "WAITING":
            update = {"urgency": "DONE", "urgency_reason": "You muted this sender"}
        latest = max((m for m in (marks.get((*key, "replied")), marks.get((*key, "done"))) if m and m.active and m.updated_at >= received),
                     key=lambda m: m.updated_at, default=None)
        if latest is not None:
            replied = latest is marks.get((*key, "replied"))
            update = {"urgency": "WAITING", "urgency_reason": "You replied"} if replied else {"urgency": "DONE", "urgency_reason": "You marked it done"}
        if update:
            update.update(suggested_reply=None, priority="low")
            item = item.model_copy(update=update)
        shown.append(item)
    return shown


def live_summary(items: list[DigestItem], status: dict[str, str]) -> str | None:
    """The spoken line when a mail account could not be read (spec 16.10 "No Silent Failures": the Watch says this
    line, so it must never be "All caught up" about mail nobody read). None keeps the usual line."""
    gone = [LABELS.get(name, name) for name, s in status.items() if s == "disconnected"]
    failed = [LABELS.get(name, name) for name, s in status.items() if s in ("error", "throttled")]
    read = any(s == "connected" for s in status.values())
    if not gone and not failed:
        return NOTHING_CONNECTED if not read and not items else None
    notes = []
    if failed:
        note = f"I couldn't check {' and '.join(failed)} just now."
        notes.append(note if read or items else note + " I'll try again soon.")
    if gone:
        one = len(gone) == 1
        notes.append(f"{' and '.join(gone)} {'is' if one else 'are'} disconnected. Reconnect {'it' if one else 'them'} on the Mac.")
    if read or items:  # the usual line about what is shown, then what could not be read
        notes.insert(0, summary_line(order_items(items)))
    return " ".join(notes)


# ---- feeds ----

class NoMailFeed:
    """DIGEST_MODE=none: no account connected. No items, the connect line, both sources "not_connected"."""

    mode = "none"

    def __init__(self, now: Callable[[], datetime], storage: Storage):
        self.now, self.storage = now, storage

    async def digest(self, device: str, force_refresh: bool = False) -> DigestResponse:
        return self.cached(device)

    def cached(self, device: str) -> DigestResponse:
        return build_digest([], self.now(), device, self.health_status(), NOTHING_CONNECTED)

    def replies_to(self, source: str, thread_id: str) -> str:
        return ""

    async def reply(self, thread_id: str, source: str, text: str) -> ReplyOutcome:
        return 404, "unknown_thread"

    def health_status(self) -> dict[str, str]:
        return {s: "not_connected" for s in SOURCES}

    def statuses(self) -> list[MailSourceStatus]:
        return [MailSourceStatus(source=s, status="not_connected") for s in SOURCES]

    async def disconnect(self, source: str) -> bool:
        return delete_token_row(self.storage, source)  # a token saved while DIGEST_MODE was another mode

    def purge_memory(self, now: datetime) -> int:
        return 0

    def clear_memory(self) -> int:
        return 0


class MockFeed:
    """DIGEST_MODE=mock (development and tests): the made-up threads of MockInbox, with the user's marks applied. Its
    spoken line starts with SAMPLE and its sources read "mock" (the iPhone shows "Sample"), so it is never taken for
    real mail."""

    mode = "mock"

    def __init__(self, inbox: MockInbox, marks: MarksStore, now: Callable[[], datetime], storage: Storage):
        self.inbox, self.marks, self.now, self.storage = inbox, marks, now, storage

    async def digest(self, device: str, force_refresh: bool = False) -> DigestResponse:
        return self.cached(device)

    def cached(self, device: str) -> DigestResponse:
        """What digest() gives, without any refresh (heart's morning claim: no mail fetch or triage on its time)."""
        now = self.now()
        items = apply_marks(self.inbox.items(), self.marks.marks(), self.marks.muted(), now)
        return build_digest(items, now, device, summary=f"{SAMPLE} {summary_line(order_items(items))}")

    def replies_to(self, source: str, thread_id: str) -> str:
        return next((i.sender_email or "" for i in self.inbox.items() if i.id == thread_id), "")

    async def reply(self, thread_id: str, source: str, text: str) -> ReplyOutcome:
        return (200, "") if self.inbox.reply(thread_id) else (404, "unknown_thread")

    def health_status(self) -> dict[str, str]:
        return {}  # /health keeps "not_connected" in mock mode

    def statuses(self) -> list[MailSourceStatus]:
        return [MailSourceStatus(source=s, status="mock") for s in SOURCES]

    async def disconnect(self, source: str) -> bool:
        return delete_token_row(self.storage, source)  # a token saved before switching to mock mode

    def purge_memory(self, now: datetime) -> int:
        return 0

    def clear_memory(self) -> int:
        return 0


@dataclass
class Triaged:
    thread: MailThread
    result: Classification

    def item(self) -> DigestItem:
        t, c = self.thread, self.result
        return DigestItem(id=t.thread_id, sender_name=t.sender_name or t.sender_email or "Unknown sender",
                          sender_email=t.sender_email, subject=t.subject or "(no subject)", snippet=t.snippet,
                          urgency=c.status, urgency_reason=c.reason,
                          suggested_reply=c.suggested_reply if c.status == "NEEDS_REPLY" else None,
                          received_at=t.received_at.isoformat(timespec="seconds"), source=t.source, priority=c.priority,
                          has_attachment=t.has_attachment, is_invite=t.is_invite,
                          sender_known=False)  # LiveFeed._stranger_rules says who is known


class LiveFeed:
    mode = "live"

    def __init__(self, sources: dict[str, MailSource], llm: OllamaTriage, marks: MarksStore, tokens: TokenStore,
                 now: Callable[[], datetime], logger: logging.Logger, wait_s: float = DIGEST_WAIT_S,
                 llm_budget_s: float = LLM_BUDGET_S, revoke_transport: httpx.AsyncBaseTransport | None = None,
                 monotonic: Callable[[], float] = time.monotonic, known: KnownSenders | None = None):
        self.sources, self.llm, self.marks, self.tokens = sources, llm, marks, tokens
        # D-59 (b): who the user has written to. None (a feed built without the store): every sender is unknown.
        self.known = known
        self._known_tried: dict[str, datetime] = {}  # the last refresh try per account, RAM only
        self.now, self.logger, self.wait_s, self.llm_budget_s = now, logger, wait_s, llm_budget_s
        self.revoke_transport, self.monotonic = revoke_transport, monotonic
        self._triaged: dict[str, list[Triaged]] = {name: [] for name in sources}
        self._llm_cache: dict[tuple[str, str, str], tuple[Classification, datetime]] = {}
        self._fetched_at: datetime | None = None
        self._task: asyncio.Task | None = None
        # Bumped by clear_memory (Delete All) and disconnect, so a refresh already running cannot refill RAM.
        self._generation = 0
        # Sends of the last REPLY_RETRY_WINDOW: (source, thread, keyed hash of the text) -> (task, started). RAM only.
        self._sends: dict[tuple[str, str, str], tuple[asyncio.Task, datetime]] = {}
        self._send_key = secrets.token_bytes(16)

    # -- digest --

    async def digest(self, device: str, force_refresh: bool = False) -> DigestResponse:
        if force_refresh or self._fetched_at is None or self.now() - self._fetched_at >= CACHE_TTL:
            await self._refresh_soon()
        return self.cached(device)

    def cached(self, device: str) -> DigestResponse:
        """The last refresh's digest, never refreshing (heart's morning claim: no fetch or triage on its time)."""
        now = self.now()
        items = apply_marks([self._stranger_rules(t) for group in self._triaged.values() for t in group],
                            self.marks.marks(), self.marks.muted(), now)
        status = self.health_status()
        summary = SYNCING if self._fetched_at is None else live_summary(items, status)
        return build_digest(items, now, device, status, summary)

    def _trusted(self, thread: MailThread) -> bool:
        """D-59: the shown sender is known. Either the newest message is the user's own (the provider's Sent label
        or folder says so, never a From header: a forged From with the user's address is a stranger's), or the user
        has written to that address AND the provider says this message's From is not forged."""
        if thread.last_sent_by_user:
            return True
        return thread.sender_authenticated and self.known is not None and self.known.known(thread.sender_email)

    def _stranger_rules(self, triaged: Triaged) -> DigestItem:
        """D-59 (b): mail from a sender who is not known keeps no model-written reply, is never high priority, and
        is marked so the spoken line leaves its subject out and the alert haptic does not count it. Looked up at
        every digest, so it follows the set as it is now."""
        item = triaged.item()
        if self._trusted(triaged.thread):
            # Their account may be broken into, or they forwarded a stranger's words: a mail that reads like orders to
            # an AI still reaches the person, with no reply drafted from it (triage.spoken_name leaves its subject out).
            planted = steers(item.sender_name, item.subject, item.snippet)
            return item.model_copy(update={"sender_known": True, **({"suggested_reply": None} if planted else {})})
        # The lead's addition to D-59 (b): a stranger's mail may still need a reply (a real new contact), but never
        # at high priority, so a fooled model cannot give it the alert or the top of the spoken line.
        priority = "medium" if item.priority == "high" else item.priority
        return item.model_copy(update={"sender_known": False, "suggested_reply": None, "priority": priority})

    async def _refresh_known(self, generation: int, never_read: bool = False) -> None:
        """Each connected account's Sent recipients, at most once a day (a failed try again after an hour): the
        first read of an account before the mail is sorted (`never_read`), the daily re-reads after it. Never
        raises; until it has worked once, every sender is unknown."""
        if self.known is None:
            return
        for name, source in self.sources.items():
            now = self.now()
            tried = self._known_tried.get(name)
            if self.tokens.status(name) != "connected" or not self.known.due(name, now):
                continue
            if never_read and self.known.refreshed_at(name) is not None:
                continue
            if tried is not None and timedelta(0) <= now - tried < RETRY_AFTER:
                continue
            self._known_tried[name] = now
            try:
                addresses = await source.sent_recipients()
            except SourceError as error:
                log_event(self.logger, "known senders: Sent folder not read", logging.WARNING, event="known_senders",
                          source=name, status="failed", error_kind=error.code, requests=source.sent_requests)
                continue
            except Exception as error:  # noqa: BLE001  (a refresh must never take the Bridge down)
                log_event(self.logger, "known senders failed", logging.ERROR, event="known_senders", source=name,
                          status="failed", error_kind=type(error).__name__)
                continue
            if generation != self._generation:  # Delete All or a disconnect meanwhile: nothing is put back
                return
            count = self.known.replace(name, addresses, now)
            log_event(self.logger, "known senders", event="known_senders", source=name, status="ok", count=count,
                      requests=source.sent_requests)

    async def _refresh_soon(self) -> None:
        """One refresh at a time; wait for it at most wait_s, then answer with what is cached."""
        loop = asyncio.get_running_loop()
        task = self._task
        if task is None or task.done() or task.get_loop() is not loop:
            task = self._task = loop.create_task(self._refresh())
        try:
            await asyncio.wait_for(asyncio.shield(task), self.wait_s)
        except asyncio.TimeoutError:
            pass

    async def _refresh(self) -> None:
        generation = self._generation
        try:
            fetched = await asyncio.gather(*(self._fetch(source) for source in self.sources.values()))
            # An account whose Sent folder was never read: read it before sorting, which depends on who is known.
            await self._refresh_known(generation, never_read=True)
            sorted_, learned = await self._classify(dict(zip(self.sources, fetched)))
            if generation == self._generation:  # a Delete All during the refresh wins: nothing is put back
                self._triaged.update(sorted_)
                self._llm_cache.update(learned)
            log_event(self.logger, "triage", event="triage", items=sum(len(g) for g in self._triaged.values()))
        except Exception as error:  # a refresh must never take the Bridge down
            log_event(self.logger, "triage failed", logging.ERROR, event="triage", error_kind=type(error).__name__)
        finally:
            self._drop_older_than(self.now() - MEMORY_MAX_AGE)  # a source that keeps failing keeps its last items: 24 h at most
            if generation == self._generation:
                self._fetched_at = self.now()
        await self._refresh_known(generation)

    def _drop_older_than(self, cutoff: datetime) -> int:
        dropped = 0
        for name, group in self._triaged.items():
            kept = [t for t in group if _utc(t.thread.received_at) >= _utc(cutoff)]
            dropped += len(group) - len(kept)
            self._triaged[name] = kept
        return dropped

    async def _fetch(self, source: MailSource) -> list[MailThread] | None:
        """New threads; [] when access is gone (its old items go too); None keeps the last ones (throttled, network)."""
        try:
            return await source.fetch()
        except (SourceNotConnected, SourceDisconnected):
            return []
        except SourceError:
            return None

    async def _classify(self, fetched: dict[str, list[MailThread] | None]) -> tuple[dict[str, list[Triaged]], dict]:
        """Rules, then the model for the rest. Returns (sorted threads per source, new model answers to cache)."""
        muted = self.marks.muted()
        now = self.now()
        started = self.monotonic()
        calls, down = 0, ""
        sorted_: dict[str, list[Triaged]] = {}
        learned: dict[tuple[str, str, str], tuple[Classification, datetime]] = {}
        for name, threads in fetched.items():
            if threads is None:
                continue
            results = []
            for thread in threads:
                result = rule_for(thread, muted, trusted=self._trusted(thread))
                key = (thread.source, thread.thread_id, thread.message_id)
                if result is None and key in self._llm_cache:
                    result = self._llm_cache[key][0]
                if result is None:
                    if down:
                        result = fallback(OFFLINE)
                    elif self.monotonic() - started > self.llm_budget_s:
                        result = fallback(OUT_OF_TIME)
                    else:
                        try:
                            calls += 1
                            result = await self.llm.classify(thread, now, wait_s=max(0.0, self.llm_budget_s - (self.monotonic() - started)))
                        except TriageLLMDown as error:
                            down, result = error.code, fallback(OFFLINE)
                        if result.by == "llm":
                            learned[key] = (result, now)
                results.append(Triaged(thread, result))
            sorted_[name] = results
        log_event(self.logger, "triage model", logging.WARNING if down else logging.INFO, event="triage_llm",
                  count=sum(len(g) for g in sorted_.values()), llm_calls=calls, error_kind=down or None)
        return sorted_, learned

    # -- reply --

    def _find(self, source: str, thread_id: str) -> MailThread | None:
        return next((t.thread for t in self._triaged.get(source, []) if t.thread.thread_id == thread_id), None)

    def replies_to(self, source: str, thread_id: str) -> str:
        """The address a thread's reply goes to as the digest shows it ("" when it is not listed)."""
        thread = self._find(source, thread_id)
        return thread.sender_email if thread is not None else ""

    async def reply(self, thread_id: str, source: str, text: str) -> ReplyOutcome:
        mail = self.sources.get(source)
        if mail is None:
            return 404, "unknown_thread"
        thread = self._find(source, thread_id)
        if thread is None and self._fetched_at is None:  # e.g. the Bridge restarted since the iPhone's digest
            await self._refresh_soon()
            thread = self._find(source, thread_id)
        if thread is None:
            return 404, "unknown_thread"
        return await self._send_once(mail, thread, text)

    async def _send_once(self, mail: MailSource, thread: MailThread, text: str) -> ReplyOutcome:
        """The iPhone gives up after 10 s and offers Retry, keeping the draft (spec 4.9). A Retry of the same text to
        the same thread within REPLY_RETRY_WINDOW shares the first send: it waits for one still running, and answers
        200 without sending again for one that went out. A failed send is forgotten, so its Retry sends."""
        now = self.now()
        self._sends = {k: v for k, v in self._sends.items() if now - v[1] < REPLY_RETRY_WINDOW}
        digest = hashlib.blake2b(text.strip().encode(), key=self._send_key, digest_size=16).hexdigest()
        key = (thread.source, thread.thread_id, digest)
        earlier = self._sends.get(key)
        if earlier is not None:
            task = earlier[0]
            running = not task.done() and task.get_loop() is asyncio.get_running_loop()
            if running or _outcome(task) == (200, ""):
                outcome = await asyncio.shield(task)
                log_event(self.logger, "reply retry: not sent twice", event="reply_retry", source=thread.source,
                          thread_id=thread.thread_id, status=outcome[0])
                return outcome
        task = asyncio.get_running_loop().create_task(self._send(mail, thread, text))
        self._sends[key] = (task, now)
        outcome = await asyncio.shield(task)  # the send finishes even if the phone hangs up
        if outcome != (200, "") and self._sends.get(key, (None,))[0] is task:
            del self._sends[key]
        return outcome

    async def _send(self, mail: MailSource, thread: MailThread, text: str) -> ReplyOutcome:
        source, thread_id = thread.source, thread.thread_id
        try:
            await mail.send_reply(thread, text)
        except SourceNotConnected:
            return 409, "source_not_connected"
        except SourceDisconnected:
            return 409, "source_disconnected"
        except SourceThrottled:
            return 503, "source_throttled"
        except SourceError as error:
            log_event(self.logger, "reply failed", logging.WARNING, event="reply_failed", source=source, thread_id=thread_id,
                      error_kind=error.code)
            return 502, "send_failed"
        self.marks.set_mark(source, thread_id, "replied", True, None, self.now())
        if self.known is not None and thread.reply is not None:
            self.known.add(source, thread.reply.to_address)  # the user has now written to them
        return 200, ""

    # -- status --

    def health_status(self) -> dict[str, str]:
        status = {name: source.status() for name, source in self.sources.items()}
        if self._fetched_at is None:
            status = {name: "syncing" if s == "connected" else s for name, s in status.items()}
        return status

    def statuses(self) -> list[MailSourceStatus]:
        health = self.health_status()
        return [MailSourceStatus(source=name, status=health[name], account_email=source.account_email() or None,
                                 last_sync=source.last_sync.isoformat(timespec="seconds") if source.last_sync else None,
                                 error=source.last_error)
                for name, source in self.sources.items()]

    async def disconnect(self, source: str) -> bool:
        record = self.tokens.load(source) if self.tokens.status(source) == "connected" else None
        if source == "gmail" and record is not None:
            await revoke_google(record.refresh_token, self.revoke_transport)
        self._generation += 1  # a refresh already running must not put this source's items back
        self._triaged[source] = []
        if self.known is not None:
            self.known.forget(source)
        self._known_tried.pop(source, None)
        return self.tokens.delete(source)

    # -- data lifecycle (spec 20.2) --

    def purge_memory(self, now: datetime) -> int:
        """The daily purge: classifications and threads older than 24 h (a source that keeps failing keeps its last
        threads), and the whole cache if it is older than that."""
        old = [k for k, (_, at) in self._llm_cache.items() if _utc(now) - _utc(at) > MEMORY_MAX_AGE]
        for key in old:
            del self._llm_cache[key]
        count = len(old) + self._drop_older_than(now - MEMORY_MAX_AGE)
        if self._fetched_at is not None and _utc(now) - _utc(self._fetched_at) > MEMORY_MAX_AGE:
            count += self.clear_memory()
        return count

    def clear_memory(self) -> int:
        count = len(self._llm_cache) + sum(len(g) for g in self._triaged.values())
        self._generation += 1
        self._llm_cache.clear()
        self._triaged = {name: [] for name in self.sources}
        self._fetched_at = None
        self._known_tried.clear()
        self._sends.clear()
        return count


Feed = NoMailFeed | MockFeed | LiveFeed


def _outcome(task: asyncio.Task) -> ReplyOutcome | None:
    """A finished send's answer; None while it runs or if it crashed."""
    if not task.done() or task.cancelled() or task.exception() is not None:
        return None
    return task.result()


def build_live_feed(ctx: AppContext, http_transport: httpx.AsyncBaseTransport | None = None,
                    ollama_transport: httpx.AsyncBaseTransport | None = None,
                    sleep: Callable[[float], Awaitable[None]] = asyncio.sleep, **feed_options: Any) -> LiveFeed:
    """Raises TokenKeyError when BRIDGE_TOKEN_KEY is missing or bad, ModelNotLocal when OLLAMA_MODEL /
    OLLAMA_BASE_URL would send mail off this PC (D-01). Transports are for tests (no network)."""
    s = ctx.settings
    problem = local_model_problem(s.ollama_base_url, s.ollama_model)
    if problem:
        raise ModelNotLocal(problem)
    tokens = TokenStore(ctx.storage, s.bridge_token_key, ctx.now)
    common = dict(now=ctx.now, logger=ctx.logger, transport=http_transport, sleep=sleep)
    sources: dict[str, MailSource] = {
        "gmail": GmailSource(tokens, GoogleRefresher(s.gmail_client_id, s.gmail_client_secret, http_transport), **common),
        "outlook": OutlookSource(tokens, MicrosoftRefresher(s.outlook_client_id, s.outlook_tenant, http_transport), **common),
    }
    llm = OllamaTriage(s.ollama_base_url, s.ollama_model, transport=ollama_transport, calls=OllamaCalls.from_settings(s),
                       talk_first=ctx.state.get("talk_first"))
    feed_options.setdefault("known", ctx.state.get("known_senders"))
    return LiveFeed(sources, llm, ctx.state["digest_marks"], tokens, ctx.now, ctx.logger, revoke_transport=http_transport, **feed_options)


def _feed(ctx: AppContext) -> Feed:
    return ctx.state["digest_feed"]


def _when(text: str | None, now: datetime) -> datetime | None:
    """The user's action time; never later than the Bridge's clock (a fast phone clock must not win forever)."""
    if text is None:
        return _utc(now)
    moment = _parse(text)
    return None if moment is None else min(moment, _utc(now))


def _bad(error: str) -> JSONResponse:
    return JSONResponse(DigestActionResponse(success=False, applied=False, error=error).model_dump(), status_code=400)


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(TOKENS_SPEC)  # in every mode, so Delete All also removes tokens saved earlier
    marks = MarksStore(ctx.storage)
    ctx.state["digest_marks"] = marks
    ctx.state["known_senders"] = KnownSenders(ctx.storage)  # in every mode, so Delete All and /export always cover it
    if ctx.settings.digest_mode == "live":
        try:
            feed: Feed = build_live_feed(ctx)
        except (TokenKeyError, ModelNotLocal) as error:
            raise RuntimeError(f"DIGEST_MODE=live cannot start: {error}") from None
    elif ctx.settings.digest_mode == "mock":
        feed = MockFeed(ctx.state["inbox"], marks, ctx.now, ctx.storage)
    else:  # "none", the default: no made-up mail outside development and tests
        feed = NoMailFeed(ctx.now, ctx.storage)
    ctx.state["digest_feed"] = feed
    # RAM caches (snippets, classifications) join the daily purge and Delete All like a table would.
    ctx.storage.register(StoreSpec("mail_cache", "", purge=lambda conn, now: _feed(ctx).purge_memory(now),
                                   wipe=lambda conn: _feed(ctx).clear_memory()))
    local = lambda moment: moment.astimezone(ctx.now().tzinfo).isoformat(timespec="seconds")  # noqa: E731

    @app.post("/digest/mute", response_model=DigestActionResponse, dependencies=ctx.authed)
    async def mute(body: MuteRequest):
        address = parseaddr(body.sender_email)[1].strip().lower()
        if address.count("@") != 1 or any(ch.isspace() for ch in address):
            return _bad("invalid_sender_email")
        at = _when(body.updated_at, ctx.now())
        if at is None:
            return _bad("invalid_updated_at")
        applied, winner = marks.set_mute(address, body.muted, at)
        log_event(ctx.logger, "digest mute", event="digest_mute", status="applied" if applied else "stale")
        return DigestActionResponse(success=True, applied=applied, updated_at=local(winner))

    @app.post("/digest/snooze", response_model=DigestActionResponse, dependencies=ctx.authed)
    async def snooze(body: SnoozeRequest):
        at = _when(body.updated_at, ctx.now())
        if at is None:
            return _bad("invalid_updated_at")
        until = at + timedelta(minutes=body.minutes) if body.minutes else None
        applied, mark = marks.set_mark(body.source, body.thread_id, "snooze", bool(body.minutes), until, at)
        log_event(ctx.logger, "digest snooze", event="digest_snooze", source=body.source, thread_id=body.thread_id,
                  status="applied" if applied else "stale")
        return DigestActionResponse(success=True, applied=applied, updated_at=local(mark.updated_at),
                                    until=local(mark.until) if mark.active and mark.until else None)

    @app.post("/digest/done", response_model=DigestActionResponse, dependencies=ctx.authed)
    async def done(body: DoneRequest):
        at = _when(body.updated_at, ctx.now())
        if at is None:
            return _bad("invalid_updated_at")
        applied, mark = marks.set_mark(body.source, body.thread_id, "done", body.done, None, at)
        log_event(ctx.logger, "digest done", event="digest_done", source=body.source, thread_id=body.thread_id,
                  status="applied" if applied else "stale")
        return DigestActionResponse(success=True, applied=applied, updated_at=local(mark.updated_at))

    @app.get("/digest/sources", response_model=MailSourcesResponse, dependencies=ctx.authed)
    async def sources():
        feed = _feed(ctx)
        return MailSourcesResponse(mode=feed.mode, sources=feed.statuses(), muted_senders=sorted(marks.muted()))

    @app.post("/digest/disconnect", response_model=DigestActionResponse, dependencies=ctx.authed)
    async def disconnect(body: DisconnectRequest):
        removed = await _feed(ctx).disconnect(body.source)
        log_event(ctx.logger, "mail disconnect", event="mail_disconnect", source=body.source, status="removed" if removed else "none")
        return DigestActionResponse(success=True, applied=removed, updated_at=local(ctx.now()))
