"""Gmail and Outlook, read-only fetch plus confirmed replies (spec 4.9, 16.6, 17.9). REST over httpx, no SDKs.

Every request goes through an injectable httpx transport, so the tests run on hand-written fake payloads with no
network. Only metadata and the provider's short snippet are read: never a body, never an attachment.

Quota (spec 17.9). Google's per-method table lists threads.list and threads.get at 10 units each and messages.send
at 100; spec 17.9 assumed 5 per list/get (the messages.* costs). The higher figures are used here so the estimate
errs on the safe side. They were not re-checked against Google's page from this container (no network to Google).
A poll is at most GMAIL_PAGE_CAP lists + GMAIL_MAX_THREADS gets = 3*10 + 20*10 = 230 units: under the 250
units/user/second limit even if every call landed in the same second, and 24 polls a day are 5,520 of the
1,000,000,000 daily units. Outlook: at most OUTLOOK_PAGE_CAP pages per poll (+4 folder lookups, kept once they all
answered) against Graph's 10,000 requests / 10 min.

A confirmed send never waits on a 429 and is never retried after one (MailSource._request): it answers
"throttled" at once.
"""
from __future__ import annotations

import asyncio
import base64
import html
import logging
import re
import time
import unicodedata
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from email.utils import getaddresses, parseaddr, parsedate_to_datetime
from typing import Any, Awaitable, Callable
from urllib.parse import quote

import httpx

from .logging_setup import log_event
from .tokens import REFRESH_MARGIN_S, Refresher, RefreshRejected, RefreshUnavailable, TokenStore

GMAIL_API = "https://gmail.googleapis.com/gmail/v1/users/me"
GRAPH_API = "https://graph.microsoft.com/v1.0"

GMAIL_MAX_THREADS = 20  # spec 4.9 / 16.6: max 20 threads
GMAIL_PAGE_CAP = 3
GMAIL_EXCLUDED_LABELS = frozenset({"SPAM", "TRASH", "CATEGORY_PROMOTIONS"})  # spec 17.9
GMAIL_HEADERS = ("From", "To", "Cc", "Subject", "Date", "List-Unsubscribe", "Message-ID", "References",
                 "Authentication-Results")
GMAIL_AUTHSERV = "mx.google.com"  # the name Gmail's own Authentication-Results header starts with
GMAIL_UNITS = {"threads.list": 10, "threads.get": 10, "messages.send": 100}
SPEC_17_9_UNITS = {"threads.list": 5, "threads.get": 5}  # the figures spec 17.9 used
GMAIL_USER_UNITS_PER_S = 250
GMAIL_DAILY_UNITS = 1_000_000_000

GMAIL_SENT_HEADERS = ("To", "Cc", "Bcc")
GMAIL_SENT_PER_SECOND = 40  # known senders (D-59 b): 40 messages.get a second = 200 units, under 250/user/second
SENT_MAX = 200  # known senders: the newest sent messages read per account (known_senders.KNOWN_SENT_MAX)
SENT_PAGE = 100

OUTLOOK_MAX_THREADS = 20
OUTLOOK_PAGE_CAP = 3
WELL_KNOWN_FOLDERS = ("junkemail", "deleteditems", "sentitems", "inbox")
OUTLOOK_SELECT = ("id,conversationId,subject,bodyPreview,from,toRecipients,ccRecipients,receivedDateTime,hasAttachments,"
                  "isDraft,isRead,parentFolderId,internetMessageHeaders")

WINDOW = timedelta(hours=24)
MAX_BACKOFF_S = 60.0  # spec 17.9: back off 60 s; Retry-After is honoured up to this cap
_MESSAGE_ID = re.compile(r"<[^<>\s]{1,250}>")


def gmail_poll_units(lists: int, gets: int, costs: dict[str, int] = GMAIL_UNITS) -> int:
    return lists * costs["threads.list"] + gets * costs["threads.get"]


# ---- errors ----

class SourceError(Exception):
    """A source could not be read or written. `code` is a short machine word, safe to log and return."""

    def __init__(self, code: str):
        self.code = code
        super().__init__(code)


class SourceNotConnected(SourceError):
    def __init__(self) -> None:
        super().__init__("not_connected")


class SourceDisconnected(SourceError):
    def __init__(self) -> None:
        super().__init__("disconnected")


class SourceThrottled(SourceError):
    def __init__(self, retry_after_s: float):
        self.retry_after_s = retry_after_s
        super().__init__("throttled")


# ---- normalised thread ----

@dataclass
class ReplyTarget:
    """What a confirmed reply needs. The recipient is the From address the user saw, never a Reply-To header."""
    message_id: str  # provider message id (Gmail: for the thread; Outlook: the message answered)
    to_address: str
    subject: str
    rfc822_message_id: str = ""  # Gmail In-Reply-To
    references: str = ""


