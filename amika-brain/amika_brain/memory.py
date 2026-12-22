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
  fact on the same topic. A replaced fact is kept only as history (`fact_history`): in her prompt only when they ask
  how things were before (`_was`), and only while she holds the fact it was; forgetting that fact takes it.

Recall (`recall`) picks what goes into her context for one message, within a fixed budget of about `budget_tokens`
tokens (every token is read again at every Talk; on an Intel CPU 35 to 60 ms each): his core facts, then the facts
that fit the message by meaning (stemmed words, everyday synonyms, the people the words point to, and, when an
embedding model is set, the closeness of the meaning), ranked by relevance and then by how recent they are, with the
events of the days around today; older exchanges come last, when there is room.
"""
from __future__ import annotations

import array
import contextlib
import functools
import hashlib
import logging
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

log = logging.getLogger("amika_brain")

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
CREATE TABLE IF NOT EXISTS fact_history (   -- facts a correction replaced: in her prompt only on a 'before' question; forget and Delete All remove them
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    key TEXT NOT NULL,
    kind TEXT NOT NULL,
    text TEXT NOT NULL,
    at REAL NOT NULL,
    replaced_at REAL NOT NULL
);
CREATE INDEX IF NOT EXISTS fact_history_key ON fact_history (key);  -- the re-key and forget read it by key (round 17)
CREATE TABLE IF NOT EXISTS meta (name TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS promise_marks (  -- what became of a promise of hers (`promises`): ids only, never words
    turn_id TEXT NOT NULL,                  -- the turn whose reply made it
    n INTEGER NOT NULL,                     -- which promise of that reply, from 0
    state TEXT NOT NULL,                    -- raised (she brought it up, once) | done (it is done, or they let it go)
    at REAL NOT NULL,
    PRIMARY KEY (turn_id, n)
);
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
CREATE TABLE IF NOT EXISTS flagged_turns (turn_id TEXT PRIMARY KEY);  -- the turns the crisis screen flagged: ids only
CREATE TABLE IF NOT EXISTS care_turns (turn_id TEXT PRIMARY KEY);     -- the turns around one (care-after): ids only
CREATE TABLE IF NOT EXISTS care_flags (turn_id TEXT PRIMARY KEY, at REAL NOT NULL);  -- when each flag was: the episode's
                                        -- start, also of a flagged turn that was never kept (she was cut off, her mind failed)
"""
# Care-after (docs/briefs/care-after.md; MemoryStoreCare.swift holds the same). What they said in CARE_BEFORE_S before a
# flagged turn, and from it until `care_until`, is never kept as an ordinary fact, moment or thread. The episode lasts to
# the first CHECK_IN (her morning slot, SpeaksFirst.swift) at least CHECK_IN_AFTER_S after the newest flagged turn.
CARE_BEFORE_S = 3600.0
TAKE_BACK_KEPT_S = 4200.0  # the take-back record's rows: that hour, and ten minutes for a verdict that comes late
CHECK_IN_AFTER_S = 8 * 3600.0
CHECK_IN = (7, 10)
CHECK_IN_TEXT = "Thinking of you. I'm here whenever you want to talk."  # SpeaksFirst.swift SpeaksFirstCheckIn.text
CARE_ASK = "How are you doing today? You've been on my mind."  # her own words for it when none was sent (crisis_care.ASK)
CARE_UNANSWERED_S = 24 * 3600.0  # an episode they never answered ends this long after that slot
# What each learning write changed, with the state before, so a flag that comes later takes it back exactly (MemoryStore.
# swift takeBackSchema). In this connection's memory only (TEMP, temp_store MEMORY): nothing of it reaches the file. The
# rows of the last TAKE_BACK_KEPT_S are kept. After a restart the record is empty: `_take_back` then goes by `turn_id`.
_TB = {"facts": ("id", "key", "kind", "text", "at", "event_on", "person", "vec", "turn_id", "valid_from", "sure", "seen",
                 "used", "used_at", "checked_at"),
       "threads": ("id", "key", "text", "said_at", "event_on", "state", "asked_at", "settled_at")}


def _take_back_log() -> str:
    out = ["PRAGMA temp_store = MEMORY;",
           "CREATE TEMP TABLE IF NOT EXISTS recording (wid INTEGER NOT NULL, turn_id TEXT NOT NULL, at REAL NOT NULL);",
           "CREATE TEMP TABLE IF NOT EXISTS taken_history (wid INTEGER NOT NULL, id INTEGER NOT NULL);"]
    for table, columns in _TB.items():
        names = ", ".join(f"old_{c}" for c in columns)
        out.append(f"CREATE TEMP TABLE IF NOT EXISTS taken_{table} (wid INTEGER NOT NULL, turn_id TEXT NOT NULL, at REAL NOT NULL, "
                   f"key TEXT NOT NULL, existed INTEGER NOT NULL, {names}, UNIQUE (wid, key));")
        for event, row, existed in (("INSERT", "new", 0), ("UPDATE", "old", 1), ("DELETE", "old", 1)):
            values = ", ".join(f"old.{c}" if existed else "NULL" for c in columns)
            out.append(f"CREATE TEMP TRIGGER IF NOT EXISTS taken_{table}_{event.lower()} AFTER {event} ON main.{table} BEGIN "
                       f"INSERT INTO taken_{table} SELECT r.wid, r.turn_id, r.at, {row}.key, {existed}, {values} FROM recording r "
                       f"WHERE NOT EXISTS (SELECT 1 FROM taken_{table} t WHERE t.wid = r.wid AND t.key = {row}.key); END;")
    out.append("CREATE TEMP TRIGGER IF NOT EXISTS taken_history_insert AFTER INSERT ON main.fact_history BEGIN "
               "INSERT INTO taken_history SELECT r.wid, new.id FROM recording r; END;")
    return "\n".join(out)


TAKE_BACK_LOG = _take_back_log()
COLUMNS = {"event_on": "TEXT", "person": "TEXT", "vec": "BLOB"}  # added to facts by `_open` (older files lack them)
# Facts that know their time (docs/briefs/memory-time.md), also added by `_open`, in this order (MemoryStore.swift
# `addedColumns` holds the same): the turn their words came from, when these words became true (`valid_from`; `at` is
# when they last said them), how sure she is (SURE), how often they have said them, and how often she used them in a reply.
TIME_COLUMNS = {"turn_id": "TEXT", "valid_from": "REAL", "sure": "TEXT NOT NULL DEFAULT 'confirmed'",
                "seen": "INTEGER NOT NULL DEFAULT 1", "used": "INTEGER NOT NULL DEFAULT 0", "used_at": "REAL",
                "checked_at": "REAL"}
# A closed window: a fact a correction, a contradiction or the nightly pass closed keeps when it became true, the turn
# it came from and why it closed (CLOSED). `replaced_at` is its valid_until.
HISTORY_COLUMNS = {"valid_from": "REAL", "turn_id": "TEXT", "why": "TEXT"}
# How sure she is of a fact: what her mind drew from their words is suspected until it is drawn again from a later
# exchange; their own words are confirmed; said again a day or more after they became true, established.
SURE = ("suspected", "confirmed", "established")
ESTABLISHED_AFTER = 86400.0
FORGET_ASK_S = 300  # her "which one?" can be answered this long
CLOSED = ("changed", "retired", "merged", "settled")
# The one write of a fact (memory.py and MemoryStore.swift run the same statement). Its parameters: key, kind, text,
# at, event_on, person, turn_id, valid_from (at), sure (suspected for what her mind drew, else confirmed), and
# ESTABLISHED_AFTER. Said again in the same words, a fact keeps its window, its turn, its uses and its check, counts
# one more saying and climbs: suspected to confirmed (drawn again later by her mind, or said by them), confirmed to
# established (their words again a day or more after they became true). New words start a new window.
FACT_UPSERT = (
    "INSERT INTO facts (key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at) "
    "VALUES (?1, ?2, ?3, ?4, ?5, ?6, NULL, ?7, ?8, ?9, 1, 0, NULL, NULL) "
    "ON CONFLICT(key) DO UPDATE SET kind = excluded.kind, text = excluded.text, at = excluded.at, "
    "event_on = excluded.event_on, person = excluded.person, "
    "vec = CASE WHEN facts.text = excluded.text THEN facts.vec ELSE NULL END, "
    "turn_id = CASE WHEN facts.text = excluded.text THEN COALESCE(facts.turn_id, excluded.turn_id) ELSE excluded.turn_id END, "
    "valid_from = CASE WHEN facts.text = excluded.text THEN COALESCE(facts.valid_from, facts.at) ELSE excluded.valid_from END, "
    "sure = CASE WHEN facts.text != excluded.text THEN excluded.sure "
    "WHEN excluded.kind = 'learned' THEN CASE WHEN facts.sure = 'suspected' AND excluded.at > facts.at THEN 'confirmed' ELSE facts.sure END "
    "WHEN facts.sure = 'suspected' THEN 'confirmed' "
    "WHEN excluded.at - COALESCE(facts.valid_from, facts.at) >= ?10 THEN 'established' ELSE facts.sure END, "
    "seen = CASE WHEN facts.text = excluded.text THEN facts.seen + 1 ELSE 1 END, "
    "used = CASE WHEN facts.text = excluded.text THEN facts.used ELSE 0 END, "
    "used_at = CASE WHEN facts.text = excluded.text THEN facts.used_at ELSE NULL END, "
    "checked_at = CASE WHEN facts.text = excluded.text THEN facts.checked_at ELSE NULL END")
MAX_FACT_CHARS = 240

# The apostrophe marks keyboards and speech-to-text write in place of ' (the iPhone's Smart Punctuation types the curly
# one): every rule reads his words with them straightened, so "I can’t eat gluten" is read as "I can't eat gluten".
# What she keeps and shows stays as he wrote it: a rule's match gives his own characters back (each mark is one
# character, so the offsets are the same). Lead, round 15; tests/test_memory_life.py lints that no rule reads around it.
_MARKS = str.maketrans({c: "'" for c in "’‘´`ʼʹʻ′‛＇"})
APOSTROPHES = "".join(map(chr, _MARKS))  # the same marks as text, for crisis_care.py and the copies made from it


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
    check: str = ""           # one fact she is unsure of, to check lightly instead of stating it (`CHECK_LINE`), or ""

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
        if self.check:
            lines.append(self.check)
        return "\n".join(lines)


@dataclass(frozen=True)
class Window:
    """A closed window of a fact: words that were true from `valid_from` until `valid_until`, and why they closed."""
    text: str
    valid_from: float
    valid_until: float
    why: str


@dataclass(frozen=True)
class FactWhy:
    """Why she remembers a fact (the memory screen's "Why do you remember this?"): the turn their words came from (`turn`:
    their words in it, while the turn is still kept), when they became true and when they last said them, how often they
    said them and she used them, how sure she is, and the windows the same fact had before."""
    key: str
    kind: str
    text: str
    said_at: float
    valid_from: float
    turn_id: Optional[str]
    turn: Optional[str]
    seen: int
    used: int
    used_at: Optional[float]
    sure: str
    event_on: Optional[str]
    before: tuple[Window, ...] = ()


@dataclass(frozen=True)
class Nightly:
    """What the nightly pass did (`nightly`)."""
    expired: int              # follow-ups older than FOLLOW_UP_DAYS closed
    settled: int              # what her mind drew of where they lived or worked before they changed it, closed
    merged: int               # duplicates folded into the fact they repeat
    marks: int                # promise marks whose turn is gone, dropped


@dataclass(frozen=True)
class Promise:
    """Something she said she would do (`promises`), read from her recorded reply: it lasts as long as that turn is
    kept and PROMISE_DAYS at most, so forget, Delete All and a barge-in remove it with the turn; after words of crisis
    she raises none (`due_promise`)."""
    turn_id: str
    n: int                    # which promise of that reply, from 0
    text: str                 # her sentence
    said_at: float
    state: str                # open | raised | done
    at: Optional[float]       # when it was raised or done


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
                     r"from now on|sold|broke up|split up|cancell?ed|postponed|not .{0,20} any ?more)\b", re.I)
