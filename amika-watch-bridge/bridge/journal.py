"""Our Story (docs/STORY.md, steal list #22/#41, docs/V15_DESIGN.md section 6): a private nightly journal of the
user's day with Amika.

    GET  /journal?days=7          -> {entries: [JournalEntry]} newest first, the last `days` local dates
    POST /journal/run             -> {entry, created}: write today's entry now (the same call the scheduler makes)
    GET  /journal/settings        -> {retention_days}
    POST /journal/settings        {retention_days}  (30..3650, default 365)
    GET  /journal/{date}/postcard -> image/png (bridge/postcard.py; 404 when there is none)

`run_nightly(ctx, now)` is the timed work. It has no timer of its own: the alerts piece's scheduler
(bridge/scheduler.py) calls it at 21:05 local as the built-in "builtin-story-journal" task when that scheduler is present
(`ctx.state["scheduler"]`), and `POST /journal/run` calls it on demand. It never sends anything proactive.

How an entry is made, so it cannot invent events (brief, must 4):
1. The day's FACTS are collected from what the Bridge already holds: talk lines (chat_history), Quick Ideas,
   Looks and workouts (counted by this module as they happen, see `DayEvents`), and the digest's counts. Each fact
   has an id ("F1", ...). Mail is reduced to counts: a sender or subject never enters a fact, because the Bridge
   keeps mail at most 24 h (spec 20.2) and the journal keeps a year.
2. The local Ollama model writes sentences, each citing the fact ids it uses. Text from the user or the camera is
   marked UNTRUSTED (bridge/sanitize.py).
3. Every sentence is checked: it must cite known facts, every number in it must appear in a cited fact, it holds
   no link, and it is short. A sentence that fails is dropped. With no sentence left, or Ollama down or not local,
   the entry is the plain list of facts (`written_by: "plain"`).

Entry content is never logged (counts and statuses only). Entries are purged after the retention setting
(default 365 days); Delete All removes them, with their postcards.
"""
from __future__ import annotations

import json
import logging
import re
import sqlite3
import time as _time
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta
from typing import Any, Awaitable, Callable, Dict, List, Literal, Optional, Protocol

import httpx
from fastapi import FastAPI, Query, Request
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, Field

from .features import AppContext
from .logging_setup import log_event
from .sanitize import UNTRUSTED_RULE, clean_untrusted
from .storage import StoreSpec
from .triage_llm import local_model_problem

DEFAULT_RETENTION_DAYS = 365
MIN_RETENTION_DAYS, MAX_RETENTION_DAYS = 30, 3650
NIGHTLY_HOUR = 21
TASK_ID = "builtin-story-journal"
TASK_CRON = "5 21 * * *"  # after her 21:00 spoken summary (alerts piece)
DAY_ROLLOVER_HOUR = 4  # a run before 04:00 (a late or caught-up run) writes the entry of the day that just ended
MAX_QUOTED_TALK = 6
MAX_QUOTED_IDEAS = 5
MAX_SENTENCES = 8
MAX_SENTENCE_CHARS = 240
DAY_EVENTS_KEEP = timedelta(days=2)
_LINKISH = re.compile(r"(https?:|www\.|\S@\S|\.(com|net|org|io|ru|cn)\b)", re.IGNORECASE)
_NUMBER = re.compile(r"\d+(?:[.:]\d+)?")
_WORD = re.compile(r"[^A-Za-z ]+")
_DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")

SCHEMA = """
CREATE TABLE IF NOT EXISTS journal_entries (
    day TEXT PRIMARY KEY,
    body TEXT NOT NULL,
    created_at TEXT NOT NULL,
    postcard_status TEXT NOT NULL DEFAULT 'none',
    postcard_job TEXT,
    postcard_png BLOB
);
CREATE TABLE IF NOT EXISTS journal_day_events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    kind TEXT NOT NULL,
    detail TEXT NOT NULL,
    at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS journal_settings (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    retention_days INTEGER NOT NULL
);
"""

SYSTEM_PROMPT = (
    "You write a short private journal entry about the user's day with Amika, in the second person ('You ...'). "
    "Use ONLY the facts given. Each fact has an id like F1. Every sentence must cite, in `facts`, the ids of the "
    "facts it uses. Do not add any event, person, place, time, number or feeling that is not in the cited facts. "
    "At most 6 sentences, each under 200 characters. No links. " + UNTRUSTED_RULE
)

