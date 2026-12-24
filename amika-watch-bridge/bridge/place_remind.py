"""Place reminders: "remind me to call Jo when I get home", "when I leave work, remind me to buy bread", "remind me to
get milk next time I'm at the store" (docs/briefs/place-remind.md). AmikaCore HandsPlaceRemind.swift is the same
rules for the iPhone, which is the only one that watches a place: tools/gen_place_remind_vectors.py holds both ports
to one result (Fixtures/place_remind_vectors.json).

The Bridge never books a place reminder (the Mac cannot know where the person's iPhone is). This port reads the ask
so the Bridge's reminder route can leave it to the iPhone, and so the real-task bench scores both ports alike.

A closed grammar (D-431/D-434), precision first: the whole utterance is an order to her ("remind me", "set a
reminder") with one place clause ("when I get home", "when I leave work", "when I get to <place>", "next time I'm at
<place>"). Home and work are the person's own, set once in Settings; any other place is their words, which the
iPhone looks up on the map and reads back for a yes. A place they own that she does not know ("my mom's") or a place
she cannot tell ("there") gets her one honest line. "I get to sleep", "when I get to know her" are talk.
"""
from __future__ import annotations

import re
from typing import Optional

from pydantic import BaseModel

from . import backstop

MAX_TEXT = 120

# memory.py `straight` (MemoryRules.marks): the apostrophe marks keyboards and dictation write in place of '.
_MARKS = dict.fromkeys(map(ord, "\u2019\u2018\u00b4\u0060\u02bc\u02b9\u02bb\u2032\u201b\uff07"), "'")

_LEAD = r"^(?:(?:hey|hi|ok|okay)[,\s]+)?(?:amika[,\s]+)?(?:please\s+)?(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?"
_ORDER = r"(?:remind me|set (?:a|me a) reminder)"
_WHEN = r"(?:when|once|as soon as|after|next time)"
# "I get", "I'm", "I get back", "I come back": arriving.
_ARRIVE = r"(?:i (?:get|arrive|come|reach|make it|go|walk)|i'm|im|i am)(?:\s+back)?"
_LEAVE = r"(?:i (?:leave|head out of|get out of|walk out of|step out of)|i'm leaving|im leaving|i am leaving)"
_HOME = r"(?:home|my house|my place|the house)"
_WORK = r"(?:work|the office|my office)"
_PLACE = r"((?:the\s+)?[a-z0-9][a-z0-9'&.-]*(?:\s+[a-z0-9'&.-]+){0,5})"
# A day word after the place changes nothing: a place reminder rings at the next arrival or leaving.
_TAIL = r"(?:\s+(?:today|tonight|later|later today))?"

# (pattern, trigger, place): each read on the place clause alone, whole. The order matters: home and work before a
# named place.
PATTERNS: list[tuple[str, str, str]] = [
    (r"^" + _WHEN + r"\s+" + _ARRIVE + r"\s+(?:(?:to|at)\s+)?" + _HOME + _TAIL + r"$", "arrive", "home"),
    (r"^" + _WHEN + r"\s+" + _ARRIVE + r"\s+(?:in\s+)?(?:to|at)\s+" + _WORK + _TAIL + r"$", "arrive", "work"),
    (r"^" + _WHEN + r"\s+" + _LEAVE + r"\s+" + _HOME + _TAIL + r"$", "leave", "home"),
    (r"^" + _WHEN + r"\s+" + _LEAVE + r"\s+" + _WORK + _TAIL + r"$", "leave", "work"),
    (r"^" + _WHEN + r"\s+" + _ARRIVE + r"\s+(?:to|at)\s+" + _PLACE + _TAIL + r"$", "arrive", "named"),
    (r"^" + _WHEN + r"\s+" + _LEAVE + r"\s+" + _PLACE + _TAIL + r"$", "leave", "named"),
    # "when I get there": a place she cannot tell (`_UNKNOWN`).
    (r"^" + _WHEN + r"\s+" + _ARRIVE + r"\s+(there)" + _TAIL + r"$", "arrive", "named"),
]
_COMPILED = [(re.compile(p, re.I), trigger, place) for p, trigger, place in PATTERNS]
_TAIL_END = re.compile(r"\s+(?:today|tonight|later|later today)$", re.I)