@dataclass
class MailThread:
    source: str
    thread_id: str  # Gmail threadId / Outlook conversationId (spec 17.9: never the subject)
    message_id: str  # newest message: the classification cache key
    sender_name: str
    sender_email: str
    subject: str
    snippet: str
    received_at: datetime  # newest message, timezone-aware
    last_from_user: bool
    list_unsubscribe: bool = False
    has_attachment: bool = False
    is_invite: bool = False
    reply: ReplyTarget | None = None
    extra: dict[str, Any] = field(default_factory=dict)
    # D-59: the shown sender's message passed the mailbox provider's check that its From is not forged
    # (from_is_authenticated). False when there is no such answer, e.g. a thread only the user wrote in.
    sender_authenticated: bool = False
    # D-59: the newest message is in the provider's Sent mail (Gmail's SENT label, Outlook's Sent Items). Stricter
    # than last_from_user, which also believes a From header on a message outside the Inbox.
    last_sent_by_user: bool = False


def _my_names(account: str, recipients: list[tuple[str, str]]) -> set[str]:
    """Words the user is called by: the first name shown for their own address, and the first part of the address."""
    names: set[str] = set()
    for name, address in recipients:
        if account and address.lower() == account and name.strip():
            names.add(name.strip().split()[0].strip("\"'").lower())
    local = account.split("@", 1)[0]
    if local:
        names.add(re.split(r"[._+-]", local)[0].lower())
    return {n for n in names if len(n) >= 3}


def group_flags(account: str, to: list[tuple[str, str]], cc: list[tuple[str, str]], subject: str, text: str) -> dict[str, bool]:
    """Spec 4.9: a message to a group needs the user only when they are named or asked. Group: two or more recipients
    (To + Cc). Named: one of their names as a word (or @name) in the subject or text. Asked: they are the only To
    recipient and the text asks a question."""
    addresses = {a.lower() for _, a in to + cc if a}
    if len(addresses) < 2:
        return {"group": False, "addressed": True}
    words = set(re.findall(r"@?([\w'-]+)", f"{subject} {text}".lower()))
    named = bool(_my_names(account, to + cc) & words)
    to_addresses = {a.lower() for _, a in to if a}
    asked = bool(account) and to_addresses == {account} and "?" in text
    return {"group": True, "addressed": named or asked}


_AUTH_COMMENT = re.compile(r"\([^()]*\)")
# Suffixes under which anyone can register a name, beyond the last label: a short bundled list, not the whole Public
# Suffix List. A domain under a suffix that is missing here is cut one label too short, which can only matter for the
# dmarc=none case and only when the provider reports a DKIM pass for that suffix itself.
_TWO_LABEL_SUFFIXES = frozenset(
    f"{second}.{top}" for top, seconds in {
        "uk": "co org ac gov ltd plc me net sch", "au": "com net org edu gov id", "nz": "co net org govt ac school",
        "jp": "co ne or ac go ad ed gr lg", "br": "com net org gov edu", "in": "co net org gen firm ind ac edu gov res",
        "za": "co org net gov ac web", "mx": "com org net gob edu", "ar": "com org net gob edu", "cn": "com net org gov edu ac",
        "tr": "com org net gov edu", "kr": "co or ne go ac re", "il": "co org net ac gov muni", "sg": "com net org edu gov per",
        "hk": "com net org edu gov idv", "tw": "com net org edu gov idv", "es": "com org nom gob edu", "pl": "com net org edu gov",
        "ru": "com net org", "ua": "com net org edu gov", "co": "com net org edu gov nom", "pe": "com net org edu gob",
        "ve": "com net org co", "cl": "gob", "ph": "com net org edu gov", "my": "com net org edu gov", "th": "co or ac go in net",
        "id": "co or ac go web net", "vn": "com net org edu gov", "eg": "com net org edu gov", "ng": "com net org edu gov",
        "ke": "co or ne go ac", "pk": "com net org edu gov", "bd": "com net org edu gov", "sa": "com net org edu gov",
    }.items() for second in seconds.split())
GRAPH_AUTHSERV_SUFFIXES = (".protection.outlook.com", ".outlook.com", ".prod.outlook.com")
_DOMAIN = re.compile(r"(?=.{4,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]{2,63}")


def organisational_domain(domain: str) -> str:
    """example.com for mail.example.com, example.co.uk for a.example.co.uk; "" for a bare suffix (com, co.uk) or
    anything that is not a domain name."""
    domain = domain.strip().lower().rstrip(".")
    if not _DOMAIN.fullmatch(domain):
        return ""
    labels = domain.split(".")
    size = 3 if ".".join(labels[-2:]) in _TWO_LABEL_SUFFIXES else 2
    return ".".join(labels[-size:]) if len(labels) >= size else ""


