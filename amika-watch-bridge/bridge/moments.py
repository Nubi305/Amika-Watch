"""Heart & rituals (docs/MOMENTS.md): the morning brief, the stress check-in and the bedtime wind-down.

POST /moments/claim {id, kind, sleep_minutes?} -> {id, kind, allowed, reason, text}
GET  /moments/morning?sleep_minutes=            -> MorningBrief (the user opened it: not proactive, not counted)

The Watch decides when a moment might happen (AmikaCore Moments.swift: heart rate high while still, the first wrist
raise after quiet hours) and asks here. The count is the alerts piece's, never ours (docs/V15_DESIGN.md section 6a):
`ctx.state["scheduler"].claim_proactive(now, "moment", quiet_exempt=...)` (one kind for all), the one counter shared with
proactive alerts (2 a local day), which also says no in quiet hours and Focus. Without the scheduler the answer is no
(`no_scheduler`): missing a moment is better than a second count.

Timed work is plain functions that take `now`, so tests drive them with an injected clock:
- `morning_brief(ctx, now, sleep_minutes)`: time, last night's sleep (Health Context on only), the digest summary,
  the next event and the weather (bridge/day_context.py `brief()`, each only while its switch is on), the first approval. Through her own voice when the live client can `inject` (OpenAmika's `inject`, a note that makes
  her speak first), else the Bridge's template.
- `bedtime_winddown(ctx, now)`: the built-in scheduled task (bridge/scheduler.py `builtin-heart-bedtime`). Since
  D-62 it sends nothing (always None, no claim): the devices schedule the wind-down themselves as a local
  notification. The task stays registered so the task list and "Run now" keep answering.
- `bedtime_cron(ctx)`: the task's `cron_from`, read by the scheduler on every tick, so it follows quiet_start.
- `bedtime_due(ctx, now)` / `next_bedtime(ctx, now)`: the start minute, and the next quiet-hours start (DST-aware).

The stress check-in text is fixed (the same words as AmikaCore MomentText.stressCheckIn): never generated, never a
diagnosis (spec 18.2). Health values never reach the log (spec 16.12); sleep reaches her context only with Health
Context on (spec 2.7). Answers are kept in RAM for a day so a resent claim id is not counted twice (a resent morning
gets its brief for the time of the resend).
"""
from __future__ import annotations

import asyncio
import re
from contextlib import asynccontextmanager, suppress
from datetime import datetime, time as dtime, timedelta
from typing import Literal, Optional
from zoneinfo import ZoneInfo

from fastapi import FastAPI, Query
from pydantic import BaseModel, Field, field_validator

from .features import AppContext, add_lifespan
from .logging_setup import log_event
from .openamika import MEDICAL_NOTE
from .sanitize import UNTRUSTED_RULE, clean_untrusted, untrusted
from .storage import StoreSpec
from .triage import spoken_name

MomentKindName = Literal["morning", "stress", "bedtime"]

STRESS_TEXT = "Your heart rate has been high for a while and you've been still. Want to breathe with me for a minute?"
BEDTIME_TEXT = "Quiet hours are starting. Want to breathe with me for a minute before bed?"
BEDTIME_TASK_ID = "builtin-heart-bedtime"
BEDTIME_DEEP_LINK = "amika://moment/bedtime"  # AmikaCore MomentLink.bedtime: Breathe on the Watch, Amika tab on the iPhone
# GET /moments/morning runs the digest, then her voice: together under the iPhone's 15 s (BridgeClient.momentTimeout).
INJECT_TIMEOUT_S = 6.0
DIGEST_TIMEOUT_S = 3.0
# Opening Morning refreshes a stale forecast beside the digest, never after it, and never in a claim (docs/CONTEXT.md).
WEATHER_WAIT_S = 2.0
CLAIM_MEMORY = timedelta(hours=24)
_ID = re.compile(r"^[A-Za-z0-9-]{1,64}$")
# follow-up (docs/FOLLOW_UP.md): her memory adds "Something he told you that a friend would ask about now" when one of
# his open threads is due (amika-brain memory.py, which listens for FOLLOW_UP_ASK's "ask him about it"). The first
# sentence keeps her from making his life up when there is none: a conditional alone ("if your memory has something")
# had her borrow from her persona's examples ("a message from Lena", runs 47281690520 and 47285077225), and she told
# him her own day as his ("You walked around the block", run 47285077225), so both are said outright.
FOLLOW_UP_ASK = (" Say nothing about his life or his messages that the context and your memory do not give you: with "
                 "messages needing him 0 there are none. Your own day is yours, not his. Only when your memory gives "
                 "you something to ask him about, ask him about it, once, in your own words.")
