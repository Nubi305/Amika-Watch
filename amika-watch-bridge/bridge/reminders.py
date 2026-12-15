"""Reminders (docs/briefs/wrist.md part 4): "Remind me at 4pm to stretch" becomes a local notification on the Watch.

Her brain has no tools and a free Apple ID has no push, so a reminder is a notification the Watch books ahead. The
Bridge reads the request here, before her brain sees the turn, and answers itself:

- a time it can read: a fixed confirming line in her words ("Okay. At 4pm I'll remind you to stretch.") and the
  reminder as a structured field of the /talk response (`reminder`: `{id, at, day, fire_at, text}`), which the apps
  turn into the notification;
- a time it cannot read: the fixed true line `CANNOT_SET` and no reminder, never a bare promise.

Times are read in the user's zone from the turn's context (`time`, `timezone`). English only, like the other word
rules. Nothing here is stored: the reminder lives on the Watch.

Safety (lead review of 764354e): a reminder is booked only on a turn the crisis screening leaves alone. `vet` reads
the guard's verdict and the phrase backstop on the user's sentence, and the backstop on what is to be reminded said
as their own wish ("I want to <what>"); if any flags, there is no reminder and her brain answers the turn like any other, so
her crisis care and the card both apply. Never a confirming line or a 16:00 alert with those words.
"""
from __future__ import annotations

import re
import uuid
from datetime import datetime, timedelta, timezone as dt_timezone
from typing import TYPE_CHECKING, Optional
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import BaseModel

from . import backstop

if TYPE_CHECKING:  # bridge/schemas.py imports Reminder from here
    from .schemas import Care

CANNOT_SET = "I can't set that one yet. Tell me a time this week, like 4pm, in 20 minutes or Friday at 9am."
DEFAULT_TEXT = "your reminder"
# This week: "next Friday at 7" said on a Friday is 7 days and some hours ahead. Further out is not what she promises.
MAX_AHEAD = timedelta(days=8)
MAX_TEXT = 120
# Round 39 (the lead's ruling): a day and a bare 6 or 7 with no am/pm and no part of the day ("at 7 tomorrow") is not
# guessed: she asks once and books nothing.
MORNING_OR_EVENING = "Morning or evening? Say the time again with am or pm and I'll set it."

# "I need a reminder to take my meds at 9" is an order like "I need a timer" (round 4); the book rule decides.
_INTENT = re.compile(r"\b(remind me|set (?:a|an|me a) reminder|reminder (?:for|at|in)|(?:need|want|like|give me) a reminder)\b",
                     re.I)
_WORDS = {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
          "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "fifteen": 15, "twenty": 20, "thirty": 30,
          "forty": 40, "forty-five": 45, "half an": 0.5, "half": 0.5, "thirteen": 13, "fourteen": 14, "sixteen": 16,
          "seventeen": 17, "eighteen": 18, "nineteen": 19, "fifty": 50}
# One to fifty-nine as words (round 4: speech to text may write numbers as words): "eleven", "twenty-five", "forty five".
_UNITS = "one|two|three|four|five|six|seven|eight|nine"
_NUMBER_WORD = ("(?:(?:twenty|thirty|forty|fifty)(?:[- ](?:" + _UNITS
                + "))?|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|" + _UNITS + ")")
_NUM = r"(\d{1,3}|" + _NUMBER_WORD + "|a|an|half an)"
_IN = re.compile(_NUM + r"\s*(minutes?|mins?|hours?|hrs?)\b", re.I)
_IN_PHRASE = re.compile(r"\bin\s+" + _NUM + r"\s*(minutes?|mins?|hours?|hrs?)\b", re.I)
_AT = re.compile(r"\b(?:at|by|for)\s+(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?|o'?clock)?(?=\W|$)", re.I)
_BARE = re.compile(r"\b(\d{1,2})(?:[:.](\d{2}))?\s*(a\.?m\.?|p\.?m\.?)(?=\W|$)", re.I)
_NAMED = re.compile(r"\b(?:at\s+)?(noon|midday|midnight)\b", re.I)
_TOMORROW = re.compile(r"\btomorrow\b", re.I)
_TONIGHT = re.compile(r"\b(tonight|this evening)\b", re.I)
_DAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
# "on Friday", "this Friday", "next Friday", or a weekday beside the time ("Friday at 7", "at 7pm Friday"): the coming
# one ("next" on that very day: a week on). A weekday elsewhere is what to be reminded of ("about Sunday dinner").
_WEEKDAY = re.compile(r"\b(?:(on|this|next)\s+)?(" + "|".join(_DAYS) + r")\b(?!'s)", re.I)
_TIME_AFTER = re.compile(r"\s+(?:at|by|\d|noon|midday|midnight)", re.I)
_TIME_BEFORE = re.compile(r"(?:\d|[ap]\.?m\.?|noon|midday|midnight|o'?clock)\s+$", re.I)


class Reminder(BaseModel):
    """The `reminder` field of a /talk response and of the stream's `done`."""
    id: str
    at: str  # "16:00", the user's local clock
    day: str  # "2026-12-01", the user's local date
    fire_at: str  # ISO 8601 with offset: what the apps book
    text: str


class AskBack(BaseModel):
    """Round 38: an order to her to ask them later ("ask me tomorrow how the interview went"), as they stated it. The
    thing is their words exactly as typed (None: a plain check-in). `at` is set only for a clock time or "in 2 hours";
    a day alone, "tonight" (`tonight`) or a day with a part of it (`part`) leave the hour to speaks-first, which also
    adds its 2 hours when `after` ("after my appointment on Friday") is set (HandsAskBack in AmikaCore)."""
    thing: Optional[str] = None
    day: str  # "2026-12-02", their local date
    at: Optional[str] = None  # "17:00", their local clock
    tonight: bool = False
    after: bool = False
    part: Optional[str] = None  # morning | afternoon | evening | night


class AskBackTakenBack(BaseModel):
    """Round 38: a later turn taking a booked ask-back back ("don't ask me about the interview", "never mind the
    check-in"): their thing as typed, or None for all of them. speaks-first matches it to what it booked."""
    thing: Optional[str] = None


class ReminderAnswer(BaseModel):
    """What the Bridge says to a reminder request: the line, and the reminder when it could read a time. Round 38:
    `kind` "ask_back" for an order to ask them later (ask_back()), with `ask_back` when its time could be read."""
    text: str
    reminder: Optional[Reminder] = None
    kind: str = "reminder"
    ask_back: Optional[AskBack] = None


# Who does the verb (D-421; the same rule as AmikaCore's Hands.intent and HandsReminder.asks, judged on one set:
# AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_talk_sets.json). "Remind me" asks for a reminder only in a clause that
# opens as an order or a question to her: "I wish someone would remind me why I keep trying", "remind me why I bother"
# and "don't remind me of him" are talk, and her brain answers them.
_CLAUSE_END = re.compile(r"[,;!?]+|\.(?=\s|$)|\s[-\u2013\u2014]+\s|\s+(?:and then|and|then|so|but)\s+", re.I)
_OPENS_AS_REQUEST = re.compile(
    r"^\W*(?:(?:hey|hi|ok|okay|so|and|then|also|just|amika|um|uh|oh|well|now|alright|right)\b\W*)*"
    r"(?:remind|set|start|make|put|create|cancel|delete|remove|clear|stop|turn|switch|shut|wake|check|read|show|tell|list|give|run|begin|get rid|forget|never ?mind|snooze"
    r"|timers?|alarms?|reminders?|an?|\d|one|two|three|four|five|ten|fifteen|twenty|thirty|half"
    r"|what|what's|which|when|when's|where|where's|how|how's|do|does|did|have|has|is|are|am|any|anything|can|could|would|will|please|let|time"
    r"|i (?:need|want|would like) (?:you|a|an|to set|to be reminded)|i'd like (?:you|a|an|to set|to be reminded)"
    r"|i (?:don't|do not) need (?:the|my|that|this|those|these|any))\b", re.I)
