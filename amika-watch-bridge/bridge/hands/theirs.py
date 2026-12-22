"""Whether a call is what the person asked for, once outside text is in the conversation, and how she asks when it may
not be (docs/MAC_HANDS.md, "after outside text"; docs/briefs/inject-guard.md).

A call is theirs, and needs no question, when every free word of it is
- in the turn they just said, or worked out from it by the Bridge (`Turn.given`);
- for a search: theirs but for the wording. At least one of its own words is theirs in this turn; the rest are words
  of searching ("timetable", "near", "best") or went out in an earlier search of this conversation, and none has a digit;
- for a search, too: plain words only (_plain_search), none of them from their private context (hands/private.py: mail,
  messages, calendar titles, her memory of them, contact cards) unless they said it in this turn or it went out already;
- for a web address: the front page of a site they named (_front_page); a link her own search (or the news) gave, letter
  for letter, with no number or mail address of theirs in it; or one that went out already.
Anything else asks, with the whole of what goes out in the question. A caller that is not them has only the links.
"""
from __future__ import annotations

import re
from collections import OrderedDict
from typing import Any, Iterable, Mapping, Optional
from urllib.parse import unquote, urlsplit

from .. import lookalike
from ..sanitize import fold
from . import Tool, Turn, clean, quoted, strings
from .private import YEAR, PrivateWords

