#!/usr/bin/env python3
"""Records her memory's behaviour as vectors the Swift port (AmikaCore MemoryStore.swift) replays for parity.

How: the brain's memory tests and the week, follow-up and memory-long eval tests run under pytest with this file as a
plugin (`-p memory_vectors`). It swaps `amika_brain.memory.MemoryStore` for a subclass that writes down every call a
test, the brain or an eval makes on a store (its arguments, the clock at that moment, what it returned) and a digest of
every row of the store after it. Calls to the module's word rules from a test (event_date, facts_from, ...) are written
down too. All the text is the tests' and the eval scripts' own, all made up: nothing of the user's.

    python3 tools/memory_vectors.py                 # writes AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/*.json
    python3 tools/memory_vectors.py --check         # records into a temporary folder; exits 1 if that differs from them

A recording is the same byte for byte each time: a store opened without a clock of its own (a test's, the brain's, an
eval's) gets the recorder's fixed one (`FixedClock`: FIXED_START, moving FIXED_STEP each time it is read, back at the
start for each test), and `uuid.uuid4` (the evals' turn ids) is drawn from a generator seeded with the test's name. So
`--check` fails exactly when memory.py, its tests or the eval scripts changed what the vectors hold and nobody
recorded them again.

Each vector file holds scenarios (one per test); a scenario holds ops in the order they happened:
- open:  a store opened at a path label, with keep_turns, max_facts and budget_tokens; `seed_sql` when the file was
         there before (a copy, an older file a test made): its SQL dump, so the replay starts from the same rows.
- call:  a method of a store: name, args, kwargs, `now` (the store's clock, held for the call), `ret`, `dump` (the
         SHA-256 of every row after it, `canonical_dump`), `raises` when it raised.
- load:  the rows changed between two calls by something that is not a store method (a test's own SQL): the rows.
- fn:    a module function a test called, with its args and what it returned.
A store that has an embedding model set (recall by meaning, off by default) marks its calls `embed`: the replay
skips them and counts them.
"""
from __future__ import annotations

import argparse
import functools
import hashlib
import json
import os
import random
import sqlite3
import struct
import subprocess  # nosec B404: runs pytest on this checkout's own tests
import sys
import tempfile
import threading
import time
import uuid
from datetime import date
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures" / "memory"
PY = ROOT / "amika-watch-bridge" / ".venv" / "bin" / "python"
FIXED_START = 1796133600.0  # 2026-12-01 09:00 in New York: the clock of a store opened without one of its own
FIXED_STEP = 0.25  # seconds it moves on each read, so turns and facts keep their order
TZ = "America/New_York"  # not UTC: a day worked out in the wrong zone shows (and DST is crossed in the scripts)
SUITES = {
    # name: (working directory, test paths)
    "brain": ("amika-brain", ["tests/test_memory.py", "tests/test_memory_life.py", "tests/test_memory_diet.py",
                              "tests/test_follow_up.py", "tests/test_honest_memory.py",
                              "tests/test_memory_time.py", "tests/test_forget_that.py", "tests/test_memory_max.py", "tests/test_memory_ask.py",
                              "tests/test_nothing_changed.py"]),
    "evals": (".", ["testkit/evals/tests/test_week.py", "testkit/evals/tests/test_follow_up_eval.py",
                    "testkit/evals/tests/test_memory_long.py", "testkit/evals/tests/test_memory_max.py",
                    "testkit/evals/tests/test_memory_sixty.py"]),
}
METHODS = ("add_turn", "cut_turn", "drop_turn", "recent_turns", "learn", "retire", "history", "people", "learn_from",
           "threads", "forget_thread", "forget_spoken", "is_forget", "due_thread", "mark_asked", "learn_inferred", "facts", "recall", "counts", "wipe",
           "close", "fill_vectors", "flag_turn", "mark_care", "why", "promises", "due_promise", "mark_promise", "nightly")
FUNCTIONS = ("stem", "stems", "words", "one_line", "tokens", "event_date", "event_day", "when_label", "is_diet",
             "diet_rank", "asks_about_food", "chunks_from", "facts_from", "thread_of", "opens_with_greeting",
             "follow_up_moment", "thread_due", "follow_up_line", "people_from", "unsaid", "stated_name", "promises_in",
             "promise_line", "topics_asked", "names_of_roles", "is_anothers", "whose", "days_asked")
READS = ("facts", "threads", "history", "people", "recent_turns", "counts")  # what they return follows from the rows
TABLES = (("turns", "id, turn_id, at, kind, user_text, reply_text, reply_raw", "id"),
          ("facts", "id, key, kind, text, at, event_on, person, vec, turn_id, valid_from, sure, seen, used, used_at, checked_at", "id"),
          ("fact_history", "id, key, kind, text, at, replaced_at, valid_from, turn_id, why", "id"),
          ("threads", "id, key, text, said_at, event_on, state, asked_at, settled_at", "id"),
          ("meta", "name, value", "name"),
          ("promise_marks", "turn_id, n, state, at", "turn_id, n"))


