"""Alerts that reach the user when the app is closed (docs/V15_DESIGN.md section 5, steal list #1, #15; D-005).

An `Alert {kind: call | notify | passive, title, body, deep_link, category, data}` goes out through the configured
channels (`ALERT_CHANNELS`, in order):

- `app`: always kept. The iPhone fetches `GET /alerts?since=` on launch, on background refresh and on the hourly
  wake, and posts each as a local notification with the actions of its category (V15_DESIGN section 9).
- `bark`: POST to a self-hosted bark-server or the public `https://api.day.app` (docs/BARK.md). `call` uses Bark's
  `call=1` and `level=timeSensitive`. With `BARK_ENCRYPTION_KEY`, the whole payload is AES-encrypted (Bark's
  `ciphertext` + `iv`, the mode the user picks in the Bark app), so neither the Bark server nor APNs reads it. On the
  public server without a key, the title is "Amika" and the body "Amika: <kind>": no content leaves the PC.
- `apns`: the interface only. It needs a paid Apple Developer account (D-005); config refuses it with that reason,
  and `ApnsChannel.send` raises `NeedsPaidAccount`. Nothing pretends to deliver.

Quiet hours (the user's, from /settings) and the iPhone-reported Focus downgrade an alert one step: call -> notify ->
passive. Proactive alerts (she starts, nobody asked) are capped at 2 per local day; the cap is counted in the
Bridge's TIMEZONE, so a DST day or midnight never gives a third.

API for other features (heart, story, the scheduler):  `hub = ctx.state["alerts"]`
    await hub.deliver(Alert(kind="notify", title=..., body=..., proactive=True))  -> DeliveryResult (capped?)
    hub.proactive_left()  -> how many proactive alerts may still go today
Titles and bodies are cleaned (bridge/sanitize.py) and never logged.
"""
from __future__ import annotations

import base64
import json
from contextlib import suppress
import logging
import secrets
import sqlite3
import string
import uuid
from dataclasses import dataclass, field
from datetime import datetime, time, timedelta, timezone
from typing import Any, Callable, Dict, List, Literal, Optional
from zoneinfo import ZoneInfo

import httpx
from fastapi import FastAPI, Query
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from .features import AppContext
from .logging_setup import log_event
from .sanitize import clean_untrusted
from .storage import StoreSpec

KINDS = ("call", "notify", "passive")
DOWNGRADE = {"call": "notify", "notify": "passive", "passive": "passive"}
CATEGORIES = ("amika-digest-item", "amika-approval", "amika-job", "amika-idea", "amika-look")
PROACTIVE_DAILY_CAP = 2  # spec 26: "proactive spam (2 per day max, quiet hours)" is a never
RETENTION = timedelta(days=7)
FOCUS_DEFAULT = timedelta(hours=2)  # a Focus report without `until` stops counting after 2 h (a stale report must not stick)
MAX_TITLE = 80
MAX_BODY = 400
PUBLIC_BARK = "https://api.day.app"
PAID_ACCOUNT_ERROR = ("APNs, PushKit and CallKit need a paid Apple Developer account (D-005). This Bridge runs on a free "
                      "Apple ID: use ALERT_CHANNELS=app,bark instead.")
# How long a fetched alert is still worth posting (lead review of heart, 2026-12-02): a ring 30 min late is noise (the
# approval or job is still in Sparks), her notes keep 6 h, a silent passive one a day. Later than LATE_AFTER and inside
# quiet hours, the iPhone posts it passive (AmikaCore AlertPostingPolicy).
EXPIRES_AFTER = {"call": timedelta(minutes=30), "notify": timedelta(hours=6), "passive": timedelta(hours=24)}
LATE_AFTER = timedelta(minutes=10)
BARK_LEVEL = {"call": "timeSensitive", "notify": "active", "passive": "passive"}
_IV_ALPHABET = string.ascii_letters + string.digits

SCHEMA = """
CREATE TABLE IF NOT EXISTS alerts (
    id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    requested_kind TEXT NOT NULL,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    deep_link TEXT NOT NULL,
    category TEXT,
    data TEXT NOT NULL,
    proactive INTEGER NOT NULL,
    local_day TEXT NOT NULL,
    created_at TEXT NOT NULL,
    channels TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS alerts_created ON alerts (created_at);
CREATE TABLE IF NOT EXISTS proactive_claims (
    id TEXT PRIMARY KEY,
    kind TEXT NOT NULL,
    local_day TEXT NOT NULL,
    created_at TEXT NOT NULL
);
"""