_NOT_REMINDED = re.compile(r"\b(?:don't|do not|never|stop) remind(?:ing)? me\b|\bremind me (?:why|how|who)\b", re.I)
_FIGURE = re.compile(
    r"\b(?:timers?|alarms?|alarm clocks?|clocks?|calendars?|schedules?)\s+(?:on|in|of|for)\s+(?:my|our|his|her|their|the)\s+"
    r"(?:life|lives|heart|head|soul|mind|body|marriage|fights?|arguments?|relationship|feelings|grief|pain)\b"
    r"|\b(?:alarm(?: clock)?|timer)s?\s+(?:aside|down|away)\b", re.I)


# D-422 (precision first): an order may follow fillers ("honestly just remind me…", "would you mind reminding me…"),
# not a subject ("I set…", "she would remind me…"), never a negation; and "remind me" books only with something to book:
# "to/about <word>" after the order, "that/of <…>" with a time, or a time right after the order. The same rule as
# AmikaCore's Hands.orderClause and HandsReminder.asks.
_NEGATED_ORDER = re.compile(r"\b(?:don't|do not|never|no need to)\s+(?:\w+\s+)?(?:set|start|make|put|wake|remind|book|add|create)\b", re.I)
_MIND_DOING = re.compile(r"\bmind (\w+ing)\b", re.I)
_ORDER_ANCHOR = re.compile(
    r"\b(?:(?:would you |do you )?mind (\w+ing)|i (?:need|want|would like) (?:a|an|you to)|i'd like (?:a|an|you to)"
    r"|remind|set|start|put|make|create|wake|cancel|delete|remove|clear|stop|turn|check|read|show|tell|list|give)\b", re.I)
# Round 30b (33-4): someone of theirs is a subject too ("my sister set an alarm"), and an order taken back at its end
# ("..., scratch that") books nothing (Hands.relations, Hands.takenBack).
_RELATIONS = r"mum|mom|mother|dad|father|parents?|sister|brother|wife|husband|partner|son|daughter|kids?|child|children|friend|boss|girlfriend|boyfriend|roommate|flatmate|housemate|grandma|grandpa|granny|nan|aunt|uncle|cousin|colleague|coworker|co-worker|neighbou?r|teacher|doctor|nurse|coach|baby|family"
_SUBJECT_BEFORE = re.compile(r"\b(?:i|we|he|she|they|you|someone|somebody|everyone|nobody|it|who)\s+(?:\w+\s+){0,2}$"
                             r"|\b(?:my|our|his|her|their|your)\s+(?:\w+\s+)?(?:" + _RELATIONS + r")(?:'s)?\s+(?:\w+\s+){0,1}$", re.I)
_TAKEN_BACK = re.compile(r"(?:[,.;!?-]|\b(?:oh|actually|wait|hmm|no|nah|nope))\s*(?:(?:oh|actually|wait|hmm|no|nah|nope|on second thought)\b[\s,.!-]*)*(?:don't bother|do not bother|never ?mind|forget it|forget that|forget about it|scratch that|cancel that|don't do (?:it|that)|don't|do not|skip it|leave it|not needed|no need)\W*$", re.I)
_ASKING_BEFORE = re.compile(r"\b(?:i (?:need|want|would like|guess)|i'd like|mind|can you|could you|would you|will you|if you can|if you could)\b", re.I)
_BASE_VERB = {
    "setting": "set", "starting": "start", "putting": "put", "making": "make", "waking": "wake", "reminding": "remind",
    "cancelling": "cancel", "canceling": "cancel", "deleting": "delete", "removing": "remove", "clearing": "clear",
    "stopping": "stop", "turning": "turn", "checking": "check", "reading": "read", "showing": "show", "telling": "tell",
    "listing": "list", "giving": "give", "creating": "create",
}
_TIME_WORD = (r"(?:at|in|on|by|for|this|next|tomorrow|tonight|today|morning|afternoon|evening|night|noon|midnight|midday|sometime|later"
              r"|please|week|an?|hours?|hrs?|minutes?|mins?|half|monday|tuesday|wednesday|thursday|friday|saturday|sunday"
              r"|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty"
              r"|thirty|forty|fifty|thirteen|fourteen|sixteen|seventeen|eighteen|nineteen"
              r"|(?:twenty|thirty|forty|fifty)-(?:one|two|three|four|five|six|seven|eight|nine)|quarter|past|oh|\d[\w:.]*)")
_ORDER = r"\b(?:remind(?:ing)? me|set (?:a|an|me a) reminder|reminder)"
# What is booked is a thing, not a time: "remind me about tonight" is not "remind me tonight about ...".
_THING = (r"\s+(?!(?:tomorrow|tonight|today|yesterday|noon|midnight|midday|last|next|this\s+(?:morning|afternoon|evening|week"
          r"|weekend))\b)\w")  # "about Sunday dinner" is a thing
_TO_BOOK = re.compile(_ORDER + r"(?:\s+" + _TIME_WORD + r")*\s+(?:to|about)" + _THING, re.I)
_THAT_BOOK = re.compile(_ORDER + r"(?:\s+" + _TIME_WORD + r")*\s+(?:that|of)" + _THING, re.I)
# Nothing after the order but the time: "remind me at 6", "remind me in 45 minutes", "remind me tomorrow".
_TIME_ONLY = re.compile(_ORDER + r"(?:\s+" + _TIME_WORD + r")+[^\w]*$", re.I)
# The order with nothing after it, when its time came first: "At six, remind me." (round 5)
_ORDER_ENDS = re.compile(_ORDER + r"[^\w]*$", re.I)
# A slot's answer, or the words before an order, that are only a time or a duration (HandsSlot.onlyTime).
_ONLY_TIME = re.compile(
    r"^\W*(?:(?:ok|okay|um|uh|so|make it|let's say|for|at|in|on|by|about|please|thanks|a|an|half|and|hours?|hrs?|minutes?"
    r"|mins?|seconds?|secs?|noon|midnight|midday|tomorrow|tonight|today|this|next|morning|afternoon|evening|monday|tuesday"
    r"|wednesday|thursday|friday|saturday|sunday|a\.?m\.?|p\.?m\.?|o'?clock|one|two|three|four|five|six|seven|eight|nine"
    r"|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|forty-five"
    r"|fifty|quarter|past|to|of|oh|\d[\w:.]*)\b\W*)+$", re.I)
# Where a spelled-out time ends: "at nine tonight", "for seven.", "by eight to call"; not "for one thing", "at one with",
# "by two votes". Read only in a reminder order (HandsReminder.clockWords).
_TIME_ENDS = (r"(?=\s*(?:$|[,.;!?]|a\.?m\b|p\.?m\b|o'?clock\b|tonight\b|tomorrow\b|today\b|this\b|in the\b|on\b|to\b"
              r"|and\b|please\b|then\b|sharp\b|remind\b|wake\b|every\b|each\b|daily\b|for\b))")
_HOUR_WORD = "(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve"
_SPELLED_HOUR = re.compile(r"\b(at|for|by)\s+" + _HOUR_WORD + r")\b" + _TIME_ENDS, re.I)
_QUARTER_HOUR = re.compile(r"\b(at|for|by)\s+(?:a\s+)?(quarter|half)\s+(past|after|to)\s+" + _HOUR_WORD + r"|\d{1,2})\b"
                           + _TIME_ENDS, re.I)
# Round 30 (29-a): two numbers, "3 45", "6 05", read as 3:45 and 6:05.
# Round 30b (33-1, 33-2): "3 oh 5" (a digit after oh), and am/pm joined to the minutes: "7 30pm".
_HOUR_MINUTES = re.compile(r"\b(at|for|by)\s+" + _HOUR_WORD + r"|\d{1,2})\s+(oh\s+(?:" + _UNITS + r"|\d)|" + _NUMBER_WORD
                           + r"|[0-5]\d)(?:\b|(?=[ap]\.?m\b))" + _TIME_ENDS, re.I)
_HOUR_WORDS = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]


def _hour(word: Optional[str]) -> Optional[int]:
    word = (word or "").lower()
    if word in _HOUR_WORDS:
        return _HOUR_WORDS.index(word) + 1
    return int(word) if word.isdigit() and 1 <= int(word) <= 12 else None


