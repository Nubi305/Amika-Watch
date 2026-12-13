"""Her memory, kept across restarts: a rolling transcript and what she knows of his life, in one SQLite file.

The file lives in the user's Application Support folder (config.data_dir), never in the repository (`MemoryStore`
refuses a path inside this checkout). Nothing leaves the Mac, and no word of his is logged. The Bridge's Delete All
(POST /api/build_f/wipe on the brain or the gateway) calls `wipe()`, which removes the file and its journal and starts
an empty one: no backup is kept (OpenAmika keeps one; here Delete All means deleted).

- turns: what he said and what she said, one row per turn she finished saying (the brain archives a turn only when
  it was protected, complete and `speech_done`, as OpenAmika does). The newest `keep_turns` are kept.
- facts: what she knows of his life (docs/briefs/memory-life.md), each one line:
  - core: his name, where he lives, his work, his birthday (rules on his own words; a new one replaces the old).
  - said: what he told her about his life, in his own words, a sentence or two at a time (questions and small talk
    are not kept). One that carries a date ("my interview is on Friday") is an event: the day is worked out from when
    he said it (`event_on`), so it can be recalled on and after that day.
  - person: someone in his life, by name and relation ("Nora is his sister."), from "my sister Nora", "my boss is
    Priya", "Nora has a baby boy called Leo".
  - said (named:, favorite:, asked:): the older rules ("my dog is called Max", "remember that ...").
  - learned: what her model drew from an exchange in an idle moment (brain.py, the learn call), as short sentences;
    the first to go when her memory is full.
  A correction replaces what it corrects: a fact with the same key replaces the older one, and a sentence that says
  something changed ("I quit Harbor Books", "they moved football to Thursday", "I moved to Leeds") retires the older
  fact on the same topic. A replaced fact is kept only as history (`fact_history`), never in her prompt.

Recall (`recall`) picks what goes into her context for one message, within a fixed budget of about `budget_tokens`
tokens (every token is read again at every Talk; on an Intel CPU 35 to 60 ms each): his core facts, then the facts
that fit the message by meaning (stemmed words, everyday synonyms, the people the words point to, and, when an
embedding model is set, the closeness of the meaning), ranked by relevance and then by how recent they are, with the
events of the days around today; older exchanges come last, when there is room.
"""
from __future__ import annotations

import array
import functools
import hashlib
import math
import re
import sqlite3
import threading
import time
import unicodedata
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Callable, Iterable, Optional, Sequence

SCHEMA = """
CREATE TABLE IF NOT EXISTS turns (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    turn_id TEXT NOT NULL,
    at REAL NOT NULL,
    kind TEXT NOT NULL DEFAULT 'talk',      -- talk | note (she spoke first, from a note the Bridge gave her)
    user_text TEXT NOT NULL,
    reply_text TEXT NOT NULL,               -- what she said, plain
    reply_raw TEXT NOT NULL                 -- the same with her emotion tags: [casual_happy]"..."
);
CREATE TABLE IF NOT EXISTS facts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    key TEXT NOT NULL UNIQUE,
    kind TEXT NOT NULL,                     -- core | said | person | learned
    text TEXT NOT NULL,
    at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS fact_history (   -- facts a correction replaced: never in her prompt; Delete All removes them
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    key TEXT NOT NULL,
    kind TEXT NOT NULL,
    text TEXT NOT NULL,
    at REAL NOT NULL,
    replaced_at REAL NOT NULL
);
CREATE INDEX IF NOT EXISTS fact_history_key ON fact_history (key);  -- the re-key and forget read it by key (round 17)
CREATE TABLE IF NOT EXISTS meta (name TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS threads (        -- what a friend would ask about later (docs/FOLLOW_UP.md); Delete All removes them
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    key TEXT NOT NULL UNIQUE,               -- the key of the `said` fact that holds his words
    text TEXT NOT NULL,
    said_at REAL NOT NULL,
    event_on TEXT,                          -- ISO day of a dated one ("interview on Thursday"); NULL: undated ("mum's ill")
    state TEXT NOT NULL DEFAULT 'open',     -- open | asked (she raised it, once) | settled (he answered, or said how it went)
    asked_at REAL,
    settled_at REAL
);
"""
COLUMNS = {"event_on": "TEXT", "person": "TEXT", "vec": "BLOB"}  # added to facts by `_open` (older files lack them)
MAX_FACT_CHARS = 240# The apostrophe marks keyboards and speech-to-text write in place of ' (the iPhone's Smart Punctuation types the curly
# one): every rule reads his words with them straightened, so "I can’t eat gluten" is read as "I can't eat gluten".
# What she keeps and shows stays as he wrote it: a rule's match gives his own characters back (each mark is one
# character, so the offsets are the same). Lead, round 15; tests/test_memory_life.py lints that no rule reads around it.
_MARKS = str.maketrans({c: "'" for c in "’‘´`ʼʹʻ′‛＇"})


def straight(text: str) -> str:
    """His words with every apostrophe mark as '."""
    return text.translate(_MARKS)


class _Said:
    """A match read on straightened text, giving back his own characters."""
    __slots__ = ("_m", "string")

    def __init__(self, m: re.Match, string: str):
        self._m, self.string = m, string

    def group(self, *index):
        if len(index) > 1:
            return tuple(self.group(i) for i in index)
        i = index[0] if index else 0
        return None if self._m.start(i) < 0 else self.string[self._m.start(i):self._m.end(i)]

    __getitem__ = group

    def groups(self, default=None):
        return tuple(default if g is None else g for g in (self.group(i) for i in range(1, self._m.re.groups + 1)))

    def start(self, i=0):
        return self._m.start(i)

    def end(self, i=0):
        return self._m.end(i)

    def span(self, i=0):
        return self._m.span(i)


class _Rule:
    """re.compile for her memory's rules: search, match, fullmatch, finditer and sub read straightened text."""
    __slots__ = ("_p", "pattern", "flags")

    def __init__(self, pattern: str, flags: int = 0):
        self._p = re.compile(pattern, flags)
        self.pattern, self.flags = pattern, self._p.flags

    def search(self, text: str) -> Optional[_Said]:
        return _Said(m, text) if (m := self._p.search(straight(text))) else None

    def match(self, text: str) -> Optional[_Said]:
        return _Said(m, text) if (m := self._p.match(straight(text))) else None

    def fullmatch(self, text: str) -> Optional[_Said]:
        return _Said(m, text) if (m := self._p.fullmatch(straight(text))) else None

    def finditer(self, text: str) -> list[_Said]:
        return [_Said(m, text) for m in self._p.finditer(straight(text))]

    def sub(self, repl: str, text: str) -> str:
        out, at = [], 0
        for m in self._p.finditer(straight(text)):
            out += [text[at:m.start()], repl]
            at = m.end()
        return "".join(out) + text[at:]


_SAID_WORDS = frozenset({"he", "his", "him", "say", "said", "tell", "told"})
# What the learn call wraps his words in ("His mother's name is Linda", "He knows ...") says nothing he didn't
_LEARNED_WRAP = _SAID_WORDS | {"know", "name"}
CORE_KEYS = ("name", "home", "birthday", "work")
_WRAPPED = _Rule(r'^He said: "(.*)"$', re.S)


def _unwrapped(text: str) -> str:
    """A fact kept in his words without its wrapper: `He said: "I'm allergic to peanuts."` fits a message by what he
    said, not by "said" (the week run's morning note, "Say nothing about his life...", brought his peanut allergy into
    every note, run 47324361290, and she spoke of it instead of asking after his dad)."""
    m = _WRAPPED.match(text)
    return m.group(1) if m else text


BUDGET_TOKENS = 140  # her memory block's share of each Talk's prompt (the block before this change was 85 to 160)
EVENT_DAYS_BEFORE, EVENT_DAYS_AFTER = 2, 3  # an event comes to mind from 2 days before its day to 3 days after
_STOP = frozenset("""a an and are as at be but by do does for from had has have he her his i i'm im in is it its me my of on or
our she so that the their them then there they this to was we were what when where which who why will with you your about
just like really very not no yes ok okay oh hey hi hello amika can could would should did tell know remember
again also am been being get got getting go going gonna got how into it's i've i'd i'll let me mine more much now one
only out over own some still than that's then thing things think too up us want way well what's when's where's who's
day days today tonight tomorrow yesterday week time bit lot little back new old big all any anything every everyone
remind kind sort these those them they're there's here here's""".split())
_SMALL_TALK = frozenset("hi hello hey night morning bye thanks thank yes no ok okay sure cool nice great fine good".split())

# ------------------------------------------------------------------------------------------------ words and meaning
_IRREGULAR = {"gave": "give", "given": "give", "went": "go", "gone": "go", "ran": "run", "bought": "buy", "flew": "fly",
              "made": "make", "said": "say", "told": "tell", "took": "take", "taken": "take", "ate": "eat", "eaten": "eat",
              "drove": "drive", "driven": "drive", "met": "meet", "left": "leave", "felt": "feel", "wrote": "write",
              "sold": "sell", "won": "win", "lost": "lose", "broke": "break", "broken": "break", "came": "come",
              "saw": "see", "seen": "see", "began": "begin", "begun": "begin", "kept": "keep", "slept": "sleep",
              "children": "child", "kids": "kid", "men": "man", "women": "woman", "people": "person", "teeth": "tooth",
              "feet": "foot", "mice": "mouse", "wives": "wife", "lives": "live", "knives": "knife", "married": "marry",
              "marriage": "marry", "wedding": "wed", "mum's": "mum"}


@functools.lru_cache(maxsize=50_000)
def stem(word: str) -> str:
    """A light English stem: "dog's" and "dogs" find "dog", "running" finds "run", "married" finds "marry". Enough
    to match his words with each other; not a dictionary form."""
    w = re.sub(r"'s$|s'$", "", straight(word).lower().strip("'"))
    if w in _IRREGULAR:
        return _IRREGULAR[w]
    for suffix, keep in (("ies", "y"), ("ied", "y"), ("sses", "ss"), ("ness", ""), ("ments", ""), ("ment", ""),
                         ("ing", ""), ("edly", ""), ("ed", ""), ("ly", ""), ("es", ""), ("s", "")):
        if w.endswith(suffix) and len(w) - len(suffix) >= 3:
            if suffix == "s" and w.endswith(("ss", "us", "is")):
                break
            if suffix == "es" and not re.search(r"(ss|sh|ch|x|z|o)es$", w):
                continue
            base = w[: len(w) - len(suffix)] + keep
            if suffix in ("ing", "ed") and len(base) >= 4 and base[-1] == base[-2] and base[-1] not in "lsz":
                base = base[:-1]  # running -> run, planned -> plan
            elif suffix in ("ing", "ed") and re.search(r"[^aeiou][aeiouy][^aeiouwxy]$", base) and len(base) <= 4:
                base += "e"  # baking -> bake, hoped -> hope (short words only)
            return base
    return w


# Everyday words that mean the same thing in what he says; one group per line. Generic, not tuned to any test.
_SYNONYMS = [
    "dog pup puppy doggy hound", "cat kitten kitty", "pet dog cat",
    "mum mom mother mam mummy mommy ma", "dad father papa pa daddy", "parent mum dad",
    "sister sis", "brother bro", "nephew niece", "son boy", "daughter girl", "kid child baby",
    "wife husband partner spouse", "girlfriend boyfriend partner", "friend mate buddy pal",
    "boss manager lead supervisor", "colleague coworker", "neighbour neighbor",
    "work job office career employ company", "quit resign leave",
    "surgery operation op", "doctor gp physician", "hospital clinic", "dentist tooth",
    "marry wed engage", "home house flat apartment place", "live move", "car drive vehicle",
    "eat food meal dinner lunch breakfast diet allergic allergy", "cook bake kitchen",
    "run race marathon jog", "football soccer", "gym workout exercise", "birthday born",
    "film movie", "music band song", "garden vegetable tomato", "holiday vacation trip", "school college university",
    "worry worried nervous anxious scared afraid terrified", "happy glad excited", "sad down upset",
    "birthday party", "interview job", "night evening",
    "exam test finals boards revise revising revision cram", "study learn revise revising course class lesson",
    "flatmate roommate housemate", "housemate live", "grandfather grandpa granddad grandad gramps",
    "grandmother grandma gran granny nan nana", "stepdad stepfather", "stepmum stepmom stepmother",
    "save money", "language spanish french portuguese german italian japanese chinese mandarin arabic korean",
]
_RELATIONS = ("sister", "brother", "mum", "mom", "mother", "dad", "father", "wife", "husband", "girlfriend", "boyfriend",
              "partner", "son", "daughter", "friend", "best friend", "boss", "manager", "team lead", "neighbour", "neighbor",
              "colleague", "cousin", "aunt", "uncle", "grandma", "grandmother", "grandpa", "grandfather", "nephew", "niece",
              "flatmate", "roommate", "housemate", "stepdad", "stepfather", "stepmum", "stepmom", "stepmother",
              "granddad", "grandad", "gran", "nan", "doctor", "therapist", "coach", "teacher", "landlord", "ex")
_RELATION = "|".join(sorted((re.escape(r) for r in _RELATIONS), key=len, reverse=True))
# A name: a capital, then letters; one apostrophe inside only before a capital, after at most three letters (O'Neil,
# D'Angelo, Ta'Shawn, Mc'Kay): "Tom's" is Tom, "O'clock" is none (round 17; it was cut to "O'").
_NAME_WORD = r"(?:(?:Mrs|Mr|Ms|Dr|Miss)\.?\s+)?[A-Z](?:[a-z]{0,2}'[A-Z])?[a-z\-]+"
_NOT_A_NAME = frozenset("I I'm I've Im The A An He She It We They This That There My Your Our Their Monday Tuesday Wednesday "
                        "Thursday Friday Saturday Sunday January February March April May June July August September October "
                        "November December Big Long First Good Back Night Mum Mom Dad Okay Oh Yes No And But So Just "
                        "Amika Is".split())


def _synonym_index() -> dict[str, set[str]]:
    index: dict[str, set[str]] = {}
    for line in _SYNONYMS:
        group = {stem(w) for w in line.split()}
        for w in group:
            index.setdefault(w, set()).update(group - {w})
    return index


SYNONYMS = _synonym_index()


def words(text: str) -> set[str]:
    return {w for w in re.findall(r"[a-z0-9']+", straight(text).lower()) if w not in _STOP and len(w) > 1}


@functools.lru_cache(maxsize=20_000)
def stems(text: str) -> frozenset[str]:
    """The stems of the words in `text` that carry meaning (not the small words). Kept for the texts seen lately:
    a recall reads every fact and older exchange, and on an Intel CPU the iPhone's recall call has 250 ms."""
    return frozenset(s for s in (stem(w) for w in words(text)) if len(s) > 1 and s not in _STOP)


def one_line(text: str, limit: int = MAX_FACT_CHARS) -> str:
    """Stored text is one line of plain text: no control characters, no line breaks (a fact is put back into her
    prompt, so it must not be able to start a new section there)."""
    text = " ".join("".join(ch if ch.isprintable() else " " for ch in str(text)).split())
    return text[:limit].rstrip()


def _key_for(text: str, prefix: str) -> str:
    return f"{prefix}:{hashlib.sha256(' '.join(sorted(stems(text))).encode()).hexdigest()[:16]}"


# The keys memory.py made before every rule read the marks straightened (cc219285) read each mark as a space: "You’re
# allergic." was {re, allergic}, it is {you're, allergic} now. A store from then is re-keyed once when it opens
# (MemoryStore._rekey_marks), so the next mention matches what it holds and "forget that" takes every copy. Lead, round 16.
_AS_SPACES = {mark: " " for mark in _MARKS}
_REKEYED = ("life", "diet", "asked", "likes", "learned")
_KEPT_WORDS = _Rule(r'(?:He said|He asked you to remember): "(.*)"')


def _key_now(key: str, text: str) -> Optional[str]:
    """The key `text` gives today when it is the words `key` was made from before cc219285 (the old reading: each mark
    a space), which may be `key` itself; None when `key` was not made from these words (a correction keeps its key
    over new words) or is not a rule's key. A person's key is the name in lower case, straightened (round 17)."""
    prefix = key.partition(":")[0]
    if prefix == "person":
        return straight(key)
    if prefix not in _REKEYED:
        return None
    if prefix in ("life", "learned"):
        words: Optional[str] = text
    else:
        m = _KEPT_WORDS.fullmatch(text)
        words = m.group(1) if m else None
    if words is None or _key_for(words.translate(_AS_SPACES), prefix) != key:
        return None
    return _key_for(words, prefix)


def _straight_key(key: str, text: str) -> Optional[str]:
    """The key a fact (or thread) filed before cc219285 moves to by these words, or None: it stays where it is."""
    new = _key_now(key, text)
    return new if new and new != key else None