class NeedsPaidAccount(Exception):
    """APNs / PushKit / CallKit: not possible on a free Apple ID (D-005)."""

    def __init__(self) -> None:
        super().__init__(PAID_ACCOUNT_ERROR)


@dataclass
class Alert:
    kind: str
    title: str
    body: str
    deep_link: str = "amika://home"
    category: Optional[str] = None
    data: Dict[str, str] = field(default_factory=dict)
    proactive: bool = False
    # Quiet hours do not lower it (heart's bedtime wind-down fires at quiet-hours start by design). Focus still does.
    quiet_exempt: bool = False


@dataclass
class DeliveryResult:
    delivered: bool
    alert_id: Optional[str]
    kind: str  # after any downgrade
    requested_kind: str
    downgraded_by: Optional[str]  # "quiet_hours" | "focus" | None
    capped: bool
    channels: Dict[str, str]
    # A proactive alert in quiet hours: not sent, no slot used (lead decision, review of v15-alerts).
    held: bool = False


class AlertOut(BaseModel):
    id: str
    kind: Literal["call", "notify", "passive"]
    requested_kind: Literal["call", "notify", "passive"]
    title: str
    body: str
    deep_link: str
    category: Optional[str]
    data: Dict[str, str]
    proactive: bool
    created_at: str
    expires_at: Optional[str] = None  # added for the lead's review: after this the iPhone posts it passive, never drops it


class AlertsResponse(BaseModel):
    alerts: List[AlertOut]
    quiet_hours: bool
    focus: bool


class FocusRequest(BaseModel):
    focus: bool
    until: Optional[str] = Field(default=None, max_length=64)


class TestAlertRequest(BaseModel):
    kind: Literal["call", "notify", "passive"] = "notify"


class ChannelStatus(BaseModel):
    name: str
    status: str  # "on" | "needs_paid_account" | "misconfigured"
    detail: str


class ChannelsResponse(BaseModel):
    channels: List[ChannelStatus]
    proactive_today: int
    proactive_cap: int


class DeliveryResponse(BaseModel):
    delivered: bool
    alert_id: Optional[str]
    kind: str
    requested_kind: str
    downgraded_by: Optional[str]
    capped: bool
    channels: Dict[str, str]


# ------------------------------------------------------------------------------------------------ Bark encryption
def bark_encrypt(plaintext: bytes, key: str, iv: str, mode: str) -> str:
    """Bark's end-to-end encryption (Bark app: Settings > Encryption): AES with the key's length (16/24/32 characters
    = AES-128/192/256), the key and IV taken as their UTF-8 bytes, result base64. CBC: PKCS7 padding, 16-character IV.
    GCM: no padding, 12-character IV, the 16-byte tag appended to the ciphertext."""
    from cryptography.hazmat.primitives import padding
    from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

    key_bytes, iv_bytes = key.encode(), iv.encode()
    if mode == "gcm":
        encryptor = Cipher(algorithms.AES(key_bytes), modes.GCM(iv_bytes)).encryptor()
        sealed = encryptor.update(plaintext) + encryptor.finalize() + encryptor.tag
    else:
        padder = padding.PKCS7(128).padder()
        padded = padder.update(plaintext) + padder.finalize()
        encryptor = Cipher(algorithms.AES(key_bytes), modes.CBC(iv_bytes)).encryptor()
        sealed = encryptor.update(padded) + encryptor.finalize()
    return base64.b64encode(sealed).decode()


def new_iv(mode: str) -> str:
    """A fresh random IV per push (Bark takes `iv` in the request), printable so the Bark app can read it."""
    return "".join(secrets.choice(_IV_ALPHABET) for _ in range(12 if mode == "gcm" else 16))


def is_public_bark(server: str) -> bool:
    """True for the public Bark service however it is spelled (review r2 B2), judged by the host httpx will dial:
    lower case, trailing dot stripped, and day.app or any subdomain of it. A host that cannot be read counts as
    public (fail safe: the content is then sent encrypted or not at all)."""
    try:
        host = httpx.URL(server.strip()).host
    except (httpx.InvalidURL, ValueError, UnicodeError):
        return True
    host = host.lower().rstrip(".")
    return not host or "%" in host or host == "day.app" or host.endswith(".day.app")