# He is out of something he planned ("I'm out of the 10k", "the dinner's off", "I can't make it on Saturday"): the
# event is over before it happened (week run 47288326401: "Am I running today?" got "You are. The Riverside 10k.").
_CANCEL = _Rule(r"\b(?:(?:i\s?'?m|i am|we'?re|we are)\s+(?:out of|not (?:going|doing|running|racing|coming|playing))|"
                     r"pull(?:ed|ing)? out of|drop(?:ped|ping)? out of|call(?:ed|ing)? off|cancell?(?:ed|ing)|"
                     r"(?:is|was|'s) off\b|isn'?t happening|not happening|"
                     r"can'?t (?:make it|go|do it|run|race|come|play)|won'?t be (?:going|doing|running|racing|coming|able))\b", re.I)
_CANCEL_WORDS = frozenset(stem(w) for w in "out pulled pull dropped drop called call off cancelled canceled cancel can't "
                          "cannot won't make able going doing coming happening isn't not".split())
_CHANGE_WORDS = frozenset(stem(w) for w in "moved move change changed switch switched quit resigned longer anymore instead "
                          "actually used sold broke split cancelled canceled postponed now".split())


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
# She checks a fact she is unsure of rather than stating it: what her mind drew and they never said again (suspected), or
# where they live or work when they last said it STALE_DAYS ago. Once in CHECK_AGAIN_DAYS a fact; never after words of crisis.
STALE_DAYS = 180
CHECK_AGAIN_DAYS = 30
CHECK_LINE = ("You are not sure this is still true, so if it comes up, check it lightly in your own words instead of "
              "stating it (like \"you're still ..., right?\"): {line}")
# A question about how things were before ("where did I live before?", "what was my old job?") reads the closed windows.
_BEFORE = _Rule(r"\b(?:before|used\s+to|previous(?:ly)?|formerly|former|(?:my|the)\s+old)\b", re.I)
_ASKING = _Rule(r"\?\s*$|^\W*(?:where|what|who|which|when|how|did|was|were|do|does|is|are)\b", re.I)
WAS_LINE = "No longer true (until {day}): {text}"
MAX_WAS = 2
_BEFORE_STEMS = stems("before used previous previously formerly former old")  # the asking words score nothing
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
                     rf"forget (?:i said that|what i (?:said|told you)(?! about (?!(?:it|that|this)\b)))|never mind (?:that|about (?:that|it)){_END}|"
                     rf"don'?t (?:ask(?: me)?|bring (?:it|that) up)(?: about (?:it|that))?(?: again)?{_END}|drop it{_END})", re.I)
# "Forget that" said to her as the whole message (ForgetSpoken.swift reads the same): an opener, the ask, a closer.
_FORGET_ALL = _Rule(
    r"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*"
    r"(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)"
    r"(?:forget (?:that|it|this|about (?:that|it|this)|what i (?:just )?(?:said|told you)|i said that|i (?:just )?said that)"
    r"|don't remember (?:that|it|this)|scratch that from your memory|delete that from your memory)"
    r"(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely))*")
# "I told him to forget about it", "I just want to forget it": talk about forgetting, not an ask to her
_FORGET_TALK = _Rule(r"\b(?:(?<!you )to|should|can't|cannot|could|won't|i'll|we'll|i'd|and) (?:(?:just|please|try to) )*"
                     r"(?:forget|drop)\b|\b(?:let|make|made|makes) (?:me|us|him|her|them) forget\b", re.I)
_ASK_YES = _Rule(r"(?:(?:yes|yeah|yep|yup|yea|sure|ok|okay|right|correct|exactly|please|do|it|that|one|the|i|did|go|ahead|thanks|"
                 r"mean|forget|amika)(?:\s|$))+")
_ASK_NO = _Rule(r"(?:no|nope|nah|neither|none|never ?mind|leave|keep|don't)\b.*")
_ASK_BOTH = _Rule(r"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:both|both of them|all of it|all of them)(?:\s(?:please|thanks))*")
_ASK_PLACE = (_Rule(r"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:the )?(?:first|former)(?: one)?(?:\s(?:please|thanks))*"),
              _Rule(r"(?:(?:yes|yeah|ok|okay|forget|please)\s)*(?:the )?(?:second|last|latter|other)(?: one)?(?:\s(?:please|thanks))*"))
_ACK = _Rule(r"(?:(?:hi|hey|hello|thanks|thank|you|ok|okay|yes|yeah|yep|no|nope|cool|nice|great|good|fine|sure|lol|haha|ha|hm|hmm|"
             r"mm|oh|ah|wow|night|morning|evening|afternoon|bye|goodbye|amika|right|so|much|got|it|alright)(?:\s|$))+")
# What she does not say back when it is forgotten: health, sex, money, the law, loss, faith, and anything low or worse.
_PRIVATE = _Rule(
    r"\b(?:doctor\w*|gp|hospital\w*|clinic\w*|diagnos\w*|cancer\w*|tumou?r\w*|hiv|aids|sti|std|herpes|pregnan\w*|miscarr\w*|"
    r"abort\w*|ivf|fertility|depress\w*|anxi\w*|bipolar|adhd|autis\w*|therap\w*|counsell?\w*|psych\w*|medic\w*|pills?|"
    r"tablets?|prescri\w*|dos(?:e|es|age)|insulin|surg\w*|operation|ill|illness\w*|sick\w*|disease\w*|disorder\w*|condition|"
    r"blood|biops\w*|scans?|symptom\w*|infect\w*|rash\w*|lump\w*|pain\w*|hurt\w*|injur\w*|periods?|weight|overweight|sex\w*|"
    r"gay|lesbian|bisexual|trans\w*|queer|virgin\w*|porn\w*|affair\w*|cheat\w*|divorc\w*|separat\w*|abus\w*|assault\w*|rap(?:e|ed|ist)|"
    r"violen\w*|hit|drunk|drinking|alcohol\w*|drugs?|cocaine|weed|addict\w*|rehab|gambl\w*|debts?|owe[sd]?|bankrupt\w*|"
    r"loans?|salar\w*|wages?|sacked|fired|redundan\w*|arrest\w*|police|court|prison|jail|crim\w*|lawyer\w*|solicitor\w*|"
    r"immigra\w*|asylum|visa|religi\w*|church|mosque|synagogue|temple|funeral\w*|died|dead|death|die|dying|kill\w*|"
    r"suicid\w*|secret\w*|asham\w*|embarrass\w*|passed away|laid off|bab(?:y|ies)|ex|lie[ds]?|lying|cr(?:y|ied|ying)|mortgage|vot(?:e|ed|ing))\b", re.I)
_THING = _Rule(r"\b(my|our|your|his|her|their|the|a|an)\s+((?:[a-z][a-z'-]*\s*){1,4})", re.I)
_THING_END = frozenset(
    "is are was were be been am will would has have had having got gets get goes go going went can can't could should may might must do does "
    "did don't doesn't didn't isn't aren't wasn't won't at on in to for from of and or but with by about as if so because that "
    "this these those which who when where while until till after before than then now not just really always never again "
    "today tomorrow tonight yesterday next last every each all i i'm i've i'll he she it we they you my our your his her "
    "their the a an into over under up down out off near behind inside starts start started ends opens closes needs wants "
    "keeps comes came runs sits lives expires ran broke fell died leaks smells looks feels seems moved moves changed called named monday tuesday wednesday thursday friday saturday "
    "sunday january february march april may june july august september october november december".split())
_THING_NOT = frozenset("bit lot few couple way time thing things day week month year morning evening afternoon night moment "
                       "while minute hour weekend idea fact".split())
_GREETING = _Rule(r"^\W*(?:hi|hey|hello|hiya|heya|hey there|yo|howdy|morning|evening|afternoon|good (?:morning|afternoon|evening|day))"
                       r"\b[\s,!.~-]*(?:amika\b)?[\s,!.~-]*", re.I)
_HOW_ARE_YOU = _Rule(r"^(?:how(?:'s| is| are| was|'re)? (?:you|ya|u|it going|things|your day|life|everything|you doing)|"
                          r"what'?s up|whats up|you (?:there|around|okay|ok|up)|how have you been|how'?ve you been)\b", re.I)
_WHEN_WORDS = frozenset(stem(w) for w in _WEEKDAYS + _MONTHS + ("next", "week", "tomorrow", "tonight", "today", "weekend",
                                                                 "morning", "afternoon", "evening", "coming", "soon"))


def _topic(text: str) -> frozenset[str]:
    """What a thread is about: its words that carry meaning, without the days and the small talk."""
    return stems(text) - _WHEN_WORDS - _SMALL_TALK - _SAID_WORDS


@dataclass(frozen=True)
class ForgetTopic:
    """What a Forget named: the stems of the thing, and whether they asked for all of it ("everything I said about …").
    ForgetTopic.swift is the same rule."""
    want: frozenset[str]
    all: bool

    def says(self, sentence: str) -> bool:
        return bool(self.want) and self.want <= stems(sentence)

    def told(self, text: str) -> bool:
        """Whether one of the sentences of `text` says it."""
        return any(self.says(s) for s in _sentences(text))

    @property
    def reaches_all(self) -> bool:
        """One plain word ("my mum") reaches only what they said of it last, unless they asked for everything; two or
        more ("wanting to bake bread") name the thing wherever it was said."""
        return self.all or len(self.want) >= 2


_TOPIC_LEAD = (r"^(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*"
               r"(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)forget ")
_TOPIC_RULES = (
    _Rule(_TOPIC_LEAD + r"(?:(everything|anything|all|all of it)|what|the things?|the part|that|ever|(?=i ))(?: that)? ?(?:i|i've|i have)(?: just| ever)? "
          r"(?:said|told you|mentioned|say)(?: to you)?(?: anything| something)? about (.{2,90})$", re.I),
    _Rule(_TOPIC_LEAD + r"(?:(\b\B)|(?:the part )?(?:where |that )?)(?:i|i've)(?: just)? (?:said|told you|mentioned)(?: that)? "
          r"(i .{4,90}|my .{4,90}|we .{4,90})$", re.I))
_TOPIC_WORDS = _Rule(r"[^\w' -]+|_")
_TOPIC_CLOSER = _Rule(r"(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely|now))+$")
_TOPIC_POINTERS = frozenset({"it", "that", "this", "them", "those", "these", "all that", "all of it", "all this"})
_TOPIC_FRAMES = stems("want wanting wanted need needing like liking love loving think thinking plan planning hope hoping try "
                      "trying get getting have having had go going be being thing things stuff")


def forget_topic_of(sentence: str) -> Optional[ForgetTopic]:
    """The thing a whole-sentence Forget names ("Forget what I said about wanting to bake bread."), or None."""
    folded = " ".join(_TOPIC_WORDS.sub(" ", straight(sentence).lower()).split())
    folded = _TOPIC_CLOSER.sub("", folded)
    for rule in _TOPIC_RULES:
        m = rule.search(folded)
        if m is None:
            continue
        if m.group(2) in _TOPIC_POINTERS:
            return None
        named = _topic(m.group(2))
        return ForgetTopic((named - _TOPIC_FRAMES) or named, m.group(1) is not None)
    return None


def forget_topics(text: str) -> Optional[tuple[list[ForgetTopic], str]]:
    """The Forgets of a message that name a thing, and the rest of it; None when none does."""
    found: list[ForgetTopic] = []
    rest: list[str] = []
    for sentence in _sentences(text):
        topic = forget_topic_of(sentence)
        if topic is None:
            rest.append(sentence)
        else:
            found.append(topic)
    return (found, " ".join(rest)) if found else None


FORGET_PLAIN = "Forget that."  # what is kept of a message that only names a thing to forget: never the name
FORGET_NAMED = "that"  # the name in her line for it: they named it themselves, and she does not say it back
FORGET_MISSING = "I couldn't find that in what you've told me, so nothing is forgotten. You can check in Memory on your iPhone."


def forget_names_only(text: str) -> bool:
    """Whether the whole message is a Forget that names a thing."""
    named = forget_topics(text)
    return named is not None and not named[1]


def forget_kept(text: str) -> str:
    """What may be kept of a message: itself, but for one that names a thing to forget, the rest of it."""
    named = forget_topics(text)
    return text if named is None else named[1] or FORGET_PLAIN