def tokens(text: str) -> int:
    """About how many tokens her model reads for `text` (English: about 4 characters a token)."""
    return max(1, (len(text) + 3) // 4)


# ------------------------------------------------------------------------------------------------ dates
_WEEKDAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
_MONTHS = ("january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november",
           "december")
_MONTH = r"(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"
_ORD = r"(\d{1,2})(?:st|nd|rd|th)?"
_DATE_PATTERNS = [
    ("month_day", _Rule(rf"\b{_MONTH}\.?\s+(?:the\s+)?{_ORD}\b", re.I)),
    ("day_month", _Rule(rf"\b(?:the\s+)?{_ORD}\s+(?:of\s+)?{_MONTH}\b", re.I)),
    ("weekday", _Rule(r"\b(?:(this|next|on|coming)\s+)?(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!s)", re.I)),
    ("relative", _Rule(r"\b(today|tonight|tomorrow|day after tomorrow|next week|in (\d+|two|three|four|five|six|seven) days)\b", re.I)),
    ("the_nth", _Rule(r"\b(?:on|for)\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b", re.I)),
]
_NUMBERS = {"two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7}
_PAST = _Rule(r"\b(was|were|went|had|did|yesterday|last|ago)\b", re.I)
_NOT_DAY = _Rule(r"\b(?:not|instead of|rather than)\s+(?:on\s+|this\s+|next\s+)?$", re.I)
# Said on the day itself, a day is an event only when it is a plan ("I've got my exam today", "my flight is tonight"),
# not a state or what just happened ("My brain is mush today", "Ruben beat me at chess again tonight": the week run
# 47288326401 raised both as "how did it go?" threads and crowded out his interview).
_PLAN_TODAY = _Rule(r"\b(?:i\s?'?ve got|i have got|i have|i(?:\s?'?m| am) having|we'?re having|i(?:\s?'?m| am) going to|we'?re going to|"
                         r"i(?:\s?'?m| am) off to|i(?:\s?'?m| am) seeing|i(?:\s?'?m| am) meeting|we'?re meeting|i(?:\s?'?m| am) flying|i(?:\s?'?m| am) driving to|i(?:\s?'?m| am) running|"
                         r"i(?:\s?'?m| am) doing|i(?:\s?'?m| am) taking|i(?:\s?'?m| am) sitting|my \w+(?: \w+)?(?:'s| is| are)\s+(?:at|on|this|tonight|today|in)\b)", re.I)


def _month(name: str) -> int:
    return next(i + 1 for i, m in enumerate(_MONTHS) if m.startswith(name.lower()[:3]))


_WEEKDAY_NTH = _Rule(r",?\s+(?:the\s+)?(\d{1,2})(?:st|nd|rd|th)\b", re.I)


def event_date(text: str, said: date) -> Optional[date]:
    """The day a sentence of his points to, worked out from the day he said it: "on Friday" (the next Friday, or
    today when said on a Friday), "next Saturday", "tomorrow", "November 20th", "the 12th". None when it names no
    day, or when it is about the past ("last Friday" is not an event to come)."""
    lowered = text.lower()
    if re.search(r"\b(birthday is|born on)\b", lowered):
        return None  # his birthday is a core fact, every year
    for kind, pattern in _DATE_PATTERNS:
        # "It's Friday now, not Thursday": the day it is not is not its day
        m = next((m for m in pattern.finditer(text) if not _NOT_DAY.search(text[:m.start()])), None)
        if not m:
            continue
        try:
            if kind == "month_day":
                day = date(said.year, _month(m.group(1)), int(m.group(2)))
            elif kind == "day_month":
                day = date(said.year, _month(m.group(2)), int(m.group(1)))
            elif kind == "the_nth":
                n = int(m.group(1))
                day = date(said.year, said.month, n)
                if day < said:
                    day = date(said.year + (said.month == 12), said.month % 12 + 1, n)
                return day
            elif kind == "weekday":
                if re.search(rf"\blast\s+{m.group(2).lower()}", lowered):
                    return None
                nth = _WEEKDAY_NTH.match(text[m.end():])
                if nth:  # "Wednesday the 16th": the date, not the nearer Wednesday (F2, set 4)
                    n = int(nth.group(1))
                    day = date(said.year, said.month, n)
                    return day if day >= said else date(said.year + (said.month == 12), said.month % 12 + 1, n)
                ahead = (_WEEKDAYS.index(m.group(2).lower()) - said.weekday()) % 7
                if (m.group(1) or "").lower() == "next" and ahead == 0:
                    ahead = 7
                return said + timedelta(days=ahead)
            else:
                word = m.group(1).lower()
                if word in ("today", "tonight"):
                    return said
                if word == "tomorrow":
                    return said + timedelta(days=1)
                if word == "day after tomorrow":
                    return said + timedelta(days=2)
                if word == "next week":
                    return said + timedelta(days=7 - said.weekday())
                n = m.group(2)
                return said + timedelta(days=int(n) if n.isdigit() else _NUMBERS[n])
        except (ValueError, StopIteration, OverflowError):  # OverflowError: past 9999-12-31 is no day ("in 5000000 days")
            return None
        if said.toordinal() > 60 and day < said - timedelta(days=60):
            day = day.replace(year=day.year + 1)  # "March 3rd" said in November: next March
        return day
    return None


def event_day(text: str, said: date) -> Optional[date]:
    """`event_date`, less a day that is the day he said it and no plan ("My brain is mush today")."""
    day = event_date(text, said)
    if day is not None and day == said and not _PLAN_TODAY.search(text):
        return None
    return day


# what he says when a plan is off or changed: "I'm out of the 10k", "I can't run on it", "it's cancelled"
_CALLED_OFF = _Rule(r"\b(?:out of|can'?t|cannot|won'?t be able|no longer|not going|cancel+ed|called off|"
                         r"postponed|pulled out|dropped out)\b", re.I)


def when_label(day: date, today: date) -> str:
    """"Fri 20 Nov, in 2 days" / "today" / "Thu 12 Nov, 6 days ago": what she needs to say when it is or was."""
    delta = (day - today).days
    rel = ("today" if delta == 0 else "tomorrow" if delta == 1 else "yesterday" if delta == -1
           else f"in {delta} days" if delta > 0 else f"{-delta} days ago")
    return f"{day.strftime('%a')} {day.day} {day.strftime('%b')}, {rel}"


# ------------------------------------------------------------------------------------------------ what he says
@dataclass(frozen=True)
class StoredTurn:
    turn_id: str
    at: float
    kind: str
    user_text: str
    reply_text: str
    reply_raw: str


@dataclass(frozen=True)
class Fact:
    key: str
    kind: str
    text: str
    at: float
    event_on: Optional[str] = None  # ISO day of an event he told her about
    person: Optional[str] = None    # the name of the person a `person` fact is about


@dataclass(frozen=True)
class Recall:
    facts: tuple[str, ...]
    moments: tuple[str, ...]  # older exchanges that fit the message
    follow_up: str = ""       # the one open thread to ask him about now (`follow_up_line`), or ""

    def block(self) -> str:
        """The lines that go into her context; empty when she remembers nothing that fits."""
        lines = []
        if self.facts:
            lines.append("What you remember about him:")
            lines += [f"- {fact}" for fact in self.facts]
        if self.moments:
            lines.append("Earlier conversations this reminds you of:")
            lines += [f"- {moment}" for moment in self.moments]
        if self.follow_up:
            lines.append(self.follow_up)
        return "\n".join(lines)


@dataclass(frozen=True)
class Thread:
    key: str
    text: str
    said_at: float
    event_on: Optional[str]
    state: str
    asked_at: Optional[float] = None
    settled_at: Optional[float] = None


_NAME = _Rule(r"\b(?:my name is|my name\s?'?s|calls? me|i am called|i\s?'?m called)\s+(?:((?-i:[A-Z])[\w'\-]{1,30})(?:\s+(?-i:[A-Z])[\w'\-]{1,30})?|([A-Z][\w'\-]{1,30}))(?=\s*(?:[^\w\s'\-]|$)|\s+(?:and|but|so|because|though|if|by the way|btw|please|too|now|from now on|ok|okay|instead|for short)\b)", re.I)


def _his_name(sentence: str, names: Optional[frozenset[str]] = None) -> str:
    """The name this sentence gives him, capitalised, or "". A name is one or two capitalised words, or one word typed in
    lower case, and the clause ends after it ("My name's mud around here", "I'm called every name under the sun" give
    none; round 15). The frame must be his own (`_own_frame`, round 19): "Don't call me Alex.", "My boss said call me
    Alex." and "tell her to call me alex" give none. After "call me" or "I'm called" a name typed in lower case files only
    when it is one of the given names (D-431; review 17b-2, rounds 18 and 19); after "call me" it must also end the
    clause. "My name is Robert but call me Bob" gives Bob. A refusal files nothing and leaves a name already filed as it
    is (the learn call may still change it)."""
    found = ""
    for m in _NAME.finditer(sentence):
        name = m.group(1) or m.group(2)
        frame = sentence[m.start():m.start(1 if m.group(1) is not None else 2)].strip()
        if name.lower() in _NOT_NAMES or not _own_frame(sentence[:m.start()], frame):
            continue
        listed = _folded(name) in (_given_names() if names is None else names)
        calls = frame.lower().endswith(" me")
        if m.group(1) is None and (calls or frame.lower().endswith("called")) and not listed:
            continue
        if calls and (_PHONE_AFTER.match(sentence[m.end():]) or (m.group(1) is None and not _CALL_ME_TAIL.match(sentence[m.end():]))):
            continue
        name = name[:1].upper() + name[1:]
        if found and not (calls and _BUT_HEAD.match(sentence[:m.start()])):
            continue  # the first name stands, but "<name> but call me <name>" gives the second
        found = name
    return found


# Round 19: whose words a name frame is. "call me X" is his own instruction only at the start of the clause, after a
# closed list of openers ("so", "please", "just", "actually", "ok", "you can", "hi,", ...), or after "my name is X but"; "calls me" and
# "call me" after a closed list of subjects ("everyone calls me X", "they call me X") give the name others use for him.
# Anything else before it (a refusal: "don't", "never", "they used to"; someone else's words: "my boss said", "tell her
# to") is not his own, so gives nothing. Another frame ("my name is X", "I'm called X") is his own unless a negation or
# a reporting word comes before it in the sentence.
_OPENERS = r"(?:(?:so|please|just|actually|ok|okay|oh|and|well|hi|hey|hello|hi\s+there|hello\s+there|good\s+(?:morning|afternoon|evening)|from\s+now\s+on|you\s+can|you\s+may|go\s+ahead\s+and|feel\s+free\s+to|i\s?'?d\s+like\s+you\s+to|i\s+want\s+you\s+to)\b[\s,]*)*"
_CALL_ME_HEAD = _Rule(r"\s*" + _OPENERS + r"$", re.I)
_SUBJECTS = r"(?:everyone|everybody|people|folks|they|friends|my\s+friends|most\s+(?:people|folks))"
_CALLS_ME_HEAD = _Rule(r"\s*" + _OPENERS + _SUBJECTS + r"\s+$", re.I)
_BUT_HEAD = _Rule(r"\s*" + _OPENERS + r"(?:my\s+(?:given\s+|first\s+|real\s+|full\s+)?name\s+is|(?:my|the)\s+name\s?'?s|it\s?'?s|i\s?'?m|i\s+am)\s+[\w'\-]+(?:\s+[\w'\-]+)?(?:,?\s+but\s+|,\s*)"
                  + _OPENERS + r"(?:" + _SUBJECTS + r"\s+)?$", re.I)
_NOT_HIS_OWN = _Rule(r"\b(?:don'?t|do\s+not|never|nobody|no\s+one|stop|quit|used\s+to|would|said|says|say|told|tells|tell|"
                     r"asked|asks|ask|wrote|writes|goes|went|not)\b", re.I)


def _own_frame(head: str, frame: str) -> bool:
    """Whether a name frame preceded by `head` (the sentence before it) is his own (round 19)."""
    f = frame.lower()
    if f.endswith("calls me"):
        return bool(_CALLS_ME_HEAD.match(head) or _BUT_HEAD.match(head))
    if f.endswith("call me"):
        return bool(_CALL_ME_HEAD.match(head) or _CALLS_ME_HEAD.match(head) or _BUT_HEAD.match(head))
    return not _NOT_HIS_OWN.search(head)


# A name typed in lower case after "call me" files only when it is one of these given names (D-431; review 17b-2):
# AmikaCore's Resources/given_names.txt, which MemoryRules.swift reads too (tools/given_names.py made it). Missing, no
# lower-case name files after "call me".
_GIVEN_NAMES_FILE = Path(__file__).resolve().parents[2] / "AmikaCore" / "Sources" / "AmikaCore" / "Resources" / "given_names.txt"
# ...and only when the name ends the clause, or a closed tail follows it then a comma, a stop or the end ("call me alex
# please", "call me alex for short."; "call me alex when you land" files nothing).
_CALL_ME_TAIL = _Rule(r"\s*(?:(?:please|ok|okay|instead|for short|from now on)\s*)*(?:[,.!;]|$)", re.I)
# ...and a call on the telephone is not a name, in either case: "call me alex, would you", "Call me Sam, when you land"
# (round 19); "call me alex, please" still is
_PHONE_AFTER = _Rule(r"\s*,\s*(?:would|will|can|could|won'?t|wouldn'?t|yeah|yes|alright|right|when|if|after|before|"
                     r"tonight|tomorrow|later|now|soon|asap)\b", re.I)


def _load_given_names(path: Path) -> frozenset[str]:
    """The names in `path`, one a line, "#" lines left out. It fails closed: a file that cannot be read (missing,
    not UTF-8) is no names, so no lower-case name files after "call me"."""
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError):
        return frozenset()
    return frozenset(line.strip() for line in lines if line.strip() and not line.startswith("#"))


@functools.lru_cache(maxsize=1)
def _given_names() -> frozenset[str]:
    return _load_given_names(_GIVEN_NAMES_FILE)


def _folded(word: str) -> str:
    """The word in lower case with its accents taken off ("Zoë" is "zoe"): marks of class 0 stay."""
    return "".join(c for c in unicodedata.normalize("NFD", word) if not unicodedata.combining(c)).lower()


_FAVORITE = _Rule(r"\bmy (?:favou?rite|fave)\s+([\w ]{2,30}?)\s+is\s+([^.!?]{1,60})", re.I)
_WORD = r"(?!(?:my|is|and|name)\b)[A-Za-z][\w\-]*"
_NAMED = _Rule(rf"\bmy\s+({_WORD}(?:\s{_WORD}){{0,2}})(?:'s name is| is called| is named)\s+([A-Z][\w'\-]{{0,30}}(?:\s(?!(?:and|but|who|she|he|is|was|because|so)\b)[\w'\-]{{1,30}})?)", re.I)
# A compass or "central" word before the place is part of it ("I live in north London", "I've moved to central Oslo";
# round 17): a closed list, and only before a capitalised word ("north of here", "north mode" are not places).
_COMPASS = r"(?i:(?:north-east|north-west|south-east|south-west|north|south|east|west|central|northern|southern|eastern|western|greater|inner|outer)\s+)?"
_HOME = _Rule(r"\bi(?: live in| am from|\s?'?m from| come from)\s+((?:the\s+)?" + _COMPASS + r"(?-i:[A-Z])[^.!?,]{1,40})", re.I)
_MOVED = _Rule(r"\b(?i:i)(?:\s?'?ve| have)?\s+(?:just\s+)?moved\s+(?:house\s+)?to\s+(" + _COMPASS + r"[A-Z][^.!?,]{1,40})")
_BIRTHDAY = _Rule(r"\bmy birthday is\s+(?:on\s+)?([^.!?,]{3,30})", re.I)
_WORK = _Rule(r"\bi (?:work as|work at|work for|work in)\s+([^.!?]{2,60})", re.I)
# A place or an employer a rule captures ends at the place: a time word, a clause start or a time after it ends it
# ("I moved to Leeds last week and the new flat is lovely" is Leeds). "and" and "on the" end it too, unless what follows
# is a name that runs to the end of the clause, since they also join names ("Brighton and Hove", "Stow on the Wold",
# "Marks and Spencer"; round 14-4): "Leeds and Nora helped", "Dover and The flat is tiny" end at the first name (round
# 15). Commas and sentence ends already stop the capture.
_PLACE = _Rule(r"^(.+?)(?=\s+(?:(?:and|on\s+the)\b(?!\s+(?!(?-i:I)\b)(?-i:[A-Z])[\w'\-]*(?:\s+(?:(?:and|on\s+the|of|upon)\s+)?(?!(?-i:I)\b)(?-i:[A-Z])[\w'\-]*)*(?:\s+(?:and|on\s+the)\b|\s+(?:but|so|because|since|when|where|which|who|with|after|before|until|though|although|while|if|last|next|this|tomorrow|today|yesterday|tonight|ago|soon|now|recently|already|again|on\s+(?:mon|tues|wednes|thurs|fri|satur|sun)days?|in\s+(?:a|an|a few|few|\d+|one|two|three|four|five|six)\s+(?:days?|weeks?|months?|years?))\b|\s*$))|(?:but|so|because|since|when|where|which|who|with|after|before|until|though|although|while|if|last|next|this|tomorrow|today|yesterday|tonight|ago|soon|now|recently|already|again|on\s+(?:mon|tues|wednes|thurs|fri|satur|sun)days?|in\s+(?:a|an|a few|few|\d+|one|two|three|four|five|six)\s+(?:days?|weeks?|months?|years?))\b)|$)", re.I | re.S)
# Not a place or an employer, though it follows "moved to", "I'm from" or "starting at": a word that is not a name
# ("the Before Times", "Nowhere"), a time ("Tuesdays", "Easter") or a label ending in a letter or a number word
# ("Plan B", "Square One"; round 15).
_NOT_A_PLACE = _Rule(r"^(?:the\s+)?(?:about|after|before|here|there|now|then|never|nowhere|somewhere|everywhere|anywhere|this|that|it|me|you|us|them|up|down|out|off|away|back|(?:mon|tues|wednes|thurs|fri|satur|sun)days?|january|february|march|april|june|july|august|september|october|november|december|easter|christmas|xmas|halloween|lent|ramadan|diwali|hanukkah|new year)\b|^(?:the|a|an)$|\s(?:(?-i:[A-Z])|one|two|three|four|five|six|seven|eight|nine|ten|zero)(?:\s+(?-i:[a-z])|$)", re.I)


# After "I live in", "I'm from", "I come from" or "moved to", a holiday word with a capitalised word after it that is not a
# time is a place ("Easter Island", "Christmas Common"; "Easter Monday", "Christmas Day" stay times; round 17).
_HOLIDAY_PLACE = _Rule(r"^(?:the\s+)?(?:easter|christmas|xmas|halloween|lent|ramadan|diwali|hanukkah|new year)\s+(?!(?:(?:mon|tues|wednes|thurs|fri|satur|sun)days?|days?|eve|nights?|morning|evening|afternoon|weekends?|weeks?|break|holidays?|time|season|period|term|vacation)\b)(?-i:[A-Z])", re.I)


def _not_a_home(where: str) -> bool:
    return bool(_NOT_A_PLACE.search(where)) and not _HOLIDAY_PLACE.search(where)


def _place(captured: str) -> str:
    """The place or employer alone, without what he said after it (`_PLACE`)."""
    return (m.group(1) if (m := _PLACE.search(captured.strip())) else captured).strip()


_CHANGED_LIFE = {"home": " (he moved there).", "work": " now (a new job)."}  # the facts a move or a new job makes
_NEW_WORK = _Rule(r"\b(?i:i)(?:\s?'?m| am)?\s+(?:start(?:ing|ed)?|begin(?:ning)?|join(?:ing|ed)?)\s+(?:a new job\s+)?at\s+([A-Z][^.!?,]{1,50}?)(?=\s+(?:on|next|in|this|tomorrow)\b|[.!?,]|$)")
_REMEMBER = _Rule(r"\b(?:please\s+)?remember(?:\s+that)?\s+([^.!?]{4,160})", re.I)
_LIKES = _Rule(r"\bi (?:really |also |do not |don't |dont )?(?:like|love|enjoy|hate|prefer)\s+[^.!?]{2,120}", re.I)
# What he can't or won't eat (mem-h5): kept as a fact of its own and given to her whenever he asks about food, whatever
# words he asks with ("I'm ordering pizza. What should I not get?" shares none with "I'm allergic to mushrooms").
_FOODS = (r"food|meat|beef|pork|ham|bacon|chicken|lamb|fish|shellfish|seafood|prawns?|shrimp|crab|lobster|mussels?|egg|eggs|"
          r"milk|dairy|cheese|butter|cream|yogh?urt|gluten|wheat|bread|pasta|rice|nuts?|peanuts?|almonds?|soy|tofu|sugar|"
          r"sweets|chocolate|salt|spicy|chill?i|garlic|onions?|mushrooms?|olives?|tomato(?:es)?|peppers?|beans|lentils|"
          r"coriander|cilantro|parsley|basil|mint|ginger|curry|sushi|avocado|banana|strawberr(?:y|ies)|fruit|vegetables?|"
          r"coffee|caffeine|alcohol|beer|wine|liver|offal|kale|broccoli|cabbage|celery|sesame|mustard")
_DIET = _Rule(r"\b(?:allerg\w*|intoleran\w*|vegetarian|vegan|pescatarian|coeliac|celiac|lactose|diabetic|halal|kosher|"
                   r"(?:can'?t|cannot|don'?t|do not|never|won'?t) (?:eat|have|digest|touch)|keep off|stay off|cut (?:down on|out)|"
                   r"makes? (?:me|my) (?:\w+ ){0,2}(?:ill|sick|swell\w*|itch\w*|throw up|bloat\w*)|"
                   r"gives? me (?:hives|a rash|migraines?|heartburn|a stomach ?ache)|wrecks? my stomach)\b", re.I)
# Other ways he says it ("Dairy wrecks me", "Eggs are off the menu for me"): only beside a food or drink
_DISLIKE = _Rule(r"\b(?:can'?t stand|hate|don'?t like|can'?t bear|detest|loathe|"
                      r"(?:wrecks?|destroys?|kills?|tears?|upsets?|wipes? out) (?:me|my (?:stomach|gut|insides))|"
                      r"(?:and me|and i) (?:don'?t|do not) get (?:along|on)|(?:doesn'?t|don'?t|does not|do not) agree with me|"
                      r"(?:sends?|puts?|landed|lands?) me in (?:the )?(?:hospital|a&e|er)|sends? me to (?:the )?(?:hospital|a&e|er)|"
                      r"i (?:swell|break out|come out in)|"
                      r"off (?:the menu|limits) for me|(?:is|are|'s|'re) off[ -]limits|(?:is|are|'s|'re) a (?:hard |big )?no(?: for me)?|"
                      r"not something i (?:eat|drink|touch)|i (?:avoid|steer clear of|stay away from))\b", re.I)
_FOOD = _Rule(rf"\b(?:{_FOODS}|tastes?|tasting)\b", re.I)
_FOOD_ASK = _Rule(r"\b(?:eat|eating|ate|food|meal|dinner|lunch|breakfast|brunch|supper|dessert|pudding|snack|"
                       r"cook|cooking|bake|baking|recipe|takeaway|takeout|delivery|restaurant|caf[eé]|deli|menu|pizza|"
                       r"curry|sandwich|burger|barbecue|bbq|grill|salad|soup|pasta|sushi|tacos?|plate|latte|coffee|tea|"
                       r"\w*cakes?|chocolate|sweets|ice cream|bakery|grocer\w*|supermarket|seafood|steak\w*|hungry|starving|"
                       r"picnic|buffet|order(?:ing)? (?:food|in|out)|drinks?|platter|snacks?|satay|sausages?|kebabs?|"
                       r"noodles?|ramen|dumplings?|dish(?:es)?|starters?|dessert|canap\w*|brownies?|biscuits?|cookies?)\b", re.I)


def is_diet(text: str) -> bool:
    """Is this something about what he can't or won't eat or drink?"""
    return bool(_DIET.search(text or "")) or bool(_DISLIKE.search(text or "") and _FOOD.search(text or ""))


def diet_rank(text: str) -> int:
    """0: what he can't eat (an allergy, an intolerance, a diet); 1: what he only dislikes; 2: not about food."""
    return 0 if _DIET.search(text or "") else 1 if is_diet(text) else 2


def _bare(text: str) -> str:
    """A fact's own words, without the 'He said: "..."' around them, for telling one line from another."""
    m = re.fullmatch(r'He said: "(.*)"', text or "", re.S)
    return " ".join((m.group(1) if m else text or "").lower().split())


def asks_about_food(message: str) -> bool:
    return bool(_FOOD_ASK.search(message or ""))
_NOT_NAMES = frozenset("called named a an the not so very really just here there fine good okay ok sorry tired happy sad going sometime later back anytime tomorrow tonight soon again now".split()
                       # "Call me crazy": the words that follow "call me" as a saying, and the days (round 17)
                       + "maybe crazy old-fashioned biased sentimental lucky silly mad naive paranoid picky cautious cynical "
                         "whenever please first after daft weird stupid lazy soft selfish boring strange odd old-school".split()
                       + list(_WEEKDAYS))
_PERSON = _Rule(rf"(?i:\bmy\s+(?:(?:little|big|older|younger|old|new|lovely)\s+)?({_RELATION}))"
                     rf"(?:\s+(?i:there|here|at work|now))?(?:\s+(?i:is called|is named|'s name is|is|called|named),?)?\s+({_NAME_WORD})")
_PERSON_IS = _Rule(rf"\b({_NAME_WORD})\s+(?i:is|'s)\s+my\s+(?i:(?:little|big|older|younger|new)\s+)?({_RELATION})\b")
_CHILD = _Rule(rf"\b({_NAME_WORD})\s+(?i:has|had)\s+(?i:a\s+)?(?i:baby\s+|little\s+)?(?i:(boy|girl|son|daughter))\s+(?i:called|named)\s+({_NAME_WORD})")
_CHANGE = _Rule(r"\b(moved|changed?|switched?|quit|resigned|no longer|any ?more|anymore|instead|actually|used to|"
                     r"from now on|sold|broke up|split up|cancell?ed|postponed|not .{0,20} any ?more|rescheduled|delayed|put off|"
                     r"pushed(?:\s+back)?|bumped|brought forward)\b", re.I)
# He is out of something he planned ("I'm out of the 10k", "the dinner's off", "I can't make it on Saturday"): the
# event is over before it happened (week run 47288326401: "Am I running today?" got "You are. The Riverside 10k.").
_CANCEL = _Rule(r"\b(?:(?:i\s?'?m|i am|we'?re|we are)\s+(?:out of|not (?:going|doing|running|racing|coming|playing))|"
                     r"pull(?:ed|ing)? out of|drop(?:ped|ping)? out of|call(?:ed|ing)?(?:\s+it)? off|cancell?(?:ed|ing)|withdr[ae]wn?\s+from|(?:case|charges?)\s+(?:got|was|were|been)\s+dropped|it\s?'?s\s+dead|^\W*pulled\s+out|"
                     r"(?:is|was|'s) off\b(?!\s+(?:sick|ill|work|today|duty|school))|isn'?t happening|not happening|scrap(?:ped|ping)?|bail(?:ed|ing)?|"
                     r"not (?:going|doing (?:it|that))\b[^.!?]{0,30}\bany ?more|(?:don'?t|do not|doesn'?t) need (?:the|my|it|to)\b[^.!?]{0,30}\bafter all|"
                     r"can'?t (?:make it|go|do it|run|race|come(?!\s+(?:soon|quick|fast)\w*\s+enough)|play)|won'?t be (?:going|doing|running|racing|coming|able))\b", re.I)
_CANCEL_WORDS = frozenset(stem(w) for w in "out pulled pull dropped drop called call off cancelled canceled cancel can't "
                          "cannot won't make able going doing coming happening isn't not".split())
_CHANGE_WORDS = frozenset(stem(w) for w in "moved move change changed switch switched quit resigned longer anymore instead "
                          "actually used sold broke split cancelled canceled postponed now rescheduled delayed put off "
                          "pushed back bumped brought forward".split())
# F-3 (lead): a thing he says was put off with no new day stays one thread, open and undated (not retired, not two).
# The lead's anticipation kind: a closed form of looking forward ("Friday can't come soon enough", "can't wait for
# Thursday") about an open thread's day or thing is that thread, not one of its own.
_ANTICIPATION = _Rule(r"\b(?:can'?t|cannot|couldn'?t)\s+(?:wait|come\s+(?:soon|quick|fast)\w*\s+enough|believe\s+(?:it'?s|its|it\s+is)\s+"
                      r"(?:almost|nearly|already))|couldn'?t\s+be\s+more\s+(?:excited|hyped|ready)|needs?\s+to\s+hurry\s+up|"
                      r"(?:so|too)\s+(?:excited|hyped|pumped|ready)\s+for|counting\s+down|bring\s+on|roll\s+on|"
                      r"(?:want|wish)\s+\w+\s+(?:to\s+be\s+here|was\s+here|would\s+hurry)\b", re.I)
_ANOTHER = _Rule(r"\b(?:another|second|other|one more|also)\b", re.I)  # "another exam on Monday" is a thing of its own
_DELAY = _Rule(r"\b(?:postponed|rescheduled|delayed|put\s+off|pushed(?:\s+back)?|bumped|moved)\b", re.I)
# A line that puts his thing off or moves its day (F2-1, F2-2): it moves the thread, clears its day, or does nothing; it
# never opens a thread of its own and never settles one ("it got pushed back to Friday" is not how it went).
_DELAY_LINE = _Rule(r"\b(?:postponed|rescheduled|delayed|put\s+off|pushed\s+back|bumped|on\s+hold)\b|\b(?:moved|pushed|shifted|changed)\s+(?:(?:it|that|me|us|him|her|them)\s+|(?:my|the|our|his|her|their)\s+\w+\s+)?(?:back\s+|forward\s+|over\s+)?(?:to|till|until)\s+(?:(?:the|next|this|a|following)\s+)*(?:(?:mon|tues|wednes|thurs|fri|satur|sun)day|week|month|tomorrow|later|day\s+after|date|\d)", re.I)
# A day people read two ways ("next Friday", "Friday next week", "a week on Friday"): a delay to one clears the day
# rather than guess it (the lead's D-467: she would ask a week early).
_TWO_WAY_DAY = _Rule(r"\b(?:next|(?:the\s+)?following)\s+(?:mon|tues|wednes|thurs|fri|satur|sun)day\b|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\s+after\s+next\b|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\s+"
                     r"(?:next|the\s+following|after\s+next)\s+week\b|\bweek\s+(?:on|from)\s+(?:mon|tues|wednes|thurs|fri|satur|sun)day\b", re.I)
# His own hurt or illness ("I twisted my ankle", "I'm ill"): a call-off line that tells of it still opens its thread
# (D-467: a call-off opens no thread of its own; "how's the ankle?" is not the called-off thing).
_MY_HURT = _Rule(r"\bi(?:\s?'ve|\s+have)?\s+(?:twisted|sprained|broke|broken|hurt|injured|pulled|tore|torn|cut|burnt|burned|banged)\b|"
                 r"\bi\s?'?m\s+(?:ill|sick|injured|poorly|unwell|hurt)\b|\bi\s+(?:have|got|caught|'ve\s+got)\s+(?:the\s+|a\s+)?"
                 r"(?:flu|covid|cold|virus|bug|fever|migraine)\b", re.I)
# A call-off of his thing said with "it" and no word of the thing ("it's not happening anymore", "not doing it
# anymore, bailed", "It's off.", "They cancelled it."): with one coming event, that event (D-467). F2-4: read on the
# whole message (`_call_off`), so a short line the store files no fact from still retires it.
_CANCEL_IT = _Rule(r"\b(?:it|that)(?:\s?'?s(?:\s+been)?|\s+is|\s+was|\s+got|\s+has\s+been)\s+(?:off|not\s+happening|cancell?ed|"
                   r"called\s+off|scrapped)\b(?!-|\s+(?:sick|ill|work|today|duty|school|the\s+charts|to\s+\w+|for\s+me))|\bnot\s+(?:going|doing\s+(?:it|that))\b(?!\s+to\s+(?:the|a|an|my|our|his|her|their)\b)"
                   r"[^.!?]{0,30}\bany\s?more\b|\bbail(?:ed)?\b(?!\s+(?:on|out\s+of)\s+(?!it\b))|\bscrapped\s+it\b|"
                   r"\bcall(?:ed)?\s+it\s+off\b|\b(?:they|we|i)\s+(?:cancell?ed|scrapped|called\s+off)\s+it\b|^\W*(?:(?:it\s?'?s|it\s+is)\s+)?(?:not|isn'?t)\s+happening\b|\b(?:they|we)(?:\s?'?ve|\s+have)?\s+cancell?ed\b(?!\s+(?:\w+\s+)?\w)|\bit\s?'?s\s+dead\b|^\W*pulled\s+out\b(?!\s+of\s+(?!it\b))", re.I)

_PAST_CALL_OFF = _Rule(r"\b(?:last\s+(?:year|month|week|time)|years?\s+ago|back\s+then|that\s+time)\b", re.I)  # not now's


def _values(text: str) -> set[str]:
    """The days, months and numbers a sentence names: what a correction changes ("Tuesdays" to "Thursday")."""
    return {stem(w) for w in re.findall(r"[a-z0-9]+", text.lower())
            if w.rstrip("s") in _WEEKDAYS or w in _MONTHS or w.isdigit()}


def _statements(text: str) -> str:
    """His words without his questions."""
    return " ".join(s for s in _sentences(text) if not s.endswith("?"))


def _sentences(text: str) -> list[str]:
    return [s.strip() for s in re.findall(r"[^.!?]+[.!?]*", one_line(text, 1200)) if s.strip()]


def chunks_from(user_text: str, limit: int = 200, skip: Iterable[str] = ()) -> list[str]:
    """What he told her about his life, in his words, a message at a time (longer ones in parts of about `limit`
    characters, at sentence ends): questions and small talk are left out ("Night, Amika.", "How are you?"), and so is
    a part that only repeats what a rule kept already (`skip`: "My name is Sam.")."""
    out: list[str] = []
    current: list[str] = []
    skip = set(skip)
    for sentence in _sentences(user_text):
        if sentence.endswith("?") or (len(stems(sentence) - _SMALL_TALK) == 0 and not _feels(sentence)):
            continue
        if current and len(" ".join(current)) + 1 + len(sentence) > limit:
            out.append(" ".join(current))
            current = []
        current.append(sentence[:limit])
    if current:
        out.append(" ".join(current))
    return [c for c in out if not all(s in skip for s in _sentences(c))
            and (len(stems(c) - _SMALL_TALK) >= 2 or (len(c) >= 12 and _feels(c)))]


def _feels(text: str) -> bool:
    return bool(_FEELS.search(text))


_FEELS = _Rule(r"\bi(?:\s?'?m| am| feel| felt)\s+(?:so\s+|a bit\s+|really\s+|very\s+)?(nervous|worried|scared|terrified|"
                          r"happy|sad|tired|stressed|excited|anxious|lonely|angry|upset|proud|exhausted)", re.I)


_QUOTES = "\"“”"  # and ' (‘ ’ ` read straightened), which opens only after a space or the start


def _unquoted(text: str) -> str:
    """His words with what he quotes inside quotation marks blanked, the same length (round 17: "My sister said ‘I live
    in Oslo’" filed Oslo as his home). Double quotes pair with the next one; a single quote opens after a space, a
    bracket or the start and before a letter, and closes at the next one that is not between two letters or digits
    ("I'm", "it's" are apostrophes). A quote that does not close blanks nothing."""
    s, out, i = straight(text), list(text), 0
    while i < len(s):
        if s[i] in _QUOTES:
            j = next((k for k in range(i + 1, len(s)) if s[k] in _QUOTES), -1)
        elif s[i] == "'" and (i == 0 or s[i - 1].isspace() or s[i - 1] in "([{") and i + 1 < len(s) and not s[i + 1].isspace():  # straightened above
            j = next((k for k in range(i + 1, len(s)) if s[k] == "'" and not s[k - 1].isspace()  # straightened above
                      and not (s[k - 1].isalnum() and k + 1 < len(s) and s[k + 1].isalnum())), -1)
        else:
            j = -1
        if j > i:
            out[i + 1:j] = " " * (j - i - 1)
            i = j
        i += 1
    return "".join(out)


def facts_from(user_text: str) -> list[tuple[str, str, str]]:
    """(key, kind, text) for what he plainly said about himself, by rule. Rules only, English only, and deliberately
    few: a wrong fact is repeated back to him for a long time. Questions are skipped ("What's my name?"). What he
    quotes someone else saying is not his: a fact is kept only when his words with the quotes blanked give one of the
    same kind (round 17)."""
    found = _facts_read(user_text)
    if found and (unquoted := _unquoted(user_text)) != user_text:
        kinds = {key.partition(":")[0] for key, _kind, _text in _facts_read(unquoted)}
        found = [f for f in found if f[0].partition(":")[0] in kinds]
    return found


def _facts_read(user_text: str) -> list[tuple[str, str, str]]:
    out: list[tuple[str, str, str]] = []
    for sentence in _sentences(user_text[:600]):
        s = sentence.strip()
        if not s or s.endswith("?"):
            continue
        if (name := _his_name(s)):
            out.append(("name", "core", f"His name is {name}."))
        if m := _FAVORITE.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"favorite:{thing}", "said", f"His favorite {thing} is {m.group(2).strip()}."))
        elif m := _NAMED.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"named:{thing}", "said", f"His {thing} is called {m.group(2).strip()}."))
        if (m := _MOVED.search(s)) and not _not_a_home(where := _place(m.group(1))):
            out.append(("home", "core", f"He lives in {where} (he moved there)."))
        elif (m := _HOME.search(s)) and not _not_a_home(where := _place(m.group(1))):
            out.append(("home", "core", f"He said he lives in or comes from {where}."))
        if m := _BIRTHDAY.search(s):
            out.append(("birthday", "core", f"His birthday is {m.group(1).strip()}."))
        if m := _WORK.search(s):
            out.append(("work", "core", f"About his work, he said: \"I {m.group(0).strip()[2:]}\""))
        elif (m := _NEW_WORK.search(s)) and not _NOT_A_PLACE.search(where := _place(m.group(1))):
            out.append(("work", "core", f"He works at {where} now (a new job)."))
        if m := _REMEMBER.search(s):
            said = m.group(1).strip()
            out.append((_key_for(said, "diet" if is_diet(said) else "asked"), "said", f"He asked you to remember: \"{said}\""))
        elif is_diet(s):
            out.append((_key_for(s, "diet"), "said", f"He said: \"{s[:1].upper() + s[1:]}\""))
        elif m := _LIKES.search(s):
            said = m.group(0).strip()
            out.append((_key_for(said, "likes"), "said", f"He said: \"{said[:1].upper() + said[1:]}\""))
    return [(key, kind, one_line(text)) for key, kind, text in out]