class BarkChannel:
    name = "bark"

    def __init__(self, server: str, device_key: str, encryption_key: str, encryption_mode: str,
                 transport: Callable[[], Optional[httpx.AsyncBaseTransport]], timeout_s: float = 5.0):
        self.server = server.rstrip("/")
        self.device_key = device_key
        self.encryption_key = encryption_key
        self.encryption_mode = encryption_mode
        self.transport = transport
        self.timeout_s = timeout_s

    @property
    def public(self) -> bool:
        return is_public_bark(self.server)

    def payload(self, alert_id: str, alert: Alert) -> dict[str, Any]:
        """The JSON body for bark-server's POST /push."""
        fields: dict[str, Any] = {"title": alert.title, "body": alert.body, "group": "Amika", "level": BARK_LEVEL[alert.kind],
                                  "url": alert.deep_link, "id": alert_id,
                                  # Lead decision: Bark's own history would keep every alert past Delete All and the
                                  # 7-day retention.
                                  "isArchive": "0"}
        if alert.kind == "call":
            fields["call"] = "1"
        if self.encryption_key:
            iv = new_iv(self.encryption_mode)
            plain = json.dumps(fields, ensure_ascii=False, separators=(",", ":")).encode()
            return {"device_key": self.device_key, "ciphertext": bark_encrypt(plain, self.encryption_key, iv, self.encryption_mode),
                    "iv": iv}
        if self.public:
            # The public server and APNs would read it: only that there is something, never what (D-005).
            fields = {"title": "Amika", "body": f"Amika: {alert.kind}", "group": "Amika", "level": BARK_LEVEL[alert.kind],
                      "isArchive": "0",
                      **({"call": "1"} if alert.kind == "call" else {})}
        return {"device_key": self.device_key, **fields}

    async def send(self, alert_id: str, alert: Alert) -> str:
        body = self.payload(alert_id, alert)
        try:
            async with httpx.AsyncClient(transport=self.transport(), timeout=self.timeout_s) as http:
                response = await http.post(f"{self.server}/push", json=body)
        except httpx.HTTPError:
            return "unreachable"
        if response.status_code != 200:
            return f"http_{response.status_code}"
        try:
            reply = response.json()
            ok = isinstance(reply, dict) and reply.get("code") == 200
        except ValueError:
            ok = False
        return "sent" if ok else "refused"


class ApnsChannel:
    """Where APNs (and the PushKit/CallKit call path) plug in once there is a paid Apple Developer account. Until
    then it refuses: there is no fake delivery."""

    name = "apns"

    async def send(self, alert_id: str, alert: Alert) -> str:
        raise NeedsPaidAccount()


# ------------------------------------------------------------------------------------------------ quiet hours
def _minutes(hhmm: str) -> int:
    hour, minute = hhmm.split(":")
    return int(hour) * 60 + int(minute)


def in_quiet_hours(local: datetime, enabled: bool, start: str, end: str) -> bool:
    """Spec 4.1: quiet hours, default 23:00-07:00, crossing midnight when start > end. Equal times: no window."""
    if not enabled:
        return False
    now, begin, finish = local.hour * 60 + local.minute, _minutes(start), _minutes(end)
    if begin == finish:
        return False
    return begin <= now < finish if begin < finish else (now >= begin or now < finish)


def received_stamp(value: datetime) -> str:
    return value.astimezone(timezone.utc).isoformat(timespec="microseconds")


def parse_time(text: str) -> datetime:
    value = datetime.fromisoformat(text.replace("Z", "+00:00"))
    if value.tzinfo is None:
        raise ValueError("time needs an offset")
    return value.astimezone(timezone.utc)


