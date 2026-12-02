"""Her memory, kept across restarts: a rolling transcript and facts about him, in one SQLite file.

The file lives in the user's Application Support folder (config.data_dir), never in the repository (`MemoryStore`
refuses a path inside this checkout). Nothing leaves the Mac. The Bridge's Delete All (POST /api/build_f/wipe on the
brain or the gateway) calls `wipe()`, which removes the file and its journal and starts an empty one: no backup is
kept (OpenAmika keeps one; here Delete All means deleted).

- turns: what he said and what she said, one row per turn she finished saying (the brain archives a turn only when
  it was protected, complete and `speech_done`, as OpenAmika does). The newest `keep_turns` are kept.
- facts: short sentences about him. Rules pick up the plain cases from his own words ("My name is Sam", "my dog is
  called Max", "remember that ..."); the mind can add more in idle moments (brain.py). A fact with a key replaces
  the older fact with that key (a new name replaces the old one).

Recall (`recall`) picks what goes into her context for one message: the core facts, the facts and older turns that
share words with what he just said, and the newest facts.
"""
from __future__ import annotations

import hashlib
import re
import sqlite3
import threading
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Optional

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
    kind TEXT NOT NULL,                     -- core | said | learned
    text TEXT NOT NULL,
    at REAL NOT NULL
);
"""
MAX_FACT_CHARS = 240
CORE_KEYS = ("name", "home", "birthday", "work")
_STOP = frozenset("""a an and are as at be but by do does for from had has have he her his i i'm im in is it its me my of on or
our she so that the their them then there they this to was we were what when where which who why will with you your about
just like really very not no yes ok okay oh hey hi hello amika can could would should did tell know remember""".split())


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


@dataclass(frozen=True)
class Recall:
    facts: tuple[str, ...]
    moments: tuple[str, ...]  # older exchanges that share words with the message

    def block(self) -> str:
        """The lines that go into her context; empty when she remembers nothing that fits."""
        lines = []
        if self.facts:
            lines.append("What you remember about him:")
            lines += [f"- {fact}" for fact in self.facts]
        if self.moments:
            lines.append("Earlier conversations this reminds you of:")
            lines += [f"- {moment}" for moment in self.moments]
        return "\n".join(lines)


def words(text: str) -> set[str]:
    return {w for w in re.findall(r"[a-z0-9']+", text.lower()) if w not in _STOP and len(w) > 1}


def one_line(text: str, limit: int = MAX_FACT_CHARS) -> str:
    """Stored text is one line of plain text: no control characters, no line breaks (a fact is put back into her
    prompt, so it must not be able to start a new section there)."""
    text = " ".join("".join(ch if ch.isprintable() else " " for ch in str(text)).split())
    return text[:limit].rstrip()


def _key_for(text: str, prefix: str) -> str:
    return f"{prefix}:{hashlib.sha256(' '.join(sorted(words(text))).encode()).hexdigest()[:16]}"


_NAME = re.compile(r"\b(?:my name is|my name's|call me|i am called|i'm called)\s+([A-Z][\w'\-]{1,30})", re.I)
_FAVORITE = re.compile(r"\bmy (?:favou?rite|fave)\s+([\w ]{2,30}?)\s+is\s+([^.!?]{1,60})", re.I)
_WORD = r"(?!(?:my|is|and|name)\b)[A-Za-z][\w\-]*"
_NAMED = re.compile(rf"\bmy\s+({_WORD}(?:\s{_WORD}){{0,2}})(?:'s name is| is called| is named)\s+([A-Z][\w'\-]{{0,30}}(?:\s(?!(?:and|but|who|she|he|is|was|because|so)\b)[\w'\-]{{1,30}})?)", re.I)
_HOME = re.compile(r"\bi (?:live in|am from|'m from|come from)\s+([^.!?,]{2,40})", re.I)
_BIRTHDAY = re.compile(r"\bmy birthday is\s+(?:on\s+)?([^.!?,]{3,30})", re.I)
_WORK = re.compile(r"\bi (?:work as|work at|work for|work in)\s+([^.!?]{2,60})", re.I)
_REMEMBER = re.compile(r"\b(?:please\s+)?remember(?:\s+that)?\s+([^.!?]{4,160})", re.I)
_LIKES = re.compile(r"\bi (?:really |also |do not |don't |dont )?(?:like|love|enjoy|hate|prefer)\s+[^.!?]{2,120}", re.I)
_NOT_NAMES = frozenset("called named a an the not so very really just here there fine good okay ok sorry tired happy sad going".split())


def facts_from(user_text: str) -> list[tuple[str, str, str]]:
    """(key, kind, text) for what he plainly said about himself. Rules only, English only, and deliberately few: a
    wrong fact is repeated back to him for a long time. Questions are skipped ("What's my name?")."""
    out: list[tuple[str, str, str]] = []
    for sentence in re.findall(r"[^.!?]+[.!?]?", one_line(user_text, 600)):
        s = sentence.strip()
        if not s or s.endswith("?"):
            continue
        if (m := _NAME.search(s)) and m.group(1).lower() not in _NOT_NAMES:
            out.append(("name", "core", f"His name is {m.group(1)[:1].upper() + m.group(1)[1:]}."))
        if m := _FAVORITE.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"favorite:{thing}", "said", f"His favorite {thing} is {m.group(2).strip()}."))
        elif m := _NAMED.search(s):
            thing = m.group(1).strip().lower()
            out.append((f"named:{thing}", "said", f"His {thing} is called {m.group(2).strip()}."))
        if m := _HOME.search(s):
            out.append(("home", "core", f"He said he lives in or comes from {m.group(1).strip()}."))
        if m := _BIRTHDAY.search(s):
            out.append(("birthday", "core", f"His birthday is {m.group(1).strip()}."))
        if m := _WORK.search(s):
            out.append(("work", "core", f"About his work, he said: \"I {m.group(0).strip()[2:]}\""))
        if m := _REMEMBER.search(s):
            said = m.group(1).strip()
            out.append((_key_for(said, "asked"), "said", f"He asked you to remember: \"{said}\""))
        elif m := _LIKES.search(s):
            said = m.group(0).strip()
            out.append((_key_for(said, "likes"), "said", f"He said: \"{said[:1].upper() + said[1:]}\""))
    return [(key, kind, one_line(text)) for key, kind, text in out]


class MemoryStore:
    def __init__(self, path: Path | str, keep_turns: int = 5000, max_facts: int = 400, repo_root: Optional[Path] = None):
        self.path = Path(path).expanduser()
        self.keep_turns, self.max_facts = keep_turns, max_facts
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
        try:
            self.path.chmod(0o600)
        except OSError:
            pass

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
                            (turn_id[:80], time.time() if at is None else at, kind, user_text[:4000], reply_text[:4000],
                             reply_raw[:4000]))
            self.db.execute("DELETE FROM turns WHERE id <= (SELECT MAX(id) FROM turns) - ?", (self.keep_turns,))

    def recent_turns(self, count: int) -> list[StoredTurn]:
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT turn_id, at, kind, user_text, reply_text, reply_raw FROM turns ORDER BY id DESC LIMIT ?",
                                   (max(0, count),)).fetchall()
        return [StoredTurn(*row) for row in reversed(rows)]

    # --------------------------------------------------------------------------------------------- facts
    def learn(self, key: str, kind: str, text: str, at: Optional[float] = None) -> bool:
        """Keep a fact; one with the same key replaces the older one. False when there was nothing to keep."""
        text = one_line(text)
        if not text or not key:
            return False
        with self.lock:
            assert self.db is not None
            self.db.execute("INSERT INTO facts (key, kind, text, at) VALUES (?, ?, ?, ?) "
                            "ON CONFLICT(key) DO UPDATE SET kind = excluded.kind, text = excluded.text, at = excluded.at",
                            (key[:120], kind, text, time.time() if at is None else at))
            # Over the cap: the oldest facts the mind inferred go first, then the oldest things he said. Core facts stay.
            extra = self.db.execute("SELECT COUNT(*) FROM facts").fetchone()[0] - self.max_facts
            if extra > 0:
                self.db.execute("DELETE FROM facts WHERE id IN (SELECT id FROM facts WHERE kind != 'core' "
                                "ORDER BY (kind = 'learned') DESC, at ASC LIMIT ?)", (extra,))
        return True

    def learn_from(self, user_text: str) -> int:
        return sum(self.learn(key, kind, text) for key, kind, text in facts_from(user_text))

    def learn_inferred(self, sentences: Iterable[object]) -> int:
        """Facts the mind drew from an exchange: short sentences, kept as `learned` (the first to go when full)."""
        count = 0
        for sentence in sentences:
            text = one_line(sentence if isinstance(sentence, str) else "")
            if 8 <= len(text) and len(words(text)) >= 2:
                count += self.learn(_key_for(text, "learned"), "learned", text)
        return count

    def facts(self) -> list[Fact]:
        with self.lock:
            assert self.db is not None
            rows = self.db.execute("SELECT key, kind, text, at FROM facts ORDER BY at ASC, id ASC").fetchall()
        return [Fact(*row) for row in rows]

    # --------------------------------------------------------------------------------------------- recall
    def recall(self, message: str, skip_recent: int = 12, max_facts: int = 10, max_moments: int = 3) -> Recall:
        """What she should have in mind for `message`. `skip_recent`: the newest turns are already in her history."""
        asked = words(message)
        facts = self.facts()
        core = [f for f in facts if f.kind == "core" or f.key in CORE_KEYS]
        rest = [f for f in facts if f not in core]
        scored = sorted(rest, key=lambda f: (len(asked & words(f.text)), f.at), reverse=True)
        picked = core + scored[:max(0, max_facts - len(core))]
        moments: list[str] = []
        if asked:
            with self.lock:
                assert self.db is not None
                rows = self.db.execute("SELECT user_text, reply_text FROM turns WHERE kind = 'talk' AND id <= "
                                       "(SELECT MAX(id) FROM turns) - ? ORDER BY id DESC LIMIT 2000", (skip_recent,)).fetchall()
            ranked = sorted(((len(asked & words(user + " " + reply)), index, user, reply)
                             for index, (user, reply) in enumerate(rows)), key=lambda r: (-r[0], r[1]))
            moments = [f"He said \"{one_line(user, 160)}\" and you said \"{one_line(reply, 160)}\""
                       for score, _index, user, reply in ranked[:max_moments] if score >= 2]
        return Recall(tuple(f.text for f in sorted(picked, key=lambda f: f.at)), tuple(moments))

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