MORNING_NOTE = ("It is morning and he just raised his wrist for the first time today. Greet him warmly and give him a "
                "short morning brief from the context, in two or three sentences." + FOLLOW_UP_ASK)
BRIEF_NOTE = ("He opened his brief on his Apple Watch. Give him a short brief from the context, in two or three "
              "sentences, fitting the time of day." + FOLLOW_UP_ASK)
MORNING_WINDOW = timedelta(hours=4)
# Her morning greeting is rendered ahead (intel-waits): a 07:00 claim can't wait for her (the slot is spent), and on
# an Intel Mac her reply takes 7-18 s (runs 47023882878, D-81). So in the AHEAD_LEAD before quiet hours end she
# writes it with all the time she needs (AHEAD_TIMEOUT_S), text only and silent, and the claim plays those words.
AHEAD_LEAD = timedelta(minutes=20)
AHEAD_TIMEOUT_S = 120.0
AHEAD_TICK_S = 60.0
AHEAD_NOTE = ("He will hear this on his Apple Watch when he first raises his wrist this morning. Greet him warmly and "
              "give him a short morning brief from the context, in two or three sentences. Do not say the clock time."
              + FOLLOW_UP_ASK)


class MomentClaim(BaseModel):
    id: str = Field(max_length=64)
    kind: MomentKindName
    sleep_minutes: Optional[int] = Field(default=None, ge=0, le=1440)

    @field_validator("id")
    @classmethod
    def _id_shape(cls, value: str) -> str:
        if not _ID.match(value):
            raise ValueError("id must be 1-64 letters, digits or dashes")
        return value


class MomentClaimResponse(BaseModel):
    id: str
    kind: MomentKindName
    allowed: bool
    reason: str  # "" when allowed; else off | not_now | cap_reached | no_scheduler
    text: str
    status: str = ""  # a morning claim: "voiced" (her words, rendered ahead) or "template"; "" for the others


class MorningBrief(BaseModel):
    text: str
    time: str
    sleep_minutes: Optional[int] = None
    needs_reply_count: int = 0
    first_item: Optional[str] = None
    first_approval: Optional[str] = None
    voiced: bool = False  # true when OpenAmika said it in her own words


# --- settings and time ---

def enabled(ctx: AppContext, kind: str) -> bool:
    settings = ctx.state.get("bridge_settings")
    return bool(getattr(settings, f"moment_{kind}_enabled", True))


def user_zone(ctx: AppContext) -> ZoneInfo:
    return ZoneInfo(ctx.settings.timezone)


def _clock(text: str | None, fallback: str) -> dtime:
    try:
        hour, minute = (int(x) for x in (text or fallback).split(":"))
        return dtime(hour, minute)
    except ValueError:
        hour, minute = (int(x) for x in fallback.split(":"))
        return dtime(hour, minute)


def _quiet(ctx: AppContext) -> tuple[bool, dtime, dtime]:
    s = ctx.state.get("bridge_settings")
    on = bool(getattr(s, "quiet_hours_enabled", True))
    return on, _clock(getattr(s, "quiet_start", None), "23:00"), _clock(getattr(s, "quiet_end", None), "07:00")