# ------------------------------------------------------------------------------------------------ open threads
# What he said that a friend would ask about later (docs/FOLLOW_UP.md): an event with a day ("my interview is on
# Thursday") or something going on in his life ("my mum's been ill", "the move"). She raises one at the right moment,
# once: in the morning or brief note the Bridge gives her (its words carry FOLLOW_UP_MARK), in the Bridge's follow-up
# note, or in a Talk he opens with a greeting. Then it is `asked`; his next words settle it.
FOLLOW_UP_MARK = "ask him about it"  # in bridge/moments.py MORNING_NOTE, BRIEF_NOTE, AHEAD_NOTE and FOLLOW_UP_NOTE
FOLLOW_UP_PEEK = "(follow-up check)"  # the Bridge's scheduler asks the recall route this: is one due? Nothing is marked.
DATED_DAYS_AFTER = 3     # a dated one is raised from the day after its day, up to 3 days after
UNDATED_DAYS = (1, 2)    # an undated one from the day after he said it to 2 days after ("within two days")
MAX_THREADS = 60
_ONGOING = _Rule(
    r"\b(?:ill|sick|unwell|poorly|in (?:the )?hospital|surgery|(?:an |the |his |her |my )operation|diagnos\w*|cancer|chemo|"
    r"injur\w*|recovering|broke (?:his|her|my) \w+|"
    r"(?:twisted|sprained|pulled|strained|hurt|bruised|broken|fractured|cut) (?:his|her|my) (?:ankle|knee|wrist|back|foot|"
    r"leg|arm|hand|shoulder|neck|hip|toe|finger|ribs?|hamstring|calf)|the move|moving (?:house|flat|home|out|in|to)|(?:we're|i\s?'?m|we are|i am) moving|"
    r"house[- ]hunting|flat[- ]hunting|job[- ]hunt\w*|looking for (?:a )?(?:new )?(?:job|work|flat|place|house|room)|"
    r"appl(?:ied|ying) (?:for|to)|waiting (?:to hear|on|for) (?:back|the results|results|news|an answer)|(?:test|exam|scan|blood) results|"
    r"fell out|falling out|(?:a )?row with|(?:an )?argument with|not speaking|split up|broke up|breaking up|"
    r"struggling|stressed about|worried about|nervous about|anxious about|scared about|redundan\w*|laid off|"
    r"lost (?:my|his|her) job|pregnant|expecting a baby|renovat\w*|court case|visa)\b", re.I)