def _dkim_aligned(signer: str, domain: str) -> bool:
    """The signing domain is the From domain itself, or the From domain's organisational domain (example.com signing
    for mail.example.com). Never a child of it (user.example.com is someone else's on a hosting domain), never a
    public suffix."""
    return bool(organisational_domain(signer)) and (signer == domain or signer == organisational_domain(domain))


def from_is_authenticated(results: str | None, from_address: str, authserv: str | tuple[str, ...] | None = None) -> bool:
    """D-59: does the receiving provider's Authentication-Results header (RFC 8601) say the From address is real?

    True when DMARC passed for the From domain (`dmarc=pass ... header.from=<that domain>`). Where the domain
    publishes no DMARC policy (`dmarc=none ... header.from=<that domain>`, or Microsoft's `bestguesspass`), a passing
    DKIM signature whose `header.d` is the From domain or its organisational domain counts instead. Anything else
    is False: no header, no single dmarc answer, fail, a pass for another domain, a property given twice, an address
    with two @. `results` must be the provider's own header: the FIRST one of the message (a sender can put a
    forged one below it). `authserv`: a string = the header must start with exactly that name (Gmail); a tuple of
    suffixes = a header that starts with a name must end in one of them, and one that starts with no name at all is
    accepted (Exchange Online, as remembered from its documentation). The header formats, the order of headers and
    the names: real messages **not measured**."""
    address = (from_address or "").strip().lower()
    if address.count("@") != 1:
        return False
    domain = address.rsplit("@", 1)[-1]
    if not results or not organisational_domain(domain):
        return False
    text = results
    for _ in range(3):  # comments, nested a little
        text = _AUTH_COMMENT.sub(" ", text)
    parts = [p.strip() for p in text.split(";")]
    first = parts[0].split()
    named = bool(first) and "=" not in first[0]
    if isinstance(authserv, str):
        if not named or first[0].lower() != authserv:
            return False
    elif authserv is not None and named and not first[0].lower().endswith(authserv):
        return False
    if named:
        parts = parts[1:]
    methods: dict[str, list[tuple[str, dict[str, str]]]] = {}
    for part in parts:
        tokens = part.split()
        if not tokens or "=" not in tokens[0]:
            continue
        method, result = tokens[0].lower().split("=", 1)
        props: dict[str, str] = {}
        for key, _, value in (t.partition("=") for t in tokens[1:]):
            if key.lower() in props:  # a property given twice: which one did the provider mean? Neither.
                result = "invalid"
            props[key.lower()] = value.lower()
        methods.setdefault(method, []).append((result, props))
    dmarc = methods.get("dmarc", [])
    if len(dmarc) != 1:
        return False
    result, props = dmarc[0]
    if props.get("header.from", "") != domain:
        return False
    if result == "pass":
        return True
    if result in ("none", "bestguesspass"):
        return any(dkim_result == "pass" and _dkim_aligned(dkim.get("header.d", ""), domain)
                   for dkim_result, dkim in methods.get("dkim", []))
    return False


def _first_header(headers: list[dict[str, Any]] | None, name: str) -> str | None:
    """The topmost header of that name: the one the receiving server added last."""
    for header in headers or []:
        if str(header.get("name", "")).lower() == name:
            return str(header.get("value", ""))
    return None


def display_text(text: str | None, limit: int = 200) -> str:
    """For showing, not for prompts: control characters out, whitespace flattened, cut."""
    kept = "".join(ch if unicodedata.category(ch)[0] != "C" else " " for ch in (text or ""))
    kept = " ".join(kept.split())
    return kept if len(kept) <= limit else kept[: limit - 1].rstrip() + "…"


def retry_after_seconds(header: str | None, now: datetime) -> float:
    """Retry-After as seconds or an HTTP date, clamped to 1..60 s. Missing or unreadable: 60 s (spec 17.9)."""
    if not header:
        return MAX_BACKOFF_S
    value = header.strip()
    try:
        seconds = float(value)
    except ValueError:
        try:
            when = parsedate_to_datetime(value)
        except (TypeError, ValueError, IndexError):
            return MAX_BACKOFF_S
        if when.tzinfo is None:
            when = when.replace(tzinfo=timezone.utc)
        seconds = (when - now).total_seconds()
    return max(1.0, min(MAX_BACKOFF_S, seconds))


def _clean_header(value: str | None, limit: int = 300) -> str:
    """Header values from someone else's email: no CR/LF (header injection), bounded."""
    return display_text((value or "").replace("\r", " ").replace("\n", " "), limit)


def _single_address(value: str) -> str:
    address = parseaddr(value or "")[1].strip()
    if address.count("@") != 1 or any(ch.isspace() or ch in ",;<>\"'" for ch in address) or len(address) > 320:
        return ""
    return address


# ---- the shared source plumbing ----

