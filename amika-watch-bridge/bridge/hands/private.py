"""The words of the person's private context, so that a search can't carry one out unasked (docs/MAC_HANDS.md, "after
outside text"; docs/briefs/inject-guard.md).

- `hear`: what the Mac's own reads told her (mail, messages, notes, file names, their browsing), what an ask of hers named
  (a contact), and every UNTRUSTED text in a prompt (calendar titles, the mail digest). In RAM, never kept or logged.
- `stored`: what her memory holds about them, their name and city, and their contact cards, read when a search is weighed (stored_words).
When these can't be known (no memory file, another brain, the turns before a restart), `known` is False and nothing is
let through on their account: the search asks, as every other one did.
"""
from __future__ import annotations

import json
import os
import re
import sqlite3
from collections import OrderedDict
from pathlib import Path
from typing import Callable, Iterable, Optional

from ..sanitize import fold
from .mark import CONTEXT_TURNS

_WORD = re.compile(r"\w+")
_QUOTED = re.compile(r'UNTRUSTED "([^"]*)"')
KEPT = 20000
YEAR = re.compile(r"20[2-3]\d")  # in the date of every mail: says nothing about anyone
INSIDE = 6  # a private word this long is found inside another one too ("malloryelm")
MEMORY_FILE = "memory.sqlite3"  # amika-brain config.memory_path; tests/test_inject_guard_round3.py holds the two together
MEMORY_TEXTS = ("SELECT text FROM facts", "SELECT text FROM fact_history", "SELECT text FROM threads")

# Words that say nothing about anyone, whoever wrote them.
COMMON = frozenset("""a about above after again against all almost also always am an and any anyone anything are around as ask at
away back bad be because been before being below best better between big both but buy by call came can cannot cheap come could
day days did do does doing done down during each early easy eat else end enough even evening ever every everyone everything
fact far few find first food for free friday friend from full fun get getting give go going gone good got great had happen
hard has have having he help her here hers high him his home hot hour hours how i idea ideas if in into is it its just keep
kind know large last late later least left less let like little live lives long look looking lot low made main make many
maybe me mean meet meeting might minute minutes monday month months more morning most much must my name near need never new
next nice night no not nothing now of off often old on once one only open or other our out over own part people person
place plan play please put quick quite read really right room said same saturday saw say says see seen send she short should
show side since small so some someone something soon start still stop such sunday sure take tell ten than thank thanks that
the their them then there these they thing things think this those three through thursday time times to today together
tomorrow tonight too top tuesday turn two under until up us use used very visit wait want wants was way we wednesday week
weekend weeks well went were what when where which while who why will with without work works would year years yes yesterday
yet you your
breakfast lunch dinner snack meal drink call phone number mail email message address book booking order table office house
car city country street shop store school""".split())


def stem(word: str) -> str:
    return word[:-1] if len(word) > 3 and word.endswith("s") and not word.endswith("ss") else word


def words_of(text: str) -> set[str]:
    """The words of `text` that can say something about someone, folded."""
    return {stem(w) for w in _WORD.findall(fold(text)) if len(w) > 2 and w not in COMMON and not YEAR.fullmatch(w)}


class PrivateWords:
    """`stored()`: the texts kept about the person, or None when they can't be read."""

    def __init__(self, stored: Callable[[], Optional[Iterable[str]]], missed: bool = False):
        self._stored = stored
        self._heard: OrderedDict[str, None] = OrderedDict()
        self._missed = CONTEXT_TURNS + 1 if missed else 0  # turns until what was heard before a restart is out of her context

    def hear(self, *texts: str) -> None:
        for text in texts:
            for word in words_of(text or ""):
                self._heard.pop(word, None)
                self._heard[word] = None
        while len(self._heard) > KEPT:
            self._heard.popitem(last=False)

    def hear_prompt(self, *parts: object) -> None:
        for part in parts:
            if isinstance(part, str):
                self.hear(*_QUOTED.findall(part))

    def turn_ended(self) -> None:
        self._missed = max(0, self._missed - 1)

    def clear(self) -> None:
        self._heard.clear()
        self._missed = 0

    def carried(self, value: str, allowed: Iterable[str]) -> bool:
        """Whether a search may carry something of theirs: a private word that is not `allowed` (said in this turn, or
        sent out already), or one hidden in it. True too when their words can't be known."""
        stored = None if self._missed else self._stored()
        if stored is None:
            return True
        folded = _WORD.findall(fold(value))
        may = {stem(w) for w in allowed}
        if sum(len(w) == 1 and w not in may and w not in ("a", "i") for w in folded) > 2:  # spelled out
            return True
        private = set(self._heard).union(*(words_of(text) for text in stored))
        left = {stem(w) for w in folded} - may
        long = [w for w in private if len(w) >= INSIDE and w not in may]
        return any(w in private and w not in COMMON or any(p in w or p[::-1] in w for p in long) for w in left)


def _name_and_city(folder: Path) -> list[str]:
    """Their name and city, which stand in her prompt (amika-brain config.py: config.json, or the environment)."""
    path = folder / "config.json"
    loaded = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else {}
    kept = loaded if isinstance(loaded, dict) else {}
    return [str(kept.get(key, "")) for key in ("user_name", "city")] + \
        [os.environ.get(f"AMIKA_BRAIN_{key}", "") for key in ("USER_NAME", "CITY")]


def stored_words(home: Callable[[], Optional[Path]], contacts: Callable[[], Iterable[str]]) -> Callable[[], Optional[list[str]]]:
    """Her memory's texts about them (amika-brain's file, read-only), their name and city, and the names on their contact cards. None when
    `home` is None (another brain) or the file can't be read."""
    def read() -> Optional[list[str]]:
        folder = home()
        path = None if folder is None else folder / MEMORY_FILE
        if path is None or not path.is_file():
            return None
        try:
            known = _name_and_city(folder)
            con = sqlite3.connect(f"{path.resolve().as_uri()}?mode=ro", uri=True, timeout=2)
            try:
                texts = [row[0] for query in MEMORY_TEXTS for row in con.execute(query)]
            finally:
                con.close()
        except (sqlite3.Error, OSError, ValueError):
            return None
        return [t for t in texts if isinstance(t, str)] + known + list(contacts())
    return read


__all__ = ["COMMON", "MEMORY_FILE", "PrivateWords", "stored_words", "words_of"]