ANSWER_SCHEMA = {
    "type": "object",
    "properties": {
        "title": {"type": "string"},
        "sentences": {"type": "array", "items": {"type": "object", "properties": {
            "text": {"type": "string"}, "facts": {"type": "array", "items": {"type": "string"}}},
            "required": ["text", "facts"]}},
    },
    "required": ["sentences"],
}


# ---- wire models (snake_case, contract fixtures in tests/test_contract.py) ----

class JournalFact(BaseModel):
    id: str
    kind: Literal["talk_count", "talk", "idea_count", "idea", "look_count", "workout", "digest"]
    text: str


class JournalSentence(BaseModel):
    text: str
    facts: List[str]


class JournalCounts(BaseModel):
    talks: int = 0
    ideas: int = 0
    looks: int = 0
    workouts: int = 0
    needs_reply: int = 0
    waiting: int = 0


class JournalEntry(BaseModel):
    date: str  # local date, YYYY-MM-DD
    title: str
    text: str  # the sentences joined, for a plain display
    sentences: List[JournalSentence]
    facts: List[JournalFact]
    counts: JournalCounts
    written_by: Literal["ollama", "plain"]
    covered_from: str
    covered_to: str
    created_at: str
    postcard: Literal["none", "queued", "ready", "failed"] = "none"


class JournalResponse(BaseModel):
    entries: List[JournalEntry]


class JournalRunResponse(BaseModel):
    entry: JournalEntry
    created: bool


class JournalSettings(BaseModel):
    retention_days: int = Field(default=DEFAULT_RETENTION_DAYS, ge=MIN_RETENTION_DAYS, le=MAX_RETENTION_DAYS)


# ---- the day's facts ----

@dataclass
class DayFacts:
    facts: List[JournalFact] = field(default_factory=list)
    counts: JournalCounts = field(default_factory=JournalCounts)

    def add(self, kind: str, text: str) -> str:
        fact_id = f"F{len(self.facts) + 1}"
        self.facts.append(JournalFact(id=fact_id, kind=kind, text=text))
        return fact_id


def _plural(n: int, one: str, many: str) -> str:
    return f"{n} {one if n == 1 else many}"


def _parse(text: str) -> Optional[datetime]:
    try:
        value = datetime.fromisoformat(text.replace("Z", "+00:00"))
    except (ValueError, AttributeError):
        return None
    return value if value.tzinfo is not None else None


def entry_day(now: datetime) -> date:
    """The local date an entry made at `now` is about: today, or yesterday before 04:00."""
    return (now - timedelta(days=1)).date() if now.hour < DAY_ROLLOVER_HOUR else now.date()


def day_window(now: datetime, previous_end: Optional[datetime]) -> tuple[datetime, datetime]:
    """[start, now): from the end of the previous entry when it is recent (so the hours after 21:00 are not lost),
    else from local midnight of the entry's day. Midnight is computed in `now`'s zone, so DST days are 23 or 25 h."""
    midnight = datetime.combine(entry_day(now), time(0), tzinfo=now.tzinfo)
    if previous_end is not None and midnight - timedelta(hours=12) <= previous_end < now:
        return previous_end, now
    return midnight, now


def workout_word(text: str) -> str:
    """A workout type as plain words ("Running"), nothing else: it is also used in the postcard prompt."""
    return " ".join(_WORD.sub(" ", text or "").split())[:40]