_DISTRESS = _Rule(
    r"\b(?:kill (?:my|him|her)?self|killing myself|end it(?: all)?|end my life|suicid\w*|(?:want|wanna|going) to die|"
    r"don'?t want to (?:be here|live|wake up|exist)|hurt(?:ing)? myself|self[- ]harm|can'?t (?:go on|do this anymore|take (?:it|this) anymore)|"
    r"no point (?:in )?(?:living|anything|any more|anymore)|hopeless|worthless|better off without me|overdose)\b", re.I)
_LOW = _Rule(r"\b(?:sad|awful|terrible|horrible|rough|bad day|crying|cried|upset|depressed|lonely|angry|furious|scared|"
                  r"miserable|devastated|heartbroken|exhausted|panic\w*|not (?:okay|ok|good|great|well))\b", re.I)
_LONG_AGO = _Rule(r"\b(?:last (?:year|month|week|summer|winter|spring|autumn)|years? ago|months? ago|used to|when i was)\b", re.I)
_END = r"(?=\s*(?:[.!,;]|$|please\b|amika\b|ok\b|okay\b))"  # "drop it." but not "drop it off"
_FORGET = _Rule(rf"(?<!don't )(?<!dont )(?<!not )(?<!never )\b(?:forget (?:that|it|about (?:that|it)){_END}|"
                     rf"forget (?:i said that|what i (?:said|told you))|never mind (?:that|about (?:that|it)){_END}|"
                     rf"don'?t (?:ask(?: me)?|bring (?:it|that) up)(?: about (?:it|that))?(?: again)?{_END}|drop it{_END})", re.I)
_GREETING = _Rule(r"^\W*(?:hi|hey|hello|hiya|heya|hey there|yo|howdy|morning|evening|afternoon|good (?:morning|afternoon|evening|day))"
                       r"\b[\s,!.~-]*(?:amika\b)?[\s,!.~-]*", re.I)
_HOW_ARE_YOU = _Rule(r"^(?:how(?:'s| is| are| was|'re)? (?:you|ya|u|it going|things|your day|life|everything|you doing)|"
                          r"what'?s up|whats up|you (?:there|around|okay|ok|up)|how have you been|how'?ve you been)\b", re.I)
_WHEN_WORDS = frozenset(stem(w) for w in _WEEKDAYS + _MONTHS + ("next", "week", "tomorrow", "tonight", "today", "weekend",
                                                                 "morning", "afternoon", "evening", "coming", "soon"))


def _topic(text: str) -> frozenset[str]:
    """What a thread is about: its words that carry meaning, without the days and the small talk."""
    return stems(text) - _WHEN_WORDS - _SMALL_TALK - _SAID_WORDS


# Round 24 (lead, item F; D-422): how a thread's thing went, told in a closed past form. A sentence of his tells it
# when it has one of these forms, is no question and moves nothing to another day, and its subject is the thing (one of
# the thread's topic words: "The interview was fine", "the wedding was beautiful") or a pronoun in the turn right after
# the thing was named, by him or by her ("Was today the interview?" "It went great, I got it!"). Never "any turn after
# the day": a word of the thread on its day without one of these forms ("still nervous about the interview") is not how
# it went.
_OUTCOME = _Rule(r"\b(?:went|was|were|got|passed|failed|lost|won|cancell?ed|canceled)\b", re.I)
_NOT_OUTCOME = _Rule(r"\b(?:moved|pushed|put\s+off|postponed|rescheduled|brought\s+forward|(?:'?ve|have|has)\s+got)\b", re.I)
_OUTCOME_PRONOUN = _Rule(r"^\W*(?:(?:oh|well|yeah|yes|so|honestly)\W+)*(?:it|we|they|he|she)\b", re.I)


# Owner parts (the lead's F-1; D-455 builds on them): whose thing a word of his is. A possessive of another person
# right before it ("Dev's interview", "my sister's exam", "her exam"; one word may stand between, "Dev's job interview",
# but not a determiner or a verb, "I told her the exam went fine") makes it theirs, unless the clause holds a first-person
# word of his own once "my sister" is read as her name ("Dev's interview went well for me too"). A capital before "'s"
# is a person only when it is no day or common word ("Today's interview", "Monday's exam", "What's").
_OWNER_PRONOUNS = frozenset({"his", "her", "their"})
_OWNER_KIN = frozenset(r for r in _RELATIONS if " " not in r) | frozenset({"mate", "pal", "buddy", "bestie"})
_NOT_OWNER = _NOT_A_NAME | frozenset("Here What Who Where How Today Tonight Tomorrow Yesterday Last Next Everyone Everybody "
                                     "Everything Nothing Nobody Something Someone Somebody Let".split())
_GAP_WORDS = frozenset("the a an this that these those my your our its no some any is was were has had got gets went been "
                       "being going not".split())
_TOKEN = _Rule(r"[A-Za-z][\w'-]*|\d[\w.,/%-]*")
_CLAUSE_BREAK = _Rule(r"[,;]|\b(?:and|but|so|because|while|though)\b", re.I)
_NAMING_KIN = _Rule(rf"\b(?i:my|our)\s+(?i:{_RELATION}|mate|pal|buddy|bestie)(?:s'?|'s)?(?![\w'])")
_FIRST_PERSON = _Rule(r"\b(?:i|me|my|mine|we|us|our)\b", re.I)
_NAME_ONLY = _Rule(_NAME_WORD)
_MINE = _Rule(r"\b(?:mine|ours)\b", re.I)


def _owner_of(word: str) -> Optional[tuple[str, str]]:
    """("pronoun" | "kin" | "name", the owner) when `word` is a possessive of another person: his/her/their, a kin's
    ("sister's"), a name's ("Dev's"). None otherwise."""
    w = straight(word)
    if w.lower() in _OWNER_PRONOUNS:
        return "pronoun", w.lower()
    low = w.lower()
    if low.endswith("'s"):
        base = w[:-2]
        if base.lower() in _OWNER_KIN:
            return "kin", base.lower()
        if _NAME_ONLY.fullmatch(base) and base not in _NOT_OWNER:
            return "name", base
        if base.isalpha() and base.islower() and base.capitalize() not in _NOT_OWNER and _folded(base) in _given_names():
            return "name", base  # texting in lower case: "sam's driving test" (D-467)
        return None
    base = w[:-2] if low.endswith("s'") else w[:-1] if low.endswith("s") else ""
    if base.lower() in _OWNER_KIN:
        return "kin", base.lower()  # texting, no apostrophe: "my brothers driving test", "my mums scan"
    if base and _NAME_ONLY.fullmatch(base) and base not in _NOT_OWNER and _folded(base) in _given_names():
        return "name", base  # "Toms pitch"
    return None


_OUTCOME_VERBS = frozenset("went was ran did got passed failed finished".split())
_HERS = _Rule(r"\b(?:ran|did|finished|passed|smashed|aced|failed)\s+(?:hers|his|theirs)\b", re.I)


def _anothers_answer(text: str, topic: frozenset[str]) -> bool:
    """The lead's D-467: after she asked about his thing, a line about another person's thing ("my brother's wedding was
    great") that names none of his thing's words is not his answer. Another person's: a kin's or a name's possessive,
    or his/their, before a word that is not a small word."""
    tokens = [m.group(0) for m in _TOKEN.finditer(straight(text))]
    if topic & stems(text):
        # F2 (set 4): it names the thing, but as another's ("my mate's test went badly", "Priya's went great", "my sister
        # ran hers"), and never as his ("my test"): not his answer either
        if any(w.lower() == "my" and stem(tokens[i + 1].lower()) in topic for i, w in enumerate(tokens[:-1])):
            return False
        for i, word in enumerate(tokens[:-1]):
            owner = _owner_of(word)
            if owner and (owner[0] != "pronoun" or owner[1] in ("his", "their")) and (
                    stem(tokens[i + 1].lower()) in topic
                    or owner[0] != "pronoun" and tokens[i + 1].lower() in _OUTCOME_VERBS):
                return True
        return bool(_HERS.search(text))
    if _HERS.search(text):
        return True
    for i, word in enumerate(tokens[:-1]):
        owner = _owner_of(word)
        if owner and owner[0] != "pronoun" and straight(word).endswith("'s") and tokens[i + 1].lower() in _OUTCOME_VERBS:
            return True  # "Priya's went great"
        if owner and (owner[0] != "pronoun" or owner[1] in ("his", "their")) and tokens[i + 1].lower() not in _GAP_WORDS \
                and tokens[i + 1].lower() not in _STOP:
            return True
    return False


def _has_person(text: str) -> bool:
    """A thread's words name someone besides him: a kin word ("my sister", "Mum") or a name ("Dev has an interview")."""
    if _Rule(rf"\b(?i:{_RELATION})\b").search(text):
        return True
    for sentence in _sentences(text):
        words = [m.group(0) for m in _TOKEN.finditer(sentence)]
        for i, word in enumerate(words):
            base = word[:-2] if straight(word).endswith("'s") else word
            if _NAME_ONLY.fullmatch(base) and base not in _NOT_OWNER and (i > 0 or base != word or _folded(base) in _given_names()):
                return True
    return False


def _marked(sentence: str, topic: frozenset[str], thread: str = "") -> list[str]:
    """Each clause of `sentence` as its words in lower case, one space apart, with each word of the thread (`topic`)
    as "zzthing", or "zzother" where the owner parts give it to another person (F-1). A possessive owner the thread
    itself names ("Dev's interview" against "Dev's interview is Friday") is the thread's own; a his/her/their is
    another's only when the thread (`thread`) names nobody but him; a first-person word of his in the clause keeps it
    his. His "mine"/"ours" in a sentence that names the thing is the thing ("Dev's went well, and mine went great")."""
    alone = not _has_person(thread)
    named = bool(topic & stems(sentence))
    out = []
    for clause in _CLAUSE_BREAK.sub("\n", sentence).split("\n"):
        mine = bool(_FIRST_PERSON.search(_NAMING_KIN.sub(" ", clause)))
        words = [m.group(0) for m in _TOKEN.finditer(clause)]
        others: set[int] = set()
        for i, word in enumerate(words):
            owner = _owner_of(word)
            if owner is None or mine or (owner[0] == "pronoun" and not alone) or (owner[0] != "pronoun" and stems(owner[1]) & topic):
                continue
            if i + 1 < len(words):
                others.add(i + 1)
                if i + 2 < len(words) and straight(words[i + 1]).lower() not in _GAP_WORDS:
                    others.add(i + 2)
        marks = []
        for i, word in enumerate(words):
            low = straight(word).lower()
            if stems(word) & topic:
                marks.append("zzother" if i in others else "zzthing")
            elif named and low in ("mine", "ours"):
                marks.append("zzthing")
            else:
                marks.append(low)
        out.append(" ".join(marks))
    return out


def anothers_thing(sentence: str, topic: frozenset[str], thread: str = "") -> bool:
    """F-1: True when each word of the thread (`topic`) in `sentence` is another person's thing by the owner parts
    (`_marked`), so the sentence tells nothing of his own thread ("Dev's interview went well" against "My interview is
    on Thursday")."""
    lines = _marked(sentence, topic, thread)
    return any("zzother" in line.split() for line in lines) and not any("zzthing" in line.split() for line in lines)


# F-2 (lead): how his thing went, read from parts on a clause whose thread words are marked (`_marked`), not from forms
# anywhere in the sentence. The thing as the subject of an outcome verb, with at most a result word or a short
# prepositional phrase between ("The interview at the bakery went well"; not "the exam room was freezing"); a plain done
# report ("chem exam's done", "the hearing wrapped up", "Just finished the half marathon"); a win or loss verb before
# the thing ("nailed the interview", "lost the darts final"); a result that came back ("biopsy came back fine", "results
# from the eye check came back"); a score ("Got 82 on the exam", "came 4th in the race", "71% on the midterm").
_T = r"zzthing(?:\s+zzthing)*"
_DET = r"(?:(?:the|my|our|that|this|a|an)\s+)?"
_ADJ = r"(?:(?!(?:for|to|about|before|after|with|of|in|on|at)\b)[a-z][\w'-]*\s+)?"
_FILL = r"(?:\s+(?:results?|grades?|marks?|scores?|itself|really|finally|actually|all|just|so|honestly|today|yesterday))*"
_PREP = r"(?:\s+(?:at|with|for|in|on|to|from|of)\s+" + _DET + r"[\w'-]+(?:\s+[\w'-]+)?)?"
_TOLD_PARTS = _Rule("|".join([
    r"\b" + _T + _FILL + _PREP + _FILL + r"\s+(?:went|was|were|got|passed|failed|lost|won|cancell?ed|canceled)\b",
    r"\b" + _T + r"\s+(?:(?:is|was|are|were|s)\s+)?(?:(?:all|finally|now|officially|just)\s+)*(?:done|over|finished|wrapped\s+up|"
    r"out\s+of\s+the\s+way|behind\s+me|sorted|complete|completed)\b",
    r"\b(?:finished|did|completed|survived|sat|got\s+through)\s+" + _DET + _ADJ + _T + r"\b",
    r"\bgot\s+" + _DET + _ADJ + _T + r"\s+(?:out\s+of\s+the\s+way|over\s+with|done)\b",
    r"\b(?:nailed|smashed|crushed|killed|rocked|aced|owned|won|passed|bossed|breezed\s+through|sailed\s+through|"
    r"flew\s+through|failed|flunked|bombed|lost|blew|messed\s+up)\s+" + _DET + _ADJ + _T + r"\b",
    r"\b" + _T + r"(?:\s+[\w'-]+){0,2}?\s+came\s+back\b",
    r"\b(?:results?|grades?|marks?)\s+(?:from|of|for)\s+" + _DET + r"(?:[\w'-]+\s+){0,3}?" + _T + r"\s+came\s+back\b",
    r"\b(?:got|scored|shot|bowled|came|finished|placed|ranked)\s+(?:a\s+)?(?:\d[\d.,/%-]*(?:st|nd|rd|th)?|first|second|third|last)"
    r"(?:\s+(?:out\s+of\s+\d[\d.]*|points|percent|marks))?\s+(?:on|in|at|for)\s+" + _DET + _ADJ + _T + r"\b",
    r"(?:^|\s)\d[\d.]*%?\s+(?:on|in|for)\s+" + _DET + _ADJ + _T + r"\b",
]))