# ------------------------------------------------------------------------------------------------ the hub
class AlertHub:
    def __init__(self, ctx: AppContext, now: Optional[Callable[[], datetime]] = None):
        self.ctx = ctx
        self.now = now or ctx.now
        self.tz = ZoneInfo(ctx.settings.timezone)
        self.focus_until: Optional[datetime] = None
        channels = list(getattr(ctx.settings, "alert_channels", ("app",)) or ("app",))
        self.channel_names = channels
        self.channels: dict[str, Any] = {}
        if "bark" in channels:
            s = ctx.settings
            self.channels["bark"] = BarkChannel(s.bark_server, s.bark_device_key, s.bark_encryption_key, s.bark_encryption_mode,
                                                transport=lambda: ctx.state.get("alerts_transport"))
        if "apns" in channels:
            self.channels["apns"] = ApnsChannel()

    # -- state
    def local_now(self) -> datetime:
        return self.now().astimezone(self.tz)

    def quiet_now(self) -> bool:
        s = self.ctx.state.get("bridge_settings")
        if s is None:
            return in_quiet_hours(self.local_now(), True, "23:00", "07:00")
        return in_quiet_hours(self.local_now(), s.quiet_hours_enabled, s.quiet_start, s.quiet_end)

    def focus_now(self) -> bool:
        return self.focus_until is not None and self.now().astimezone(timezone.utc) < self.focus_until

    def set_focus(self, focus: bool, until: Optional[datetime]) -> None:
        now = self.now().astimezone(timezone.utc)
        self.focus_until = (until or now + FOCUS_DEFAULT) if focus else None

    def proactive_today(self) -> int:
        day = self.local_now().date().isoformat()
        return self._proactive_on(day)

    def _proactive_on(self, day: str) -> int:
        rows = self.ctx.storage.query(
            "SELECT (SELECT COUNT(*) FROM alerts WHERE proactive = 1 AND local_day = ?)"
            " + (SELECT COUNT(*) FROM proactive_claims WHERE local_day = ?) AS n", (day, day))
        return int(rows[0]["n"]) if rows else 0

    def claim_proactive(self, kind: str, now: Optional[datetime] = None, *, quiet_exempt: bool = False,
                        private: bool = False) -> bool:
        """One of the day's 2 proactive slots for something that is not an Alert sent here (a Watch moment), or that
        is sent later with proactive=False. True = counted and allowed. False = the cap is spent, or quiet hours
        (unless quiet_exempt) or Focus. Synchronous, so two claims on the event loop cannot both take the last slot.
        `private` (heart's moments, whose timing could tell a stress check-in apart: lead decision, review r3 of
        heart): no log line, and the row's created_at is the local day's start, never the time of the claim."""
        local = (now or self.now()).astimezone(self.tz)
        s = self.ctx.state.get("bridge_settings")
        quiet = in_quiet_hours(local, True, "23:00", "07:00") if s is None else \
            in_quiet_hours(local, s.quiet_hours_enabled, s.quiet_start, s.quiet_end)
        day = local.date().isoformat()
        if (quiet and not quiet_exempt) or self.focus_now() or self._proactive_on(day) >= PROACTIVE_DAILY_CAP:
            if not private:
                log_event(self.ctx.logger, "proactive claim refused", event="alert", status="refused", mode=kind[:32])
            return False
        # The day's real start (fold=0): a claim in the repeated fall-back hour (fold=1) must not move it an hour later.
        stamp = datetime.combine(local.date(), time(0), tzinfo=self.tz) if private else local
        self.ctx.storage.execute("INSERT INTO proactive_claims (id, kind, local_day, created_at) VALUES (?, ?, ?, ?)",
                                 (f"pc-{uuid.uuid4().hex[:16]}", kind[:32], day, received_stamp(stamp)))
        if not private:
            log_event(self.ctx.logger, "proactive claim", event="alert", status="claimed", mode=kind[:32])
        return True

    def proactive_left(self) -> int:
        return max(0, PROACTIVE_DAILY_CAP - self.proactive_today())

    # -- delivery
    async def deliver(self, alert: Alert) -> DeliveryResult:
        """Review of v15-alerts: everything up to the app row is synchronous (no await), so the cap check, the slot and
        the iPhone's copy happen together; no other delivery or claim can slip in. Then each channel is tried on its
        own: one failing never loses the app copy or the other channels."""
        if alert.kind not in KINDS:
            raise ValueError(f"unknown alert kind {alert.kind!r}")
        requested = alert.kind
        quiet = self.quiet_now() and not alert.quiet_exempt
        if alert.proactive and quiet:
            # Lead decision: her own turns are not sent at night and do not use a slot. A scheduled prompt task is held
            # before its inject (scheduler._make_alert), so no night turn is made at all; this catches direct alerts.
            log_event(self.ctx.logger, "proactive alert held for quiet hours", event="alert", status="held", mode=requested)
            return DeliveryResult(False, None, requested, requested, "quiet_hours", False, {}, held=True)
        if alert.proactive and self.proactive_left() <= 0:
            log_event(self.ctx.logger, "proactive alert capped", event="alert", status="capped", mode=requested)
            return DeliveryResult(False, None, requested, requested, None, True, {})
        downgraded_by = "quiet_hours" if quiet else "focus" if self.focus_now() else None
        kind = DOWNGRADE[requested] if downgraded_by else requested
        category = alert.category if alert.category in CATEGORIES else None
        clean = Alert(kind=kind, title=clean_untrusted(alert.title, MAX_TITLE) or "Amika",
                      body=clean_untrusted(alert.body, MAX_BODY),
                      deep_link=alert.deep_link if alert.deep_link.startswith("amika://") else "amika://home",
                      category=category, data={str(k)[:32]: clean_untrusted(str(v), 128) for k, v in list(alert.data.items())[:8]},
                      proactive=alert.proactive)
        alert_id = f"al-{uuid.uuid4().hex[:16]}"
        statuses: dict[str, str] = {name: ("queued" if name == "app" else "pending") for name in self.channel_names}
        # Strictly increasing, so alerts made in the same instant still page correctly with `since`.
        created = self.now()
        latest = self.ctx.storage.query("SELECT MAX(created_at) AS m FROM alerts")
        if latest and latest[0]["m"]:
            created = max(created, parse_time(latest[0]["m"]) + timedelta(microseconds=1))
        self.ctx.storage.execute(
            "INSERT INTO alerts (id, kind, requested_kind, title, body, deep_link, category, data, proactive, local_day, created_at, channels)"
            " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (alert_id, kind, requested, clean.title, clean.body, clean.deep_link, category, json.dumps(clean.data),
             int(clean.proactive), self.local_now().date().isoformat(), received_stamp(created), json.dumps(statuses)))
        for name in self.channel_names:
            if name == "app":
                continue
            channel = self.channels.get(name)
            try:
                statuses[name] = await channel.send(alert_id, clean) if channel else "off"
            except NeedsPaidAccount:
                statuses[name] = "needs_paid_account"
            except Exception as exc:  # a channel's bug or a bad reply: that channel failed, nothing else did
                statuses[name] = "error"
                log_event(self.ctx.logger, "alert channel failed", logging.WARNING, event="alert", status="error",
                          alert_id=alert_id, error_kind=type(exc).__name__)
        self.ctx.storage.execute("UPDATE alerts SET channels = ? WHERE id = ?", (json.dumps(statuses), alert_id))
        log_event(self.ctx.logger, "alert", event="alert", status="delivered", mode=kind, action=downgraded_by,
                  alert_id=alert_id, channel_status=statuses)
        return DeliveryResult(True, alert_id, kind, requested, downgraded_by, False, statuses)

    def list(self, since: Optional[datetime], limit: int) -> list[AlertOut]:
        floor = received_stamp(since) if since else ""
        rows = self.ctx.storage.query("SELECT * FROM alerts WHERE created_at > ? ORDER BY created_at, id LIMIT ?", (floor, limit))
        return [AlertOut(id=r["id"], kind=r["kind"], requested_kind=r["requested_kind"], title=r["title"], body=r["body"],
                         deep_link=r["deep_link"], category=r["category"], data=json.loads(r["data"]), proactive=bool(r["proactive"]),
                         created_at=r["created_at"],
                         expires_at=_expires_at(r)) for r in rows]

    def channel_status(self) -> list[ChannelStatus]:
        out = []
        for name in self.channel_names:
            if name == "app":
                out.append(ChannelStatus(name="app", status="on", detail="The iPhone fetches GET /alerts."))
            elif name == "bark":
                bark = self.channels["bark"]
                where = "public api.day.app" if bark.public else "self-hosted"
                how = f"encrypted ({bark.encryption_mode.upper()})" if bark.encryption_key else (
                    "not encrypted: only 'Amika: <kind>' is sent" if bark.public else "not encrypted")
                out.append(ChannelStatus(name="bark", status="on", detail=f"{where}, {how}"))
            elif name == "apns":
                out.append(ChannelStatus(name="apns", status="needs_paid_account", detail=PAID_ACCOUNT_ERROR))
        return out


