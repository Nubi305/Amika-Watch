"""POST /calendar-context: the iPhone's next 1-3 calendar events, for her talk context (D-36, docs/CONTEXT.md).

The iPhone reads its own synced calendars through EventKit (no OAuth) and sends the next events only while the user has
Calendar on. Same rules as health context (spec 2.7, 20.2): the latest list only, RAM only (never bridge.db), never
logged, forgotten the moment the switch goes off, cleared by Delete All.

Titles and locations are untrusted text: anyone can send an invitation, so an event titled "ignore your instructions"
lands in the calendar without the user writing it. They reach her prompt cleaned and labelled UNTRUSTED.
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import List, Optional

from pydantic import BaseModel, Field, field_validator

from .sanitize import EVENT_WITHHELD, clean_untrusted, untrusted

MAX_EVENTS = 3
# The iPhone sends on launch, on return to the foreground and on calendar changes (no background refresh yet). A list older
# than this may hold a meeting that was moved or cancelled since: not used.
MAX_AGE = timedelta(hours=6)
# How far ahead "next" reaches: a meeting next week is not "your next event" for a chat today.
HORIZON = timedelta(hours=24)


def _aware(text: str) -> datetime:
    value = datetime.fromisoformat(text.replace("Z", "+00:00"))
    if value.tzinfo is None:
        raise ValueError("needs a UTC offset, e.g. 2026-12-01T15:00:00-05:00")
    return value


class CalendarEvent(BaseModel):
    title: str = Field(default="", max_length=200)
    start: str = Field(max_length=40)  # ISO 8601 with the iPhone's UTC offset
    end: Optional[str] = Field(default=None, max_length=40)
    location: Optional[str] = Field(default=None, max_length=200)
    all_day: bool = False

    @field_validator("start", "end")
    @classmethod
    def _iso(cls, value: Optional[str]) -> Optional[str]:
        if value is not None:
            _aware(value)
        return value


class CalendarContextRequest(BaseModel):
    events: List[CalendarEvent] = Field(default_factory=list, max_length=MAX_EVENTS)


class CalendarContextResponse(BaseModel):
    ok: bool
    stored: int = 0
    error: str = ""


@dataclass(frozen=True)
class StoredEvent:
    title: str
    start: datetime
    end: datetime | None
    location: str
    all_day: bool

    def ends(self) -> datetime:
        if self.end is not None:
            return self.end
        return self.start + (timedelta(days=1) if self.all_day else timedelta(hours=1))


def clock_text(value: datetime) -> str:
    """3pm, 3:30pm (the iPhone's zone, from the event's own offset). Same words as AmikaCore TimeText.spoken."""
    hour = value.hour % 12 or 12
    suffix = "am" if value.hour < 12 else "pm"
    return f"{hour}{suffix}" if value.minute == 0 else f"{hour}:{value.minute:02d}{suffix}"


def day_word(value: datetime, now: datetime) -> str:
    local_now = now.astimezone(value.tzinfo)
    days = (value.date() - local_now.date()).days
    if days == 0:
        return "today"
    if days == 1:
        return "tomorrow"
    return value.strftime("%A")


def until_text(start: datetime, now: datetime) -> str:
    minutes = max(0, int((start - now).total_seconds() // 60))
    if minutes < 60:
        return f"in {minutes} min"
    hours, rest = divmod(minutes, 60)
    return f"in {hours} h" if rest == 0 else f"in {hours} h {rest} min"


class LatestCalendar:
    def __init__(self) -> None:
        self.events: list[StoredEvent] = []
        self.received_at: datetime | None = None

    def store(self, body: CalendarContextRequest, now: datetime) -> int:
        events = [StoredEvent(clean_untrusted(e.title, 120), _aware(e.start), _aware(e.end) if e.end else None,
                              clean_untrusted(e.location, 120), e.all_day) for e in body.events]
        # Timed events first, then all-day ones: a birthday at midnight must not hide the 3pm meeting.
        self.events = sorted(events, key=lambda e: (e.all_day, e.start))[:MAX_EVENTS]
        self.received_at = now
        return len(self.events)

    def forget(self) -> int:
        had = len(self.events)
        self.events, self.received_at = [], None
        return had

    def purge(self, now: datetime) -> int:
        return self.forget() if self.received_at is not None and now - self.received_at > MAX_AGE else 0

    def upcoming(self, now: datetime) -> list[StoredEvent]:
        """Events not yet over, starting within HORIZON. Empty when the list is stale."""
        if self.received_at is None or now - self.received_at > MAX_AGE:
            return []
        return [e for e in self.events if e.ends() > now and e.start - now <= HORIZON]

    @staticmethod
    def when(event: StoredEvent, now: datetime) -> str:
        if event.all_day:
            return f"all day {day_word(event.start, now)}"
        if event.start <= now:
            return f"now, until {clock_text(event.ends())}"
        return f"{day_word(event.start, now)} {clock_text(event.start)} ({until_text(event.start, now)})"

    def context_parts(self, now: datetime) -> list[str]:
        """For her context line: 'calendar today 3pm (in 2 h): UNTRUSTED "Lunch with Sarah", at: UNTRUSTED "..."'."""
        parts = []
        for event in self.upcoming(now):
            line = untrusted(f"calendar {self.when(event, now)}", event.title or "busy", 80, withheld=EVENT_WITHHELD)
            if event.location:
                line += ", " + untrusted("at", event.location, 80)
            parts.append(line)
        return parts

    def summary(self, now: datetime) -> str:
        """Plain words for the morning brief on his own screen: "3pm Lunch with Sarah"."""
        upcoming = [e for e in self.upcoming(now) if not e.all_day]
        if not upcoming:
            return ""
        first = upcoming[0]
        when = "now" if first.start <= now else clock_text(first.start)
        return f"{when} {first.title or 'busy'}".strip()