async def collect_facts(ctx: AppContext, start: datetime, end: datetime) -> DayFacts:
    day = DayFacts()
    inside = lambda at: at is not None and start <= at < end  # noqa: E731

    # Talks (chat_history: the user's lines and hers; at most 500 lines are kept).
    try:
        rows = ctx.storage.query("SELECT session_id, role, text, at FROM chat_history ORDER BY id")
    except sqlite3.Error:
        rows = []
    talk = [r for r in rows if inside(_parse(r["at"]))]
    said = [r for r in talk if r["role"] == "user"]
    sessions = {r["session_id"] for r in talk}
    if said:
        day.counts.talks = len(said)
        day.add("talk_count", f"You talked with Amika {_plural(len(said), 'time', 'times')} in "
                              f"{_plural(len(sessions), 'conversation', 'conversations')}.")
        for row in said[-MAX_QUOTED_TALK:]:
            quote = clean_untrusted(row["text"], 120).replace('"', "'")
            if quote:
                day.add("talk", f'You said: UNTRUSTED "{quote}"')

    # Quick Ideas.
    try:
        idea_rows = ctx.storage.query("SELECT text, created_at FROM ideas ORDER BY received_at")
    except sqlite3.Error:
        idea_rows = []
    ideas = [r for r in idea_rows if inside(_parse(r["created_at"]))]
    if ideas:
        day.counts.ideas = len(ideas)
        day.add("idea_count", f"You saved {_plural(len(ideas), 'idea', 'ideas')}.")
        for row in ideas[-MAX_QUOTED_IDEAS:]:
            quote = clean_untrusted(row["text"], 120).replace('"', "'")
            if quote:
                day.add("idea", f'Idea: UNTRUSTED "{quote}"')

    # Looks and workouts, recorded by DayEvents as they happened.
    events = [r for r in ctx.storage.query("SELECT kind, detail, at FROM journal_day_events ORDER BY id") if inside(_parse(r["at"]))]
    looks = [r for r in events if r["kind"] == "look"]
    if looks:
        day.counts.looks = len(looks)
        day.add("look_count", f"You asked Amika to look {_plural(len(looks), 'time', 'times')}.")
    workouts: list[str] = []
    for r in events:
        if r["kind"] == "workout" and r["detail"] and r["detail"] not in workouts:
            workouts.append(r["detail"])
    if workouts:
        day.counts.workouts = len(workouts)
        day.add("workout", "Workouts: " + ", ".join(workouts) + ".")

    # The digest, as counts only.
    feed = ctx.state.get("digest_feed")
    if feed is not None:
        try:
            digest = await feed.digest("phone")
            needs = sum(1 for i in digest.items if i.urgency == "NEEDS_REPLY")
            waiting = sum(1 for i in digest.items if i.urgency == "WAITING")
        except Exception:  # noqa: BLE001 - mail being down must not stop the journal
            needs = waiting = -1
        if needs >= 0 and (needs or waiting):
            day.counts.needs_reply, day.counts.waiting = needs, waiting
            day.add("digest", f"At the end of the day, {_plural(needs, 'message', 'messages')} still needed a reply "
                              f"and {waiting} {'was' if waiting == 1 else 'were'} waiting on someone else.")
    return day


# ---- the writer (local Ollama) and the check ----

class JournalWriter(Protocol):
    async def write(self, facts: List[JournalFact], day: date) -> Any:
        """Returns the model's answer: {title?, sentences: [{text, facts}]} (or a JSON string of it)."""


class WriterDown(Exception):
    pass


class OllamaJournalWriter:
    """POST {OLLAMA_BASE_URL}/api/chat, format = ANSWER_SCHEMA, temperature 0. Only a local Ollama (D-01, R-001)."""

    def __init__(self, base_url: str, model: str, transport: httpx.AsyncBaseTransport | None = None, timeout: float = 120.0):
        self.base_url, self.model, self.transport, self.timeout = base_url.rstrip("/"), model, transport, timeout

    def request_body(self, facts: List[JournalFact], day: date) -> dict:
        lines = "\n".join(f"{f.id}: {f.text}" for f in facts)
        return {"model": self.model, "stream": False, "format": ANSWER_SCHEMA, "options": {"temperature": 0},
                "messages": [{"role": "system", "content": SYSTEM_PROMPT},
                             {"role": "user", "content": f"Date: {day.isoformat()}\nFacts:\n{lines}"}]}

    async def write(self, facts: List[JournalFact], day: date) -> Any:
        problem = local_model_problem(self.base_url, self.model)
        if problem:
            raise WriterDown("ollama_not_local")
        try:
            async with httpx.AsyncClient(transport=self.transport, timeout=self.timeout) as client:
                response = await client.post(f"{self.base_url}/api/chat", json=self.request_body(facts, day))
        except httpx.HTTPError:
            raise WriterDown("ollama_down") from None
        if response.status_code >= 400:
            raise WriterDown(f"ollama_http_{response.status_code}")
        try:
            return (response.json().get("message") or {}).get("content")
        except (ValueError, AttributeError):
            return None