def _expires_at(row: sqlite3.Row) -> str:
    """The kind's window, or the sender's own earlier `data["expires_at"]` (heart's bedtime: quiet start + 30 min)."""
    # From the kind asked for, before any quiet-hours downgrade (lead decision): a night call keeps 30 min, not 24 h.
    expires = parse_time(row["created_at"]) + EXPIRES_AFTER[row["requested_kind"]]
    own = json.loads(row["data"]).get("expires_at")
    if own:
        with suppress(ValueError, TypeError, OverflowError):  # review r2 N4: a year-9999 stamp plus 30 min
            expires = min(expires, parse_time(own))
    return received_stamp(expires)


def _purge(conn: sqlite3.Connection, now: datetime) -> int:
    cut = received_stamp(now - RETENTION)
    return conn.execute("DELETE FROM alerts WHERE created_at < ?", (cut,)).rowcount \
        + conn.execute("DELETE FROM proactive_claims WHERE created_at < ?", (cut,)).rowcount


def _wipe(conn: sqlite3.Connection) -> int:
    return conn.execute("DELETE FROM alerts").rowcount + conn.execute("DELETE FROM proactive_claims").rowcount


STORE = StoreSpec(name="alerts", schema=SCHEMA, purge=_purge, wipe=_wipe)


def _bad(field_name: str, problem: str) -> JSONResponse:
    return JSONResponse({"error": "invalid_request", "problems": [{"field": field_name, "problem": problem}]}, status_code=422)