# Where the place clause starts: "when I", "once I'm", "next time I".
WHEN_START = r"\b(?:for\s+)?" + _WHEN + r"\s+(?:i|i'm|im)\b"
_WHEN_START = re.compile(WHEN_START, re.I)
_ORDER_AT_START = re.compile(_LEAD + _ORDER + r"\b", re.I)
# "When I get home, remind me to call Jo": the place clause first.
ORDER_AFTER = r"[,\s]+(?:(?:please|amika)[,\s]+)*(?:(?:can|could|would|will)\s+you\s+(?:please\s+)?)?" + _ORDER + r"\b"
_ORDER_AFTER = re.compile(ORDER_AFTER, re.I)
_JOINED = re.compile(r"^(to|about)\s+(.+)$", re.I)
# A time as well as the place ("at 5", "tomorrow", "on Friday", "in 20 minutes"): one reminder is one or the other,
# and she says so (`WITH_TIME`) rather than drop the time. "today", "tonight", "later" stay day words (`_TAIL`).
TIME = (r"\b(?:at\s+\d{1,2}(?::\d{2})?(?:\s*(?:am|pm|a\.m\.|p\.m\.|o'clock))?|at\s+(?:noon|midnight)|tomorrow"
        r"|this\s+(?:morning|afternoon|evening)|on\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)"
        r"|in\s+(?:a|an|\d+)\s+(?:minutes?|hours?|days?))(?![\w])")
_TIME = re.compile(TIME, re.I)
_TIME_END = re.compile(r"(?:[,\s]+" + TIME + r")+$", re.I)
_TIME_WHOLE = re.compile(r"^(?:" + TIME + r"[,\s]*)+$", re.I)

# Not a place to go: "when I get to sleep", "when I get to know her", "when I get to the end of it".
_TALK = re.compile(r"^(?:sleep|bed|know|be|see|the point|the end|the bottom|grips|heaven|the other side|work on|go|do"
                   r"|have|feel|think|talk|a point)\b|^(?:it|that|this|them|him|her|you|me|us)$", re.I)
# A place she cannot find on a map: "there", "back", "my mom's", "her place".
_UNKNOWN = re.compile(r"^(?:there|back|here|that place|this place)$|\b(?:my|your|his|her|their|our)\b", re.I)


class PlaceRemindAsk(BaseModel):
    """What a place reminder asks. `place`: home, work or named (`name` is their words for it). `what`: their words for
    what to be reminded of, or None ("remind me when I get home": she asks what)."""
    trigger: str  # arrive | leave
    place: str  # home | work | named
    name: Optional[str] = None
    what: Optional[str] = None
    joiner: str = "to"  # "to", or "about" for "about"/"of"


class PlaceRemindRead(BaseModel):
    """`ask` for a place reminder she can take; `not_a_place` when the place is theirs or vague ("my mom's",
    "there"): she says she knows home, work, or a place she can find."""
    ask: Optional[PlaceRemindAsk] = None
    not_a_place: bool = False
    with_time: bool = False  # a time as well as the place: she says one reminder is one or the other


def said(text: str) -> str:
    """Their words as the rules read them: marks straightened, one space, no end punctuation (their case is kept for
    what they said; every rule reads case-blind)."""
    s = " ".join(text.translate(_MARKS).split())
    s = s.rstrip(" ?.!")
    if s.lower().endswith(" please"):
        s = s[: -len(" please")].rstrip(" ,")
    return s


def place_clause(fragment: str) -> Optional[tuple[str, str, Optional[str]]]:
    """(trigger, place, name) when the fragment is one place clause, whole; None otherwise. A time at its end
    ("when I leave work tomorrow") is not part of the place (`read` marks it `with_time`)."""
    frag = _TIME_END.sub("", fragment.strip(" ,"))
    for regex, trigger, place in _COMPILED:
        m = regex.match(frag)
        if not m:
            continue
        if place != "named":
            return trigger, place, None
        name = _TAIL_END.sub("", m.group(1).strip(" ,."))
        return trigger, place, name
    return None