class MailSource:
    name = ""
    label = ""

    def __init__(self, tokens: TokenStore, refresher: Refresher, now: Callable[[], datetime], logger: logging.Logger,
                 transport: httpx.AsyncBaseTransport | None = None,
                 sleep: Callable[[float], Awaitable[None]] = asyncio.sleep):
        self.tokens, self.refresher, self.now, self.logger = tokens, refresher, now, logger
        self.transport, self.sleep = transport, sleep
        self.backoff_until = 0.0  # unix seconds; no calls before this (honours Retry-After)
        self.last_error = ""
        self.last_sync: datetime | None = None
        self.requests = 0  # calls made in the last fetch or send (quota tests)
        self.sent_requests = 0  # calls made by the last sent_recipients()

    # -- status --

    def status(self) -> str:
        """connected | disconnected | not_connected | throttled | error. "connected" means the last fetch read the
        mailbox: a throttled fetch stays "throttled" after its wait is over, until a fetch succeeds."""
        token_status = self.tokens.status(self.name)
        if token_status != "connected":
            return token_status
        if self.backoff_until > self.now().timestamp() or self.last_error == "throttled":
            return "throttled"
        return "error" if self.last_error else "connected"

    def account_email(self) -> str:
        record = self.tokens.load(self.name) if self.tokens.status(self.name) == "connected" else None
        return record.account_email if record else ""

    # -- tokens --

    async def _access_token(self, force_refresh: bool = False) -> str:
        status = self.tokens.status(self.name)
        if status == "not_connected":
            raise SourceNotConnected()
        record = self.tokens.load(self.name) if status == "connected" else None
        if record is None:
            raise SourceDisconnected()
        now = self.now().timestamp()
        if force_refresh or record.expires_at - REFRESH_MARGIN_S <= now:
            try:
                record = await self.refresher.refresh(record, now)
            except RefreshRejected as rejected:
                self.tokens.set_status(self.name, "disconnected")
                log_event(self.logger, f"{self.label} token refresh refused: reconnect with python -m bridge.connect {self.name}",
                          logging.WARNING, event="token_refresh", source=self.name, status="disconnected",
                          error_kind=str(rejected))
                raise SourceDisconnected() from None
            except RefreshUnavailable as unavailable:
                raise SourceError(str(unavailable)) from None
            self.tokens.save(self.name, record)
            log_event(self.logger, "token refreshed", event="token_refresh", source=self.name, status="ok")
        return record.access_token

    # -- requests --

    def _throttled(self, response: httpx.Response) -> bool:
        return response.status_code == 429

    async def _request(self, client: httpx.AsyncClient, method: str, url: str, *, wait_on_throttle: bool = True,
                       **kwargs: Any) -> httpx.Response:
        """Bearer-authenticated call. 401 -> one refresh and retry. 429 -> wait Retry-After (<= 60 s) and retry once;
        a second 429 raises SourceThrottled and later calls are skipped until the wait is over.

        wait_on_throttle=False (a confirmed send): the first 429 raises SourceThrottled at once, without waiting or
        sending again. The iPhone gives up after 10 s and offers Retry (spec 4.9), so a send that waited out
        Retry-After would go out after the user was told it failed, and the Retry would send a second copy."""
        retried_auth = retried_throttle = False
        if self.backoff_until > self.now().timestamp():
            raise SourceThrottled(self.backoff_until - self.now().timestamp())
        token = await self._access_token()
        while True:
            self.requests += 1
            response = await client.request(method, url, headers={"Authorization": f"Bearer {token}"}, **kwargs)
            if response.status_code == 401 and not retried_auth:
                retried_auth = True
                token = await self._access_token(force_refresh=True)
                continue
            if response.status_code == 401:
                self.tokens.set_status(self.name, "disconnected")
                log_event(self.logger, f"{self.label} refused the refreshed token", logging.WARNING, event="token_refresh",
                          source=self.name, status="disconnected", error_kind="http_401")
                raise SourceDisconnected()
            if self._throttled(response):
                wait = retry_after_seconds(response.headers.get("Retry-After"), self.now())
                self.backoff_until = self.now().timestamp() + wait
                if not wait_on_throttle:
                    log_event(self.logger, f"{self.label} throttled a send; not retried", logging.WARNING,
                              event="mail_throttled", source=self.name, retry_after_s=round(wait, 1))
                    raise SourceThrottled(wait)
                log_event(self.logger, f"{self.label} throttled, retrying", logging.WARNING, event="mail_throttled",
                          source=self.name, retry_after_s=round(wait, 1))
                if retried_throttle:
                    raise SourceThrottled(wait)
                retried_throttle = True
                await self.sleep(wait)
                self.backoff_until = 0.0
                continue
            if response.status_code >= 400:
                raise SourceError(f"http_{response.status_code}")
            return response

    def _client(self) -> httpx.AsyncClient:
        return httpx.AsyncClient(transport=self.transport, timeout=20)

    async def fetch(self) -> list[MailThread]:
        """Threads with a message in the last 24 h, newest message per thread. Raises SourceError subclasses."""
        started = time.perf_counter()
        self.requests = 0
        try:
            async with self._client() as client:
                threads = await self._fetch(client)
        except SourceError as error:
            if not isinstance(error, (SourceNotConnected, SourceDisconnected)):
                self.last_error = error.code  # "throttled" included: nothing was read until a fetch succeeds
            self._log_fetch(started, 0, error.code)
            raise
        except httpx.HTTPError:
            self.last_error = "unreachable"
            self._log_fetch(started, 0, "unreachable")
            raise SourceError("unreachable") from None
        except (ValueError, KeyError, TypeError, AttributeError):
            self.last_error = "bad_answer"
            self._log_fetch(started, 0, "bad_answer")
            raise SourceError("bad_answer") from None
        self.last_error = ""
        self.last_sync = self.now()
        self._log_fetch(started, len(threads), "ok")
        return threads

    def _log_fetch(self, started: float, count: int, status: str) -> None:
        level = logging.INFO if status in ("ok", "not_connected") else logging.WARNING
        log_event(self.logger, "mail fetch", level, event="mail_fetch",
                  source=self.name, status=status, count=count, requests=self.requests,
                  duration_ms=round((time.perf_counter() - started) * 1000, 1))

    async def send_reply(self, thread: MailThread, text: str) -> None:
        if thread.reply is None or not thread.reply.to_address:
            raise SourceError("no_recipient")
        self.requests = 0
        try:
            async with self._client() as client:
                await self._send(client, thread, text)
        except SourceError:
            raise
        except httpx.HTTPError:
            raise SourceError("unreachable") from None

    async def sent_recipients(self) -> set[str]:
        """Lower-cased addresses the user's newest SENT_MAX sent messages went to (To, Cc, Bcc): headers only, never
        a body (D-59 b, known_senders.py). Raises SourceError subclasses; it does not change what status() says."""
        before = self.requests
        try:
            async with self._client() as client:
                return await self._sent_recipients(client)
        except SourceError:
            raise
        except httpx.HTTPError:
            raise SourceError("unreachable") from None
        except (ValueError, KeyError, TypeError, AttributeError):
            raise SourceError("bad_answer") from None
        finally:
            self.sent_requests, self.requests = self.requests - before, before

    async def _fetch(self, client: httpx.AsyncClient) -> list[MailThread]:
        raise NotImplementedError

    async def _sent_recipients(self, client: httpx.AsyncClient) -> set[str]:
        raise NotImplementedError

    async def _send(self, client: httpx.AsyncClient, thread: MailThread, text: str) -> None:
        raise NotImplementedError