UTC = ZoneInfo("UTC")


def _local(day, at: dtime, zone: ZoneInfo) -> datetime:
    """Wall-clock `at` on `day` in `zone`, as a UTC instant. A time that doesn't exist (spring forward) moves forward
    with the jump (02:30 -> 03:30); a repeated one (fall back) is its first occurrence (fold=0).
    Everything here compares and subtracts in UTC: Python compares two datetimes of the same zone by wall clock,
    which is wrong across a fall-back night (found by test_bedtime_window_once_per_night_across_dst)."""
    return datetime.combine(day, at).replace(tzinfo=zone).astimezone(UTC)


def _starts(ctx: AppContext, now: datetime) -> list[datetime]:
    on, start, end = _quiet(ctx)
    if not on or start == end:
        return []
    zone = user_zone(ctx)
    today = now.astimezone(zone).date()
    return [_local(today + timedelta(days=d), start, zone) for d in (-2, -1, 0, 1, 2)]


def bedtime_start(ctx: AppContext, now: datetime) -> datetime | None:
    """The latest quiet-hours start at or before `now` (UTC)."""
    now = now.astimezone(UTC)
    past = [s for s in _starts(ctx, now) if s <= now]
    return max(past) if past else None


def bedtime_due(ctx: AppContext, now: datetime) -> bool:
    """True in the minute a quiet-hours start falls in (once a night, DST included)."""
    now = now.astimezone(UTC)
    return any(start <= now < start + timedelta(minutes=1) for start in _starts(ctx, now))


def bedtime_cron(ctx: AppContext) -> str:
    """The bedtime task's schedule from the user's quiet-hours start ("30 22 * * *"). On the spring-forward night a
    start that does not exist is skipped by the scheduler (D-15): no bedtime that night."""
    _, start, _ = _quiet(ctx)
    return f"{start.minute} {start.hour} * * *"


def next_bedtime(ctx: AppContext, now: datetime) -> datetime | None:
    """When the bedtime wind-down runs next: the next quiet-hours start after `now`. None with the toggle or quiet
    hours off. 24 wall-clock hours apart, so 23 or 25 real hours across a DST change."""
    if not enabled(ctx, "bedtime"):
        return None
    now = now.astimezone(UTC)
    future = [s for s in _starts(ctx, now) if s > now]
    return min(future).astimezone(user_zone(ctx)) if future else None


def spoken_time(moment: datetime) -> str:
    """'7:05am', '12pm' (the Bridge does not know the phone's 12/24h choice; the Watch's fallback does)."""
    hour12 = moment.hour % 12 or 12
    suffix = "am" if moment.hour < 12 else "pm"
    return f"{hour12}{suffix}" if moment.minute == 0 else f"{hour12}:{moment.minute:02d}{suffix}"


def sleep_text(minutes: int) -> str:
    hours, rest = divmod(minutes, 60)
    return f"{hours}h {rest:02d}m" if hours else f"{rest}m"


# --- the proactive cap (the scheduler's, never ours) ---

def claim_cap(ctx: AppContext, now: datetime, kind: str) -> bool | None:
    """The scheduler's one counter (synchronous, so atomic on the event loop). True/False is its answer (False also in
    quiet hours, unless bedtime, and in Focus); None when there is no scheduler (no answer = no moment)."""
    scheduler = ctx.state.get("scheduler")
    claim = getattr(scheduler, "claim_proactive", None)
    if claim is None:
        return None
    # private: no log line, and the row's time is the local day only (lead decision, heart review r3)
    return bool(claim(now, CLAIM_KIND, quiet_exempt=(kind == "bedtime"), private=True))


# The one kind every moment is recorded under (the scheduler's proactive_claims, its log): a stress check-in is
# health-derived ("heart rate high while still at T"), so nothing it leaves may tell it apart from a morning greeting
# or a bedtime wind-down (lead decision, reviews of 4bd540c and 7b73e91). The claim log names no kind either.
CLAIM_KIND = "moment"