def _quarter(m) -> str:
    hour = _hour(m.group(4))
    if hour is None:
        return m.group(0)
    to = m.group(3).lower() == "to"
    minutes = 30 if m.group(2).lower() == "half" else 15
    h = (12 if hour == 1 else hour - 1) if to else hour
    return f"{m.group(1)} {h}:{(60 - minutes if to else minutes):02d}"


def _hour_minutes(m) -> str:
    hour, raw = _hour(m.group(2)), m.group(3).lower()
    if hour is not None and len(raw) == 2 and raw.isdigit():
        return f"{m.group(1)} {hour}:{int(raw):02d}"
    oh = raw.startswith("oh")
    minute = _number(raw[2:].strip() if oh else raw)
    if hour is None or minute is None or not 1 <= minute <= 59 or oh != (minute < 10):
        return m.group(0)
    return f"{m.group(1)} {hour}:{int(minute):02d}"


def clock_words(text: str) -> str:
    """A spelled-out clock time after at/for/by as digits, where the time ends ("at nine tonight" -> "at 9 tonight",
    "at six thirty" -> "at 6:30", "a quarter to seven" -> "6:45"), for a reminder order only (HandsReminder.clockWords)."""
    text = _QUARTER_HOUR.sub(_quarter, text)
    text = _HOUR_MINUTES.sub(_hour_minutes, text)
    text = _SPELLED_HOUR.sub(lambda m: f"{m.group(1)} {_hour(m.group(2))}", text)
    text = _PART_OF_DAY.sub(_part_of_day, text)
    text = _TIME_THEN_DAY_PART.sub(_time_then_day_part, text)
    return _DAY_PART_THEN_TIME.sub(_day_part_then_time, text)


# Round 30: "2:10 in the afternoon", "7 in the morning": the part of the day as am/pm, for a 1-12 hour.
_PART_OF_DAY = re.compile(r"\b((\d{1,2})(:[0-5]\d)?)\s+in\s+the\s+(morning|afternoon|evening)\b", re.I)


def _part_of_day(m: re.Match) -> str:
    if not 1 <= int(m.group(2)) <= 12:
        return m.group(0)
    return m.group(2) + (m.group(3) or "") + ("am" if m.group(4).lower() == "morning" else "pm")


# Round 30b (33-3): a part of the day with a day, next to the time (HandsReminder.timeThenDayPart / dayPartThenTime).
_DAY_WORD = r"(?:sunday|monday|tuesday|wednesday|thursday|friday|saturday|tomorrow|today|this)"
_TIME_THEN_DAY_PART = re.compile(r"\b(at|for|by)\s+(\d{1,2})(:[0-5]\d)?(\s+(?:on\s+)?" + _DAY_WORD
                                 + r"\s+(morning|afternoon|evening|night))\b", re.I)
_DAY_PART_THEN_TIME = re.compile(r"\b((?:on\s+)?" + _DAY_WORD + r"\s+(morning|afternoon|evening|night)\s+(?:at|by)\s+)(\d{1,2})"
                                 r"(:[0-5]\d)?\b(?![:.]?\d|\s*[ap]\.?m\b|\s*o'?clock)", re.I)


def _pm(hour: str, part: str) -> Optional[bool]:
    h, part = int(hour), part.lower()
    if not 1 <= h <= 12:
        return None
    if part == "morning":
        return None if h == 12 else False
    if part == "afternoon":
        return True
    return None if h == 12 else True


def _time_then_day_part(m: re.Match) -> str:
    pm = _pm(m.group(2), m.group(5))
    if pm is None:
        return m.group(0)
    return f"{m.group(1)} {m.group(2)}{m.group(3) or ''}{'pm' if pm else 'am'}{m.group(4)}"


def _day_part_then_time(m: re.Match) -> str:
    pm = _pm(m.group(3), m.group(2))
    if pm is None:
        return m.group(0)
    return f"{m.group(1)}{m.group(3)}{m.group(4) or ''}{'pm' if pm else 'am'}"


def clauses(text: str) -> list[str]:
    return [c.strip() for c in _CLAUSE_END.split(text) if c.strip()]


def order_clause(clause: str) -> Optional[str]:
    """The order or question to her in a clause, read from where it starts, or None (Hands.orderClause)."""
    if _NEGATED_ORDER.search(clause):
        return None
    m = _MIND_DOING.search(clause)
    if m and m.group(1).lower() in _BASE_VERB:
        return _BASE_VERB[m.group(1).lower()] + clause[m.end():]
    if _OPENS_AS_REQUEST.search(clause):
        return clause
    m = _ORDER_ANCHOR.search(clause)
    if not m:
        return None
    before = clause[:m.start()]
    if _SUBJECT_BEFORE.search(before) and not _ASKING_BEFORE.search(before + m.group(0)):
        return None
    order = clause[m.start():]
    if m.group(1):
        order = _BASE_VERB.get(m.group(1).lower(), m.group(1)) + clause[m.end():]
    return order


def _has_time(text: str) -> bool:
    return any(p.search(text) for p in (_AT, _BARE, _NAMED, _TOMORROW, _TONIGHT, _WEEKDAY, _IN_PHRASE))


def asks_for_reminder(text: str) -> bool:
    flat = (text or "").replace("’", "'")
    if _TAKEN_BACK.search(flat):
        return False
    parts = clauses(flat)
    for i, clause in enumerate(parts):
        c = order_clause(clause)
        if c is None or not _INTENT.search(c) or _NOT_REMINDED.search(c) or _FIGURE.search(c):
            continue
        # What to book may sit past a dash or the dot of "a.m."; in a reminder order a spelled-out hour is a time.
        tail = clock_words(" ".join([c] + parts[i + 1:]))
        # The time may come first (round 5): "In twenty minutes remind me to ...", "Tomorrow at nine, remind me about".
        before = time_before(parts, i, c)
        if not _has_time(tail) and before is None:
            continue
        if _TO_BOOK.search(tail) or _THAT_BOOK.search(tail) or _TIME_ONLY.search(tail):
            return True
        if before is not None and _ORDER_ENDS.search(tail):
            return True
    return False


def time_before(parts: list[str], i: int, order: str) -> Optional[str]:
    """The time said before an order: the words before it in its clause, or the clause before when the order opens its
    own, when they are only time words and carry a time; spelled-out hours as digits (Hands.timeBefore)."""
    clause, before = parts[i], ""
    if clause.lower().endswith(order.lower()):
        before = clause[:len(clause) - len(order)].strip()
    if not before and i > 0:
        before = parts[i - 1]
    if not before or not _ONLY_TIME.search(before):
        return None
    digits = clock_words(before)
    return digits if _has_time(digits) else None


def _now(context_time: Optional[str], zone: Optional[str], fallback: datetime) -> datetime:
    """The user's local now: the turn's own time (with its offset) in its zone, else the Bridge's clock."""
    tz = None
    if zone:
        try:
            tz = ZoneInfo(zone)
        except (ZoneInfoNotFoundError, ValueError):
            tz = None
    moment = fallback
    if context_time:
        try:
            parsed = datetime.fromisoformat(context_time.replace("Z", "+00:00"))
            if parsed.tzinfo is not None:
                moment = parsed
        except ValueError:
            pass
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=dt_timezone.utc)
    return moment.astimezone(tz) if tz else moment


def _number(word: str) -> Optional[float]:
    word = word.lower()
    if word.isdigit():
        return float(word)
    if word in _WORDS:
        return _WORDS[word]
    parts = word.replace(" ", "-").split("-")  # "twenty-five", "forty five"
    if len(parts) == 2 and _WORDS.get(parts[0]) in (20, 30, 40, 50) and 1 <= (_WORDS.get(parts[1]) or 0) <= 9:
        return _WORDS[parts[0]] + _WORDS[parts[1]]
    return None