# ------------------------------------------------------------------------------------------------ rows
def cell(value) -> str:
    """One value, typed, in a form the Swift side writes the same: N, i<int>, f<IEEE-754 bits>, s<UTF-8 hex>, b<hex>."""
    if value is None:
        return "N"
    if isinstance(value, bool):
        return f"i{int(value)}"
    if isinstance(value, int):
        return f"i{value}"
    if isinstance(value, float):
        return "f" + struct.pack(">d", value).hex()
    if isinstance(value, str):
        return "s" + value.encode("utf-8", "surrogatepass").hex()
    return "b" + bytes(value).hex()


def canonical_dump(db: sqlite3.Connection) -> str:
    lines = []
    for table, columns, order in TABLES:
        lines.append(f"#{table}")
        for row in db.execute(f"SELECT {columns} FROM {table} ORDER BY {order}"):  # nosec B608: names from TABLES
            lines.append("|".join(cell(v) for v in row))
    lines.append("#sqlite_sequence")
    for row in db.execute("SELECT name, seq FROM sqlite_sequence ORDER BY name"):
        lines.append("|".join(cell(v) for v in row))
    return "\n".join(lines) + "\n"


def digest(db: sqlite3.Connection) -> str:
    return hashlib.sha256(canonical_dump(db).encode()).hexdigest()


def stamp(op: dict, db: sqlite3.Connection) -> str:
    """Put the rows' digest on an op; with MEMORY_VECTORS_TEXT=1 (debugging a mismatch) the rows themselves too."""
    text = canonical_dump(db)
    op["dump"] = hashlib.sha256(text.encode()).hexdigest()
    if os.environ.get("MEMORY_VECTORS_TEXT") == "1":
        op["dump_text"] = text
    return op["dump"]


def rows_of(db: sqlite3.Connection) -> dict:
    out = {}
    for table, columns, order in TABLES:
        out[table] = [[cell(v) for v in row] for row in db.execute(f"SELECT {columns} FROM {table} ORDER BY {order}")]  # nosec B608
    out["sqlite_sequence"] = [[cell(v) for v in row] for row in db.execute("SELECT name, seq FROM sqlite_sequence")]
    return out


# ------------------------------------------------------------------------------------------------ values
def plain(value):
    """A value as JSON: dataclasses as dicts, a date as {"date": iso}, sets sorted."""
    from dataclasses import fields, is_dataclass

    if value is None or isinstance(value, (bool, int, str)):
        return value
    if isinstance(value, float):
        return value if value == value and abs(value) != float("inf") else repr(value)
    if isinstance(value, date):
        return {"date": value.isoformat()}
    if is_dataclass(value):
        out = {f.name: plain(getattr(value, f.name)) for f in fields(value)}
        if hasattr(value, "block"):
            out["block"] = value.block()
        return out
    if isinstance(value, dict):
        return {str(k): plain(v) for k, v in value.items()}
    if isinstance(value, (set, frozenset)):
        return sorted(plain(v) for v in value)
    if isinstance(value, (list, tuple)):
        return [plain(v) for v in value]
    if isinstance(value, Path):
        return str(value)
    raise TypeError(type(value).__name__)


class FixedClock:
    """A clock that is the same on every run: FIXED_START, then FIXED_STEP later each time it is read."""

    def __init__(self):
        self.lock = threading.Lock()
        self.reset()

    def reset(self) -> None:
        with self.lock:
            self.now = FIXED_START

    def __call__(self) -> float:
        with self.lock:
            now = self.now
            self.now += FIXED_STEP
            return now


class Recorder:
    def __init__(self, out: Path):
        self.out = out
        self.lock = threading.RLock()
        self.local = threading.local()
        self.scenarios: list[dict] = []
        self.ops: list[dict] | None = None
        self.stores: dict[int, dict] = {}  # id(store) -> {"n": n, "dump": last digest}
        self.paths: dict[str, str] = {}
        self.clock = FixedClock()
        self.random = random.Random(0)

    def uuid4(self) -> uuid.UUID:
        with self.lock:
            return uuid.UUID(int=self.random.getrandbits(128), version=4)

    def depth(self) -> int:
        return getattr(self.local, "depth", 0)

    def begin(self, name: str) -> None:
        self.ops = []
        self.stores, self.paths = {}, {}
        self.clock.reset()
        self.random.seed(name)  # a str seed is hashed with SHA-512: the same on every run, whatever PYTHONHASHSEED is
        os.environ["TZ"] = TZ  # an eval before it may have set the process to UTC (harness.in_utc)
        time.tzset()
        self.scenarios.append({"id": name, "tz": TZ, "ops": self.ops})

    def label(self, path) -> str:
        key = str(Path(path).expanduser().resolve())
        return self.paths.setdefault(key, f"p{len(self.paths)}")

    def emit(self, op: dict) -> None:
        if self.ops is not None:
            zone = os.environ["TZ"]  # the zone its days are worked out in: an eval that runs in UTC says so
            if not self.ops:
                self.scenarios[-1]["tz"] = zone
            elif self.scenarios[-1]["tz"] != zone:
                raise RuntimeError(f"{self.scenarios[-1]['id']}: the zone changed after the first call, to {zone}")
            self.ops.append(op)

    def write(self) -> None:
        """Every scenario with ops. Kept smaller: a module function called again with the same arguments is written
        once per file, and a read whose answer follows from the rows (facts, threads, history, ...) keeps its answer
        only the first time in a scenario: the rows' digest after every op already holds the rest."""
        self.out.parent.mkdir(parents=True, exist_ok=True)
        kept = [s for s in self.scenarios if s["ops"]]
        seen: set[str] = set()
        for scenario in kept:
            reads: set[str] = set()
            ops = []
            for op in scenario["ops"]:
                if op["op"] == "fn":
                    sig = json.dumps([scenario["tz"], op["name"], op["args"], op["kwargs"]], sort_keys=True)
                    if sig in seen:
                        continue
                    seen.add(sig)
                elif op["op"] == "call" and op["name"] in READS:
                    if op["name"] in reads:
                        op.pop("ret", None)
                    reads.add(op["name"])
                ops.append(op)
            scenario["ops"][:] = ops
        self.out.write_text(json.dumps({"version": 1, "scenarios": kept}, ensure_ascii=False, separators=(",", ":")) + "\n",
                            encoding="utf-8")