# --- the morning brief ---

async def _digest(ctx: AppContext, log: bool = True):
    """`log=False` is a claim's: only the cached digest (no fetch, no triage, no log line), so a morning claim takes
    the same time and leaves the same lines as a stress claim."""
    feed = ctx.state.get("digest_feed")
    if feed is None:
        return None
    if not log:
        cached = getattr(feed, "cached", None)
        try:
            return cached("watch") if cached is not None else None
        except Exception:  # noqa: BLE001
            return None
    try:
        return await asyncio.wait_for(feed.digest("watch"), DIGEST_TIMEOUT_S)
    except Exception:  # the brief still comes without the digest  # noqa: BLE001
        if log:
            log_event(ctx.logger, "morning brief without digest", event="moment", mode="morning",
                      error_kind="digest_unavailable")
        return None


def in_morning_window(ctx: AppContext, now: datetime) -> bool:
    """The 4 hours after quiet hours end (05:00-09:00 with quiet hours off), as on the Watch (MomentPolicy)."""
    on, _, end = _quiet(ctx)
    start_clock = end if on else dtime(5, 0)
    zone = user_zone(ctx)
    now = now.astimezone(UTC)
    today = now.astimezone(zone).date()
    starts = [_local(today + timedelta(days=d), start_clock, zone) for d in (-1, 0)]
    return any(start <= now < start + MORNING_WINDOW for start in starts)


async def _day(ctx: AppContext, now: datetime, refresh: bool) -> dict:
    """The day's `parts` (her context, untrusted text labelled) and `lines` (his screen) from bridge/day_context.py.
    `refresh` (GET /moments/morning only) first lets a stale forecast be fetched, for at most WEATHER_WAIT_S; the
    fetch itself goes on and serves the next turn. A claim passes False: held values only, no await that leaves the
    Bridge, so a morning claim takes no longer than a stress claim (D-49), and it logs nothing. Never raises."""
    empty: dict = {"parts": [], "lines": []}
    day = ctx.state.get("day_context")
    if day is None:
        return empty
    if refresh:
        try:
            settings = ctx.state.get("bridge_settings")
            weather = day.weather
            if getattr(settings, "weather_enabled", False) and weather.location is not None and not weather.fresh(now):
                weather.refresh_in_background()
                running = getattr(weather, "_refreshing", None)
                if running is not None:
                    await asyncio.wait({running}, timeout=WEATHER_WAIT_S)  # a timeout leaves the fetch running
        except Exception:  # the brief still comes, with the forecast that is held or none  # noqa: BLE001
            log_event(ctx.logger, "morning brief without a fresh forecast", event="moment", mode="morning",
                      error_kind="weather_refresh_failed")
    try:
        extra = day.brief(now)
        return {"parts": [p for p in extra.get("parts", []) if p],
                "lines": [c for c in (clean_untrusted(line, 120) for line in extra.get("lines", [])) if c]}
    except Exception:  # the brief still comes without the day  # noqa: BLE001
        return empty


def _first_approval(ctx: AppContext) -> str | None:
    service = ctx.state.get("approvals")
    try:
        pending = service.pending() if service is not None else []
    except Exception:  # noqa: BLE001
        return None
    return clean_untrusted(pending[0].title, 120) if pending else None


def _mail_connected(digest) -> bool:
    """mail-truth: False when no mail account is connected, so she claims nothing about mail ("Nothing needs you")."""
    return digest is None or digest.mail_connected


