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

from . import backstop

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
CREATE TABLE IF NOT EXISTS care_turn_only (turn_id TEXT PRIMARY KEY); -- the flags that start no episode (flag_turn): ids only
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
FORGET_ASK_S = 300  # her question can be answered this long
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

    def split(self, text: str) -> list[str]:
        """The parts of `text` between the matches."""
        out, start = [], 0
        for m in self.finditer(text):
            out.append(text[start:m.start()])
            start = m.end()
        return [*out, text[start:]]

    def sub(self, repl: str, text: str) -> str:
        out, at = [], 0
        for m in self._p.finditer(straight(text)):
            out += [text[at:m.start()], repl]
            at = m.end()
        return "".join(out) + text[at:]


_SAID_WORDS = frozenset({"he", "his", "him", "they", "their", "them", "say", "said", "tell", "told"})
# What the learn call wraps his words in ("His mother's name is Linda", "He knows ...") says nothing he didn't
_LEARNED_WRAP = _SAID_WORDS | {"know", "name"}
CORE_KEYS = ("name", "home", "birthday", "work")
_WRAPPED = _Rule(r'^(?:They|He) said: "(.*)"$', re.S)


def _unwrapped(text: str) -> str:
    """A fact kept in his words without its wrapper: `They said: "I'm allergic to peanuts."` fits a message by what he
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
# Laughter, fillers and nods are small talk too: "lol yeah" and "Haha that's funny." are no note of their life
# (memory-max step 2: two thirds of the eval's small talk was kept). By their stems, as chunks_from reads them.
_SMALL_TALK = _SMALL_TALK | frozenset(stem(w) for w in """lol lmao haha hahaha ha heh hehe yeah yep yup yea nah nope mm
mmm hmm hmmm wow oh ah aw ugh funny alright goodnight anyway""".split())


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


_HE_LINE = _Rule(r"^(He|His)\b")
_HE_VERB = _Rule(r"^(He\s+(?:(?:really|also|still|often|always|usually|sometimes|just|currently|recently|never)\s+)*)([a-z]+(?:n't)?)\b(?!')", re.I)
_HE_WORD = _Rule(r"\b(he's|he|him|his|himself)\b(?!')", re.I)
_THEY_WORD = {"he's": "they're", "he": "they", "him": "them", "his": "their", "himself": "themself"}
_VERB_THEY = {"is": "are", "was": "were", "has": "have", "does": "do", "goes": "go", "isn": "aren", "hasn": "haven", "doesn": "don", "wasn": "weren"}
_IS_HIS = _Rule(r"^([A-Z][^\"]{0,60}? is )his (?=[a-z])")


_HE_TEMPLATES = (("He said he lives in or comes from ", "They said they live in or come from "), ("About his work, he said: ", "About their work, they said: "))


def they_line(text: str) -> str:
    """A line she wrote of the person before 2026-12-23, with the "he" she guessed taken out: "He lives in Leeds." is "They
    live in Leeds.", "Maya is his sister." is "Maya is their sister.". What they said, in quotation marks, stays as it is."""
    head, quote, rest = text.partition("\"")
    for old, new in _HE_TEMPLATES:
        if head.startswith(old):
            return new + text[len(old):]
    if (found := _IS_HIS.search(head)):
        return found.group(1) + "their " + text[found.end():]
    if not _HE_LINE.search(head):
        return text
    if (found := _HE_VERB.search(head)):
        verb = straight(found.group(2)).lower()
        if verb.endswith("n't"):
            verb = _VERB_THEY.get(verb[:-2], verb[:-2]) + "'t"
        elif verb in _VERB_THEY:
            verb = _VERB_THEY[verb]
        elif re.search(r"(?:ss|sh|ch|x|zz)es$", verb):
            verb = verb[:-2]
        elif verb.endswith("ies") and len(verb) > 4:
            verb = verb[:-3] + "y"
        elif verb.endswith("s") and not verb.endswith("ss"):
            verb = verb[:-1]
        head = head[:found.start(2)] + verb + head[found.end(2):]

    out, at = [], 0
    for found in _HE_WORD.finditer(head):
        word = _THEY_WORD[straight(found.group(1)).lower()]
        out += [head[at:found.start()], word[:1].upper() + word[1:] if found.group(1)[0].isupper() else word]
        at = found.end()
    line = "".join(out) + head[at:]
    for was, now in ((" they is ", " they are "), (" they was ", " they were "), (" they has ", " they have ")):
        line = line.replace(was, now)
    return line + quote + rest


def _key_for(text: str, prefix: str) -> str:
    return f"{prefix}:{hashlib.sha256(' '.join(sorted(stems(text))).encode()).hexdigest()[:16]}"