# ---- Gmail ----

class GmailSource(MailSource):
    name, label = "gmail", "Gmail"

    def __init__(self, *args: Any, **kwargs: Any):
        super().__init__(*args, **kwargs)
        self.last_units = 0

    def _throttled(self, response: httpx.Response) -> bool:
        if response.status_code == 429:
            return True
        if response.status_code == 403:  # Gmail also signals per-user rate limits as 403
            try:
                reasons = {e.get("reason") for e in response.json()["error"]["errors"]}
            except (ValueError, KeyError, TypeError, AttributeError):
                return False
            return bool(reasons & {"rateLimitExceeded", "userRateLimitExceeded"})
        return False

    async def _fetch(self, client: httpx.AsyncClient) -> list[MailThread]:
        account = self.account_email().lower()
        tz = self.now().tzinfo or timezone.utc
        since = int((self.now() - WINDOW).timestamp())
        query = f"after:{since} -in:spam -in:trash -category:promotions"
        threads: list[MailThread] = []
        lists = gets = 0
        page_token: str | None = None
        while lists < GMAIL_PAGE_CAP and gets < GMAIL_MAX_THREADS:
            params: dict[str, Any] = {"labelIds": "INBOX", "maxResults": GMAIL_MAX_THREADS - gets, "q": query}
            if page_token:
                params["pageToken"] = page_token
            listing = (await self._request(client, "GET", f"{GMAIL_API}/threads", params=params)).json()
            lists += 1
            for entry in (listing.get("threads") or [])[: GMAIL_MAX_THREADS - gets]:
                detail = await self._request(
                    client, "GET", f"{GMAIL_API}/threads/{quote(str(entry['id']), safe='')}",
                    params=[("format", "metadata")] + [("metadataHeaders", h) for h in GMAIL_HEADERS])
                gets += 1
                thread = parse_gmail_thread(detail.json(), account, tz)
                if thread is not None:
                    threads.append(thread)
            page_token = listing.get("nextPageToken")
            if not page_token:
                break
        self.last_units = gmail_poll_units(lists, gets)
        return threads

    async def _sent_recipients(self, client: httpx.AsyncClient) -> set[str]:
        ids: list[str] = []
        page_token: str | None = None
        while len(ids) < SENT_MAX:
            params: dict[str, Any] = {"labelIds": "SENT", "maxResults": min(SENT_PAGE, SENT_MAX - len(ids))}
            if page_token:
                params["pageToken"] = page_token
            listing = (await self._request(client, "GET", f"{GMAIL_API}/messages", params=params)).json()
            ids += [str(m["id"]) for m in listing.get("messages") or []]
            page_token = listing.get("nextPageToken")
            if not page_token:
                break
        found: set[str] = set()
        for n, message_id in enumerate(ids[:SENT_MAX]):
            if n and n % GMAIL_SENT_PER_SECOND == 0:
                await self.sleep(1.0)
            detail = await self._request(
                client, "GET", f"{GMAIL_API}/messages/{quote(message_id, safe='')}",
                params=[("format", "metadata")] + [("metadataHeaders", h) for h in GMAIL_SENT_HEADERS])
            headers = _gmail_headers(detail.json())
            # One header at a time and no empty one: getaddresses answers nothing at all when one value is "".
            values = [v for v in (headers.get(h.lower(), "") for h in GMAIL_SENT_HEADERS) if v.strip()]
            for _, address in (pair for value in values for pair in getaddresses([value])):
                if address.count("@") == 1:
                    found.add(address.strip().lower())
        return found

    async def _send(self, client: httpx.AsyncClient, thread: MailThread, text: str) -> None:
        raw = build_gmail_reply(thread, text, self.account_email())
        await self._request(client, "POST", f"{GMAIL_API}/messages/send", wait_on_throttle=False,
                            json={"raw": raw, "threadId": thread.thread_id})