async def morning_brief(ctx: AppContext, now: datetime, sleep_minutes: int | None = None, *,
                        voice: bool = True) -> MorningBrief:
    """`voice=False` (a claim: the slot is already spent, the answer can't wait) skips her inject: the template.
    A claim's brief logs nothing either, so a morning claim leaves the same lines as a stress claim."""
    local = now.astimezone(user_zone(ctx))
    when = spoken_time(local)
    sleep = sleep_minutes if (sleep_minutes is not None and ctx.state.get("health_opt_in")) else None
    if voice:
        digest, day = await asyncio.gather(_digest(ctx, log=True), _day(ctx, now, refresh=True))
    else:  # a claim: the cached digest and the held day, nothing that waits on the network
        digest, day = await _digest(ctx, log=False), await _day(ctx, now, refresh=False)
    needs = digest.needs_reply_count if digest is not None else 0
    mail = _mail_connected(digest)
    first = None
    if digest is not None:
        item = next((i for i in digest.items if i.urgency == "NEEDS_REPLY"), None)
        if item is not None:
            first = clean_untrusted(spoken_name(item, whole_name=True), 120)  # D-59 b: no subject from a stranger
    approval = _first_approval(ctx)
    morning = in_morning_window(ctx, now)
    brief = MorningBrief(text=template(when, sleep, needs, first, approval, morning=morning, lines=day["lines"], mail=mail),
                         time=local.isoformat(timespec="seconds"),
                         sleep_minutes=sleep, needs_reply_count=needs, first_item=first, first_approval=approval)
    if not voice:
        return brief
    note = MORNING_NOTE if morning else BRIEF_NOTE
    voiced = await _in_her_voice(ctx, local, sleep, needs, first, approval, note, day["parts"], mail=mail)
    if voiced:
        brief.text, brief.voiced = voiced, True
    log_event(ctx.logger, "morning brief", event="moment", mode="morning", status="voiced" if brief.voiced else "template",
              count=needs)
    return brief


def template(when: str, sleep: int | None, needs: int, first: str | None, approval: str | None, *,
             morning: bool = True, lines: list[str] | tuple = (), mail: bool = True) -> str:
    """`lines`: the day's one-liners ("Next: 3pm Lunch with Sarah", "Light rain at 3pm, 14C"), each a sentence.
    `mail=False`: no mail account is connected, so nothing is claimed about messages (mail-truth)."""
    parts = [f"{'Good morning' if morning else 'Hi'}. It's {when}."]
    if sleep is not None:
        parts.append(f"You slept {sleep_text(sleep)}.")
    if needs:
        noun = "message needs" if needs == 1 else "messages need"
        parts.append(f"{needs} {noun} you" + (f", first {first}." if first else "."))
    elif not mail:
        parts.append("No mail connected yet.")
    else:
        parts.append("Nothing needs you yet.")
    parts += [line if line.endswith((".", "!", "?")) else line + "." for line in lines if line]
    if approval:
        parts.append(f"Waiting for your OK: {approval}")
    return " ".join(parts)


def context_line(local: datetime, sleep: int | None, needs: int, first: str | None, approval: str | None,
                 day_parts: list[str] | tuple = (), mail: bool = True) -> str:
    """`day_parts`: bridge/day_context.py's parts (calendar titles already labelled UNTRUSTED there)."""
    parts = [f"time {local.isoformat(timespec='minutes')}", "he is on his Apple Watch", f"messages needing him {needs}" if mail else "no mail account connected yet"]
    if sleep is not None:
        parts.append(f"slept {sleep_text(sleep)} last night")
    outside = [x for x in (untrusted("first message waiting for him", first, 120),
                           untrusted("action waiting for his OK", approval, 120)) if x]
    line = "[Context: " + "; ".join(parts + outside + list(day_parts)) + "]"
    if outside or any("UNTRUSTED" in part for part in day_parts):
        line += " " + UNTRUSTED_RULE
    if sleep is not None:
        line += " " + MEDICAL_NOTE
    return line