def told_outcome(text: str, topic: frozenset[str], named: bool, thread: str = "") -> bool:
    """True when a sentence of `text` tells how the thread whose topic words are `topic` went (round 24; F-2 reads it
    from parts, `_TOLD_PARTS`, on clauses whose thing is marked his or another's, F-1); `named`: the turn right before
    this one named the thread's thing; `thread`: its words."""
    for sentence in _sentences(text):
        if sentence.rstrip().endswith("?") or _NOT_OUTCOME.search(sentence):
            continue
        if any(_TOLD_PARTS.search(line) for line in _marked(sentence, topic, thread)) \
                or (named and _OUTCOME.search(sentence) and _OUTCOME_PRONOUN.search(sentence)):
            return True
    return False


# F-4 (lead): his own thing is something in a day even as the one word beside it: after my/our/a/an/the, with at most
# one word between ("My exam is on Friday.", "I've got a big interview on Thursday."), or right before "on <day>"
# ("Big presentation on Wednesday.").
_MY_THING = _Rule(r"\b(?:my|our|a|an|the)\s+(?:([A-Za-z][\w'-]*)\s+)?([A-Za-z][\w'-]*)", re.I)
_ON_DAY = _Rule(r"\b(?!(?:speak|talk|see|chat|catch|call|ring|text|bye|night|back|later|then|you|me|us|them|it)\b)([A-Za-z][\w'-]*)\s+(?:is\s+|'s\s+)?on\s+(?:the\s+\d|(?:this\s+|next\s+)?(?:" + "|".join(_WEEKDAYS) + r")\b)", re.I)


def thread_of(chunk: str, said_on: date) -> Optional[tuple[Optional[date], str]]:
    """(day or None, why) when this part of what he said is something a friend would ask about later: an event to come
    ("my interview is on Thursday"; not one already over, "I had the dentist today") or something going on ("my mum's
    been ill", "we're moving house"; not "my dad was ill last year"). None otherwise, and always for words of crisis:
    those are not a thread to chat about later."""
    if not chunk or _DISTRESS.search(chunk):
        return None
    day = event_day(chunk, said_on)
    if day is not None:
        if day < said_on or (day == said_on and _PAST.search(chunk)):
            return None
        content = stems(chunk) - _WHEN_WORDS - _SMALL_TALK
        things = [m.group(1) or "" for m in _ON_DAY.finditer(chunk)] + [w or "" for m in _MY_THING.finditer(chunk) for w in (m.group(1), m.group(2))]
        if len(content) < 2 and not (content & frozenset().union(*(stems(w) for w in things))):
            return None  # "Tomorrow then." names a day and nothing in it; "My exam is on Friday." names his thing (F-4)
        return day, "dated"
    if _ONGOING.search(chunk) and not _LONG_AGO.search(chunk):
        return None, "undated"
    return None


def opens_with_greeting(message: str) -> bool:
    """He opens a Talk with a greeting ("Hey Amika!", "Morning, how are you?", "Hi, I'm home"): a moment a friend asks
    how something went. Not when the rest asks something else ("Hey, what's my sister's name?"), and not when his
    words are low or in crisis ("Hey. Rough day.")."""
    m = _GREETING.match(message or "")
    if not m or _DISTRESS.search(message) or _LOW.search(message):
        return False
    rest = message[m.end():].strip()
    if not rest:
        return True
    if "?" in rest and not _HOW_ARE_YOU.match(rest):
        return False
    return len(stems(rest)) <= 6


def follow_up_moment(message: str) -> Optional[str]:
    """"peek" (the Bridge asks whether one is due), "note" (a note of the Bridge's that asks her to raise one),
    "greeting" (a Talk he opens with a greeting), or None."""
    text = (message or "").strip()
    if text == FOLLOW_UP_PEEK:
        return "peek"
    if FOLLOW_UP_MARK in text.lower():
        return "note"
    return "greeting" if opens_with_greeting(text) else None


def thread_due(thread: Thread, today: date) -> bool:
    """Its time has come and not passed: a dated one from the day after its day, an undated one from the day after he
    said it (`DATED_DAYS_AFTER`, `UNDATED_DAYS`). Never before."""
    if thread.state != "open":
        return False
    if thread.event_on:
        after = (today - date.fromisoformat(thread.event_on)).days
        return 1 <= after <= DATED_DAYS_AFTER
    after = (today - date.fromtimestamp(thread.said_at)).days
    return UNDATED_DAYS[0] <= after <= UNDATED_DAYS[1]


def follow_up_line(thread: Thread, today: date) -> str:
    """The lines that ask her to raise it, in her own voice, once."""
    said = date.fromtimestamp(thread.said_at)
    when = f"on {when_label(said, today)} he told you"
    if thread.event_on:
        how = "how it went"
        label = f"; that was {when_label(date.fromisoformat(thread.event_on), today)}"
    else:
        how = "how it is going now"
        label = ""
    return (f"Something he told you that a friend would ask about now ({when}: \"{thread.text}\"{label}).\n"
            f"Start your reply with one short, warm question about it, asking {how}, in your own words: name what it "
            f"was in two or three words, not his exact words. Ask it once. Add nothing he did not tell you.")


def people_from(user_text: str, known: dict[str, str]) -> list[tuple[str, str]]:
    """(name, relation) for the people his words name: "my sister Nora", "my boss there is Priya", "Jake is my best
    friend", "Nora has a baby boy called Leo" (Nora's son: his nephew when Nora is his sister or brother)."""
    found: list[tuple[str, str]] = []
    text = one_line(user_text, 1200)
    for m in _PERSON.finditer(text):
        name = m.group(2)
        if name.split()[-1] not in _NOT_A_NAME:
            found.append((name, m.group(1).lower()))
    for m in _PERSON_IS.finditer(text):
        if m.group(1).split()[-1] not in _NOT_A_NAME:
            found.append((m.group(1), m.group(2).lower()))
    for m in _CHILD.finditer(text):
        parent, kind, child = m.group(1), m.group(2).lower(), m.group(3)
        relation = (known.get(straight(parent).lower()) or "").split()[-1:] or [""]
        if relation[0] in ("sister", "brother"):
            found.append((child, "nephew" if kind in ("boy", "son") else "niece"))
        elif parent.split()[-1] not in _NOT_A_NAME and child.split()[-1] not in _NOT_A_NAME:
            found.append((child, f"{parent}'s {'son' if kind in ('boy', 'son') else 'daughter'}"))
    return found


_WORK_PEOPLE = r"boss|manager|team lead|supervisor|coworker|co-worker|colleague"


def _person_line(name: str, relation: str) -> str:
    return f"{name} is his {relation}." if "'" not in straight(relation) else f"{name} is {relation}."


def _pack(vector: Sequence[float]) -> bytes:
    return array.array("f", vector).tobytes()


def _unpack(blob: Optional[bytes]) -> Optional[array.array]:
    if not blob:
        return None
    vec = array.array("f")
    vec.frombytes(blob)
    return vec


def _cosine(a: Sequence[float], b: Sequence[float]) -> float:
    dot = sum(x * y for x, y in zip(a, b))
    na, nb = math.sqrt(sum(x * x for x in a)), math.sqrt(sum(y * y for y in b))
    return dot / (na * nb) if na and nb else 0.0


_ISO = _Rule(r"\b20\d\d-\d\d-\d\d\b")


_WORD_IN = _Rule(r"[A-Za-z0-9][A-Za-z0-9'\-]*")


def _one_name(text: str) -> bool:
    """A learned fact whose one meaningful word is a name, capitalised after its first word ("He is from Leeds.", "He is
    from New York."): it carries something, where "He is tired." does not (round 17; the learn call's floor is two)."""
    meaning = words(text)
    return len(meaning) == 1 and any(i > 0 and w[:1].isupper() and straight(w).lower() in meaning
                                     for i, w in enumerate(m.group(0) for m in _WORD_IN.finditer(text)))


# A learned line that names him ("His name is March.", learn-shapes run 47677249332, round 18), and the word it names.
_LEARNED_NAME = _Rule(r"\b(?:his name is|his name\s?'?s|he is called|he\s?'?s called|he is named|he\s?'?s named|he goes by)\s+([^\s.,!?;:]+)", re.I)
# His own name frames: the name follows one of them in his words ("my name is Tobin", "I'm called Tobin").
_NAME_FRAME = r"\b(?:my name is|(?:my\s+)?name\s?'?s|calls?\s+me|i go by|this is|(?:i am|i\s?'?m)(?:\s+(?:called|named))?)\s+"


def unframed_name(text: str, said: str) -> bool:
    """Whether a learned line names him with a word that his own words do not give in a name frame of his own (my name
    is / I'm / I am / call me / name's / I go by / they call me / everyone calls me / this is): a capitalised word outside
    one (a place, a month, a weekday: "I moved to March.") is never his name (round 18), nor a name in someone else's
    words or one he refuses ("My boss said call me Dave.", "Don't call me Al."; `_own_frame`, round 19). After "I'm
    called" the word must be capitalised or one of the given names ("I'm called upon a lot"). A line that names no one
    is not unframed."""
    if not (m := _LEARNED_NAME.search(text)):
        return False
    rule = _Rule(_NAME_FRAME + "(" + re.escape(straight(m.group(1))) + r")(?![\w'\-])", re.I)
    for sentence in _sentences(said):
        for f in rule.finditer(sentence):
            frame, typed = sentence[f.start():f.start(1)].strip(), f.group(1)
            if not _own_frame(sentence[:f.start()], frame):
                continue
            if frame.lower().endswith(("called", "named")) and not (typed[:1].isupper() or _folded(typed) in _given_names()):
                continue
            return False
    return True


# A learned like or dislike ("He likes Easter Island.", "He dislikes cold weather.": learn-shapes runs 47705100335 and
# 47705121488, line 10, from "I'm from Easter Island.") does not file from a plain fact with no liking word in it
# (round 20, `unliked`): "I love jazz" gives "He loves jazz.", "I'm from Easter Island." gives no like.
_LEARNED_LIKE = _Rule(r"\b(?:he\s+(?:(?:really|also|still|truly|especially|absolutely|always|deeply)\s+)*(?:likes|loves|enjoys|adores|hates|dislikes|detests|despises|prefers|can'?t\s+stand|cannot\s+stand|does\s*n[o']?t\s+like|is\s+(?:a\s+(?:big\s+|huge\s+)?fan\s+of|into|fond\s+of|passionate\s+about|crazy\s+about|obsessed\s+with))|his\s+(?:(?:all[\s-]time|very)\s+)?favou?rite)\b", re.I)
_LIKING_WORD = _Rule(r"\b(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b", re.I)
# A liking word in a question to her or about her ("Do you like jazz?", "What's your favourite colour?") is not his.
_YOUR_LIKING = _Rule(r"\b(?:you(?:'d|'ll|'re)?|your|yours)\s+(?:\w+\s+)?(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|hates?|hated|hating|dislike\w*|detest\w*|despise\w*|prefer\w*|can'?t\s+stand|cannot\s+stand|fan\s+of|into|fond\s+of|favou?rites?|fave|passion\w*|crazy\s+about|obsessed|can'?t\s+get\s+enough|cannot\s+get\s+enough|my\s+jam|nothing\s+beats|sucker\s+for|can'?t\s+bear|cannot\s+bear|drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)|(?:'d|would)\s+(?:much\s+)?rather|go-?to|live\s+for|(?:mad|nuts|wild)\s+about|keen\s+on|loath\w*|kick\s+out\s+of|hooked\s+on|addicted\s+to|can'?t\s+live\s+without|big\s+on|soft\s+spot)\b", re.I)


# His words as a plain fact ("I'm from Easter Island.", "I work at the mill.", "My dog is called Rex."): with no liking
# word, a learned like or dislike from them is the learn call's own invention (round 20, lead's ruling (B): a closed frame
# list, so likes said in words no list catches, "fishing's my thing", still file).
_PLAIN_FACT = _Rule(r"\b(?:i\s*'?m|i\s+am)\s+from\b|\bi\s+(?:live[sd]?|work(?:s|ed)?|moved|went|grew\s+up|was\s+born|own(?:ed)?|have|bought)\b|\bi\s*'?ve\s+got\b|\bmy\s+\w+(?:\s+\w+)?\s+(?:is|was|'s)\s+(?:called|named|an?)\b", re.I)


# Round 21: a liking word counts as his only in his own frame (closed and positive):
# - a subject that is his (I / I'm / I've / I'd / me / we / us / "me and the wife" / "the wife and I") + up to four words
#   + the liking word; or the same subject + up to eight words + "and" + the liking word, two verbs under one pronoun
#   ("I tried pottery and loved it"), with no other person or report in between; or "I" + an aside in commas or dashes
#   + the liking word ("I, of all people, love the opera");
# - "my favourite / fave / jam / passion / go-to / thing"; a liking word then "me" ("love me a bit of footy"); "I'd
#   rather", "drives me nuts", "nothing beats"; a sentence that opens on one ("Big fan of a long walk").
# Not inside quotes (his own words quoted by him, "I always say 'I love a good curry'", stay his), not in a sentence
# that reports, supposes, hedges, holds another's belief about him ("my wife thinks I love fishing") or a like he has
# dropped ("used to", "went off", "any more"), not in words that deny it ("just kidding", "yeah right"). An opening
# hedge in his own voice ("honestly", "if I'm honest", "I have to say", "not gonna lie") is read through. A "don't" or
# "never" before it keeps it only as a dislike ("I don't like spicy food", not "I don't hate my boss"), except "never ...
# as much as / more than", which praises. "into" is one only after a form of be or get ("I'm really into it", not "the
# train into Harwick"); "like" after feel / look / sound / seem is not his liking ("I feel like a nap").
_LIKING = _LIKING_WORD.pattern[len(r"\b(?:"):-len(r")\b")]
_HIS_SUBJECT = (r"(?:i|im|ive|i'm|i\s+am|i've|i'd|me|myself|we|we're|we've|us(?:\s+lot)?|me\s+and\s+(?:the\s+|my\s+)?\w+"
                r"|(?:my\s+|the\s+)?\w+\s+and\s+i)")
_OWN_GAP = r"((?:\s+(?!(?:he|she|they|it|you|his|her|their|but|and|or|because|so|says?|said)\b)[\w']+,?){0,4}?)"
_TWO_VERB_GAP = (r"((?:\s+(?!(?:he|she|they|you|we|everyone|everybody|nobody|people|but|or|because|so|says?|said|think"
                 r"|thinks|thought|reckons?|heard|hear|told|tells?|guess)\b)[\w']+,?){1,8}?)")
_OWN_ADVERB = r"(?:(?:really|just|absolutely|totally|honestly|actually|still|properly|truly|always)\s+)?"
_OWN_LIKING = _Rule(
    r"\b" + _HIS_SUBJECT + _OWN_GAP + r"\s+(" + _LIKING + r")\b"
    r"|\b" + _HIS_SUBJECT + _TWO_VERB_GAP + r"\s+and\s+(?:i\s+)?" + _OWN_ADVERB + r"(" + _LIKING + r")\b"
    r"|\bi\s*(?:,[^,]{1,40},|\s[-–—]\s?[^-–—]{1,60}\s?[-–—])\s*" + _OWN_ADVERB
    + r"(" + _LIKING + r")\b"
    r"|\bmy\s+(?:all[\s-]time\s+)?(?:favou?rites?|fave|jam|passion|go-?to|thing)\b|\b(?:" + _LIKING + r")\s+me\b"
    r"|\bi(?:'d|\s+would)\s+(?:much\s+)?rather\b|\b(?:drives?\s+me\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)"
    r"|nothing\s+beats)\b"
    r"|^\W*((?:(?:honestly|really|a|big|huge|massive|total|never|not|don'?t|dont)\s+){0,2})(" + _LIKING + r")\b", re.I)
_NOT_HIS_SENTENCE = _Rule(r"\b(?:if|suppose|supposing|imagine|do\s+you\s+think|would\s+you|wouldn'?t\s+say"
                          r"|would\s+not\s+say|never\s+said|not\s+that|not\s+saying|apparently|says|said|reckons?"
                          r"|keeps?\s+saying|told\s+me|according\s+to|wonder(?:ed|ing|s)?|whether|used\s+to"
                          r"|any\s?more|no\s+longer|went\s+off|gone\s+off|grew\s+out\s+of)\b"
                          r"|(?<!\bi\s)\b(?:thinks?|thought|assumes?|assumed|believes?|believed|swears|figures|figured"
                          r"|(?:is|are)\s+convinced)\s+(?:that\s+)?(?:i|im|i'm|i'd|i've)\b", re.I)
# A like he takes back (round 23, closed forms only): "just kidding", "yeah right", ", joking,", a line ending ", not.",
# "Joking." or "Kidding." as a sentence of its own, a line ending "but that's long gone", "long gone now" or "not any
# more". What follows the take-back is his: "I love mowing the lawn, just kidding, I hate it." keeps "He hates mowing
# the lawn."
_DENIED = _Rule(r"\b(?:just|only)\s+(?:kidding|joking)\b|\bi'?m\s+(?:kidding|joking)\b|\byeah,?\s+right\b"
                r"|,\s*(?:kidding|joking)\s*,|,\s*not\s*[.!]*\s*$"
                r"|(?:^|(?<=[.!?])\s)\s*(?:kidding|joking)\b(?:\s*[.!]+|\s*,\s*obviously[.!]*|\s*$)"
                r"|(?:,|\bbut)\s+(?:(?:that'?s|it'?s|that\s+is|it\s+is)\s+)?long\s+gone(?:\s+now)?\s*[.!]*\s*$"
                r"|(?:,|\bbut)\s+not\s+any\s?more(?:\s+now)?\s*[.!]*\s*$", re.I)