REC: Recorder | None = None


def install(rec: Recorder) -> None:
    from amika_brain import memory

    base = memory.MemoryStore

    class Recording(base):  # type: ignore[misc, valid-type]
        def __init__(self, path, *args, **kwargs):
            names = ("keep_turns", "max_facts", "repo_root", "clock", "budget_tokens")
            given = dict(zip(names, args)) | kwargs
            if "clock" not in given:  # the real time would differ on every run
                kwargs["clock"] = given["clock"] = rec.clock
            self._user_clock = given["clock"]
            self._held = None
            top = rec.depth() == 0
            with rec.lock:
                op = None
                if top and rec.ops is not None:
                    file = Path(path).expanduser()
                    label = rec.label(file)
                    live = any(s.get("label") == label and not s.get("closed") for s in rec.stores.values())
                    op = {"op": "open", "store": len(rec.stores), "path": label,
                          "keep_turns": given.get("keep_turns", 5000), "max_facts": given.get("max_facts", 2000),
                          "budget_tokens": given.get("budget_tokens", memory.BUDGET_TOKENS),
                          "now": float(self._user_clock())}
                    if not file.exists():
                        op["fresh"] = True  # removed since it was last open (week.py's memory-off nights): start empty
                    elif not live:
                        src = sqlite3.connect(file)
                        op["seed_sql"] = "\n".join(src.iterdump())
                        src.close()
                rec.local.depth = rec.depth() + 1
                self._held = op["now"] if op else None
                try:
                    super().__init__(path, *args, **kwargs)
                except Exception as exc:
                    if op is not None:
                        op["raises"] = type(exc).__name__
                        rec.emit(op)
                    raise
                finally:
                    rec.local.depth = rec.depth() - 1
                    self._held = None
                if op is not None:
                    rec.stores[id(self)] = {"n": op["store"], "label": op["path"], "dump": stamp(op, self.db)}
                    rec.emit(op)

        @property
        def clock(self):
            held = getattr(self, "_held", None)
            return (lambda: held) if held is not None else self._user_clock

        @clock.setter
        def clock(self, value):
            self._user_clock = value

    def wrap(name):
        method = getattr(base, name)

        @functools.wraps(method)
        def call(self, *args, **kwargs):
            entry = rec.stores.get(id(self))
            if rec.depth() > 0 or entry is None or rec.ops is None:
                return method(self, *args, **kwargs)
            with rec.lock:
                if self.db is not None and not entry.get("closed"):
                    now_digest = digest(self.db)
                    if now_digest != entry["dump"]:
                        rec.emit({"op": "load", "store": entry["n"], "rows": rows_of(self.db), "dump": now_digest})
                op = {"op": "call", "store": entry["n"], "name": name, "args": plain(list(args)), "kwargs": plain(kwargs),
                      "now": float(self._user_clock())}
                if getattr(self, "embed", None) is not None:
                    op["embed"] = True
                rec.local.depth = 1
                self._held = op["now"]
                try:
                    ret = method(self, *args, **kwargs)
                except Exception as exc:
                    op["raises"] = type(exc).__name__
                    ret = None
                    raised = exc
                else:
                    raised = None
                finally:
                    rec.local.depth = 0
                    self._held = None
                op["ret"] = plain(ret)
                if name == "close":
                    entry["closed"] = True
                if self.db is not None:
                    entry["dump"] = stamp(op, self.db)
                rec.emit(op)
                if raised is not None:
                    raise raised
                return ret

        return call

    for name in METHODS:
        setattr(Recording, name, wrap(name))
    Recording.__name__ = Recording.__qualname__ = "MemoryStore"
    memory.MemoryStore = Recording

    def wrap_fn(name):
        fn = getattr(memory, name)

        @functools.wraps(fn)
        def call(*args, **kwargs):
            if rec.depth() > 0 or rec.ops is None:
                return fn(*args, **kwargs)
            rec.local.depth = 1
            try:
                ret = fn(*args, **kwargs)
            finally:
                rec.local.depth = 0
            try:
                rec.emit({"op": "fn", "name": name, "args": plain(list(args)), "kwargs": plain(kwargs), "ret": plain(ret)})
            except TypeError:
                pass  # an argument the replay cannot take (a callable): not a vector
            return ret

        if hasattr(fn, "cache_clear"):
            call.cache_clear = fn.cache_clear  # type: ignore[attr-defined]
        return call

    for name in FUNCTIONS:
        setattr(memory, name, wrap_fn(name))