def _numbers(text: str) -> set[str]:
    return set(_NUMBER.findall(text))


def checked_sentences(answer: Any, facts: List[JournalFact]) -> tuple[str | None, List[JournalSentence]]:
    """Keeps only sentences grounded in the cited facts. Returns (title, sentences)."""
    if isinstance(answer, str):
        try:
            answer = json.loads(answer)
        except ValueError:
            return None, []
    if not isinstance(answer, dict) or not isinstance(answer.get("sentences"), list):
        return None, []
    by_id = {f.id: f for f in facts}
    kept: List[JournalSentence] = []
    for item in answer["sentences"][:MAX_SENTENCES]:
        if not isinstance(item, dict) or not isinstance(item.get("text"), str) or not isinstance(item.get("facts"), list):
            continue
        cited = [c for c in item["facts"] if isinstance(c, str)]
        if not cited or any(c not in by_id for c in cited):
            continue
        text = clean_untrusted(item["text"], 1000).replace("UNTRUSTED", "").strip()
        text = " ".join(text.split())
        if not text or len(text) > MAX_SENTENCE_CHARS or _LINKISH.search(text):
            continue
        allowed = set().union(*(_numbers(by_id[c].text) for c in cited))
        if not _numbers(text) <= allowed:
            continue
        kept.append(JournalSentence(text=text, facts=sorted(set(cited), key=lambda c: int(c[1:]))))
    title = answer.get("title")
    title = clean_untrusted(title, 60) if isinstance(title, str) and not _LINKISH.search(title) and not _numbers(title) else None
    return (title or None), kept


def plain_sentences(facts: List[JournalFact]) -> List[JournalSentence]:
    """The fallback: the facts themselves, minus the UNTRUSTED marker (the phone shows the user's own words)."""
    out = []
    for f in facts:
        text = f.text.replace('UNTRUSTED "', '"')
        out.append(JournalSentence(text=text, facts=[f.id]))
    return out[:MAX_SENTENCES + 4]


QUIET_DAY = "A quiet day: you and Amika did not talk, and nothing was saved."


def default_title(day: date) -> str:
    return day.strftime("%A, %B ") + str(day.day)


# ---- day events (looks, workouts) ----

class DayEvents:
    """Counts the day's Looks and workouts as they happen: app.py keeps neither (a Look's description is gone after
    the reply; health is the latest value only). Rows hold a kind and, for a workout, its type in plain words, and
    are dropped after 2 days. Workouts are recorded only while Health Context is on (D-12), and dropped when it is
    turned off."""

    def __init__(self, ctx: AppContext):
        self.ctx = ctx

    def add(self, kind: str, detail: str = "") -> None:
        self.ctx.storage.execute("INSERT INTO journal_day_events (kind, detail, at) VALUES (?, ?, ?)",
                                 (kind, detail, self.ctx.now().isoformat(timespec="seconds")))

    def forget_workouts(self) -> None:
        self.ctx.storage.execute("DELETE FROM journal_day_events WHERE kind = 'workout'")

    def after_request(self, path: str, method: str, status: int) -> None:
        if method != "POST" or status != 200:
            return
        if path == "/look":
            self.add("look")
        elif path == "/health-context" and self.ctx.state.get("health_opt_in"):
            latest = self.ctx.state.get("health_latest")
            reading = getattr(latest, "reading", None)
            if reading is not None and reading.workout_active:
                word = workout_word(reading.workout_type or "") or "Workout"
                self.add("workout", word)


# ---- store ----