def _plain(text: str) -> str:
    """Their words for a closed grammar: lower case, one apostrophe, letters only."""
    return " ".join(re.sub(r"[^a-z' ]+", " ", straight(text).lower()).split())


def asks_forget(text: str) -> bool:
    """The whole message asks her to forget ("Okay, forget that please.")."""
    return _FORGET_ALL.fullmatch(_plain(text)) is not None


def _tells(text: str) -> bool:
    """Whether a message told her something (not only a question, a greeting or thanks)."""
    said = " ".join(s for s in _sentences(text) if not s.endswith("?"))
    return bool(said) and _ACK.fullmatch(_plain(said)) is None and (bool(facts_from(text)) or len(words(said)) > 1)


def _name_of_all(text: str) -> str:
    """The name to say when the whole message goes: none when it told her two things (one name would be half of it)."""
    names = {n for n in (forget_name(s) for s in _telling(text)) if n}
    return forget_name(text) if len(names) < 2 else ""


def forget_name(text: str) -> str:
    """A few words for what they told her, to say when it is forgotten: the thing it names ("the padlock number",
    "your mum"), never its value. "" when it names nothing plainly, or is private (`_PRIVATE`, words of crisis, a low
    mood): she does not say that back."""
    text = one_line(text, 1200)
    if _PRIVATE.search(text) or _DISTRESS.search(text) or _LOW.search(text):
        return ""
    for sentence in _sentences(text):
        if sentence.endswith("?"):
            continue
        for m in _THING.finditer(sentence):
            said: list[str] = []
            for word in straight(m.group(2)).lower().split():
                bare = word[:-2] if word.endswith("'s") else word
                if bare in _THING_END or bare.endswith("ly"):
                    break
                said.append(bare)
                if bare != word:
                    break
            if not said or said[-1] in _THING_NOT or len(said[-1]) < 2:
                continue
            owner = {"my": "your", "our": "your", "a": "the", "an": "the"}.get(m.group(1).lower(), m.group(1).lower())
            return f"{owner} {' '.join(said[:3])}"
    return ""


@dataclass(frozen=True)
class ForgetSaid:
    """What came of "forget that" (`MemoryStore.forget_spoken`): gone | ask | none | kept | failed | missing (nothing
    matched the thing they named), and her line."""
    state: str
    name: str = ""            # what went, or what she asks about, in a few words ("": not said back)
    other: str = ""           # ask: the other thing it could be
    choice: bool = False      # ask: there are two
    left: int = 0             # gone: how many other things they said still hold a sentence of it
    turns: tuple[str, ...] = ()  # the turns that went
    cut: tuple[str, ...] = ()  # the turns that stay without her reply, which held it
    texts: tuple[str, ...] = ()  # their words that went (copies elsewhere are found by them)

    @property
    def line(self) -> str:
        return forget_line(self.state, self.name, self.other, self.choice, self.left)


def forget_line(state: str, name: str = "", other: str = "", choice: bool = False, left: int = 0) -> str:
    """Her closed line (ForgetSpoken.swift `line` says the same). "forgotten" only for `gone`: read back and not there."""
    if state == "gone":
        line = f"Okay, I've forgotten what you said about {name}." if name else "Okay, I've forgotten what you just told me."
        if left:
            things = "1 other thing you said" if left == 1 else f"{left} other things you said"
            line += f" {things} may still mention it. You can check in Memory on your iPhone."
        return line
    if state == "ask" and choice:
        one = f"what you said about {name}" if name else "the last thing you told me"
        two = f"what you said about {other}" if other else "the thing I asked you about"
        return f"Which one should I forget, {one}, or {two}?"
    if state == "ask":
        return (f"Do you mean what you said about {name}?" if name else "Do you mean the last thing you told me?") \
            + " Say yes and I'll forget it."
    if state == "kept":
        return "Okay, I'm keeping it."
    if state == "missing":
        return FORGET_MISSING
    if state == "failed":
        return "I couldn't forget that just now, so I still have it. Please try again."
    return "I'm not keeping anything you just told me, so there's nothing to forget."


def _same_words(text: str) -> str:
    """Words and numbers only, lower case: two copies of the same words are the same."""
    return " ".join(re.findall(r"[^\W_]+", straight(text).lower()))


def _telling(text: str) -> list[str]:
    """The sentences of `text` that say a thing of their own: no question, no small talk."""
    return [s for s in _sentences(text) if not s.endswith("?") and len(stems(s) - _SMALL_TALK) >= 2]


def _forget_answer(text: str, asked: list[str]) -> Optional[list[int]]:
    """Which of `asked` their message picks ([]: none of them), or None when it is no answer to "which one?"."""
    said = _plain(text)
    if len(said.split()) > 10 or text.strip().endswith("?"):
        return None
    if _ASK_NO.fullmatch(said):
        return []
    if len(asked) == 1:
        if asks_forget(text) or _ASK_YES.fullmatch(said):
            return [0]
    else:
        if _ASK_BOTH.fullmatch(said):
            return list(range(len(asked)))
        for n, place in enumerate(_ASK_PLACE):
            if place.fullmatch(said):
                return [n]
    mine = _topic(text) - {"forget"}
    hits = [n for n, t in enumerate(asked) if mine and mine <= _topic(t)]
    return hits if len(hits) == 1 else None


@dataclass(frozen=True)
class _Told:
    """One thing "that" can mean: a message of theirs, or a thread she asked about."""
    at: float
    text: str
    turn_id: str = ""
    thread: str = ""   # the thread's key, when she asked about it

    @property
    def mark(self) -> str:
        return f"thread:{self.thread}" if self.thread else f"turn:{self.turn_id}" if self.turn_id else f"at:{self.text}"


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
        if len(stems(chunk) - _WHEN_WORDS - _SMALL_TALK) < 2:
            return None  # "Tomorrow then." names a day and nothing in it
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


# What she said she would do ("I'll ask you how it went", "I'll check in tomorrow", "let me find out"), in her reply as
# they heard it: deed care has already taken out a deed her hands did not do. Not a question, not "remind you of".
_PROMISE = _Rule(r"\b(?:i'?ll|i\s+will|i'?m\s+going\s+to|i'?m\s+gonna|let\s+me)\s+"
                 r"(?:(?:just|also|definitely|totally|be\s+sure\s+to|make\s+sure\s+to)\s+)?"
                 r"(?:remind\s+you\b(?!\s+(?:of|that)\b)|check\s+(?:in|back)\b|ask\s+(?:you\s+)?(?:about|how|what|whether|if)\b|"
                 r"follow\s+up\b|keep\s+an\s+eye\b|look\s+(?:it|that|this)\s+up\b|look\s+into\b|find\s+out\b|"
                 r"let\s+you\s+know\b|get\s+back\s+to\s+you\b|hold\s+you\s+to\b)", re.I)
MAX_PROMISES = 2          # in one reply
PROMISE_DAYS = 30         # a promise older than this is no longer on her list
PROMISE_AFTER = 43200.0   # she raises an open promise from half a day after she made it
PROMISE_STATES = ("raised", "done")


# The nightly pass (`nightly`): a follow-up not settled in FOLLOW_UP_DAYS is closed; what her mind drew about where they
# live or work, naming what a later word of theirs changed, is closed as settled; two facts of the same words are one.
FOLLOW_UP_DAYS = 30
_TOPIC_STEMS = {"home": stems("live lives living home house flat apartment"),
                "work": stems("work works working job employed employer office")}
_SURE_RANK = {"suspected": 0, "confirmed": 1, "established": 2}


def promises_in(reply_text: str) -> list[str]:
    """The promises in one reply of hers, her sentences, at most MAX_PROMISES."""
    found = [s for s in _sentences(reply_text) if not s.endswith("?") and _PROMISE.search(s)]
    return [one_line(s, 200) for s in found[:MAX_PROMISES]]