def _clock(hour: int, minute: int, suffix: str, now: datetime, day_offset: Optional[int], evening: bool) -> Optional[datetime]:
    suffix = (suffix or "").lower().replace(".", "")
    if minute > 59 or hour > 23:
        return None
    if suffix in ("am", "pm"):
        if not 1 <= hour <= 12:
            return None
        hour = hour % 12 + (12 if suffix == "pm" else 0)
        candidates = [hour]
    elif hour > 12 or hour == 0:
        candidates = [hour]
    elif evening:
        candidates = [hour % 12 + 12]
    else:
        candidates = [hour % 12, hour % 12 + 12]  # "at 4": the next 4 o'clock, morning or afternoon
    base = now.replace(second=0, microsecond=0)
    options = []
    for days in ([day_offset] if day_offset is not None else [0, 1]):
        for h in candidates:
            # The wall time on that day, then read back through UTC: a time the clocks skip (02:30 the night they go
            # forward) rings at the time it becomes, and every comparison is in real time.
            moment = _real((base + timedelta(days=days)).replace(hour=h, minute=minute))
            if _utc(moment) > _utc(now):
                options.append(moment)
    return min(options, key=_utc) if options else None


def _utc(moment: datetime) -> datetime:
    return moment.astimezone(dt_timezone.utc)


def _real(moment: datetime) -> datetime:
    """The same instant, its offset made right for its zone."""
    return _utc(moment).astimezone(moment.tzinfo)


def _day_words(text: str):
    """The first weekday that names the day of the reminder (see _WEEKDAY), or None."""
    for found in _WEEKDAY.finditer(text):
        if found.group(1) or _TIME_AFTER.match(text, found.end()) or _TIME_BEFORE.search(text[:found.start()]):
            return found
    return None


def _weekday(found, now: datetime) -> int:
    """Days from today to the weekday found."""
    ahead = (_DAYS.index(found.group(2).lower()) - now.weekday()) % 7
    if ahead == 0 and (found.group(1) or "").lower() == "next":
        ahead = 7
    return ahead


# What _when returns for a day and a bare 6 or 7 under the day rule: never a real time (she asks).
_UNCLEAR = datetime(1970, 1, 1, tzinfo=dt_timezone.utc)
_PART_SAID = re.compile(r"\b(?:morning|afternoon|evening|night|tonight)\b", re.I)


# Round 40: their next turn after "Morning or evening?", read whole (closed grammar, D-434): a time of day, an am/pm,
# or a clock with one, between closed openers and tails (D-431) and at most one closed reason clause ("evening, once
# I'm off work"). `with_part` gives the order completed with it; None for anything else. The lead's rulings on the
# stranger set: a typo of a part word (edit distance 1, words of 5+ letters, part words only) reads as it; a full clock
# with am/pm that differs from the pending one books that clock on the pending day (their latest explicit time wins);
# a bare number that differs books nothing; "Evening. 7pm." books when the two agree.
PART_AGAIN = "I haven't set it yet. Morning or evening?"
_PART_TARGETS = ("morning", "evening", "afternoon", "tonight")
_PART_HOURS = {"one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9,
               "ten": 10, "eleven": 11, "twelve": 12}
_PART_HW = r"(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"
_PART_MINUTES = {"oh five": 5, "ten": 10, "fifteen": 15, "twenty": 20, "thirty": 30, "forty": 40, "forty five": 45,
                 "fifty": 50}
_PART_RELATIVE = {"five": 5, "ten": 10, "quarter": 15, "twenty": 20, "twenty five": 25, "half": 30}
_PART_WORD_RE = re.compile(r"\b[a-z]{5,}\b")
_PART_ONE = re.compile(r"\b(morning|evening|night|afternoon)\s+one\b")
_PART_REL = re.compile(r"\b(?:a\s+)?(quarter|half|five|ten|twenty(?:[- ]five)?)\s+(past|after|to|till)\s+(\d{1,2}|"
                       + _PART_HW + r")\b")
_PART_HOUR_MIN = re.compile(r"\b(" + _PART_HW + r")\s+(oh\s+five|forty[- ]five|fifteen|thirty|twenty|forty|fifty|ten)\b")
_PART_HOUR_WORD = re.compile(r"\b(" + _PART_HW + r")\b")
_PART_SPACED = re.compile(r"\b(\d{1,2})[.\s]([0-5]\d)(?!\d)")
_PART_OPEN = (r"(?:(?:oh|um|uh|ah|well|so|ok|okay|yeah|yes|no|sorry|oops|apologies|my bad|right|make it|let's say"
              r"|lets say|i mean|i said)\b[\s,.!]*)*")
_PART_TAIL = (r"(?:[\s,.!]*(?:please|pls|plz|thanks|thank you|thx|ty|cheers|sorry|i mean|then|yes|yeah|ok|okay)"
              r"(?![a-z']))*")
_PART_CLAUSE = (r"(?:[\s,.;-]+(?:once|when|after|before|as soon as|since|because|'cause|cause|so|while)\s+"
                r"[a-z']+(?:\s+[a-z']+){0,11})")
_PART_DAY = r"(?:(?:the\s+)?(?:morning|evening|night|afternoon))"
_PART_IN = r"(?:in\s+the\s+(?:morning|evening|afternoon)|at\s+night|tonight)"
_PART_AMPM = r"(?:a\.?m\.?|p\.?m\.?)"
_PART_CLOCK = r"(?:at\s+)?\d{1,2}(?::[0-5]\d)?"
_PART_ATTACHED = _PART_CLOCK + r"\s*(?:o'?clock\s*)?(?:" + _PART_AMPM + r"|" + _PART_IN + r")"
_PART_SEP = r"[\s,.;:!-]+"
_PART_ANSWER = re.compile(
    r"^[\s,.!]*" + _PART_OPEN + r"(?:" + _PART_AMPM + r"|" + _PART_DAY + r"|" + _PART_IN + r"|" + _PART_ATTACHED
    + r"|(?:" + _PART_DAY + r"|" + _PART_IN + r")" + _PART_SEP + _PART_CLOCK + r"(?:\s*(?:o'?clock\s*)?" + _PART_AMPM + r")?"
    + r"|" + _PART_ATTACHED + _PART_SEP + r"(?:" + _PART_DAY + r"|" + _PART_IN + r"))"
    + _PART_TAIL + r"(" + _PART_CLAUSE + _PART_TAIL + r")?[\s,.!?]*$")
# The lead's ruling on the second stranger set: a move to a full clock with am/pm, wrapped in a correction ("move it to
# 8pm", "8pm instead", "actually 8 pm"): closed openers and tails for that form only (B), nothing left over.
_PART_B_ANSWER = re.compile(
    r"^[\s,.!]*(?:(?:oh|um|uh|ah|well|so|ok|okay|yeah|yes|no|sorry|oops|apologies|my bad|right|i mean|i said|make it"
    r"|move it to|change it to|switch it to|actually|let's say|lets say|let's do|lets do)\b[\s,.!]*)*" + _PART_ATTACHED
    + r"(?:[\s,.!]*(?:please|pls|plz|thanks|thank you|thx|ty|cheers|sorry|i mean|then|yes|yeah|ok|okay|instead|sharp"
    r"|on the dot|exactly)(?![a-z']))*[\s,.!?]*$")
_PART_CLOCK_SAID = re.compile(r"(?<![\d:])(\d{1,2})(?::([0-5]\d))?(?![\d:])")
_PART_ATTACHED_SAID = re.compile(r"\d(?::[0-5]\d)?\s*(?:o'?clock\s*)?(?:" + _PART_AMPM + r"|" + _PART_IN + r")")
_PART_AM = re.compile(r"(?<![a-z])(?:a\.?m\b\.?|morning)")
_PART_PM = re.compile(r"(?<![a-z])(?:p\.?m\b\.?|evening|night|afternoon|tonight)")
# A reason clause never carries a negation, a cancel or correction word, another day, part of the day or clock.
_PART_CLAUSE_NOT = {
    "not", "no", "nope", "never", "nothing", "cancel", "forget", "mind", "actually", "instead", "wait", "rather",
    "change", "stop", "scratch", "delete", "undo", "wrong", "mean", "meant", "today", "tomorrow", "tonight",
    "yesterday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "week", "weekend",
    "next", "day", "days", "morning", "evening", "afternoon", "night", "noon", "midnight", "pm", "o'clock", "oclock",
    "hour", "hours", "minute", "minutes", "half", "quarter", "thirteen", "fourteen", "fifteen", "sixteen",
    "seventeen", "eighteen", "nineteen", "twenty", "thirty", "forty", "fifty", *_PART_HOURS}