# The keys memory.py made before every rule read the marks straightened (cc219285) read each mark as a space: "You’re
# allergic." was {re, allergic}, it is {you're, allergic} now. A store from then is re-keyed once when it opens
# (MemoryStore._rekey_marks), so the next mention matches what it holds and "forget that" takes every copy. Lead, round 16.
_AS_SPACES = {mark: " " for mark in _MARKS}
_REKEYED = ("life", "diet", "asked", "likes", "learned")
_KEPT_WORDS = _Rule(r'(?:They|He) (?:said|asked you to remember): "(.*)"')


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
    ("the_nth", _Rule(r"\b(?:on|for|(?:moved|pushed|rescheduled|changed|shifted|shunted|slid|slipped|swapped|bumped|back|forward)\s+to)\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b", re.I)),
]
_NUMBERS = {"two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7}
_PAST = _Rule(r"\b(was|were|went|had|did|yesterday|last|ago)\b", re.I)
_NOT_DAY = _Rule(r"\b(?:not|isn'?t|wasn'?t|instead of|rather than)\s+(?:on\s+|this\s+|next\s+)?$", re.I)
# "The boiler man can't do Monday, he's coming Wednesday instead.", "moved from Thursday to Monday": the day he can't, or
# it moved from, is not its day, when another is named
_CANT_DAY = _Rule(r"\b(?:can'?t|cannot|couldn'?t|won'?t)\s+(?:(?:do|make|come|be|manage|get|have|fit)\s+)?(?:\w+\s+)?(?:on\s+|this\s+|next\s+)?$|"
                  r"\b(?:mov|push|shift|switch|swap|chang|bump|reschedul|brought|put)\w*\b[^.!?]*?\bfrom\s+(?:the\s+|this\s+|next\s+)?$", re.I)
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
    patterns = [(k, p, False) for k, p in _DATE_PATTERNS]
    if any(_CANT_DAY.search(text[:m.start()]) for _k, p in _DATE_PATTERNS for m in p.finditer(text)):
        patterns = [(k, p, True) for k, p in _DATE_PATTERNS] + patterns  # another day than the one they can't, if there is one
    for kind, pattern, can in patterns:
        # "It's Friday now, not Thursday": the day it is not is not its day
        m = next((m for m in pattern.finditer(text) if not _NOT_DAY.search(text[:m.start()])
                  and not (can and _CANT_DAY.search(text[:m.start()]))), None)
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


# Days a routine falls on, not one event ("every Monday", "on Tuesdays", "Tuesday and Thursday evenings"): week-sim S4,
# "I'm switching the gym to Tuesday and Thursday evenings at 7." was an event on Tuesday that "Tuesday's gym is off
# this week" then called off
_DAY_NAME = r"(?:mon|tues|wednes|thurs|fri|satur|sun)day"
_ROUTINE_DAYS = _Rule(rf"\b(?:every|each)\s+(?:other\s+)?{_DAY_NAME}\b|\b{_DAY_NAME}s\b|"
                      rf"\b{_DAY_NAME}\s+(?:and|&)\s+{_DAY_NAME}\s+(?:mornings|evenings|nights|afternoons|lunchtimes)\b", re.I)


def event_day(text: str, said: date) -> Optional[date]:
    """`event_date`, less a day that is the day he said it and no plan ("My brain is mush today"), and less the days
    of a routine (`_ROUTINE_DAYS`)."""
    if _ROUTINE_DAYS.search(text):
        return None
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
    say: tuple[str, ...] = ()  # her whole answer, when it is what she knows and nothing else (knows.spoken): her mind is not asked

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
    """A fact's own words, without the 'They said: "..."' around them, for telling one line from another."""
    m = re.fullmatch(r'(?:They|He) said: "(.*)"', text or "", re.S)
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
_CHANGE = _Rule(r"\b(moved|changed?|changing|switched?|switching|quit|resigned|no longer|any ?more|anymore|instead|actually|used to|"
                     r"from now on|sold|broke up|split up|cancell?ed|postponed|rescheduled|brought forward|put back|"
                     r"(?:shunted|slid|slipped)(?:\s+\S+){0,2}?\s+(?:to|back|forward|till|until)|rearranged|put(?:\s+\S+){1,4}?\s+back\s+to|(?:pushed|shifted|swapped|bumped(?!\s+into))(?:\s+\S+){0,4}?\s+(?:to|back|forward|till|until)|"
                     r"(?:i|we)(?:\s?'?ve|\s+have)?\s+(?:\w+ly\s+)?stopped\s+(?!work)\w+ing|not .{0,20} any ?more)\b", re.I)
# He is out of something he planned ("I'm out of the 10k", "the dinner's off", "I can't make it on Saturday"): the
# event is over before it happened (week run 47288326401: "Am I running today?" got "You are. The Riverside 10k.").
_CANCEL = _Rule(r"\b(?:(?:i\s?'?m|i am|we'?re|we are)\s+(?:out of|not (?:going|doing|running|racing|coming|playing))|"
                     r"pull(?:ed|ing)? out of|drop(?:ped|ping)? out of|call(?:ed|ing)? off|cancell?(?:ed|ing)|"
                     r"(?:is|was|'s) off\b(?!\s+(?:to|out|home|work|sick|somewhere|travelling|traveling|on\s+(?:an?|the|his|her|their|my|our|holiday|honeymoon|tour|leave))\b)|isn'?t happening|not happening|"
                     r"can'?t (?:make it|go|do it|run|race|come|play)|won'?t be (?:going|doing|running|racing|coming|able))\b", re.I)
_CANCEL_WORDS = frozenset(stem(w) for w in "out pulled pull dropped drop called call off cancelled canceled cancel can't "
                          "cannot won't make able going doing coming happening isn't not".split())
# What else says an older thing of theirs is no longer so (memory-max step 4), read only in their own words:
# - they moved house ("We moved! We're now on Hawthorn Road."): what they said of where they live closes; only a move
#   of home: "moved" ends there or goes on to a home or a place, and what they said names one ("I moved jobs", "We moved
#   offices", "I moved to the night shift", "We moved Mum into a care home" close nothing; review-67);
# - they finished something they were in the middle of ("I finished Dune"): what said they were doing it closes, when
#   the thing finished is the thing in progress, not a word they share ("Finished work early" is not the invoices);
# - they put a day right ("Not Saturday, it's Friday next week."): the newest event to come on the day they took back,
#   and about what they speak of, moves to the day they meant ("Work drinks are Thursday, not Saturday" leaves
#   Saturday's recital alone); with nothing named ("No wait, Tuesday, not Thursday."), only the one said just before.
_MOVED_HOUSE = _Rule(r"\b(?:i|we)(?:\s?'?ve|\s+have|'d|\s+had)?\s+(?:just\s+|finally\s+|now\s+)?moved\b"
                     r"(?=\s*(?:[.!,;]|$|house\b|home\b|flats?\b|out\b|in\b(?!\s+(?:with\s+)?(?:january|february|march|"
                     r"april|may|june|july|august|september|october|november|december)\b)|to\b|into\b|back\b|away\b|"
                     r"(?:last|this)\s+(?:week|month|weekend)\b))", re.I)
_HOME_WORDS = _Rule(r"\b(?:house|home|flat|cottage|apartment|bungalow|road|street|lane|avenue|row|terrace|crescent|"
                    r"close|drive|grove|gardens|square|place|address|village|estate)\b", re.I)
# a move to a named place ("We've moved to Whitby."), not to a day or a month
_HOME_PLACE = _Rule(r"\b(?:[Mm]oved|[Nn]ow)\s+(?:to|into|in)\s+(?!(?:The|A|An|Monday|Tuesday|Wednesday|Thursday|Friday|"
                    r"Saturday|Sunday|January|February|March|April|May|June|July|August|September|October|November|"
                    r"December)\b)[A-Z]")
_NOT_HOME = _Rule(r"\b(?:care home|nursing home|office|desk|shift|job|team|school|class|department|ward)s?\b", re.I)
_WHERE_THEY_LIVE = _Rule(r"\b(?:i|we|they)\s+live\b|\bhe\s+lives\b|\bhome\s+is\b|\b(?:our|my)\s+(?:house|flat|home|place|apartment)\s+is\b", re.I)
# Something due by a day ("Odalys wants the poster by Thursday.", "The report is due Friday."): done, it is over too
_DUE = _Rule(r"\b(?:due|deadline|by (?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tonight|the end|"
             r"end of|next|this))\b", re.I)
def _due_thing(text: str) -> str:
    """The stem of the word that names what is due, just before its day ("...wants the poster by Thursday.": poster;
    "The report is due Friday.": report); "" when nothing is due."""
    m = _DUE.search(text)
    if m is None:
        return ""
    before = [stem(w) for w in re.findall(r"[a-z0-9']+", straight(text[:m.start()]).lower())
              if w not in _STOP and len(w) > 1 and w not in ("is", "are", "be", "been")]
    return before[-1] if before else ""


def _just_the(named: list[str], text: str) -> bool:
    """What is due in `text` is just "the poster" (no word of its own), and "The harbour poster is done." finished one."""
    return _due_thing(text) == named[-1] and any(stem(m.group(1).lower()) == named[-1] for m in _JUST_THE.finditer(text))


_JUST_THE = _Rule(r"\b(?:the|my|our|that)\s+([\w'-]+)", re.I)
# A dislike turned round ("Actually, cilantro is fine.", "I like olives now."): what they disliked is closed (week-sim S4)
_LIKE_NOW = _Rule(r"\b(?:i\s+)?(?:actually\s+)?(?:like|love|don'?t mind|quite like|enjoy)\s+((?:[\w'-]+\s+){0,2}?[\w'-]+)"
                  r"\s+(?:now|these days|after all)\b|\b((?:[\w'-]+\s+){0,2}?[\w'-]+)\s+(?:is|are)\s+(?:actually\s+)?"
                  r"(?:fine|okay|ok|alright|all right|great)\b", re.I)
_TURNED = _Rule(r"\b(?:now|actually|after all|any ?more|grown out|turns out|changed my mind|these days)\b", re.I)
# "it" they like now is the thing they disliked, when the message names it; that ends where the thing does
_IT_OR_THEM = _Rule(r"^(?:it|them|that|those|this)$", re.I)
_DISLIKED_WHAT = _Rule(r"[.,;:!?\"]|\s+(?:because|but|and|so|when|since|it|they|in|on|with|at|for|any\s?more)\b", re.I)
# The other way about ("I've gone off jazz.", "I don't like jazz any more.", "Actually I hate jazz now.", "I used to like
# jazz, now I can't stand it."): what they liked is closed. "you": the same words turned to them (knows.py).
_A_THING = r"((?:[\w'-]+\s+){0,2}?[\w'-]+)"
_TASTE_ADV = r"(?:\s+(?:really|just|also|actually|totally|completely|honestly|even|quite|so))*"
_GONE_OFF = _Rule(
    r"(?:^|\b(?:i|you)(?:'ve|\s+have)?" + _TASTE_ADV + r"\s+)(?:gone|went)" + _TASTE_ADV + r"\s+off\s+(?!(?:to|in|on|at|for|with|and|sick|work|home|today|the\s+rails)\b)"
    + _A_THING + r"(?=\s*(?:[.,;!?]|$|\s(?:now|lately|these|since|a\s+bit|completely|recently|and|but|so)\b))"
    r"|\b(?:i|you)" + _TASTE_ADV + r"\s+(?:don'?t|do\s+not|can'?t)" + _TASTE_ADV + r"\s+(?:like|love|enjoy|fancy|stand|care\s+for)\s+" + _A_THING + r"\s+(?:any\s?more|these\s+days|now)\b"
    r"|\b(?:i|you)\s+no\s+longer\s+(?:like|love|enjoy|fancy|care\s+for)\s+" + _A_THING + r"(?=\s*(?:[.,;!?]|$))"
    r"|\b(?:i|you)" + _TASTE_ADV + r"\s+(?:hate|dislike|loathe|can'?t\s+(?:stand|bear))\s+" + _A_THING + r"\s+(?:now|these\s+days)\b"
    r"|\bnow\s+(?:i|you)" + _TASTE_ADV + r"\s+(?:hate|dislike|loathe|can'?t\s+(?:stand|bear))\s+" + _A_THING + r"(?=\s*(?:[.,;!?]|$))"
    r"|\b(?:i|you)\s+used\s+to\s+(?:really\s+)?(?:like|love|enjoy|adore)\s+" + _A_THING + r"(?=\s*(?:[.!]|$|,?\s+but\s+(?:not|i\s+don'?t|you\s+don'?t)\b))", re.I)
_DISLIKED = _Rule(r"\b(?:hate|hates|can'?t stand|don'?t like|do not like|dislike|loathe|can'?t bear|not a fan of)\b", re.I)
_DONE_WORDS = frozenset(stem(w) for w in "finished done completed next up now".split())
# Words that never name the thing finished or in progress ("Finished work early today.", "working through ... at work")
_NOT_A_THING = frozenset(stem(w) for w in "work job shift day today tonight morning afternoon evening week early late "
                         "finally just all it that this them everything bit lot little at last".split())
_DOING_OBJECT = _Rule(r"\b(?:halfway|half way|reading|working through|working on|busy with|in the middle of|partway|part way)\s+"
                      r"(?:through\s+|into\s+)?([^.!?]+)", re.I)
# What a day put right says besides the days: these name nothing ("Not Saturday, sorry, it's Friday.", "No wait, ...")
_PUT_RIGHT_WORDS = frozenset(stem(w) for w in "sorry wait actually oops no mean meant bad typo scratch that it's is "
                             "it was i".split())
_DAYS_RX = r"(monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?"
_TAKEN_BACK_DAY = _Rule(r"(?:\bnot|\b(?:is|was)n'?t)\s+(?:on\s+)?" + _DAYS_RX + r"\b", re.I)
# What a change names as the thing changed, after its verb ("moved the poster review to", "switching the gym to",
# "quit coffee", "rescheduled the MOT for"): the old fact it closes or moves must name all of it (week-sim S2: "Odalys
# moved the poster review to tomorrow morning." moved "...wants the Harbor Festival poster by Thursday.").
_CHANGE_OBJECT = _Rule(r"\b(?:moved|moving|pushed|pushing|rescheduled|rescheduling|switch(?:ed|ing)?|chang(?:ed|ing)|"
                       r"shift(?:ed|ing)?|swapp(?:ed|ing)|bump(?:ed|ing)|quit|quitting|stopped|gave up|giving up)\s+"
                       r"(?:(?:going\s+to|doing|playing)\s+(?:the\s+|my\s+)?)?(?!(?:to|back|forward|into|in|out|on|over|up|off|house|home|away|it|them|that|this)\b)"
                       r"((?:[\w'-]+\s+){0,3}?[\w'-]+?)\s*(?:\b(?:to|back|forward|till|until|for|from|on|in|at|and)\b|[.,!;?]|$)", re.I)
_CHANGE_WORDS = frozenset(stem(w) for w in "moved move change changed changing switch switched switching quit resigned longer anymore instead "
                          "actually used sold broke split cancelled canceled postponed now pushed rescheduled brought "
                          "forward shifted swapped bumped stopped shunted slid slipped rearranged".split())
# What takes a new day for good, named before it ("Swimming's Mondays and Fridays from now on.")
# Someone who moved to a place or out of one: one word shared with a date of theirs ("Ottoline's birthday") is no change of it
_MOVED_AWAY = _Rule(r"\bmoved\s+(?:out|in|into|house|home|away)\b|\b[Mm]oved\s+to\s+(?!(?:The|A|An|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday|January|February|March|April|May|June|July|August|September|October|November|December|Christmas|Easter)\b)[A-Z]")
# A question about all she has of something: a habit that is over is one of the things to say, not the answer alone
_BROAD = _Rule(r"\babout\b", re.I)
# What moved, named before its verb ("Aunt Jo says the funeral's moved to Saturday"): only to a day or a time, so
# someone who moved to a town closes nothing said of them
_CHANGE_SUBJECT = _Rule(r"(?:^|[.,:;]\s*|\b(?:the|my|our|her|his|their|\w+'s)\s+)((?:[\w-]+\s+){0,3}?[\w-]+?)(?:'s|\s+(?:is|has|have|was|were|are|had|got))?(?:\s+(?:been|got|being))?\s+"
                    r"(?:moved|shunted|pushed|put\s+back|brought\s+forward|bumped|rescheduled|rearranged|shifted|slid|slipped|postponed|delayed|swapped)\b"
                    r"(?=(?:\s+\S+){0,3}?\s+(?:to|till|until|for)\s+(?:the\s+|next\s+|this\s+|half\s+|about\s+)?(?:\d|(?:mon|tues|wednes|thurs|fri|satur|sun)day|"
                    r"tomorrow|tonight|week|month|noon|midday|january|february|march|april|may|june|july|august|september|october|november|december))", re.I)
# A later note that says something is not as it was: beside an older one that answers a question as well, it is the answer
# (`_outdated`). Read at recall only, so a wrong guess hides a line from one answer and loses no note.
_NEWS = _Rule(r"\b(?:now|nowadays|these days|instead|any ?more|from now on|no longer|sorry|actually|moved|shunted|slid|slipped|shifted|bump(?:ed)?(?!\s+into)|pushed|"
                    r"put(?:\s+\S+){0,4}?\s+back|brought(?:\s+\S+){0,4}?\s+forward|rearranged|rescheduled|swapped|changed|switched|postponed|delayed|won'?t|can only|"
                    r"can wait|ha(?:s|ve) to be|not (?:till|until)|giv(?:en|ing) up|gave up|stopped|quit|finished|gone off|went off)\b", re.I)
_OVER = _Rule(r"\b(?:any ?more|no longer|gave up|given up|giving up|stopped|quit|finished|gone off|went off|switched|swapped|changed|instead|now|nowadays|these days|from now on)\b", re.I)  # and without a day in it: a habit or a taste
_NOW_ON = _Rule(r"^(?:(?:so|and|right|ok(?:ay)?|oh|well)[,.]?\s+)*((?:[\w-]+\s+){0,3}?[\w-]+)(?:\s?'s|\s+is|\s+are)\s+(?:on\s+)?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)s?\b.*\b(?:now|from now on|these days)\b", re.I)


# "I used to hate piano lessons." turns a taste round, not the lessons they have
_USED_TO_FEEL = _Rule(r"\bused\s+to\s+(?:really\s+)?(?:hate|love|like|dread|enjoy|dislike)\b", re.I)
# Someone who comes another day than the one they can't: an event moved, not called off
_COMES_ANOTHER_DAY = _Rule(r"\b(?:he|she|it|they)(?:\s?'(?:s|re|ll)|\s+(?:is|are|will))\s+(?:now\s+)?(?:be\s+)?(?:coming|come|on|doing|do)\b", re.I)
# The parts of a sentence, for the day that still stands beside what they called off
_PARTS = _Rule(r"[,;:]\s+|\s+-+\s+|\s+(?:but|so|and)\s+", re.I)


def _values(text: str) -> set[str]:
    """The days, months and numbers a sentence names: what a correction changes ("Tuesdays" to "Thursday", "the 15th"
    to "the 22nd")."""
    return {stem(w) for w in re.findall(r"[a-z0-9]+", text.lower())
            if w.rstrip("s") in _WEEKDAYS or w in _MONTHS or w.isdigit() or re.fullmatch(r"[0-9]+(?:st|nd|rd|th)", w)}


def _statements(text: str) -> str:
    """His words without his questions."""
    return " ".join(s for s in _sentences(text) if not s.endswith("?"))


def _sentences(text: str) -> list[str]:
    # a dot between two digits ends none: "Monday at 3.30." is one sentence, and her note says 3.30, not "3. 30" (S1)
    return [s.strip() for s in re.findall(r"(?:[^.!?]|(?<=[0-9])\.(?=[0-9]))+[.!?]*", one_line(text, 1200)) if s.strip()]


# ------------------------------------------------------------------------------ what really changed, and whose (review-67 B)
# A change they only thought of, denied or nearly made changes nothing: "I haven't moved my physio.", "I nearly
# cancelled the lesson.", "I'd never quit choir.", "They wanted to move my eye test". `_really` blanks it before a
# change is read. The words between are few and hold no other thing said ("I haven't told you I quit").
_FEW = (r"(?:\s+(?!(?:and|but|so|because|then|tell|told|said|say|mention(?:ed)?|it'?s|monday|tuesday|wednesday|thursday|friday|"
        r"saturday|sunday)\b)[\w']+)")
_ACT_OF_CHANGE = (
    r"(?:mov(?:ed?|ing)|chang(?:ed?|ing)|switch(?:ed|ing)?|quit(?:ting)?|resign(?:ed|ing)?|stop(?:ped|ping)?|cancel(?:l?ed|l?ing)?|"
    r"call(?:ed|ing)?(?:\s+it)?\s+off|postpon(?:ed?|ing)|reschedul(?:ed?|ing)|push(?:ed|ing)?|shift(?:ed|ing)?|swap(?:ped|ping)?|"
    r"sold|sell(?:ing)?|pull(?:ed|ing)?\s+out|drop(?:ped|ping)?\s+out|g(?:ave|ive|iving|iven)\s+up|(?:is|was)\s+off)\b")
_NOT_REALLY = _Rule(
    r"\b(?:(?:(?:has|have|had|do|does|did|is|are|was|were|ca|wo|could|would|should|must|might)n'?t|not|never|nearly|almost|might|could|would|should|considered|considering|tempted|want(?:s|ed)?|about\s+to|tried|"
    r"trying|threatened|offered)" + _FEW + r"{0,3}?|(?:wish(?:ed)?|thought|think|thinking|hop(?:e|es|ed|ing)|dream(?:t|ed|ing)?|imagin(?:e|ed|ing)|"
    r"worried|afraid|nightmares?|jok(?:e|ed|ing)|pretend(?:ed|ing)?|rumou?rs?)" + _FEW + r"{0,6}?)\s+" + _ACT_OF_CHANGE
    + r"|\b(?:want(?:s|ed)?|asked|offered|suggested|tempted|could|hop(?:ed|ing)|wish(?:ed)?)\b[^.!?;]*?\binstead\b", re.I)
# They say it is another one that changed: "Not the one I'm going to", "Nothing like that from ours.", "Mine's still on."
_NOT_THIS_ONE = _Rule(r"\bnot\s+(?:the\s+\w+\s+one|the\s+one\s+(?:i|we)(?:\s?'?(?:m|re|ve)|\s+(?:am|are|have))|mine|ours)\b|"
                      r"\b(?:mine|ours)(?:\s?'?s|\s+is|\s+are)\s+still\b|\bnothing\s+like\s+that\b|\bbut\s+(?:mine|ours)\b", re.I)
_THEIR_THING = _Rule(r"\b" + _ACT_OF_CHANGE + r"\s+(?:his|her|their)\b", re.I)
# Someone else's opinion ("Dad thinks coriander is fine.") turns none of their own dislikes round
# Taken back in the same message: "it's still Friday", "put it back to Saturday" (the day it has), and "it's going ahead"
_STILL_DAY = _Rule(r"\b(?:still|back\s+to|stay(?:s|ing)?)\s+(?:on\s+|this\s+)?" + _DAYS_RX + r"\b", re.I)
_STILL_ON = _Rule(r"\b(?:it|he|she|they|we|i|that)(?:\s?'?(?:s|re|m)|\s+(?:is|are|am))\s+(?:still|definitely)\s+(?:on|happening)\b(?!\s+(?:the|my|our|" + _DAYS_RX + r"))|"
                  r"\bgoing\s+ahead\b", re.I)
# Heard, and not so: "...got pushed back, but I asked and it's not true"
_NOT_TRUE = _Rule(r"\bfalse\s+alarm\b|\bturned\s+out\s+to\s+be\s+(?:nonsense|rubbish|wrong|a\s+joke|untrue|not\s+true)\b|"
                  r"\b(?:it|that)(?:\s?'?s\s+not|\s+is\s+not|\s+isn'?t|\s+wasn'?t)\s+true\b|\b(?:it|that)(?:\s?'?s|\s+is|\s+was)\s+fake\b", re.I)
_ANOTHERS_VIEW = _Rule(r"\b(?:thinks|says|said|reckons|finds|believes|likes|loves|enjoys)\b", re.I)
# Only if something else happens ("If it snows the concert is cancelled.", "It's cancelled if it rains."): not so yet
_IF = _Rule(r"^(?:(?:so|and|but|well|oh|maybe|even)[,.]?\s+)*(?:if|unless|when|once|until)\b|"
            r"\b(?:if|unless)\s+(?:i|we|it|they|he|she|the|there)\b", re.I)
# A home or a job they only suppose ("If I moved to Leeds I'd miss the moors."), or never took
_SUPPOSED = _Rule(r"\b(?:if|wish|unless|suppose|imagine|dreamt|dreamed|nearly|almost|never)\b", re.I)
_TOKEN = _Rule(r"[A-Za-z0-9'-]+")
_ACTS = _Rule(  # what someone does about their own life or their own going: said of someone else, it changes nothing of theirs
    r"\b(?:pull(?:ed|ing)?\s+out|drop(?:ped|ping)?\s+out|can'?t\s+(?:make|go|do\s+it|run|race|come|play)|"
    r"won'?t\s+be\s+(?:going|doing|running|racing|coming|able)|(?:out\s+of|not\s+(?:going|doing|running|racing|coming|playing))|"
    r"quit(?:ting)?|g(?:ave|iving|iven)\s+up|stopped|stopping|switch(?:ed|ing)|swapp(?:ed|ing)|chang(?:ed|ing)|resigned|sold|"
    r"no\s+longer|used\s+to|finish(?:ed|ing)|completed)\b", re.I)
# Another one than theirs: "last year's bake sale", "the rival bake sale", "the show last month was cancelled", "a
# different street"; not another day for the same one ("it's a different day now")
_OTHER_ONE = _Rule(r"\b(?:last\s+(?:year|month|week|summer|winter|time)'s|next\s+(?:year|month|door)'s|last\s+(?:year|month|week|summer|winter|time)\s+(?:got|was|were|had)|different(?!\s+(?:day|date|time|week|place|venue|room)s?\b)|"
                   r"other|another(?!\s+one)|rival|else's)\b", re.I)
_IS_DOING = _Rule(r"^(?:my\s+)?([\w-]+?)(?:'s|\s+(?:is|has|can'?t|goes|comes))\s+\w", re.I)
_OURS = _Rule(r"\b(?:i|me|my|we|us|our)\b", re.I)
_CLAUSE_MARK = _Rule(r"[,;:]\s+|\s+-+\s+", re.I)
_CHANGES_A_DAY = _Rule(r"^(?:switch|swapp|chang)", re.I)
_KIN = frozenset(_RELATIONS) - {"doctor", "therapist", "coach", "teacher", "landlord", "team lead", "best friend"} | {
    "parents", "parent", "grandparents", "kids", "kid", "sisters", "brothers", "mate", "in-laws", "baby"}
# Whose a thing is without a mark for it: "the kids lesson", "the boys final"
_GROUPS = frozenset("kids boys girls children men women mens womens ladies lads juniors under-tens seniors".split())
_KIN |= _GROUPS
_A_WEEKDAY = _Rule(r"\b" + _DAYS_RX + r"\b", re.I)
_SOME = frozenset("someone somebody one two three four some half most people everyone everybody nobody another".split())
_OTHERS = frozenset("he she everyone everybody someone somebody nobody".split())
_THEIR_OWN = frozenset("i we i've we've i'm we're ive im".split())
_HELPERS = frozenset("has have had is are was were been being just finally now also already really actually suddenly even both all "
                     "sadly apparently probably".split())
# Words that open a sentence with a capital and are nobody ("Work's party", "Swimming's Mondays now")
_NOBODY = frozenset(w.lower() for w in _NOT_A_NAME) | frozenset(_WEEKDAYS + _MONTHS) | frozenset(d + "s" for d in _WEEKDAYS) | frozenset(
    "work school uni college church football swimming choir gym yoga dinner lunch breakfast tea today tonight tomorrow yesterday "
    "what who where when how here there it one next last some any no if once then these those his her he she they we you i".split())
# After "Mum's", these say she does or is something, not that something is hers ("Ana's moved dinner", "Dad's not in")
_NOT_HERS = frozenset("a an the not been being is was on at in to for of with from off out my our your his her their going coming "
                      "having got just finally now also already really and but or so that this i we he she they it".split()) | {
                          "moved", "cancelled", "canceled", "pushed", "changed", "switched", "swapped", "rescheduled", "postponed",
                          "shifted", "finished", "done", "quit", "stopped", "pulled", "dropped", "given", "brought", "put", "called"}


_HERS = _Rule(r"\b(?:his|her|their)\b", re.I)
_HAS_HERS = _Rule(r"^\s+\w+\s+(?:his|her|their)\b", re.I)


# What happened last year changes nothing now ("Last year I gave up choir after a week.")
_LAST_YEAR = _Rule(r"(?<!since )\blast\s+(?:year|spring|summer|autumn|winter)\b", re.I)


def _really(text: str) -> str:
    """`text` without the changes in it that did not happen; "" when all of it hangs on an "if" or was last year's."""
    text = straight(text)
    return "" if _IF.search(text) or _LAST_YEAR.search(text) else _NOT_REALLY.sub(" ", text)


def _day_called_off(text: str, said: date) -> Optional[str]:
    """The day named beside what they call off ("The concert on Saturday has been cancelled"), or None. "Today" may be
    the day they called it off, so it is none unless its weekday is said."""
    part = next((p for p in _PARTS.split(text) if _CANCEL.search(p)), "")
    day = event_date(part, said)
    return None if day is None or (day == said and not _A_WEEKDAY.search(part)) else day.isoformat()


def _person_word(word: str, first: bool, known: Iterable[str] = ()) -> bool:
    """Whether a word is someone in their life: kin, someone she knows of, or a capitalised name."""
    low = word.lower()
    if low in _KIN or low in known:
        return True
    if not word[:1].isupper() or low in _NOBODY or not word[:1].isalpha():
        return False
    return not first or _folded(low) in _given_names() or low not in _STOP


def _owners(text: str, about: Iterable[str], known: Iterable[str] = ()) -> set[str]:
    """Whose the thing is that `about` (stems) names in `text`: "mine" ("my physio"), "~" ("his haircut"), or the word
    for its owner ("Dad's haircut": dad; "Mum's got the dentist": mum; "her parents' evening": her parents). Empty when it
    does not say ("the dentist")."""
    about = set(about)
    found: set[str] = set()
    for sentence in _sentences(straight(text)):
        toks = [m.group(0) for m in _TOKEN.finditer(sentence)]
        low = [t.lower() for t in toks]
        for i, w in enumerate(low):
            near = low[i + 1:i + 4]
            held = False
            for j, n in enumerate(near):
                if n.endswith("'s") or n.endswith("s'") or n in _NOT_HERS or n.rstrip("s") in _WEEKDAYS:
                    held = stem(n[:-2] if n.endswith("'s") else n) in about and j > 0 and n.endswith("'s")
                    break
                if stem(n) in about:
                    held = True
                    break
            if near and (near[0].endswith("'s") and stem(near[0][:-2]) in about
                         or near[0].endswith("s'") and {stem(near[0]), stem(near[0][:-1])} & about):
                held = True  # "my physio's been moved", "its parents' evening"
            if w in ("my", "our"):
                if held:
                    found.add("mine")
            elif w in ("his", "her", "their", "your", "its"):
                if held:
                    found.add("~")
            elif w in _GROUPS:
                if near and stem(near[0]) in about:
                    found.add(stem(w))
            elif w.endswith("'s") or w.endswith("s'"):
                who = toks[i][:-2] if w.endswith("'s") else toks[i][:-1]
                if not _person_word(who, i == 0, known):
                    continue
                if held:
                    before = low[i - 1] if i else ""
                    found.add(f"{'~ ' if before in ('his', 'her', 'their', 'your') else ''}{stem(who.lower())}")
            if (w in ("has", "'s") or w.endswith("'s")) and i + 1 < len(low):  # "Mum has the dentist", "Dad's got his ..."
                who = toks[i][:-2] if w.endswith("'s") else toks[i - 1] if i else ""
                rest = low[i + 1:i + 6]
                if who and (w == "has" or rest[0] in ("got", "having", "at", "seeing")) \
                        and _person_word(who, (i if w != "has" else i - 1) == 0, known) \
                        and not {"me", "us", "our", "my"} & set(low) and not set(rest) & {"moved", "cancelled", "pushed", "changed"} \
                        and any(stem(n) in about for n in rest):
                    found.add(stem(who.lower()))
    return found


def _someone(text: str, known: Iterable[str] = (), hers: bool = False) -> set[str]:
    """The people `text` names, by their stems. A capital that only opens a sentence is a name when it is on the list of
    given names, or does something with a thing of its own ("Imogen moved her visit"; not "Pilates is on Friday").
    `hers`: only who is named before a "his", "her" or "their" in the same sentence, so whose that is."""
    found = set()
    for sentence in _sentences(straight(text)):
        until = len(sentence)
        if hers:
            pronoun = _HERS.search(sentence)
            until = pronoun.start() if pronoun else 0
        for i, m in enumerate(_TOKEN.finditer(sentence)):
            if m.start() >= until:
                break
            word = m.group(0)[:-2] if m.group(0).endswith("'s") else m.group(0)
            low = word.lower()
            if hers and word != m.group(0) and (of := _TOKEN.search(sentence[m.end():])) and of.group(0).lower() in _KIN:
                continue  # "Grandad's friend has cancelled his trip": the friend's
            if low in _KIN or low in known or (word[:1].isupper() and low not in _NOBODY and (
                    i or _folded(low) in _given_names() or _HAS_HERS.search(sentence[m.end():]))):
                found.add(stem(low))
    return found


def _mentions(text: str, who: str) -> bool:
    held = stems(text) | {stem(w) for w in re.findall(r"[a-z]+", straight(text).lower())}
    return who in held or bool(SYNONYMS.get(who, set()) & held)


# "60 quid a month into savings from now on" is not of the "312 quid" a saw cost: how much of it is not what it is about
_MEASURES = stems("quid pound pounds euro euros dollar dollars penny pence half hour hours minute minutes second seconds mile miles metre metres kilo kilos gram grams pint pints percent "
                  "dozen couple hundred thousand")


def _differ(was: set[str], now: set[str]) -> bool:
    """Whether two notes give another day, or another number: "thursdays" and "25 metres" are two kinds of thing."""
    days, later = ({v for v in of if not v.isdigit()} for of in (was, now))
    return bool((days and later and days != later) or (was - days and now - later and was - days != now - later))


def _another(new: str, old: Fact, known: Iterable[str] = ()) -> bool:
    """Whether `new` speaks of someone else's thing, and `old` is not that someone's: "Mum's dentist is not Saturday" is
    not "The dentist is on Saturday.", nor "My haircut" Dad's; or of what someone else did about their own life
    ("Imogen gave up oat milk.")."""
    said = straight(old.text)
    if old.kind in ("learned", "core"):  # her notes call the person "they" (once "he")
        said = re.sub(r"^(?:he|they)\b", "I", re.sub(r"\b(?:his|their)\b", "my", said, flags=re.I), flags=re.I)
    about = stems(new) & stems(said)
    mine, theirs = _owners(new, about, known), _owners(said, about, known)
    for who in mine - {"mine"}:
        if who == "~" and (named := _someone(new, known, hers=True)):  # "Imogen moved her visit": hers is Imogen's
            if not any(_mentions(said, n) for n in named):
                return True
        elif who == "~":
            if not (theirs - {"mine"}) and not _someone(said, known):
                return True
        elif who.startswith("~ "):
            if who not in theirs:
                return True
        elif not _mentions(said, who):
            return True
    if "mine" in mine and theirs - {"mine"} and not (mine & theirs):
        return True
    if _OTHER_ONE.search(straight(new)) and not _OTHER_ONE.search(said):
        return True
    doer = _IS_DOING.search(straight(new)) if _TAKEN_BACK_DAY.search(new) else None  # "Corin is seeing her on Friday, not Thursday."
    if doer and _person_word(doer.group(1), True, known) and not _OURS.search(straight(new)[doer.end(1):]) \
            and not _mentions(said, stem(doer.group(1).lower())):
        return True
    if _THEIR_THING.search(straight(new)):  # "Nadia cancelled her flight to Oslo."
        named = _someone(new, known, hers=True)
        if named and not any(_mentions(said, n) for n in named):
            return True
    for sentence in _sentences(straight(new)):
        for m in [*_ACTS.finditer(sentence), *_MOVED_AWAY.finditer(sentence)]:
            opening = [t.group(0) for t in _TOKEN.finditer(sentence)][:1]
            before = [t.group(0) for t in _TOKEN.finditer(_CLAUSE_MARK.split(sentence[:m.start()])[-1])]
            while before and (before[-1].lower() in _HELPERS or before[-1].lower().endswith("ly")):
                before.pop()
            if len(before) > 1 and before[-1].lower() == "to" and before[-2].lower() in ("had", "decided"):
                before = before[:-2]  # "I've had to pull out", "I decided to quit"; "I'd have to drop out" is no such thing
                while before and before[-1].lower() in _HELPERS:
                    before.pop()
            if before and before[-1].lower() in ("and", "but", "so", "then"):
                before = opening  # "I hurt my knee and dropped out": whoever the sentence opens with
                if before and not (before[0].lower() in _OTHERS or _person_word(before[0], True, known)):
                    continue
            if not before or before[-1].lower() in _THEIR_OWN:
                continue
            if before[0].lower() in _SOME:
                return True  # "someone in my cooking class quit tonight"
            who = before[-1][:-2] if before[-1].lower().endswith("'s") else before[-1]
            if old.event_on and _CHANGES_A_DAY.search(m.group(0)):
                continue  # who changed the day of an event is only who moved it
            if who.lower() in _OTHERS:
                if not _someone(said, known):
                    return True
            elif (not _CHANGES_A_DAY.search(m.group(0)) or _person_word(who, len(before) == 1, known)) and not _mentions(said, stem(who.lower())):
                return True
    return False


# What is finished is said of all of it, by them, at the start of a clause ("I finished Dune", "Finally finished Saltmarsh
# Letters.", "The poster is done."): anything else before it ("nearly", "haven't", "Ferg", "I thought") is no finish.
_IN_PROGRESS = _Rule(r"\b(?:i\s?'?m|i\s+am|we\s?'?re|we\s+are)\s+(?:\w+ly\s+|still\s+)?\w+ing\b", re.I)
_NOW_WORDS = _Rule(r"\b(?:now|nowadays|these\s+days)\b", re.I)
_FINISH_WORD = _Rule(r"\bfinished\b", re.I)
_LEAD_IN = (r"^(?:(?:so|and|but|then|well|oh|right|anyway|hey|yay|phew|hooray|yes|yeah|ok(?:ay)?|amika|today|yesterday|last\s+night|"
            r"this\s+(?:morning|afternoon|evening)|guess\s+what|good\s+news)\b[\s,.!:;-]*)*")
_ADVERBS = r"(?:(?:just|finally|now|already|actually|totally|completely|at\s+last|both|all|officially|properly|fully)\s+)*"
_DONE_OBJECT = _Rule(_LEAD_IN + r"(?:(?:i|we)(?:\s?'?(?:ve|m|re)|\s+(?:have|am|are))?\s+)?" + _ADVERBS
                     + r"(?:finished(?:\s+with)?|completed|done\s+with)\s+(\S.*)$", re.I)
_DONE_SUBJECT = _Rule(_LEAD_IN + r"(?:(?:the|my|our|that)\s+)?((?:[\w-]+\s+){0,5}?[\w-]+)(?:\s?'s|\s+is|\s+are|\s+has\s+been)\s+" + _ADVERBS
                      + r"(?:done|finished|complete|completed|signed\s+off)(?:\s+(?:at\s+last|finally|now|today|yesterday|already|"
                      r"last\s+night|this\s+(?:morning|afternoon|evening)|and\s+dusted|and\s+sent))*\s*(?:[.,!;:]|$|and\b)", re.I)
# ...and not when they say what is left of it, only for today, or long ago
_NOT_ALL = _Rule(r"\b(?:for\s+(?:today|now|tonight|the\s+(?:day|night|week|weekend|moment|time\s+being)|this\s+week)|apart\s+from|except|"
                 r"save\s+for|all\s+but|but\s+not|to\s+go\b|still\s+(?:needs?|to|have|has|got)|years?\s+ago|months?\s+ago|"
                 r"last\s+(?:year|summer|winter|spring|autumn|time)|as\s+a\s+(?:kid|child|teenager)|when\s+i\s+was|first\s+time|once\s+before)", re.I)
_NO_SUBJECT = frozenset("the a an my our his her their your its i we he she they it you this that these those what who nobody everyone "
                        "everything nothing something none no not half most part some only hardly neither if when once until unless "
                        "before after while think reckon say says said hope wish till never nearly almost and but or".split())
_CLAUSE = _Rule(r"[,;:]\s+|\s+-+\s+|\s+(?:and|but|so|then)\s+(?=(?:i|we)\b)", re.I)
# Where the name of a thing ends ("Finished the scarf on the train.")
_THING_ENDS = frozenset("last this yesterday today tonight at finally on in before after and but with for by while so now early over "
                        "just during around ahead already from about of to through when that which even because then if it i we he "
                        "she they everyone earlier while next first aloud again slowly".split())
_ALL_OF_IT = frozenset("reading writing making building knitting sewing doing watching crocheting restoring".split())
_KIND_OF_THING = frozenset(stem(w) for w in "book novel film series story game show".split())
_DOING_BY_ANOTHER = _Rule(r"([\w-]+)(?:\s?'s|\s+(?:is|are|was|were|has|have|had|started|keeps|loves|likes)(?:\s+been)?)\s+"
                          r"(?:(?:just|still|now|about|currently|already|only|busy)\s+)*$", re.I)


def _own_doing(fact: Fact, at: int) -> bool:
    """Whether they are the one in the middle of it ("I'm halfway through ..."; not "Ferg's halfway through ...")."""
    m = _DOING_BY_ANOTHER.search(re.split(r"[.!?]", straight(fact.text)[:at])[-1])
    return m is None or m.group(1).lower() in ("i", "we") or (fact.kind != "said" and m.group(1).lower() in ("he", "they"))


def _thing(text: str) -> tuple[list[str], frozenset[str]]:
    """The stems of what a phrase names, in order, up to where its name ends ("the fog book at last": fog, book), and
    every stem of the phrase to its first stop."""
    phrase = re.split(r"[.,!;:?()\"]", straight(text))[0]
    toks = [m.group(0) for m in _TOKEN.finditer(phrase.lower())]
    if len(toks) > 1 and toks[0].endswith("ing") and toks[1] in ("the", "my", "our", "a", "an", "that"):
        if toks[0] not in _ALL_OF_IT:
            return [], frozenset()  # "finished digging the pond" is a part of it
        toks = toks[1:]  # "finished reading the fog book"
    name = []
    for i, w in enumerate(toks):
        if i and w in _THING_ENDS and any(t not in ("the", "my", "our", "a", "an", "that") for t in toks[:i]):
            break
        name.append(w)
    none = _DONE_WORDS | _NOT_A_THING | _SMALL_TALK
    return [s for w in name for part in w.split("-") for s in stems(part) if s not in none], stems(phrase) - none


def _finished(text: str) -> list[list[str]]:
    """What they say they finished, each as its stems in order; none for what is not all done, or someone else's."""
    text = straight(text)
    if text.endswith("?") or _IF.search(text) or _NOT_ALL.search(text):
        return []
    parts = _CLAUSE.split(text)
    out = []
    for i, part in enumerate(parts):
        if m := _DONE_OBJECT.search(part):
            own = i == 0 or re.match(r"(?:i|we)\b", part, re.I) or all(_nothing_said(p) for p in parts[:i])
            thing = _thing(m.group(1))[0] if own else []
        elif m := _DONE_SUBJECT.search(part):
            if any(w in _NO_SUBJECT for w in m.group(1).lower().split()):
                continue
            thing = _thing(m.group(1))[0]
        else:
            continue
        if thing:
            out.append(thing)
    return out


def _nothing_said(part: str) -> bool:
    return not stems(part)


def _same_thing(done: list[str], doing: str) -> bool:
    """Whether what is finished is what was in progress: the same last word, and all of one in the other. A last "book"
    or "film" may be left out of either ("the Dune book" is Dune)."""
    now, held = _thing(doing)
    if not done or not now:
        return False
    short = [now, now[:-1]] if len(now) > 1 and now[-1] in _KIND_OF_THING else [now]
    mine = [done, done[:-1]] if len(done) > 1 and done[-1] in _KIND_OF_THING else [done]
    return any(a[-1] == b[-1] and (set(a) <= held or set(b) <= set(a)) for a in mine for b in short)


# "New number for the gate, 9042, who are they keeping out?" tells and then asks: what it tells is kept
_THEN_ASKS = _Rule(r",\s+(?:(?:and|but|so)\s+)?(?:who|what|why|how|when|where|which|whose|is|are|do|does|did|can|could|should|shall|will|would|isn't|aren't|eh|right|innit|you know)\b[^,]*(?:,[^,]*)?\?+$", re.I)
_ASKS_FIRST = _Rule(r"^\W*(?:(?:and|but|so|ok|okay|hey|oh|well|amika)\W+)*(?:who|what|why|how|when|where|which|whose|is|are|am|was|were|do|does|did|can|could|should|shall|will|would|have|has|had|if|unless|remind|tell|any)\b", re.I)
# "Back's gone again. Only thing that fixes it is ...", "Why a middle name? Mine's Isla": of the sentence just before
_OF_THE_LAST = _Rule(r"^\W*(?:(?:and|but|so)\s+)?(?:(?:the\s+)?only\s+thing|mine(?:'s|\s+is)|ours\s+(?:is|are))\b", re.I)


def _told_of(sentence: str) -> str:
    """The part of a sentence that tells, when it ends by asking; "" for one that only asks."""
    if (who := _KNOWS_MY.search(straight(sentence))):
        return who.group(1)[:1].upper() + who.group(1)[1:] + "."
    m = _THEN_ASKS.search(sentence)
    told = sentence[:m.start()] if m and not _ASKS_FIRST.search(straight(sentence)) else ""
    return told if len(stems(told) - _SMALL_TALK) >= 2 else ""


# ------------------------------------------------------------------------------ what is no news of their life
# A question, an order to her, a remark about her and small talk are not something they told her about their life: none is
# kept as a fact (they stay in the turn history). Spoken words come with no question mark, so a question is known by how it
# opens. Each shape is closed: a sentence none of them reads is news, and kept.
_LEADS = (r"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|now|then|anyway|also|actually|please|just|lol|haha+|m+|hm+|um+|yum+|wow|"
          r"yeah|yes|no|sorry|honestly|seriously|alright|cool|great|thanks|thank\s+you|amika)\b[\s,.!:;-]*)*")
_THEY_ALL = r"(?:i|you|u|we|they|he|she|it|this|that|there|these|those)"
_ASKED_PLAIN = _Rule(_LEADS + r"(?!(?:do\s+you\s+know|you\s+know\s+what)\s*,\s*(?:i|my|we)\b)" + (
    r"(?:(?:what|who|where|how|when|why|which|whose)(?:\s?'?s|\s?'re|\s+(?:is|are|am|was|were|do|does|did|can|could|should|shall|will|would|have|has|had|might))\b"
    r"(?!\s+(?:more|worse)\b)(?<!which\sis(?=\s(?:a|an|why|how|great|good|nice|lovely|fine|annoying|sad|hard|tough)\s))(?<!which\swas(?=\s(?:a|an|why|how|great|good|nice|lovely|fine|annoying|sad|hard|tough)\s))"
    r"|(?:what|which)\s+(?!(?:i|we)\s+(?:(?:really|just|do|absolutely|truly)\s+)*(?:don'?t|can'?t|cannot|like|love|hate|enjoy|miss|want|need)\b|gets\s+me\b)(?:(?:[\w-]+\s+){1,3}?)(?:is|are|was|were|do|does|did|can|could|should|will|would|has|have)\b"
    r"|(?:who|what|how|why)\s+(?:even|actually|on\s+earth|the\s+(?:hell|heck))\b|got\s+any\b|like\s+(?:is|are|was|were|do|does|did|when|how|what|why|where|who)\s+(?:it|they|you|he|she|that|this|there)\b|what\s+(?:about|if|time|else|happens|happened)\b|who\s+(?:invented|wrote|made|won|discovered|sang|sings|played|plays|painted|said|directed|built|founded|knows|lives)\b"
    r"|how\s+(?:about|come|much|many|long|far|old|big|tall|hot|cold|fast|deep|high|hard|expensive|often|late|early|heavy|loud|small|likely|safe|bad|good|well|soon)\b(?!\s+(?:i|we|she|he|they)\b)"
    r"|why\s+(?:not|on\s+earth|would|didn'?t|wasn'?t|won'?t|can'?t|haven'?t|hasn'?t|couldn'?t|weren'?t|don'?t|doesn'?t|isn'?t|aren'?t)\b"
    r"|(?:do|does|did|are|is|am|was|were|can|could|will|would|should|shall|have|has|had|don'?t|doesn'?t|didn'?t|isn'?t|aren'?t|wasn'?t|can'?t|couldn'?t|won'?t|wouldn'?t|shouldn'?t|haven'?t|hasn'?t)\s+"
    + _THEY_ALL + r"\b(?!\s+(?:i|my|we)\b)"
    r"|do(?:es)?\s+(?!(?:love|like|miss|hate|enjoy|wish|hope|feel|need|want|think|have|my\s+head)\b)"
    r"|can\s+(?:(?:a|an|the|my|our|your|someone|anyone|people)\b|[\w-]+s\b)"
    r"|(?:is|are)\s+(?:an?\b|(?:my|the|your|our|his|her|their|any(?:one|body|thing)?|some(?:one|body|thing)?)\b|[\w-]+\s+(?:a|an|the|good|bad|better|safe|far|hard|expensive|real|true|open|dangerous|poisonous|healthy)\b)"
    r"|(?:is|are)\s+[\w-]+\s+(?:always|ever|really|actually|\w+er\s+than|more\s+\w+\s+than)\b|what\s+(?:goes|fits|works|pairs|rhymes|counts|makes|causes)\b"
    r"|(?:is|are)\s+(?!(?:\w+ing|so|really|very|pretty|quite|too|not|what|why|how|where|who|just|also|always|never|still)\b)[\w-]+\s+\w+"
    r"|(?:what|which|how|when|where)\s+(?:can'?t|cannot|shouldn'?t|mustn'?t|won'?t|don'?t|couldn'?t)\s+(?:i|we|you|they|he|she|it)\b|would\s+(?:someone|anyone|anybody|somebody|people|a|an|the)\b|(?:is|are)\s+[\w-]+ing\s+(?:enough|good|bad|ok(?:ay)?|safe|better|worse|worth|allowed|normal|healthy|hard|easy|cheaper|[\w-]+\s+(?:good|bad|ok(?:ay)?|safe|better))\b"
    r"|(?:it|this|that)\s+is\s+(?:ok(?:ay)?|safe|normal|allowed|possible)\s+to\b.*\bor\b|how\s+(?:spicy|hot|big|long|far|old|much|many|hard|tall|heavy|fast|often|cold|loud|late|early|strong)\s+(?:is|are|was|were|do|does|did|can|should|will|would)\b"
    r"|what\s+means?\s+[\W]*\w|(?:and\s+)?how\s+i\s+(?:can|say|do|should|could|get|make)\b|(?:one\s+with\s+)?(?:less|fewer|more)\s+letters\b|(?:\w+)\s+letters\s*,|any\s+\w+\s+that\s+works?\b"
    r"|any\s+(?:tips|ideas?|advice|suggestions?|thoughts|recommendations?|chance|news|good)\b)"), re.I)
_ORDER_TO_HER = _Rule(_LEADS + (
    r"(?:(?:can|could|will|would)\s+(?:you|u)\s+|i\s+(?:want|need|'?d\s+like|would\s+like)\s+you\s+to\s+|you\s+(?:should|can|could|must|have\s+to|need\s+to)\s+(?!see\b))?(?:please\s+|just\s+)?"
    r"(?:(?:tell|give|show|teach|help|wake|remind|send|sing|make|read|write|find|ask|surprise|entertain|distract|cheer|get|bring|wish|let|keep|sing|text|call|play|draw|order|book|pass|quiz|talk\s+to|listen\s+to|nudge|wait\s+for|stay\s+with|help)\s+(?:me|us)\b"
    r"(?!\s+(?:every|when)\b|.*\b(?:any\s+day|over\s+(?:a|an|the))\b)"
    r"|(?:call|text|ring|phone|message|email)\s+(?:(?-i:[A-Z])\w+|mum|mom|dad)(?:\W*$|\s+(?:that|to\s+say)\b)|tell\s+(?-i:[A-Z])\w+\s+(?!about\b)\w+|(?:pick|choose)\s+(?:one|a|an|the|between|for)\b|say\b|sing\b|explain\b|describe\b|suggest\b|recommend\b|translate\b|define\b|spell\b|calculate\b|convert\b|google\b|guess\b|imagine\b|pretend\b|repeat\b|pause\b|resume\b|skip\b|snooze\b"
    r"|count\s+(?:to|the|from|down|backwards)\b|list\s+(?:the|all|some|three|five|ten|my|a)\b|search\s+(?:for|the|up)\b|look\s+(?:up|it|this|that)\b"
    r"|play\s+(?:some|something|summat|sumthin\w*|smth|us|it|that|this|another|music|songs?|the\s+(?:song|album|radio|news|next|new|one|music)|a\s+(?:song|game|playlist|podcast)|next|my\s+(?:music|playlist|songs?))\b"
    r"|put\s+(?:on|some|it|that|this|the|a|my)\b(?!.*\bon\s+the\s+(?:oven|market)\b)|turn\s+(?:it|that|this|the|up|down|on|off|your)\b|set\s+(?:me\s+|us\s+)?(?:a|an|the|my|up|it|one|another|two)\b"
    r"|add\s|remind\b|nudge\s+me\b|flip\s+a\s+coin\b|roll\s+(?:a|the|two)\s+(?:dice|die)\b|best\s+of\s+(?:three|five|3|5)\W*$|read\s+(?:things|it|that|this|them)\s+(?:out|back|again)\b|tell\s+to\s+(?:me|us)\b|do\s+another\b|set\s+\d+|cancel\s+(?:the|my|that|it|this)\s+(?:timer|alarm|reminder|order)\b|delete\s|save\s+(?:it|that|this)\b"
    r"|stop(?:\s+(?:it|that|this|talking|repeating|saying|asking|the|being|listening|now|please))?\W*(?:$|\w)(?<!stop\s[a-z])|start\s+(?:over|again|a\s+(?:timer|game|new\s+chat))\b"
    r"|(?:try|do|say|read|play)\s+(?:it|that|this|again|another|a\s+different|the\s+same)\b|keep\s+going\b|go\s+(?:on|ahead|back|away)\W*$|carry\s+on\W*$|continue\W*$"
    r"|shut\s+up\b|shush\b|be\s+(?:quiet|quieter|nice|honest|careful|louder)\b|speak\b|slow\s+down\W*$|hurry\s+up\b|forget\s+(?:it|that|this|about\s+it|what)\b|wait\b\W*$|hold\s+on\b"
    r"|(?:don'?t|do\s+not|never)\s+(?:say|tell|forget|worry|stop|ask|call|talk|do|be|you|mention|listen|leave|let|remind|repeat|interrupt|lie|laugh|judge|make\s+fun)\b|never\s+mind\b"
    r"|let'?s\s+(?:talk|play|chat|do|try|start|see|not|change|go\s+again|go\s+over|pretend|say)\b|another\s+(?:one|song|joke)\b|one\s+more(?:\s+time)?\W*$|(?:a\s+bit\s+)?(?:louder|quieter|slower|faster)\W*$)"), re.I)
# "Stop." and "stop it", not "Stop smoking day 3": a verb of theirs after it tells of them
_STOPS = _Rule(_LEADS + r"stop(?:\s+(?:it|that|this|talking|repeating|saying|asking|the\s+(?:music|timer|alarm|song)|being|listening|now|please)\b.*)?\W*$", re.I)
_OWN_WORD = _Rule(r"\b(?:i|im|ive|my|mine|we|our|us)\b", re.I)
_TO_HER = _Rule(_LEADS + r"(?:(?:so\s+far|today|yesterday|last\s+(?:time|night|week)|earlier|(?:this|every|each|that|one)\s+time|sometimes|once\s+again|and\s+then|since\s+when|half\s+the\s+time|most\s+of\s+the\s+time|maybe|because|cos|amazing|perfect|brilliant|finally|cheers|ta|god|jesus|christ)[\s,]+){0,2}(?:you|you'?(?:re|ve|ll|d)|your|yours|u|ur)\b", re.I)
# What she does for them: an alarm asked for, asked for again, put right, looked for, and what is wrong with it. None of it
# is of their life (a person's talk with her about one alarm left "a dislike", "a habit" and their questions as facts).
_HER_WORK = r"(?:alarms?|timers?|reminders?|notifications?|playlists?|snooze|volume|(?:shopping\s+|to[\s-]?do\s+)?list|calendar)"
_A_TIME = (r"(?:(?:quarter|half|five|ten|twenty|twenty[\s-]five|\d+)\s+(?:past|to)(?:\s+(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|noon|midnight|\d{1,2})\b|(?=\W*$))|half\s+(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|\d{1,2})\b|(?:\d{1,2}(?:[:. ]\d\d)?|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|noon|midday|midnight)"
           r"(?:\s+(?:thirty|fifteen|forty[\s-]?five|o'?clock))?(?:\s*(?:am|pm|a\.m\.?|p\.m\.?))?|(?:mon|tues|wednes|thurs|fri|satur|sun)day|tomorrow|today|tonight|morning|evening|afternoon|night|am|pm)")
_ASKS_WORK = _Rule(_LEADS + (
    r"(?:(?:(?:i\s+(?:\w+\s+)?(?:need|want(?:ed)?|'?d\s+like|would\s+like|asked\s+for|don'?t\s+(?:need|want)|didn'?t\s+(?:need|want|ask\s+for))|give\s+me|(?:can|could|may)\s+i\s+(?:have|get)|no|not|just|and|or|plus|then)\s+)*"
    r"(?:(?:a|an|the|my|that|this|another|one|two|three|some|any|both|all|new|more|extra|second|other|single|quick|only)\s+)*(?:\d+\s+|" + _A_TIME + r"\s+)?(?:(?:minutes?|mins?|hours?|hrs?|seconds?|secs?|daily|weekly|nightly|cooking|pasta|egg|am|pm|morning)\s+)*"
    + _HER_WORK + r"(?:\s+(?:for|at|in|on|to|please|pls|now|again|instead|off|too|as\s+well|not|every|called|named|with|about|of)\b.*|\s+" + _A_TIME + r"\b.*)?\W*$"
    r"|(?:check|change|move|edit|fix|open|show|find|delete|remove|clear|cancel|undo|switch|start|make|stop|silence|mute|snooze|use|update|test|try)\s+(?:off\s+|on\s+|up\s+)?(?:(?:a|an|the|my|that|this|another|all|both|every|one|new|other)\s+)*(?:[\w':]+\s+){0,2}?" + _HER_WORK + r"\b"
    r"|(?:check|change|move|edit|fix|switch|make|cancel|delete|remove|undo|redo|clear|leave|start|swap|bump|push|shift|keep|use|drop|scrap|lose|try|do|show|find|read|see)\s+(?:to\s+(?:me|us)\s+)?(?:it|that|this|them|those|these|both|all)(?:\s+(?:one|ones|two|off|on|out|of|up|down|to|for|at|back|again|please|pls|then|now|instead|properly|right|louder|quieter|softer|shorter|longer|earlier|later|faster|slower|nicer|simpler|gone|alone|be|a|an|" + _A_TIME + r"))*\W*$"
    r"|(?:check|cancel|delete|remove|undo|clear|make|change|try)\s+(?:(?:the|my|a|an)\s+)?(?:other|second|first|last|wrong|old|new|different|another|extra|same)\b(?:\s+(?:one|ones|two|three|time))?\W*$|(?:remove|delete)\s+(?:the\s+)?[\w-]+\W*$"
    r"|(?:add|put|pop|stick|take|get|write|chuck)\s+.{1,60}?\s+(?:on|to|onto|off|from|in)\s+(?:the|my|that|our)\s+" + _HER_WORK + r"\b|take\s+(?:it|that|them|the\s+[\w-]+|[\w-]+)\s+off\W*$"
    r"|switch\s+(?:it\s+|that\s+|them\s+)?(?:off|on|over)\W*$|undo\W*$|redo\W*$|(?:text|ring|call|message|email|phone|tell|ask)\s+(?:my\s+\w+|(?-i:[A-Z])\w+|mum|mom|dad)\s+(?!about\b|every\b|most\b|on\s+\w+days\b|a\s+lot\b|when\b)\w.*|(?:call|ring|phone|message|email|text)\s+(?:the|my)\s+[\w'-]+(?:\s+[\w'-]+)?\W*$|(?:buy|get)\s+[\w-]+\W*$|take\s+a\s+(?:note|message|letter|photo|picture)\b"
    r"|(?:(?:no|not|yes|yeah|and|just)\s+)*(?:the|that|this)\s+(?:(?:other|first|second|third|last|next|same|new|old|early|late|wrong|right)\s+)?ones?\W*$|next(?:\s+one)?\W*$|not\s+(?:that|this|now|yet|again|today)\W*$"
    r"|(?:every|each)\s+(?:[\w-]+\s+){1,3}?(?:from\s+(?:now|here)\s+on|please|pls)\W*$"
    r"|(?:(?:absolutely|totally|simply|just|a|bit|so|very|that'?s|that\s+(?:is|was)|was|you|u)\s+)*(?:dreadful|awful|rubbish|terrible|useless|brilliant|lovely|perfect|hilarious|funny|pathetic|hopeless|shocking|appalling|ridiculous|amazing|wonderful|fantastic|excellent|horrible|boring|weird|creepy|cringe|lame|annoying)\W*$"
    r"|(?!.*\b(?:(?:mon|tues|wednes|thurs|fri|satur|sun)day|not)\b)(?:(?:no|not|make|yes|or|at|for|say|and|to|the|in|it|meant|be)\s+)*" + _A_TIME + r"(?:\s+(?:in|at|for|on|the|not|and|please|pls|then|or|no|sharp|instead|" + _A_TIME + r"))*\W*$)"), re.I)
# "Play my running mix", "Move it to the 12th", "Send her another one saying sorry", "From now on ask me first": a bare verb
# asks, unless the line says how often or how long ("Play the cello every Sunday", "Read the paper most days")
_BARE_ORDER = _Rule(_LEADS + (
    r"(?:(?:from\s+now\s+on|next\s+time|in\s+future|only|always|at\s+least|for\s+now|first|also|this\s+time)[\s,]+)*(?:(?:don'?t|do\s+not|never)\s+)?"
    r"(?!(?:note|write\s+down)\s+(?:down\s+)?that\s+(?:the|my|i|we|our|he|she|they|(?-i:[A-Z])[\w-]+)\b)(?:(?:send|move|label|rename|name|fix|mark|schedule|log|note|type|record|start|bring\s+up|pull\s+up|look\s+up|save|mess|touch|open|close|read|write|put|stick|pop|chuck|reply|forward|share|post|upload|download|mute|pin)\s+(?:up\s+|down\s+|on\s+|in\s+)?"
    r"(?:it|that|this|them|these|those|the|my|a|an|her|him|another|one|some|everything|all|to|back)\b"
    r"|play\s+(?:me\s+|us\s+)?(?:my|the|that|this|some|another|a)\s+(?:[\w'-]+\s+){0,3}?(?:mix|playlist|songs?|album|one|track|tune|station|podcast|episode|music|sounds?|noises?|radio|version|rest)\b"
    r"|(?:wait|no\s+wait|kindly|i\s+mean|i\s+meant)[\s,]+(?:set|make|turn|change|cancel|add|remind|play|send|call|stop|move|put|check)\b|kindly\b"
    r"|set\s+(?:alarms?|timers?|reminders?|it|that|them|volume)\b|(?:search|google|look\s+up)\s+(?:(?:for|up)\s+)?[\w'-]+|(?:check|refresh)\s+(?:the|my|if|whether|again)\b"
    r"|(?:turn\s+|switch\s+)?(?:the\s+|all\s+the\s+)?(?:lights?|lamps?|telly|tv|heating|heater|fan|music|radio|torch|flashlight|bluetooth|wifi)\s+(?:on|off|up|down)\b|(?:un)?lock\s+(?:the|my|it)\b|(?:reply|respond|answer)\s+(?:ok|yes|no|saying|with|to|her|him|them)\b"
    r"|(?:read|raed)\s+(?:me\s+)?(?:out\s+)?(?:my|the)\s+(?:[\w-]+\s+)?(?:mess?ages?|texts?|emails?|notifications?)\b|take\s+(?:off|out)\s+the\b|message\s+for\s+[\w-]+\W*$|(?:simpler|shorter|slower|louder|again)\s+(?:please|pls)\W*$|no\s+spoilers\b|(?:test|quiz)\s+me\b"
    r"|(?:i\s+said\s+the\s+[\w-]+\s+(?:one|version))\W*$|(?:half\s+an|an|one|two|\d+)\s+(?:minutes?|hours?)\s+(?:earlier|later|more|less|longer)\W*$|\d+\s+(?:minutes?|mins?|hours?|seconds?)\s+for\s+the\b"
    r"|play\s+(?:[\w'-]+\s+){1,2}?(?:sounds?|noises?|music|songs?|playlist|radio)\W*$|(?:shuffle|reorder|re-order|louder|quieter|softer|slower|faster|volume|rewind|unmute|unpause|dim|brighten|enter|insert|jot|double\s+check|double-check)\b|order\W*$|(?:pray\s+for|wish|spare|save|bear\s+with|believe|trust|forgive|excuse|pity|humou?r|ignore|picture|imagine)\s+(?:me|us|my)\b"
    r"|(?:put|stick|pop|pencil|book|add|enter|jot|chuck|move|shift|push|change|switch)\s+(?:it|that|this|the|a|an|my|our|(?-i:[A-Z])[\w-]+(?:'s)?)\s.{0,60}?\s+(?:in|down|on|to|for|till|until|back|forward)\s+(?:for\s+|to\s+|on\s+)?(?:the\s+)?(?:\d{1,2}(?:st|nd|rd|th|am|pm)?|noon|midday|midnight|tomorrow|tonight|(?:next\s+|this\s+)?(?:mon|tues|wednes|thurs|fri|satur|sun)day)\W*$"
    r"|(?:ask|warn|check\s+with|message|text|ring|call|email)\s+(?:me|us|her|him|them)\b|(?:put|stick|pop|add|chuck)\s+.{1,60}?\s+(?:on|in|to|onto)\s+(?:it|there|that|this|them)\W*$)"), re.I)
_HOW_OFTEN = _Rule(r"\b(?:every|each|most|usually|always|often|sometimes|weekends?|\w+days|for\s+(?:a\s+living|fun|years|\w+\s+years)|since|once\s+a|twice\s+a|times\s+a|nightly|daily|weekly|with\s+my|at\s+work|in\s+a)\b", re.I)
# What stands alone right after an order or a remark to her: more of the order ("The one called Sunday", "And bin bags",
# "Nothing after ten, ever"). It has no word of theirs in it and says nothing of anybody.
_OF_SOMEBODY = _Rule(r"^\W*(?:(?:and|but|so)\s+)?(?:he|she|they|his|her|their|we|(?-i:[A-Z])[\w'-]+\s+(?:is|was|has|had|and|will|can|can'?t|won'?t|\w+(?:s|ed))\b|(?-i:[A-Z])[\w-]+'s\b)", re.I)
_ANY_TASTE = _Rule(r"\b(?:love|like|hate|enjoy|adore|prefer|favou?rite|best|worst|awful|lovely|allerg\w*|can'?t\s+stand)\b", re.I)
# "No wait, Tuesday, not Thursday": it may put a plan of theirs right
_PUTS_RIGHT = _Rule(r"^(?=.*\b(?:(?:mon|tues|wednes|thurs|fri|satur|sun)day|tomorrow|january|february|march|april|may|june|july|august|september|october|november|december)\b)(?=.*\b(?:not|instead|wait|actually|no|sorry|moved|now)\b)", re.I)
AFTER_AN_ORDER_S = 600
# "I said seven in the morning", "I asked for one alarm not three", "I never said that", "I already told you"
_SAID_TO_HER = _Rule(_LEADS + (
    r"(?:that\s+(?:was|is)\s+(?:meant\s+)?for\s+.{1,40}\bnot\b.*$|i(?:\s+(?:already|just|clearly|literally|specifically|definitely|only|never|did|also|even|'?ve|have|had|didn'?t|did\s+not|haven'?t))*\s+(?:(?:told|tell|asked|ask|begged|warned|trusted|trust|believed|believe|understand)\s+(?:you|u)\b(?!\s+(?:about|my)\b)"
    r"|(?:said|say|asked|ask|meant|mean|wanted|told|typed|wrote)\s+(?:(?:for|to|it|that|this|no|not|the|a|an|one|two|at|cancel|set|stop|delete|add|only|about)\s+)*(?:" + _A_TIME + r"|it|that|this|no|not|so|cancel|stop|delete|set|add|\d+|" + _HER_WORK + r"|\w+\s+not\s+\w+|\w+\s+instead)\b"
    r"(?!\s+(?:my|i|we|he|she|they|goodbye|yes)\b))"
    r"|i(?:\s+(?:already|just|clearly|only|did))*\s+(?:never|didn'?t|did\s+not)\s+(?:say|said|ask|asked|mean|meant|want|wanted)(?:\s+(?:for|any|a|an|the|to))*(?:\s+[\w-]+){1,2}(?:,?\s+i\s+(?:said|meant|asked)\b.*)?\W*$"
    r"|i\s+said\s+(?:play|set|call|text|message|send|add|put|read|tell|remind|wake|turn|stop|open|find|make|change|ring)\b.*|i\s+(?:never|didn'?t|did\s+not)\s+(?:\w+\s+){1,4}" + _HER_WORK + r"\W*$|i\s+never\s+(?:hear|heard|see|saw|get|got)\s+(?:it|them)\b.*|i\s+don'?t\s+know\s+why\s+i\s+(?:bother|ask)\b"
    r"|i(?:'?ve|\s+have)?(?:\s+(?:already|just|only))*\s+(?:asked|said\s+(?:it|that|so)|told|repeated\s+(?:it|myself))(?:\s+(?:about\s+)?(?:once|twice|already|before|\w+\s+times))+\b"
    r"|(?:that|this|it)(?:'?s|\s+is|\s+was)?\s*(?:not|isn'?t|wasn'?t|never)\s+(?:the|what|who|when|where|a|an|my|how)\s+.{0,40}\bi\s+(?:asked|said|meant|wanted|told|need(?:ed)?)\b.*"
    r"|i\s+(?:shouldn'?t\s+have\s+to|(?:can'?t|don'?t|cannot|couldn'?t|didn'?t)\s+(?:see|find|hear|get)\s+(?:it|that|them|one|any|anything|the|my|your)(?:\s+(?:" + _HER_WORK + r"|voice|anywhere|there|in\s+(?:the|my)\s+(?:clock|list|app|phone|calendar)|on\s+(?:the|my)\s+(?:list|phone|screen|calendar)))*\W*$)"
    r"|i\s+don'?t\s+(?:care|mind|want|need|like|believe|trust|understand|get)(?:\s+(?:about|to\s+hear|any|a|your|more))*\s+(?:it|that|this|these|those|them|you|u|advice|excuses?|sorry|help|apolog\w+|suggestions?|songs?|jokes?|(?:that|this)\s+(?:one|song|voice|answer))\W*$"
    r"|i(?:'m|\s+am|m|\s+feel|\s+get)?\s+(?:\w+\s+)?(?:sick|tired|fed\s+up|bored|done)\s+(?:of|with)\s+(?:you|u|your|this\W*$|repeating|asking|telling|explaining|having\s+to\s+(?:repeat|ask|tell|say)|saying|being\s+(?:ignored|misheard))\b)"), re.I)
# "the alarm didn't go off", "your timer is too quiet", "it still says pm": of what she did
_WORK_WENT = _Rule(_LEADS + (
    r"(?:(?:the|my|your|that|this|ur)\s+(?:\w+\s+)?" + _HER_WORK + r"(?!\s+clock)\s+(?:didn'?t|never|hasn'?t|haven'?t|won'?t|doesn'?t|isn'?t|wasn'?t|aren'?t|(?:is|was|are|were|went|came|rang|says|said|sounds)\s+(?:\w+\s+)?(?:too|wrong|late|early|still|not|off|on|set|gone|missing|quiet|loud|" + _A_TIME + r"))\b"
    r"|(?:it|that|they|this)(?:'?s|\s+is|\s+was|'?re|\s+are|\s+were)?\s+(?:still\s+|only\s+)?(?:says?|said|saying|shows?|showing|reads?|displaying|rang|set\s+(?:for|to)|supposed\s+to\s+(?:be|ring)|meant\s+to\s+(?:be|ring)|should\s+(?:be|say|ring))\s+(?:\w+\s+)?" + _A_TIME + r"\b.*"
    r"|(?:it|last\s+time\s+it|it\s+still|that)\s+(?:didn'?t|never|hasn'?t|won'?t|isn'?t|wasn'?t|doesn'?t)(?:\s+(?:go\s+off|gone\s+off|went\s+off|ring|rang|rung|work(?:ing|ed)?|there|on|set|right|play|playing|stop|show|come\s+up))?\W*$|(?:it\s+)?feels\s+like\s+(?:a\s+)?" + _A_TIME + r"\W*$"
    r"|(?:that|this|it)(?:'?s|\s+is|\s+was|\s+wasn'?t|\s+isn'?t)\s+(?:not\s+)?(?:a|an|the|the\s+same|another)\s+(?:\w+\s+)?(?:joke|story|song|answer|reply|poem|riddle|list|" + _HER_WORK + r")\b.*|(?:did|is|are|was|has)\s+(?:the|my|that)\s+" + _HER_WORK + r"\b.*|nothing\s+(?:there|happened|rang|came|yet)\W*$)"), re.I)
# "I don't like how you answer", "I hate when you do that", "I prefer it when you keep it short": a taste with her in it is no
# taste of theirs, nor is one in a thing pointed at ("I hate this one")
_TASTE = r"(?:like[ds]?|love[ds]?|hate[ds]?|enjoy(?:ed)?|prefer(?:red)?|adore|dislike|loathe|detest|appreciate|miss(?:ed)?|(?:can'?t|cannot|couldn'?t)\s+(?:stand|bear|abide)|dread|resent|wish|want(?:ed)?|expect(?:ed)?|need(?:ed)?)"
_TASTE_IN_HER = _Rule(r"\bi(?:'m|'d|\s+would)?(?:\s+(?:\w+ly|do|don'?t|didn'?t|just|also|still|always|so|much|never|quite|kinda))*\s+" + _TASTE + r"\b[^,;.]*\b(?:you|u|your|yours|ur|you'?(?:re|ve|ll|d))\b", re.I)
# "because yesterday you told me the opposite", "I can't trust anything you say", "I'd be lost without you"
_WHAT_SHE_DID = _Rule(r"\b(?:what|that|anything|everything|nothing|something|whatever|which|because|cos|since|yesterday|again|when|then|time|than|like|the\s+\w+)\s+(?:yesterday\s+|today\s+|earlier\s+|just\s+now\s+)?(?:you|u)(?:'?ve)?\s+(?:(?:\w+ly|just|always|never|keep|kept)\s+)?(?:say|saying|said|told|tell|telling|set|sent|send|put|gave|play|played|wrote|write|added|booked|deleted|cancelled|changed|promised|asked|did|forgot|woke)\b|\b(?:because|cos|cause)\s+of\s+(?:you|u)\b(?!\s+(?:two|both|guys|lot))"
                      r"|^\W*(?:(?:but|and|so|honestly)\s+)*(?:i|we)(?:'?(?:d|m|ve|ll|re))?\s+(?!.*\b(?:my|our)\b).{1,40}\s(?:without|to|with|at|about|from|on|of|for|than)\s+(?:you|u)\W*$", re.I)
_TASTE_IN_THIS = _Rule(r"\bi(?:\s+(?:\w+ly|do|don'?t|didn'?t|just|also|still|never|quite|kinda))*\s+" + _TASTE + r"\s+(?:(?:that|this|the\s+(?:other|last|first|second|next|new|old))\s+(?:one|song|voice|answer|joke|sound|tune|alarm)|these|those|the\s+(?:other|last|first)\s+two)\W*$", re.I)
# "You'd love my nan", "You should see my allotment", "You won't believe what my boss did": said to her, and tells of them.
# Any other "you ..." with a word of theirs in it is what she did ("you got my alarm wrong").
_YOU_TELLS = _Rule(_LEADS + (
    r"(?:(?:you|u)(?:'?d|\s+would|'?ll|\s+will|\s+might|\s+should|\s+must|\s+have\s+to|\s+need\s+to|\s+ought\s+to|\s+gotta)\s+(?:\w+ly\s+)?(?:love|like|hate|adore|laugh|cry|die|see|meet|hear|taste|try|smell|have\s+(?:loved|liked|laughed|died|seen)|be\s+(?:proud|amazed|surprised|jealous)|get\s+on|never|not)\b"
    r"|(?:you|u)(?:'?ll)?\s+(?:won'?t|wouldn'?t|will\s+not|never|can'?t|cannot)\s+(?:believe|guess|imagine)\b|(?:you|u)\s+(?:know|remember|met|see|remind\s+me\s+of|sound\s+(?:just\s+)?like|look\s+like)\s+(?!(?:my|our)\s+(?:name|alarm|reminder|number)\b)(?:my|our|i|we|when|how|that|what)\b)"), re.I)
_YOU_ARE_MY = _Rule(r"\b(?:you'?re|you\s+are|you'?ve\s+been|you\s+were)\s+(?:[\w']+\s+){0,3}?my\s+(?:\w+\s+){0,2}(?:favou?rite|friend|best|hero|only|person|girl|assistant)\b", re.I)
_OF_HER = _Rule(_LEADS + (
    r"(?:(?:(?:i\s+)?bet\s+(?:you|u)|(?:you'?re|you\s+are|ur|u\s+r)\s+(?:the|my)\s+(?:first|only|best|worst|last)|thx\s+(?:you|u)r?|(?:that|your|the|ur)\s+(?:last\s+|first\s+)?(?:answer|reply|joke|voice|song|suggestion|advice)\s+(?:is|was|isn'?t|wasn'?t))\b|"
    r"i(?:'?m|\s+am)?\s+(?:(?:really|so|do|just|quite|kind\s+of|kinda|absolutely|also|still|always|very|glad|happy)\s+)*"
    r"(?:(?:like|love|hate|miss|missed|adore|trust|appreciate|enjoy|want|need|understand|believe|hear)\s+(?:(?:talking|chatting|speaking|being|it\s+when)\s+(?:to|with)?\s*)?(?:you|your|u)\b"
    r"|(?:think|feel|know|bet|guess|hope|wish|reckon|believe|swear|said|glad|happy|sorry)\s+(?:like\s+|that\s+)?(?:you|your|you'?(?:re|ve|ll|d))\b(?!\s+(?:i|my|we)\b)"
    r"|(?:talking|speaking)\s+to\s+you\b|(?<!'m\s)(?<!am\s)(?:asked|meant|said)\s+(?:for\s+|a\s+|the\s+|to\s+)?\w+\W*$))"), re.I)
_SMALL_WORDS = _Rule(_LEADS + (
    r"(?:(?:(?:that|this|it|you)(?:'?s|\s+is|\s+was|\s+sounds?|\s+looks?|'?re)\s+)?(?:(?:so|very|really|pretty|quite|too|not|a|an|kind\s+of|kinda|actually|just|all|the|my)\s+)*"
    r"(?:right|wrong|true|false|funny|hilarious|great|nice|cool|sweet|good|bad|lovely|amazing|awesome|perfect|fine|cute|weird|interesting|crazy|terrible|awful|brilliant|wonderful|fun|helpful|silly|"
    r"enough|useful|safe|smart|clever|rubbish|useless|boring|sad|scary|impressive|easy|too\s+easy|long|short|a\s+lot|it|ok(?:ay)?|good\s+one|good\s+idea|good\s+point|good\s+to\s+know|joke|best|worst|fair\s+enough|what\s+i\s+(?:asked|said|meant|wanted|thought|need(?:ed)?))"
    r"(?:\s+(?:answer|name|voice|joke|song|word|fact|then|though|tho|thanks|thank\s+you|actually|again|now|one|answer|joke|idea|really|for\s+that|for\s+me|of\s+you|so\s+much))*"
    r"|well\s+done|good\s+(?:night|morning|evening|afternoon|girl|job|stuff)|night\s+night|sleep\s+well|sounds\s+(?:good|great|fun|nice|like\s+a\s+plan)|see\s+you(?:\s+\w+)?|talk\s+(?:later|soon|tomorrow)|"
    r"thought\s+so|knew\s+it|fingers\s+crossed|good\s+grief|(?:i\s+)?didn'?t\s+(?:need|want)\s+to\s+know\s+that|right\s+(?:brb|bed)|brb|ta|got\s+it|makes\s+sense|fair\s+enough|whatever|no\s+worries|no\s+problem|of\s+course|for\s+sure|as\s+usual|same\s+here|me\s+too|not\s+really|i\s+(?:see|know|agree|guess(?:\s+so)?|think\s+so|don'?t\s+know|dunno|suppose)|"
    r"(?:thanks|thank\s+you|cheers)(?:\s+(?:so|very)\s+much|\s+a\s+(?:lot|million)|\s+for\s+(?:that|this|listening|asking|your\s+\w+|the\s+\w+|everything|helping))?)\W*$"), re.I)
# What they have in to cook with, beside a question about it ("I have eggs and rice. What can I cook?"), or in the fridge:
# it is of that meal, and gone tomorrow; the turn history has it as long as the talk is kept
_ON_HAND = _Rule(_LEADS + r"(?:i(?:'?ve\s+got|\s+have|\s+(?:only\s+)?have\s+got|\s+got)|we(?:'?ve\s+got|\s+have|\s+got)|there(?:'?s|\s+is|\s+are)|got)\s+(?!to\b)", re.I)
_IN_KITCHEN = _Rule(r"\bin\s+(?:the|my|our)\s+(?:fridge|freezer|cupboards?|pantry|larder)\b", re.I)
_ASKS_A_MEAL = _Rule(r"\b(?:cook|make|eat|recipes?|dinner|lunch|breakfast|tea|supper|meal|dish|bake)\b", re.I)
_WHAT_MEAL = _Rule(r"\bwhat\b.*\b(?:cook|make|eat|recipes?|dinner|lunch|breakfast|supper|meal|dish|bake)\b", re.I)
# After what she is asked to do, what is told: "Remind me to fetch Ana, she lands at 6"
_AND_TELLS = _Rule(r"(?:[,;]|\s-+|\s+but|\s+because|\s+since|\s+as)\s+(?=(?:i|i'?(?:m|ve|ll|d)|my|we|we'?(?:re|ve|ll)|our|he|he's|she|she's|they|they're|it's)\s+\w)", re.I)


_ALSO_ASKS = _Rule(r",\s+(?:and\s+|but\s+)?|\s+(?:and|but)\s+", re.I)


def untold(sentence: str) -> bool:
    """Whether a sentence of theirs is no news of their life: a question (with or without its mark), an order to her, a
    remark about her or small talk."""
    s = straight(sentence).strip()
    if s.endswith("?") or _ASKED_PLAIN.search(s) or _SMALL_WORDS.search(s) or _OF_HER.search(s):
        return True
    if _STOPS.search(s):
        return True
    if _ORDER_TO_HER.search(s) and not re.search(r"\bstop\b", s, re.I):
        return True
    if _ASKS_WORK.search(s) or _SAID_TO_HER.search(s) or _WORK_WENT.search(s) or _TASTE_IN_HER.search(s) or _TASTE_IN_THIS.search(s) \
            or _WHAT_SHE_DID.search(s) or (_BARE_ORDER.search(s) and not _HOW_OFTEN.search(s)):
        return True
    if (m := _TO_HER.search(s)):
        rest = s[m.end():]
        return bool(_YOU_ARE_MY.search(s)) or not _OWN_WORD.search(rest) or not _YOU_TELLS.search(s)
    parts = _ALSO_ASKS.split(s)  # "Cancel that one and make a new one", "I don't want a song, I want an alarm"
    return len(parts) > 1 and all(untold(p) for p in parts)


# "Morning. Off to Leeds." opens a talk; it asks nothing
_GREETS = _Rule(r"^\W*(?:(?:good|hey|hi|oh|ok(?:ay)?|right)\W+)*(?:(?:morning|night|evening|afternoon|(?:mon|tues|wednes|thurs|fri|satur|sun)day)\W*)+(?:amika\W*)?$", re.I)


def _of_her_doing(sentence: str) -> bool:
    """Whether a sentence is an order or a remark that something told may stand after ("set an alarm for 6, I start early")."""
    s = straight(sentence)
    return not _GREETS.search(s) and any(rx.search(s) for rx in (_ORDER_TO_HER, _TO_HER, _ASKS_WORK, _SAID_TO_HER, _WORK_WENT, _TASTE_IN_HER, _WHAT_SHE_DID, _BARE_ORDER))


def _scrap(sentence: str) -> bool:
    """Whether a sentence, said right after an order or a remark to her, is only more of it."""
    s = straight(sentence)
    return len(s.split()) <= 9 and not any(rx.search(s) for rx in (_OWN_WORD, _OF_SOMEBODY, _ANY_TASTE, _PUTS_RIGHT))


# "You know my cat Pretzel? He ate a sock": the question tells who
_KNOWS_MY = _Rule(_LEADS + r"(?:do\s+)?(?:you|u)\s+(?:know|remember)\s+((?:my|our)\s+(?:[\w'-]+\s+){1,3}?(?-i:[A-Z])[\w'-]+)\W*$", re.I)
# "I'm coeliac so check the cereal", "I'm up at five so I need you to wake me": what she is asked to do goes
_SO_ASKS = _Rule(r",?(?<!\bis)(?<!\bam)(?<!\bare)(?<!\bwas)(?<!\bwere)(?<!\bbe)(?<!\bbeen)(?<!'s)(?<!'m)(?<!'re)(?<!\bfeel)(?<!\bnot)(?<!\band)(?<!\bor)(?<!\bdo)\s+(?:so|then)\s+(?=\S)|,\s*(?=(?:can|could|will|would|please|remind|set|add|wake)\b)", re.I)


def _order_off(sentence: str) -> str:
    """A told sentence without the order it ends in, or the sentence as it is."""
    for m in _SO_ASKS.finditer(sentence):
        told, asked = sentence[:m.start()], sentence[m.end():]
        if len(told.split()) >= 2 and len(stems(told) - _SMALL_TALK) >= 1 and (
                _ORDER_TO_HER.search(asked) or _ASKS_WORK.search(asked) or _ASKED_PLAIN.search(asked) or _CHECKS.search(asked)):
            return told
    return sentence


_CHECKS = _Rule(r"^(?:please\s+)?(?:check|remind|wake|add|change|cancel|keep\s+(?:it|that|an\s+eye)|look|remember)\b", re.I)


# Spoken or typed in one breath, what is told runs into what is asked ("My knee's sore again does it need ice", "Osk is
# getting married whats a good present"): the asking part goes. Only a question's own order of words starts one, and
# not after a word that takes it in ("I know what is wrong", "it depends how much is it").
_RUNS_INTO = _Rule(r"(?<=\w)\s+(?:and\s+|so\s+|but\s+)?(?=(?:(?:what|who|where|when|how)(?:'?s|\s+(?:is|are|do|does|did|can|should|would|will))\s+(?:a|an|the|my|i|we|you|it|that|they|he|she|good|some|\w+s)\b"
                   r"|how\s+(?:many|much|long|far|often|old|big|hot)\s+(?:\w+\s+){0,2}(?:do|does|did|is|are|can|should|will|would)\b|what\s+\w+\s+(?:do|does|is|are|should|can)\s+(?:i|you|we|it|they|the)\b"
                   r"|(?:do|does|did|is|are|can|could|should|will|would)\s+(?:it|you|they|i|we|he|she|that|this)\s+\w+|do\s+\w+s\s+\w+|any\s+(?:tips|ideas|advice)\b)\s*\S)", re.I)
_TAKES_IT_IN = _Rule(r"(?:\b(?:know|knew|knows|wonder|wondering|see|saw|ask|asked|asks|tell|told|tells|remember|forget|forgot|understand|decide|decided|idea|sure|care|matter|depends?|on|about|of|to|for|that|than|as|like|and|or|"
                     r"i|we|you|they|he|she|it|this|who|which|what|when|where|how|why|if|because|cos|so|not|never|always|also|just|only|really|love|hate|is|was|are|were|the|a|my|our|says?|said|thing|people|all|nor|neither|much|many|long|far|id|im|ive|ill|he'?d|she'?d|they'?d|we'?d|i'?d)|,)$", re.I)


_MY_AGE = _Rule(r"^\W*i'?\s?a?m\s+\d\d\W*$", re.I)


def _asked_off(sentence: str) -> str:
    """A told sentence without the question or the order it runs into, or the sentence as it is."""
    sentence = _order_off(sentence)
    for m in _RUNS_INTO.finditer(sentence):
        told = sentence[:m.start()]
        if (len(told.split()) >= 3 or _MY_AGE.search(told)) and not _TAKES_IT_IN.search(told) and len(stems(told) - _SMALL_TALK) >= 1:
            return told
    return sentence


def told_in(user_text: str, after_order: bool = False) -> list[str]:
    """The sentences of their message that tell of their life, in order: `untold` ones are out, but for a part that tells
    ("New number for the gate, 9042, who are they keeping out?"; "Remind me to fetch Ana, she lands at 6"). `after_order`: the turn before was an order or a remark to her (`_scrap`)."""
    out = []
    sentences = _sentences(user_text)
    for i, sentence in enumerate(sentences):
        if untold(sentence):
            asks_a_meal = (_ON_HAND.search(sentence) and _WHAT_MEAL.search(sentence) and not _HAS_A_NAME.search(sentence)
                           and not _HAS_A_MY.search(sentence) and event_date(sentence, date(2026, 1, 5)) is None)  # "I have eggs and rice, what can I make?"
            after_order = not sentence.endswith("?") and _of_her_doing(sentence)
            sentence = "" if asks_a_meal else _told_of(sentence) if sentence.endswith("?") else _told_after(sentence)
        elif after_order and _scrap(sentence):
            sentence = ""
        elif _ON_HAND.search(sentence) and (_IN_KITCHEN.search(sentence) or any(
                untold(s) and _ASKS_A_MEAL.search(s) for s in sentences[i + 1:i + 2])):
            sentence = ""
        elif i and _OF_THE_LAST.search(sentence) and untold(sentences[i - 1]) and len(sentences[i - 1]) + len(sentence) < 200:
            sentence = f"{sentences[i - 1]} {_asked_off(sentence)}"  # "Why a middle name? Mine's Isla": what is told is of what was asked
        else:
            sentence = _asked_off(sentence)
        if sentence:
            out.append(sentence)
    return out


def _told_after(sentence: str) -> str:
    if _of_her_doing(sentence):
        for m in _AND_TELLS.finditer(sentence):  # "I say that, I packed it in last week": the first that tells
            told = sentence[m.end():]
            if len(stems(told) - _SMALL_TALK) >= 1 and not untold(told):
                return told[:1].upper() + told[1:]
    return ""


_BREATH = _Rule(r"(?:[,;]\s+|\s+)(?=(?:and|but|so|because|which|she'?s|he'?s|i|i'?m|we|my|our|it'?s|they)\s)", re.I)


def _in_parts(sentence: str, limit: int) -> list[str]:
    """A sentence longer than `limit` in parts, each cut where a clause starts, or at a space when none does."""
    out = []
    while len(sentence) > limit:
        cuts = [f.end() for f in _BREATH.finditer(sentence) if limit // 3 <= f.end() <= limit]
        at = cuts[-1] if cuts else sentence.rfind(" ", 0, limit) + 1 or limit
        out.append(sentence[:at].rstrip(" ,;"))
        sentence = sentence[at:].strip()
    return [*out, sentence] if sentence else out


def _tells(chunk: str) -> bool:
    """Few words that still say what they like, where they live or who is theirs ("we got the keys!", "ramen all the way
    for me"): kept, though most of its words are common ones."""
    from . import knows

    return any(knows._shape(line) or knows._LIVES.search(line) or knows._WORKS.search(line) or knows._by_words(line)
               for line in (knows.as_you(s, True) for s in _sentences(chunk)))


def chunks_from(user_text: str, limit: int = 200, skip: Iterable[str] = (), after_order: bool = False) -> list[str]:
    """What he told her about his life, in his words, a message at a time (longer ones in parts of about `limit`
    characters, at sentence ends): questions and small talk are left out ("Night, Amika.", "How are you?"), and so is
    a part that only repeats what a rule kept already (`skip`: "My name is Sam."), and a passing moment
    (`_passing`)."""
    out: list[str] = []
    current: list[str] = []
    ends: set[str] = set()  # how a long breath ends, however few its words
    skip = set(skip)
    last = ""
    for sentence in told_in(user_text, after_order):
        if _OF_THE_LAST.search(straight(sentence)) and last and last not in current and len(last) + 1 + len(sentence) <= limit:
            sentence = f"{last} {sentence}"
        last = sentence
        if not sentence or (len(stems(sentence) - _SMALL_TALK) == 0 and not _feels(sentence)):
            continue
        if current and len(" ".join(current)) + 1 + len(sentence) > limit:
            out.append(" ".join(current))
            current = []
        *whole, sentence = _in_parts(sentence, limit)
        if whole:  # told in one long breath: nothing of it is lost
            out += [" ".join([*current, whole[0]])] if len(" ".join([*current, whole[0]])) <= limit else [" ".join(current), whole[0]]
            out += whole[1:]
            current = []
            ends.add(sentence)
        current.append(sentence)
    if current:
        out.append(" ".join(current))
    return [c for c in out if not all(s in skip for s in _sentences(c))
            and (c in ends or len(stems(c) - _SMALL_TALK) >= 2 or (len(c) >= 12 and (_feels(c) or _SAYS_MUCH.search(c))) or _tells(c))
            and not _passing(c)]


# A request to her, not news of their life ("Remind me tomorrow at 9am to send Odalys the proofs."): no thread, so no
# "how did it go?" after it (week-sim S7)
_ORDER = _Rule(r"^(?:(?:and|also|oh|actually|please|ok(?:ay)?)[,.]?\s+)*(?:can you\s+|could you\s+)?(?:remind me|add\b|"
               r"put\b|set (?:a|an|the|my) (?:timer|alarm|reminder)|cancel (?:the|my) (?:timer|alarm|reminder))", re.I)


# A passing moment's whole sentence. Only these shapes are dropped: any other short line is news of their life ("Dad
# died.", "Ana got engaged!", "Broken arm." are notes)
_MOMENT = _Rule(r"^(?:(?:right|ok(?:ay)?|anyway|so|well|and|just|oh)[,.]?\s+)*(?:(?:up|awake|back|home|"
                r"off)(?:\s+(?:early|late|again|now|already|home|to bed|to work|out|in bed))+|(?:bed|gym|bath|lunch|"
                r"dinner|breakfast|coffee|tea|nap|shower|snack|work)\s?time|(?:coffee|tea) number \w+|(?:another|"
                r"more|second|third|first) (?:coffee|tea)|(?:i\s+)?(?:really\s+)?need(?:ed)? (?:it|this|that|one|"
                r"(?:a|some|another|more)\s+(?:(?:hot|big|long|quick|strong|good)\s+)?(?:coffee|tea|bath|shower|nap|"
                r"snack))|(?:busy|quiet|long|slow|full|lazy) (?:day|week|morning|afternoon|evening|night|"
                r"weekend)(?: ahead| today| so far)?|(?:(?:i\s?'?m|we\s?'?re)\s+)?watching (?:the |some |a )?(?:rugby|football|cricket|tennis|"
                r"golf|match|game|news|tv|telly|film|movie|rain)|(?:let'?s talk about )?something else|"
                r"anyway)[.!…\s]*$", re.I)


_HABIT = _Rule(r"\b(?:every|each|always|usually|normally|most (?:days|mornings|evenings|nights|weeks)|(?:mon|tues|wednes|thurs|fri|satur|sun)days)\b", re.I)


def _stems_e(text: str) -> frozenset[str]:
    """The stems of a fact, and each that ends in e without it too: "cycling" finds "I cycle to work"."""
    found = stems(text)
    return found | {s[:-1] for s in found if len(s) > 3 and s.endswith("e")}


def _recall_stems(text: str) -> frozenset[str]:
    """The words a fact is found by: its own, less a verb that only says it was rescheduled ("Odalys moved the poster
    review to tomorrow" is not found by "the move", the move of house; week-sim S3)."""
    found = stems(_unwrapped(text))
    moved = _CHANGE_OBJECT.search(text)
    if moved and moved.group(0).split()[0].lower() in _RESCHEDULED:
        found = found - {stem(moved.group(0).split()[0])}
    return found


_RESCHEDULED = frozenset("moved pushed rescheduled shifted swapped bumped".split())


# A moment of the day, told to no end: it opens on a sigh or an "omg", supposes ("if I won the lottery"), or is of the
# weather, the bus or a stranger. One that names somebody, a day or a number, or has a "my" in it, is news.
_SIGHED = _Rule(r"^\W*(?:ugh+|omg|huh|ooh+|argh+|goodness(?:\s+me)?|gosh|blimey|whatever|meh|phew|eek|ew+|pff+t?|ha|nah|nope|brr+|oof|sigh)\b", re.I)
_SUPPOSES = _Rule(r"^\W*(?:(?:and|but|so)\s+)?if\s+(?:i|we)\s+(?:was|were|won|had|could|ever|got)\b.*\b(?:i|we)\s?'?(?:d|would|could|might)\b", re.I)
_OF_THE_DAY = _Rule(r"^\W*(?:(?:well|so|oh|right|and)\W+)*(?:(?:the|this|these|my|our)\s+(?:kettle|traffic|bus|train|tube|tram|lift|weather|rain|sun|wind|sky|wifi|signal|internet|fridge|house|room|feet|ears|brain|head|coffee|tea|dinner|lunch|toast)"
                    r"(?:'?s|\s+(?:is|are|was|were|has|have|isn'?t|aren'?t|won'?t))\s+(?!(?:at|in|on|near|by|called|under|behind|for|from|to|being|about)\b)|(?:traffic|weather)\s+(?:is|was)\b|(?:coffee|tea|dinner|lunch|toast|food|kettle)s?(?:'s|\s+is)?\s+(?:gone\s+)?(?:cold|ready|burnt|on)\b|"
                    r"it'?s\s+(?:\w+in[g']?\s+(?:it\s+)?down|raining|snowing|pouring|freezing|boiling|so|too|really)\b|"
                    r"(?:everyone|everybody|someone|somebody|people|some\s+\w+|(?:the|a|this|that)\s+(?:woman|man|guy|lady|bloke|kid|girl|boy|person|couple)\s+(?:next|beside|opposite|behind|in|on|at|sat|sitting|over))\b|"
                    r"(?:i'?m\s+|im\s+)?so\s+(?:tired|bored|hungry|sleepy|cold|hot|full|thirsty|done|over)\b|(?:right\s+)?(?:we'?re|i'?m|im)\s+(?:off\s+out|back|home)\b|(?:morning|evening|afternoon|night)\s+(?:love|all|you|sunshine|darling|pet|hun|mate)\b)", re.I)
_HAS_A_NAME = _Rule(r"(?<=[\w,'] )(?!(?:I|I'm|I've|I'd|I'll|OMG|LOL|TV)\b)[A-Z][a-z]")
_HAS_A_MY = _Rule(r"\b(?:my|our)\b(?!\s+(?:feet|ears|brain|head|legs|eyes|day|room|house|fridge|god)\b)", re.I)


# "Someone's left olives in the fridge and I can't abide them": what they think of a thing outlasts the moment
_TAKES_A_SIDE = _Rule(r"\bi\s+(?:(?:really|just|absolutely|still|always)\s+)*(?:love|like|hate|loathe|adore|prefer|enjoy|can'?t\s+(?:abide|stand|bear|eat|drink)|don'?t\s+(?:like|eat|drink|do))\b", re.I)


def _of_the_moment(sentence: str) -> bool:
    if _SUPPOSES.search(sentence):
        return True
    if not (_SIGHED.search(sentence) or _OF_THE_DAY.search(sentence)) or _TAKES_A_SIDE.search(sentence):
        return False
    return not (_HAS_A_NAME.search(sentence) or _HAS_A_MY.search(sentence) or any(c.isdigit() for c in sentence)
                or event_date(sentence, date(2026, 1, 5)) and not re.search(r"\b(?:today|tonight|this\s+\w+)\b", sentence, re.I))


# "she just screamed at a moth lmao": a moment they laugh at, with nobody named and nothing of their own in it
_LAUGHED_OFF = _Rule(r"^\W*(?:s?he|they|it|that|this)\b(?!.*\b(?:i|my|we|our)\b).*\b(?:lol|lmao|rofl|haha+|hehe+)\W*$", re.I)
_SHORT_WORDS = _Rule(r"[A-Za-z0-9'-]+")


def _passing(chunk: str) -> bool:
    """A passing moment, no note (week-sim S12: "Up early. Gym time.", "Coffee number one. I need it.", "And add cat
    food.", "Watching the rugby."): every sentence is one of `_MOMENT`'s shapes, or a short request to her (`_ORDER`,
    five words at most) with no name, day or number in it."""
    for sentence in _sentences(chunk):
        if _MOMENT.search(sentence) or _LAUGHED_OFF.search(sentence) or _of_the_moment(sentence):
            continue
        found = [m.group(0) for m in _SHORT_WORDS.finditer(sentence)]
        if not _ORDER.search(sentence) or len(found) > 5 or any(c.isdigit() for c in sentence):
            return False
        if any(w[0].isupper() for w in found[1:]) or event_date(sentence, date(2026, 1, 5)):
            return False
    return True


# One word that counts, and still something told: a liking of theirs ("I'm really into birdwatching these days."), or news
# of the one named just before ("She's doing her exams.")
_SAYS_MUCH = _Rule(r"^\W*(?:(?:i|we)(?:'m|\s+am|'re|\s+are)?\s+(?:(?:really|so|just|absolutely|totally|still|also|properly)\s+)*(?:into|love|like|enjoy|"
                   r"adore|hate|can'?t\s+stand|prefer|mad\s+about|obsessed\s+with|hooked\s+on)\s+(?!(?:it|that|this|him|her|them|you|to)\b)|"
                   r"(?:she|he|they)(?:'s|'re|'ve|\s+(?:is|are|has|have|was|were|got|works?|lives?|plays?|loves?|likes?|hates?))\s+)", re.I)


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


# "Remember I'm allergic to nuts": told, though it is said as an order; "do you remember my name" is not
_REMEMBER_THAT = _Rule(_LEADS + r"(?:(?:can|could|will|would)\s+you\s+)?(?:please\s+)?(?:don'?t\s+forget|remember)\b", re.I)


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
        asks = untold(s) and not _REMEMBER_THAT.search(s)  # "do you remember my name" with no mark asks
        if asks and not _his_name(s):
            s = _told_after(s)  # "Call me a nerd but I love spreadsheets": the order goes, what it tells stays
            if not s:
                continue
        s = _asked_off(s)
        if (name := _his_name(s)):
            out.append(("name", "core", f"Their name is {name}."))
        if m := _FAVORITE.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"favorite:{thing}", "said", f"Their favorite {thing} is {m.group(2).strip()}."))
        elif m := _NAMED.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"named:{thing}", "said", f"Their {thing} is called {m.group(2).strip()}."))
        supposed = _SUPPOSED.search(s) is not None  # "If I moved to Leeds I'd miss the moors." is no home
        if (m := _MOVED.search(s)) and not supposed and not _not_a_home(where := _place(m.group(1))):
            out.append(("home", "core", f"They live in {where} (they moved there)."))
        elif (m := _HOME.search(s)) and not _not_a_home(where := _place(m.group(1))):
            out.append(("home", "core", f"They said they live in or come from {where}."))
        if m := _BIRTHDAY.search(s):
            out.append(("birthday", "core", f"Their birthday is {m.group(1).strip()}."))
        if m := _WORK.search(s):
            out.append(("work", "core", f"About their work, they said: \"I {m.group(0).strip()[2:]}\""))
        elif (m := _NEW_WORK.search(s)) and not supposed and not _NOT_A_PLACE.search(where := _place(m.group(1))):
            out.append(("work", "core", f"They work at {where} now (a new job)."))
        if m := _REMEMBER.search(s):
            said = m.group(1).strip()
            out.append((_key_for(said, "diet" if is_diet(said) else "asked"), "said", f"They asked you to remember: \"{said}\""))
        elif is_diet(s):
            out.append((_key_for(s, "diet"), "said", f"They said: \"{s[:1].upper() + s[1:]}\""))
        elif m := _LIKES.search(s):
            said = m.group(0).strip()
            out.append((_key_for(said, "likes"), "said", f"They said: \"{said[:1].upper() + said[1:]}\""))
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
# One that can only mean how it was ("What time was it originally?", "before it moved"; not "before the dentist"): what
# replaced the window it is answered from is left out, so the new day is not read as the old one (week-sim round)
_WAS_ASKED = _Rule(r"\b(?:(?:i|we|they|he|she)\s+(?:\w+ly\s+)?used\s+to|(?:did|didn'?t)\s+(?:i|we|they|he|she)\s+(?:\w+ly\s+)?use\s+to|original(?:ly)?|to\s+begin\s+with|first\s+(?:date|day|slot)|"
                   r"(?:first|initially)\s+(?:booked|planned|supposed|meant|due|set|scheduled)|before\s+(?:(?:i|we|it|they|he|she|that|this)\s+(?:(?:got|was|were|had|have|has)\s+)?(?:been\s+)?(?:moved|changed|switched|shifted|pushed|rescheduled|swapped|bumped|quit|stopped|gave up)|the\s+(?:move|change|switch)))\b", re.I)