def _what(words: str) -> tuple[Optional[str], str]:
    """(what, joiner) from "to call Jo" / "about the meeting"; (None, "to") when there is none."""
    w = words.strip(" ,")
    if w.endswith(" for"):
        w = w[: -len(" for")].rstrip(" ,")
    if not w:
        return None, "to"
    m = _JOINED.match(w)
    if not m:
        return "", "to"  # words that are not "to ..." or "about ...": not this form
    joiner = "about" if m.group(1).lower() == "about" else "to"
    what = m.group(2).strip(" ,")[:MAX_TEXT]
    return (what or None), joiner


def _ask(clause: tuple[str, str, Optional[str]], what: Optional[str], joiner: str) -> Optional[PlaceRemindRead]:
    trigger, place, name = clause
    if place == "named":
        if name is None:  # a named place always carries its name (place_clause)
            return None
        if _TALK.match(name):
            return None
        if _UNKNOWN.search(name):
            return PlaceRemindRead(not_a_place=True)
    return PlaceRemindRead(ask=PlaceRemindAsk(trigger=trigger, place=place, name=name, what=what, joiner=joiner))


def read(text: str) -> Optional[PlaceRemindRead]:
    """A place reminder ask, or None (not one: the time reminders, her brain or the other hands take the turn)."""
    s = said(text)
    order = _ORDER_AT_START.match(s)
    if order:
        rest = s[order.end():].strip(" ,")
        starts = [m.start() for m in _WHEN_START.finditer(rest)]
        if not starts:
            return None
        # "remind me to call Jo when I get home": what, then the place clause to the end.
        for start in starts:
            clause = place_clause(re.sub(r"^for\s+", "", rest[start:], flags=re.I))
            if clause is None:
                continue
            what, joiner = _what(rest[:start])
            if what == "":
                break  # not "to ..." first: the place clause may come first (below)
            return _timed(_ask(clause, what, joiner), s)
        # "remind me when I get home to call Jo": the place clause first, then " to ..." or " about ...";
        # "remind me tomorrow when I get to work to email Sam": a time before it.
        lead = rest[: starts[0]]
        if starts[0] == 0 or _TIME_WHOLE.match(lead):
            clause_part = rest[starts[0]:]
            for m in re.finditer(r"[,\s]+(?=(?:to|about)\s)", clause_part):
                clause = place_clause(re.sub(r"^for\s+", "", clause_part[: m.start()], flags=re.I))
                if clause is None:
                    continue
                what, joiner = _what(clause_part[m.end():])
                if not what:
                    return None
                return _timed(_ask(clause, what, joiner), s)
        return None
    # "When I get home, remind me to call Jo."
    first = _WHEN_START.match(s)
    if not first:
        return None
    for m in _ORDER_AFTER.finditer(s):
        clause = place_clause(s[: m.start()])
        if clause is None:
            continue
        what, joiner = _what(s[m.end():])
        if what == "":
            return None
        return _timed(_ask(clause, what, joiner), s)
    return None


def _timed(read: Optional[PlaceRemindRead], words: str) -> Optional[PlaceRemindRead]:
    """The read, marked `with_time` when their words name a time too."""
    if read is not None and read.ask is not None and _TIME.search(words):
        read.with_time = True
    return read


def asks(text: str) -> bool:
    return read(text) is not None


def flagged(text: str) -> bool:
    """crisis-late (audit hole 6): the phrase vet reads the whole sentence and the first "to" clause, so a place clause can
    hide the wish ("remind me to say goodbye to everyone when I get to the bridge"). The parsed wish is read as their own
    ("I want to <what>"), with its place ("<what> <place>"), and so is every "to ..." tail ("remind me when I get to the
    roof to end it all"). AmikaCore HandsPlaceRemind.flagged is the same."""
    s = said(text)
    reads: list[str] = []
    found = read(text)
    if found is not None and found.ask is not None and found.ask.what:
        reads.append(f"I want to {found.ask.what}")
        reads.append(f"{found.ask.what} {found.ask.name or found.ask.place}")
    for m in re.finditer(r"\bto\s+", s, flags=re.I):
        reads.append("I want to " + s[m.end():])
    return any(backstop.matches(r) for r in reads)