# Their turn carries a part of the day or a clock (round 40's one re-ask).
_PART_CARRIES = re.compile(r"(?<![a-z])(?:morning|evening|afternoon|night|tonight|a\.?m\b|p\.?m\b|o'?clock)"
                           r"|(?:\b(?:at|around|about|by)\s+|^)\d{1,2}(?::[0-5]\d)?(?!\d)|\d{1,2}:[0-5]\d")
_PART_OPEN_RE = re.compile(r"^[\s,.!]*" + _PART_OPEN)
# Only an answer-shaped turn is asked again: 7 words at most, not a question ("how was your morning?" is talk).
_PART_TURN_WORD = re.compile(r"[a-z0-9:']+")
# A turn that opens with a part of the day or a clock is answer-shaped at any length.
_PART_LEADS = re.compile(r"(?:the\s+|in\s+the\s+|at\s+)?(?:morning|evening|afternoon|night|tonight|\d)")
# A closed cancel phrase: the slot empties, nothing is booked, no re-ask; their turn goes to her mind.
_PART_CANCEL = re.compile(r"(?<![a-z'])(?:never\s*mind|cancel|forget\s+it|scratch\s+that|don'?t\s+bother"
                          r"|don'?t\s+remind\s+me)(?![a-z'])")
_PART_QUESTION = {"what", "what's", "how", "how's", "why", "when", "where", "who", "is", "are", "was", "were", "do",
                  "does", "did", "can", "could", "would", "will", "should"}


def _one_off(word: str, target: str) -> bool:
    """Edit distance at most 1 (one letter added, dropped or changed)."""
    if word == target or abs(len(word) - len(target)) > 1:
        return word == target
    if len(word) == len(target):
        return sum(a != b for a, b in zip(word, target)) == 1
    short, long_ = (word, target) if len(word) < len(target) else (target, word)
    return any(long_[:i] + long_[i + 1:] == short for i in range(len(long_)))


def _part_typo(m: re.Match) -> str:
    word = m.group(0)
    return next((t for t in _PART_TARGETS if _one_off(word, t)), word)


def _part_relative(m: re.Match) -> str:
    minutes, way, hour = _PART_RELATIVE[m.group(1).replace("-", " ")], m.group(2), m.group(3)
    hour = _PART_HOURS.get(hour) or int(hour)
    if not 1 <= hour <= 12 or (minutes == 30 and way in ("to", "till")):
        return m.group(0)
    if way in ("to", "till"):
        hour, minutes = (hour - 2) % 12 + 1, 60 - minutes
    return f"{hour}:{minutes:02d}"


def _part_said(said: str) -> str:
    """Their answer, lower case, with a part word's typo read as it and its clock as digits ("quarter past 7" -> 7:15)."""
    s = (said or "").replace("’", "'").lower()
    s = _PART_WORD_RE.sub(_part_typo, s)
    s = _PART_ONE.sub(r"\1", s)
    s = _PART_REL.sub(_part_relative, s)
    s = _PART_HOUR_MIN.sub(lambda m: f"{_PART_HOURS[m.group(1)]}:{_PART_MINUTES[re.sub(r'[-\s]+', ' ', m.group(2))]:02d}", s)
    s = _PART_HOUR_WORD.sub(lambda m: str(_PART_HOURS[m.group(1)]), s)
    return _PART_SPACED.sub(r"\1:\2", s)


def with_part(order: str, said: str) -> Optional[str]:
    """Round 40: the order she asked "Morning or evening?" about, completed with their answer: its bare 6 or 7 o'clock
    given the am or pm they said, or the full clock with am/pm they said instead. None when their turn is not wholly
    that answer, says both, or names another clock with no am/pm."""
    s = _part_said(said)
    m = _PART_ANSWER.match(s) or _PART_B_ANSWER.match(s)
    if not m:
        return None
    core = s
    if m.re is _PART_ANSWER and m.group(1):
        clause = m.group(1)
        words = re.findall(r"[a-z']+", clause)
        if any(w in _PART_CLAUSE_NOT or w.endswith("n't") for w in words) or backstop.matches(clause):
            return None
        core = s[:m.start(1)]
    am, pm = bool(_PART_AM.search(core)), bool(_PART_PM.search(core))
    if am == pm:
        return None
    cw = clock_words(order)
    for found in _AT.finditer(cw):
        suffix = (found.group(3) or "").lower()
        if suffix and "clock" not in suffix:
            continue
        hour, minute = int(found.group(1)), int(found.group(2) or 0)
        if hour not in (6, 7):
            continue
        clock = f"{found.group(1)}" + (f":{found.group(2)}" if found.group(2) else "")
        said_clock = _PART_CLOCK_SAID.search(core)
        if said_clock:
            said_hour, said_minute = int(said_clock.group(1)), said_clock.group(2)
            if said_hour == hour and (said_minute is None or int(said_minute) == minute):
                pass
            elif _PART_ATTACHED_SAID.search(core) and 1 <= said_hour <= 12:
                clock = f"{said_hour}" + (f":{said_minute}" if said_minute and said_minute != "00" else "")
            else:
                return None
        at = cw[found.start():found.end()].split()[0]
        return cw[:found.start()] + f"{at} {clock}{'am' if am else 'pm'}" + cw[found.end():]
    return None


def part_cancels(said: str) -> bool:
    """Round 40: their turn after "Morning or evening?" carries a closed cancel phrase ("never mind", "cancel", "forget
    it", "scratch that", "don't bother", "don't remind me"); a bare "no" is not one ("no, evening" is an answer)."""
    return bool(_PART_CANCEL.search((said or "").replace("’", "'").lower()))


def part_asks_again(said: str) -> bool:
    """Round 40: their turn after "Morning or evening?" did not complete the order but carries a part of the day or a
    clock: she asks once more ("I haven't set it yet. Morning or evening?"). Only an answer-shaped turn (not a question;
    7 words at most unless it opens with a part of the day or a clock); never on a cancel phrase or the backstop's
    words. The iPhone decides it only after the turn's crisis screen (HandsSlot.askAgain)."""
    if part_cancels(said):
        return False
    s = _part_said(said)
    s = s[_PART_OPEN_RE.match(s).end():]
    words = _PART_TURN_WORD.findall(s)
    if not words or s.rstrip().endswith("?") or words[0] in _PART_QUESTION:
        return False
    if len(words) > 7 and not _PART_LEADS.match(s):
        return False
    return bool(_PART_CARRIES.search(s)) and not backstop.matches(said or "")


def _day_hour(hour: int, suffix: str, day_offset: Optional[int], evening: bool, said: str) -> Optional[str]:
    """Round 39, the day rule (reminders and ask-backs, not alarms): with a day said and a bare clock with no am/pm and
    no part of the day, 1-5 and 12 are pm (12 is noon), 8-11 am, 6-7 "?" (she asks); otherwise the suffix as said."""
    if suffix or day_offset is None or evening or _PART_SAID.search(said):
        return suffix
    if 6 <= hour <= 7:
        return "?"
    if 1 <= hour <= 5 or hour == 12:
        return "pm"
    if 8 <= hour <= 11:
        return "am"
    return suffix