_WAS_STEMS = stems("original originally first initially booked planned supposed meant scheduled use moved changed")
_ASKING = _Rule(r"\?\s*$|^\W*(?:where|what|who|which|when|how|did|was|were|do|does|is|are)\b", re.I)
# A question about when they told her something ("When did I tell you about the leak?"): her lines carry the day each
# was said (TOLD_LINE), on this question only, so she can answer it ("You told me on Tuesday"); memory-max step 3.
_TOLD_WHEN = _Rule(r"\bwhen\b[^.?!]{0,30}\b(?:i|we)\s+(?:first\s+|last\s+)?(?:tell|told|mention(?:ed)?|say|said)\b", re.I)
TOLD_LINE = "{text} (told you on {day})"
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
# "Forget that" said to her as the whole message (ForgetSpoken.swift reads the same): an opener, the ask, a closer. "Forget
# it", "never mind", "drop it" are no ask: people say them to let a thing go.
_FORGET_ALL = _Rule(
    r"(?:(?:oh|ok|okay|actually|wait|no|hmm|um|amika|hey amika|please|so|right|sorry)\s)*"
    r"(?:(?:please\s|can you\s|could you\s|would you\s|just\s)*)"
    r"(?:forget (?:that|about that|what i (?:just )?(?:said|told you)|i said that|i (?:just )?said that)"
    r"|don't remember that|scratch that from your memory|delete that from your memory)"
    r"(?:\s(?:please|amika|thanks|thank you|okay|ok|for me|for good|forever|completely))*")