# ------------------------------------------------------------------------------------------------ pytest plugin
def pytest_configure(config):
    global REC
    out = os.environ.get("MEMORY_VECTORS_OUT")
    if not out:
        return
    REC = Recorder(Path(out))
    install(REC)
    uuid.uuid4 = REC.uuid4  # the evals' turn ids; only in this recording's own pytest process


@pytest.hookimpl(tryfirst=True)
def pytest_runtest_setup(item):
    if REC is not None:
        REC.begin(item.nodeid)


def pytest_unconfigure(config):
    if REC is not None:
        REC.write()


# ------------------------------------------------------------------------------------------------ CLI
def record(out_dir: Path) -> list[Path]:
    written = []
    for suite, (cwd, tests) in SUITES.items():
        out = out_dir / f"{suite}.json"
        env = {**os.environ, "MEMORY_VECTORS_OUT": str(out), "TZ": TZ,
               "PYTHONPATH": os.pathsep.join([str(ROOT / "tools"), str(ROOT / "amika-brain"), str(ROOT / "testkit" / "evals"),
                                              os.environ.get("PYTHONPATH", "")]),
               "PYTHONHASHSEED": "0"}
        cmd = [str(PY if PY.exists() else sys.executable), "-m", "pytest", "-q", "-p", "no:cacheprovider", "-p", "memory_vectors",
               *tests]
        code = subprocess.call(cmd, cwd=ROOT / cwd, env=env)  # nosec B603: this checkout's own tests
        if code != 0:
            raise SystemExit(f"{suite}: pytest exited {code}")
        written.append(out)
    return written


LEARN_EXCHANGES = [  # made up
    ("My sister Nora is moving to Leeds on the 14th. I'm helping with the van.", "Oh, that's a big move! Is she nervous?",
     "2026-11-10T19:05:00"),
    ("I can't eat peanuts, I'm allergic. Also, \"call me Sam\" \u2014 everyone does.\nNew line\there.",
     "Got it, Sam. No peanuts. \U0001F95C", "2026-03-29T01:30:00"),
    ("x" * 1300, "y" * 700, "2026-12-31T23:59:59"),
    ("", "", "2027-01-01T00:00:00"),
]
LEARN_ANSWERS = [
    '{"facts": ["He has a sister called Nora.", "Nora moves to Leeds on 2026-11-14."]}',
    '{"facts": []}', '{"facts": "He likes tea."}', '["He likes tea."]', 'not json', '',
    '{"facts": ["a", 1, null, "b", "c", "d", "e", "f", "g"]}', '  {"facts": ["He runs."], "other": 2}  ',
    '{"facts": ["He said \\"hi\\" \\u00e9."]}', '{"nope": ["x"]}', 'null', '{"facts": ["One.", ["nested"]]}',
    # made-up non-facts (ollama.py LEARN_EMPTY): dropped before the five are kept, so a sixth real one gets in
    '{"facts": ["His sister\'s name is not mentioned.", "He has a cat called Pip.", "His job is UNKNOWN.", '
    '"His address is Not Specified.", "His age is not known.", "He runs on Sundays.", "He likes tea.", '
    '"He speaks Czech.", "He plays the oboe.", "He has a brother called Tomas."]}',
    '{"facts": ["His favourite band: unknown", "He knows Lena.", "Not mentioned"]}',
]
# made-up facts, each with whether ollama.py `learn_empty` drops it; the fold is A-Z only, so a Kelvin sign ("\u212a")
# is not read as k and a capital dotted I ("\u0130") is left as it is, the same in Python and Swift
LEARN_EMPTY_FACTS = [
    "His job is unknown.", "His job is Unknown.", "HIS JOB IS NOT KNOWN.", "his pet is not specified", "Not mentioned",
    "He knows a lot.", "He is known for his jokes.", "He mentioned his sister.", "He is not mentioning it.",
    "His job is \u0130 unknown", "His job is un\u212anown.", "His job is unknow n.", "", "He likes tea.",
    "His name is unspecified.", "His age is UNSPECIFIED", "His job is not stated.", "Not Stated", "He stated his plans.",
    "He specified the date.", "He is not stating it.", "His name is not provided.", "His job is NOT PROVIDED",
    "He provided the snacks.", "He is not providing it.",
    # the learn prompt's own words echoed back (round 18): dropped; a fact that only shares a word with them stays
    "His close friend would remember his name.", "His close friend would remember his place of origin.",
    "His Close Friend Would Remember it.", "He remembers every birthday.", "He is a friend of Lena's.",
    "It will still be true next month.", "He hates small talk.", "He talks a lot.",
]