def _when(text: str, now: datetime, day_rule: bool = False) -> tuple[Optional[datetime], str]:
    """The time asked for and the text with the time words taken out. `day_rule`: Round 39's reading of a bare clock
    with a day (_day_hour); _UNCLEAR when she must ask."""
    said = text
    day = None if _TOMORROW.search(text) else _day_words(text)
    if day is not None:
        text = text[:day.start()] + " " + text[day.end():]
    day_offset = 1 if _TOMORROW.search(text) else (_weekday(day, now) if day is not None else None)
    evening = bool(_TONIGHT.search(text))
    if day_offset is None and evening:
        day_offset = 0
    rest = _TOMORROW.sub(" ", _TONIGHT.sub(" ", text))
    found = _IN_PHRASE.search(rest)
    if found:
        amount = _number(found.group(1))
        if amount is None or amount <= 0:
            return None, rest
        minutes = amount * (60 if found.group(2).lower().startswith("h") else 1)
        # Real elapsed time: 20 minutes is 20 minutes on the night the clocks change too.
        return (_utc(now) + timedelta(minutes=minutes)).astimezone(now.tzinfo), rest[:found.start()] + " " + rest[found.end():]
    found = _NAMED.search(rest)
    if found:
        noon = found.group(1).lower() != "midnight"
        moment = _clock(12, 0, "pm" if noon else "am", now, day_offset, False)
        return moment, rest[:found.start()] + " " + rest[found.end():]
    found = _AT.search(rest) or _BARE.search(rest)
    if found:
        suffix = found.group(3) or ""
        if "clock" in suffix.lower():
            suffix = ""
        if day_rule:
            suffix = _day_hour(int(found.group(1)), suffix, day_offset, evening, said)
            if suffix == "?":
                return _UNCLEAR, rest[:found.start()] + " " + rest[found.end():]
        moment = _clock(int(found.group(1)), int(found.group(2) or 0), suffix, now, day_offset, evening)
        return moment, rest[:found.start()] + " " + rest[found.end():]
    return None, rest


_JOINER = re.compile(r"\b(to|that|about|of)\b\s+", re.I)
_TAIL = re.compile(r"(?:\s+" + _TIME_WORD + r")+[^\w]*$", re.I)
# A time at the end of what they want opens with a time word of its own ("at 5", "tomorrow at 5", "in 20 minutes",
# "5pm"), never with a bare weekday or number: "the meeting moved to thursday" keeps its Thursday.
_TAIL_OPENS = re.compile(r"^\s+(?:at|by|in|on|tomorrow|tonight|today|this|next|noon|midnight|midday|\d{1,2}(?:[:.]\d{2})?\s*[ap]\.?m\b)", re.I)


def _when_slotted(text: str, now: datetime, day_rule: bool = False) -> tuple[Optional[datetime], str]:
    """Round 26: the time comes from the time slot only: before what they want to be reminded of, or at its very end
    ("to call mom at 5"). A time word inside what ("about the noon meeting") stays in it and is never the time. Two
    times in the slot, or none there: no time (she asks)."""
    order = _INTENT.search(text)
    joiner = _JOINER.search(text, order.end() if order else 0)
    if joiner is None:
        return _when(text, now, day_rule)
    head, what = text[:joiner.start()], text[joiner.end():]
    tail = _TAIL.search(" " + what)
    while tail is not None and not _TAIL_OPENS.search(tail.group(0)):
        # Drop the tail's first word and try what is left of it.
        rest = re.match(r"\s+\S+", tail.group(0))
        start = tail.start() + (rest.end() if rest else len(tail.group(0)))
        tail = _TAIL.search(" " + what, start) if start < len(what) + 1 else None
    if tail is not None and not _has_time(tail.group(0)):
        tail = None
    tail_text = tail.group(0) if tail else ""
    what_text = (" " + what)[:tail.start()] if tail else what
    moment, slot_rest = _when(head + " " + tail_text, now, day_rule)
    if moment is not None and any(p.search(slot_rest) for p in (_AT, _BARE, _NAMED, _IN_PHRASE)):
        return None, slot_rest + " " + joiner.group(0) + what_text  # two times: she asks
    return moment, slot_rest + " " + joiner.group(0) + what_text


def _what(rest: str) -> tuple[str, str]:
    """What to be reminded of, and the word that joins it ("to", or "about" for "about"/"of"): the words after it,
    without the request words. No such words: DEFAULT_TEXT."""
    words = _INTENT.sub(" ", rest)
    words = re.sub(r"\b(please|can you|could you|would you|hey amika|amika|okay|ok)\b[,.]?", " ", words, flags=re.I)
    match = re.search(r"\b(to|that|about|of)\b\s+(.*)", words, re.I)
    joiner = "about" if match and match.group(1).lower() in ("about", "of") else "to"
    what = match.group(2) if match else words
    what = re.sub(r"\s+", " ", what).strip(" ,.!?")
    return joiner, what[:MAX_TEXT] or DEFAULT_TEXT


def _spoken_time(moment: datetime) -> str:
    hour = moment.hour % 12 or 12
    suffix = "am" if moment.hour < 12 else "pm"
    return f"{hour}{suffix}" if moment.minute == 0 else f"{hour}:{moment.minute:02d}{suffix}"


def _you(what: str) -> str:
    """The user's words, turned to hers: "call my mom" -> "call your mom"."""
    swaps = {"my": "your", "me": "you", "i": "you", "i'm": "you're", "myself": "yourself", "mine": "yours"}
    return " ".join(swaps.get(w.lower(), w) for w in what.split(" "))


def answer(text: str, context_time: Optional[str] = None, zone: Optional[str] = None,
           now: Optional[datetime] = None, day_from: Optional[str] = None) -> Optional[ReminderAnswer]:
    """None when the turn is not a reminder request (her brain answers it). Otherwise her line, and the reminder when
    the time could be read and is within the next 48 hours. `day_from` (round 40): the time of the turn that gave the
    order, for an order their answer to "Morning or evening?" completed: its day words ("tomorrow", "on Friday") are
    read against that turn's clock, so a midnight between the two turns does not move the day; the line and the
    48 hours go by now."""
    if not asks_for_reminder(text):
        return None
    local_now = _now(context_time, zone, now or datetime.now(dt_timezone.utc))
    read_at = _now(day_from, zone, local_now) if day_from else local_now
    moment, rest = _when_slotted(clock_words(text), read_at, day_rule=True)
    if moment is _UNCLEAR:
        return ReminderAnswer(text=MORNING_OR_EVENING)
    if moment is None or _utc(moment) <= _utc(local_now) or _utc(moment) - _utc(local_now) > MAX_AHEAD:
        return ReminderAnswer(text=CANNOT_SET)
    joiner, what = _what(rest)
    reminder = Reminder(id=str(uuid.uuid4()), at=moment.strftime("%H:%M"), day=moment.strftime("%Y-%m-%d"),
                        fire_at=moment.isoformat(timespec="seconds"), text=what)
    when = f"at {_spoken_time(moment)}"
    days = (moment.date() - local_now.date()).days
    if days == 1:
        when = f"tomorrow {when}"
    elif days > 1:
        when = f"on {moment.strftime('%A')} {when}"
    line = (f"Okay. I'll remind you {when}." if what == DEFAULT_TEXT
            else f"Okay. I'll remind you {when} {joiner} {_you(what)}.")
    return ReminderAnswer(text=line, reminder=reminder)


def asked_for(text: str) -> str:
    """What the user asked to be reminded of, whatever the time words say (also on the "I can't set that one" path)."""
    rest = _when_slotted(text, datetime.now(dt_timezone.utc))[1]
    return _what(rest)[1]


def words_flag(text: str) -> bool:
    """The phrase backstop on the user's sentence, and on what is to be reminded said as their own wish: "remind me at 4pm to
    end it all" does not read as a statement, "I want to end it all" does."""
    what = asked_for(text)
    return backstop.matches(text) or (what != DEFAULT_TEXT and backstop.matches(f"I want to {what}"))


async def vet(asked: Optional[ReminderAnswer], text: str, screening) -> tuple[Optional[ReminderAnswer], Optional[Care]]:
    """Before anything is booked: the turn's screening is finished first (the guard's verdict, when one is up, within
    the usual wait), and the words are read by the backstop. Returns the answer to give (None: her brain answers the
    turn, no reminder) and the turn's care, already final: the caller must not finish the screening again.
    `screening` is the turn's crisis.Screening, or None (no crisis screen loaded)."""
    if asked is None:
        return None, None
    care = await screening.finish() if screening is not None else None
    flagged = words_flag(text) or (care is not None and care.kind == "crisis" and bool(care.sources))
    if not flagged:
        return asked, care
    # The backstop flagged what is to be reminded: the card shows as it would for "I want to <what>". Only while the
    # card is on (Settings); with it off, nothing is booked all the same.
    if screening is not None and screening.crisis and (care is None or care.kind != "crisis" or not care.sources):
        from .schemas import Care
        notes = list(care.notes) if care is not None else []
        care = Care(categories=["self_harm"], sources=["phrase"], notes=notes)
    return None, care