# Their answer to her question, the whole message: only a clear yes deletes ("thanks", "it" and "ok" are none). "Forget it"
# alone lets the question go, so it keeps the message; after a yes ("Yes, forget it") it is a yes.
_FORGET_YES = _Rule(r"(?:yes|yeah|yep|yup)(?: (?:yes|please|amika|do it|forget it))*|(?:please )?do it(?: (?:please|amika))*")
# All a yes may hold: a to z, spaces and plain punctuation. Any other sign ("Yes\uff1f", "Yes \u274c") makes it no clear yes.
_YES_MARKS = _Rule(r"[A-Za-z' \t\r\n\u00a0.,!;:\u2026\u2013\u2014-]*")
_FORGET_NO = _Rule(r"(?:no|nope|nah)(?: (?:no|thanks|thank you|please|amika|don't|leave it|keep it))*|"
                   r"(?:please )?(?:don't|leave it|keep it|forget it|never ?mind)(?: (?:please|amika))*")
# What she does not read aloud: health, sex, money, the law, loss, faith, a number or a password, and anything low.
_PRIVATE = _Rule(
    r"\b(?:doctor\w*|gp|hospital\w*|clinic\w*|diagnos\w*|cancer\w*|tumou?r\w*|hiv|aids|sti|std|herpes|pregnan\w*|miscarr\w*|"
    r"abort\w*|ivf|fertility|depress\w*|anxi\w*|bipolar|adhd|autis\w*|therap\w*|counsell?\w*|psych\w*|medic\w*|pills?|"
    r"tablets?|prescri\w*|dos(?:e|es|age)|insulin|surg\w*|operation|ill|illness\w*|sick\w*|disease\w*|disorder\w*|condition|"
    r"blood|biops\w*|scans?|symptom\w*|infect\w*|rash\w*|lump\w*|pain\w*|hurt\w*|injur\w*|periods?|weight|overweight|sex\w*|"
    r"gay|lesbian|bisexual|trans\w*|queer|virgin\w*|porn\w*|affair\w*|cheat\w*|divorc\w*|separat\w*|abus\w*|assault\w*|rap(?:e|ed|ist)|"
    r"violen\w*|hit|drunk|drinking|alcohol\w*|drugs?|cocaine|weed|addict\w*|rehab|gambl\w*|debts?|owe[sd]?|bankrupt\w*|"
    r"loans?|salar\w*|wages?|sacked|fired|redundan\w*|arrest\w*|police|court|prison|jail|crim\w*|lawyer\w*|solicitor\w*|"
    r"immigra\w*|asylum|visa|religi\w*|church|mosque|synagogue|temple|funeral\w*|died|dead|death|die|dying|kill\w*|"
    r"suicid\w*|secret\w*|asham\w*|embarrass\w*|passed away|laid off|bab(?:y|ies)|ex|lie[ds]?|lying|cr(?:y|ied|ying)|mortgage|vot(?:e|ed|ing)|"
    r"password\w*|passcode\w*|pin|crush|kiss\w*|slept|naked|nudes?|stole|steal\w*|hate[ds]?|\d+\w*)\b", re.I)