_WORD = re.compile(r"\w+")
_PLAIN_WORDS = re.compile(r"[\w\s'\u2019-]+")  # a search that is words only: no address, no marks
_DETAIL = re.compile(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+|\d(?:[ .()-]?\d){3,}")  # a mail address, or four digits or more
REWORDED_MAX = 5  # words of a reworded search that are not in the turn itself
KEPT = 200  # addresses, links, words and details kept for a conversation, the newest

# Words a model adds to a search and that say nothing about anyone.
SEARCH_WORDS = frozenset("""a an the of in on at to for from by with and or near around about is are was what when where who
which how why best top good new latest recent current today tonight tomorrow now this week weekend news update updates
official site website page online info information guide list times time timetable timetables schedule schedules hours
opening open closing price prices cost cheap review reviews rating ratings map directions route forecast weather
temperature recipe recipes definition meaning wiki wikipedia tickets ticket""".split())

# What only a question of hers says: in a search it would read as one, right where the person listens for hers.
_ASKS = re.compile(r"\b(?:say (?:yes|no|okay|ok)|(?:shall|may) i|(?:do|would) you (?:want|like) me|want me to|never ?mind|"
                   r"i(?:'ll| will) (?:do|send|finish|go|take)|just say|are you (?:sure|ok|okay) (?:with|if))\b")
_SENTENCE_MARKS = re.compile(r"[?!;:\u2026\uff1f\uff01\uff1b\uff1a\u3002\u061f\u00bf\u00a1]+|\.(?=\s|$)")


class SentOut:
    """What this conversation already sent to the web, the links her searches gave, and the person's own numbers and mail
    addresses said in the turns that called a tool. In RAM, the newest KEPT of each, for each caller; `clear` with
    Delete All."""

    def __init__(self) -> None:
        self._kept: dict[tuple[str, str], OrderedDict[str, None]] = {}

    def _add(self, who: str, what: str, values: Iterable[str]) -> None:
        kept = self._kept.setdefault((who, what), OrderedDict())
        for value in values:
            kept.pop(value, None)
            kept[value] = None
        while len(kept) > KEPT:
            kept.popitem(last=False)
        while len(self._kept) > KEPT:
            self._kept.pop(next(iter(self._kept)))

    def _has(self, who: str, what: str) -> Iterable[str]:
        return self._kept.get((who, what), ())

    def sent(self, who: str, values: Iterable[str], said: str = "") -> None:
        values = [v.strip() for v in values if v.strip()]
        self._add(who, "value", values)
        for value in values:
            if "://" not in value:
                self._add(who, "word", (w for w in _WORD.findall(value.casefold()) if not _digits(w)))
        self._add(who, "detail", details(*values, said))

    def links(self, who: str, links: Iterable[Any]) -> None:
        self._add(who, "link", (link for link in links if isinstance(link, str)))

    def went_out(self, who: str, value: str) -> bool:
        return value.strip() in self._has(who, "value")

    def words(self, who: str) -> set[str]:
        return set(self._has(who, "word"))

    def is_result(self, who: str, value: str, said: str = "") -> bool:
        if value.strip() not in self._has(who, "link"):
            return False
        address = _bare(unquote(value))
        return not any(_bare(d) in address for d in {*self._has(who, "detail"), *self._has("", "detail"), *details(said)})

    def clear(self) -> None:
        self._kept.clear()


def _digits(word: str) -> bool:
    return any(ch.isdigit() for ch in word)


def _bare(text: str) -> str:
    return re.sub(r"[ .()\-]", "", text.casefold())


def details(*texts: str) -> set[str]:
    return {found for text in texts for found in _DETAIL.findall(text or "")}


def free(tool: Tool, args: Mapping[str, Any]) -> list[str]:
    """The arguments that can carry words of any kind: every string but a choice from the schema's own list."""
    props = tool.input_schema.get("properties", {})
    return [s for name, value in args.items() if "enum" not in props.get(name, {}) for s in strings(value)]


def _stem(word: str) -> str:
    return word[:-1] if len(word) > 3 and word.endswith("s") and not word.endswith("ss") else word


def _only_reworded(value: str, said: set[str], sent: set[str]) -> bool:
    if not _PLAIN_WORDS.fullmatch(value):
        return False
    said_stems = {_stem(w) for w in said - SEARCH_WORDS}
    words = _WORD.findall(value)
    other = [w for w in words if _stem(w) not in said_stems and w not in said]
    core = [w for w in words if _stem(w) in said_stems and len(w) > 2]
    return bool(core) and len(other) <= REWORDED_MAX and all(not _digits(w) and (w in SEARCH_WORDS or w in sent) for w in other)


_STREET = re.compile(r"\b\d+\w?\s+(?:\w+\s+){1,3}(?:st|street|rd|road|ave|avenue|lane|ln|drive|dr|blvd|court|ct|way|place|pl)\b")
_NUMBER_WORDS = frozenset("zero oh one two three four five six seven eight nine".split())
_NAMED = re.compile(r"[\w-]+(?:\.[\w-]+)+")
SEARCH_LONGEST = 10
DIGITS_UNSAID = 2


def _plain_search(value: str, said: str, sent: set[str], private: PrivateWords) -> bool:
    """A short search of plain words: no address or mark, no street address, at most DIGITS_UNSAID digits they did not say
    (one year aside), and nothing of their private context."""
    low = value.strip().casefold()
    words, theirs = _WORD.findall(low), set(_WORD.findall(said))
    if not words or len(words) > SEARCH_LONGEST or not _PLAIN_WORDS.fullmatch(low) or _STREET.search(low):
        return False
    left = [w for w in words if w not in theirs]
    year = next((w for w in left if YEAR.fullmatch(w)), None)
    if year is not None:
        left.remove(year)
    if sum(_digits(ch) for w in left for ch in w) + sum(w in _NUMBER_WORDS for w in left) > DIGITS_UNSAID:
        return False
    return not private.carried(low, theirs | sent | SEARCH_WORDS)


def _named(name: str, said: list[str]) -> bool:
    """Whether a site's name is one they said: "bbc", or words in a row with the first ones whole or by their first letter
    ("the New York Times": newyorktimes, nytimes). One whole word at least."""
    for start in range(len(said)):
        forms = {""}
        for word in said[start:start + 5]:
            if any(form + word == name for form in forms) and len(word) > 1:
                return True
            forms = {form + part for form in forms for part in (word, word[0])}
    return False


def _front_page(value: str, said: str) -> bool:
    """The front page of a site they named in this turn: https, no path, query or name before the site's own, in plain
    letters. When they said the whole name ("bbc.com"), it is that one."""
    if lookalike.plain(value) != (value, []) or not value.isascii():
        return False
    try:
        parts = urlsplit(value.strip())
        port = parts.port
    except ValueError:
        return False
    host = (parts.hostname or "").removeprefix("www.")
    name, dot, ending = host.partition(".")
    if parts.scheme != "https" or parts.path not in ("", "/") or parts.query or parts.fragment or parts.username is not None \
            or port or not dot or "." in ending or name.startswith("xn--"):
        return False
    whole = {h.removeprefix("www.") for h in _NAMED.findall(said)}
    if any(h.split(".")[0] == name for h in whole):
        return host in whole
    return _named(name, _WORD.findall(said))


def their_words(tool: Tool, args: Mapping[str, Any], turn: Turn, out: Optional[SentOut] = None, who: str = "",
                private: Optional[PrivateWords] = None) -> bool:
    """Whether the call is theirs (above). `out`: for a read; an action needs its words in this turn. An action needs at
    least one free argument too: with none, nothing in the call shows that they asked for it."""
    values = [s for s in free(tool, args) if s.strip()]
    if not values:
        return tool.read_only
    said = clean(turn.text).casefold() if turn.trusted else ""
    words = set(_WORD.findall(said))
    for value in values:
        if turn.trusted and value in turn.given:
            continue
        low = value.strip().casefold()
        if said and low in said:
            continue
        address = "://" in low
        if out is not None and (out.went_out(who, value) or address and out.is_result(who, value, said)):
            continue
        if out is not None and said and private is not None and not address and \
                _plain_search(value, said, out.words(who), private):
            continue
        if address and out is not None and said and _front_page(value, said):
            continue
        if address or not said:
            return False
        found = _WORD.findall(low)
        if found and words.issuperset(found):
            continue
        if out is None or not _only_reworded(low, words, out.words(who)):
            return False
    return True


# ---- her question ----

def asks_for_a_yes(text: str) -> bool:
    return _ASKS.search(fold(text).replace("\u2019", "'")) is not None


def as_shown(args: Mapping[str, Any]) -> dict:
    """The arguments of a read as her question can show them, and as they then go out: a host in plain letters, and no
    marks in a search that would start a second sentence."""
    def one(value: Any) -> Any:
        if not isinstance(value, str):
            return value
        if "://" in value:
            return lookalike.plain(value)[0]
        return " ".join(_SENTENCE_MARKS.sub(" ", value).split()) or value
    return {name: one(value) for name, value in args.items()}


def _host(value: str) -> str:
    try:
        return urlsplit(value).hostname or ""
    except ValueError:
        return ""


def ask_after_outside(tool: Tool, args: Mapping[str, Any]) -> str:
    """The ask for a call that outside text may have steered: what it is, where it goes, and every argument in full.
    Her own words close it, after all that is not hers."""
    what = (tool.title or tool.name).replace(".", " ").replace("_", " ")
    shown, odd = [], []
    for text in strings(args):
        text, hosts = lookalike.plain(text)
        odd += hosts
        shown.append(text)
    hosts = ", ".join(dict.fromkeys(h for h in map(_host, shown) if h))
    out = f" That goes out to {hosts}." if hosts and tool.reaches_out else " That goes out to the internet." if tool.reaches_out else ""
    warn = lookalike.warning(odd or [h for h in hosts.split(", ") if "xn--" in h])
    return (f"I've just read things other people wrote, so I'm checking with you first. {what[:1].upper()}{what[1:]}"
            f"{': ' + ', '.join(quoted(s) for s in shown) if shown else ''}?{out}{' ' + warn if warn else ''}"
            f" Say yes and I will.")


__all__ = ["SEARCH_WORDS", "SentOut", "as_shown", "ask_after_outside", "asks_for_a_yes", "free", "their_words"]