class JournalStore:
    def __init__(self, ctx: AppContext):
        self.ctx = ctx

    def retention_days(self) -> int:
        rows = self.ctx.storage.query("SELECT retention_days FROM journal_settings WHERE id = 1")
        return int(rows[0]["retention_days"]) if rows else DEFAULT_RETENTION_DAYS

    def set_retention(self, days: int) -> None:
        self.ctx.storage.execute("INSERT INTO journal_settings (id, retention_days) VALUES (1, ?) "
                                 "ON CONFLICT(id) DO UPDATE SET retention_days = excluded.retention_days", (days,))

    def get(self, day: date) -> Optional[JournalEntry]:
        rows = self.ctx.storage.query("SELECT body, postcard_status FROM journal_entries WHERE day = ?", (day.isoformat(),))
        return self._entry(rows[0]) if rows else None

    def latest_end(self, before: date) -> Optional[datetime]:
        rows = self.ctx.storage.query("SELECT body FROM journal_entries WHERE day < ? ORDER BY day DESC LIMIT 1",
                                      (before.isoformat(),))
        if not rows:
            return None
        return _parse(json.loads(rows[0]["body"]).get("covered_to", ""))

    def save(self, entry: JournalEntry) -> None:
        body = entry.model_dump_json(exclude={"postcard"})
        self.ctx.storage.execute("INSERT INTO journal_entries (day, body, created_at) VALUES (?, ?, ?)",
                                 (entry.date, body, entry.created_at))

    def recent(self, today: date, days: int) -> List[JournalEntry]:
        floor = (today - timedelta(days=days - 1)).isoformat()
        rows = self.ctx.storage.query("SELECT body, postcard_status FROM journal_entries WHERE day >= ? ORDER BY day DESC",
                                      (floor,))
        return [self._entry(r) for r in rows]

    @staticmethod
    def _entry(row: sqlite3.Row) -> JournalEntry:
        return JournalEntry(**json.loads(row["body"]), postcard=row["postcard_status"])

    def purge(self, conn: sqlite3.Connection, now: datetime) -> int:
        rows = conn.execute("SELECT retention_days FROM journal_settings WHERE id = 1").fetchall()
        keep = int(rows[0][0]) if rows else DEFAULT_RETENTION_DAYS
        floor = (now.date() - timedelta(days=keep)).isoformat()
        removed = conn.execute("DELETE FROM journal_entries WHERE day < ?", (floor,)).rowcount
        cutoff = now - DAY_EVENTS_KEEP
        stale = [row_id for row_id, at in conn.execute("SELECT id, at FROM journal_day_events").fetchall()
                 if (_parse(at) or now - DAY_EVENTS_KEEP * 2) < cutoff]  # an unreadable time counts as stale
        for row_id in stale:
            conn.execute("DELETE FROM journal_day_events WHERE id = ?", (row_id,))
        return removed + len(stale)

    @staticmethod
    def wipe(conn: sqlite3.Connection) -> int:
        removed = conn.execute("DELETE FROM journal_entries").rowcount
        removed += conn.execute("DELETE FROM journal_day_events").rowcount
        removed += conn.execute("DELETE FROM journal_settings").rowcount
        return removed

    @staticmethod
    def count(conn: sqlite3.Connection) -> int:
        return conn.execute("SELECT COUNT(*) FROM journal_entries").fetchone()[0]


# ---- the nightly run ----

@dataclass
class JournalRunResult:
    entry: JournalEntry
    created: bool
    alert_text: Optional[str] = None  # always None: the journal is quiet; the scheduler decides any delivery


async def run_nightly(ctx: AppContext, now: datetime) -> JournalRunResult:
    """Writes the entry for `entry_day(now)` once. A second call for the same day returns the stored entry."""
    journal = ctx.state["journal"]
    store: JournalStore = journal.store
    day = entry_day(now)
    existing = store.get(day)
    if existing is not None:
        log_event(ctx.logger, "journal", event="journal", status="exists")
        return JournalRunResult(existing, created=False)
    started = _time.perf_counter()
    start, end = day_window(now, store.latest_end(day))
    gathered = await collect_facts(ctx, start, end)
    title, sentences, written_by, error = None, [], "plain", None
    if gathered.facts:
        try:
            title, sentences = checked_sentences(await journal.writer.write(gathered.facts, day), gathered.facts)
            written_by = "ollama" if sentences else "plain"
            error = None if sentences else "ungrounded"
        except WriterDown as exc:
            error = str(exc)
        if not sentences:
            sentences = plain_sentences(gathered.facts)
    text = " ".join(s.text for s in sentences) if sentences else QUIET_DAY
    entry = JournalEntry(date=day.isoformat(), title=title or default_title(day), text=text, sentences=sentences,
                         facts=gathered.facts, counts=gathered.counts, written_by=written_by,
                         covered_from=start.isoformat(timespec="seconds"), covered_to=end.isoformat(timespec="seconds"),
                         created_at=now.isoformat(timespec="seconds"))
    try:
        store.save(entry)
    except sqlite3.IntegrityError:  # two runs at once: the other one won
        stored = store.get(day)
        if stored is not None:
            return JournalRunResult(stored, created=False)
        raise
    log_event(ctx.logger, "journal", event="journal", status="written", mode=written_by, count=len(gathered.facts),
              error_kind=error, duration_ms=int((_time.perf_counter() - started) * 1000))
    postcard = ctx.state.get("postcard")
    if postcard is not None:
        await postcard.queue(entry)
        entry = store.get(day) or entry
    return JournalRunResult(entry, created=True)