_GREETING = _Rule(r"^\W*(?:hi|hey|hello|hiya|heya|hey there|yo|howdy|morning|evening|afternoon|good (?:morning|afternoon|evening|day))"
                       r"\b[\s,!.~-]*(?:amika\b)?[\s,!.~-]*", re.I)
_HOW_ARE_YOU = _Rule(r"^(?:how(?:'s| is| are| was|'re)? (?:you|ya|u|it going|things|your day|life|everything|you doing)|"
                          r"what'?s up|whats up|you (?:there|around|okay|ok|up)|how have you been|how'?ve you been)\b", re.I)
_WHEN_WORDS = frozenset(stem(w) for w in _WEEKDAYS + _MONTHS + ("next", "week", "tomorrow", "tonight", "today", "weekend",
                                                                 "morning", "afternoon", "evening", "coming", "soon"))


def _topic(text: str) -> frozenset[str]:
    """What a thread is about: its words that carry meaning, without the days and the small talk."""
    return stems(text) - _WHEN_WORDS - _SMALL_TALK - _SAID_WORDS


def _plain(text: str) -> str:
    """Their words for a closed grammar: lower case, one apostrophe, no punctuation. A digit, or a letter past a to z,
    stays as "#", which no grammar here holds: "Yes, 42." is no yes."""
    return " ".join(re.sub(r"[^a-z'# ]+", " ", re.sub(r"(?![a-z])[^\W_]", "#", straight(text).lower().replace("#", " "))).split())


def asks_forget(text: str) -> bool:
    """The whole message asks her to forget ("Okay, forget that please.")."""
    return _FORGET_ALL.fullmatch(_plain(text)) is not None


FORGET_LATER = "Let's leave that one for now. We can come back to it later."  # crisis_care.LATER, word for word
FORGET_QUOTE = 80  # their words in her question, on one line


@dataclass(frozen=True)
class ForgetSaid:
    """What came of "forget that" (`MemoryStore.forget_spoken`): gone | ask | none | kept | failed | later, and her line."""
    state: str
    quote: str = ""           # ask: their own words, on one line
    private: bool = False     # ask: she does not read them aloud
    left: int = 0             # gone: how many other things they said still hold a sentence of it
    turns: tuple[str, ...] = ()  # the turns that went: that message, and the one she asked her question in
    texts: tuple[str, ...] = ()  # their words that went

    @property
    def line(self) -> str:
        """What she says aloud."""
        return forget_line(self.state, self.quote, self.private, self.left)

    @property
    def shown(self) -> str:
        """What the screen shows: the same, with their words where she does not read them aloud."""
        return forget_line(self.state, self.quote, False, self.left)


def forget_quote(text: str) -> str:
    """Their words for her question, cut to one line."""
    said = one_line(text, 1200).replace('"', "'")
    return said if len(said) <= FORGET_QUOTE else said[:FORGET_QUOTE - 1].rstrip() + "\u2026"


def forget_private(text: str) -> bool:
    return bool(_PRIVATE.search(text) or _DISTRESS.search(text) or _LOW.search(text))


def forget_line(state: str, quote: str = "", private: bool = False, left: int = 0) -> str:
    """Her closed line (ForgetSpoken.swift `line` says the same). "forgotten" only for `gone`: read back and not there."""
    if state == "gone":
        line = "Okay, I've forgotten what you just told me."
        if left:
            things = "1 other thing you said" if left == 1 else f"{left} other things you said"
            line += f" {things} may still mention it. You can check in Memory on your iPhone."
        return line
    if state == "ask" and private:
        return "Forget the last thing you said? It's on the screen."
    if state == "ask":
        return f'Forget "{quote}"?' if quote else "Forget the last thing you said?"
    if state == "kept":
        return "Okay, I'm keeping it."
    if state == "later":
        return FORGET_LATER
    if state == "failed":
        return "I couldn't forget that just now, so I still have it. Please try again."
    return "I can't find your last message in my memory, so I haven't deleted anything. You can check in Memory on your iPhone."


def _same_words(text: str) -> str:
    """Words and numbers only, lower case: two copies of the same words are the same."""
    return " ".join(re.findall(r"[^\W_]+", straight(text).lower()))


def _forget_answer(text: str) -> Optional[bool]:
    """Their answer to her question: a clear yes, a no, or None (any other message)."""
    said = _plain(text)
    if "?" in text:
        return None
    if _FORGET_YES.fullmatch(said):
        return True if _YES_MARKS.fullmatch(straight(text)) else None
    return False if _FORGET_NO.fullmatch(said) else None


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


# "My husband is Portuguese": where someone is from or what they believe, not what they are called
_A_PEOPLE = frozenset("""American Australian Austrian Bangladeshi Belgian Black Brazilian British Buddhist Bulgarian Canadian Catholic
Chinese Colombian Croatian Cuban Czech Danish Dutch Egyptian English Ethiopian Filipino Finnish French German Ghanaian Greek Gujarati
Hindu Hungarian Indian Indonesian Iranian Iraqi Irish Italian Jamaican Japanese Jewish Kenyan Korean Lebanese Lithuanian Malaysian
Mexican Moroccan Muslim Nepali Nigerian Norwegian Pakistani Peruvian Polish Portuguese Punjabi Romanian Russian Scottish Serbian Sikh
Somali Spanish Swedish Swiss Syrian Thai Turkish Ukrainian Vietnamese Welsh""".split())


def people_from(user_text: str, known: dict[str, str]) -> list[tuple[str, str]]:
    """(name, relation) for the people his words name: "my sister Nora", "my boss there is Priya", "Jake is my best
    friend", "Nora has a baby boy called Leo" (Nora's son: his nephew when Nora is his sister or brother)."""
    found: list[tuple[str, str]] = []
    text = one_line(user_text, 1200)
    for m in _PERSON.finditer(text):
        name = m.group(2)
        if name.split()[-1] not in _NOT_A_NAME and name not in _A_PEOPLE:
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
    return f"{name} is their {relation}." if "'" not in straight(relation) else f"{name} is {relation}."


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
_LEARNED_NAME = _Rule(r"\b(?:(?:his|their) name is|(?:his|their) name\s?'?s|he is called|he\s?'?s called|he is named|he\s?'?s named|he goes by|"
                      r"they(?:\s+are|\s?'?re) (?:called|named)|they go by)\s+([^\s.,!?;:]+)", re.I)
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
_LEARNED_LIKE = _Rule(r"\b(?:(?:he|they)\s+(?:(?:really|also|still|truly|especially|absolutely|always|deeply)\s+)*(?:likes?|loves?|enjoys?|adores?|hates?|dislikes?|detests?|despises?|prefers?|can'?t\s+stand|cannot\s+stand|do(?:es)?\s*n[o']?t\s+like|(?:is|are)\s+(?:a\s+(?:big\s+|huge\s+)?fan\s+of|into|fond\s+of|passionate\s+about|crazy\s+about|obsessed\s+with))|(?:his|their)\s+(?:(?:all[\s-]time|very)\s+)?favou?rite)\b", re.I)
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
_LEARNED_DISLIKE = _Rule(r"\b(?:dislikes?|hates?|detests?|despises?|can'?t\s+stand|cannot\s+stand|do(?:es)?\s*n[o']?t\s+like"
                         r"|(?:is|are)\s+not\s+a\s+fan)\b", re.I)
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


def _borne_out(text: str, said: str) -> bool:
    """Whether a line her mind drew is in what they told her in `said`: at least half its words that carry meaning are in the
    part that tells of their life, and no liking is given them that they did not say."""
    told = " ".join(told_in(said))
    of = stems(text) - _SAID_WORDS - _SMALL_TALK
    return bool(of) and 2 * len(of & stems(told)) >= len(of) and not unliked(text, told) and bool(not _LEARNED_LIKE.search(text) or _LIKING_WORD.search(told))