def _gmail_headers(message: dict[str, Any]) -> dict[str, str]:
    return {str(h.get("name", "")).lower(): str(h.get("value", "")) for h in (message.get("payload") or {}).get("headers") or []}


def _gmail_has_attachment(part: dict[str, Any]) -> bool:
    """Metadata only: a named part or an attachmentId, or a multipart/mixed message. Nothing is downloaded."""
    if part.get("filename") or (part.get("body") or {}).get("attachmentId"):
        return True
    parts = part.get("parts") or []
    if parts:
        return any(_gmail_has_attachment(p) for p in parts)
    return str(part.get("mimeType", "")).lower() == "multipart/mixed"


def parse_gmail_thread(data: dict[str, Any], account: str, tz: Any) -> MailThread | None:
    """One threads.get (format=metadata) answer -> MailThread; None for spam/trash/promotions or drafts only."""
    messages = [m for m in data.get("messages") or [] if "DRAFT" not in (m.get("labelIds") or [])]
    if not messages:
        return None
    messages.sort(key=lambda m: int(m.get("internalDate") or 0))
    latest = messages[-1]
    if set(latest.get("labelIds") or []) & GMAIL_EXCLUDED_LABELS:
        return None

    def from_user(message: dict[str, Any]) -> bool:
        """Gmail's SENT label says the user wrote it. A From header alone can be forged, so a message that came into
        the INBOX without SENT is someone else's even when it shows the user's own address (spoofing)."""
        labels = message.get("labelIds") or []
        if "SENT" in labels:
            return True
        address = parseaddr(_gmail_headers(message).get("from", ""))[1].lower()
        return bool(account) and address == account and "INBOX" not in labels

    others = [m for m in messages if not from_user(m)]
    counterpart = others[-1] if others else None
    latest_headers = _gmail_headers(latest)
    if counterpart is not None:
        name, address = parseaddr(_gmail_headers(counterpart).get("from", ""))
    else:  # a thread the user started and nobody answered yet: show who it went to
        recipients = getaddresses([latest_headers.get("to", "")])
        name, address = recipients[0] if recipients else ("", "")
    answered = counterpart or latest
    answered_headers = _gmail_headers(answered)
    subject = _clean_header(latest_headers.get("subject"))
    group = group_flags(account, getaddresses([answered_headers.get("to", "")]), getaddresses([answered_headers.get("cc", "")]),
                        subject, html.unescape(str(answered.get("snippet") or "")))
    message_id = _MESSAGE_ID.search(answered_headers.get("message-id", ""))
    references = " ".join(_MESSAGE_ID.findall(answered_headers.get("references", "")))
    authenticated = counterpart is not None and from_is_authenticated(
        _first_header((counterpart.get("payload") or {}).get("headers"), "authentication-results"), address, GMAIL_AUTHSERV)
    return MailThread(
        sender_authenticated=authenticated,
        last_sent_by_user="SENT" in (latest.get("labelIds") or []),
        source="gmail",
        thread_id=str(data.get("id") or latest.get("threadId")),
        message_id=str(latest.get("id")),
        sender_name=display_text(name or address, 80),
        sender_email=display_text(address, 320).lower(),
        subject=subject,
        snippet=display_text(html.unescape(str(latest.get("snippet") or "")), 300),
        received_at=datetime.fromtimestamp(int(latest.get("internalDate") or 0) / 1000, timezone.utc).astimezone(tz),
        last_from_user=from_user(latest),
        list_unsubscribe="list-unsubscribe" in answered_headers,
        has_attachment=any(_gmail_has_attachment(m.get("payload") or {}) for m in messages),
        reply=ReplyTarget(message_id=str(answered.get("id")), to_address=_single_address(address), subject=subject,
                          rfc822_message_id=message_id.group(0) if message_id else "", references=references),
        extra=group,
    )