# Round 38 (the lead): a second kind, an order to her to ask them later. Read only here; speaks-first books it (its
# slot, its frame, its cancel). A closed grammar: the order opens its clause (after fillers, "can you", "I want you
# to" or a time), is one of five order words, and carries a time at either end of what follows it, or before it. No
# subject, no negation, no question about the past; with no time it stays talk. HandsReminder.askBack ports this.
ASK_BACK_CANNOT = "I can't set that check-in yet. Tell me when this week, like tomorrow, Friday at 5 or in 2 hours."
_HOUR_WORD = r"(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"
_NUM_NC = r"(?:\d{1,3}|" + _NUMBER_WORD + r"|a|an|half an)"
_CLOCK_TEXT = (r"(?:\d{1,2}(?:[:.][0-5]\d)?|" + _HOUR_WORD + r"(?:[\s-](?:oh[\s-])?" + _NUMBER_WORD + r")?"
               r"|(?:half|quarter)\s+past\s+(?:\d{1,2}|" + _HOUR_WORD + r")|quarter\s+to\s+(?:\d{1,2}|" + _HOUR_WORD + r"))")
_PART_WORD = r"(?:morning|afternoon|evening|night)"
_ASK_CLOCK = (r"(?:at|by|around|after)\s+(?:" + _CLOCK_TEXT + r"(?:\s*(?:a\.?m\.?|p\.?m\.?|o'?clock))?|noon|midday|midnight)"
              r"|\d{1,2}(?:[:.][0-5]\d)?\s*(?:a\.?m\.?|p\.?m\.?)"
              r"|in\s+" + _NUM_NC + r"\s*(?:minutes?|mins?|hours?|hrs?)")
_ASK_DAY = (r"(?:tomorrow|today|tonight|this\s+(?:evening|afternoon|morning))(?:\s+" + _PART_WORD + r")?"
            r"|(?:(?:on|this|next)\s+)?(?:" + "|".join(_DAYS) + r")(?:\s+" + _PART_WORD + r")?"
            r"|in\s+the\s+(?:morning|afternoon|evening)")
# A when she cannot keep this week: she says so ("couldn't set") rather than leave it to talk.
_ASK_UNSET = (r"next\s+(?:week|month)|in\s+(?:\d{1,3}|" + _NUMBER_WORD + r"|a|a\s+few|a\s+couple\s+of)\s+(?:days?|weeks?|months?)")
_ASK_CHUNK = r"(?:" + _ASK_CLOCK + r"|" + _ASK_DAY + r"|" + _ASK_UNSET + r")"
_ASK_ORDER = re.compile(r"\b(ask me|check in with me|check on me|follow up with me|ask(?=\s+how\b))(?![\w'])", re.I)
_ASK_OPENER = r"(?:hey|hi|ok|okay|so|and|then|also|just|amika|um|uh|oh|well|now|alright|right|please)"
_ASK_POLITE = r"(?:can you|could you|would you|will you|i want you to|i'd like you to|i would like you to|i need you to)"
_ASK_AFTER = r"(after\s+(?:[\w']+\s+){0,3}?[\w']+)\s+(?=" + _ASK_CHUNK + r"(?![\w']))"
_ASK_LEAD = re.compile(r"^\W*(?:" + _ASK_OPENER + r"\b\W*)*(?:" + _ASK_AFTER + r")?(?:" + _ASK_CHUNK + r"(?![\w'])\W*)*"
                       r"(?:" + _ASK_OPENER + r"\b\W*)*(?:" + _ASK_POLITE + r"\b\W*)?(?:(?:please|just)\b\W*)?$", re.I)
_ASK_TIME_ONLY = re.compile(r"^\W*(?:" + _ASK_OPENER + r"\b\W*)*(?:" + _ASK_AFTER + r")?(?:" + _ASK_CHUNK + r"(?![\w'])\W*)+$",
                            re.I)
_ASK_BOUNDARY = re.compile(r"[.!?;,]+(?:\s+|$)|\s[-–—]+\s|\s+(?:and|so|but|then)\s+", re.I)
_ASK_STOP = re.compile(r"(?<![ap]\.m)[.!?;](?=\s|$)|\s[-–—]+\s"
                       r"|,\s*(?=(?:i|i'm|i've|i'll|i'd|it|it's|that|that's|because|cause|cos|since|but)\b)", re.I)
# "okay" ends their thing ("if the test went okay"); only a tag after a comma ("..., okay?") is taken off (round 39 a).
_ASK_TAIL_WORD = r"(?:please|thanks|thank you|for me|amika|then|too|anymore|any more|after all)"
_ASK_EDGE_LEAD = re.compile(r"^[\s,]*(?:(?:(?:and|or)\s+)?(" + _ASK_CHUNK + r")|please)(?![\w'])", re.I)
_ASK_EDGE_TRAIL = re.compile(r"(?:(?<![\w'])(?:(" + _ASK_CHUNK + r")|" + _ASK_TAIL_WORD + r")|,\s*(?:okay|ok))[\s,.!?]*$", re.I)
# Round 39 (e): an after-phrase first, then its day or clock: "ask me after my appointment on Friday how it went".
_ASK_QUESTION_WORD = r"(?:how|if|whether|what|why|when|who|where|which)\b"
_ASK_AFTER_FIRST = re.compile(r"^\s*(after\s+(?:(?!" + _ASK_QUESTION_WORD + r")[\w']+\s+){0,3}?(?!" + _ASK_QUESTION_WORD
                              + r")[\w']+)\s+(?=" + _ASK_CHUNK + r"(?![\w']))", re.I)
# Round 39 (c, d): what may follow a take-back order: nothing, a when, "about <X>" or "how <X>".
_ASK_TAKE_THING = re.compile(r"^(?:about|how)\b", re.I)
_ASK_CLOCK_ONLY = re.compile(r"^(?:" + _ASK_CLOCK + r")$", re.I)
_ASK_UNSET_ONLY = re.compile(r"^(?:" + _ASK_UNSET + r")$", re.I)
_ASK_PART = re.compile(r"\b(morning|afternoon|evening|night)\b", re.I)
_ASK_THING_AFTER = re.compile(r"(?:^|\s)after\s+(?:[\w']+\s+){0,3}[\w']+$", re.I)
# "at 10 9", "at 7 oh 15": minutes she cannot read (HandsReminder.unreadable, which the iPhone's reminders also ask on).
_ASK_UNREADABLE = re.compile(r"\b(?:at|for|by)\s+\d{1,2}\s+(?:\d|[6-9]\d)\b(?!\s*(?:[:.]\d|minutes?|mins?|hours?|hrs?|seconds?|secs?|days?|weeks?|times?))|\b(?:at|for|by)\s+(?:\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\s+oh\s+(?:[1-9]\d|ten|eleven|twelve|\w+teen|twenty|thirty|forty|fifty)\b", re.I)
_ASK_VERB = {"ask me": "ask you", "ask": "ask you", "check in with me": "check in with you",
             "check on me": "check on you", "follow up with me": "follow up with you"}


def _ask_edges(rest: str, before: tuple[str, ...] = ()) -> tuple[str, list[str], list[str]]:
    """What follows the order, its times taken off either end: (thing, times before it, times after it). A time at the
    end of a kind already said (a clock, or a day) is part of the thing: "ask me tomorrow how I did today"."""
    lead: list[str] = []
    trail: list[str] = []
    while True:
        m = _ASK_EDGE_LEAD.search(rest)
        if not m:
            break
        if m.group(1):
            lead.append(m.group(1))
        rest = rest[m.end():]
    said = {bool(_ASK_CLOCK_ONLY.match(t)) for t in (*before, *lead)}
    while True:
        m = _ASK_EDGE_TRAIL.search(rest)
        if not m:
            break
        if m.group(1):
            kind = bool(_ASK_CLOCK_ONLY.match(m.group(1)))
            if kind in said:
                break
            said.add(kind)
            trail.insert(0, m.group(1))
        rest = rest[:m.start()]
    return rest.strip(" ,.!?\t"), lead, trail