_DISLIKE_SAID = _Rule(r"\b(?:hate|hates|hated|detest|detests|despise|despises|loathe|loathes|can'?t\s+stand"
                      r"|cannot\s+stand)\b", re.I)
_OWN_HEDGE = _Rule(r"\b(?:if\s+i'?m\s+(?:being\s+)?honest|if\s+you\s+ask\s+me|to\s+be\s+honest|i\s+(?:have|had|gotta|got)"
                   r"\s+to\s+say|i\s+must\s+say|i'?ve\s+got\s+to\s+say|i'?ll\s+be\s+honest|not\s+gonna\s+lie"
                   r"|truth\s+be\s+told|honestly)\b", re.I)
_OWN_QUOTE = _Rule(r"\bi\s+(?:(?:always|often|keep|just|once)\s+)?(?:say|said|tell|told|keep\s+saying)(?:\s+(?:her|him"
                   r"|them|people|everyone|my\s+\w+))?\s*,?\s*(['\"])(.*?)\1", re.I)
_QUOTED = _Rule(r"(?:^|(?<=\s))'[^']*'(?=[\s.,!?]|$)|\"[^\"]*\"")
_SENTENCE_END = _Rule(r"(?<=[.!?;])\s+|,\s+(?=but\b)", re.I)
_OWN_NOT = _Rule(r"\b(?:don'?t|do\s+not|didn'?t|did\s+not|never|not|dont|won'?t|wouldn'?t)\b", re.I)
_PRAISE_AFTER = _Rule(r"\b(?:as\s+much\s+as|more\s+than|better\s+than)\b", re.I)
_POSITIVE = _Rule(r"(?:likes?|liked|liking|loves?|loved|loving|enjoy\w*|adore\w*|prefer\w*|fan\s+of|into|fond\s+of"
                  r"|keen\s+on|big\s+on)", re.I)
_LEARNED_DISLIKE = _Rule(r"\b(?:dislikes|hates|detests|despises|can'?t\s+stand|cannot\s+stand|does\s*n[o']?t\s+like"
                         r"|is\s+not\s+a\s+fan)\b", re.I)
_BE_BEFORE = _Rule(r"(?:'m|\bim|\bam|\bis|\bare|\bwas|\bwere|\bbe|\bbeen|'re|\bget|\bgot|\bgetting)"
                   r"(?:\s+(?:really|totally|so|well|very|properly|massively))?\s*$", re.I)
_SENSE_BEFORE = _Rule(r"\b(?:feel|feels|felt|feeling|look|looks|looked|looking|sound|sounds|sounded|seem|seems|seemed)"
                      r"\s*$", re.I)


def _a_liking_word(text: str, start: int, word: str) -> bool:
    return word.lower() != "into" or bool(_BE_BEFORE.search(text[:start]))


def _his_liking_word(text: str, start: int, word: str) -> bool:
    return _a_liking_word(text, start, word) and not (word.lower() == "like" and _SENSE_BEFORE.search(text[:start]))


def _carries_liking(text: str) -> bool:
    return any(_a_liking_word(text, m.start(), m.group(0)) for m in _LIKING_WORD.finditer(text))


def _liking_clauses(text: str) -> list[str]:
    out, at = [], 0
    for m in _SENTENCE_END.finditer(text):
        out.append(text[at:m.start()])
        at = m.end()
    return out + [text[at:]]


# _OWN_LIKING's groups: (gap, word) for the plain frame, the two-verb frame and a sentence's opening; (word) after an
# aside. The other forms have none: they are his as they stand.
_OWN_GROUPS = ((1, 2), (3, 4), (0, 5), (6, 7))


def _liking_in_own_frame(sentence: str, text: str) -> bool:
    """Whether a sentence of his carries a liking word in his own frame, for the learned line `text`."""
    for m in _OWN_LIKING.finditer(sentence):
        found = next(((g, w) for g, w in _OWN_GROUPS if m.group(w) is not None), None)
        if found is None:
            return True
        word, gap = m.group(found[1]), (m.group(found[0]) or "") if found[0] else ""
        if not _his_liking_word(sentence, m.start(found[1]), word):
            continue
        if _OWN_NOT.search(gap):
            if _POSITIVE.fullmatch(word) and (_PRAISE_AFTER.search(sentence[m.end(found[1]):])
                                               or _LEARNED_DISLIKE.search(text)):
                return True
            continue
        return True
    return False


def liked_by_another(text: str, said: str) -> bool:
    """Whether his words carry a liking word but none in his own frame, so a learned like or dislike of his is not his
    (round 21): "My wife loves gardening." gives no "He loves gardening.", and it is not moved onto her either."""
    if not _carries_liking(said):
        return False
    said = straight(said)
    denied = _DENIED.finditer(said)
    if denied:
        rest = said[denied[-1].end():]  # what he says after taking it back is his: a dislike he states stands
        return not (_LEARNED_DISLIKE.search(text) and _DISLIKE_SAID.search(rest)
                    and any(_liking_in_own_frame(c, text) for c in _liking_clauses(rest)))
    quoted = [m.group(2) for m in _OWN_QUOTE.finditer(said)]
    own = _YOUR_LIKING.sub(" ", _QUOTED.sub(" ", _OWN_HEDGE.sub(" ", _OWN_QUOTE.sub(" ", said))))
    for sentence in quoted + _liking_clauses(own):
        if _carries_liking(sentence) and not _NOT_HIS_SENTENCE.search(sentence) and _liking_in_own_frame(sentence, text):
            return False
    return True


def unliked(text: str, said: str) -> bool:
    """Whether a learned line gives him a like or dislike that is not his: from words that only state a plain fact (a
    closed frame list) and carry no liking word (round 20), or from words whose liking words are all someone else's
    (round 21). A line that gives no like is not unliked."""
    said = said or ""
    if not _LEARNED_LIKE.search(text):
        return False
    if _PLAIN_FACT.search(said) and not _LIKING_WORD.search(_YOUR_LIKING.sub(" ", said)):
        return True
    return liked_by_another(text, said)


# A learned line that places him ("He moved to March.", "His location is March.", learn-shapes run 47692927184 line 11,
# round 19), and the word it places him at.
_LEARNED_PLACE = _Rule(r"\b(?:he\s+(?:lives|lived|is living|moved|is moving|moves|is from|comes from|came from|grew up|is based|"
                       r"is staying|stays)|he\s?'?s\s+(?:living|moving|from|based|staying)|his\s+(?:location|home|hometown|"
                       r"home town|city|town|country|place of origin)\s+is)\s+(?:(?:in|to|at|from)\s+)?(?:the\s+)?([^\s.,!?;:]+)", re.I)


def dated_place(text: str) -> bool:
    """Whether a learned line places him at a month or a weekday: never a place, any more than it is his name (round
    19). A line that places him nowhere is not one."""
    return bool((m := _LEARNED_PLACE.search(text)) and straight(m.group(1)).lower() in _MONTHS + _WEEKDAYS)


def unsaid(text: str, said: str, initial: bool = False) -> list[str]:
    """The names, numbers and days in `text` that `said` does not have (a name: a capitalised word not at the start of
    a sentence, or anywhere with `initial`; an ISO day is the learn call's own way of writing a day)."""
    lowered = (said or "").lower()
    out = []
    for sentence in _sentences(_ISO.sub(" ", text)):
        for index, word in enumerate(m.group(0) for m in _WORD_IN.finditer(sentence)):
            w = word[:-2] if straight(word[-2:]) == "'s" else word
            name = w[:1].isupper() and (index > 0 or initial) and w not in ("I", "He", "His", "Him")
            if (name or any(c.isdigit() for c in w) or w.lower() in _WEEKDAYS or w.lower() in _MONTHS) \
                    and not re.search(rf"\b{re.escape(straight(w).lower())}", straight(lowered)):
                out.append(word)
    return out


# ------------------------------------------------------------------------------------------------ the store
def stated_name(user_text: str) -> str:
    """His own name when this message states it ("My name is Sam", "call me Sam"), else "". Questions don't count, nor
    a name he quotes someone else saying (round 17)."""
    name = _stated(user_text)
    if name and (unquoted := _unquoted(user_text)) != user_text and _stated(unquoted) != name:
        return ""
    return name


def _stated(user_text: str) -> str:
    for s in _sentences(user_text):
        if s.rstrip().endswith("?"):
            continue
        if name := _his_name(s):
            return name
    return ""


# A negative fact of his on one content word ("He has no siblings.", "He is not religious."): "no" and "not" are small
# words, so `words` alone would call it empty (lead, 2026-12-13: a real negative fact files).
# The thing it negates must be in his own words of that turn (lead's ruling after phone-eval's count: the learn call
# adds "He does not like <a food he never named>" beside the real dislike).
_HIS_NEGATIVE = _Rule(r"^(?:he|his)\b[^.!?]*\b(?:no|not|never|none)\b", re.I)
# One word he may say for the thing the learn call names (a closed list): "No kids" is "He has no children".
_SAME_THING = {"child": {"kid"}, "tv": {"tel", "telly", "television"}, "sibling": {"brother", "sister"},
               "mother": {"mum", "mom"}, "father": {"dad"}, "car": {"motor"}}


def _negated_said(text: str, said: str) -> bool:
    """Every word of a one-word negative line is in his own words of that turn, or a word of `_SAME_THING` for it."""
    his = stems(said)
    return all(s in his or _SAME_THING.get(s, set()) & his for s in stems(text))