def promise_line(promise: Promise) -> str:
    """The line that asks her to bring up an unfinished promise, once."""
    return (f"Earlier you told him: \"{promise.text}\" You have not done it yet. If it fits, bring it up lightly, once, "
            f"in your own words. Add nothing he did not tell you.")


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
_DENIED = _Rule(r"\b(?:just|only)\s+(?:kidding|joking)\b|\bi'?m\s+(?:kidding|joking)\b|\byeah,?\s+right\b", re.I)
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
    if _DENIED.search(said):
        return True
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
        self._recording_on = False
        have = {row[1] for row in self.db.execute("PRAGMA table_info(facts)")}
        for column, kind in [*COLUMNS.items(), *TIME_COLUMNS.items()]:
            if column not in have:
                self.db.execute(f"ALTER TABLE facts ADD COLUMN {column} {kind}")  # nosec B608: names from COLUMNS
        if "sure" not in have:  # a file from before facts knew their time: each fact's window opens when last said
            self.db.execute("UPDATE facts SET valid_from = at, sure = CASE kind WHEN 'learned' THEN 'suspected' "
                            "ELSE 'confirmed' END")
        have = {row[1] for row in self.db.execute("PRAGMA table_info(fact_history)")}
        for column, kind in HISTORY_COLUMNS.items():
            if column not in have:
                self.db.execute(f"ALTER TABLE fact_history ADD COLUMN {column} {kind}")  # nosec B608: names above
        try:
            self.path.chmod(0o600)
        except OSError:
            pass
        self._rekey_marks()
        self._backfill()
        self.db.executescript(TAKE_BACK_LOG)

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
            mine = db.execute("SELECT id, kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", (old,)).fetchone()
            there = db.execute("SELECT id, kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", (new,)).fetchone()
            if mine and there:
                newer, older = (mine, there) if mine[3] > there[3] else (there, mine)
                if straight(older[2]) != straight(newer[2]):  # the same words in another mark are not history
                    db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                               "VALUES (?, ?, ?, ?, ?, ?, ?, 'changed')", (new, older[1], older[2], older[3], newer[3], older[4], older[5]))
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
              person: Optional[str] = None, turn_id: Optional[str] = None) -> bool:
        """Keep a fact; one with the same key replaces the older one (which is kept as history only, when its words
        differ: its window closes, `replaced_at`). False when there was nothing to keep. `turn_id`: the recorded turn
        their words came from. The same words said again keep their window, their turn and their use, and climb SURE."""
        text = one_line(text)
        if not text or not key:
            return False
        at = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            old = self.db.execute("SELECT kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", (key[:120],)).fetchone()
            if old and old[1] != text:
                self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                                "VALUES (?, ?, ?, ?, ?, ?, ?, 'changed')", (key[:120], old[0], old[1], old[2], at, old[3], old[4]))
            self.db.execute(FACT_UPSERT, (key[:120], kind, text, at, event_on, person, None if turn_id is None else turn_id[:80],
                                          at, "suspected" if kind == "learned" else "confirmed", ESTABLISHED_AFTER))
            if key == "work" and old and old[1] != text:  # a new job: the work people he named before are from the old one
                for pkey, ptext, pat, name in self.db.execute(
                        "SELECT key, text, at, person FROM facts WHERE kind = 'person' AND person IS NOT NULL AND at < ?", (at,)).fetchall():
                    m = re.fullmatch(rf"{re.escape(name)} is his ({_WORK_PEOPLE})\.", ptext)
                    if m:
                        self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                                        "SELECT key, 'person', ?, ?, ?, valid_from, turn_id, 'changed' FROM facts WHERE key = ?",
                                        (ptext, pat, at, pkey))
                        self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", (_person_line(name, "old " + m.group(1)), pkey))
            # Over the cap: the oldest facts the mind inferred go first, then the oldest things he said. Core facts,
            # people and events still to come stay.
            # Their lists (kind 'list', the iPhone's errands) are neither counted nor trimmed: a list is theirs to clear.
            extra = self.db.execute("SELECT COUNT(*) FROM facts WHERE kind != 'list'").fetchone()[0] - self.max_facts
            if extra > 0:
                today = date.fromtimestamp(at).isoformat()
                self.db.execute("DELETE FROM facts WHERE id IN (SELECT id FROM facts WHERE kind NOT IN ('core', 'person', 'list') "
                                "AND NOT (event_on IS NOT NULL AND event_on >= ?) "
                                "ORDER BY (kind = 'learned') DESC, at ASC LIMIT ?)", (today, extra))
        return True

    def retire(self, key: str, at: Optional[float] = None, why: str = "retired") -> bool:
        """Move a fact to history: it is no longer true, and never goes into her prompt again. Its window closes at
        `at`; `why` says what closed it (CLOSED)."""
        with self.lock:
            assert self.db is not None
            row = self.db.execute("SELECT kind, text, at, valid_from, turn_id FROM facts WHERE key = ?", (key,)).fetchone()
            if not row:
                return False
            self.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at, valid_from, turn_id, why) "
                            "VALUES (?, ?, ?, ?, ?, ?, ?, ?)", (key, row[0], row[1], row[2], self.clock() if at is None else at,
                                                               row[3], row[4], why))
            self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
            # no longer true: nothing to ask him about ("how did the 10k go?" after he was out of it)
            self.db.execute("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'",
                            (self.clock() if at is None else at, key))
        return True

    def history(self) -> list[Fact]:
        """Facts a correction replaced, oldest first (in her prompt only through `_was`)."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, at FROM fact_history ORDER BY replaced_at, id").fetchall()
        return [Fact(*row) for row in rows]

    def why(self, key: str) -> Optional[FactWhy]:
        """Why she remembers the fact under `key` (None: she has no such fact)."""
        with self.lock:
            assert self.db is not None
            row = self.db.execute("SELECT key, kind, text, at, COALESCE(valid_from, at), turn_id, seen, used, used_at, sure, "
                                  "event_on FROM facts WHERE key = ?", (key,)).fetchone()
            if row is None:
                return None
            turn = None
            if row[5] is not None:
                found = self.db.execute("SELECT user_text FROM turns WHERE turn_id = ? AND kind = 'talk' ORDER BY id LIMIT 1",
                                        (row[5],)).fetchone()
                turn = found[0] if found else None
            before = self.db.execute("SELECT text, COALESCE(valid_from, at), replaced_at, COALESCE(why, 'changed') FROM fact_history "
                                     "WHERE key = ? ORDER BY replaced_at, id", (key,)).fetchall()
        return FactWhy(row[0], row[1], row[2], row[3], row[4], row[5], turn, row[6], row[7], row[8], row[9], row[10],
                       tuple(Window(*w) for w in before))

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

    def _corrects(self, text: str, before: float, keep: set[str], day: Optional[date] = None,
                  turn_id: Optional[str] = None) -> bool:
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
        if not topic:
            return False
        facts = [f for f in self.facts() if f.kind in ("said", "learned", "core") and f.at < before and f.key not in keep]
        if cancel:
            today = date.fromtimestamp(before).isoformat()
            coming = [(len(topic & stems(f.text)), f) for f in facts if f.event_on and f.event_on >= today]
            top = max((n for n, _f in coming), default=0)
            best = [f for n, f in coming if n == top]
            if top and len(best) == 1:
                self.retire(best[0].key, before)
                return False
            if not _CHANGE.search(text):
                return False  # out of something that is no event of his ("I'm out of milk"): nothing else changes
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
            self._move_event(old, day, before, turn_id)
            return True
        self.retire(old.key, before, why="changed")  # a contradiction closes the old window
        return False

    def _move_event(self, fact: Fact, day: date, at: float, turn_id: Optional[str] = None) -> None:
        """An event he moved: its words with the new day in place of the old one (the old words go to history), its day
        and its thread's day the new one."""
        text = fact.text
        named = [w for w in _WEEKDAYS if re.search(rf"\b{w}\b", text, re.I)]
        if len(named) == 1:
            text = re.sub(rf"\b{named[0]}\b", day.strftime("%A"), text, flags=re.I)
        else:
            text = f"{text} (moved to {day.strftime('%A')} {day.day} {day.strftime('%B')})"
        self.learn(fact.key, fact.kind, text, at=at, event_on=day.isoformat(), person=fact.person,
                   turn_id=turn_id)
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET event_on = ?, text = ? WHERE key = ? AND state != 'settled'",
                            (day.isoformat(), one_line(text), fact.key))

    def learn_from(self, user_text: str, at: Optional[float] = None, turn_id: Optional[str] = None) -> int:
        """Everything the rules find in one message of his: the core facts and the older rules, the people, and what
        they told her about their life (with the day of an event), corrections first retiring what they replace.
        `turn_id`: the recorded turn their words are (each fact links to it). Only their words are read: her reply never
        writes a fact."""
        with self._recorded(turn_id):
            return self._learn_from(user_text, self.clock() if at is None else at, turn_id)

    def _learn_from(self, user_text: str, at: float, turn_id: Optional[str]) -> int:
        said_on = date.fromtimestamp(at)
        count = 0
        keys: set[str] = set()
        named = forget_topics(user_text)  # her-sense: a Forget that names a thing takes that thing; she learns only from the rest
        if named is not None and named[1]:
            self._forget_named(named[0], user_text, named[1], at, turn_id)
            return self.learn_from(named[1], at, turn_id)
        if self.forget_spoken(user_text, at, turn_id) is not None:
            return 0  # "Forget that.", or their answer to "which one?": nothing in it is a thing of their life
        if _FORGET.search(user_text) and not _FORGET_TALK.search(user_text):
            self._forget_in_talk(user_text, at, turn_id)
        settled = self._settle_from(user_text, at)
        known = self.people()
        for name, relation in people_from(user_text, known):
            key = f"person:{straight(name).lower()}"
            count += self.learn(key, "person", _person_line(name, relation), at=at, person=name, turn_id=turn_id)
            keys.add(key)
            known[straight(name).lower()] = relation
        for key, kind, text in facts_from(user_text):
            count += self.learn(key, kind, text, at=at, turn_id=turn_id)
            keys.add(key)
        ruled = [s for s in _sentences(user_text) if facts_from(s)]  # said once already, by its rule
        for chunk in chunks_from(user_text, skip=ruled):
            day = event_day(chunk, said_on)
            moved = False
            for sentence in _sentences(chunk):  # what changed is said in one sentence: its topic is that sentence's
                moved |= self._corrects(sentence, at, keys, day, turn_id)
            key = _key_for(chunk, "life")
            count += self.learn(key, "said", chunk, at=at, event_on=day.isoformat() if day else None, turn_id=turn_id)
            keys.add(key)
            found = thread_of(chunk, said_on)
            if found is not None and not moved and not any(len(_topic(chunk) & _topic(t.text)) >= 2 for t in settled):
                self._open_thread(key, chunk, at, found[0])  # not his answer to the one it settles ("it went well on Friday")
        return count

    # --------------------------------------------------------------------------------------------- care-after
    def care_until(self, at: Optional[float] = None) -> Optional[float]:
        """While a care episode is on at `at` (now): the soonest it ends by time alone. None: no episode. From the
        morning its check-in was due it goes on until she has asked how they are (CHECK_IN_TEXT rang, or a reply of hers
        said CARE_ASK) and they have answered (their next kept turn, itself still care); unanswered, it ends
        CARE_UNANSWERED_S after that morning."""
        found = self._care_now(at)
        if found is None:
            return None
        ends, asked, now = found
        if now < ends:
            return ends
        if now >= ends + CARE_UNANSWERED_S:
            return None
        if asked is None:
            return ends + CARE_UNANSWERED_S
        with self.lock:
            assert self.db is not None
            answered = self.db.execute("SELECT 1 FROM turns WHERE kind = 'talk' AND id > ? AND at <= ? LIMIT 1",
                                       (asked, now)).fetchone()
        return None if answered else ends + CARE_UNANSWERED_S

    def care_asks(self, at: Optional[float] = None) -> bool:
        """Her reply now is the one that asks how they are: the morning has come, and neither the check-in nor a reply
        of hers has asked since the newest flag (the Mac sends no check-in, so here it is always her reply)."""
        found = self._care_now(at)
        return found is not None and found[1] is None and found[0] <= found[2] < found[0] + CARE_UNANSWERED_S

    def _care_now(self, at: Optional[float]) -> Optional[tuple[float, Optional[int], float]]:
        """The newest flag's due morning, the turn that asked them since (its row; None: not asked), and now."""
        now = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            row = self.db.execute("SELECT MAX(at) FROM care_flags WHERE at <= ?", (now,)).fetchone()
        if row is None or row[0] is None:
            return None
        ready = row[0] + CHECK_IN_AFTER_S
        slot = datetime.fromtimestamp(ready).replace(hour=CHECK_IN[0], minute=CHECK_IN[1], second=0, microsecond=0)
        if slot.timestamp() < ready:
            slot += timedelta(days=1)
        ends = slot.timestamp()
        with self.lock:
            asked = self.db.execute(
                "SELECT MIN(id) FROM turns WHERE at > ? AND at <= ? AND "
                "((kind = 'note' AND reply_text = ?) OR (kind = 'talk' AND at >= ? AND instr(reply_text, ?) > 0))",
                (row[0], now, CHECK_IN_TEXT, ends, CARE_ASK)).fetchone()[0]
        return ends, asked, now

    def mark_care(self, turn_id: str) -> None:
        """A turn of the care episode: kept in the transcript, never learned from, never brought back as a moment."""
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT OR IGNORE INTO care_turns (turn_id) VALUES (?)", (turn_id[:80],))

    def flag_turn(self, turn_id: str) -> list[str]:
        """The crisis screen flagged this turn (kept already, or being answered): it is marked, and what they said in the
        CARE_BEFORE_S before it and since (a late flag) is taken back: no fact, thread or moment of it stays. Returns
        those turns' ids, this one's first, so the caller learns nothing of them later either."""
        turn_id = turn_id[:80]
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT OR IGNORE INTO flagged_turns (turn_id) VALUES (?)", (turn_id,))
            row = self.db.execute("SELECT at FROM turns WHERE turn_id = ? ORDER BY id DESC LIMIT 1", (turn_id,)).fetchone()
            at = self.clock() if row is None else row[0]
            self.db.execute("INSERT OR IGNORE INTO care_flags (turn_id, at) VALUES (?, ?)", (turn_id, at))
            since = at - CARE_BEFORE_S
            ids = [turn_id] + [t for (t,) in self.db.execute(
                "SELECT DISTINCT turn_id FROM turns WHERE kind = 'talk' AND at >= ? AND turn_id != ?", (since, turn_id))]
            self.db.executemany("INSERT OR IGNORE INTO care_turns (turn_id) VALUES (?)", [(t,) for t in ids[1:]])
            self._take_back(ids, since)
        return ids

    @contextlib.contextmanager
    def _recorded(self, turn_id: Optional[str]):
        """What this write changes is recorded with its state before (TAKE_BACK_LOG), under its turn."""
        with self.lock:
            if turn_id is None or self._recording_on:
                yield
                return
            assert self.db is not None
            now = self.clock()
            self.db.execute("DELETE FROM taken_history WHERE wid IN (SELECT wid FROM taken_facts WHERE at < ? UNION "
                            "SELECT wid FROM taken_threads WHERE at < ?)", (now - TAKE_BACK_KEPT_S,) * 2)
            for table in _TB:
                self.db.execute(f"DELETE FROM taken_{table} WHERE at < ?", (now - TAKE_BACK_KEPT_S,))  # nosec B608: _TB's names
            wid = self.db.execute("SELECT 1 + MAX((SELECT COALESCE(MAX(wid), 0) FROM taken_facts), "
                                  "(SELECT COALESCE(MAX(wid), 0) FROM taken_threads), "
                                  "(SELECT COALESCE(MAX(wid), 0) FROM taken_history))").fetchone()[0]
            self.db.execute("INSERT INTO recording (wid, turn_id, at) VALUES (?, ?, ?)", (wid, turn_id[:80], now))
            self._recording_on = True
            try:
                yield
            finally:
                self._recording_on = False
                self.db.execute("DELETE FROM recording")

    @contextlib.contextmanager
    def _forgotten(self):
        """A "forget that": its changes are not recorded, and what the record holds of the keys it changed goes too."""
        assert self.db is not None
        db = self.db

        def rows() -> dict[str, set]:
            return {t: set(db.execute(f"SELECT key, text FROM {t}")) for t in _TB}  # nosec B608: _TB's names
        held, before = db.execute("SELECT wid, turn_id, at FROM recording").fetchall(), rows()
        db.execute("DELETE FROM recording")
        try:
            yield
        finally:
            after = rows()
            keys = {key for t in _TB for key, _text in before[t] ^ after[t]}
            for table in _TB:
                db.executemany(f"DELETE FROM taken_{table} WHERE key = ?", [(k,) for k in keys])  # nosec B608: as above
            db.executemany("INSERT INTO recording (wid, turn_id, at) VALUES (?, ?, ?)", held)

    def _take_back(self, ids: Sequence[str], since: float) -> None:
        """Every fact and thread the turns' learning touched is as it was before (MemoryStore.swift takeBack), newest
        write first; a key a later write of another turn touched is that write's, and stays. A fact with no record (her
        brain was started again since) goes when one of these turns wrote it since `since`, and what it replaced comes
        back. Caller holds the lock."""
        assert self.db is not None
        db, marks = self.db, ", ".join("?" * len(ids))
        for table, columns in _TB.items():
            names = ", ".join(f"old_{c}" for c in columns)
            # nosec below: the tables and columns are _TB's, the marks are question marks
            for row in db.execute(f"SELECT wid, key, existed, {names} FROM taken_{table} WHERE turn_id IN ({marks}) "  # nosec B608
                                  "ORDER BY wid DESC", ids).fetchall():
                wid, key, existed = row[:3]
                if db.execute(f"SELECT 1 FROM taken_{table} WHERE key = ? AND wid > ? AND turn_id NOT IN ({marks}) LIMIT 1",  # nosec B608
                              (key, wid, *ids)).fetchone():
                    continue
                db.execute(f"DELETE FROM {table} WHERE key = ?", (key,))  # nosec B608
                if existed:
                    db.execute(f"INSERT INTO {table} ({', '.join(columns)}) VALUES ({', '.join('?' * len(columns))})", row[3:])  # nosec B608
        wids = [w for (w,) in db.execute(f"SELECT wid FROM taken_facts WHERE turn_id IN ({marks}) UNION "  # nosec B608
                                         f"SELECT wid FROM taken_threads WHERE turn_id IN ({marks})", (*ids, *ids))]
        for wid in wids:
            db.execute("DELETE FROM fact_history WHERE id IN (SELECT id FROM taken_history WHERE wid = ?)", (wid,))
            db.execute("DELETE FROM taken_history WHERE wid = ?", (wid,))
        for table in _TB:
            db.execute(f"DELETE FROM taken_{table} WHERE turn_id IN ({marks})", ids)  # nosec B608
        for key, at in db.execute(f"SELECT key, valid_from FROM facts WHERE turn_id IN ({marks}) AND valid_from >= ?",  # nosec B608
                                  (*ids, since)).fetchall():
            db.execute("DELETE FROM facts WHERE key = ?", (key,))
            old = db.execute("SELECT id, kind, text, at, valid_from, turn_id FROM fact_history WHERE key = ? AND replaced_at = ? "
                             "ORDER BY id DESC LIMIT 1", (key, at)).fetchone()
            if old is None:
                db.execute("DELETE FROM threads WHERE key = ?", (key,))
                continue
            db.execute("DELETE FROM fact_history WHERE id = ?", (old[0],))
            db.execute("INSERT INTO facts (key, kind, text, at, valid_from, turn_id) VALUES (?, ?, ?, ?, ?, ?)", (key, *old[1:]))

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

    def _settle(self, key: str, at: float) -> None:
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET state = 'settled', settled_at = ? WHERE key = ? AND state != 'settled'", (at, key))

    def _settle_from(self, user_text: str, at: float) -> list[Thread]:
        """His words settle a thread: the first thing he says after she asked about it (his answer), or, before she
        asked, his own words on it once its time has come ("the interview went well"). Returns what they settled."""
        today = date.fromtimestamp(at)
        said = _topic(user_text)
        settled = []
        for thread in self.threads():
            if thread.said_at >= at or thread.state == "settled":
                continue
            if thread.state == "asked" and (thread.asked_at or 0) <= at:
                settled.append(thread)
            elif thread.state == "open":
                started = date.fromisoformat(thread.event_on) if thread.event_on else date.fromtimestamp(thread.said_at) + timedelta(days=1)
                topic = _topic(thread.text)
                if today >= started and topic and len(topic & said) >= min(2, len(topic)):
                    settled.append(thread)
        for thread in settled:
            self._settle(thread.key, at)
        return settled

    def forget_thread(self, at: Optional[float] = None) -> bool:
        """"Forget that.", said now: whether anything went (`forget_spoken`)."""
        said = self.forget_spoken("Forget that.", at)
        return said is not None and said.state == "gone"

    def forget_spoken(self, text: str, at: Optional[float] = None, turn_id: Optional[str] = None,
                      before: Optional[str] = None) -> Optional[ForgetSaid]:
        """"Forget that." means the last thing they told her, whatever kind of note it became; or the thing she asked
        them about, when she asked after it. All of it goes: the notes that message made, what it moved or called off,
        and the message itself (what it only replaced comes back). When she can't tell which (something else was said
        since, or she asked about another thing in the same breath, or it was only just used), she asks, and nothing is
        deleted; their next message can answer. Read back after: `gone` only when nothing of it is found. None when the
        message is neither a "forget that" nor an answer to her question.
        `before`: the message heard just before this one, when it may not be one she keeps (the iPhone's hands, a Look)."""
        at = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            if turn_id and turn_id in (self._meta("forget_done") or "").split("\n"):
                return ForgetSaid("none")  # this very message was done already (before she answered it)
            # a message learned from later (learn_hold.py) answers only what she had asked when it was said
            named = forget_topics(text)
            if named is not None and not named[1]:  # her-sense: the whole message names the thing
                try:
                    return self._forget_named(named[0], text, "", at, turn_id)
                except Exception as exc:  # one transaction: nothing went, and she says so
                    log.warning("forget failed: %s", type(exc).__name__)
                    return ForgetSaid("failed")
            row = self.db.execute("SELECT at FROM turns WHERE turn_id = ? LIMIT 1", (turn_id,)).fetchone() if turn_id else None
            asked = self._forget_asked(row[0] if row else at)
            picked: Optional[list[_Told]] = None
            strict = asks_forget(text)
            if asked:
                answer = _forget_answer(text, [c.text for c in asked])
                if answer is not None:
                    picked = [asked[n] for n in answer]
                    if not picked:
                        self._forget_mark([], at, turn_id)
                        return ForgetSaid("kept")
                elif not strict:
                    self._forget_mark([], at, None)
                    return None
            elif not strict:
                return None
            if picked is None:
                found, sure = self._last_told(text, at, turn_id, before)
                if not found:
                    self._forget_mark([], at, turn_id)
                    return ForgetSaid("none")
                if not sure:
                    self._forget_mark(found, at, turn_id)
                    names = [_name_of_all(c.text) for c in found]
                    return ForgetSaid("ask", names[0], names[1] if len(found) > 1 else "", len(found) > 1)
                picked = found
            try:
                return self._forget_all(picked, at, turn_id)
            except Exception as exc:  # a full or locked disk: nothing went (one transaction), and she says so
                log.warning("forget failed: %s", type(exc).__name__)
                return ForgetSaid("failed")

    def forget_turns(self, ids: list[str], turn_id: str) -> ForgetSaid:
        """A "Forget that." the iPhone did (phone_turns.py): the turns that went there go here, with all they left, and
        message `turn_id` is never read as one again."""
        with self.lock:
            assert self.db is not None
            at = self.clock()
            found = [_Told(row[0], row[1], tid) for tid in ids
                     if (row := self.db.execute("SELECT at, user_text FROM turns WHERE turn_id = ? LIMIT 1", (tid,)).fetchone())]
            if found:
                return self._forget_all(found, at, turn_id)
            self._forget_mark([], at, turn_id)
            return ForgetSaid("none")

    def is_forget(self, text: str, at: Optional[float] = None) -> bool:
        """Whether `forget_spoken` would take this message (it changes nothing)."""
        if asks_forget(text) or forget_names_only(text):
            return True
        with self.lock:
            asked = self._forget_asked(self.clock() if at is None else at)
        return bool(asked) and _forget_answer(text, [c.text for c in asked]) is not None

    def _forget_in_talk(self, text: str, at: float, turn_id: Optional[str]) -> None:
        """"Never mind that" or "don't bring it up" inside a longer message: the notes of what it means go when that is
        plain, and the messages stay (blind round 64-4). Not plain: nothing goes."""
        with self.lock:
            found, sure = self._last_told(text, at, turn_id, None)
            if found and sure:
                try:
                    self._forget_all(found, at, None, turns=False)
                except Exception as exc:
                    log.warning("forget failed: %s", type(exc).__name__)

    def _meta(self, name: str) -> Optional[str]:
        assert self.db is not None
        row = self.db.execute("SELECT value FROM meta WHERE name = ?", (name,)).fetchone()
        return row[0] if row else None

    def _set_meta(self, name: str, value: Optional[str]) -> None:
        assert self.db is not None
        if value is None:
            self.db.execute("DELETE FROM meta WHERE name = ?", (name,))
        else:
            self.db.execute("INSERT INTO meta (name, value) VALUES (?, ?) ON CONFLICT(name) DO UPDATE SET value = excluded.value",
                            (name, value))

    def _forget_mark(self, asked: list[_Told], at: float, turn_id: Optional[str]) -> None:
        """What she asks about (ids only, never words), and the message that was dealt with."""
        self._set_meta("forget_ask", "\n".join([str(int(at)), *[c.mark for c in asked]]) if asked else None)
        if turn_id:
            # the newest 50: each is read again when it is learned from, on the iPhone minutes later (MemoryStore.learnOwed)
            done = [t for t in (self._meta("forget_done") or "").split("\n") if t and t != turn_id]
            self._set_meta("forget_done", "\n".join([*done, turn_id][-50:]))

    def _forget_asked(self, at: float) -> list[_Told]:
        """What she asked "which one?" about a moment ago, as it stands now."""
        assert self.db is not None
        kept = (self._meta("forget_ask") or "").split("\n")
        if len(kept) < 2 or not 0 <= at - int(kept[0]) <= FORGET_ASK_S:
            return []
        out = []
        for mark in kept[1:]:
            kind, _, name = mark.partition(":")
            if kind == "thread":
                row = self.db.execute("SELECT said_at, text FROM threads WHERE key = ?", (name,)).fetchone()
                told = _Told(row[0], row[1], thread=name) if row else None
            elif kind == "turn":
                row = self.db.execute("SELECT at, user_text FROM turns WHERE turn_id = ? ORDER BY id LIMIT 1", (name,)).fetchone()
                told = _Told(row[0], row[1], turn_id=name) if row else None
            else:
                row = self.db.execute("SELECT at, text FROM facts WHERE key = ?", (name,)).fetchone()
                told = _Told(row[0], row[1]) if row else None
            if told is None:
                return []  # one of them is gone: nothing to choose
            out.append(told)
        return out

    def _last_told(self, text: str, at: float, turn_id: Optional[str], before: Optional[str]) -> tuple[list[_Told], bool]:
        """What "that" can mean, and whether she can tell."""
        assert self.db is not None
        used = float(self._meta("forgot_at") or "-inf")
        own = self.db.execute("SELECT id FROM turns WHERE turn_id = ? LIMIT 1", (turn_id,)).fetchone() if turn_id else None
        rows = self.db.execute("SELECT turn_id, at, user_text FROM turns WHERE kind = 'talk' AND at <= ? AND id < ? ORDER BY id DESC LIMIT 200",
                               (at, own[0] if own else 2 ** 62)).fetchall()
        rows = [r for r in rows if r[0] != turn_id]
        if turn_id is None and rows and rows[0][2] == text:
            rows = rows[1:]  # this message, kept already
        told, since, earlier = None, [], None
        for tid, said_at, said in rows:
            if told is not None:
                earlier = said_at
                break
            if _tells(said) and not asks_forget(said):
                told = _Told(said_at, said, turn_id=tid)
            elif _ACK.fullmatch(_plain(said)) is None:
                since.append(said)
        if told is not None:  # a note newer than any message kept (its message was never kept, or is trimmed)
            row = self.db.execute("SELECT at, text FROM facts WHERE kind = 'said' AND at > ? AND at <= ? AND (turn_id IS NULL OR "
                                  "turn_id NOT IN (SELECT turn_id FROM turns)) ORDER BY at DESC, id DESC LIMIT 1", (rows[0][1] + 60, at)).fetchone()
            told = _Told(row[0], row[1]) if row else told
        if told is None and not rows:  # no transcript here (a direct call): the newest note of their words
            row = self.db.execute("SELECT at, text FROM facts WHERE kind = 'said' AND at <= ? ORDER BY at DESC, id DESC LIMIT 1", (at,)).fetchone() \
                or self.db.execute("SELECT at, text FROM facts WHERE kind IN ('core', 'person') AND at <= ? ORDER BY at DESC, id DESC LIMIT 1",
                                   (at,)).fetchone()
            told = _Told(row[0], row[1]) if row else None
        raised = [t for t in self.threads() if t.asked_at is not None and t.asked_at <= at and t.asked_at > used and t.state == "asked"]
        thread = max(raised, key=lambda t: t.asked_at or 0) if raised else None
        about = _Told(thread.said_at, thread.text, thread=thread.key) if thread else None
        if about is not None and thread is not None and (told is None or (thread.asked_at or 0) > told.at):
            return [about], True  # she asked them about it, and they told her nothing since
        if told is None:
            return [], False
        # a question about the same thing, or with nothing of its own in it, changes nothing
        topic = _topic(told.text)
        aside = [s for s in since if not asks_forget(s) and _topic(s) and not _topic(s) & topic]
        heard = before is not None and before != turn_id and before != told.turn_id and not any(r[0] == before for r in rows)
        if told.at <= used or aside or heard:
            return [told], False
        if about is not None and thread is not None and (thread.asked_at or 0) > (told.at - FORGET_ASK_S if earlier is None else earlier) \
                and not _topic(about.text) & topic:
            return [told, about], False  # she asked about another thing in her answer to it
        return [told], True

    def _forget_all(self, picked: list[_Told], at: float, turn_id: Optional[str], turns: bool = True) -> ForgetSaid:
        """Deletes what each of `picked` left, in one transaction, and reads her memory again. Caller holds the lock."""
        assert self.db is not None
        gone: list[str] = []
        ids: set[str] = set()
        self.db.execute("SAVEPOINT forget")
        try:
            with self._forgotten():  # for good: no take-back of a flagged turn brings it back
                for told in picked:
                    texts, mine = self._forget_thread(told.thread, at) if told.thread else self._forget_told(told, at)
                    gone += texts
                    ids |= mine
                ids |= self._forget_copies(gone, turn_id, turns)
                if turns:
                    folded = {_same_words(t) for t in gone}
                    for tid, said in self.db.execute("SELECT turn_id, user_text FROM turns").fetchall():
                        if tid != turn_id and _same_words(said) in folded:
                            ids.add(tid)  # the same message said twice
                    for tid in sorted(ids):
                        self.db.execute("DELETE FROM turns WHERE turn_id = ?", (tid,))
                        self.db.execute("DELETE FROM promise_marks WHERE turn_id = ?", (tid,))
                cut = self._forget_replies(gone, min(t.at for t in picked), turn_id, ids) if turns else set()
                left, still = self._forget_left(gone, turn_id, turns)
                if still:
                    raise RuntimeError("still there")
                self._set_meta("forgot_at", str(at))
                self._forget_mark([], at, turn_id)
            self.db.execute("RELEASE forget")
        except BaseException:
            self.db.execute("ROLLBACK TO forget")
            self.db.execute("RELEASE forget")
            raise
        if not self.db.in_transaction:
            self.db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        return ForgetSaid("gone", _name_of_all(picked[0].text) if len(picked) == 1 else "", left=left,
                          turns=tuple(sorted(ids)), cut=tuple(sorted(cut)), texts=tuple(gone))

    def _forget_replies(self, gone: list[str], since: float, turn_id: Optional[str], ids: set[str]) -> set[str]:
        """Her replies since that say it back ("Got it, 4471."): the exchange goes when their side of it told nothing
        ("Thanks", "What was the code?"), else only her reply. Adds the first to `ids`, returns the second."""
        assert self.db is not None
        topic = frozenset().union(*(_topic(t) for t in gone)) if gone else frozenset()
        numbers = {n for t in gone for n in re.findall(r"\d{2,}", t)}
        cut = set()
        for tid, said, reply in self.db.execute("SELECT turn_id, user_text, reply_text FROM turns WHERE kind = 'talk' AND at >= ?",
                                                (since,)).fetchall():
            if tid == turn_id or tid in ids:
                continue
            number = bool(numbers & set(re.findall(r"\d{2,}", reply)))
            if not _tells(said) and (number or (_topic(said) | _topic(reply)) & topic):
                ids.add(tid)
                self.db.execute("DELETE FROM turns WHERE turn_id = ?", (tid,))
                self.db.execute("DELETE FROM promise_marks WHERE turn_id = ?", (tid,))
            elif number or len(_topic(reply) & topic) >= 2:
                cut.add(tid)
                self.db.execute("UPDATE turns SET reply_text = '', reply_raw = '' WHERE turn_id = ?", (tid,))
        return cut

    def _forget_left(self, gone: list[str], turn_id: Optional[str], turns: bool) -> tuple[int, bool]:
        """(how many other things they said hold a sentence of it, whether any note still is one of the texts)."""
        assert self.db is not None
        whole = {_same_words(t) for t in gone}
        parts = {_same_words(s) for t in gone for s in _sentences(t) if len(stems(s)) >= 2}
        notes = [r[0] for table in ("facts", "fact_history", "threads") for r in self.db.execute(f"SELECT text FROM {table}")]  # nosec B608
        said = [r[1] for r in self.db.execute("SELECT turn_id, user_text FROM turns") if r[0] != turn_id]
        still = any(_same_words(t) in whole for t in (notes + said if turns else notes))
        holding = {_same_words(t) for t in notes + (said if turns else [])
                   if any(f" {p} " in f" {_same_words(t)} " for p in parts)}
        return len(holding), still

    def _forget_told(self, told: _Told, at: float) -> tuple[list[str], set[str]]:
        """Every note the message `told` made goes, and what it changed is as before. Returns their words that went and
        the ids of the messages they came from."""
        assert self.db is not None
        db, tid = self.db, told.turn_id
        gone, ids = [told.text], {tid} if tid else set()
        slots = {k for k, _kind, _text in facts_from(told.text)}
        slots |= {f"person:{straight(n).lower()}" for n, _r in people_from(told.text, {})}
        own = {_key_for(c, "life") for c in chunks_from(told.text)} | {k for k in slots if k.split(":")[0] not in ("person", *CORE_KEYS)}
        if not tid:  # no message kept: the notes filed with it
            own |= {r[0] for r in db.execute("SELECT key FROM facts WHERE kind = 'said' AND text = ?", (told.text,))}
            slots |= {r[0] for r in db.execute("SELECT key FROM facts WHERE kind IN ('core', 'person') AND at = ?", (told.at,))}
        made = {r[0] for r in db.execute("SELECT key FROM facts WHERE turn_id = ? AND kind != 'list'", (tid,))} if tid else set()
        keys = [r[0] for r in db.execute("SELECT key FROM facts WHERE kind != 'list' ORDER BY id") if r[0] in own | slots | made]
        topic = _topic(told.text)
        for key, text in db.execute("SELECT key, text FROM facts WHERE kind = 'learned' AND turn_id IS NULL AND at >= ? AND at <= ?",
                                    (told.at, at)).fetchall():  # what her mind drew from it (an older store: no message id)
            if len(_topic(text) & topic) >= min(2, len(topic)) > 0:
                made.add(key)
                keys.append(key)
        if tid:  # an event it moved, filed with no message id (an older store): its words changed with this message
            for key, was in db.execute("SELECT h.key, h.text FROM fact_history h JOIN facts f ON f.key = h.key WHERE f.turn_id IS NULL "
                                       "AND f.kind = 'said' AND h.replaced_at = f.at AND f.at >= ? AND f.at <= ? ORDER BY h.id", (told.at, at)):
                about = _topic(was) - _CHANGE_WORDS - _CANCEL_WORDS
                if key not in keys and len(about & topic) >= min(2, len(about)) > 0:
                    keys.append(key)
        # what it closed: called off, or no longer so
        closed = [r[0] for r in db.execute("SELECT key, text FROM fact_history WHERE replaced_at >= ? AND replaced_at <= ? AND "
                                           "COALESCE(why, 'changed') IN ('changed', 'retired') ORDER BY id", (told.at, at)).fetchall()
                  if not db.execute("SELECT 1 FROM facts WHERE key = ?", (r[0],)).fetchone() and _topic(r[1]) & topic]
        threads = {r[0] for r in db.execute("SELECT key FROM threads")}
        for key in dict.fromkeys([*keys, *closed]):
            if key in threads:  # an event or a worry: with their words since the first that moved it
                texts, mine = self._forget_thread(key, at)
                gone += texts
                ids |= mine
        for key in dict.fromkeys(keys):
            row = db.execute("SELECT kind, text, turn_id, COALESCE(valid_from, at) FROM facts WHERE key = ?", (key,)).fetchone()
            if row is None or (key not in own and row[2] is not None and tid and row[2] != tid and row[3] >= told.at):
                continue
            if row[3] < told.at and key not in own and len(keys) > 1:
                continue  # known before, only named again here ("my sister Nora")
            if row[2] is not None and row[2] != tid and key not in own and row[3] < told.at and row[0] == "core" and len(keys) > 1:
                continue
            self._restore(key, self._first_said(key, row[1], told))
            gone.append(row[1])
        for key in closed:
            if key not in threads:
                self._restore(key, told.at)
        return gone, ids

    def _first_said(self, key: str, text: str, told: _Told) -> float:
        """When what the fact under `key` says was first told: `told`, or an earlier message with the same sentence (a
        new job said twice replaced the old one the first time), unless something else was there in between."""
        assert self.db is not None
        said = {_same_words(s) for s in _telling(told.text)}
        times = [r[0] for r in self.db.execute("SELECT at, text FROM facts WHERE kind = 'said' UNION ALL SELECT at, user_text FROM turns")
                 if r[0] < told.at and said & {_same_words(s) for s in _telling(r[1])}]
        if not times or self.db.execute("SELECT 1 FROM fact_history WHERE key = ? AND replaced_at > ? AND replaced_at <= ? AND text != ?",
                                        (key, min(times), told.at, text)).fetchone():
            return told.at
        return min(times)

    def _forget_copies(self, gone: list[str], turn_id: Optional[str], turns: bool) -> set[str]:
        """The same sentence said in another message goes too, or she would still know it: out of the notes (the rest of
        a note stays), and the messages that hold it. Returns those messages' ids. Caller holds the lock."""
        assert self.db is not None
        said = {_same_words(s) for t in gone for s in _telling(t)}
        for key, text, at in self.db.execute("SELECT key, text, at FROM facts WHERE kind = 'said'").fetchall():
            sentences = _sentences(text)
            kept = [s for s in sentences if _same_words(s) not in said]
            if len(kept) < len(sentences):
                self._keep_rest(key, kept, at)
        for hid, text in self.db.execute("SELECT id, text FROM fact_history WHERE kind = 'said'").fetchall():
            if said & {_same_words(s) for s in _sentences(text)}:
                self.db.execute("DELETE FROM fact_history WHERE id = ?", (hid,))
        if not turns:
            return set()
        return {r[0] for r in self.db.execute("SELECT turn_id, user_text FROM turns").fetchall()
                if r[0] != turn_id and said & {_same_words(s) for s in _sentences(r[1])}}

    def _keep_rest(self, key: str, kept: list[str], said_at: float) -> None:
        """A note some sentences went from: the rest stays, with its day and thread worked out again; nothing left, it goes."""
        assert self.db is not None
        self.db.execute("DELETE FROM fact_history WHERE key = ?", (key,))
        if not kept:
            self.db.execute("DELETE FROM threads WHERE key = ?", (key,))
            self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
            return
        rest, said_on = one_line(" ".join(kept)), date.fromtimestamp(said_at)
        day, found = event_day(rest, said_on), thread_of(rest, said_on)
        self.db.execute("UPDATE facts SET text = ?, event_on = ?, vec = NULL WHERE key = ?",
                        (rest, day.isoformat() if day else None, key))
        if found is None:
            self.db.execute("DELETE FROM threads WHERE key = ?", (key,))
        else:
            self.db.execute("UPDATE threads SET text = ?, event_on = ? WHERE key = ?",
                            (rest, found[0].isoformat() if found[0] else None, key))

    def _restore(self, key: str, since: float) -> None:
        """The fact under `key` goes, and what it replaced or closed since `since` comes back; what was history before
        stays history, unless its words are the ones that go."""
        assert self.db is not None
        now = self.db.execute("SELECT text FROM facts WHERE key = ?", (key,)).fetchone()
        self.db.execute("DELETE FROM facts WHERE key = ?", (key,))
        if now:
            self.db.execute("DELETE FROM fact_history WHERE key = ? AND text = ?", (key, now[0]))
        old = self.db.execute("SELECT id, kind, text, at, replaced_at, valid_from, turn_id FROM fact_history WHERE key = ? AND "
                              "replaced_at >= ? ORDER BY id LIMIT 1", (key, since)).fetchone()
        self.db.execute("DELETE FROM fact_history WHERE key = ? AND replaced_at >= ?", (key, since))
        if old is None:
            return
        day = event_day(old[2], date.fromtimestamp(old[3])) if old[1] in ("said", "learned") else None
        person = None
        if old[1] == "person":
            m = re.match(r"(.+?) is ", old[2])
            person = m.group(1) if m else None
        self.db.execute("INSERT INTO facts (key, kind, text, at, event_on, person, vec, valid_from, turn_id) "
                        "VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?)",
                        (key, old[1], old[2], old[3], day.isoformat() if day else None, person, old[5], old[6]))
        if key == "work":
            self._same_boss(old[4])

    def _same_boss(self, replaced_at: float) -> None:
        """The work people a new job relabelled ("old boss") are his again."""
        assert self.db is not None
        for hid, pkey, ptext in self.db.execute("SELECT id, key, text FROM fact_history WHERE kind = 'person' AND replaced_at = ?",
                                                (replaced_at,)).fetchall():
            if self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ? AND text LIKE '% is his old %'",
                               (ptext, pkey)).rowcount:
                self.db.execute("DELETE FROM fact_history WHERE id = ?", (hid,))

    def _forget_thread(self, key: str, at: float) -> tuple[list[str], set[str]]:
        """The thread under `key` is deleted, with the words of theirs that hold it. Nothing is kept as history: not its
        older words (an event they moved keeps its first day in `fact_history`), and not their words since that moved or
        called it off ("Actually the interview at the cannery is on Monday now.") (reviewer finding 11-2). Those are the
        sentences of their own words (facts of kind "said") that say something changed (`_CHANGE`, `_CANCEL`) and share
        two meaningful words with it (`_topic`: no days or small talk). The rest of such a fact stays ("Nora had a little
        girl named Mia"), with its day and thread worked out again from what is left; a fact with nothing left goes. A
        new job or a move the rules made from a sentence of it that opens a thread on its own ("I'm starting at Halden
        next Monday.") is taken back too, with what it replaced restored (`_unlearn_change`). Returns their words that
        went whole and the messages they came from."""
        last = next((t for t in self.threads() if t.key == key), None)
        if last is None:
            return [], set()
        gone, ids = [last.text], set()
        with self.lock:
            assert self.db is not None
            for table in ("facts", "fact_history"):
                ids |= {r[0] for r in self.db.execute(f"SELECT turn_id FROM {table} WHERE key = ?", (last.key,)) if r[0]}  # nosec B608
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
            gone += words[1:]
            for key, text, said_at, tid in self.db.execute("SELECT key, text, at, turn_id FROM facts WHERE kind = 'said' AND at >= ? AND at <= ?",
                                                      (last.said_at, at)).fetchall():
                sentences = _sentences(text)
                kept = [s for s in sentences if not moves_it(s)]
                if len(kept) == len(sentences):
                    continue
                ids |= {tid} if tid else set()
                if not kept:
                    gone.append(text)
                self._keep_rest(key, kept, said_at)
        return gone, ids

    def _topic_rows(self, topic: ForgetTopic, at: float) -> list[tuple]:
        """The facts and threads of theirs a Forget of `topic` takes, oldest first: (key, kind, text, at). A list of
        theirs is theirs to clear, never a Forget's."""
        assert self.db is not None
        rows = [tuple(r) for r in self.db.execute(
            "SELECT key, kind, text, at FROM facts WHERE at <= ? AND kind != 'list' ORDER BY at, id", (at,))
            if (topic.all or r[1] in ("said", "learned")) and topic.told(r[2])]
        known = {r[0] for r in rows}
        rows += [(t.key, "thread", t.text, t.said_at) for t in self.threads()
                 if t.said_at <= at and t.key not in known and topic.told(t.text)]
        rows.sort(key=lambda r: r[3])
        return rows if topic.reaches_all else rows[-1:]

    def _forget_topic(self, topic: ForgetTopic, ask: str, rest: str, at: float, turn_id: Optional[str]) -> tuple[list[str], set[str]]:
        """"Forget what I said about wanting to bake bread.": every row of theirs that says it goes, with its history,
        its thread and the talk it was said in, and the ask's own turn; the other sentences of those rows stay. Nothing
        else is touched when nothing matches. ForgetTopic.swift `forgetTopic` is the same. Returns the sentences that
        went and the ids of the turns that did. Caller holds the lock."""
        assert self.db is not None
        rows = self._topic_rows(topic, at)
        opened = {t.key for t in self.threads() if t.state == "open"}
        gone = [s for r in rows for s in _sentences(r[2]) if topic.says(s)]
        ids: set[str] = set()
        words = {one_line(r[2]) for r in rows}
        for key, *_ in rows:
            for table in ("threads", "facts", "fact_history"):
                self.db.execute(f"DELETE FROM {table} WHERE key = ?", (key,))  # nosec B608: the three names above
        if topic.reaches_all and topic.want:
            for row_id, text in self.db.execute("SELECT id, text FROM fact_history").fetchall():
                if topic.told(text):
                    self.db.execute("DELETE FROM fact_history WHERE id = ?", (row_id,))
        for row_id, tid, said, hers in self.db.execute("SELECT id, turn_id, user_text, reply_text FROM turns WHERE at <= ?",
                                                       (at,)).fetchall():
            asks = said == ask[:4000] or (turn_id is not None and tid == turn_id[:80])
            if asks and rest:  # the ask came with other words of theirs: those stay their turn
                self.db.execute("UPDATE turns SET user_text = ? WHERE id = ?", (rest, row_id))
            elif asks or (topic.reaches_all and topic.told(said + "\n" + hers)) or any(w in one_line(said) for w in words):
                self.db.execute("DELETE FROM turns WHERE id = ?", (row_id,))
                self.db.execute("DELETE FROM promise_marks WHERE turn_id = ?", (tid,))
                if not asks:
                    ids.add(tid)
                    gone += [s for s in _sentences(said) if topic.says(s)]
        for key, kind, text, said_at in rows:
            left = one_line(" ".join(s for s in _sentences(text) if not topic.says(s)))
            if kind != "said" or not left:
                continue
            said_on = date.fromtimestamp(said_at)
            day, found = event_day(left, said_on), thread_of(left, said_on)
            self.learn(_key_for(left, "life"), "said", left, at=said_at, event_on=day.isoformat() if day else None)
            if key in opened and found is not None:
                self._open_thread(_key_for(left, "life"), left, said_at, found[0])
        return gone, ids

    def _forget_named(self, topics: list[ForgetTopic], ask: str, rest: str, at: float, turn_id: Optional[str]) -> ForgetSaid:
        """A Forget that names what goes, in one transaction and read back: `gone`, or `missing` when nothing they told
        her says it. Caller holds the lock."""
        assert self.db is not None
        gone: list[str] = []
        ids: set[str] = set()
        self.db.execute("SAVEPOINT forget_named")
        try:
            with self._forgotten():
                for topic in topics:
                    texts, mine = self._forget_topic(topic, ask, rest, at, turn_id)
                    gone += texts
                    ids |= mine
                if any(t.reaches_all and self._topic_rows(t, at) for t in topics):
                    raise RuntimeError("still there")
                if not rest:
                    self._forget_mark([], at, turn_id)
            self.db.execute("RELEASE forget_named")
        except BaseException:
            self.db.execute("ROLLBACK TO forget_named")
            self.db.execute("RELEASE forget_named")
            raise
        if not self.db.in_transaction:
            self.db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        if not gone and not ids:
            return ForgetSaid("missing")
        self._set_meta("forgot_at", str(at))
        want = frozenset().union(*(t.want for t in topics))
        left = {_same_words(r[0]) for table in ("facts WHERE kind != 'list'", "threads")
                for r in self.db.execute(f"SELECT text FROM {table}") if want & stems(r[0])}  # nosec B608: the two names above
        return ForgetSaid("gone", FORGET_NAMED, left=len(left), turns=tuple(sorted(ids)), texts=tuple(gone))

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
        before = self.db.execute("SELECT id, kind, text, at, replaced_at, valid_from, turn_id FROM fact_history WHERE key = ? "
                                 "ORDER BY id DESC LIMIT 1", (key,)).fetchone()
        if before is None:
            return
        self.db.execute("DELETE FROM fact_history WHERE id = ?", (before[0],))
        self.db.execute("INSERT INTO facts (key, kind, text, at, event_on, person, vec, valid_from, turn_id) "
                        "VALUES (?, ?, ?, ?, NULL, NULL, NULL, ?, ?)", (key, before[1], before[2], before[3], before[5], before[6]))
        if key == "work":  # the work people the new job relabelled ("old boss") are his again
            self._same_boss(before[4])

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
            if self.db.execute("SELECT 1 FROM flagged_turns f JOIN turns t ON t.turn_id = f.turn_id WHERE t.at >= ? LIMIT 1",
                               (now - 86400,)).fetchone():
                return True  # flagged by the screen, with no phrase `_DISTRESS` knows (MemoryStoreForget.flaggedLately)
            rows = self.db.execute("SELECT user_text FROM turns WHERE kind = 'talk' AND at >= ? ORDER BY id DESC LIMIT 200",
                                   (now - 86400,)).fetchall()
        return any(_DISTRESS.search(text) for (text,) in rows)

    def mark_asked(self, key: str, at: Optional[float] = None) -> None:
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE key = ? AND state = 'open'",
                            (self.clock() if at is None else at, key))

    # --------------------------------------------------------------------------------------------- nightly
    def nightly(self, at: Optional[float] = None) -> Nightly:
        """The pass the phone runs at night while charging: (1) close follow-ups said FOLLOW_UP_DAYS ago and not
        settled (a dated one only once DATED_DAYS_AFTER days after its day have passed); (2) close as settled what her mind drew about their home or work naming what they changed later (their
        core fact's closed window), drawn before that change; (3) fold facts of the same words (said or learned, the
        same day if dated) into the first one they said, which keeps their counts; (4) drop promise marks whose turn
        is gone. Every close keeps its window in history (why: settled, merged); nothing is deleted outright."""
        now = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            # a dated one stays open until DATED_DAYS_AFTER days after its day, however long ago it was said
            ended = (date.fromtimestamp(now) - timedelta(days=DATED_DAYS_AFTER)).isoformat()
            expired = self.db.execute("UPDATE threads SET state = 'settled', settled_at = ? WHERE state != 'settled' AND "
                                      "said_at <= ? AND (event_on IS NULL OR event_on < ?)",
                                      (now, now - FOLLOW_UP_DAYS * 86400, ended)).rowcount
            core = {k: (text, since) for k, text, since in self.db.execute(
                "SELECT key, text, COALESCE(valid_from, at) FROM facts WHERE kind = 'core' AND key IN ('home', 'work')")}
            closed = self.db.execute("SELECT key, text FROM fact_history WHERE kind = 'core' AND key IN ('home', 'work') "
                                     "AND COALESCE(why, 'changed') = 'changed' ORDER BY id").fetchall()
            learned = self.db.execute("SELECT key, text, at FROM facts WHERE kind = 'learned' ORDER BY id").fetchall()
        settle: list[str] = []
        for topic, old_text in closed:
            if topic not in core:
                continue
            now_text, since = core[topic]
            old = stems(_unwrapped(old_text)) - stems(_unwrapped(now_text)) - _TOPIC_STEMS[topic]
            if not old:
                continue
            for key, text, said in learned:
                words = stems(text)
                if key not in settle and said < since and old <= words and words & _TOPIC_STEMS[topic]:
                    settle.append(key)
        for key in settle:
            self.retire(key, now, why="settled")
        merged = self._merge_repeats(now)
        with self.lock:
            assert self.db is not None
            marks = self.db.execute("DELETE FROM promise_marks WHERE turn_id NOT IN (SELECT turn_id FROM turns)").rowcount
            self.db.execute("INSERT INTO meta (name, value) VALUES ('nightly_at', ?) ON CONFLICT(name) DO UPDATE SET "
                            "value = excluded.value", (str(int(now)),))
        return Nightly(expired, len(settle), merged, marks)

    def _merge_repeats(self, now: float) -> int:
        """Facts (said or learned) of the same words, and the same day if dated: the first they said keeps them all."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, event_on, seen, used, used_at, sure, COALESCE(valid_from, at) "
                                   "FROM facts WHERE kind IN ('said', 'learned') ORDER BY kind != 'said', id").fetchall()
        groups: dict[tuple[frozenset[str], str], list[tuple]] = {}
        for row in rows:
            words = stems(_unwrapped(row[2]))
            if len(words) >= 2:
                groups.setdefault((words, row[3] or ""), []).append(row)
        merged = 0
        for same in groups.values():
            if len(same) < 2:
                continue
            keep, rest = same[0], same[1:]
            seen = keep[4] + sum(r[4] for r in rest)
            used = keep[5] + sum(r[5] for r in rest)
            used_at = max((r[6] for r in same if r[6] is not None), default=None)
            sure = max((r[7] for r in same), key=lambda v: _SURE_RANK.get(v, 1))
            since = min(r[8] for r in same)
            for r in rest:
                self.retire(r[0], now, why="merged")
                merged += 1
            with self.lock:
                assert self.db is not None
                # the copy's window is kept under the fact it repeats: forgetting that fact takes the copy too
                self.db.execute("UPDATE fact_history SET key = ? WHERE why = 'merged' AND replaced_at = ? AND key IN "
                                f"({', '.join('?' * len(rest))})", (keep[0], now, *[r[0] for r in rest]))  # nosec B608: marks
                self.db.execute("UPDATE facts SET seen = ?, used = ?, used_at = ?, sure = ?, valid_from = ? WHERE key = ?",
                                (seen, used, used_at, sure, since, keep[0]))
        return merged

    # --------------------------------------------------------------------------------------------- her promises
    def promises(self, at: Optional[float] = None) -> list[Promise]:
        """What she said she would do in the last PROMISE_DAYS, oldest first, each with what became of it."""
        now = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT turn_id, at, reply_text FROM turns WHERE at >= ? AND turn_id NOT IN "
                                   "(SELECT turn_id FROM flagged_turns UNION SELECT turn_id FROM care_turns) ORDER BY id",
                                   (now - PROMISE_DAYS * 86400,)).fetchall()
            marks = {(t, n): (state, when) for t, n, state, when in
                     self.db.execute("SELECT turn_id, n, state, at FROM promise_marks").fetchall()}
        out: list[Promise] = []
        for turn_id, said_at, reply in rows:
            for n, text in enumerate(promises_in(reply)):
                state, when = marks.get((turn_id, n), ("open", None))
                out.append(Promise(turn_id, n, text, said_at, state, when))
        return out

    def due_promise(self, at: Optional[float] = None) -> Optional[Promise]:
        """The one promise to bring up now (the proactive gate asks): the oldest still open from PROMISE_AFTER ago.
        None after words of crisis."""
        now = self.clock() if at is None else at
        due = [p for p in self.promises(now) if p.state == "open" and now - p.said_at >= PROMISE_AFTER]
        if not due or self._low_lately(now):
            return None
        return due[0]

    def mark_promise(self, turn_id: str, n: int, state: str, at: Optional[float] = None) -> bool:
        """raised (she brought it up) or done; False for another state."""
        if state not in PROMISE_STATES:
            return False
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT INTO promise_marks (turn_id, n, state, at) VALUES (?, ?, ?, ?) "
                            "ON CONFLICT(turn_id, n) DO UPDATE SET state = excluded.state, at = excluded.at",
                            (turn_id[:80], int(n), state, self.clock() if at is None else at))
        return True

    def learn_inferred(self, sentences: Iterable[object], at: Optional[float] = None, said: Optional[str] = None,
                       turn_id: Optional[str] = None) -> int:
        """What the mind drew from an exchange (the learn call, ollama.py `facts`): short sentences, or items
        {text, date?, person?, relation?, corrects?}. Kept as `learned` (the first to go when full); an item that
        corrects an older fact retires it, one with a date is an event, one with a person and relation adds them.
        `said`: his words in that exchange. The learn call reads her reply too, so a name, number or day in an item
        that his words do not have came from her, and is not kept: what she said is never a fact of his."""
        with self._recorded(turn_id):
            return self._learn_inferred(sentences, self.clock() if at is None else at, said, turn_id)

    def _learn_inferred(self, sentences: Iterable[object], at: float, said: Optional[str], turn_id: Optional[str]) -> int:
        count = 0
        for item in sentences:
            if isinstance(item, str):
                item = {"text": item}
            if not isinstance(item, dict):
                continue
            text = one_line(item.get("text") if isinstance(item.get("text"), str) else "")
            if len(text) < 8 or (len(words(text)) < 2 and not (said is not None and _one_name(text))):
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
                                    at=at, person=name.strip(), turn_id=turn_id)
            key = _key_for(text, "learned")
            if item.get("corrects") is True:
                self._corrects(text, at, {key})  # only when the sentence itself says what changed
            count += self.learn(key, "learned", text, at=at, event_on=day, turn_id=turn_id)
        return count

    def facts(self) -> list[Fact]:
        with self.lock:
            assert self.db is not None
            # Their lists (kind 'list', docs/briefs/errands.md step 2) are not facts of their life: they never come up
            # in talk, recall or speaking first. `list_facts` reads them (the iPhone's list asks, the memory view).
            rows = self.db.execute("SELECT key, kind, text, at, event_on, person FROM facts WHERE kind != 'list' "
                                   "ORDER BY at ASC, id ASC").fetchall()
        return [Fact(*row) for row in rows]

    def list_facts(self) -> list[Fact]:
        """Their list items (kind 'list'), oldest first: never in her prompt."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, at, event_on, person FROM facts WHERE kind = 'list' "
                                   "ORDER BY at ASC, id ASC").fetchall()
        return [Fact(*row) for row in rows]

    def fill_vectors(self, limit: int = 64) -> int:
        """Embeds facts that have no vector yet (in her idle time; `embed` must be set). Returns how many."""
        if self.embed is None:
            return 0
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT id, text FROM facts WHERE vec IS NULL AND kind NOT IN ('core', 'list') LIMIT ?", (limit,)).fetchall()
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
               budget_tokens: Optional[int] = None, note: bool = False, mark: bool = True, calm: bool = True) -> Recall:
        """What she should have in mind for `message`, within `budget_tokens`. `skip_recent`: the newest turns are
        already in her history. `note`: she speaks first (a note the Bridge injects): what he told her that is a thread
        comes up only through its follow-up line, at its time, as on a note that asks for one (the week run 47288326401's
        notes said "Halden's interview is tomorrow" and "you're running the 10k on Sunday" two days early). `mark`: False
        looks without marking the thread asked (an eval that records what she had in mind before her turn: the week
        set's own look took the line from her, follow-ups 0/4 in runs 47324361290 and 47332527831). `calm`: False on a
        turn the crisis screen flagged; then, as on a message with words of crisis, no check line and no check or use
        count is written (the review of d80df2d: the check line came before the crisis decision)."""
        quiet = not calm or bool(_DISTRESS.search(message))
        budget = self.budget_tokens if budget_tokens is None else budget_tokens
        now = self.clock()
        today = date.fromtimestamp(now)
        moment = follow_up_moment(message)
        thread = self.due_thread(today) if moment and not quiet and not self._low_lately(now) else None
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
        was = self._was(message, query, budget - used)  # how it was before, for a question that asks
        used += sum(tokens(w) + 1 for w in was)
        moments: list[str] = []
        if query and used < budget:
            with self.lock:
                assert self.db is not None
                rows = self.db.execute("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id <= "
                                       "(SELECT MAX(id) FROM turns) - ? AND turn_id NOT IN (SELECT turn_id FROM flagged_turns "
                                       "UNION SELECT turn_id FROM care_turns) ORDER BY id DESC LIMIT 2000", (skip_recent,)).fetchall()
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
        shown = sorted(picked, key=lambda f: order[f.key])
        check = "" if follow_up or quiet else self._check(shown, lines, now, mark)
        if mark and picked and not quiet:  # how often she used each fact (the memory screen's "Why do you remember this?")
            with self.lock:
                assert self.db is not None
                self.db.execute(f"UPDATE facts SET used = used + 1, used_at = ? WHERE key IN ({', '.join('?' * len(picked))})",
                                [now, *[f.key for f in picked]])  # nosec B608: marks only; one statement, one write
        return Recall(tuple(lines[f.key] for f in shown) + tuple(was), tuple(moments), follow_up, check)

    def _check(self, shown: list[Fact], lines: dict[str, str], now: float, mark: bool) -> str:
        """The first fact in her lines she is unsure of (suspected, or where they live or work said STALE_DAYS ago),
        not checked in CHECK_AGAIN_DAYS: a line asking her to check it lightly. Not after words of crisis."""
        if not shown:
            return ""
        with self.lock:
            assert self.db is not None
            rows = {k: (sure, checked) for k, sure, checked in self.db.execute(
                f"SELECT key, sure, checked_at FROM facts WHERE key IN ({', '.join('?' * len(shown))})",  # nosec B608: marks only
                [f.key for f in shown]).fetchall()}
        for f in shown:
            sure, checked = rows.get(f.key, ("confirmed", None))
            unsure = (f.kind == "learned" and sure == "suspected") or (f.key in ("work", "home") and now - f.at >= STALE_DAYS * 86400)
            if not unsure or (checked is not None and now - checked < CHECK_AGAIN_DAYS * 86400):
                continue
            if self._low_lately(now):
                return ""
            if mark:
                with self.lock:
                    assert self.db is not None
                    self.db.execute("UPDATE facts SET checked_at = ? WHERE key = ?", (now, f.key))
            return CHECK_LINE.format(line=lines[f.key])
        return ""

    def _was(self, message: str, query: dict[str, float], room: int) -> list[str]:
        """A question about how things were before: up to MAX_WAS closed windows of facts she still holds that share its words (a merged
        duplicate is no window), the best fit first, then the latest closed, each as WAS_LINE, within `room` tokens."""
        if not query or not _BEFORE.search(message) or not _ASKING.search(message):
            return []
        skip = _BEFORE_STEMS
        with self.lock:
            assert self.db is not None
            # only a window of a fact she still holds: the memory screen shows it under that fact, and forgetting the
            # fact takes it (the review of d80df2d); a window whose fact is gone reaches her prompt no more
            rows = self.db.execute("SELECT id, text, replaced_at FROM fact_history WHERE COALESCE(why, 'changed') != 'merged' "
                                   "AND key IN (SELECT key FROM facts) ORDER BY replaced_at DESC, id DESC LIMIT 200").fetchall()
        scored = []
        for row_id, text, until in rows:
            found = stems(_unwrapped(text))
            score = sum(round(weight * 10) for s, weight in query.items() if s in found and s not in skip)
            if score >= 6:  # one of its words, or an everyday synonym ("job" for their "work")
                scored.append((-score, -until, -row_id, text, until))
        out: list[str] = []
        for _s, _u, _i, text, until in sorted(scored):
            line = WAS_LINE.format(day=date.fromtimestamp(until).isoformat(), text=text)
            if line in out:  # the same window twice: the next one may still fit
                continue
            if len(out) >= MAX_WAS or tokens(line) + 1 > room:
                break
            out.append(line)
            room -= tokens(line) + 1
        return out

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