def build_gmail_reply(thread: MailThread, text: str, account: str) -> str:
    """RFC 2822 reply in the thread (In-Reply-To + References), base64url for messages.send."""
    target = thread.reply
    assert target is not None
    message = EmailMessage()
    if _single_address(account):
        message["From"] = _single_address(account)
    message["To"] = target.to_address
    subject = _clean_header(target.subject) or "(no subject)"
    message["Subject"] = subject if subject.lower().startswith("re:") else f"Re: {subject}"
    if target.rfc822_message_id:
        message["In-Reply-To"] = target.rfc822_message_id
        message["References"] = " ".join(target.references.split()[-10:] + [target.rfc822_message_id])  # whole ids only
    message.set_content(text)
    return base64.urlsafe_b64encode(message.as_bytes()).decode()


# ---- Outlook (Microsoft Graph) ----

class OutlookSource(MailSource):
    name, label = "outlook", "Outlook"

    def __init__(self, *args: Any, **kwargs: Any):
        super().__init__(*args, **kwargs)
        self._folders: dict[str, str] | None = None  # well-known name -> id; kept once a lookup is complete

    async def _well_known_folders(self, client: httpx.AsyncClient) -> dict[str, str]:
        """Junk and Deleted Items are skipped, Sent Items and the Inbox tell who wrote a message. Only a complete
        lookup is kept: a failed one (5xx, network, odd answer) fails this fetch and is tried again on the next, so
        junk is never shown or sent to the model because of one bad answer. A 404 means the mailbox has no such
        folder, so nothing can be in it: that is a complete answer."""
        if self._folders is None:
            found: dict[str, str] = {}
            for name in WELL_KNOWN_FOLDERS:
                try:
                    response = await self._request(client, "GET", f"{GRAPH_API}/me/mailFolders/{name}", params={"$select": "id"})
                except SourceError as error:
                    if error.code == "http_404":
                        continue
                    raise
                data = response.json()  # not JSON: ValueError, which fetch() reports as bad_answer
                folder_id = data.get("id") if isinstance(data, dict) else None
                if not folder_id:
                    raise SourceError("bad_answer")
                found[name] = str(folder_id)
            self._folders = found
        return self._folders

    async def _fetch(self, client: httpx.AsyncClient) -> list[MailThread]:
        account = self.account_email().lower()
        tz = self.now().tzinfo or timezone.utc
        folders = await self._well_known_folders(client)
        skip = {folders[n] for n in ("junkemail", "deleteditems") if n in folders}
        since = (self.now() - WINDOW).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        url: str | None = f"{GRAPH_API}/me/messages"
        params: dict[str, str] | None = {"$filter": f"receivedDateTime ge {since}", "$orderby": "receivedDateTime desc",
                                         "$top": str(OUTLOOK_MAX_THREADS), "$select": OUTLOOK_SELECT}
        conversations: dict[str, list[dict[str, Any]]] = {}
        pages = 0
        while url and pages < OUTLOOK_PAGE_CAP:
            data = (await self._request(client, "GET", url, params=params)).json()
            pages += 1
            for message in data.get("value") or []:
                if message.get("isDraft") or message.get("parentFolderId") in skip or not message.get("conversationId"):
                    continue
                key = str(message["conversationId"])
                if key not in conversations and len(conversations) >= OUTLOOK_MAX_THREADS:
                    continue
                conversations.setdefault(key, []).append(message)
            if len(conversations) >= OUTLOOK_MAX_THREADS:
                break
            url, params = data.get("@odata.nextLink"), None
            if url and not str(url).startswith(GRAPH_API + "/"):
                url = None  # never send the bearer token anywhere but Graph
        sent_folder, inbox_folder = folders.get("sentitems", ""), folders.get("inbox", "")
        threads = [parse_outlook_conversation(key, messages, account, sent_folder, tz, inbox_folder)
                   for key, messages in conversations.items()]
        return unread_first(threads)

    async def _sent_recipients(self, client: httpx.AsyncClient) -> set[str]:
        url: str | None = f"{GRAPH_API}/me/mailFolders/sentitems/messages"
        params: dict[str, str] | None = {"$select": "toRecipients,ccRecipients,bccRecipients", "$top": str(SENT_PAGE),
                                         "$orderby": "sentDateTime desc"}
        found: set[str] = set()
        pages = 0
        while url and pages < SENT_MAX // SENT_PAGE:
            data = (await self._request(client, "GET", url, params=params)).json()
            pages += 1
            for message in data.get("value") or []:
                for kind in ("toRecipients", "ccRecipients", "bccRecipients"):
                    for entry in message.get(kind) or []:
                        address = str(((entry or {}).get("emailAddress") or {}).get("address") or "").strip().lower()
                        if address.count("@") == 1:
                            found.add(address)
            url, params = data.get("@odata.nextLink"), None
            if url and not str(url).startswith(GRAPH_API + "/"):
                url = None  # never send the bearer token anywhere but Graph
        return found

    async def _send(self, client: httpx.AsyncClient, thread: MailThread, text: str) -> None:
        target = thread.reply
        assert target is not None
        body = {"message": {"toRecipients": [{"emailAddress": {"address": target.to_address}}]}, "comment": text}
        await self._request(client, "POST", f"{GRAPH_API}/me/messages/{quote(target.message_id, safe='')}/reply",
                            wait_on_throttle=False, json=body)