async def _in_her_voice(ctx: AppContext, local: datetime, sleep, needs, first, approval,
                        note: str = "", day_parts: list[str] | tuple = (), mail: bool = True,
                        timeout_s: float = INJECT_TIMEOUT_S) -> str | None:
    """Her words through OpenAmika's `inject` (a note that makes her speak first) when the live client has it.
    `inject(text, context_line)` -> str (openamika_live.py), or an object with `.text`. None when absent, down or
    slow: the template is used."""
    inject = getattr(ctx.openamika, "inject", None)
    if inject is None or getattr(ctx.openamika, "mode", "mock") != "live":
        return None
    try:
        reply = await asyncio.wait_for(inject(note or MORNING_NOTE, context_line(local, sleep, needs, first, approval, day_parts, mail)),
                                       timeout_s)
    except Exception:  # noqa: BLE001
        log_event(ctx.logger, "morning brief: inject failed", event="moment", mode="morning", error_kind="inject_failed")
        return None
    raw = reply if isinstance(reply, str) else getattr(reply, "text", "")
    text = clean_untrusted(raw or "", 600)
    return text or None


# --- her greeting, rendered ahead ---

def morning_start(ctx: AppContext, now: datetime) -> datetime:
    """The start (UTC) of the morning window `now` is in, or of the next one: quiet hours' end (05:00 with them off)."""
    on, _, end = _quiet(ctx)
    start_clock = end if on else dtime(5, 0)
    zone = user_zone(ctx)
    now = now.astimezone(UTC)
    today = now.astimezone(zone).date()
    starts = sorted(_local(today + timedelta(days=d), start_clock, zone) for d in (-1, 0, 1))
    return next(start for start in starts if now < start + MORNING_WINDOW)


def ahead_due(ctx: AppContext, now: datetime) -> datetime | None:
    """The morning to render her greeting for, when `now` is in the AHEAD_LEAD before it starts (or inside its window,
    for a Bridge started late) and nothing is held for it yet. None otherwise."""
    if not enabled(ctx, "morning") or getattr(ctx.openamika, "mode", "mock") != "live":
        return None
    memory: ClaimMemory | None = ctx.state.get("moment_claims")
    start = morning_start(ctx, now)
    if memory is None or (memory.ahead is not None and memory.ahead[0] == start):
        return None
    return start if start - AHEAD_LEAD <= now.astimezone(UTC) < start + MORNING_WINDOW else None


async def render_ahead(ctx: AppContext, now: datetime) -> bool:
    """Her greeting for the coming morning, written now with all the time she needs, text only (no sound on the PC).
    Held in RAM with the claims (Delete All clears it). False when not due, not live, or she did not answer."""
    start = ahead_due(ctx, now)
    if start is None:
        return False
    local = start.astimezone(user_zone(ctx))
    sleep = None  # last night's sleep is the Watch's, sent with the claim; it is not known yet
    digest, day = await asyncio.gather(_digest(ctx, log=False), _day(ctx, now, refresh=True))
    needs = digest.needs_reply_count if digest is not None else 0
    first = None
    if digest is not None:
        item = next((i for i in digest.items if i.urgency == "NEEDS_REPLY"), None)
        if item is not None:
            first = clean_untrusted(spoken_name(item, whole_name=True), 120)
    text = await _in_her_voice(ctx, local, sleep, needs, first, _first_approval(ctx), AHEAD_NOTE, day["parts"],
                               mail=_mail_connected(digest), timeout_s=AHEAD_TIMEOUT_S)
    log_event(ctx.logger, "morning greeting rendered ahead", event="moment_ahead", status="voiced" if text else "template")
    if not text:
        return False
    ctx.state["moment_claims"].ahead = (start, text)
    return True


async def morning_claim_text(ctx: AppContext, now: datetime, sleep_minutes: int | None) -> tuple[str, str]:
    """A morning claim's words and status: her greeting rendered ahead for this morning ("voiced"), else the template
    with the cached digest ("template"). Nothing here waits on her brain."""
    memory: ClaimMemory | None = ctx.state.get("moment_claims")
    held = memory.ahead if memory is not None else None
    if held is not None and held[0] <= now.astimezone(UTC) < held[0] + MORNING_WINDOW:
        return held[1], "voiced"
    return (await morning_brief(ctx, now, sleep_minutes, voice=False)).text, "template"