def _result(r: DeliveryResult) -> DeliveryResponse:
    return DeliveryResponse(delivered=r.delivered, alert_id=r.alert_id, kind=r.kind, requested_kind=r.requested_kind,
                            downgraded_by=r.downgraded_by, capped=r.capped, channels=r.channels)


def register(app: FastAPI, ctx: AppContext) -> None:
    ctx.storage.register(STORE)
    hub = AlertHub(ctx)
    ctx.state["alerts"] = hub

    # OpenAmika's own proactive turns (her reflection, a helper reporting back): delivered as `notify`, capped.
    async def on_proactive(text: str) -> None:
        if text.strip():
            await hub.deliver(Alert(kind="notify", title="Amika", body=text, deep_link="amika://chat", proactive=True))

    if hasattr(ctx.openamika, "on_proactive"):
        ctx.openamika.on_proactive = on_proactive

    @app.get("/alerts", response_model=AlertsResponse, dependencies=ctx.authed)
    async def list_alerts(since: Optional[str] = Query(None, max_length=64), limit: int = Query(50, ge=1, le=200)):
        floor = None
        if since:
            try:
                floor = parse_time(since)
            except (ValueError, OverflowError):
                return _bad("since", "not an ISO time with offset")
        alerts = hub.list(floor, limit)
        log_event(ctx.logger, "alerts listed", logging.INFO, event="alerts", count=len(alerts))
        return AlertsResponse(alerts=alerts, quiet_hours=hub.quiet_now(), focus=hub.focus_now())

    @app.post("/alerts/focus", dependencies=ctx.authed)
    async def report_focus(body: FocusRequest):
        until = None
        if body.until:
            try:
                until = parse_time(body.until)
            except (ValueError, OverflowError):
                return _bad("until", "not an ISO time with offset")
        hub.set_focus(body.focus, until)
        log_event(ctx.logger, "focus reported", event="alerts", status="focus" if body.focus else "no_focus")
        return {"ok": True, "focus": hub.focus_now()}

    @app.get("/alerts/channels", response_model=ChannelsResponse, dependencies=ctx.authed)
    async def channels():
        return ChannelsResponse(channels=hub.channel_status(), proactive_today=hub.proactive_today(), proactive_cap=PROACTIVE_DAILY_CAP)

    @app.post("/alerts/test", response_model=DeliveryResponse, dependencies=ctx.authed)
    async def test_alert(body: TestAlertRequest):
        """Settings > Alerts > Send test (and docs/BARK.md): one alert of the kind asked, through every channel."""
        result = await hub.deliver(Alert(kind=body.kind, title="Amika", body=f"Test alert ({body.kind}) from your Bridge.",
                                         deep_link="amika://home"))
        return _result(result)