def unread_first(threads: list[MailThread]) -> list[MailThread]:
    """Spec 17.9: Outlook fetches read and unread mail but lists unread first (newest first within each), so they are
    triaged first when the LLM budget runs short."""
    by_time = sorted(threads, key=lambda t: t.received_at, reverse=True)
    return sorted(by_time, key=lambda t: not t.extra.get("unread", False))


def _graph_address(entry: dict[str, Any] | None) -> tuple[str, str]:
    email = (entry or {}).get("emailAddress") or {}
    return str(email.get("name") or ""), str(email.get("address") or "")


def _is_invite(message: dict[str, Any]) -> bool:
    return (message.get("meetingMessageType") == "meetingRequest"
            or str(message.get("@odata.type", "")).endswith("eventMessageRequest"))


def parse_outlook_conversation(conversation_id: str, messages: list[dict[str, Any]], account: str, sent_folder: str,
                               tz: Any, inbox_folder: str = "") -> MailThread:
    """Graph messages of one conversation, newest first -> MailThread."""
    def from_user(message: dict[str, Any]) -> bool:
        """Sent Items says the user wrote it. A From header alone can be forged, so a message in the Inbox is
        someone else's even when it shows the user's own address (spoofing)."""
        folder = message.get("parentFolderId")
        if sent_folder and folder == sent_folder:
            return True
        address = _graph_address(message.get("from"))[1].lower()
        return bool(account) and address == account and not (inbox_folder and folder == inbox_folder)

    latest = messages[0]
    others = [m for m in messages if not from_user(m)]
    counterpart = others[0] if others else None
    if counterpart is not None:
        name, address = _graph_address(counterpart.get("from"))
    else:
        recipients = latest.get("toRecipients") or []
        name, address = _graph_address(recipients[0] if recipients else None)
    answered = counterpart or latest
    headers = {str(h.get("name", "")).lower() for h in answered.get("internetMessageHeaders") or []}
    received = datetime.fromisoformat(str(latest["receivedDateTime"]).replace("Z", "+00:00"))
    if received.tzinfo is None:
        received = received.replace(tzinfo=timezone.utc)
    subject = _clean_header(latest.get("subject"))
    last_from_user = from_user(latest)
    group = group_flags(account, [_graph_address(r) for r in answered.get("toRecipients") or []],
                        [_graph_address(r) for r in answered.get("ccRecipients") or []], subject,
                        str(answered.get("bodyPreview") or ""))
    group["unread"] = any(m.get("isRead") is False for m in others)
    authenticated = counterpart is not None and from_is_authenticated(
        _first_header(counterpart.get("internetMessageHeaders"), "authentication-results"), address,
        GRAPH_AUTHSERV_SUFFIXES)
    return MailThread(
        sender_authenticated=authenticated,
        last_sent_by_user=bool(sent_folder) and latest.get("parentFolderId") == sent_folder,
        source="outlook",
        thread_id=conversation_id,
        message_id=str(latest.get("id")),
        sender_name=display_text(name or address, 80),
        sender_email=display_text(address, 320).lower(),
        subject=subject,
        snippet=display_text(str(latest.get("bodyPreview") or ""), 300),
        received_at=received.astimezone(tz),
        last_from_user=last_from_user,
        list_unsubscribe="list-unsubscribe" in headers,
        has_attachment=any(bool(m.get("hasAttachments")) for m in messages),
        is_invite=not last_from_user and _is_invite(latest),
        reply=ReplyTarget(message_id=str(answered.get("id")), to_address=_single_address(address), subject=subject),
        extra=group,
    )