async def ahead_loop(ctx: AppContext, sleep=asyncio.sleep) -> None:
    """Every AHEAD_TICK_S: render her greeting when it is due. Never raises (a failed try is tried on the next tick).
    The first look is one tick after start-up, so a Bridge that runs for seconds (a test) never asks her brain."""
    while True:
        await sleep(AHEAD_TICK_S)
        try:
            await render_ahead(ctx, ctx.now())
        except Exception:  # noqa: BLE001
            log_event(ctx.logger, "morning greeting rendered ahead", event="moment_ahead", status="failed")


# --- claims and the bedtime task ---

class ClaimMemory:
    """RAM only: the answer per claim id for a day, so a resend is not counted twice. Delete All clears it."""

    def __init__(self) -> None:
        self.answers: dict[str, tuple[datetime, MomentClaimResponse]] = {}
        self.inflight: dict[str, asyncio.Future] = {}  # recorded before any await: one id is never counted twice
        # Her greeting rendered ahead: (the morning window's start, UTC; her words). One morning at a time.
        self.ahead: tuple[datetime, str] | None = None

    def get(self, claim_id: str) -> MomentClaimResponse | None:
        hit = self.answers.get(claim_id)
        return hit[1] if hit else None

    def put(self, at: datetime, answer: MomentClaimResponse) -> None:
        self.answers[answer.id] = (at, answer)

    def purge(self, now: datetime) -> int:
        old = [k for k, (at, _) in self.answers.items() if now.astimezone(UTC) - at.astimezone(UTC) > CLAIM_MEMORY]
        for k in old:
            del self.answers[k]
        return len(old)

    def wipe(self) -> int:
        n = len(self.answers)
        self.answers.clear()
        self.inflight.clear()
        self.ahead = None  # it names who wrote to him
        return n


async def claim(ctx: AppContext, body: MomentClaim, now: datetime) -> MomentClaimResponse:
    if body.kind == "stress" and not ctx.state.get("health_opt_in"):
        # D-49: with Health Context off a stress check-in stays on the Watch and never reaches the Bridge. One that
        # does anyway (an old Watch or iPhone) is refused before anything is claimed, remembered or logged.
        return MomentClaimResponse(id=body.id, kind=body.kind, allowed=False, reason="off", text="")
    memory: ClaimMemory = ctx.state["moment_claims"]
    known = memory.get(body.id)
    if known is not None and known.kind == body.kind:
        if known.allowed and known.kind == "morning":
            # A resend (the Watch lost the answer, maybe an hour ago): the stored text says the time of the first
            # claim ("It's 7:05am"). The brief again for now, as a first claim builds it (cached digest, no log
            # line); the slot is not claimed again and the memory keeps the first claim (heart review r5, NB3).
            text, status = await morning_claim_text(ctx, now, body.sleep_minutes)
            return known.model_copy(update={"text": text, "status": status})
        return known
    pending = memory.inflight.get(body.id)
    if pending is not None:  # the same id, still being decided: share its answer
        answer = await asyncio.shield(pending)
        if answer.kind == body.kind:
            return answer
    future: asyncio.Future = asyncio.get_running_loop().create_future()
    memory.inflight[body.id] = future
    try:
        result = await _decide(ctx, body, now)
    except BaseException as error:
        future.set_exception(error)
        future.exception()  # retrieved: no "never retrieved" warning when nobody else waits
        raise
    finally:
        if memory.inflight.get(body.id) is future:
            del memory.inflight[body.id]
    memory.put(now, result)
    future.set_result(result)
    return result