# A learned line that places him ("He moved to March.", "His location is March.", learn-shapes run 47692927184 line 11,
# round 19), and the word it places him at.
_LEARNED_PLACE = _Rule(r"\b(?:they\s+(?:live|lived|moved|move|come from|came from|grew up|stay|are (?:living|moving|from|based|staying))|"
                       r"he\s+(?:lives|lived|is living|moved|is moving|moves|is from|comes from|came from|grew up|is based|"
                       r"is staying|stays)|he\s?'?s\s+(?:living|moving|from|based|staying)|(?:his|their)\s+(?:location|home|hometown|"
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
            name = w[:1].isupper() and (index > 0 or initial) and w not in ("I", "He", "His", "Him", "They", "Their", "Them")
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


_DAY_PARTS = frozenset(stem(w) for w in "morning afternoon evening week weekend".split())
_DAY_PART_LEAD = frozenset("this next last every each on".split())
_NO_DAY_LEAD = frozenset("on at by this next from until till for in coming before after the of around about".split())


_WHEN_PARTS = _Rule(r"[A-Za-z0-9][A-Za-z0-9':.-]*[A-Za-z0-9]|[A-Za-z0-9]|[^\sA-Za-z0-9]")


def _without_when(text: str) -> str:
    """Their words without the days, dates and times in them ("I've got a job interview at Marlowe Labs on Wednesday.
    Junior engineer." is "I've got a job interview at Marlowe Labs. Junior engineer."): what an event was, not when."""
    parts = [m.group(0) for m in _WHEN_PARTS.finditer(text)]
    gone = [bool(re.search(r"\d", w)) or w.lower() in ("am", "pm") or stem(w) in _WHEN_WORDS for w in parts]
    for i, w in enumerate(parts):  # a part of the day goes with its day ("Friday morning"), not out of a name ("open evening")
        if stem(w) in _DAY_PARTS and not (i and gone[i - 1]) and not (i + 1 < len(parts) and gone[i + 1]):
            gone[i] = bool(i) and parts[i - 1].lower() in _DAY_PART_LEAD
            if i > 1 and parts[i - 1].lower() == "the" and parts[i - 2].lower() == "in":  # "in the morning"
                gone[i] = gone[i - 1] = True
    for i in range(len(parts) - 2, -1, -1):  # "on" before a day that went, "at" before a time, and "is" before both
        if not gone[i] and (parts[i].lower() in _NO_DAY_LEAD or parts[i].lower() in ("is", "are")) and gone[i + 1]:
            gone[i] = True
    out = ""
    for w, g in zip(parts, gone):
        if g:
            continue
        out += w if (re.fullmatch(r"[^\sA-Za-z0-9]", w) and w not in "(\"“") or not out else " " + w
    return re.sub(r"([,;:])(?=[.!?])|^[,;:.\s]+", "", out).strip()


def _moved_words(old: str, words: str) -> str:
    """The words a moved event is kept under: theirs that moved it (week-sim M5), and, when the old words said more
    of what it is than these do, those old words with their day and time left out, marked as earlier ("Not Saturday,
    sorry, it's Friday. (earlier: I'm getting my hair cut.)"). Never their old sentence with a new day put in (S1)."""
    words = one_line(words)
    more = {w for w in _topic(old) - _topic(words) - _CHANGE_WORDS - _PUT_RIGHT_WORDS - _CANCEL_WORDS
            if not any(c.isdigit() for c in w) and w not in ("am", "pm")}
    earlier = _without_when(old) if more else ""
    return f"{words} (earlier: {earlier})" if earlier else words


# ------------------------------------------------------------------------------------------------ what a question asks
# memory-max, 2026-12-23: what they said is found by what it is about, not only by its words ("What do I do for a living?"
# finds "I drive buses"); for the person it is about ("my aunt" is Philippa); and an older word on a thing is given with
# its day when a later one is given too. MemoryAsk.swift is the same.
_TOPICS_FILE = _GIVEN_NAMES_FILE.with_name("topics.txt")


@dataclass(frozen=True)
class _Terms:
    """One side of a line of topics.txt: single words by their stems, more words as they stand, patterns."""
    stems: frozenset[str]
    phrases: tuple[str, ...]
    rules: tuple[_Rule, ...]

    def hits(self, text: str, plain: str, held: frozenset[str]) -> bool:
        return not self.stems.isdisjoint(held) or any(p in plain for p in self.phrases) or any(r.search(text) for r in self.rules)


def _terms(cell: str) -> _Terms:
    found = [t.strip() for t in cell.split(", ") if t.strip()]
    plain = [t for t in found if t[0] != "~"]
    return _Terms(frozenset(stem(t) for t in plain if " " not in t), tuple(f" {t} " for t in plain if " " in t),
                  tuple(_Rule(t[1:], re.I) for t in found if t[0] == "~"))


@functools.lru_cache(maxsize=1)
def _topics() -> tuple[tuple[str, _Terms, _Terms], ...]:
    """topics.txt, the words of a question and of a note for each topic. A file that cannot be read is no topics."""
    try:
        lines = _TOPICS_FILE.read_text(encoding="utf-8").splitlines()
    except (OSError, UnicodeDecodeError):
        return ()
    rows = [line.split(" | ") for line in lines if line.strip() and not line.startswith("#")]
    return tuple((f"#{row[0].strip()}", _terms(row[1]), _terms(row[2])) for row in rows if len(row) == 3)


_POSSESSIVE = _Rule(r"'s$")
_PLAIN_WORD = _Rule(r"[a-z0-9']+")


def _plain_words(text: str) -> tuple[str, frozenset[str]]:
    """The words of `text` as they stand, one space around each, and the stems of all of them, small words too."""
    found = [m.group(0) for m in _PLAIN_WORD.finditer(straight(text).lower())]
    return f" {' '.join(found)} ", frozenset(stem(w) for w in found)


def topics_asked(message: str) -> frozenset[str]:
    """The topics a question of theirs asks about."""
    plain, held = _plain_words(message)
    return frozenset(name for name, asked, _said in _topics() if asked.hits(message, plain, held))


# Who does what for them, or is what to them: beside `_RELATIONS`, the people known by what they do.
_ROLES = (*_RELATIONS, "plumber", "electrician", "builder", "vet", "dentist", "landlady", "physio", "physiotherapist", "midwife",
          "counsellor", "counselor", "supervisor", "mechanic", "hairdresser", "barber", "cleaner", "gardener", "solicitor", "lawyer",
          "accountant", "tutor", "instructor", "conductor", "surgeon", "nurse", "postman", "postie", "milkman", "roofer",
          "decorator", "joiner", "carpenter", "plasterer", "locksmith", "nanny", "childminder", "babysitter", "tenant", "lodger",
          "caretaker", "vicar", "priest", "optician", "gp", "consultant", "trainer", "headteacher", "headmaster",
          "headmistress", "godmother", "godfather", "godson", "goddaughter", "stepson", "stepdaughter", "stepsister",
          "stepbrother", "fiance", "fiancee", "auntie", "aunty", "mother-in-law", "father-in-law", "sister-in-law",
          "brother-in-law", "apprentice", "intern", "assistant", "chef", "baker", "butcher", "farmer", "florist", "tailor",
          "pharmacist", "osteopath", "chiropractor", "podiatrist", "hygienist", "social worker", "carer", "choirmaster")
_ROLE = "|".join(sorted((re.escape(r) for r in _ROLES), key=len, reverse=True))
_ROLE_STEMS = frozenset(stem(r.split()[-1]) for r in _ROLES)
_CALLED_NAME = _NAME_WORD + r"(?:\s+[A-Z][a-z'\-]+)?"
_ROLE_NAMES = (
    # "the plumber's called Des", "my landlord is Mr Pellow", "the vet, Dr Moss", "aunt Philippa", "my physio Ingrid"
    (_Rule(rf"\b(?i:({_ROLE}))(?:'s\s+(?i:called|named)|\s+(?i:is|was)(?:\s+(?i:called|named))?|'s\s+name\s+(?i:is)|'s|\s*,|\s*\()?\s+({_CALLED_NAME})"), 1, 2),
    # "seeing a counsellor on Friday, she's called Bettany"
    (_Rule(rf"\b(?i:({_ROLE}))\b[^.?!]{{0,60}}?\b(?i:he|she|they)(?:'s|'re|\s+(?i:is|are))\s+(?i:called|named)\s+({_CALLED_NAME})"), 1, 2),
    # "Gethin, that's my supervisor", "Des the plumber", "Big Sal, mechanic at ours", "Rosa is our vet"
    (_Rule(rf"\b({_NAME_WORD})(?:\s*,\s*|\s*\(\s*|\s+)(?:(?i:that's|who's|who\s+is|he's|she's|is|was)\s+)?(?:(?i:my|our|the|a|an)\s+)(?:(?i:new|old|lovely|big|little|older|younger)\s+)?(?i:({_ROLE}))\b(?!')"), 2, 1),
    (_Rule(rf"\b({_NAME_WORD})\s*,\s*(?i:({_ROLE}))\b(?!')"), 2, 1),
    (_Rule(rf"\b({_NAME_WORD})'s\s+(?i:my|our|the)\s+(?:(?i:new|old|lovely|big|little|older|younger)\s+)?(?i:({_ROLE}))\b(?!')"), 2, 1),
    # "miss pelham, that's Wren's teacher": after what they are called by, a name in small letters is one
    (_Rule(rf"\b(?i:(?:miss|mr|mrs|ms|dr)\.?\s+([a-z][\w-]+))\s*,\s*(?i:that's|who's|who\s+is|he's|she's)\s+(?:(?i:my|our|the|a|an)|[A-Z][\w-]+'s)\s+(?i:({_ROLE}))\b(?!')"), 2, 1),
    # "Mr Pellow finally came, my landlord that is"
    (_Rule(rf"\b({_NAME_WORD})\b[^.?!,]{{0,50}},\s*(?i:my|our|the)\s+(?i:({_ROLE}))\b(?=\s*(?:(?i:that\s+is|he\s+is|she\s+is|btw))?\s*(?:[.,!?)]|$))"), 2, 1),
)


@functools.lru_cache(maxsize=20_000)
def names_of_roles(text: str) -> tuple[tuple[str, str], ...]:
    """(what they are, their name) for each person a note names by both, by their stems: "aunt Philippa's got shingles":
    (aunt, philippa). "Mr Pellow, my landlord": (landlord, pellow)."""
    found: list[tuple[str, str]] = []
    for rule, role, name in _ROLE_NAMES:
        for m in rule.finditer(text):
            called = [w for w in m.group(name).split() if w.rstrip(".") not in ("Mr", "Mrs", "Ms", "Miss", "Dr")]
            if not called or called[0] in _NOT_A_NAME or _POSSESSIVE.sub("", called[0].lower()) in _ROLES:
                continue
            pair = (stem(m.group(role).lower().split()[-1]), stem(called[0]))
            if pair not in found:
                found.append(pair)
    return tuple(found)


_FIRST_PERSON = _Rule(r"\b(?:i|i'm|i've|i'll|i'd|im|ive|me|my|mine|myself|we|we're|we've|we'll|our|ours|us)\b", re.I)
_MY_SOMEONE = _Rule(rf"\b(?:my|our)\s+(?:(?:little|big|older|younger|old|new|lovely|best|ex)\s+)?(?:{_ROLE})\b(?:\s+[A-Z][\w-]+)?", re.I)
_SOMEONE = _Rule(rf"\b(?:{_ROLE}|granddad|grandad|gran|nan|nana)\b", re.I)


@functools.lru_cache(maxsize=20_000)
def is_anothers(text: str) -> bool:
    """Whether a note speaks of someone else only: "Ines turns 36 on the 19th", "my sister's got a red estate". Not one
    with a word of their own in it ("Ines and I ..."), nor one that names nobody."""
    said = straight(text)
    own = _MY_SOMEONE.sub(" ", said)
    if _FIRST_PERSON.search(own):
        return False
    if own != said or _SOMEONE.search(own):
        return True
    # a capital inside a sentence may be a place or a day: only a given name counts, or who opens it with a thing of theirs
    words = {w for m in _TOKEN.finditer(own) if (w := _POSSESSIVE.sub("", m.group(0)))[:1].isupper()}
    return any(w.lower() in _KIN or _folded(w.lower()) in _given_names() for w in words) or bool(_OPENS_WITH.search(own))


# "Posy's birthday is 3 April", "Jory's got the dentist": a name nobody listed opens it, with a thing only someone has
_OPENS_WITH = _Rule(r"^\W*(?!(?i:they|it)\b)(?!(?i:that|there|what|who|he|she|here|let|how|when|where|everything|everyone|everybody|nothing|something|someone|nobody|work|dinner|lunch|tea|today|tomorrow|tonight|weather|traffic|car|house|boiler|head|life|washing|dog|cat|kettle|phone|laptop|internet|wifi|oven|bus|train|alarm|roof|door|heating|fridge|shower|school|bike|van|telly|back|knee|summer|winter|spring|autumn|christmas|easter)'s)[A-Z][\w-]+(?:'s\s+(?:\w+ing|\w+ed|been|gone|given|taken|left|quit|lost|broken|bought|found)\b|'s\s+(?:(?:new|old|big)\s+)?(?:birthday|exam|appointment|operation|surgery|wedding|party|job|car|house|flat|"
                    r"mum|mam|dad|sister|brother|scared|afraid|allergic|volunteering|training|studying|learning|pregnant|expecting|moving|leaving|retiring|"
                    r"got\s+(?:the|an?|his|her|their)\b)|\s+(?:turns|lives|works|likes|loves|hates|wants|moved|said|says|told|thinks|got\s+(?:an?|the|his|her|their|promoted|engaged|married))\b)")
_SMALL_NAME = _Rule(r"^\W*(?:(?:so|and|oh|but)\s+)*([a-z][\w-]+)'s\b", re.I)
_ALSO_A_WORD = frozenset("basil daisy dale dean drew gene ginger glen heath heather holly iris ivy jade jay lily max miles olive pearl prince princess "
                         "reed robin ruby sage sandy sunny victor violet".split())
# "it's Wren's birthday on the 5th", "imke's nursing exam's the 19th of may": a thing only someone has, and whose it is
_THING_OF = _Rule(r"\b(?!(?:car|van|bike|motorbike|house|flat|dog|cat|boat|boss|it|that|there|what|who|he|she|here|let|how|when|where|today|tomorrow|tonight|yesterday|week|month|year|summer|winter|spring|autumn|weekend|"
                  r"everyone|everybody|someone|somebody|nobody|one|else|work|school|company|world|day)'s)([a-z][\w-]+)'s\s+(?:(?!(?:a|an|the|my|our|not|no|got|in|on|at)\b)[\w-]+\s+)?"
                  r"(?:birthday|exam|appointment|operation|surgery|wedding|baby|car|bike|house|flat|storage\s+unit|mot)\b", re.I)
# "gave Marguerite my key", "took Posy up the lighthouse": who did it is them
_IMPLIED_ME = _Rule(r"^\W*(?:(?:so|and|just|finally|oh|then)\s+)*(?:gave|took|got|made|went|saw|met|told|rang|phoned|texted|had|picked|bought|lent|walked|helped|paid|"
                    r"fixed|drove|finished|started|found|lost|left|put|sent|booked|visited|dropped|ran|played|cooked|watched|sold)\b(?!\s+(?:is|was|called)\b)", re.I)
_SEEN_THERE = _Rule(r"(?<=\bmy )(?:dentist|doctor|gp|vet|optician|physio|hygienist|hairdresser|barber|osteopath|chiropractor|podiatrist|midwife|consultant)\b(?!'s\s+(?:a|called|name)\b)", re.I)
_THEIR_LOVE = _Rule(r"\bis (?:his|her|their) (?:partner|husband|wife|girlfriend|boyfriend|spouse|fianc[eé]e?)\b", re.I)  # comes first of the people
# "vet put him on the scales" is of him
_SEEN_BY = _Rule(r"^\W*(?:(?:so|and|the)\s+)*(?:vet|doctor|doc|gp|nurse|dentist|midwife|groomer|teacher)\b(?!')", re.I)
_AND_ME = _Rule(r"\b[A-Z][\w-]+\s+and\s+(?:i|me)\b|\b(?:me|i)\s+and\b", re.I)


@functools.lru_cache(maxsize=20_000)
def whose(text: str) -> str:
    """Who a note is about first: "mine" ("my dentist's on 14 April", "Mia and I ..."), the stem of a name or of what
    someone is to them ("Ines turns 36 ..., so I'm always skint": ines; "my sister's got ...": sister), "" when it does not say."""
    said = straight(text)
    if _AND_ME.search(said) or _IMPLIED_ME.search(said):
        return "mine"
    if (m := _OPENS_WITH.search(said)) is not None:
        return stem(_POSSESSIVE.sub("", _TOKEN.search(said).group(0)).lower())
    if (m := _SMALL_NAME.search(said)) is not None and m.group(1).lower() in _given_names() and m.group(1).lower() not in _ALSO_A_WORD:
        return stem(m.group(1).lower())  # "thea's putting 200 a month away"
    said = _SEEN_THERE.sub(" ", said)  # "my dentist's on 14 April" is an appointment of theirs
    someone = _MY_SOMEONE.search(said) or _SOMEONE.search(said)
    me = _FIRST_PERSON.search(said)
    names = (m for m in _TOKEN.finditer(said) if m.group(0)[:1].isupper()
             and _folded(_POSSESSIVE.sub("", m.group(0)).lower()) in _given_names())
    name = next(names, None)
    thing = _THING_OF.search(said)
    first = min((m for m in (someone, me, name, thing) if m is not None), key=lambda m: m.start(), default=None)
    if first is None:
        return ""
    if first is someone:
        return stem(_POSSESSIVE.sub("", (_SOMEONE.search(first.group(0)) or first).group(0).lower()).split()[-1])
    if first is thing:
        return stem(first.group(1).lower())
    return "mine" if first is me else stem(_POSSESSIVE.sub("", first.group(0)).lower())


JUST_TOLD_TURNS, JUST_TOLD_MINUTES = 6, 60  # how far back she looks for what they told her and she has not learned yet
PRONOUN_MINUTES = 180
_CAPITALS = _Rule(r"\b[A-Z]{2,5}s?\b")
_ROLE_OF = _Rule(rf"\b(?!(?i:what|who|where|when|how|it|that|there|here)'s)([A-Z][\w-]+)'s\s+(?:(?i:new|old)\s+)?(?i:({_ROLE}))\b(?!')")
_TITLE_STEMS = frozenset(stem(w) for w in ("mr", "mrs", "ms", "dr"))  # "Mrs Bell" is not Mrs Hale
# "Who's Pim?": the note that says what someone is to them; "Where does my gran live?": the one that names a place
_WHO_IS = _Rule(r"^\W*(?i:(?:(?:hey|ok|okay|so|remind\s+me|amika)\W+)*who(?:'s|\s+is|\s+was)?)\s+[A-Z][\w-]+(?i:\s+is|\s+was|\W*$|\s+to\s+me)")
_WHERE_ASKED = _Rule(r"\bwhere\b|\bwhich\s+(?:town|city|village|place|street)\b", re.I)
_PLACE_NAMED = _Rule(r"\b(?:in|at|on|to|into|from|near|of|by)\s+(?:the\s+)?(?!(?:Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day|(?:January|February|March|April|May|June|July|August|September|October|November|December|Christmas|Easter)\b)[A-Z][a-z]")
_ONE = frozenset({"#bedroom", "#commute", "#hours"})  # on these one thing is true at a time: the later note is how it is now
# "The baths are shut till winter, so the bike it is": what a later note ends is what the older one says they do there
_ENDED = _Rule(r"\b(?:shut|shuts|closed|closing|shutting|folded|gone\s+bust|cancelled|canceled|scrapped|packed\s+(?:it\s+)?in|disbanded|no\s+longer|stopped)\b", re.I)
_MONEY = _Rule(r"[£$€]\s?\d|\b\d[\d,.]*\s*(?:quid|pounds?|euros?|dollars?|grand|k)\b", re.I)
_HOW_MUCH = _Rule(r"\bhow\s+much\b|\b(?:cost|costs|costing|price)\b", re.I)
_NO_TRACE = _Rule(r"\b(?:not\s+a\s+(?:trace|sign)\s+of|no\s+(?:sign|trace)\s+of|no\s+more|cured\s+of|rid\s+of|over)\s+(?:that|the|her|his|my|their)\s+([\w-]+)", re.I)
_AN_HOUR = _Rule(r"\b(?:at|to|till|until|for)\s+(?:about\s+)?(?:\d|half|quarter|noon|midday)", re.I)
_THE_THING = _Rule(r"\bthe\s+([\w-]+)", re.I)
_PUT_THERE = _Rule(r"\b(?:in|at|on|under|behind|inside|by|with|borrowed|lent|moved|took)\b", re.I)
RARE = 5  # a word in at most this many notes says which thing a note is of
ANSWERS = 1.4  # how much better a note fits when it has the kind of answer asked for
# Topics on which many things are true at once: a later note on one does not make an older one old ("allergic to nuts", then "off caffeine")
_MANY = frozenset({"#allergy", "#dislike", "#like", "#food", "#fear", "#hobby", "#health", "#pet", "#dog", "#cat", "#sibling", "#child", "#herb",
                   "#medicine", "#learning", "#debt", "#present", "#language", "#travel", "#weight", "#back"})
_PLACED = _Rule(r"\b(?:i|we)(?:'m|'re|\s+am|\s+are)?\s+(?:(?:now|still|just)\s+)?(?:work(?:ing)?|live|living)\s+(?:at|in|on|for|with|above)\b", re.I)
_PLACED_STEMS = stems("work works working live lives living home job new now flat house street road")
_WE = _Rule(r"\b(?:we|we're|we've|we'll|us|our)\b", re.I)
_HIM_OR_HER = _Rule(r"\b(?:him|her|she|he)\b", re.I)
_DONE_SAID = _Rule(r"\b(?:done|finished|over|complete(?:d)?|sorted)\b", re.I)
_CALLED = _Rule(r"\b(?:called|named)\s+([A-Z][\w-]+)")
# How a later note says a thing is another way now, beside `_NEWS`: for good, put right, or a new one of it
_FOR_GOOD = _Rule(r"\b(?:for\s+good|no\s+\w+ing\b(?=\s+(?:for|until|till|this))|no\s+more|as\s+of\s+(?:today|now|this|next))\b", re.I)
_PUTS_RIGHT = _Rule(r"^\W*(?:(?:oh|no|ah)\W+)*(?:wait|sorry|oops|scratch\s+that|i\s+meant?)\b|\bnot\s+(?:at\s+)?\d", re.I)
_NEW_NOW = _Rule(r"\b(?:gave|given|left)\b[^.?!]*\b(?:my|the|our)\b|\b(?:i'm|we're|i\s+am|we\s+are|im)\s+(?:going|off|staying|flying|driving)\s+to\b|"
                 r"\b(?:got|bought|picked\s+up|found|chose|booked)\s+(?:a|an|myself|ourselves|another)\b|\ba\s+new\b|\b(?:sold|scrap(?:ped)?)\b", re.I)
_LEFT_NOW = _Rule(r"\b(?:chucked|ditched|binned|jacked\s+in|packed\s+in|quit|left)\b", re.I)
_A_NEW = _Rule(r"^\W*new\b", re.I)
_OF_THEM = _Rule(r"\W*(?:(?:and|oh|so|btw|by\s+the\s+way)\W+)?(?:he|she|they|his|her|their)(?:'s|'re|'ve|'ll|'d)?\b", re.I)
_HOLIDAYS = frozenset(stem(w) for w in "easter christmas xmas halloween diwali eid ramadan hanukkah passover hogmanay thanksgiving valentine valentines".split())
_SLOT_ASKED = _Rule(r"\b(?:what|which)\s+(?:night|day|days|nights|evening|morning|afternoon|time|date|month|weekday)s?\b", re.I)
_WHEN_PART = _Rule(r"\b(?:when|while|if|after|before)\s+(?:i|i'm|im|i've|we|we're)\b[^?.!,]*", re.I)
_KIN_STEMS = frozenset(stem(w) for r in _RELATIONS for w in r.split()[-1:]) - {stem(w) for w in ("doctor", "therapist", "coach", "teacher", "landlord", "lead")}
_WHO_ASKED = _Rule(r"\b(?:who(?:'s|\s+is|\s+was|\s+are)?|called|name)\b", re.I)


@functools.lru_cache(maxsize=20_000)
def _says_topic(topic: str, text: str) -> bool:
    """Whether a note speaks of one topic (topics.txt)."""
    plain, held = _plain_words(text)
    return any(name == topic and said.hits(text, plain, held) for name, _asked, said in _topics())


def _on_a_day(text: str, days: tuple[date, date]) -> bool:
    """Whether a note is of something they do on a weekday of these days ("choir's Mondays now", "every Monday")."""
    if not _ROUTINE_DAYS.search(text):
        return False
    low = straight(text).lower()
    return any(_WEEKDAYS[(days[0] + timedelta(days=n)).weekday()] in low for n in range((days[1] - days[0]).days + 1))


# "What's the latest with Sal?", "How's my aunt doing?", "What did I last say about Des?": the newest word on someone
_LATEST = _Rule(r"\b(?:latest|the\s+state\s+of|last|lately|recent(?:ly)?|any\s+news|news|new\s+with|how(?:'s|\s+is|\s+are|\s+has|\s+did)|heard\s+(?:from|about)|(?<!get\s)(?<!getting\s)up\s+to|getting\s+on|"
                r"(?:going\s+on|happen(?:ing|ed)|the\s+story)\s+(?:with|to)|did\s+i\s+(?:say|tell|mention))\b", re.I)
_TELL_ME = _Rule(r"^\W*(?:(?:hey|ok|okay|so|amika|please)\W+)*(?:tell|remind)\s+me\s+(?:again\s+)?(?:what|who|when|where|which|how|about|everything|all)\b", re.I)
_LATEST_WORDS = stems("latest last lately recent recently news heard hear happening happened happen doing get getting story mention "
                      "mentioned say said tell told keeping holding hold keep feeling feel these days")
_THIS_WEEK = _Rule(r"\bthis\s+week\b(?!\s*end)|\brest\s+of\s+the\s+week\b", re.I)
_NEXT_WEEK = _Rule(r"\bnext\s+week\b(?!\s*end)", re.I)
_WEEKEND = _Rule(r"\b(next\s+)?(?:(?:this|the|at|over\s+the)\s+)?weekend\b", re.I)
_NEXT_MONTH = _Rule(r"\bnext\s+month\b", re.I)
_THIS_MONTH = _Rule(r"\bthis\s+month\b", re.I)
_MONTH_NAMES = ("january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december")
_IN_MONTH = _Rule(r"\b(?:in|for|during|this|next)\s+(" + "|".join(_MONTH_NAMES) + r")\b", re.I)
_TODAY_ASKED = _Rule(r"\b(?:today|tonight|this\s+(?:morning|afternoon|evening))\b", re.I)
# "What's on tomorrow?", "Who's coming tonight?", "Am I busy on Friday?", "What have I got next week?": the day is what is asked, not a word beside it
_DAY_ASKED = _Rule(r"\b(?:who(?:'s|\s+is|\s+am\s+i|\s+are)|what(?:'s|\s+is|\s+have|\s+do|\s+are|\s+am)|anything|am\s+i|are\s+we|do\s+i|do\s+we|have\s+i|have\s+we|got|plans?|busy|free|on)\b", re.I)


_NEXT_QUESTION = _Rule(r"\?\s+|,?\s+(?:and|also|plus)\s+(?=(?:what|which|when|where|who|how|do|does|did|is|are|am|have|has|can)\b)", re.I)


def _asked_apart(message: str) -> tuple[str, ...]:
    """The questions of a message that asks more than one, in turn; none for one that asks one."""
    parts = tuple(p for p in _NEXT_QUESTION.split(message) if p.strip(" ?.!"))
    return parts if len(parts) > 1 else ()


def days_asked(message: str, today: date) -> Optional[tuple[date, date]]:
    """The days a question asks about, first and last: "this weekend", "next week", "on 24 April", "in June". None when it
    names none, or is no question."""
    if not _ASKING.search(message) or not _DAY_ASKED.search(message) or _TOLD_WHEN.search(message):
        return None
    monday = today - timedelta(days=today.weekday())
    m = _WEEKEND.search(message)
    if m:
        saturday = monday + timedelta(days=5 + (7 if m.group(1) else 0))
        return max(saturday, today), saturday + timedelta(days=1)
    if _NEXT_WEEK.search(message):
        return monday + timedelta(days=7), monday + timedelta(days=13)
    if _THIS_WEEK.search(message):  # asked on a Sunday, the week is the one that starts
        return today, monday + timedelta(days=13 if today.weekday() == 6 else 6)
    m = _IN_MONTH.search(message)
    if m or _NEXT_MONTH.search(message) or _THIS_MONTH.search(message):
        month = _MONTH_NAMES.index(m.group(1).lower()) + 1 if m else today.month % 12 + 1 if _NEXT_MONTH.search(message) else today.month
        year = today.year + (1 if month < today.month else 0)
        first = date(year, month, 1)
        last = date(year + month // 12, month % 12 + 1, 1) - timedelta(days=1)
        return max(first, today), last
    if _TODAY_ASKED.search(message):
        return today, today
    day = event_date(message, today)
    return (day, day) if day else None


EARLIER = "Earlier, on {day}, they said: \"{text}\""  # an older word of theirs, given beside a later one on the same thing
STRONG = 0.6  # of the best fit: what answers a question about as well as the best goes before the events of these days
MAX_STRONG = 5
NEAR = 1e-9  # two sums of the same words in another order are equal
COMPARED = 24  # the notes that fit best, compared for an older word beside a later one: more than she is ever given
CHANGED_AMONG = 48  # the notes that fit best, looked through for one a later one changed: each is put against each, so not all of thousands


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
        self._moved_text: Optional[str] = None
        self._moved_key: Optional[str] = None  # the key of the event `_move_event` last moved (learn_from)
        self._moved_from = ""  # its words before
        self._cancelled_on: Optional[str] = None  # the day of the event their words just called off (learn_from)
        self._chunk_text: Optional[str] = None  # the part of their message a sentence is read in (a move of home)  # the new words of the event `_move_event` last moved (learn_from)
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
        self._keep_the_told()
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

    def _keep_the_told(self) -> None:
        """Once per store (memory-max, "knowledge, not sentences"): a line she wrote of them loses its guessed "he" ("He
        lives in Leeds." is "They live in Leeds."), a note loses what told nothing (a question, an order, a remark to her)
        and goes when nothing is left, and so does a line of their words a rule kept. A line her mind drew stays only while the
        words it came from are held, told something, and say it (`_borne_out`): she had learned from her own replies, and said
        again it had climbed to sure. One they put right themselves on the screen has no turn, and stays."""
        with self.lock:
            assert self.db is not None
            db = self.db
            if db.execute("SELECT 1 FROM meta WHERE name = 'told' AND value = '2'").fetchone():
                return
            db.execute("SAVEPOINT told")
            try:
                for table in ("facts", "fact_history"):
                    for row_id, key, kind, text, turn_id in db.execute(f"SELECT id, key, kind, text, turn_id FROM {table} "  # nosec B608: the two names above
                                                                       "WHERE kind != 'list' ORDER BY id").fetchall():
                        if key.startswith("life:"):  # their own words, which may open on a "he" of someone's
                            parts = _sentences(text)
                            told = [s for s in parts if not untold(s)]
                            new: Optional[str] = text if table != "facts" or len(told) == len(parts) else " ".join(told) or None
                        else:
                            new = they_line(text)
                            quoted = _unwrapped(text)
                            if table == "facts" and kind == "said" and not key.startswith("diet:") and quoted != text and all(untold(s) for s in _sentences(quoted)):
                                new = None  # "I hate when you do that", once a dislike
                        if new is not None and table == "facts" and kind == "learned":
                            row = db.execute("SELECT user_text FROM turns WHERE turn_id = ?", (turn_id,)).fetchone()
                            sure = db.execute("SELECT sure FROM facts WHERE id = ?", (row_id,)).fetchone()[0]
                            if (sure == "suspected" if turn_id is None else row is None or not _borne_out(text, row[0])):
                                new = None
                        if new is None:
                            db.execute("DELETE FROM facts WHERE id = ?", (row_id,))
                            db.execute("DELETE FROM threads WHERE key = ?", (key,))
                        elif new != text:
                            db.execute(f"UPDATE {table} SET text = ? WHERE id = ?", (new, row_id))  # nosec B608: as above
                            if table == "facts":
                                db.execute("UPDATE facts SET vec = NULL WHERE id = ?", (row_id,))
            except BaseException:
                db.execute("ROLLBACK TO told")
                db.execute("RELEASE told")
                raise
            db.execute("INSERT OR REPLACE INTO meta (name, value) VALUES ('told', '2')")
            db.execute("RELEASE told")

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
                    m = re.fullmatch(rf"{re.escape(name)} is (?:his|her|their) ({_WORK_PEOPLE})\.", ptext)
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
            m = re.match(rf"{re.escape(name)} is (?:(?:his|her|their) )?(.+)\.$", text)
            out[straight(name).lower()] = m.group(1) if m else ""  # O’Neil and O'Neil are one person (round 17)
        return out

    def _corrects(self, text: str, before: float, keep: set[str], day: Optional[date] = None, own: bool = False,
                  turn_id: Optional[str] = None, into: Optional[str] = None) -> bool:
        """A sentence that says something changed retires the older fact on the same topic: the one fact that shares
        the most of its meaningful words with it, when it shares two ("I quit Harbor Books" and "I work at Harbor
        Books"), or one and each names a different day or number ("football is on Thursday now" and "football on
        Tuesdays"). "Moved to Portland for college" shares only "college" with "Jake from college": nothing retired.

        An event to come is not retired when only its day changed (`day`: the day his message now gives it): it is
        kept with the new day ("I've got a job interview at Halden on Friday."), so what else he said of it stays
        (week run 47288326401: "Halden moved my interview" alone left "Halden" a name with no company, and she said
        "Sterling & Finch"), and its thread moves with it. An event he is out of (`_CANCEL`) is retired, with its thread.
        True when an event was moved (his correcting words then open no thread of their own).

        `own`: these are their own words (not what her mind drew), and three more changes are read (memory-max step 4):
        a move of house, something finished, and a day put right (`_changed_too`). `turn_id`: their turn, which a moved
        event's new words carry; `into`: the key their new words are kept under (what a move or a finish closed is
        its window before)."""
        if own and (_NOT_THIS_ONE.search(self._chunk_text or text) or _NOT_TRUE.search(self._chunk_text or text)):
            return False
        text, whole = _really(text), text  # what did not happen changes nothing (review-67 B)
        said = self._chunk_text or whole
        if own and _CANCEL.search(text) and _STILL_ON.search(said):
            return False
        if own and (still := _STILL_DAY.search(said)):
            on = _WEEKDAYS.index(still.group(1).lower())  # an event of the day they say it still has is as it was
            keep = keep | {f.key for f in self.facts() if f.event_on and date.fromisoformat(f.event_on).weekday() == on}
        if own and text and self._changed_too(text, before, keep, turn_id, into, whole):
            return True
        cancel = bool(_CANCEL.search(text))
        if cancel and day is not None and _COMES_ANOTHER_DAY.search(text):
            cancel = False  # "The boiler man can't come Monday, he's coming Wednesday instead." is a move
        if not (_CHANGE.search(text) or cancel):
            return False
        topic = stems(text) - _CHANGE_WORDS - _MEASURES - (_CANCEL_WORDS if cancel else frozenset())
        if not topic:
            return False
        known = self.people()
        taste = _USED_TO_FEEL.search(text) is not None
        facts = [f for f in self.facts() if f.kind in ("said", "learned", "core") and f.at < before and f.key not in keep
                 and not (topic & stems(f.text) and _another(text, f, known))
                 and not (taste and not _carries_liking(f.text))]  # someone else's day or doing (review-67 B)
        if cancel:
            today = date.fromtimestamp(before).isoformat()
            on = _day_called_off(text, date.fromtimestamp(before))
            if on is not None and any(topic & stems(f.text) and f.event_on and f.event_on != on for f in facts):
                facts = [f for f in facts if f.event_on == on]  # "They cancelled the Wednesday meeting" is not Thursday's
                if not facts:
                    return False
            coming = [(len(topic & stems(f.text)), f) for f in facts if f.event_on and f.event_on >= today]
            top = max((n for n, _f in coming), default=0)
            best = [f for n, f in coming if n == top]
            if top and len(best) == 1:
                self.retire(best[0].key, before)
                # the same evening's other plans with what they call off ("Teodor wants to try the new ramen place on
                # Wednesday" beside "dinner with my friend Teodor on Wednesday"; week-sim S3/S7)
                for n, f in coming:
                    if n and f is not best[0] and f.event_on == best[0].event_on:
                        self.retire(f.key, before)
                self._cancelled_on = best[0].event_on
                return False
            if not _CHANGE.search(text):
                return False  # out of something that is no event of his ("I'm out of milk"): nothing else changes
        named = _CHANGE_OBJECT.search(text)
        thing = (stems(named.group(1)) - _CHANGE_WORDS - _WHEN_WORDS - _SMALL_TALK) if named else frozenset()
        before_verb = _NOW_ON.search(text) or _CHANGE_SUBJECT.search(text)
        if named is None and before_verb:
            of = stems(before_verb.group(1)) - _CHANGE_WORDS - _WHEN_WORDS - _SMALL_TALK
            thing = of if of and any(of <= _stems_e(f.text) for f in facts) else thing
        if thing:  # it names what changed: only a fact that names all of it ("the poster review", not "the poster")
            facts = [f for f in facts if thing <= _stems_e(f.text)]
            values = _values(text)
            dated = [f for f in facts if f.event_on or (_values(f.text) and _values(f.text) != values)]
            if values and (dated or named and named.group(0).split()[0].lower() in _RESCHEDULED):
                facts = dated  # a new day changes what had one ("life drawing" on Wednesdays, not "The life drawing tutor
                # is Mr Bell.", which shares more words)
        scored = [(len(topic & (_stems_e(f.text) if thing else stems(f.text))), f) for f in facts]
        top = max((n for n, _f in scored), default=0)
        if top == 0:
            return False
        best = [f for n, f in scored if n == top]
        if thing and len(best) > 1:  # it names what changed and several name it: the one whose days or numbers it
            # changes ("switching the gym to Tuesday and Thursday" closes "the gym every Monday, Wednesday and Friday",
            # not "Gym done."), else what they do every day ("I cycle to work every day", not "Cycled in."), else the last
            values = _values(text)
            differ = [f for f in best if values and _values(f.text) and _values(f.text) != values]
            best = [max(differ or [f for f in best if _HABIT.search(f.text)] or best, key=lambda f: (f.at, f.key))]
        if (top == 1 and not thing) or len(best) > 1:  # one shared word, or a tie: only a fact whose day or number differs
            values = _values(text)
            away = top == 1 and _MOVED_AWAY.search(text)
            best = [f for f in best if values and not away and _values(f.text) and _values(f.text) != values]
            if len(best) > 1:  # still a tie: the one that shares what it is about, not only a day ("swimming" over
                # "the dentist on Monday" for "I'm moving swimming to Mondays and Thursdays"; memory-max step 4)
                about = [f for f in best if (topic - values) & stems(f.text)]
                best = about if len(about) == 1 else best
        if len(best) != 1:
            return False
        old = best[0]
        if old.event_on and day is not None and day.isoformat() != old.event_on and not cancel \
                and old.event_on >= date.fromtimestamp(before).isoformat():
            self._move_event(old, day, before, turn_id, words=whole)
            return True
        # a contradiction closes the old window; what they said is the window before of their new words
        self._close_into(old.key, before, into if own and old.key.startswith("life:") else None)
        return False

    def _changed_too(self, text: str, before: float, keep: set[str], turn_id: Optional[str], into: Optional[str],
                     whole: str = "") -> bool:
        """A day put right moves the newest event to come that names the day they took back (True: moved); a move of
        house closes the newest thing they said of where they live; something finished closes the one thing they said
        they were in the middle of that shares a word with it. What closed becomes the window before of their new words
        (`into`), so "where did I live before?" finds it, and forgetting the new words takes it."""
        m, moved, done = _TAKEN_BACK_DAY.search(text), _MOVED_HOUSE.search(text), _finished(text)
        liked = _LIKE_NOW.search(text) if _TURNED.search(text) and not _ANOTHERS_VIEW.search(text) \
            and not _DISLIKED.search(_USED_TO_FEEL.sub(" ", text)) else None
        gone = _GONE_OFF.search(text) if liked is None and not _IF.search(text) else None
        if m is None and moved is None and not done and liked is None and gone is None:
            return False  # most sentences: no fact read (filing reads every sentence of every message)
        # what they said, or her mind drew from it, as a contradiction reads (`_corrects`): not a person, a list or a note
        facts = [f for f in self.facts() if f.kind in ("said", "learned", "core") and f.at < before and f.key not in keep]
        if m is not None:
            rest = text[:m.start()] + text[m.end():]
            meant = event_date(rest, date.fromtimestamp(before))
            taken = m.group(1).lower()
            today = date.fromtimestamp(before).isoformat()
            coming = [f for f in facts if f.event_on and f.event_on >= today and re.search(rf"\b{taken}s?\b", f.text, re.I)]
            about = {w for w in _topic(rest) - _PUT_RIGHT_WORDS - _CHANGE_WORDS if not any(c.isdigit() for c in w)}
            if about:  # it names what it speaks of: only an event about that, and of whoever's it is
                known = self.people()
                coming = [f for f in coming if about & stems(f.text) and not _another(text, f, known)]
            elif facts:  # it names nothing: only what they said just before
                last = max(f.at for f in facts)
                coming = [f for f in coming if f.at == last]
            if meant is not None and coming:  # the date meant, not its weekday: "Not Saturday, it's Saturday 14 March."
                old = max(coming, key=lambda f: (f.at, f.key))
                if old.event_on != meant.isoformat():
                    self._move_event(old, meant, before, turn_id, words=whole or text)
                    return True
            return False
        if moved is not None:
            home = self._chunk_text or text
            if not (_HOME_WORDS.search(home) or _HOME_PLACE.search(home)) or _NOT_HOME.search(home):
                return False
            lived = [f for f in facts if _WHERE_THEY_LIVE.search(f.text)]
            if lived:
                self._close_into(max(lived, key=lambda f: (f.at, f.key)).key, before, into)
            return False
        if liked is not None:
            named_it = liked.group(1) or liked.group(2) or ""
            thing = stems(named_it) - _PUT_RIGHT_WORDS - _CHANGE_WORDS - _SMALL_TALK
            it = _IT_OR_THEM.search(named_it) is not None  # "I tried cilantro again and I actually like it now."
            words = stems(self._chunk_text or whole or text)
            for f in facts:  # every note of the dislike: what they said, and what her mind drew of it
                off = _DISLIKED.search(f.text) or _LEARNED_DISLIKE.search(f.text)
                if off is None:
                    continue
                what = stems(_DISLIKED_WHAT.split(f.text[off.end():])[0]) if it else frozenset()
                if (thing and not it and thing <= stems(f.text)) or (what and what <= words):
                    self._close_into(f.key, before, into)
            return False
        if gone is not None:
            named_it = next((g for g in gone.groups() if g), "")
            thing = stems(named_it) - _PUT_RIGHT_WORDS - _CHANGE_WORDS - _SMALL_TALK
            it = _IT_OR_THEM.search(named_it) is not None
            words = stems(self._chunk_text or whole or text)
            for f in facts:  # every note of the liking
                if _DISLIKED.search(f.text) or _LEARNED_DISLIKE.search(f.text):
                    continue
                likings = [w for w in _LIKING_WORD.finditer(f.text) if _a_liking_word(f.text, w.start(), w.group(0))]
                what = stems(_DISLIKED_WHAT.split(f.text[likings[0].end():])[0]) if it and likings else frozenset()
                if likings and ((thing and not it and thing <= stems(f.text)) or (what and what <= words)):
                    self._close_into(f.key, before, into)
            return False
        known = self.people() if done else {}
        for named in done:
            thing = frozenset(named)
            doing = []
            for f in facts:
                of = _DOING_OBJECT.search(f.text)
                if of and _same_thing(named, of.group(1)) and _own_doing(f, of.start()) and not _another(text, f, known):
                    doing.append(f)
            # not when another they are in the middle of may be it ("Dune", and "Dune aloud to my nephew")
            rivals = [f for f in facts if f not in doing and (of := _DOING_OBJECT.search(f.text))
                      and thing <= _thing(of.group(1))[1] and _own_doing(f, of.start())]
            if len(doing) == 1 and not rivals:
                self._close_into(doing[0].key, before, into)
            due = [f for f in facts if ((thing <= stems(f.text) and _due_thing(f.text) in thing) or _just_the(named, f.text))
                   and not _owners(f.text, thing, known) - {"mine"} and not _another(text, f, known)]
            named_so = [f for f in due if thing <= stems(f.text)]  # by its whole name first, else just "the poster"
            for same in (named_so, [f for f in due if f not in named_so]):
                if len(same) == 1 and same[0] not in doing:  # what was due: done, it is due no more
                    self._close_into(same[0].key, before, into)
            # and what a friend would have asked about is over: no "how did the dentist go?" after "The dentist is
            # done." (week-sim S7); not one still to come ("Lunch is done." is not Saturday's): what was due went above
            on = date.fromtimestamp(before).isoformat()
            for th in self.threads():
                if th.state != "settled" and (thing <= stems(th.text) or _just_the(named, th.text)) and (not th.event_on or th.event_on <= on) \
                        and not _owners(th.text, thing, known) - {"mine"}:
                    self._settle(th.key, before)
        return False

    def _close_into(self, key: str, at: float, into: Optional[str]) -> None:
        """Closes a fact as changed; its window is kept under `into` (the key of what replaced it), when given."""
        self.retire(key, at, why="changed")
        if into and into != key:
            with self.lock:
                assert self.db is not None
                self.db.execute("UPDATE fact_history SET key = ? WHERE id = (SELECT MAX(id) FROM fact_history WHERE key = ?)",
                                (into[:120], key))

    def _move_event(self, fact: Fact, day: date, at: float, turn_id: Optional[str] = None, words: str = "") -> None:
        """An event moved: their words that moved it become its words (week-sim M5: "My dentist moved my appointment to
        Friday at 10am." keeps the 10am), the old words go to history, and its day and its thread's day are the new one.
        Their old sentence is never rewritten with a new day in it: what she holds is what they said. Words that do not
        say what moved ("Not Saturday, sorry, it's Friday.") carry what it is about from the old words, as a label."""
        text = _moved_words(fact.text, words) if words else f"{fact.text} (moved to {day.strftime('%A')} {day.day} {day.strftime('%B')})"
        # the new words are theirs from the turn that moved it (memory-max step 2: a note carries the turn it came from)
        self.learn(fact.key, fact.kind, text, at=at, event_on=day.isoformat(), person=fact.person, turn_id=turn_id)
        self._moved_text = f"{fact.text} {text}"
        self._moved_key, self._moved_from = fact.key, fact.text
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE threads SET event_on = ?, text = ? WHERE key = ? AND state != 'settled'",
                            (day.isoformat(), one_line(text), fact.key))

    def _reword(self, key: str, text: str) -> None:
        """The words of a fact just learned in this turn, put in place (its history already holds what it replaced)."""
        with self.lock:
            assert self.db is not None
            self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ?", (one_line(text), key))
            self.db.execute("UPDATE threads SET text = ? WHERE key = ? AND state != 'settled'", (one_line(text), key))

    def learn_from(self, user_text: str, at: Optional[float] = None, turn_id: Optional[str] = None) -> int:
        """Everything the rules find in one message of his: the core facts and the older rules, the people, and what
        they told her about their life (with the day of an event), corrections first retiring what they replace.
        `turn_id`: the recorded turn their words are (each fact links to it). Only their words are read: her reply never
        writes a fact."""
        with self._recorded(turn_id):
            return self._learn_from(user_text, self.clock() if at is None else at, turn_id)

    def _after_an_order(self, at: float, turn_id: Optional[str]) -> bool:
        """Whether the talk just before, at most ten minutes and four turns back, was an order or a remark to her, with only
        questions and scraps since ("play the playlist I made", "how many have I got", "the one called Sunday")."""
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT user_text FROM turns WHERE at <= ? AND at >= ? AND turn_id IS NOT ? ORDER BY at DESC, id DESC LIMIT 4",
                                   (at, at - AFTER_AN_ORDER_S, None if turn_id is None else turn_id[:80])).fetchall()
        for (said,) in rows:
            last = _sentences(said)[-1:]
            if last and not last[0].endswith("?") and _of_her_doing(last[0]) and untold(last[0]):
                return True
            if any(not _scrap(s) for s in told_in(said)):
                return False
        return False

    def _learn_from(self, user_text: str, at: float, turn_id: Optional[str]) -> int:
        said_on = date.fromtimestamp(at)
        count = 0
        keys: set[str] = set()
        if asks_forget(user_text) or turn_id in self._forget_done():
            return 0  # "Forget that.", or their answer to her question (`forget_spoken`): learning never deletes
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
        for sentence in ruled:
            if _USED_TO_FEEL.search(sentence) or _GONE_OFF.search(sentence) or _LIKE_NOW.search(sentence):  # "I used to hate kale but I like it these days."
                self._changed_too(sentence, at, keys, turn_id, next(key for key, _kind, _text in facts_from(sentence)), sentence)
        for chunk in chunks_from(user_text, skip=ruled, after_order=self._after_an_order(at, turn_id)):
            day = event_day(chunk, said_on)
            moved = False
            key = _key_for(chunk, "life")
            about: list[str] = []  # the words of the events moved
            sentences = _sentences(chunk)
            moving = []  # the sentences that moved one
            moves: list[tuple[str, str]] = []  # (key, words before) of each event moved
            self._chunk_text = chunk
            self._cancelled_on = None
            for sentence in sentences:  # what changed is said in one sentence: its topic is that sentence's
                self._moved_text = None
                did = self._corrects(sentence, at, keys, day, own=True, turn_id=turn_id, into=key)
                moved |= did
                if did and self._moved_text:
                    about.append(self._moved_text)
                    moving.append(sentence)
                    moves.append((self._moved_key or "", self._moved_from))
            self._chunk_text = None
            # Words that only move an event ("Rosa moved her visit. It's Saturday now, not Friday."): the event itself
            # now says it, from this turn (memory-max step 4), and a second note of the same thing would come up on her
            # own notes before its time. What else they said is kept ("The interview is with Priya Nair."; review-67).
            if moved and about:
                said = frozenset().union(*(stems(t) for t in about))
                rest = [s for s in sentences if s not in moving and _topic(s) - said - _CHANGE_WORDS - _PUT_RIGHT_WORDS]
                if len(moves) == 1:  # all their words of the move are its words ("Rosa moved her visit. It's Saturday
                    # now, not Friday."): the day may be in a sentence of its own
                    words = " ".join(s for s in sentences if s not in rest)
                    if words != moving[0]:
                        self._reword(moves[0][0], _moved_words(moves[0][1], words))
                if not rest:
                    continue
                if len(rest) < len(sentences):
                    chunk = " ".join(rest)
                    day = event_day(chunk, said_on)
            if day is not None and any(_CANCEL.search(_really(s)) for s in _sentences(chunk)):
                # what calls an event off is no event to come (review-67 B: it could open tomorrow's day): only what still
                # stands beside it gives the note a day. Recall reads the day it was from `_off_days`.
                day = event_day(" ".join(p for s in _sentences(chunk) for p in _PARTS.split(s) if not _CANCEL.search(_really(p))), said_on)
                if day is not None and day.isoformat() == self._cancelled_on:
                    day = None
            count += self.learn(key, "said", chunk, at=at, event_on=day.isoformat() if day else None, turn_id=turn_id)
            keys.add(key)
            found = thread_of(chunk, said_on)  # read whole first: words of crisis anywhere in it open none
            if found is not None and (_CANCEL.search(chunk) or _ORDER.search(chunk)):  # then what still stands without what
                # is called off or asked of her ("I can't go to Ana's party. My interview is on Thursday.")
                left = " ".join(s for s in _sentences(chunk) if not _CANCEL.search(s) and not _ORDER.search(s))
                on = event_day(left, said_on)
                found = (on, "dated") if on and on >= said_on and stems(left) - _WHEN_WORDS - _SMALL_TALK else None
            if found is not None and not any(len(_topic(chunk) & _topic(t.text)) >= 2 for t in settled):
                self._open_thread(key, chunk, at, found[0])  # not his answer to the one it settles ("it went well on Friday")
        return count

    # --------------------------------------------------------------------------------------------- care-after
    def care_until(self, at: Optional[float] = None) -> Optional[float]:
        """While a care episode is on at `at` (now): the soonest it ends by time alone. None: no episode; a flag
        that starts none (`flag_turn`, `turn_only`) leaves the turns after it ordinary, and an episode that is on no longer
        than it was: when it moved the check-in to a later morning, their first turn from the due morning on ends it. From
        the morning its check-in was due it goes on until she has asked how they are (CHECK_IN_TEXT rang, or a reply of hers
        said CARE_ASK) and they have answered (their next kept turn, itself still care); unanswered, it ends
        CARE_UNANSWERED_S after that morning."""
        found = self._care_now(at, starts=True)
        if found is None:
            return None
        ends, asked, now = found
        if now < ends:
            return ends
        if now >= ends + CARE_UNANSWERED_S:
            return None
        newest = self._care_now(at)
        if asked is None and (newest is None or newest[0] <= ends):
            return ends + CARE_UNANSWERED_S
        with self.lock:
            assert self.db is not None
            answered = self.db.execute("SELECT 1 FROM turns WHERE kind = 'talk' AND id > ? AND at > ? AND at <= ? LIMIT 1",
                                       (asked or 0, 0 if asked else ends, now)).fetchone()
        return None if answered else ends + CARE_UNANSWERED_S

    def care_asks(self, at: Optional[float] = None) -> bool:
        """Her reply now is the one that asks how they are: the morning has come, and neither the check-in nor a reply
        of hers has asked since the newest flag, or since the one that started the episode (the Mac sends no check-in, so
        here it is always her reply)."""
        return any(found is not None and found[1] is None and found[0] <= found[2] < found[0] + CARE_UNANSWERED_S
                   for found in (self._care_now(at), self._care_now(at, starts=True)))

    def _care_now(self, at: Optional[float], starts: bool = False) -> Optional[tuple[float, Optional[int], float]]:
        """The newest flag's (`starts`: the newest that started an episode) due morning, the turn that asked them since (its row; None: not asked), and now."""
        now = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            row = self.db.execute("SELECT MAX(at) FROM care_flags WHERE at <= ? AND (? = 0 OR turn_id NOT IN "
                                  "(SELECT turn_id FROM care_turn_only))", (now, int(starts))).fetchone()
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

    def flag_turn(self, turn_id: str, turn_only: Optional[bool] = False) -> list[str]:
        """The crisis screen flagged this turn (kept already, or being answered): it is marked, and what they said in the
        CARE_BEFORE_S before it and since (a late flag) is taken back: no fact, thread or moment of it stays. Returns
        those turns' ids, this one's first, so the caller learns nothing of them later either.

        `turn_only`: a model alone flagged it (bridge crisis.py `starts_episode`): the turns after it are ordinary, and an
        episode that is on ends when it would have. A flag that started an episode is never undone by one told later for
        the same turn. None: told before, as it was told then."""
        turn_id = turn_id[:80]
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT OR IGNORE INTO flagged_turns (turn_id) VALUES (?)", (turn_id,))
            row = self.db.execute("SELECT at FROM turns WHERE turn_id = ? ORDER BY id DESC LIMIT 1", (turn_id,)).fetchone()
            at = self.clock() if row is None else row[0]
            known = self.db.execute("SELECT 1 FROM care_flags WHERE turn_id = ?", (turn_id,)).fetchone() is not None
            only = self.db.execute("SELECT 1 FROM care_turn_only WHERE turn_id = ?", (turn_id,)).fetchone() is not None
            self.db.execute("INSERT OR IGNORE INTO care_flags (turn_id, at) VALUES (?, ?)", (turn_id, at))
            if (only if turn_only is None else turn_only) and (only or not known):
                self.db.execute("INSERT OR IGNORE INTO care_turn_only (turn_id) VALUES (?)", (turn_id,))
            else:
                self.db.execute("DELETE FROM care_turn_only WHERE turn_id = ?", (turn_id,))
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
        """"Forget that." and "Yes.", said now: whether anything went (`forget_spoken`)."""
        asked = self.forget_spoken("Forget that.", at)
        said = self.forget_spoken("Yes.", at) if asked is not None and asked.state == "ask" else None
        return said is not None and said.state == "gone"

    def forget_spoken(self, text: str, at: Optional[float] = None, turn_id: Optional[str] = None,
                      before: Optional[str] = None, care: bool = False) -> Optional[ForgetSaid]:
        """"Forget that." is always about their last message before it, whatever it said: she asks, with their words in
        the question, and only a clear yes deletes that message and what came from it. Read back after: `gone` only when
        nothing of it is found. Never a flagged message, one with words of crisis, or one in a care episode (`later`).
        None when the message is neither a "forget that" nor an answer to her question: it drops the question.
        `before`: the message heard just before this one, which her memory may not hold (the iPhone's hands, a Look).
        `care`: the app knows that a care episode is on."""
        at = self.clock() if at is None else at
        with self.lock:
            assert self.db is not None
            if turn_id and turn_id in self._forget_done():
                return ForgetSaid("none")  # this very message was done already
            asked, strict = self._forget_asked(at), asks_forget(text)
            answer = None if asked is None or strict else _forget_answer(text)
            last = self._last_said(text, at, turn_id, before) if strict or answer is not None else None
            if not strict and (answer is None or asked is None or last is None or last[0] != asked[0]):
                if asked is not None:
                    self._forget_mark(None, at, None, None)
                return None
            if answer is False:
                self._forget_mark(None, at, None, turn_id)
                return ForgetSaid("kept")
            if care or self.care_until(at) is not None or (last is not None and self._is_hard(*last)):
                self._forget_mark(None, at, None, turn_id)
                return ForgetSaid("later")
            if last is None:
                self._forget_mark(None, at, None, turn_id)
                return ForgetSaid("none")
            if not answer:
                self._forget_mark(last[0], at, turn_id, turn_id)
                return ForgetSaid("ask", forget_quote(last[1]), forget_private(last[1]))
            try:
                return self._forget_messages([last[0]], at, turn_id, asked[1] if asked else "")
            except Exception as exc:  # a full or locked disk: nothing went (one transaction), and she says so
                log.warning("forget failed: %s", type(exc).__name__)
                self._forget_failed(turn_id)
                return ForgetSaid("failed")

    def forget_turns(self, ids: list[str], turn_id: str) -> ForgetSaid:
        """A "Forget that." the iPhone did (phone_turns.py): the turns that went there go here, with all they left, and
        message `turn_id` is never read as one again."""
        with self.lock:
            assert self.db is not None
            at, found = self.clock(), []
            for tid in ids:
                row = self.db.execute("SELECT user_text FROM turns WHERE turn_id = ? LIMIT 1", (tid,)).fetchone()
                if row and not self._is_hard(tid, row[0]):
                    found.append(tid)
            if found:
                return self._forget_messages(found, at, turn_id)
            self._forget_mark(None, at, None, turn_id)
            return ForgetSaid("none")

    def is_forget(self, text: str, at: Optional[float] = None) -> bool:
        """Whether `forget_spoken` may take this message (it changes nothing)."""
        if asks_forget(text):
            return True
        with self.lock:
            return self._forget_asked(self.clock() if at is None else at) is not None and _forget_answer(text) is not None

    def _is_hard(self, turn_id: str, text: str) -> bool:
        """A message her voice never deletes: flagged, around a flagged one, or with words of crisis: the memory rule's, and
        the phrase screen's (backstop.py, the Bridge's own), for a flag that is late or missing."""
        assert self.db is not None
        return bool(_DISTRESS.search(text)) or backstop.matches(text) or self.db.execute(
            "SELECT 1 FROM flagged_turns WHERE turn_id = ? UNION SELECT 1 FROM care_turns WHERE turn_id = ?", (turn_id, turn_id)).fetchone() is not None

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

    def _forget_done(self) -> list[str]:
        """The messages that were a "forget that" or the answer to her question (the newest 50)."""
        return [t for t in (self._meta("forget_done") or "").split("\n") if t]

    def _forget_mark(self, about: Optional[str], at: float, asking: Optional[str], turn_id: Optional[str]) -> None:
        """The message she asks about and the one she asked in (ids only, never words; None: no question), and the
        message that was dealt with."""
        self._set_meta("forget_ask", None if about is None else f"{int(at)}\n{about}\n{asking or ''}")
        if turn_id:  # each is read again when it is learned from, on the iPhone minutes later (MemoryStore.learnOwed)
            self._set_meta("forget_done", "\n".join([*(t for t in self._forget_done() if t != turn_id), turn_id][-50:]))

    def _forget_failed(self, turn_id: Optional[str]) -> None:
        """The answer whose delete failed is no message of their life; her question stands, so they can say yes again."""
        try:
            if turn_id:
                self._set_meta("forget_done", "\n".join([*self._forget_done(), turn_id][-50:]))
        except Exception as exc:
            log.warning("forget mark failed: %s", type(exc).__name__)

    def _forget_asked(self, at: float) -> Optional[tuple[str, str]]:
        """The message she asked about in the last FORGET_ASK_S, and the one she asked in."""
        kept = (self._meta("forget_ask") or "").split("\n")
        return (kept[1], kept[2]) if len(kept) == 3 and 0 <= at - int(kept[0]) <= FORGET_ASK_S else None

    def _last_said(self, text: str, at: float, turn_id: Optional[str], before: Optional[str]) -> Optional[tuple[str, str]]:
        """Their last message before this one (its turn and words), however short; the messages of a "forget that" itself
        are passed over. None when there is none, or when the message just before is one she does not hold (`before`)."""
        assert self.db is not None
        done = set(self._forget_done())
        if before is not None and before != turn_id and before not in done \
                and self.db.execute("SELECT 1 FROM turns WHERE turn_id = ? LIMIT 1", (before,)).fetchone() is None:
            return None
        rows = self.db.execute("SELECT turn_id, user_text FROM turns WHERE kind = 'talk' AND at <= ? ORDER BY id DESC LIMIT 120", (at,)).fetchall()
        return next(((tid, said) for tid, said in rows if tid != turn_id and tid not in done and not asks_forget(said)), None)

    def _forget_messages(self, ids: list[str], at: float, turn_id: Optional[str], asking: str = "") -> ForgetSaid:
        """Deletes the messages `ids` and what came from them, and the turn she asked in, in one transaction, and reads
        her memory again. Every other message stays. Caller holds the lock."""
        assert self.db is not None
        db = self.db
        db.execute("SAVEPOINT forget")
        try:
            said = [r[0] for t in ids for r in db.execute("SELECT user_text FROM turns WHERE turn_id = ?", (t,))]
            notes = [r for table in ("facts", "fact_history") for r in db.execute(f"SELECT text, turn_id FROM {table} ORDER BY id")]  # nosec B608
            known = {_same_words(t) for t, tid in notes if tid not in ids}  # what other messages told her stays
            for tid in ids:
                known |= {_same_words(t) for t, was in db.execute("SELECT old_text, old_turn_id FROM taken_facts WHERE existed = 1 "
                                                                  "AND turn_id = ?", (tid,)) if was not in ids}
                self._unlearn_turn(tid)
            turns = tuple(sorted({*ids, *([asking] if asking else [])}))
            for tid in turns:
                db.execute("DELETE FROM turns WHERE turn_id = ?", (tid,))
                db.execute("DELETE FROM promise_marks WHERE turn_id = ?", (tid,))
            now = [r[0] for table in ("facts", "fact_history", "threads") for r in db.execute(f"SELECT text FROM {table}")]  # nosec B608
            mine = any(db.execute(f"SELECT 1 FROM {table} WHERE turn_id = ?{more}", (t,)).fetchone() for t in ids  # nosec B608
                       for table, more in (("turns", ""), ("facts", " AND kind != 'list'"), ("fact_history", "")))
            whole = {_same_words(t) for t in said} - known - {""}
            if mine or any(_same_words(t) in whole for t in now):
                raise RuntimeError("still there")
            parts = {_same_words(s) for t in said for s in _sentences(t) if len(stems(s)) >= 2}
            others = now + [r[1] for r in db.execute("SELECT turn_id, user_text FROM turns") if r[0] != turn_id]
            left = len({w for w in map(_same_words, others) if any(f" {p} " in f" {w} " for p in parts)})
            texts = tuple(dict.fromkeys([*said, *(t for t, tid in notes if tid in ids and t not in now)]))
            self._forget_mark(None, at, None, turn_id)
            db.execute("RELEASE forget")
        except BaseException:
            db.execute("ROLLBACK TO forget")
            db.execute("RELEASE forget")
            raise
        if not db.in_transaction:
            db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        return ForgetSaid("gone", left=left, turns=turns, texts=texts)

    def _unlearn_turn(self, tid: str) -> None:
        """What the message `tid` changed is as before: by the take-back record, and past its hour by the times and turn
        ids of what the message left. A plan it moved or called off, and a home or a job it replaced, come back."""
        assert self.db is not None
        db = self.db
        times = {r[0] for r in db.execute("SELECT COALESCE(valid_from, at) FROM facts WHERE turn_id = ? AND kind != 'list'", (tid,))}
        self._take_back([tid], math.inf)
        for key, since in db.execute("SELECT key, COALESCE(valid_from, at) FROM facts WHERE turn_id = ? AND kind != 'list' ORDER BY id",
                                     (tid,)).fetchall():
            self._restore(key, since)
        db.execute("DELETE FROM fact_history WHERE turn_id = ?", (tid,))
        db.execute("DELETE FROM taken_facts WHERE old_turn_id = ?", (tid,))  # nor does the record of a later write hold it
        for since in sorted(times):
            if db.execute("SELECT 1 FROM turns WHERE at = ? AND turn_id != ? LIMIT 1", (since, tid)).fetchone():
                continue  # another message has the very same time: what closed then may be its doing
            for (key,) in db.execute("SELECT key FROM fact_history WHERE replaced_at = ? AND key NOT IN (SELECT key FROM facts) "
                                     "AND COALESCE(why, 'changed') IN ('changed', 'retired') ORDER BY id", (since,)).fetchall():
                self._restore(key, since)
            db.execute("UPDATE threads SET state = CASE WHEN asked_at IS NULL THEN 'open' ELSE 'asked' END, settled_at = NULL "
                       "WHERE settled_at = ?", (since,))

    def _restore(self, key: str, since: float) -> None:
        """The fact under `key` goes, and what it replaced or closed since `since` comes back, with its thread."""
        assert self.db is not None
        db = self.db
        db.execute("DELETE FROM facts WHERE key = ?", (key,))
        db.execute("DELETE FROM threads WHERE key = ? AND said_at >= ?", (key, since))
        old = db.execute("SELECT id, kind, text, at, replaced_at, valid_from, turn_id FROM fact_history WHERE key = ? AND "
                         "replaced_at >= ? ORDER BY id LIMIT 1", (key, since)).fetchone()
        db.execute("DELETE FROM fact_history WHERE key = ? AND replaced_at >= ?", (key, since))
        if old is None:
            return
        said_on = date.fromtimestamp(old[3])
        day = event_day(old[2], said_on) if old[1] in ("said", "learned") else None
        person = None
        if old[1] == "person":
            m = re.match(r"(.+?) is ", old[2])
            person = m.group(1) if m else None
        db.execute("INSERT INTO facts (key, kind, text, at, event_on, person, vec, valid_from, turn_id) "
                   "VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?)",
                   (key, old[1], old[2], old[3], day.isoformat() if day else None, person, old[5], old[6]))
        db.execute("UPDATE threads SET text = ?, event_on = ? WHERE key = ?", (one_line(old[2]), day.isoformat() if day else None, key))
        if key == "work":
            self._same_boss(old[4])

    def _same_boss(self, replaced_at: float) -> None:
        """The work people a new job relabelled ("old boss") are his again."""
        assert self.db is not None
        for hid, pkey, ptext in self.db.execute("SELECT id, key, text FROM fact_history WHERE kind = 'person' AND replaced_at = ?",
                                                (replaced_at,)).fetchall():
            if self.db.execute("UPDATE facts SET text = ?, vec = NULL WHERE key = ? AND (text LIKE '% is their old %' OR text LIKE '% is his old %')",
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
            text = they_line(text)  # the learn call writes "he": she was not told that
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

    def knowledge(self) -> list["knows.Known"]:
        """What she knows of them, by kind (knows.py): read from her facts each time, so a Forget or a Fix of the fact is one
        of the knowledge too."""
        from . import knows

        return knows.knowledge(self.facts())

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
        told_when = bool(_TOLD_WHEN.search(message))
        budget = self.budget_tokens if budget_tokens is None else budget_tokens
        now = self.clock()
        today = date.fromtimestamp(now)
        moment = follow_up_moment(message)
        thread = self.due_thread(today) if moment and not quiet and not self._low_lately(now) else None
        if moment == "peek":  # the Bridge asks whether one is due: nothing else, nothing marked
            return Recall((), (), follow_up_line(thread, today) if thread else "")
        facts = self.facts()
        if not note and not quiet and (about := self._about_me(message, facts, today, budget)) is not None:
            return about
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
        fact_stems = {f.key: _recall_stems(f.text) for f in rest}
        df: dict[str, int] = {}
        for found in fact_stems.values():
            for s in found:
                df[s] = df.get(s, 0) + 1
        total = max(1, len(rest))
        query = self._query(message, relations)
        asking = bool(_ASKING.search(message) or _TELL_ME.search(message)) and not moment and not note
        who, theirs, latest = frozenset(), False, False
        newest_on: frozenset[str] = frozenset()
        if asking:  # what it is about, whose, and of which days (memory-max: _topics, names_of_roles, days_asked)
            who = self._who_asked(message, rest, fact_stems, relations)
            theirs = bool(who)
            if theirs:
                self._add_pronouns(rest, fact_stems, who)
                both = {w for w in who - _KIN_STEMS if w in df}  # nobody they never named
                if both and _AND_ME.search(message):  # "Where are Mia and I off to?": a note of theirs with "we" in it is of both
                    for f in rest:
                        if _WE.search(f.text) and not who & fact_stems[f.key]:
                            fact_stems[f.key] = fact_stems[f.key] | both
            for w in who:
                query[w] = max(query.get(w, 0.0), 0.9)
            for t in sorted(topics_asked(message)):
                for f in rest:
                    if _says_topic(t, _unwrapped(f.text)):
                        fact_stems[f.key] = fact_stems[f.key] | {t}
                        df[t] = df.get(t, 0) + 1
                if t in df:
                    query[t] = 0.9
            for part, much in ((_SLOT_ASKED, 0.0), (_WHEN_PART, 0.5)):  # "What night do I sing?": sing; "...when I'm not at work?": less
                if (m := part.search(message)) and (rest_of := stems(message[:m.start()] + " " + message[m.end():]) & query.keys()) or (m and any(q[0] == "#" for q in query)):
                    for w in stems(m.group(0)) - rest_of:
                        for near in (w, *SYNONYMS.get(w, ())):
                            if near in query and near not in rest_of and near not in who:
                                query[near] *= much
            query = {w: much for w, much in query.items() if much and w not in _TITLE_STEMS}
            of_them = [f for f in rest if who & fact_stems[f.key]]
            if who and _LATEST.search(message):
                of = _ROLE_OF.search(message)  # "Wren's teacher" is who it is about, not what
                about = {q for q in query if q not in who} - _LATEST_WORDS - (stems(of.group(0)) if of else frozenset())
                latest = not any(about & fact_stems[f.key] for f in of_them)
            if not latest and _LATEST.search(message):  # "How's my cousin doing for work?": the newest word on that
                newest_on = frozenset({q for q in query if q not in who} - _LATEST_WORDS)
        # what of theirs has a name ("my car's ... called Doris"): Doris is theirs, not someone
        things = {stem(m.group(1).lower()) for f in rest if asking and not theirs and whose(f.text) == "mine" and not _SOMEONE.search(f.text)
                  for m in _CALLED.finditer(f.text)}
        scores: dict[str, float] = {}
        for f in rest:
            score = sum(math.log(1 + total / df[s]) * weight for s, weight in query.items() if s in fact_stems[f.key])
            if score > 0 and asking:
                if theirs and of_them:  # someone else's: a note that does not name them is hardly it
                    score *= 1.0 if who & fact_stems[f.key] else 0.35
                elif not theirs and f.key.startswith("life:") and _FIRST_PERSON.search(message) \
                        and not _WHO_ASKED.search(message) and whose(f.text) not in ("", "mine", *things):
                    score *= 0.4  # "my dentist" is not Jory's
                said = _unwrapped(f.text)
                if (_WHERE_ASKED.search(message) and _PLACE_NAMED.search(said)) or (_WHO_IS.search(message) and who & fact_stems[f.key] and _SOMEONE.search(said)):
                    score *= ANSWERS
            if score > 0:
                scores[f.key] = score
        if self.embed is not None and query:
            self._add_meaning(message, rest, scores)
        # A fact fits when it shares a word that is rare in her memory (one he used about an eighth of his facts at
        # most), or half of what the message's words and their synonyms could match ("How was running club?" after 80 talks of it)
        reach = sum(math.log(1 + total / df[s]) * weight for s, weight in query.items() if s in df)
        threshold = min(math.log(1 + total / max(2.0, total / 8)), 0.5 * reach) if reach else math.log(1 + total / max(2.0, total / 8))
        off = self._off_days(rest)  # what they called off is of its day too: "Am I free tonight?" finds it
        due = [f for f in rest if (on := f.event_on or off.get(f.key))
               and -EVENT_DAYS_BEFORE <= (today - date.fromisoformat(on)).days <= EVENT_DAYS_AFTER]
        # Equal fit: his own words before what the learn call drew from them, then the newest
        fitting = sorted((f for f in rest if scores.get(f.key, 0) >= threshold),
                         key=lambda f: (-round(scores[f.key], 1), f.kind == "learned", -f.at))
        strong = fitting[:1]
        days = days_asked(message, today) if asking else None
        if asking and fitting:
            best = scores[fitting[0].key]
            strong = [f for f in fitting if scores[f.key] >= STRONG * best - NEAR][:MAX_STRONG]
            for t in sorted(q for q in query if q[0] == "#"):  # ...and the best on each thing asked ("What should I get Noor
                if not any(t in fact_stems[f.key] for f in strong):  # for her birthday?": what she would like, not the day alone)
                    strong += [f for f in fitting if t in fact_stems[f.key]][:1]
        for part in _asked_apart(message) if asking else ():  # "Where do I work, and which night is football?": each has its answer
            its = (self._query(part, relations).keys() | topics_asked(part)) & query.keys()
            each = {f.key: sum(math.log(1 + total / df[s]) * query[s] for s in its & fact_stems[f.key]) for f in rest if f.key in scores}
            most = max(each.values(), default=0.0)
            if most > 0 and most >= 0.5 * sum(math.log(1 + total / df[s]) * query[s] for s in its if s in df) - NEAR \
                    and not any(each.get(f.key, 0.0) >= STRONG * most - NEAR for f in strong):
                found = max((f for f in rest if each.get(f.key, 0.0) >= most - NEAR), key=lambda f: (round(scores[f.key], 1), f.at))
                strong.append(found)
                fitting += [found] if found not in fitting else []
        if latest:  # the newest word on them first
            fitting = strong = sorted(of_them, key=lambda f: (f.kind == "learned", -f.at))[:MAX_STRONG]
        if days is not None:
            first, last = days[0].isoformat(), days[1].isoformat()
            due = [f for f in rest if (on := f.event_on or off.get(f.key)) and first <= on <= last]
            if (days[1] - days[0]).days <= 7:
                due += [f for f in rest if f not in due and _on_a_day(f.text, days)]
        food = asks_about_food(message)
        if food:  # what he can't or won't eat, whatever words he asks with (mem-h5), and whatever day he asks about
            due += [f for f in rest if f not in due and is_diet(f.text)]
        if asking and not told_when and not _BEFORE.search(message):  # "The dentist is done.": that is what there is to say of it
            over = self._done_since(rest, [*due, *fitting])
            due, fitting, strong = (list({g.key: g for f in of for g in [over.get(f.key, f)]}.values()) for of in (due, fitting, strong))
        ended = self._ended(query, strong, rest, fact_stems, df) if asking and not latest and not told_when else {}
        for old, new in ended.items():
            strong = [g for f in strong for g in ((new, f) if f.key == old and new not in strong else (f,))]
            fitting += [new] if new not in fitting else []
        earlier = self._earlier(query, [*strong, *(f for f in fitting if f not in strong)][:COMPARED], fact_stems, scores, latest, who, core,
                                bool(_WHERE_ASKED.search(message)), newest_on, bool(_HOW_MUCH.search(message))) \
            if asking and not told_when and not _BEFORE.search(message) and not _WAS_ASKED.search(message) else {}
        earlier.update({old: True for old in ended})
        strong = [*(f for f in strong if f.key not in earlier), *(f for f in strong if f.key in earlier)]
        picked: list[Fact] = []
        # How it was before, for a question that asks ("Where did I live before?"): the closed windows are its answer,
        # so they take their room first (memory-max step 4: after every fitting fact, none was left for them)
        was, replaced = self._was(message, query, budget)
        best = [*strong, *(f for f in fitting if f not in strong)][:CHANGED_AMONG]
        replaced |= self._outdated(message, [*best, *(f for f in due if f not in best)])
        if replaced:
            fitting = [f for f in fitting if f.key not in replaced]
            strong = [f for f in strong if f.key not in replaced] or fitting[:1]
            due = [f for f in due if f.key not in replaced]
        used = sum(tokens(w) + 1 for w in was)
        lines: dict[str, str] = {}

        def line(f: Fact) -> str:
            # His words that call off what he had planned carry the day he said them: told on Wednesday, "I twisted my
            # ankle, I'm out of the 10k" is something she knows on Sunday, not news (her-day; week run 47384609642,
            # seed 1, d7-02: "You twisted your ankle? Seriously?"). Only these: a day on every line costs her budget.
            told = date.fromtimestamp(f.at) if f.at else today
            if f.key in earlier:
                text = EARLIER.format(day=f"{told.day} {told.strftime('%B')}", text=f.text)
            elif f.key.startswith("life:") and not f.event_on and told < today and _CALLED_OFF.search(f.text):
                text = f"They told you {'yesterday' if (today - told).days == 1 else 'on ' + told.strftime('%a')}: \"{f.text}\""
            elif f.key.startswith("life:"):
                text = f"They said: \"{f.text}\""
            else:
                text = f.text
            text = f"{text} [{when_label(date.fromisoformat(f.event_on), today)}]" if f.event_on else text
            if told_when and f.kind != "learned" and f.at:  # what she drew herself was never told
                text = TOLD_LINE.format(text=text, day=f"{told.strftime('%A')} {told.day} {told.strftime('%B')}")
            return text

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

        # What answers the question best first, then the events of these days, then the rest that fits. Every fact that
        # fits about as well going before the events (week-sim S3) was tried and taken out: on two held-out sets it put
        # what they had said before beside its answer (false recall 0.147, 0.086 without; docs/MEMORY_MAX.md)
        for f in core:
            take(f)
        coming = sorted(due, key=lambda f: f.event_on or off.get(f.key, ""))
        for f in [*coming, *strong, *fitting] if days is not None else [*strong, *coming, *fitting]:
            if take(f):
                for name, person in people.items():  # who someone in a picked fact is
                    if person is not f and person not in picked and re.search(rf"\b{re.escape(person.person or '')}\b", f.text):
                        take(person)
        moments: list[str] = []
        if query and used < budget:
            with self.lock:
                assert self.db is not None
                # not an exchange whose words a correction changed since: its old words ("the dentist on Thursday",
                # moved to Monday) must not come back beside the new (memory-max step 4); a merged repeat is no change
                rows = self.db.execute("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id <= "
                                       "(SELECT MAX(id) FROM turns) - ? AND turn_id NOT IN (SELECT turn_id FROM fact_history "
                                       "WHERE turn_id IS NOT NULL AND COALESCE(why, 'changed') != 'merged') "
                                       "AND turn_id NOT IN (SELECT turn_id FROM flagged_turns "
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
                moment = f"They said \"{one_line(user, 160)}\" and you said \"{one_line(reply, 160)}\""
                if used + tokens(moment) + 1 > budget:
                    break
                moments.append(moment)
                used += tokens(moment) + 1
        # Asked about food, what he can't eat comes first, then what he only dislikes (mem-h5)
        # ...and the line that answers it is the first she reads after who he is (week-sim S3)
        best_fit = fitting[0].key if fitting else None
        order = {f.key: i for i, f in enumerate(sorted(picked, key=lambda f: (
            f not in core, diet_rank(f.text) if food else 2, f.key != best_fit, f.kind != "person", f.at)))}
        follow_up = ""
        if thread is not None:
            follow_up = follow_up_line(thread, today)
            if mark:
                self.mark_asked(thread.key, now)  # once: whatever she makes of it, it is not raised again
        shown = sorted(picked, key=lambda f: order[f.key])
        if not (shown or was or moments or follow_up or note or quiet) and (about := self._about_me(message, facts, today, budget, True)) is not None:
            return about
        say = () if note or quiet or moment else self._says_none(message, facts, shown)
        check = "" if follow_up or quiet else self._check(shown, lines, now, mark)
        if mark and picked and not quiet:  # how often she used each fact (the memory screen's "Why do you remember this?")
            with self.lock:
                assert self.db is not None
                self.db.execute(f"UPDATE facts SET used = used + 1, used_at = ? WHERE key IN ({', '.join('?' * len(picked))})",
                                [now, *[f.key for f in picked]])  # nosec B608: marks only; one statement, one write
        return Recall(tuple(lines[f.key] for f in shown) + tuple(was), tuple(moments), follow_up, check, say)

    def _who_asked(self, message: str, facts: list[Fact], fact_stems: dict[str, frozenset[str]], relations: dict[str, str]) -> frozenset[str]:
        """The people a question is about, by stems: who it names, and the name of whom it names by what they are to them
        ("my aunt": aunt, philippa). Empty when it asks of their own things only ("my dentist" is an appointment)."""
        letters = {stem(m.group(0).lower()) for m in _CAPITALS.finditer(message)} - _given_names()  # an MOT, a GP and the NHS are nobody
        named = _someone(message, relations) - _HOLIDAYS - _TITLE_STEMS - letters
        if (of := _ROLE_OF.search(message)) is not None:  # "Wren's teacher" is whoever a note says that is, not Wren
            whom, role = stem(of.group(1).lower()), stem(of.group(2).lower().split()[-1])
            called = {name for f in facts if whom in fact_stems[f.key] and role in fact_stems[f.key]
                      for r, name in names_of_roles(_unwrapped(f.text)) if r == role} - {whom}
            if called:
                return frozenset(called)
        roles = {stem(w) for m in _SOMEONE.finditer(message) for w in m.group(0).lower().split()[-1:]}
        kin = named | {r for r in roles if r in _KIN_STEMS}
        if not kin and not (roles and _LATEST.search(message)) and not _WHO_ASKED.search(message):
            return frozenset()
        who = kin | roles | {near for r in roles for near in SYNONYMS.get(r, ()) if near in _ROLE_STEMS}  # "my boss": a team lead
        if not (named - roles - _KIN_STEMS):  # no name said: what they are leads to it
            for f in facts:
                if roles & fact_stems[f.key]:
                    who |= {name for role, name in names_of_roles(_unwrapped(f.text)) if role in roles}
        return frozenset(who)

    def _add_pronouns(self, facts: list[Fact], fact_stems: dict[str, frozenset[str]], who: frozenset[str]) -> None:
        """"My mum lives in Galway", then "Her name is Orla": a note that starts with he, she or they
        ("I want to get her a record player": or has him or her in it, and names nobody else) is of whom the note just before it named (within PRONOUN_MINUTES), so it carries their stems too."""
        said = sorted((f for f in facts if f.key.startswith("life:")), key=lambda f: f.at)
        for before, f in zip(said, said[1:]):
            if f.at - before.at <= PRONOUN_MINUTES * 60 and (_OF_THEM.match(f.text) or (_HIM_OR_HER.search(f.text) and not is_anothers(_FIRST_PERSON.sub(" ", _SEEN_BY.sub("", f.text))))):
                fact_stems[f.key] = fact_stems[f.key] | (who & fact_stems[before.key])

    def _about_me(self, message: str, facts: list[Fact], today: date, budget: int, nothing_else: bool = False) -> Optional[Recall]:
        """"What do you know about me?", "What do I like?": what she knows of them, by kind (knows.py), and what to do with
        it; None for any other question. `nothing_else`: her notes had nothing that fits either."""
        from . import knows

        kinds = knows.asked_of_me(message)
        if kinds is None:
            return None
        fresh, clear = self._just_told(facts)
        known = knows.knowledge(facts + fresh)
        lines, tell, _keys = knows.profile(known, kinds, today, max(budget, knows.PROFILE_TOKENS))
        if not lines and len(kinds) < len(knows.KINDS) and not nothing_else:
            return None  # nothing by that kind: her notes may still have it ("What are my hobbies?", "I'm knitting a cardigan")
        say = knows.spoken(known, kinds, today) if clear and knows.just_asks(message) else ()
        return Recall(tuple(lines), (), "", tell, say)

    def _says_none(self, message: str, facts: list[Fact], shown: list[Fact]) -> tuple[str, ...]:
        """What she says when they ask what she knows of a kind ("What do I like?") or of someone ("... about my brother?")
        and they never told her: her notes came up with something else, and her mind would make an answer out of that. ()
        when she may know: a note she could not sort is among those that came up, or some note or turn speaks of them."""
        from . import knows

        if not knows.just_asks(message):
            return ()
        if (who := knows.asked_of_someone(message)):
            words = knows.words_for(who)
            if any(words & stems(f.text) for f in facts) or any(words & stems(text) for text in self._said_with(who)):
                return ()
            return knows.say_no_one(who)
        kinds = knows.asked_of_me(message)
        if kinds is None:
            return ()
        fresh, clear = self._just_told(facts)
        if not clear:
            return ()
        known = knows.knowledge(facts + fresh)
        sorted_keys = {k.key for k in known}
        if any(f.key.startswith("life:") and f.key not in sorted_keys for f in shown):
            return ()
        return knows.spoken(known, kinds, date.fromtimestamp(self.clock()))

    def _just_told(self, facts: list[Fact]) -> tuple[list[Fact], bool]:
        """(what they told her in the last turns that no fact holds yet, whether she can go by it). A turn's words wait
        for the crisis screen's verdict before they are learned, and she is not to say "You haven't told me" of what they
        said a moment ago. Read here only, never written. Not clear: one of those turns is flagged, or speaks of distress;
        then her mind answers, as on any other turn."""
        fresh: list[Fact] = []
        held = {_unwrapped(f.text) for f in facts} | {f.text for f in facts}
        done = self._forget_done()
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT turn_id, at, user_text FROM turns WHERE kind = 'talk' AND at > ? ORDER BY id DESC LIMIT ?",
                                   (self.clock() - JUST_TOLD_MINUTES * 60, JUST_TOLD_TURNS)).fetchall()
            for turn_id, at, text in rows:  # newest first: from one that taught her something back, all are learned
                if self._is_hard(turn_id, text):
                    return [], False
                if self.db.execute("SELECT 1 FROM facts WHERE turn_id = ? LIMIT 1", (turn_id,)).fetchone() is not None:
                    break
                if turn_id in done or asks_forget(text):
                    continue
                if _USED_TO_FEEL.search(text) or _GONE_OFF.search(text) or _LIKE_NOW.search(text):
                    return [], False  # it changes what a fact says: hers to say once it is learned
                people = [(key, kind, line) for key, kind, line in facts_from(text) if kind == "person"]
                told = [(f"life:now:{turn_id}:{n}", "said", line) for n, line in enumerate(told_in(text))]
                fresh[:0] = [Fact(key, kind, line, at, None, line.split(" is ")[0] if kind == "person" else None)
                             for key, kind, line in told + people if line not in held]
        return fresh, True

    def _said_with(self, who: str) -> list[str]:
        """What they said in turns still kept with one of the words for someone, flagged turns too; not the asking itself."""
        from . import knows

        words = sorted(knows.words_for(who))
        like = " OR ".join("user_text LIKE ?" for _ in words)
        with self.lock:
            assert self.db is not None
            rows = self.db.execute(f"SELECT user_text FROM turns WHERE kind = 'talk' AND ({like})", [f"%{w}%" for w in words]).fetchall()  # nosec B608: marks only
        return [row[0] for row in rows if not knows.asked_of_someone(row[0])]

    def _done_since(self, facts: list[Fact], shown: list[Fact]) -> dict[str, Fact]:
        """For each event of theirs in `shown` that has come: the later note that says it is done, which takes its place."""
        events = [f for f in shown if f.event_on and f.key.startswith("life:")]
        if not events:
            return {}
        first = min(f.at for f in events)
        done = [(f, thing) for f in facts if f.at > first and f.key.startswith("life:") and _DONE_SAID.search(f.text)
                for s in _sentences(f.text) for thing in _finished(s)]
        out: dict[str, Fact] = {}
        for old in events:
            for f, thing in done:
                if f.at > old.at and f.key != old.key and (old.event_on or "") <= date.fromtimestamp(f.at).isoformat() \
                        and set(thing) <= stems(old.text):
                    out[old.key] = f
        return out

    def _ended(self, query: dict[str, float], strong: list[Fact], facts: list[Fact], fact_stems: dict[str, frozenset[str]],
               df: dict[str, int]) -> dict[str, Fact]:
        """For each note among the first two that says what they do ("I swim at the baths saturdays"), the newest later one
        of theirs that says it has ended, by a word few notes have ("baths are shut till winter"), whatever it was asked by."""
        out: dict[str, Fact] = {}
        for old in strong[:2]:
            if not old.key.startswith("life:") or not {s for s in query if s[0] == "#"} & (fact_stems[old.key] - _MANY):
                continue
            rare = {s for s in fact_stems[old.key] if s[0] != "#" and df[s] <= RARE and s not in query}
            later = [f for f in facts if f.at > old.at and f.key.startswith("life:") and rare & fact_stems[f.key]
                     and _ENDED.search(f.text) and not is_anothers(f.text)]
            if later:
                out[old.key] = max(later, key=lambda f: f.at)
        return out

    def _earlier(self, query: dict[str, float], facts: list[Fact], fact_stems: dict[str, frozenset[str]],
                 scores: dict[str, float], latest: bool, who: frozenset[str], core: list[Fact], where: bool = False, newest_on: frozenset[str] = frozenset(),
                 how_much: bool = False) -> dict[str, bool]:
        """The notes of theirs a later one on the same thing follows: it answers the question about as well, and they have
        two words or topics in common ("tea, two sugars", then "no sugar in my tea"), or one when the later says it
        changed ("I'm off coffee, peppermint tea only"). Asked `where` a thing is, two places for the same thing are enough.
        They are given with their day: what was true then may not be
        now. Asked the latest on someone, all but the newest."""
        out: dict[str, bool] = {}
        said = [f for f in facts if f.key.startswith("life:")]
        for old in said:
            for new in facts if not latest else said:
                if new.kind in ("person", "learned"):
                    continue
                same_day = date.fromtimestamp(new.at) == date.fromtimestamp(old.at)
                if new.at <= old.at or (same_day and (latest or not _PUTS_RIGHT.search(new.text))):
                    continue
                if not latest:
                    both = (fact_stems[old.key] & fact_stems[new.key]) - _MANY
                    words = {s for s in both if s[0] != "#"}
                    if newest_on & both and (not who or who & both) and scores.get(new.key, 0.0) >= 0.8 * scores.get(old.key, 0.0) - NEAR:
                        out[old.key] = True
                        break
                    news = bool(_NEWS.search(new.text) or _FOR_GOOD.search(new.text) or _PUTS_RIGHT.search(new.text))
                    turned = bool(_NEW_NOW.search(new.text))
                    turned = turned or (len(words - who) >= 2 and _A_NEW.search(new.text) is not None)  # "new skylight's in on the caravan"
                    was, values = _values(old.text), _values(new.text)
                    differ = _differ(was, values)
                    one, other = whose(old.text), whose(new.text)
                    theirs = bool(who & both)
                    of_it = other in {stem(m.group(1).lower()) for m in _CALLED.finditer(old.text)}
                    same = (one == other and bool(one)) or theirs or of_it
                    if old.event_on and not new.event_on and not news and not turned and not _AN_HOUR.search(new.text):
                        continue  # "Thea's having a baby, due the 11th of july" stands whatever else is said of the baby
                    days_differ = bool(theirs and old.event_on and new.event_on and old.event_on != new.event_on)
                    if days_differ and not (both - who) & query.keys() and scores.get(new.key, 0.0) >= 0.8 * scores.get(old.key, 0.0) - NEAR:
                        out[old.key] = True  # "Dad's coming to stay on Friday the 9th", then "he'll arrive Saturday the 17th"
                        break
                    both, words = both - who, words - who  # a name both notes give is not a thing they share
                    if both and (days_differ or (theirs and differ)):
                        shared = 2  # "Dilys is getting married, the 19th of june", "the wedding's the 3rd of july": another day for it
                    else:
                        shared = len(both) if same else len(words)  # "birthday" and its topic are one thing in common, unless it is the same one's
                    if how_much and any(s in query for s in both) and not (one != other and one and other) and _MONEY.search(old.text) and _MONEY.search(new.text):
                        out[old.key] = True  # "he quoted £2,300 for the roof", then "£3,100 all in"
                        break
                    if (theirs and words and _LEFT_NOW.search(new.text)) or (words and {stem(m.group(1).lower()) for m in _NO_TRACE.finditer(new.text)} & words):
                        out[old.key] = True  # "Morven's chucked the dentist's"; "not a trace of that limp"
                        break
                    if not any(s in query for s in both) or not (shared >= 2 or (where and _PUT_THERE.search(new.text) and any(s in query for s in words)) or ((news or both & _ONE) and any(s[0] == "#" for s in both))):
                        continue
                    placed = where and _PUT_THERE.search(new.text) and any(s in query for s in words)
                    # "Rafe's borrowed the tent": the tent, not one of Rafe's
                    moved = placed and any(stem(m.group(1).lower()) in words & query.keys() for m in _THE_THING.finditer(new.text))
                    if not news and not placed and not both & _ONE and not differ and not turned:
                        continue
                    if scores.get(new.key, 0.0) < (0.5 if news or placed or turned else 0.8) * scores.get(old.key, 0.0) - NEAR:
                        continue
                    if one != other and one and other and not theirs and not of_it and not moved:
                        continue  # "my dentist's on 14 April" and "Jory's got the dentist" are two things
                out[old.key] = True
                break
        for topic, key in (("#job", "work"), ("#home", "home")):  # where they work or live now is a fact she keeps by itself
            now = next((f for f in core if f.key == key), None) if topic in query and not who else None
            if now is not None:
                for old in said:
                    if topic in fact_stems[old.key] and whose(old.text) == "mine" and date.fromtimestamp(now.at) > date.fromtimestamp(old.at) \
                            and _PLACED.search(old.text) and not (stems(now.text) & stems(old.text)) - _PLACED_STEMS:
                        out[old.key] = True
        return out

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

    def _off_days(self, facts: list[Fact]) -> dict[str, str]:
        """The day of what each note calls off: the event its words closed, else the day they name. Never the note's own
        `event_on`, which everything that looks ahead reads as an event to come."""
        out: dict[str, str] = {}
        for f in facts:
            if f.event_on or not f.key.startswith("life:") or not _CANCEL.search(f.text) or not _CANCEL.search(_really(f.text)):
                continue
            with self.lock:
                assert self.db is not None
                row = self.db.execute("SELECT text, at FROM fact_history WHERE why = 'retired' AND replaced_at = ? ORDER BY id LIMIT 1",
                                      (f.at,)).fetchone()
            day = event_day(row[0], date.fromtimestamp(row[1])) if row else event_day(f.text, date.fromtimestamp(f.at))
            if day is not None:
                out[f.key] = day.isoformat()
        return out

    def _outdated(self, message: str, facts: list[Fact]) -> set[str]:
        """The keys left out of one answer: of two notes of theirs that hold the same words of the question, the older,
        when the later one says it changed (`_NEWS`) and gives another day or number, or that it is over (`_OVER`). On a
        question of how it was (`_WAS_ASKED`) the later one is left out instead. Nothing is closed or lost."""
        asked = stems(message) - _WHEN_WORDS - _SMALL_TALK - _BEFORE_STEMS - _WAS_STEMS
        strict, broad = bool(_WAS_ASKED.search(message)), bool(_BROAD.search(message))
        # a name alone is not what a habit or a taste is about: "Noor's asleep now" says nothing of where Noor works
        named = stems(" ".join(w for w in message.split()[1:] if w[0].isupper()))
        said = [(f, asked & _stems_e(f.text), _values(f.text)) for f in facts if f.key.startswith("life:")]
        out: set[str] = set()
        known: Optional[dict[str, str]] = None
        for new, held, values in said:
            if not held or not _NEWS.search(new.text) or _NOT_THIS_ONE.search(new.text) or _NOT_TRUE.search(new.text):
                continue
            # what did not happen is no news (review-67 B), and "finished" only of what they finished
            news = " ".join(_really(s) for s in _sentences(new.text) if not _FINISH_WORD.search(s))
            done = [] if _NEWS.search(news) else [thing for s in _sentences(new.text) for thing in _finished(s)]
            if not _NEWS.search(news) and not done:
                continue
            for old, theirs, was in said:
                both = theirs & held
                if old.at >= new.at or not both or not (theirs <= held or len(_topic(old.text) & _topic(new.text)) >= 2):
                    continue
                if (old.event_on and new.event_on and old.event_on != new.event_on) or (values and was and values != was) \
                        or (not broad and not was and not old.event_on and both - named
                            and (_OVER.search(news) or done)):
                    if not done and not values and _IN_PROGRESS.search(old.text) and not _OVER.search(_NOW_WORDS.sub(" ", news)):
                        continue  # "Two walls of the spare room are green now." does not end the painting
                    known = self.people() if known is None else known
                    of = _DOING_OBJECT.search(old.text)
                    if done and not any(set(thing) <= stems(old.text) and (of is None or _own_doing(old, of.start())) for thing in done):
                        continue
                    if not _another(new.text, old, known):
                        out.add(new.key if strict else old.key)
        return out

    def _was(self, message: str, query: dict[str, float], room: int) -> tuple[list[str], set[str]]:
        """A question about how things were before: up to MAX_WAS closed windows of facts she still holds that share its words (a merged
        duplicate is no window), the best fit first, then the latest closed, each as WAS_LINE, within `room` tokens;
        and, when it can only mean how it was (`_WAS_ASKED`), the keys of what replaced the best fit."""
        strict = bool(_WAS_ASKED.search(message))
        if not query or not (strict or _BEFORE.search(message)) or not _ASKING.search(message):
            return [], set()
        skip = _BEFORE_STEMS | _WAS_STEMS if strict else _BEFORE_STEMS
        with self.lock:
            assert self.db is not None
            # only a window of a fact she still holds: the memory screen shows it under that fact, and forgetting the
            # fact takes it (the review of d80df2d); a window whose fact is gone reaches her prompt no more
            rows = self.db.execute("SELECT id, text, replaced_at, key FROM fact_history WHERE COALESCE(why, 'changed') != 'merged' "
                                   "AND key IN (SELECT key FROM facts) ORDER BY replaced_at DESC, id DESC LIMIT 200").fetchall()
        scored = []
        for row_id, text, until, key in rows:
            found = stems(_unwrapped(text))
            score = sum(round(weight * 10) for s, weight in query.items() if s in found and s not in skip)
            if score >= 6:  # one of its words, or an everyday synonym ("job" for their "work")
                scored.append((-score, -until, -row_id, text, until, key))
        out: list[str] = []
        replaced: set[str] = set()
        for score, _u, _i, text, until, key in sorted(scored):
            line = WAS_LINE.format(day=date.fromtimestamp(until).isoformat(), text=text)
            if line in out:  # the same window twice: the next one may still fit
                continue
            if len(out) >= MAX_WAS or tokens(line) + 1 > room:
                break
            out.append(line)
            room -= tokens(line) + 1
            if strict and score == min(s[0] for s in scored) and key.startswith("life:"):
                replaced.add(key)
        return out, replaced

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