class MemoryStore:
    def __init__(self, path: Path | str, keep_turns: int = 5000, max_facts: int = 2000, repo_root: Optional[Path] = None,
                 clock: Callable[[], float] = time.time, budget_tokens: int = BUDGET_TOKENS):
        self.path = Path(path).expanduser()
        self.keep_turns, self.max_facts, self.budget_tokens = keep_turns, max_facts, budget_tokens
        self.clock = clock  # the eval and tests set the day; her brain uses the real time
        # embed(texts) -> vectors: a small local embedding model through Ollama (config `embed`); None: words only
        self.embed: Optional[Callable[[list[str]], list[list[float]]]] = None
        root = (repo_root or Path(__file__).resolve().parents[2]).resolve()
        resolved = self.path.resolve()
        if (root / ".git").exists() and (resolved == root or root in resolved.parents):
            raise ValueError(f"her memory must not live in the repository ({resolved}); set AMIKA_BRAIN_HOME elsewhere")
        self.lock = threading.RLock()
        self.db: Optional[sqlite3.Connection] = None
        self._open()

    def _open(self) -> None:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        try:
            self.path.parent.chmod(0o700)  # her memory is his private talk: the folder is for this user only
        except OSError:
            pass
        self.db = sqlite3.connect(self.path, check_same_thread=False, isolation_level=None)
        self.db.execute("PRAGMA journal_mode=WAL")
        self.db.execute("PRAGMA secure_delete=ON")
        self.db.executescript(SCHEMA)
        have = {row[1] for row in self.db.execute("PRAGMA table_info(facts)")}
        for column, kind in COLUMNS.items():
            if column not in have:
                self.db.execute(f"ALTER TABLE facts ADD COLUMN {column} {kind}")  # nosec B608: names from COLUMNS
        try:
            self.path.chmod(0o600)
        except OSError:
            pass
        self._rekey_marks()
        self._backfill()

    _THREAD_STEP = {"open": 0, "asked": 1, "settled": 2}

    def _rekey_marks(self) -> None:
        """Once per store: the facts, history and threads filed under a key from before cc219285 move to the key
        their words have now (see _key_now, _move_keys). Where two rows meet, the newer fact is kept and the older one's
        words go to its history; of two threads the older is kept, at the further of the two states (asked or
        settled), so she does not ask twice."""
        with self.lock:
            assert self.db is not None
            db = self.db
            if db.execute("SELECT 1 FROM meta WHERE name = 'straight_keys' AND value = '2'").fetchone():  # 2: and people
                return
            db.execute("SAVEPOINT straight_keys")
            try:
                self._move_keys(db)
            except BaseException:
                db.execute("ROLLBACK TO straight_keys")
                db.execute("RELEASE straight_keys")
                raise
            db.execute("INSERT OR REPLACE INTO meta (name, value) VALUES ('straight_keys', '2')")
            db.execute("RELEASE straight_keys")

    def _move_keys(self, db: sqlite3.Connection) -> None:
        """Each key's rows (fact, history, thread) move together, to the key read from the first of them whose words
        made that key: the fact, then the thread, then the history from the oldest (a corrected thread's first words
        are there, round 17-1; a fact said again without the mark keeps its key, 17-4; both ports read in this order,
        17-5). Every moving key goes to a key of its own first, so a key one row leaves is free for another (17-3)."""
        moves: list[tuple[str, str]] = []
        keys = sorted({k for (k,) in db.execute("SELECT key FROM facts UNION SELECT key FROM threads")})
        for key in keys:
            texts = [r[0] for r in db.execute("SELECT text FROM facts WHERE key = ? ORDER BY id", (key,))]
            texts += [r[0] for r in db.execute("SELECT text FROM threads WHERE key = ? ORDER BY id", (key,))]
            new = next((n for t in texts if isinstance(t, str) and (n := _key_now(key, t))), None)
            if new is None and key.partition(":")[0] in _REKEYED:
                for (t,) in db.execute("SELECT text FROM fact_history WHERE key = ? ORDER BY at, id", (key,)):
                    if isinstance(t, str) and (new := _key_now(key, t)):
                        break
            if new and new != key:
                moves.append((key, new))
        for i, (old, _new) in enumerate(moves):
            for table in ("facts", "fact_history", "threads"):
                db.execute(f"UPDATE {table} SET key = ? WHERE key = ?", (f"\x00rekey:{i}", old))
        for i, (_old, new) in enumerate(moves):
            old = f"\x00rekey:{i}"
            mine = db.execute("SELECT id, kind, text, at FROM facts WHERE key = ?", (old,)).fetchone()
            there = db.execute("SELECT id, kind, text, at FROM facts WHERE key = ?", (new,)).fetchone()
            if mine and there:
                newer, older = (mine, there) if mine[3] > there[3] else (there, mine)
                if straight(older[2]) != straight(newer[2]):  # the same words in another mark are not history
                    db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, ?, ?, ?, ?)",
                               (new, older[1], older[2], older[3], newer[3]))
                db.execute("DELETE FROM facts WHERE id = ?", (older[0],))
                db.execute("UPDATE facts SET key = ? WHERE id = ?", (new, newer[0]))
            elif mine:
                db.execute("UPDATE facts SET key = ? WHERE id = ?", (new, mine[0]))
            db.execute("UPDATE fact_history SET key = ? WHERE key = ?", (new, old))
            mine = db.execute("SELECT id, said_at, state, asked_at, settled_at FROM threads WHERE key = ?", (old,)).fetchone()
            there = db.execute("SELECT id, said_at, state, asked_at, settled_at FROM threads WHERE key = ?", (new,)).fetchone()
            if mine and there:
                first, second = (mine, there) if (mine[1], mine[0]) <= (there[1], there[0]) else (there, mine)
                on = max(first, second, key=lambda t: self._THREAD_STEP.get(t[2], 0))
                asked = [t[3] for t in (first, second) if t[3] is not None]
                db.execute("DELETE FROM threads WHERE id = ?", (second[0],))
                db.execute("UPDATE threads SET key = ?, state = ?, asked_at = ?, settled_at = ? WHERE id = ?",
                           (new, on[2], min(asked) if asked and on[2] != "open" else None,
                            on[4] if on[2] == "settled" else None, first[0]))
            elif mine:
                db.execute("UPDATE threads SET key = ? WHERE id = ?", (new, mine[0]))

    def _backfill(self) -> None:
        """A memory from before her life memory (only rule facts): what he said in the turns it holds becomes what
        she knows, once, in the order he said it."""
        with self.lock:
            assert self.db is not None
            if self.db.execute("SELECT 1 FROM meta WHERE name = 'life'").fetchone():
                return
            # the newest 1500 (5000 turns took 6 s on a Linux runner): more than her facts can hold anyway
            rows = self.db.execute("SELECT user_text, at FROM turns WHERE kind = 'talk' ORDER BY id DESC LIMIT 1500").fetchall()[::-1]
            self.db.execute("INSERT OR REPLACE INTO meta (name, value) VALUES ('life', '1')")
        for user_text, at in rows:
            self.learn_from(user_text, at=at)

    def close(self) -> None:
        with self.lock:
            if self.db is not None:
                self.db.close()
                self.db = None

    # --------------------------------------------------------------------------------------------- transcript
    def add_turn(self, turn_id: str, user_text: str, reply_text: str, reply_raw: str, kind: str = "talk",
                 at: Optional[float] = None) -> None:
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES (?, ?, ?, ?, ?, ?)",
                            (turn_id[:80], self.clock() if at is None else at, kind, user_text[:4000], reply_text[:4000],
                             reply_raw[:4000]))
            self.db.execute("DELETE FROM turns WHERE id <= (SELECT MAX(id) FROM turns) - ?", (self.keep_turns,))

    def cut_turn(self, turn_id: str, reply_text: str, reply_raw: str) -> None:
        """Barge-in: he heard only part of a reply that was already kept; it is kept only up to there."""
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE turns SET reply_text = ?, reply_raw = ? WHERE turn_id = ?",
                            (reply_text[:4000], reply_raw[:4000], turn_id[:80]))

    def drop_turn(self, turn_id: str) -> None:
        """Barge-in: he heard none of a reply that was already kept."""
        with self.lock:
            assert self.db is not None
            self.db.execute("DELETE FROM turns WHERE turn_id = ?", (turn_id[:80],))

    def recent_turns(self, count: int) -> list[StoredTurn]:
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT turn_id, at, kind, user_text, reply_text, reply_raw FROM turns ORDER BY id DESC LIMIT ?",
                                   (max(0, count),)).fetchall()
        return [StoredTurn(*row) for row in reversed(rows)]

    # --------------------------------------------------------------------------------------------- facts
    def learn(self, key: str, kind: str, text: str, at: Optional[float] = None, event_on: Optional[str] = None,
              person: Optional[str] = None) -> bool:
        """Keep a fact; one with the same key replaces the older one (which is kept as history only, when its words
        differ). False when there was nothing to keep."""
        text = one_line(text)
        if not text or not key:
            return False
        at = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            old = self.db.execute("SELECT kind, text, at FROM facts WHERE key = ?", (key[:120],)).fetchone()
            if old and old[1] != text:
                self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, ?, ?, ?, ?)",
                                (key[:120], old[0], old[1], old[2], at))
            self.db.execute("INSERT INTO facts (key, kind, text, at, event_on, person, vec) VALUES (?, ?, ?, ?, ?, ?, NULL) "
                            "ON CONFLICT(key) DO UPDATE SET kind = excluded.kind, text = excluded.text, at = excluded.at, "
                            "event_on = excluded.event_on, person = excluded.person, "
                            "vec = CASE WHEN facts.text = excluded.text THEN facts.vec ELSE NULL END",
                            (key[:120], kind, text, at, event_on, person))
            if key == "work" and old and old[1] != text:  # a new job: the work people he named before are from the old one
                for pkey, ptext, pat, name in self.db.execute(
                        "SELECT key, text, at, person FROM facts WHERE kind = 'person' AND person IS NOT NULL AND at < ?", (at,)).fetchall():
                    m = re.fullmatch(rf"{re.escape(name)} is his ({_WORK_PEOPLE})\.", ptext)
                    if m:
                        self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, 'person', ?, ?, ?)",
                                        (pkey, ptext, pat, at))
                        self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", (_person_line(name, "old " + m.group(1)), pkey))
            # Over the cap: the oldest facts the mind inferred go first, then the oldest things he said. Core facts,
            # people and events still to come stay.
            extra = self.db.execute("SELECT COUNT(*) FROM facts").fetchone()[0] - self.max_facts
            if extra > 0:
                today = date.fromtimestamp(at).isoformat()
                self.db.execute("DELETE FROM facts WHERE id IN (SELECT id FROM facts WHERE kind NOT IN ('core', 'person') "
                                "AND NOT (event_on IS NOT NULL AND event_on >= ?) "
                                "ORDER BY (kind = 'learned') DESC, at ASC LIMIT ?)", (today, extra))
        return True

    def retire(self, key: str, at: Optional[float] = None) -> bool:
        """Move a fact to history: it is no longer true, and never goes into her prompt again."""
        with self.lock:
            assert self.db is not None
            row = self.db.execute("SELECT kind, text, at FROM facts WHERE key = ?", (key,)).fetchone()
            if not row:
                return False
            self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, ?, ?, ?, ?)",
                            (key, row[0], row[1], row[2], self.clock() if at is None else at))
            self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
            # no longer true: nothing to ask him about ("how did the 10k go?" after he was out of it)
            self.db.execute("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'",
                            (self.clock() if at is None else at, key))
        return True

    def history(self) -> list[Fact]:
        """Facts a correction replaced, oldest first (never in her prompt)."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, at FROM fact_history ORDER BY replaced_at, id").fetchall()
        return [Fact(*row) for row in rows]

    def people(self) -> dict[str, str]:
        """{name in lower case: relation} for the people in his life she knows of."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT person, text FROM facts WHERE kind = 'person' AND person IS NOT NULL").fetchall()
        out = {}
        for name, text in rows:
            m = re.match(rf"{re.escape(name)} is (?:his )?(.+)\.$", text)
            out[straight(name).lower()] = m.group(1) if m else ""  # O’Neil and O'Neil are one person (round 17)
        return out

    def _corrects(self, text: str, before: float, keep: set[str], day: Optional[date] = None) -> bool:
        """A sentence that says something changed retires the older fact on the same topic: the one fact that shares
        the most of its meaningful words with it, when it shares two ("I quit Harbor Books" and "I work at Harbor
        Books"), or one and each names a different day or number ("football is on Thursday now" and "football on
        Tuesdays"). "Moved to Portland for college" shares only "college" with "Jake from college": nothing retired.

        An event to come is not retired when only its day changed (`day`: the day his message now gives it): it is
        kept with the new day ("I've got a job interview at Halden on Friday."), so what else he said of it stays
        (week run 47288326401: "Halden moved my interview" alone left "Halden" a name with no company, and she said
        "Sterling & Finch"), and its thread moves with it. An event he is out of (`_CANCEL`) is retired, with its thread.
        True when an event was moved (his correcting words then open no thread of their own)."""
        cancel = bool(_CANCEL.search(text))
        if not (_CHANGE.search(text) or cancel):
            return False
        topic = stems(text) - _CHANGE_WORDS - (_CANCEL_WORDS if cancel else frozenset())
        facts = [f for f in self.facts() if f.kind in ("said", "learned", "core") and f.at < before and f.key not in keep]
        if not topic:
            return False
        if cancel:
            today = date.fromtimestamp(before).isoformat()
            coming = [(len(topic & stems(f.text) - _WHEN_WORDS), f) for f in facts if f.event_on and f.event_on >= today]
            top = max((n for n, _f in coming), default=0)
            best = [f for n, f in coming if n == top]
            if top and len(best) == 1:  # a day alone is not the thing ("Friday can't come soon enough")
                self.retire(best[0].key, before)
                return False
            if not _CHANGE.search(text):
                return False  # out of something that is no event of his ("I'm out of milk"): nothing else changes
        if day is None and not cancel and (_DELAY.search(text) or _DELAY_LINE.search(text)):
            today = date.fromtimestamp(before).isoformat()
            coming = [(len(topic & stems(f.text)), f) for f in facts if f.event_on and f.event_on >= today]
            top = max((n for n, _f in coming), default=0)
            best = [f for n, f in coming if n == top]
            if top and len(best) == 1:
                self._undate_event(best[0], before)
                return True
        scored = [(len(topic & stems(f.text)), f) for f in facts]
        top = max((n for n, _f in scored), default=0)
        if top == 0:
            return False
        best = [f for n, f in scored if n == top]
        if top == 1 or len(best) > 1:  # one shared word, or a tie: only a fact whose day or number differs
            values = _values(text)
            best = [f for f in best if values and _values(f.text) and _values(f.text) != values]
        if len(best) != 1:
            return False
        old = best[0]
        if old.event_on and day is not None and day.isoformat() != old.event_on and not cancel \
                and old.event_on >= date.fromtimestamp(before).isoformat():
            self._move_event(old, day, before)
            return True
        if not cancel and old.event_on and old.event_on >= date.fromtimestamp(before).isoformat() and _DELAY_LINE.search(text):
            self._undate_event(old, before)  # a delay never retires a thing still to come (F2-2): its day goes, not it
            return True
        self.retire(old.key, before)
        return False

    def _call_off(self, user_text: str, at: float) -> None:
        """F2-4: a call-off said with "it" and no word of any thing of his (`_CANCEL_IT`), in any sentence of the
        message, retires the one coming event with an open or asked thread; with none or more than one, nothing."""
        for sentence in _sentences(user_text):
            if not (_CANCEL_IT.search(sentence) and _CANCEL.search(sentence)) or _PAST_CALL_OFF.search(sentence):
                continue
            topic = stems(sentence) - _CHANGE_WORDS - _CANCEL_WORDS
            facts = [f for f in self.facts() if f.kind in ("said", "learned", "core") and f.at < at]
            if any(topic & stems(f.text) - _WHEN_WORDS for f in facts):
                continue  # a word of a thing of his: the topic rules read it (`_corrects`)
            today = date.fromtimestamp(at).isoformat()
            open_keys = {t.key for t in self.threads() if t.state != "settled"}
            coming = [f for f in facts if f.event_on and f.event_on >= today and f.key in open_keys]
            if len(coming) == 1:  # "it's not happening anymore" with one thing of his coming up
                self.retire(coming[0].key, at)
            return

    def _undate_event(self, fact: Fact, at: float) -> None:
        """An event he put off with no new day (F-3): kept, with no day, its words saying so; its thread stays open,
        undated, counted from now."""
        text = f"{fact.text.rstrip().rstrip('.')} (put off, no new day yet)"
        self.learn(fact.key, fact.kind, text, at=at, event_on=None, person=fact.person)
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET event_on = NULL, said_at = ? WHERE key = ? AND state = 'open'",
                            (at, fact.key))  # his words stay the thread's (D-467)

    def _move_event(self, fact: Fact, day: date, at: float) -> None:
        """An event he moved: its words with the new day in place of the old one (the old words go to history), its day
        and its thread's day the new one."""
        text = fact.text
        named = [w for w in _WEEKDAYS if re.search(rf"\b{w}\b", text, re.I)]
        if len(named) == 1:
            text = re.sub(rf"\b{named[0]}\b", day.strftime("%A"), text, flags=re.I)
        else:
            text = f"{text} (moved to {day.strftime('%A')} {day.day} {day.strftime('%B')})"
        self.learn(fact.key, fact.kind, text, at=at, event_on=day.isoformat(), person=fact.person)
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET event_on = ? WHERE key = ? AND state != 'settled'",
                            (day.isoformat(), fact.key))  # the new day is data; his words stay the thread's (D-467)

    def learn_from(self, user_text: str, at: Optional[float] = None) -> int:
        """Everything the rules find in one message of his: the core facts and the older rules, the people, and what
        he told her about his life (with the day of an event), corrections first retiring what they replace."""
        at = self.clock() if at is None else at
        said_on = date.fromtimestamp(at)
        count = 0
        keys: set[str] = set()
        if _FORGET.search(user_text):
            self.forget_thread(at)
        spoken = self._spoken_of(user_text, at)  # before settling: the threads his words are about
        settled = self._settle_from(user_text, at)
        self._call_off(user_text, at)
        known = self.people()
        for name, relation in people_from(user_text, known):
            key = f"person:{straight(name).lower()}"
            count += self.learn(key, "person", _person_line(name, relation), at=at, person=name)
            keys.add(key)
            known[straight(name).lower()] = relation
        for key, kind, text in facts_from(user_text):
            count += self.learn(key, kind, text, at=at)
            keys.add(key)
        ruled = [s for s in _sentences(user_text) if facts_from(s)]  # said once already, by its rule
        for chunk in chunks_from(user_text, skip=ruled):
            day = event_day(chunk, said_on)
            if day is not None and (_DELAY.search(chunk) or _DELAY_LINE.search(chunk)) and _TWO_WAY_DAY.search(chunk):
                day = None  # "moved to next Friday": cleared, not guessed
            moved = False
            for sentence in _sentences(chunk):  # what changed is said in one sentence: its topic is that sentence's
                moved |= self._corrects(sentence, at, keys, day)
            key = _key_for(chunk, "life")
            count += self.learn(key, "said", chunk, at=at, event_on=day.isoformat() if day else None)
            keys.add(key)
            found = thread_of(chunk, said_on)
            if found is not None and not moved and (not _CANCEL.search(chunk) or _MY_HURT.search(chunk)) \
                    and not _DELAY_LINE.search(chunk) and not any(len(_topic(chunk) & _topic(t.text)) >= 2 for t in settled + spoken) \
                    and not self._same_thread(chunk, at, found[0]):
                self._open_thread(key, chunk, at, found[0])  # not his answer to the one it settles ("it went well on Friday")
        return count

    # --------------------------------------------------------------------------------------------- open threads
    def threads(self) -> list[Thread]:
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, text, said_at, event_on, state, asked_at, settled_at FROM threads "
                                   "ORDER BY said_at, id").fetchall()
        return [Thread(*row) for row in rows]

    def _open_thread(self, key: str, text: str, at: float, day: Optional[date]) -> None:
        with self.lock:
            assert self.db is not None
            if self.db.execute("SELECT 1 FROM threads WHERE key = ?", (key,)).fetchone():
                return  # said again: the thread it is already
            self.db.execute("INSERT INTO threads (key, text, said_at, event_on) VALUES (?, ?, ?, ?)",
                            (key, one_line(text), at, day.isoformat() if day else None))
            self.db.execute("DELETE FROM threads WHERE id IN (SELECT id FROM threads ORDER BY state = 'open', said_at "
                            "LIMIT max(0, (SELECT COUNT(*) FROM threads) - ?))", (MAX_THREADS,))

    def _same_thread(self, chunk: str, at: float, day: Optional[date]) -> bool:
        """F-3 (lead): never two open threads for one thing. True when an open thread is the thing `chunk` tells of (its
        one topic word, or two of them, and not another person's by the owner parts, `anothers_thing`; not "another
        exam"); one with a day other than `day` moves to it ("My recital is now on Sunday.")."""
        said = _topic(chunk)
        if _ANOTHER.search(chunk):
            return False
        if day is not None and _ANTICIPATION.search(chunk) and any(
                t.state == "open" and t.said_at < at and t.event_on == day.isoformat() for t in self.threads()):
            return True  # "Friday can't come soon enough" after "My interview is on Friday"
        for thread in self.threads():
            if thread.said_at >= at or thread.state != "open":
                continue
            topic = _topic(thread.text)
            if not topic or len(topic & said) < min(2, len(topic)) or anothers_thing(chunk, topic, thread.text):
                continue
            if day is not None and day.isoformat() != thread.event_on:
                fact = next((f for f in self.facts() if f.key == thread.key), None)
                if fact is not None:
                    self._move_event(fact, day, at)
                else:
                    with self.lock:
                        assert self.db is not None
                        self.db.execute("UPDATE threads SET event_on = ? WHERE key = ?", (day.isoformat(), thread.key))
            return True
        return False

    def _settle(self, key: str, at: float) -> None:
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'", (at, key))

    def _spoken_of(self, user_text: str, at: float) -> list[Thread]:
        """The open threads whose time has come that his words are about (at least two of a thread's topic words, or
        its one): what he says of one is not a new thread ("actually the interview is on Monday now"), told how it
        went or not (round 24 keeps this from before; settling reads a told outcome, `told_outcome`)."""
        today = date.fromtimestamp(at)
        said = _topic(user_text)
        out = []
        for thread in self.threads():
            if thread.said_at >= at or thread.state != "open":
                continue
            started = date.fromisoformat(thread.event_on) if thread.event_on else date.fromtimestamp(thread.said_at) + timedelta(days=1)
            topic = _topic(thread.text)
            if today >= started and topic and len(topic & said) >= min(2, len(topic)):
                out.append(thread)
        return out

    def _settle_from(self, user_text: str, at: float) -> list[Thread]:
        """His words settle a thread: the first thing he says after she asked about it (his answer), or, before she
        asked, his own words on it once its time has come ("the interview went well"). Returns what they settled."""
        today = date.fromtimestamp(at)
        with self.lock:
            assert self.db is not None
            before = self.db.execute("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id < (SELECT MAX(id) "
                                     "FROM turns WHERE kind = 'talk' AND user_text = ? AND at <= ?) ORDER BY id DESC LIMIT 1",
                                     (user_text[:4000], at)).fetchone()
        named = _topic(" ".join(before)) if before else frozenset()  # what the turn right before this one named
        settled = []
        delay = bool(_DELAY_LINE.search(user_text))
        for thread in self.threads():
            if thread.said_at >= at or thread.state == "settled":
                continue
            if delay and (thread.event_on is None or thread.event_on >= today.isoformat()):
                continue  # a delay of a thing still to come never settles it (F2-2); "it got delayed two hours but fine" after
                # the flight is how it went
            if thread.state == "asked" and (thread.asked_at or 0) <= at:
                if not _anothers_answer(user_text, _topic(thread.text)):
                    settled.append(thread)
            elif thread.state == "open":
                started = date.fromisoformat(thread.event_on) if thread.event_on else date.fromtimestamp(thread.said_at) + timedelta(days=1)
                topic = _topic(thread.text)
                if today >= started and topic and told_outcome(user_text, topic, bool(topic & named), thread.text):
                    settled.append(thread)
        for thread in settled:
            self._settle(thread.key, at)
        return settled

    def forget_thread(self, at: Optional[float] = None) -> bool:
        """"Forget that": the thread he spoke of last (the one she asked about last, or else the newest) is deleted,
        with the words of his that hold it. Nothing is kept as history: not its older words (an event he moved keeps
        its first day in `fact_history`), and not his words since that moved or called it off ("Actually the interview
        at the cannery is on Monday now.") (reviewer finding 11-2). Those are the sentences of his own words (facts of
        kind "said") that say something changed (`_CHANGE`, `_CANCEL`) and share two meaningful words with it (`_topic`:
        no days or small talk). The rest of such a fact stays ("Nora had a little girl named Mia"), with its day and
        thread worked out again from what is left; a fact with nothing left goes. A new job or a move the rules made
        from a sentence of it that opens a thread on its own ("I'm starting at Halden next Monday.") is taken back too,
        with what it replaced restored (`_unlearn_change`); a person named beside it is not part of it and stays."""
        at = self.clock() if at is None else at
        threads = [t for t in self.threads() if t.said_at <= at]
        if not threads:
            return False
        last = max(reversed(threads), key=lambda t: max(t.said_at, t.asked_at or 0))  # a tie: the newest one
        with self.lock:
            assert self.db is not None
            words = [last.text] + [r[0] for r in self.db.execute("SELECT text FROM facts WHERE key = ? UNION ALL "
                                                                 "SELECT text FROM fact_history WHERE key = ?", (last.key, last.key))]
            about = frozenset().union(*(_topic(w) for w in words)) - _CHANGE_WORDS - _CANCEL_WORDS

            def moves_it(sentence: str) -> bool:
                return bool(_CHANGE.search(sentence) or _CANCEL.search(sentence)) \
                    and len(about & (_topic(sentence) - _CHANGE_WORDS - _CANCEL_WORDS)) >= 2

            said_on = date.fromtimestamp(last.said_at)
            derived = {k: t for w in words for s in _sentences(w) if thread_of(s, said_on) is not None
                       for k, _kind, t in facts_from(s) if k in _CHANGED_LIFE and t.endswith(_CHANGED_LIFE[k])}
            for table in ("threads", "facts", "fact_history"):
                self.db.execute(f"DELETE FROM {table} WHERE key = ?", (last.key,))  # nosec B608: the three names above
            for key, text in derived.items():
                self._unlearn_change(key, text, last.said_at, at)
            for key, text, said_at in self.db.execute("SELECT key, text, at FROM facts WHERE kind = 'said' AND at >= ? AND at <= ?",
                                                      (last.said_at, at)).fetchall():
                sentences = _sentences(text)
                kept = [s for s in sentences if not moves_it(s)]
                if len(kept) == len(sentences):
                    continue
                self.db.execute("DELETE FROM fact_history WHERE key = ?", (key,))
                if not kept:
                    self.db.execute("DELETE FROM threads WHERE key = ?", (key,))
                    self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
                    continue
                rest, said_on = one_line(" ".join(kept)), date.fromtimestamp(said_at)
                day, found = event_day(rest, said_on), thread_of(rest, said_on)
                self.db.execute("UPDATE facts SET text = ?, event_on = ?, vec = NULL WHERE key = ?",
                                (rest, day.isoformat() if day else None, key))
                if found is None:
                    self.db.execute("DELETE FROM threads WHERE key = ?", (key,))
                else:
                    self.db.execute("UPDATE threads SET text = ?, event_on = ? WHERE key = ?",
                                    (rest, found[0].isoformat() if found[0] else None, key))
        return True

    def _unlearn_change(self, key: str, text: str, since: float, until: float) -> None:
        """A new job or a move ("He works at Halden now (a new job).") the forgotten words made, as if never said: the
        fact goes, and what it replaced comes back from history (the old job, and "Priya is his boss." for "Priya is his
        old boss."), unless something newer replaced it since; then only its words in history go. What it replaced is
        the newest history row of its key: a second saying moves the fact's time but replaces nothing (round 14-2). A
        fact filed by an earlier version of the rule ("He lives in Leeds last week and the new (he moved there).") is
        the same fact when it was written between `since` and `until` and opens with these words' place (14-4).
        Caller holds the lock."""
        assert self.db is not None
        suffix = _CHANGED_LIFE[key]
        head = text[: -len(suffix)] + " "
        row = self.db.execute("SELECT at, text FROM facts WHERE key = ? AND (text = ? OR (substr(text, 1, ?) = ? AND "
                              "substr(text, -?) = ? AND at >= ? AND at <= ?))",
                              (key, text, len(head), head, len(suffix), suffix, since, until)).fetchone()
        if row is None:  # replaced since by something newer, or gone: only its own words go
            self.db.execute("DELETE FROM fact_history WHERE key = ? AND text = ?", (key, text))
            return
        self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
        self.db.execute("DELETE FROM fact_history WHERE key = ? AND text IN (?, ?)", (key, text, row[1]))
        before = self.db.execute("SELECT id, kind, text, at, replaced_at FROM fact_history WHERE key = ? "
                                 "ORDER BY id DESC LIMIT 1", (key,)).fetchone()
        if before is None:
            return
        self.db.execute("DELETE FROM fact_history WHERE id = ?", (before[0],))
        self.db.execute("INSERT INTO facts (key, kind, text, at, event_on, person, vec) VALUES (?, ?, ?, ?, NULL, NULL, NULL)",
                        (key, before[1], before[2], before[3]))
        if key == "work":  # the work people the new job relabelled ("old boss") are his again
            for hid, pkey, ptext in self.db.execute("SELECT id, key, text FROM fact_history WHERE kind = 'person' AND replaced_at = ?",
                                                    (before[4],)).fetchall():
                if self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ? AND text LIKE '% is his old %'",
                                   (ptext, pkey)).rowcount:
                    self.db.execute("DELETE FROM fact_history WHERE id = ?", (hid,))

    def due_thread(self, today: Optional[date] = None) -> Optional[Thread]:
        """The one thread to raise now, if any: a dated one first (the earliest day), then an undated one (the oldest)."""
        today = date.fromtimestamp(self.clock()) if today is None else today
        due = [t for t in self.threads() if thread_due(t, today)]
        due.sort(key=lambda t: (t.event_on is None, t.event_on or "", t.said_at))
        return due[0] if due else None

    def _low_lately(self, now: float) -> bool:
        """Did he say words of crisis in the last day? Then no thread is raised: not "how did the interview go?" after
        that (the Bridge's crisis card is not stored anywhere, D-31; his words are, here)."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT user_text FROM turns WHERE kind = 'talk' AND at >= ? ORDER BY id DESC LIMIT 200",
                                   (now - 86400,)).fetchall()
        return any(_DISTRESS.search(text) for (text,) in rows)

    def mark_asked(self, key: str, at: Optional[float] = None) -> None:
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE key = ? AND state = 'open'",
                            (self.clock() if at is None else at, key))

    def learn_inferred(self, sentences: Iterable[object], at: Optional[float] = None, said: Optional[str] = None) -> int:
        """What the mind drew from an exchange (the learn call, ollama.py `facts`): short sentences, or items
        {text, date?, person?, relation?, corrects?}. Kept as `learned` (the first to go when full); an item that
        corrects an older fact retires it, one with a date is an event, one with a person and relation adds them.
        `said`: his words in that exchange. The learn call reads her reply too, so a name, number or day in an item
        that his words do not have came from her, and is not kept: what she said is never a fact of his."""
        at = self.clock() if at is None else at
        count = 0
        for item in sentences:
            if isinstance(item, str):
                item = {"text": item}
            if not isinstance(item, dict):
                continue
            text = one_line(item.get("text") if isinstance(item.get("text"), str) else "")
            if len(text) < 8 or (len(words(text)) < 2 and not (said is not None and (_one_name(text) or _HIS_NEGATIVE.search(text) and _negated_said(text, said)))):
                continue
            if said is not None and (unsaid(text, said) or unframed_name(text, said) or dated_place(text) or unliked(text, said) or (isinstance(item.get("person"), str)
                                                                                         and unsaid(item["person"], said, initial=True))):
                continue
            day = None
            if not isinstance(item.get("date"), str) and (iso := re.search(r"\b(20\d\d-\d\d-\d\d)\b", text)):
                item = {**item, "date": iso.group(1)}  # the learn call writes a plan's day in its sentence
            if isinstance(item.get("date"), str):
                try:
                    day = date.fromisoformat(item["date"][:10]).isoformat()
                except ValueError:
                    day = None
            name, relation = item.get("person"), item.get("relation")
            if isinstance(name, str) and isinstance(relation, str) and re.fullmatch(_NAME_WORD + r"(?:\s[A-Z][a-z'\-]+)?", straight(name.strip())) \
                    and 0 < len(relation) <= 40 and name.split()[-1] not in _NOT_A_NAME \
                    and straight(name.strip()).lower() not in self.people():  # who someone is in his own words stays
                count += self.learn(f"person:{straight(name.strip()).lower()}", "person", _person_line(name.strip(), one_line(relation, 40).lower()),
                                    at=at, person=name.strip())
            key = _key_for(text, "learned")
            if item.get("corrects") is True:
                self._corrects(text, at, {key})  # only when the sentence itself says what changed
            count += self.learn(key, "learned", text, at=at, event_on=day)
        return count

    def facts(self) -> list[Fact]:
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, at, event_on, person FROM facts ORDER BY at ASC, id ASC").fetchall()
        return [Fact(*row) for row in rows]

    def fill_vectors(self, limit: int = 64) -> int:
        """Embeds facts that have no vector yet (in her idle time; `embed` must be set). Returns how many."""
        if self.embed is None:
            return 0
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT id, text FROM facts WHERE vec IS NULL AND kind != 'core' LIMIT ?", (limit,)).fetchall()
        if not rows:
            return 0
        vectors = self.embed([text for _id, text in rows])
        with self.lock:
            assert self.db is not None
            for (row_id, _text), vector in zip(rows, vectors):
                self.db.execute("UPDATE facts SET vec = ? WHERE id = ?", (_pack(vector), row_id))
        return len(rows)

    # --------------------------------------------------------------------------------------------- recall
    def _query(self, message: str, people: dict[str, str]) -> dict[str, float]:
        asked = stems(message)
        query = {s: 1.0 for s in asked}
        for s in asked:
            for other in SYNONYMS.get(s, ()):
                query.setdefault(other, 0.6)
        lowered = message.lower()
        for name, relation in people.items():
            rel = relation.split("'s ")[-1]
            rel_stems = {stem(w) for w in rel.split()}
            if rel_stems and (stem(rel.split()[-1]) in query or re.search(rf"\b{re.escape(rel)}\b", lowered)):
                for part in name.split():
                    query.setdefault(stem(part), 0.9)  # "my sister" points to Nora
        return query

    def recall(self, message: str, skip_recent: int = 12, max_facts: int = 12, max_moments: int = 2,
               budget_tokens: Optional[int] = None, note: bool = False, mark: bool = True) -> Recall:
        """What she should have in mind for `message`, within `budget_tokens`. `skip_recent`: the newest turns are
        already in her history. `note`: she speaks first (a note the Bridge injects): what he told her that is a thread
        comes up only through its follow-up line, at its time, as on a note that asks for one (the week run 47288326401's
        notes said "Halden's interview is tomorrow" and "you're running the 10k on Sunday" two days early). `mark`: False
        looks without marking the thread asked (an eval that records what she had in mind before her turn: the week
        set's own look took the line from her, follow-ups 0/4 in runs 47324361290 and 47332527831)."""
        budget = self.budget_tokens if budget_tokens is None else budget_tokens
        now = self.clock()
        today = date.fromtimestamp(now)
        moment = follow_up_moment(message)
        thread = self.due_thread(today) if moment and not self._low_lately(now) else None
        if moment == "peek":  # the Bridge asks whether one is due: nothing else, nothing marked
            return Recall((), (), follow_up_line(thread, today) if thread else "")
        facts = self.facts()
        people = {f.person.lower(): f for f in facts if f.kind == "person" and f.person}
        relations = self.people()
        core = [f for f in facts if f.kind == "core" or f.key in CORE_KEYS]
        rest = [f for f in facts if f not in core]
        if moment or note:  # a note or a greeting: a thread comes up only through its follow-up line, at its time and once
            threads = self.threads()
            held = {t.key for t in threads}
            topics = [_topic(t.text) for t in threads]
            # ...and his other words on the same thing ("Halden moved my interview" beside the interview's own)
            rest = [f for f in rest if f.key not in held and not any(len(_topic(f.text) & t) >= 2 for t in topics)]
        fact_stems = {f.key: stems(_unwrapped(f.text)) for f in rest}
        df: dict[str, int] = {}
        for found in fact_stems.values():
            for s in found:
                df[s] = df.get(s, 0) + 1
        total = max(1, len(rest))
        query = self._query(message, relations)
        scores: dict[str, float] = {}
        for f in rest:
            score = sum(math.log(1 + total / df[s]) * weight for s, weight in query.items() if s in fact_stems[f.key])
            if score > 0:
                scores[f.key] = score
        if self.embed is not None and query:
            self._add_meaning(message, rest, scores)
        # A fact fits when it shares a word that is rare in her memory (one he used about an eighth of his facts at
        # most), or half of what the message's words and their synonyms could match ("How was running club?" after 80 talks of it)
        reach = sum(math.log(1 + total / df[s]) * weight for s, weight in query.items() if s in df)
        threshold = min(math.log(1 + total / max(2.0, total / 8)), 0.5 * reach) if reach else math.log(1 + total / max(2.0, total / 8))
        due = [f for f in rest if f.event_on and -EVENT_DAYS_BEFORE <= (today - date.fromisoformat(f.event_on)).days <= EVENT_DAYS_AFTER]
        food = asks_about_food(message)
        if food:  # what he can't or won't eat, whatever words he asks with (mem-h5)
            due += [f for f in rest if f not in due and is_diet(f.text)]
        # Equal fit: his own words before what the learn call drew from them, then the newest
        fitting = sorted((f for f in rest if scores.get(f.key, 0) >= threshold),
                         key=lambda f: (-round(scores[f.key], 1), f.kind == "learned", -f.at))
        picked: list[Fact] = []
        used = 0
        lines: dict[str, str] = {}

        def line(f: Fact) -> str:
            # His words that call off what he had planned carry the day he said them: told on Wednesday, "I twisted my
            # ankle, I'm out of the 10k" is something she knows on Sunday, not news (her-day; week run 47384609642,
            # seed 1, d7-02: "You twisted your ankle? Seriously?"). Only these: a day on every line costs her budget.
            told = date.fromtimestamp(f.at) if f.at else today
            if f.key.startswith("life:") and not f.event_on and told < today and _CALLED_OFF.search(f.text):
                text = f"He told you {'yesterday' if (today - told).days == 1 else 'on ' + told.strftime('%a')}: \"{f.text}\""
            elif f.key.startswith("life:"):
                text = f"He said: \"{f.text}\""
            else:
                text = f.text
            return f"{text} [{when_label(date.fromisoformat(f.event_on), today)}]" if f.event_on else text

        # What the learn call drew from his words mostly repeats them: a learned fact that says little more than one of
        # his own (a rule fact or his words) that fits too is left out, so it doesn't take their place in the budget.
        # The day it writes out ("on 2026-11-14") is no news: his own fact for that day, sharing a word, covers it.
        # Its words count as his when he used them or an everyday synonym ("mother" for his "mum").
        own = [(stems(g.text) - _SAID_WORDS, g.event_on) for g in [*fitting, *due] if g.kind != "learned"]

        def repeats(f: Fact) -> bool:
            mine = {s for s in stems(f.text) - _LEARNED_WRAP if not any(c.isdigit() for c in s)}
            for g, on in own:
                shared = {s for s in mine if s in g or SYNONYMS.get(s, set()) & g}
                if mine and (len(shared) >= 0.7 * len(mine) or (f.event_on and f.event_on == on and shared)):
                    return True
            return False

        def take(f: Fact) -> bool:
            nonlocal used
            if f in picked or len(picked) >= max_facts + len(core) or (f.kind == "learned" and repeats(f)):
                return False
            # One line for one thing said: a diet sentence is kept by its rule and again in his whole message ("I'm
            # allergic to shellfish." in "I'm allergic to shellfish. Shrimp nearly killed me once."). A line inside
            # one she has already is left out; one that holds a line she has takes its place.
            mine = _bare(f.text)
            if any(mine in _bare(g.text) for g in picked):
                return False
            inside = [g for g in picked if g not in core and _bare(g.text) in mine]
            text = line(f)
            cost = tokens(text) + 1
            freed = sum(tokens(lines[g.key]) + 1 for g in inside)
            if used - freed + cost > budget and f not in core:
                return False
            for g in inside:
                picked.remove(g)
                del lines[g.key]
            picked.append(f)
            lines[f.key] = text
            used += cost - freed
            return True

        for f in core:
            take(f)
        for f in [*fitting[:1], *sorted(due, key=lambda f: f.event_on or ""), *fitting[1:]]:
            if take(f):
                for name, person in people.items():  # who someone in a picked fact is
                    if person is not f and person not in picked and re.search(rf"\b{re.escape(person.person or '')}\b", f.text):
                        take(person)
        moments: list[str] = []
        if query and used < budget:
            with self.lock:
                assert self.db is not None
                rows = self.db.execute("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id <= "
                                       "(SELECT MAX(id) FROM turns) - ? ORDER BY id DESC LIMIT 2000", (skip_recent,)).fetchall()
            shown = [f.text for f in picked]
            scored = []
            for index, (user, reply) in enumerate(rows):
                # by his words, and only what he stated: on his question her reply is all there is, and what she made
                # up then ("Halden. Your brother, Halden.") must not come back as something of his
                said = stems(_statements(user))
                if said:
                    scored.append((sum(w for s, w in query.items() if s in said), index, user, reply))
            ranked = sorted(scored, key=lambda r: (-r[0], r[1]))
            for score, _index, user, reply in ranked:
                if score < 2 or len(moments) >= max_moments:
                    break
                if any(text in user for text in shown):
                    continue  # what he said then is in her memory already
                moment = f"He said \"{one_line(user, 160)}\" and you said \"{one_line(reply, 160)}\""
                if used + tokens(moment) + 1 > budget:
                    break
                moments.append(moment)
                used += tokens(moment) + 1
        # Asked about food, what he can't eat comes first, then what he only dislikes (mem-h5)
        order = {f.key: i for i, f in enumerate(sorted(picked, key=lambda f: (
            f not in core, diet_rank(f.text) if food else 2, f.kind != "person", f.at)))}
        follow_up = ""
        if thread is not None:
            follow_up = follow_up_line(thread, today)
            if mark:
                self.mark_asked(thread.key, now)  # once: whatever she makes of it, it is not raised again
        return Recall(tuple(lines[f.key] for f in sorted(picked, key=lambda f: order[f.key])), tuple(moments), follow_up)

    def _add_meaning(self, message: str, rest: list[Fact], scores: dict[str, float]) -> None:
        """Adds how close each fact's meaning is to the message (cosine of the embeddings), when it is close."""
        with self.lock:
            assert self.db is not None
            rows = dict(self.db.execute("SELECT key, vec FROM facts WHERE vec IS NOT NULL").fetchall())
        if not rows:
            return
        try:
            asked = self.embed([message])[0]  # type: ignore[misc]
        except Exception:  # the embedding model is not there: words only
            return
        for f in rest:
            vec = _unpack(rows.get(f.key))
            if vec is not None:
                closeness = _cosine(asked, vec)
                if closeness > 0.45:
                    scores[f.key] = scores.get(f.key, 0.0) + 6.0 * (closeness - 0.45)

    # --------------------------------------------------------------------------------------------- counts, wipe
    def counts(self) -> dict[str, int]:
        with self.lock:
            assert self.db is not None
            return {"turns": self.db.execute("SELECT COUNT(*) FROM turns").fetchone()[0],
                    "facts": self.db.execute("SELECT COUNT(*) FROM facts").fetchone()[0]}

    def wipe(self) -> dict[str, int]:
        """Delete everything she remembers: the database file, its write-ahead log and shared-memory file are removed
        and an empty database is made. Returns what was deleted."""
        with self.lock:
            before = self.counts()
            self.close()
            try:
                for suffix in ("", "-wal", "-shm", "-journal"):
                    Path(str(self.path) + suffix).unlink(missing_ok=True)
            finally:
                self._open()  # also when a file could not be removed: she must still be able to answer afterwards
            return before