async def _decide(ctx: AppContext, body: MomentClaim, now: datetime) -> MomentClaimResponse:

    def answer(allowed: bool, reason: str, text: str = "", status: str = "") -> MomentClaimResponse:
        return MomentClaimResponse(id=body.id, kind=body.kind, allowed=allowed, reason=reason, text=text, status=status)

    if not enabled(ctx, body.kind):
        result = answer(False, "off")
    elif body.kind == "bedtime":
        result = answer(False, "not_now")  # bedtime is the scheduler's task (bedtime_winddown), never a Watch claim
    elif (ok := claim_cap(ctx, now, body.kind)) is None:
        result = answer(False, "no_scheduler")
    elif not ok:
        result = answer(False, "cap_reached")  # the cap, quiet hours or Focus: the scheduler does not say which
    elif body.kind == "morning":  # at once: her words rendered ahead, else the template (the slot is spent)
        result = answer(True, "", *(await morning_claim_text(ctx, now, body.sleep_minutes)))
    else:
        result = answer(True, "", STRESS_TEXT)
    return result


async def bedtime_winddown(ctx: AppContext, now: datetime):
    """The built-in scheduled task `builtin-heart-bedtime`. Since D-62 it sends nothing: the wind-down is the devices'
    own local notification at quiet-hours start (the Watch's, or the iPhone's with no Watch app; AmikaCore
    BedtimeSchedule), so it comes with the PC asleep, and there is one sender. Always None: no claim on the shared
    cap, no Alert, no log line. The task stays registered, so /scheduled-tasks still lists it and "Run now" still
    answers (`nothing_to_send`) for apps that show it; a moment missed while the PC slept is never sent late."""
    return None


def register_with_scheduler(ctx: AppContext) -> bool:
    """bridge/scheduler.py's API (docs/V15_DESIGN.md section 6a): `register_builtin(BuiltinTask(...))`. False when
    the scheduler is not loaded. Called from ctx.state["after_features"], so the load order doesn't matter."""
    scheduler = ctx.state.get("scheduler")
    if scheduler is None or not hasattr(scheduler, "register_builtin"):
        return False
    try:
        from .scheduler import BuiltinTask
    except ImportError:
        return False

    async def run(local: datetime):
        return await bedtime_winddown(ctx, local)

    scheduler.register_builtin(BuiltinTask(id=BEDTIME_TASK_ID, title="Bedtime wind-down", cron=bedtime_cron(ctx),
                                           deliver="notify", run=run, cron_from=lambda: bedtime_cron(ctx)))
    return True


def register(app: FastAPI, ctx: AppContext) -> None:
    memory = ClaimMemory()
    ctx.state["moment_claims"] = memory
    # Its counts are never reported (0 in the purge and Delete All log lines and in /debug store_counts): how many
    # moments were claimed today tells a stress check-in apart (heart review r4, B3).
    ctx.storage.register(StoreSpec("moment_claims", "", purge=lambda conn, now: memory.purge(now) and 0,
                                   wipe=lambda conn: memory.wipe() and 0, count=lambda conn: 0))
    ctx.state.setdefault("after_features", []).append(lambda: register_with_scheduler(ctx))

    @asynccontextmanager
    async def ahead_job(_app: FastAPI):
        task = asyncio.create_task(ahead_loop(ctx, sleep=ctx.state.get("moments_ahead_sleep", asyncio.sleep)))
        try:
            yield
        finally:
            task.cancel()
            with suppress(asyncio.CancelledError):
                await task

    add_lifespan(app, ahead_job)

    @app.post("/moments/claim", response_model=MomentClaimResponse, dependencies=ctx.authed)
    async def post_claim(body: MomentClaim):
        return await claim(ctx, body, ctx.now())

    @app.get("/moments/morning", response_model=MorningBrief, dependencies=ctx.authed)
    async def get_morning(sleep_minutes: Optional[int] = Query(None, ge=0, le=1440)):
        return await morning_brief(ctx, ctx.now(), sleep_minutes)