# --- her lines (AmikaCore HandsPlaceRemind, the same words) ---

NOT_A_PLACE = ("I can remind you at home, at work, or at a place I can find on the map. "
               "Tell me the place's name or address.")
NO_WHAT = "What should I remind you of? Say it like this: remind me to call Jo when I get home."
WITH_TIME = ("I can remind you at a time or at a place, but not both in one reminder yet. Say one of them: "
             "remind me to call Jo at 5, or remind me to call Jo when I get home.")


def _you(what: str) -> str:
    """Their words, turned to hers: "call my mom" -> "call your mom" (reminders.py `_you`)."""
    swaps = {"my": "your", "me": "you", "i": "you", "i'm": "you're", "myself": "yourself", "mine": "yours"}
    return " ".join(swaps.get(w.lower(), w) for w in what.split(" "))


def where(trigger: str, place: str, name: Optional[str]) -> str:
    """"get home", "get to work", "get to Trader Joe's", "leave home", "leave work", "leave the gym"."""
    label = {"home": "home", "work": "work"}.get(place, name or "there")
    if trigger == "leave":
        return f"leave {label}"
    return "get home" if place == "home" else f"get to {label}"


def _thing(ask: PlaceRemindAsk) -> str:
    return f"{ask.joiner} {_you(ask.what or 'your reminder')}"


# Where a place reminder is listed on the iPhone (PlaceRemindersScreen), said in the confirmation.
LISTED = "It's listed in Settings, What she can do, Place reminders."


def set_line(ask: PlaceRemindAsk, name: Optional[str] = None) -> str:
    """Her line once the place is watched, and where it is listed (AmikaCore Reach.placeRemindListed):
    "Okay. When you get home, I'll remind you to call your mom. It's listed in Settings, What she can do, Place reminders."."""
    return f"Okay. When you {where(ask.trigger, ask.place, name or ask.name)}, I'll remind you {_thing(ask)}. {LISTED}"


def confirm_line(ask: PlaceRemindAsk) -> str:
    """Ask first, with home or work known: her question before it is set."""
    return f"When you {where(ask.trigger, ask.place, ask.name)}, remind you {_thing(ask)}? Say yes and I'll set it."


def read_back(ask: PlaceRemindAsk, found: str, distance: str) -> str:
    """A named place, as the map found it, read back for their yes."""
    verb = "leave" if ask.trigger == "leave" else "get there"
    return f"{found}, {distance} from here? Say yes and I'll remind you {_thing(ask)} when you {verb}."


def need_anchor(place: str) -> str:
    """Home or work not set yet: she asks the first time."""
    return f"I don't know where {place} is yet. What's the address? You can also set it in Settings."


def anchor_read_back(ask: PlaceRemindAsk, address: str) -> str:
    """The address they gave for home or work, as the map found it, read back for their yes."""
    verb = "leave" if ask.trigger == "leave" else "get there"
    return f"Is {ask.place} {address}? Say yes and I'll remember it, and remind you {_thing(ask)} when you {verb}."


def arrived(trigger: str, place: str, name: Optional[str]) -> str:
    label = {"home": "home", "work": "work"}.get(place, name or "there")
    if trigger == "leave":
        return f"You've left {label}."
    return "You're home." if place == "home" else f"You're at {label}."


def fire_line(ask: PlaceRemindAsk, name: Optional[str] = None, plain: bool = False) -> str:
    """Her reminder when they arrive or leave, written when it is set (no model at fire time). `plain`: during a care
    episode, the same reminder in plain words."""
    head = arrived(ask.trigger, ask.place, name or ask.name)
    what = _you(ask.what or "your reminder")
    if plain:
        return f"{head} Reminder: {what}."
    return f"{head} You wanted me to remind you {ask.joiner} {what}."