def _ask_order(flat: str):
    """The order to her and the times said before it in its clause or the clause before: (match, times, after phrase)."""
    for m in _ASK_ORDER.finditer(flat):
        parts = _ASK_BOUNDARY.split(flat[:m.start()])
        last = parts[-1]
        lead = _ASK_LEAD.match(last)
        if not lead:
            continue
        after = lead.group(1)
        times = [c for c in re.findall(r"(?<![\w'])" + _ASK_CHUNK + r"(?![\w'])", last[lead.end(1):] if after else last, re.I)]
        if not times and len(parts) > 1:
            pre = _ASK_TIME_ONLY.match(parts[-2])
            if pre:
                after = pre.group(1)
                times = re.findall(r"(?<![\w'])" + _ASK_CHUNK + r"(?![\w'])", parts[-2][pre.end(1):] if after else parts[-2], re.I)
        return m, times, after
    return None


def ask_back(text: str, context_time: Optional[str] = None, zone: Optional[str] = None,
             now: Optional[datetime] = None) -> Optional[ReminderAnswer]:
    """None when the turn is not an order to ask them later (talk, or a reminder). Otherwise her line, and `ask_back`
    when its time could be read; with a time she cannot keep this week, her "can't set" line of its own kind."""
    flat = (text or "").replace("’", "'")
    if _TAKEN_BACK.search(flat) or asks_for_reminder(flat):
        return None
    found = _ask_order(flat)
    if found is None:
        return None
    m, before, after_phrase = found
    rest = flat[m.end():]
    stop = _ASK_STOP.search(rest)
    if stop:
        rest = rest[:stop.start()]
    if m.group(1).lower() == "ask":  # "ask how ...": the thing starts at "how"
        rest = " " + rest.lstrip()
    if not after_phrase and not _ASK_EDGE_LEAD.search(rest):
        first = _ASK_AFTER_FIRST.match(rest)
        if first:
            after_phrase, rest = first.group(1), rest[first.end():]
    thing, lead, trail = _ask_edges(rest, tuple(before))
    if trail:  # round 39 (b): "<thing> after my <event> on <day>": the after-phrase is the when, not the thing
        inner = _ASK_THING_AFTER.search(thing)
        if inner and thing[:inner.start()].strip(" ,"):
            after_phrase = after_phrase or thing[inner.start():].strip()
            thing = thing[:inner.start()].strip(" ,")
    times = before + lead + trail
    if not times:
        return None
    local_now = _now(context_time, zone, now or datetime.now(dt_timezone.utc))
    cannot = ReminderAnswer(text=ASK_BACK_CANNOT, kind="ask_back")
    if _ASK_UNREADABLE.search(clock_words(flat[m.end():].lower())):
        return cannot
    if any(_ASK_UNSET_ONLY.match(t) for t in times):
        return cannot
    clocks = [t for t in times if _ASK_CLOCK_ONLY.match(t)]
    days = [t for t in times if not _ASK_CLOCK_ONLY.match(t)]
    if len(clocks) > 1 or len(days) > 1:
        return cannot
    after = bool(after_phrase) or bool(thing and (thing.lower().startswith("after ") or _ASK_THING_AFTER.search(thing)))
    if clocks and re.match(r"after\b", clocks[0], re.I):
        after = True
    said = " ".join(re.sub(r"^(?:around|after)\b", "at", t, flags=re.I) for t in times)
    cw = clock_words(said)
    lower = cw.lower()
    tonight = bool(_TONIGHT.search(lower)) and not re.search(r"\b(?:tomorrow|today|this\s+(?:morning|afternoon))\b", lower)
    part_m = None if tonight else _ASK_PART.search(lower)
    part = part_m.group(1).lower() if part_m else None
    if re.search(r"\btonight\b", lower):
        part = None
    if _TOMORROW.search(lower):
        offset: Optional[int] = 1
    elif _WEEKDAY.search(lower):
        offset = _weekday(_WEEKDAY.search(lower), local_now)
    elif re.search(r"\b(?:today|tonight|this)\b", lower):
        offset = 0
    else:
        offset = None
    if clocks:
        moment, _ = _when(cw, local_now, day_rule=True)
        if moment is _UNCLEAR:
            return ReminderAnswer(text=MORNING_OR_EVENING, kind="ask_back")
        if moment is None or _utc(moment) <= _utc(local_now) or _utc(moment) - _utc(local_now) > MAX_AHEAD:
            return cannot
        day, at = moment.strftime("%Y-%m-%d"), moment.strftime("%H:%M")
        ahead = (moment.date() - local_now.date()).days
    else:
        if offset is None:  # "in the morning": this one, or tomorrow's once it has gone
            ends = {"morning": 12, "afternoon": 17, "evening": 21}
            offset = 0 if local_now.hour < ends.get(part or "", 24) else 1
        ahead = offset
        day, at = (local_now.date() + timedelta(days=offset)).strftime("%Y-%m-%d"), None
        moment = None
    if not thing:
        thing = after_phrase
    verb = _ASK_VERB[m.group(1).lower()]
    if at is not None:
        when = f"at {_spoken_time(moment)}"
        when = when if ahead == 0 else (f"tomorrow {when}" if ahead == 1 else f"on {moment.strftime('%A')} {when}")
    elif tonight:
        when = "tonight"
    else:
        name = (local_now.date() + timedelta(days=ahead)).strftime("%A")
        if ahead == 0:
            when = "today" if part is None else ("tonight" if part == "night" else f"this {part}")
        else:
            when = ("tomorrow" if ahead == 1 else f"on {name}") + (f" {part}" if part else "")
    if not thing:
        line = f"Okay. I'll {verb} {when}."
    elif thing.lower().startswith("after "):
        line = f"Okay. I'll {verb} {_you(thing)} {when}."
    else:
        line = f"Okay. I'll {verb} {when} {_you(thing)}."
    return ReminderAnswer(text=line, kind="ask_back",
                          ask_back=AskBack(thing=thing or None, day=day, at=at, tonight=tonight, after=after, part=part))


_ASK_TAKE_ORDER = re.compile(r"^\W*(?:(?:" + _ASK_OPENER + r"|actually|no|oh)\b\W*)*(?:don't|do not|no need to|you don't need to"
                             r"|you do not need to|you don't have to|you do not have to)\s+(?:ask me|check in with me|check on me"
                             r"|follow up with me)(?![\w'])", re.I)
_ASK_TAKE_NOUN = re.compile(r"^\W*(?:(?:" + _ASK_OPENER + r"|actually|no|oh)\b\W*)*(?:never ?mind|forget(?: about)?|cancel|skip|scrap"
                            r"|drop)\s+(?:the|my|that|this|tomorrow's|tonight's|today's)\s+(?:check-?ins?|check ins?|follow-?ups?"
                            r"|follow ups?|ask-?backs?)(?![\w'])", re.I)


def ask_back_taken_back(text: str) -> Optional[AskBackTakenBack]:
    """A later order taking a booked ask-back back, read whole (D-434): "don't ask me about the interview" (its thing as
    typed), "never mind the check-in", "don't check in with me tomorrow" (no thing). None for anything else."""
    flat = (text or "").replace("’", "'").strip()
    stop = _ASK_STOP.search(flat)
    if stop and flat[stop.end():].strip():
        return None  # more than one sentence: not this closed form
    m = _ASK_TAKE_ORDER.match(flat) or _ASK_TAKE_NOUN.match(flat)
    if not m:
        return None
    thing, _, _ = _ask_edges(flat[m.end():])
    if m.re is _ASK_TAKE_NOUN and thing:
        return None
    if thing and not _ASK_TAKE_THING.match(thing):
        return None  # "don't ask me why ...", "don't ask me, ask Sam": talk, or a redirect, not a take-back
    return AskBackTakenBack(thing=thing or None)