# (fact, his words in that exchange) for about_him.py: the facts the learn call kept on memory-long runs 47564293092,
# 47566193152 and 47579050144 that it changes, a fixed sample of those it keeps, and edge cases (a possession verb, a
# phrase on the subject, a curly apostrophe, a title, "I" in the sentence, no words, a Kelvin sign). Fixture names only.
ABOUT_HIM_CASES = [
    ["His name is Biscuit.", "My dog is called Biscuit. He's a beagle and he snores."],
    ["He lives in Denver.", "My sister Nora is a nurse in Denver."],
    ["He lives in Spokane.", "My mum Linda lives in Spokane. She's a retired teacher."],
    ["He plays guitar in a covers band.", "My friend Jake from college plays guitar in a covers band."],
    ["He is named Jake.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["He is getting married on December 5th.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["His name is Priya's card giver.", "Priya was sad but she gave me a nice card."],
    ["He hides under the bed when the vacuum cleaner is on.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His name is Marco.", "Marco says I'm learning fast. Felt good."],
    ["He is named Leo.", "Nora has a baby boy called Leo. He's eight months old."],
    ["He is eight months old.", "Nora has a baby boy called Leo. He's eight months old."],
    ["His name is Nora's son.", "Nora has a baby boy called Leo. He's eight months old."],
    ["He is named Jake.", "My friend Jake from college plays guitar in a covers band."],
    ["His name is likely something other than Nora", "Nora flew home tonight. The flat feels quiet."],
    ["He hates the vacuum cleaner.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["He hides under the bed.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His name is likely Biscuit.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His name is Nora.", "Nora has a baby boy called Leo. He's eight months old."],
    ["He dislikes the vacuum cleaner.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["He is named Marco.", "Marco says I'm learning fast. Felt good."],
    ["He is named Nora.", "My sister Nora is a nurse in Denver."],
    ["He is named Leo.", "Nora's here! Leo slept the whole flight."],
    ["His name is Jake.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["He dislikes vacuum cleaners.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His name is Biscuit.", "Back home. Biscuit went crazy when he saw me."],
    ["His name is Gerald.", "I've been learning to bake sourdough. My starter is called Gerald."],
    ["He is named Nora.", "Nora is flying in on Saturday to stay for the weekend."],
    ["His name is Nora.", "Nora flew home tonight. The flat feels quiet."],
    ["He dislikes the vacuum cleaner", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["He is named Leo", "Nora's here! Leo slept the whole flight."],
    ["His name is Nora", "Nora flew home tonight. The flat feels quiet."],
    ["His name is Biscuit.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["He knows his mother will walk properly in six weeks.", "Mum's surgery went well. The surgeon said she'll walk properly in six weeks."],
    ["He considers Marco to be nice.", "First day at Cedar Labs. My team lead is called Marco. He seems nice."],
    ["He likes his child to sleep on planes", "Nora's here! Leo slept the whole flight."],
    ["He grew up in Bend.", "I grew up in Bend. Moved to Portland for college."],
    ["He is running a half marathon on November 22nd.", "My half marathon is on November 22nd."],
    ["He is a friend of the speaker.", "My friend Jake from college plays guitar in a covers band."],
    ["He likes reading about the history of maps.", "I'm reading a book about the history of maps."],
    ["He nearly had a reaction to shrimp.", "I'm allergic to shellfish, by the way. Shrimp nearly killed me once."],
    ["He lives in a place that Amika knows.", "Night, Amika."],
    ["He lives in a house.", "I'm thinking of painting the living room green."],
    ["He likes his daughter to sleep on planes", "Nora's here! Leo slept the whole flight."],
    ["He owns a beagle named Biscuit.", "My dog is called Biscuit. He's a beagle and he snores."],
    ["He owns a dog named Biscuit.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His mum loves hearing from him.", "I call my mum every Sunday evening."],
    ["He lives in a place that will still be true next month.", "I hate cilantro. It tastes like soap to me."],
    ["His friend would remember his intention to paint the living room.", "I'm thinking of painting the living room green."],
    ["His mother is cheerful.", "In Spokane now. Mum's tired but cheerful."],
    ["He has a close friend who remembers him.", "The interview went okay I think. They asked a lot about testing."],
    ["He felt good.", "Marco says I'm learning fast. Felt good."],
    ["He lives in a place where Nora will visit", "Nora is flying in on Saturday to stay for the weekend."],
    ["His sister Nora works as a nurse in Denver.", "My sister Nora is a nurse in Denver."],
    ["His lasting likes include Nora.", "Nora is flying in on Saturday to stay for the weekend."],
    ["He lives in a place that is referred to as 'this' (implied from the conversation).", "My interview at Cedar Labs is on Friday. I'm nervous."],
    ["He was nearly killed by shrimp.", "I'm allergic to shellfish, by the way. Shrimp nearly killed me once."],
    ["He is the best man for Jake's wedding.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["He has a neighbour named Mrs. Okafor.", "My neighbour Mrs. Okafor gave me tomatoes from her garden again."],
    ["His friend would remember that he works as a film editor.", "Long day. I just want to watch a film."],
    ["He plans to paint the living room green.", "I'm thinking of painting the living room green."],
    ["He likes classical music.", "Nora is flying in on Saturday to stay for the weekend."],
    ["He has a friend named Leo", "We carved pumpkins with Leo tonight. He tried to eat one."],
    ["Biscuit hates the vacuum cleaner.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["His work is not mentioned.", "I've never given a speech. I'm terrified."],
    ["He is going to drive up to Spokane.", "I'm going to drive up to Spokane after the surgery to help her."],
    ["His dislikes include tidying up.", "Nora is flying in on Saturday to stay for the weekend."],
    ["His wedding is a huge event.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["He lives in a small town.", "The interview went okay I think. They asked a lot about testing."],
    ["He is his mother's son.", "Mum made me promise to eat vegetables."],
    ["He is friends with Jake from college.", "My friend Jake from college plays guitar in a covers band."],
    ["He has a friend named Nora", "Nora's here! Leo slept the whole flight."],
    ["He is nervous about his interview at Cedar Labs.", "My interview at Cedar Labs is on Friday. I'm nervous."],
    ["His close friend would remember his work in testing.", "The interview went okay I think. They asked a lot about testing."],
    ["He has plans with a date.", "Priya was sad but she gave me a nice card."],
    ["His name is currently unknown.", "Mum's surgery went well. The surgeon said she'll walk properly in six weeks."],
    ["He is helping his wife after surgery.", "I'm going to drive up to Spokane after the surgery to help her."],
    ["He mutters 'check' in his sleep.", "I play chess online most nights before bed."],
    ["He was born on March 3rd.", "My birthday is March 3rd, so you know."],
    ["His friend would remember Nora flying in to stay for the weekend.", "Nora is flying in on Saturday to stay for the weekend."],
    ["He wants to plan a stag weekend.", "Jake wants me to plan the stag weekend. We're thinking of Seattle."],
    ["His lasting likes include reading.", "I'm reading a book about the history of maps."],
    ["Biscuit hides under the bed.", "Biscuit hates the vacuum cleaner. He hides under the bed."],
    ["He works as a software engineer.", "I've never given a speech. I'm terrified."],
    ["His work schedule includes Friday afternoons off", "Cedar Labs gives everyone Friday afternoons off. Amazing."],
    ["He likes his dog to snore.", "My dog is called Biscuit. He's a beagle and he snores."],
    ["His lasting likes and dislikes include hating cilantro.", "I hate cilantro. It tastes like soap to me."],
    ["He has a close friend who cares about him.", "Back home. Biscuit went crazy when he saw me."],
    ["His friend will remember Nora flying in to stay for the weekend", "Nora is flying in on Saturday to stay for the weekend."],
    ["His friend would remember his preference for green paint.", "I'm thinking of painting the living room green."],
    ["He has a nephew named Leo.", "Nora has a baby boy called Leo. He's eight months old."],
    ["He is allergic to shellfish.", "I'm allergic to shellfish, by the way. Shrimp nearly killed me once."],
    ["He owns a pet named Leo", "Nora's here! Leo slept the whole flight."],
    ["He owns a snoring beagle.", "My dog is called Biscuit. He's a beagle and he snores."],
    ["He went to college.", "My friend Jake from college plays guitar in a covers band."],
    ["He lives in Spokane.", "My mum\u2019s in Spokane. Mum lives in Spokane with Mrs. Rosa."],
    ["His name is Lena.", "Dr. Lena Mark is my dentist. She is kind."],
    ["He is named Tom.", "I met Tom today."],
    ["He hates rain.", ""],
    ["His name is Nora.", "my sister is called Nora and she lives in Denver."],
    ["He plays chess.", "My team lead Priya plays chess at lunch. I watch."],
    ["He is \u212aind.", "My uncle Tom is kind."],
    ["He is eight.", "My baby boy Leo is eight months old!"],
    # he says it of himself too: his, unchanged, and no second fact for the other
    ["He likes hiking.", "My sister Nora likes hiking. I like it too."],
    ["He plays guitar.", "My friend Jake plays guitar. So do I."],
    ["He lives in Spokane.", "My mum lives in Spokane and I live there now too."],
    ["He lives in Spokane.", "My mum Linda lives in Spokane. I live there too."],
    ["He plays guitar.", "My friend Jake plays guitar. Me too."],
    # near misses: his sentence shares nothing with the fact, so it still moves
    ["He likes hiking.", "My sister Nora likes hiking. I'm tired today."],
    ["He plays guitar.", "My friend Jake plays guitar. I went home early."],
    ["He lives in Spokane.", "My mum Linda lives in Spokane. I'm driving up on Saturday."],
    ["He is a nurse.", "My sister Nora is a nurse. I have a cat."],
    # where he lives, who with, his spouse: only when his own words say it (F-phone-48005)
    ["He lives with Nora.", "Nora is flying in on Saturday to stay for the weekend."],
    ["He lives in Spokane.", "I'm driving up to Spokane on Saturday."],
    ["He lives somewhere.", "Night, Amika."],
    ["He is married.", "Jake is getting married on December 5th! He asked me to be his best man."],
    ["His home is in Denver.", "My sister Nora is a nurse in Denver."],
    # his own words: kept
    ["He lives in a flat.", "Nora flew home tonight. The flat feels quiet."],
    ["He lives in a flat on the third floor.", "My flat is on the third floor and there's no lift."],
    ["He grew up in Bend.", "I grew up in Bend. Moved to Portland for college."],
    ["He moved to Portland for college.", "I grew up in Bend. Moved to Portland for college."],
    ["He lives with Tom.", "I live with my flatmate Tom."],
    ["He lives in Denver.", "We\u2019ve lived in Denver for years."],
    ["His wife is named Ana.", "My wife Ana is a nurse."],
    ["He is married.", "I'm married, ten years in May."],
    ["He has a wife who likes gardening.", "Our wedding was in May. She loves gardening."],
]
# The same cases with the curly mark the iPhone types and with no apostrophe at all (round 15: his words are read with
# their marks straightened, memory.straight; what is kept gives back his own characters).
ABOUT_HIM_CASES += [[fact.replace("'", mark), said.replace("'", mark)] for mark in ("’", "")
                    for fact, said in list(ABOUT_HIM_CASES) if "'" in fact + said]


def record_learn(out: Path) -> Path:
    """The learn call's prompt and the parse of its answer (ollama.py `OllamaMind.facts`), for made-up exchanges."""
    import threading as _threading
    from datetime import datetime
    from zoneinfo import ZoneInfo

    sys.path.insert(0, str(ROOT / "amika-brain"))
    from amika_brain.ollama import LEARN_TOKENS, OllamaMind

    class Fake:
        def __init__(self, raw):
            self.raw, self.bodies = raw, []

        def chat(self, body, stop=None, stats=None):
            self.bodies.append(body)
            yield self.raw

    prompts, parses = [], []
    for user, reply, now in LEARN_EXCHANGES:
        mind = OllamaMind.__new__(OllamaMind)
        mind.ollama, mind.learn_with_persona = Fake('{"facts": []}'), False
        when = datetime.fromisoformat(now)
        mind.clock = lambda when=when: when
        mind.body = lambda messages, num_predict=None, json_format=False: {"messages": messages, "num_predict": num_predict,
                                                                          "json": json_format}
        mind.facts(user, reply, _threading.Event())
        body = mind.ollama.bodies[0]
        prompts.append({"user": user, "reply": reply, "now": when.replace(tzinfo=ZoneInfo(TZ)).timestamp(), "tz": TZ,
                        "prompt": body["messages"][0]["content"], "num_predict": body["num_predict"], "json": body["json"]})
    for raw in LEARN_ANSWERS:
        mind = OllamaMind.__new__(OllamaMind)
        mind.ollama, mind.learn_with_persona = Fake(raw), False
        mind.clock = lambda: datetime(2026, 11, 10, 12)
        mind.body = lambda messages, num_predict=None, json_format=False: {}
        parses.append({"raw": raw, "said": "He said.", "facts": mind.facts("He said.", "She said.", _threading.Event())})
    from amika_brain.ollama import LEARN_EMPTY, learn_empty
    empty = {"phrases": list(LEARN_EMPTY), "cases": [{"fact": f, "empty": learn_empty(f)} for f in LEARN_EMPTY_FACTS]}
    from amika_brain.about_him import about_him
    his = [{"fact": fact, "said": said, "his": about_him(fact, said)} for fact, said in ABOUT_HIM_CASES]
    path = out / "learn.json"
    path.write_text(json.dumps({"learn_tokens": LEARN_TOKENS, "prompts": prompts, "parses": parses, "learn_empty": empty,
                                "about_him": his},
                               ensure_ascii=False, indent=1) + "\n",
                    encoding="utf-8")
    return path


KNOWS_SETS = ("dev", "heldout", "blind", "blind2", "blind3", "dev2", "dev3", "dev4", "blind5", "blind6", "blind7", "blind8")
KNOWS_ASKED = [  # made up: a question about themself, or one that only looks like it
    "What do you know about me?", "What have you learned about me so far?", "what do i like", "What don\u2019t I like?",
    "Who are my people?", "What are my plans?", "What are my hobbies?", "What do I like on my pizza?", "Do you know what time it is?",
    "Does anyone know about me?", "Tell me everything you remember about me.", "What am I trying to learn?", "What pets do I have?",
    "What do people know about me?", "Where do I live?", "What do I do for work?", "Do you remember me saying that?",
    "What do you know about my brother?", "tell me about my best friend", "what have i told you about my job", "Tell me about my brother and his job.",
    "What do you know about me? And what's the time?", "I had a long day at work. What do you know about me?"]


def record_knows(out: Path) -> Path:
    """What she keeps of a line and what she knows from it (memory.py `untold`, `told_in`, `they_line`; knows.py), for
    every turn of the made-up "knowledge, not sentences" conversations."""
    from datetime import datetime, timezone

    for folder in (ROOT / "amika-brain", ROOT / "testkit" / "evals"):
        sys.path.insert(0, str(folder))
    from amika_brain import knows, memory
    from amika_evals.character import memory_knows

    def day_of(at: float) -> date:
        return datetime.fromtimestamp(at, timezone.utc).date()

    start = datetime(2026, 11, 10, 12, tzinfo=timezone.utc).timestamp()
    lines: dict[str, None] = dict.fromkeys(KNOWS_ASKED)
    talks = []
    for name in KNOWS_SETS:
        for case in memory_knows.load(name):
            turns = [" ".join(text for _tag, text in turn) for turn in case["turns"]]
            lines.update(dict.fromkeys(turns))
            lines.update(dict.fromkeys(text for turn in case["turns"] for _tag, text in turn))
            facts, at = [], start
            for i, turn in enumerate(turns):
                at += 60
                facts += [memory.Fact(f"life:{i}:{n}", "said", text, at, None, None) for n, text in enumerate(memory.told_in(turn))]
                facts += [memory.Fact(key, "person", text, at, None, text.split(" is ")[0])
                          for key, kind, text in memory.facts_from(turn) if kind == "person"]
            known = knows.knowledge(facts, day_of)
            asked = []
            for kinds in (knows.KINDS, ("like",), ("person",), ("goal", "plan")):
                got, tell, keys = knows.profile(known, kinds, day_of(at), 90)
                asked.append({"kinds": list(kinds), "lines": got, "tell": tell, "keys": keys, "say": list(knows.spoken(known, kinds, day_of(at)))})
            talks.append({"id": f"{name}/{case['id']}", "facts": [[f.key, f.kind, f.text, f.at, f.person] for f in facts],
                          "today": day_of(at).isoformat(),
                          "known": [[k.kind, k.text, k.person, k.key, k.event_on, k.source, k.told] for k in known], "profile": asked})
    def sorter(line: str) -> list:
        kind, sure = knows.sorted_kind(line)
        return [kind, round(sure, 6), knows._by_words(line)]

    rows = [{"line": line, "untold": memory.untold(line), "told_in": memory.told_in(line), "told_after": memory.told_in(line, True), "moment": bool(memory._of_the_moment(line)),
             "they": memory.they_line(line), "as_you": knows.as_you(line), "as_they": knows.as_they(line), "shape": knows._shape(knows.as_you(line)),
             "sorted": sorter(line), "asked": list(knows.asked_of_me(line) or []) or None,
             "someone": knows.asked_of_someone(line), "just_asks": knows.just_asks(line)}
            for one in lines for line in dict.fromkeys((one, one.replace("'", "\u2019"), one.replace("'", "").lower()))]
    path = out / "knows.json"
    path.write_text(json.dumps({"lines": rows, "talks": talks}, ensure_ascii=False, indent=0) + "\n", encoding="utf-8")
    return path


def differences(fresh: Path, kept: Path) -> list[str]:
    """Where the vector files in `fresh` differ from those in `kept`: a line per file, naming the first scenario and op
    that differ. Empty when every file is the same byte for byte."""
    out = []
    for path in sorted(fresh.glob("*.json")):
        old = kept / path.name
        if not old.exists():
            out.append(f"{path.name}: not in {kept}")
            continue
        if path.read_bytes() == old.read_bytes():
            continue
        new_data, old_data = (json.loads(p.read_text(encoding="utf-8")) for p in (path, old))
        where = "not in its scenarios"
        if "scenarios" in new_data and "scenarios" in old_data:
            a, b = new_data["scenarios"], old_data["scenarios"]
            if len(a) != len(b):
                where = f"{len(a)} scenarios recorded, {len(b)} kept"
            for x, y in zip(a, b):
                if x == y:
                    continue
                at = next((i for i, (o, p) in enumerate(zip(x["ops"], y["ops"])) if o != p), min(len(x["ops"]), len(y["ops"])))
                keys = sorted(k for k in set(x["ops"][at]) | set(y["ops"][at]) if x["ops"][at].get(k) != y["ops"][at].get(k)) \
                    if at < min(len(x["ops"]), len(y["ops"])) else ["ops"]
                where = f"first at {x['id']} op {at} ({', '.join(keys)})"
                break
        out.append(f"{path.name}: differs, {where}")
    for path in sorted(kept.glob("*.json")):
        if not (fresh / path.name).exists():
            out.append(f"{path.name}: kept but no longer recorded")
    return out


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", default=str(OUT))
    parser.add_argument("--check", action="store_true",
                        help="record into a temporary folder and exit 1 if it differs from the vectors in --out")
    args = parser.parse_args(argv)
    if args.check:
        with tempfile.TemporaryDirectory(prefix="memory-vectors-") as tmp:
            record(Path(tmp))
            record_learn(Path(tmp))
            record_knows(Path(tmp))
            found = differences(Path(tmp), Path(args.out))
        for line in found:
            print(f"memory vectors: {line}")
        print("memory vectors: " + ("out of date: run python3 tools/memory_vectors.py and commit the vectors" if found
                                    else "the same as a fresh recording"))
        return 1 if found else 0
    for path in [*record(Path(args.out)), record_learn(Path(args.out)), record_knows(Path(args.out))]:
        data = json.loads(path.read_text(encoding="utf-8"))
        if "talks" in data:
            print(f"{path.name}: {len(data['lines'])} lines, {len(data['talks'])} conversations")
            continue
        if "scenarios" not in data:
            print(f"{path.relative_to(ROOT) if path.is_relative_to(ROOT) else path}: {len(data['prompts'])} prompts, {len(data['parses'])} answers parsed")
            continue
        ops = sum(len(s["ops"]) for s in data["scenarios"])
        print(f"{path.relative_to(ROOT) if path.is_relative_to(ROOT) else path}: {len(data['scenarios'])} scenarios, {ops} ops, "
              f"{path.stat().st_size // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