@dataclass
class Journal:
    store: JournalStore
    writer: Any
    events: DayEvents


def register(app: FastAPI, ctx: AppContext) -> None:
    store = JournalStore(ctx)
    ctx.storage.register(StoreSpec("journal", SCHEMA, purge=store.purge, wipe=store.wipe, count=store.count))
    events = DayEvents(ctx)
    journal = Journal(store, OllamaJournalWriter(ctx.settings.ollama_base_url, ctx.settings.ollama_model), events)
    ctx.state["journal"] = journal
    ctx.state.setdefault("health_opt_out_hooks", []).append(events.forget_workouts)
    app.state.amika_ctx = ctx  # tests and the scheduler reach run_nightly(ctx, now) through it

    @app.middleware("http")
    async def journal_day_events(request: Request, call_next):
        response = await call_next(request)
        try:
            events.after_request(request.url.path, request.method, response.status_code)
        except Exception:  # noqa: BLE001 - counting must never break a Look
            log_event(ctx.logger, "journal day event not counted", logging.WARNING, event="journal", error_kind="day_event")
        return response

    # The alerts piece's scheduler, when present, runs the nightly entry as its built-in daily summary.
    # Agreed with the alerts session (V15_DESIGN section 6a): its own "builtin-daily-summary" is her spoken sum-up;
    # this one writes the journal at 21:05 and returns None, so nothing is sent and the proactive cap is untouched.
    scheduler = ctx.state.get("scheduler")
    if scheduler is not None and hasattr(scheduler, "register_builtin"):
        from .scheduler import BuiltinTask  # only present once the alerts branch is merged

        async def journal_task(now: datetime) -> None:
            await run_nightly(ctx, now)
            return None

        scheduler.register_builtin(BuiltinTask(id=TASK_ID, title="Journal", cron=TASK_CRON, deliver="digest", run=journal_task))

    @app.get("/journal", response_model=JournalResponse, dependencies=ctx.authed)
    async def list_journal(days: int = Query(7, ge=1, le=MAX_RETENTION_DAYS)):
        postcard = ctx.state.get("postcard")
        if postcard is not None:
            await postcard.refresh_queued()
        entries = store.recent(ctx.now().date(), days)
        log_event(ctx.logger, "journal listed", event="journal", count=len(entries))
        return JournalResponse(entries=entries)

    @app.post("/journal/run", response_model=JournalRunResponse, dependencies=ctx.authed)
    async def run_now():
        result = await run_nightly(ctx, ctx.now())
        return JournalRunResponse(entry=result.entry, created=result.created)

    @app.get("/journal/settings", response_model=JournalSettings, dependencies=ctx.authed)
    async def get_settings():
        return JournalSettings(retention_days=store.retention_days())

    @app.post("/journal/settings", response_model=JournalSettings, dependencies=ctx.authed)
    async def post_settings(body: JournalSettings):
        store.set_retention(body.retention_days)
        log_event(ctx.logger, "journal settings", event="journal", changed=["retention_days"])
        return body

    @app.get("/journal/{day}/postcard", dependencies=ctx.authed)
    async def postcard_png(day: str):
        if not _DATE.match(day):
            return JSONResponse({"error": "invalid_request"}, status_code=422)
        postcard = ctx.state.get("postcard")
        png = await postcard.image(day) if postcard is not None else None
        if png is None:
            return JSONResponse({"error": "no_postcard"}, status_code=404)
        return Response(png, media_type="image/png", headers={"Cache-Control": "private, no-store"})
