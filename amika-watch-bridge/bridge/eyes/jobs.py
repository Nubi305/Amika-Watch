"""Web-act's scripted jobs (docs/briefs/web-act.md, the lead's ruling of 2026-12-23): her model does not plan a web
job. A job is one of a few scripts; the ask reader (bridge/eyes/asks.py) picks it and fills its slots from the
person's own words. The scripts:

1. `hours` / `phone`: a place's opening hours or phone number, read from its site.
2. `parcel`: a parcel or order by its number.
3. `watch` / `recheck`: a page's price, or the page itself, kept and looked at again when the person asks.
4. `search`: a site's own search, and the top result read out with where it came from.
5. `contact` / `booking`: a simple form filled with what the person said, up to its submit card.

Every step is a call on the tool host with the person's turn, so every floor holds for a script as for a single
call (bridge/hands, bridge/eyes/act.py): the sites they turned on, their yes for the site and for every press with
its card, only their words typed, never a secret, eight steps.

What a script may do is fixed here, in code: which links it follows and which buttons it presses come from closed
lists of names (`LINKS`, `BUTTONS`), matched against what the page lists; which fields it fills come from the slots.
What a page says is only ever a value to read out: it is picked by a closed pattern (`web_find`), quoted, and never
chooses a step. A page that does not fit the script ends in `COULD_NOT` with what she saw: never a guess, and
never a press that the script did not name.

Deed rule: "done" is said only for what the page showed after the last step (the value read, or a form's own
confirmation); a press with nothing seen after it is "unsure".
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field, replace
from datetime import datetime, timedelta, timezone
from typing import Any, Callable, Generator, Optional

from .. import agent_gate, hands
from . import act as web
from . import asks
from .act import fold
from .job import STOPPED, UNSURE

COULD_NOT = "I could not do that on this page."
YOURS = "This form asks for something that is yours to fill, so I've left it alone."
NO_WATCH = "I'm not watching anything yet."
LEFT = "Okay, I've left it."
LEAVE_IT = ("never mind", "nevermind", "cancel", "cancel that", "forget it", "leave it", "stop", "skip it")
WATCH_MAX = 5

# The only links a script follows and the only buttons it presses, by name, in the order tried.
LINKS = {
    "hours": ("opening hours", "opening times", "hours", "our hours", "store hours", "shop hours", "when we're open",
              "visit us", "visit", "find us", "store info", "contact us", "contact", "about us", "about"),
    "phone": ("contact us", "contact", "call us", "get in touch", "find us", "help", "support", "customer service",
              "about us", "about"),
    "parcel": ("track a parcel", "track your parcel", "track parcel", "track my parcel", "track a package",
               "track my order", "track your order", "track order", "track an order", "tracking", "track",
               "order status", "where is my order", "my orders", "orders"),
    "arrival": ("delivery details", "tracking details", "more details", "view details", "details", "delivery"),
    "shop": ("shop", "products", "all products", "store", "catalogue", "catalog", "prices", "price list", "menu"),
    "search": ("search", "search the site", "search this site"),
    "contact": ("contact us", "contact", "get in touch", "message us", "send us a message", "write to us", "email us",
                "support", "help"),
    "booking": ("book a table", "book an appointment", "book online", "book now", "book", "reservations",
                "reserve a table", "reserve", "make a booking", "make a reservation", "bookings", "booking",
                "appointments"),
}
BUTTONS = {
    "parcel": ("track", "track parcel", "track order", "track it", "find order", "find parcel", "find", "search",
               "check", "check status", "look up", "go", "submit", "view", "show"),
    "search": ("search", "go", "find", "submit", "look up"),
    "contact": ("send", "send message", "send enquiry", "send inquiry", "submit", "contact us", "send it"),
    "booking": ("book", "book now", "book table", "book a table", "book appointment", "reserve", "reserve table",
                "request booking", "request", "confirm booking", "confirm", "submit", "find a table",
                "check availability"),
}
# A form's fields, by the words in their labels.
FIELD_WORDS = {
    "search": ("search", "find", "look for", "keywords", "keyword", "query", "what are you looking for"),
    "number": ("tracking number", "tracking", "track", "parcel number", "consignment", "order number", "reference",
               "order", "parcel", "number"),
    "message": ("message", "your message", "comment", "comments", "enquiry", "inquiry", "question",
                "how can we help", "details", "notes", "note", "request"),
    "name": ("your name", "full name", "name"),
    "first": ("first name", "given name", "forename"),
    "last": ("last name", "surname", "family name"),
    "email": ("email", "e-mail", "email address"),
    "phone": ("phone", "telephone", "mobile", "phone number", "contact number"),
    "topic": ("topic", "subject", "about", "reason", "department", "regarding", "enquiry type", "category"),
    "date": ("date", "day", "when"),
    "time": ("time",),
    "people": ("people", "guests", "party size", "party", "covers", "how many", "number of people",
               "number of guests", "diners"),
}
_DAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
_DAY_KEY = {d[:3]: i for i, d in enumerate(_DAYS)}
_NUMBERS = {w: str(i + 1) for i, w in enumerate(asks._NUM_WORDS)}


@dataclass
class Said:
    """What a turn came to. "done": the page showed it. "asks": a held call waits for the person's yes (`hold`,
    `digest`, `card`). "asks_back": a slot is missing and she asked for it. "could_not": the page did not fit the
    script. "unsure": a press ran and nothing after it showed that it worked. "stopped": she could not go on.
    `trail` is tool names and statuses only: nothing of a page is in it."""
    status: str
    text: str
    job: str = ""
    hold: Optional[str] = None
    digest: Optional[str] = None
    card: Optional[dict] = None
    trail: list = field(default_factory=list)


@dataclass
class Watch:
    site: str
    what: str  # "price" or "change"
    thing: str
    path: list[dict]  # the links followed from the site's front page, as targets
    value: str = ""
    digest: str = ""
    lines: list[str] = field(default_factory=list)
    at: Optional[datetime] = None


class _Halt(Exception):
    def __init__(self, said: Said):
        super().__init__(said.status)
        self.said = said


@dataclass
class _Walk:
    """One job's walk through a site: the last look, and whether a press has run."""
    site: str
    url: str = ""
    look: dict = field(default_factory=dict)
    pressed: bool = False
    steps: int = 0  # acts done so far in this request (the layer stops at web.STEP_MAX)


ACTS = ("web_open", "web_click", "web_type", "web_pick", "web_back", "web_submit")
TOO_MANY = (f"That form has more to fill in than I do in one go ({web.STEP_MAX} steps), so I've left it "
            "untouched.")
ASK_BACK_TTL = timedelta(minutes=5)  # how long a question of hers waits for its answer
# Their own secret, named: never typed, whatever number or word follows (act.secret_text knows card numbers by
# their digits; a password or a PIN it can only know by being told).
_SECRET_SAID = re.compile(r"\b(?:pass ?word|passcode|pass ?phrase|pin(?: number| code)?|cvv|cvc|security code|"
                          r"ssn|social security(?: number)?|national insurance(?: number)?|ni number|passport"
                          r"(?: number)?|card number|sort code|account number|one[- ]time code|login|log-in)\b"
                          r"(?:\s+(?:is|was|:|=|number))*\s*[:=]?\s*\S", re.I)


def says_secret(value: str) -> bool:
    return web.secret_text(value) or bool(_SECRET_SAID.search(value))


Script = Generator[tuple[str, dict], hands.Outcome, Said]


@dataclass
class _Run:
    ask: asks.Ask
    gen: Script
    hold: Optional[str] = None
    digest: Optional[str] = None
    trail: list = field(default_factory=list)


# ---- reading a look ----

def _has(name: str, word: str) -> bool:
    return re.search(r"(?<![a-z0-9])" + re.escape(word) + r"(?![a-z0-9])", fold(name)) is not None


def _named(look: dict, roles: tuple[str, ...], words: tuple[str, ...], press: Optional[bool] = None) -> Optional[dict]:
    """The first thing on the page, of these roles, named by one of `words`: an exact name first, in the order of
    `words`; then a name that holds one as whole words. `press`: only presses, or only things that are not."""
    items = [i for i in look.get("items", []) if isinstance(i, dict) and i.get("role") in roles
             and "switched off" not in str(i.get("state", ""))
             and (press is None or bool(i.get("press")) == press)]
    for exact in (True, False):
        for word in words:
            for item in items:
                name = fold(str(item.get("name", ""))).strip(" :*")
                if (name == word) if exact else _has(name, word):
                    return item
    return None


def _target(item: dict) -> dict:
    target = {"role": item["role"], "name": item["name"]}
    if item.get("which"):
        target["which"] = item["which"]
    return target


QUOTE_MAX = 120


def _q(line: str) -> str:
    """A page's line inside her quotes: its own quote marks become ' so it cannot close hers and go on as if she
    were speaking, and a long line is cut."""
    line = re.sub(r'["\u201c\u201d\u201e\u00ab\u00bb]', "'", str(line))
    return line if len(line) <= QUOTE_MAX else line[:QUOTE_MAX].rstrip() + "..."


def _saw(look: dict, site: str) -> str:
    title = _q(str(look.get("title") or ""))
    names = [_q(str(i.get("name"))) for i in look.get("items", []) if isinstance(i, dict)][:3]
    saw = f' I saw "{title}" on {site}' if title else f" I was on {site}"
    return saw + (", with " + ", ".join(f'"{n}"' for n in names) if names else "") + "."


def _could_not(w: _Walk) -> Said:
    return Said("could_not", COULD_NOT + _saw(w.look, w.site))


def _quote(lines: list[str], most: int = 3) -> str:
    return "; ".join(f'"{_q(line)}"' for line in lines[:most])


# ---- steps (sub-generators: each `yield` is one call on the tool host) ----

def _call(w: _Walk, name: str, args: dict) -> Generator[tuple[str, dict], hands.Outcome, hands.Outcome]:
    out = yield (name, args)
    if out.status == "done" and isinstance(out.data, dict):
        w.steps += name in ACTS
        w.look = out.data
        if out.data.get("login_wall"):
            raise _Halt(Said("stopped", web.LOGIN))
        return out
    text = out.text or ""
    if out.status in ("error", "invalid"):
        if text.startswith(f"That's {web.STEP_MAX} steps") or text in (
                web.LOGIN, web.NO_PAGE, web.NOT_ON, web.NOT_PUBLIC, web.BAD_LINK, web.WENT_OFF, web.MARK_STOPPED,
                web.NOT_HERS_TO_TYPE, web.NOT_YOUR_WORDS, web.TYPED, web.BROKE):
            raise _Halt(Said("stopped", text))
        raise _Halt(Said("unsure", UNSURE) if w.pressed else _could_not(w))
    raise _Halt(Said("stopped", text or STOPPED))  # off, refused, care, a no: not hers to retry


def _find(w: _Walk, what: str, near: Optional[dict] = None) -> Generator[Any, hands.Outcome, list[str]]:
    out = yield from _call(w, "web_find", {"what": what, **(near or {})})
    return [str(line) for line in out.data.get("lines", [])]


def _follow(w: _Walk, item: dict) -> Generator[Any, hands.Outcome, hands.Outcome]:
    """Follow a link the script named. One the layer calls a press (a link named like a deed, or with a script on
    it) is asked about with its card, like any press."""
    if item.get("press"):
        out = yield from _call(w, "web_submit", _target(item))
        return out
    return (yield from _call(w, "web_click", _target(item)))


def _press(w: _Walk, item: dict, reads: bool = False) -> Generator[Any, hands.Outcome, hands.Outcome]:
    """`reads`: a look-up (a search, a parcel's number): the press may load a page and send nothing else."""
    out = yield from _call(w, "web_submit", {**_target(item), **({"reads": True} if reads else {})})
    w.pressed = True
    return out


def _hop(w: _Walk, links: tuple[str, ...], fits: Callable[[dict], bool]) -> Generator[Any, hands.Outcome, bool]:
    """Be on a page that `fits`: this one, or one a link from the closed list leads to (one level, up to three
    tried). False when none did."""
    if fits(w.look):
        return True
    tried: list[str] = []
    for _ in range(3):
        home = w.look
        link = next((i for word in links for i in [_named(home, ("link",), (word,))]
                     if i is not None and i["name"] not in tried), None)
        if link is None:
            return False
        tried.append(link["name"])
        yield from _follow(w, link)
        if fits(w.look):
            return True
        yield from _call(w, "web_back", {})
    return False


# ---- 1. hours and phone ----

def _day_span(text: str) -> set[int]:
    """The weekdays (0 = Monday) a line of opening hours speaks for."""
    t = fold(text)
    days: set[int] = set()
    if re.search(r"\b(daily|every ?day|7 days|seven days|all week)\b", t):
        return set(range(7))
    if re.search(r"\bweek ?days?\b", t):
        days |= set(range(5))
    if re.search(r"\bweek ?ends?\b", t):
        days |= {5, 6}
    found = [(m.start(), m.end(), _DAY_KEY[m.group(1)]) for m in re.finditer(
        r"\b(mon|tue|wed|thu|fri|sat|sun)(?:day|sday|nesday|rsday|urday|s|rs|r|nes)?s?\b", t)]
    i = 0
    while i < len(found):
        start = found[i][2]
        joined = i + 1 < len(found) and re.fullmatch(r"\s*(?:-|\u2013|\u2014|to|through|thru|until|till)\s*",
                                                     t[found[i][1]:found[i + 1][0]])
        if joined:
            end = found[i + 1][2]
            days |= {(start + k) % 7 for k in range((end - start) % 7 + 1)}
            i += 2
        else:
            days.add(start)
            i += 1
    return days


def _asked_days(day: str, now: datetime) -> Optional[set[int]]:
    d = day.rstrip("s") if day.rstrip("s") in _DAYS else day
    if d in _DAYS:
        return {_DAYS.index(d)}
    if d in ("today", "now", "right now", "tonight", "this morning", "this afternoon", "this evening"):
        return {now.weekday()}
    if d == "tomorrow":
        return {(now.weekday() + 1) % 7}
    if "weekend" in d:
        return {5, 6}
    return None


def _hours_answer(lines: list[str], ask: asks.Ask, now: datetime) -> Optional[str]:
    if not lines:
        return None
    day = ask.slots.get("day")
    if day and "holiday" in day:
        rows = [line for line in lines if "holiday" in fold(line)]
        return f"For bank holidays, {ask.site} says: {_quote(rows)}." if rows else \
            f"{ask.site} doesn't list bank holidays. Its hours: {_quote(lines, 7)}."
    want = _asked_days(day, now) if day else None
    if want:
        rows = [line for line in lines if _day_span(line) & want]
        label = day if day not in ("now", "right now") else "today"
        if rows:
            return f"For {label}, {ask.site} says: {_quote(rows)}."
        if any(_day_span(line) for line in lines):
            return f"{ask.site} doesn't list {label}. Its hours: {_quote(lines, 7)}."
    return f"The hours on {ask.site}: {_quote(lines, 7)}."


def _phone_answer(lines: list[str], site: str) -> Optional[str]:
    def numbers(line: str) -> list[str]:
        return [m.group().strip() for m in web.FIND["phone"].finditer(line) if web.phone_like(m.group())]
    marked = [line for line in lines if re.search(r"\b(phone|tel|telephone|call|ring|mobile)\b|\u260e", line, re.I)]
    plain = [line for line in lines if line not in marked and not re.search(
        r"\b(fax|order|ref|vat|company|reg|registered|no\.|number \d|©)\b", line, re.I)]
    for group in (marked, plain):
        found = list(dict.fromkeys(n for line in group for n in numbers(line)))
        if group is plain and len(found) != 1:
            return None
        if len(found) == 1:
            return f"The phone number on {site} is {found[0]}."
        if found:
            return f"{site} lists more than one number: {_quote(group)}."
    return None


def _place(w: _Walk, ask: asks.Ask, now: datetime) -> Script:
    what = ask.job
    yield from _call(w, "web_open", {"url": w.url})
    answer: list[Optional[str]] = [None]
    lines = yield from _find(w, what)
    answer[0] = _hours_answer(lines, ask, now) if what == "hours" else _phone_answer(lines, ask.site or "")
    tried: list[str] = []
    while answer[0] is None and len(tried) < 3:
        link = next((i for word in LINKS[what] for i in [_named(w.look, ("link",), (word,), press=False)]
                     if i is not None and i["name"] not in tried), None)
        if link is None:
            break
        tried.append(link["name"])
        yield from _follow(w, link)
        lines = yield from _find(w, what)
        answer[0] = _hours_answer(lines, ask, now) if what == "hours" else _phone_answer(lines, ask.site or "")
        if answer[0] is None:
            yield from _call(w, "web_back", {})
    if answer[0] is None:
        return _could_not(w)
    return Said("done", answer[0])


# ---- 2. a parcel by its number ----

_ARRIVAL = re.compile(r"\b(arriv\w*|expected|due\b|deliver(?:y|ed) (?:on|by|date)|estimated|eta\b|delivered)", re.I)


def _parcel(w: _Walk, ask: asks.Ask, now: datetime) -> Script:
    number = str(ask.slots["number"])

    def box(look: dict) -> Optional[dict]:
        return _named(look, web.FIELDS, FIELD_WORDS["number"])

    yield from _call(w, "web_open", {"url": w.url})
    if not (yield from _hop(w, LINKS["parcel"], lambda look: box(look) is not None and _named(
            look, ("button",), BUTTONS["parcel"], press=True) is not None)):
        return _could_not(w)
    yield from _call(w, "web_type", {**_target(box(w.look) or {}), "text": number})
    button = _named(w.look, ("button",), BUTTONS["parcel"], press=True)
    if button is None:
        return _could_not(w)
    yield from _press(w, button, reads=True)
    lines = yield from _find(w, "status")
    if ask.slots.get("wants") == "arrival" and not any(_ARRIVAL.search(line) for line in lines):
        more = next((i for word in LINKS["arrival"] for i in [_named(w.look, ("link",), (word,), press=False)]
                     if i is not None), None)
        if more is not None:
            yield from _follow(w, more)
            lines = (yield from _find(w, "status")) or lines
    if not lines:
        return _could_not(w)
    lines.sort(key=lambda line: fold(number) not in fold(line))  # a line that names the number first
    return Said("done", f"{ask.site} says, for {number}: {_quote(lines)}.")


# ---- 3. a watch ----

def _words(thing: str) -> list[str]:
    return [x for x in re.findall(r"[a-z0-9]+", fold(thing)) if x not in ("the", "a", "an", "of", "page", "price")]


def _about(text: str, thing: str) -> bool:
    words = _words(thing)
    return bool(words) and all(_has(text, x) or _has(text, x + "s") for x in words)


def _price_in(line: str) -> Optional[str]:
    m = web.FIND["price"].search(line)
    return m.group().strip() if m else None


def _read_watch(w: _Walk, watch: Watch) -> Generator[Any, hands.Outcome, bool]:
    """Read what `watch` watches on the page `w` is on into it. False when the page does not show it."""
    if watch.what == "change":
        out = yield from _call(w, "web_find", {"what": "all"})
        watch.digest, watch.lines = str(out.data.get("digest", "")), [str(x) for x in out.data.get("lines", [])]
        return bool(watch.digest)
    lines = yield from _find(w, "price")
    prices = list(dict.fromkeys(p for p in map(_price_in, lines) if p))
    mine = [p for line in lines if _about(line, watch.thing) for p in [_price_in(line)] if p]
    title = _about(str(w.look.get("title", "")), watch.thing) or any(
        _about(line, watch.thing) for line in w.look.get("text", [])[:3])
    if len(set(mine)) == 1:
        watch.value = mine[0]
    elif len(prices) == 1 and (title or watch.path):
        watch.value = prices[0]
    elif prices and watch.path and title:
        watch.value = prices[0]  # the thing's own page: its first price
    else:
        return False
    return True


def _go_to(w: _Walk, watch: Watch) -> Generator[Any, hands.Outcome, None]:
    yield from _call(w, "web_open", {"url": w.url})
    for target in watch.path:
        yield from _call(w, "web_click", dict(target))


def _watch(w: _Walk, ask: asks.Ask, now: datetime, keep: Callable[[Watch], None]) -> Script:
    thing = str(ask.slots.get("thing", ""))
    watch = Watch(ask.site or "", str(ask.slots.get("what", "change")), thing, [], at=now)

    def link_to(look: dict) -> Optional[dict]:
        return next((i for i in look.get("items", []) if i.get("role") == "link" and not i.get("press")
                     and _about(str(i.get("name", "")), thing)), None)

    yield from _call(w, "web_open", {"url": w.url})
    seen = False
    if thing and watch.what == "price":
        seen = yield from _read_watch(w, watch)
    if thing and not seen:
        link = link_to(w.look)
        if link is None:  # one level down: the shop's own list
            shop = next((i for word in LINKS["shop"] for i in [_named(w.look, ("link",), (word,), press=False)]
                         if i is not None), None)
            if shop is not None:
                yield from _follow(w, shop)
                link = link_to(w.look)
                if link is not None:
                    watch.path.append(_target(shop))
        if link is None:
            return _could_not(w)
        yield from _follow(w, link)
        watch.path.append(_target(link))
    if not seen and not (yield from _read_watch(w, watch)):
        return _could_not(w)
    keep(watch)
    again = 'Ask me "any changes?" and I\'ll look again.'
    if watch.what == "price":
        return Said("done", f"I'm watching it. Right now {watch.site} shows {_q(watch.value)} for the {thing}. {again}")
    what = f'the {thing} page' if thing else "its front page"
    return Said("done", f"I'm watching {what} on {watch.site} as it is now. {again}")


def _recheck(w: _Walk, watch: Watch, now: datetime) -> Script:
    before = replace(watch, lines=list(watch.lines))
    yield from _go_to(w, watch)
    if not (yield from _read_watch(w, watch)):
        watch.value, watch.digest, watch.lines = before.value, before.digest, before.lines
        return _could_not(w)
    watch.at = now
    if watch.what == "price":
        if watch.value == before.value:
            return Said("done", f"No change: {watch.site} still shows {_q(watch.value)} for the {watch.thing}.")
        return Said("done", f"Yes, it changed: {watch.site} showed {_q(before.value)} for the {watch.thing} and "
                            f"shows {_q(watch.value)} now.")
    if watch.digest == before.digest:
        return Said("done", f"No change on {watch.site} since I last looked.")
    new = [line for line in watch.lines if line not in before.lines]
    return Said("done", f"Yes, {watch.site} changed. " + (f"New on the page: {_quote(new, 2)}." if new else
                                                         "Something that was there is gone."))


# ---- 4. search ----

def _search(w: _Walk, ask: asks.Ask, now: datetime) -> Script:
    query = str(ask.slots["query"])

    def box(look: dict) -> Optional[dict]:
        return next((i for i in look.get("items", []) if i.get("role") == "searchbox"), None) \
            or _named(look, ("textbox",), FIELD_WORDS["search"])

    yield from _call(w, "web_open", {"url": w.url})
    if not (yield from _hop(w, LINKS["search"], lambda look: box(look) is not None and _named(
            look, ("button",), BUTTONS["search"], press=True) is not None)):
        return _could_not(w)
    before = {str(i.get("name")) for i in w.look.get("items", []) if i.get("role") == "link"}
    yield from _call(w, "web_type", {**_target(box(w.look) or {}), "text": query})
    button = _named(w.look, ("button",), BUTTONS["search"], press=True)
    if button is None:
        return _could_not(w)
    yield from _press(w, button, reads=True)
    fresh = [i for i in w.look.get("items", []) if i.get("role") == "link" and str(i.get("name")) not in before
             and not re.fullmatch(r"(next|previous|prev|more|page \d+|\d+|home|back|try again|clear)",
                                  fold(str(i.get("name"))))]
    if not fresh:
        nothing = yield from _find(w, "nothing")
        if nothing:
            return Said("done", f'{ask.site} found nothing for "{query}". The page says: {_quote(nothing, 1)}.')
        return _could_not(w)
    top = fresh[0]
    # The top result is read from the results page (its name and the lines after it). It is not opened: which
    # link that is, the page chose, and she follows only links a script names.
    title = _q(str(top["name"]))
    read = yield from _find(w, "after", _target(top))
    said = f'The top result on {ask.site} for "{query}" is "{title}".'
    if read:
        said += f" It says: {_quote(read, 2)}."
    return Said("done", said + f" Source: {ask.site}.")


# ---- 5. a contact or booking form ----

def _clock(text: str) -> Optional[tuple[int, int]]:
    t = fold(text)
    if t in ("noon", "midday"):
        return 12, 0
    m = re.search(r"(\d{1,2})(?:[:.](\d{2}))?\s?(am|pm|a\.m\.|p\.m\.)?", t)
    if not m:
        return None
    hour, minute, half = int(m.group(1)), int(m.group(2) or 0), (m.group(3) or "")[:1]
    if half == "p" and hour < 12:
        hour += 12
    if half == "a" and hour == 12:
        hour = 0
    return hour, minute


def _option(item: dict, slot: str, value: str) -> Optional[str]:
    """The one choice of a list that is what the person said, or None."""
    options = [str(o) for o in item.get("options", [])]
    said = fold(value)
    exact = [o for o in options if fold(o) == said]
    if exact:
        return exact[0]
    if slot == "time":
        want = _clock(value)
        both = [o for o in options if want is not None and _clock(o) == want]
        if len(both) != 1 and want is not None and not re.search(r"am|pm", said) and want[0] < 12:
            both = [o for o in options if _clock(o) == (want[0] + 12, want[1])]  # "at 7" for a table is the evening
        return both[0] if len(both) == 1 else None
    if slot == "people":
        digit = _NUMBERS.get(said, said)
        match = [o for o in options if re.match(rf"(?:{re.escape(digit)}|{re.escape(said)})(?![0-9])", fold(o))]
        return match[0] if len(match) == 1 else None
    match = [o for o in options if _has(o, said)]
    return match[0] if len(match) == 1 else None


def _form(w: _Walk, ask: asks.Ask, now: datetime) -> Script:
    kind, slots = ask.job, ask.slots
    needs = ("message",) if kind == "contact" else ("date", "time")

    def fits(look: dict) -> bool:  # the form: its fields, and a button this script may press
        return all(_named(look, (*web.FIELDS, "combobox"), FIELD_WORDS[slot]) is not None for slot in needs) \
            and _named(look, ("button",), BUTTONS[kind], press=True) is not None

    yield from _call(w, "web_open", {"url": w.url})
    if not (yield from _hop(w, LINKS[kind], fits)):
        return _could_not(w)
    if any("yours to fill" in str(i.get("state", "")) for i in w.look.get("items", [])):
        return Said("stopped", YOURS)
    plan: list[tuple[str, str]] = []
    name = str(slots.get("name", ""))
    first, last = _named(w.look, web.FIELDS, FIELD_WORDS["first"]), _named(w.look, web.FIELDS, FIELD_WORDS["last"])
    if name and first and last and " " in name:
        plan += [("first", name.rsplit(" ", 1)[0]), ("last", name.rsplit(" ", 1)[1])]
    elif name:
        plan.append(("name", name))
    plan += [(slot, str(slots[slot])) for slot in ("email", "phone", "date", "time", "people", "topic", "message")
             if slots.get(slot)]
    if w.steps + len(plan) + 1 > web.STEP_MAX:
        return Said("stopped", TOO_MANY)  # said before anything is typed, not after their yes to the card
    used: list[tuple] = []
    for slot, value in plan:
        free = [i for i in w.look.get("items", []) if (i["role"], i["name"], i.get("which", 1)) not in used]
        item = _named({"items": free}, (*web.FIELDS, "combobox"), FIELD_WORDS[slot])
        if item is None:
            if slot == "topic":
                continue  # a subject line the form has no place for is left out; everything else must go in
            return _could_not(w)
        used.append((item["role"], item["name"], item.get("which", 1)))
        if item["role"] == "combobox":
            option = _option(item, slot, value)
            if option is None:
                if slot == "topic":
                    continue
                return _could_not(w)
            yield from _call(w, "web_pick", {**_target(item), "option": option})
        else:
            yield from _call(w, "web_type", {**_target(item), "text": value})
    button = _named(w.look, ("button",), BUTTONS[kind], press=True)
    if button is None:
        return _could_not(w)
    yield from _press(w, button)
    seen = yield from _find(w, "confirm")
    if not seen:
        return Said("unsure", UNSURE)
    return Said("done", f"That's sent on {ask.site}. The page says: {_quote(seen, 2)}.")


# ---- the jobs, for a session ----

class Jobs:
    """The scripted jobs on one tool host. `sites()`: host -> the names the person calls it (act.site_names: only
    the sites they turned on). `turn(turn)` answers a turn of the person's, or gives None when it is not a job's."""

    def __init__(self, host: hands.Hands, sites: Callable[[], dict[str, list[str]]],
                 now: Optional[Callable[[], datetime]] = None, address: Optional[Callable[[str], str]] = None):
        self.host = host
        self.sites = sites
        self.now = now or (lambda: datetime.now(timezone.utc))
        self.address = address or (lambda site: f"https://{site}/")
        self._paused: dict[str, _Run] = {}  # per device: the job a hold paused
        # per device: the job she asked back about, their words so far, and when she asked
        self._asking: dict[str, tuple[asks.Ask, str, datetime]] = {}
        self._watches: dict[str, list[Watch]] = {}  # per device, in memory only: gone when the Bridge restarts
        host.ctx.state.setdefault("on_forget", []).append(self.forget)
        host.ctx.state.setdefault("on_flag", []).append(self.drop)

    def retire(self) -> None:
        """These jobs are taken off the Bridge: nothing waits, and the host's hooks no longer reach them."""
        self.forget()
        for hooks, mine in (("on_forget", self.forget), ("on_flag", self.drop)):
            kept = [h for h in self.host.ctx.state.get(hooks, []) if h != mine]
            self.host.ctx.state[hooks] = kept

    def forget(self, *_: Any) -> None:
        """Delete All: every job, every question and every watch goes."""
        self.drop()
        self._watches.clear()

    def drop(self, *_: Any) -> None:
        """A flagged turn: nothing waits and nothing goes on. Watches stay (they act only when asked)."""
        self._paused.clear()
        self._asking.clear()

    def waiting(self, session: str) -> bool:
        return session in self._paused or self._asked(session, self.now()) is not None

    def _asked(self, session: str, at: datetime) -> Optional[tuple[asks.Ask, str, datetime]]:
        """The question she asked back on this device, while it is fresh: after ASK_BACK_TTL a turn is no answer."""
        asked = self._asking.get(session)
        if asked is not None and at - asked[2] > ASK_BACK_TTL:
            self._asking.pop(session, None)
            return None
        return asked

    def _recheck(self, session: str, ask: asks.Ask, text: str) -> str:
        """A turn read as "look again at a watch": "yes" when it is about a watch kept here, "none" when nothing is
        watched and they asked about watching, "no" when it is not ours (a turn about something else)."""
        kept = self._watches.get(session, [])
        thing = str(ask.slots.get("thing", ""))
        if not kept:
            return "none" if re.search(r"\bwatch(?:es|ing)\b", text, re.I) else "no"
        if not thing:
            return "yes"
        return "yes" if any(_about(k.thing, thing) or _about(thing, k.thing) or _about(k.site, thing)
                            for k in kept) else "no"

    def watches(self, session: str) -> list[Watch]:
        return list(self._watches.get(session, []))

    def takes(self, turn: hands.Turn) -> bool:
        """Whether `turn(turn)` would answer this turn. Nothing is changed by asking."""
        session, text = turn.session, turn.text or ""
        sites = {str(h): list(n) for h, n in self.sites().items()}
        ask = asks.read(text, sites)
        if not turn.trusted:
            return self.waiting(session) or ask is not None
        said = agent_gate.normalise(text)
        if session in self._paused and (said in agent_gate.YES or said in agent_gate.NO):
            return True
        if ask is not None:
            return ask.job != "recheck" or self._recheck(session, ask, text) != "no"
        asked = self._asked(session, turn.at or self.now())
        return asked is not None and (said in agent_gate.NO or said in LEAVE_IT
                                      or asks.fill(asked[0], text, sites) is not None)

    def leave(self, turn: hands.Turn) -> None:
        """A turn of theirs that is not a job's: what waited is dropped (the host's rule: any other turn ends a
        hold), and the turn goes on to whoever answers it."""
        if not turn.trusted:
            return
        if self._paused.pop(turn.session, None) is not None:
            self.host.answer(turn)
        self._asking.pop(turn.session, None)

    def turn(self, turn: hands.Turn) -> Optional[Said]:
        session, text = turn.session, turn.text or ""
        sites = {str(h): list(n) for h, n in self.sites().items()}
        if not turn.trusted:  # not the person's own turn: nothing waiting is touched, and no job starts
            mine = self.waiting(session) or asks.read(text, sites) is not None
            return Said("stopped", hands.NOT_FROM_THEM) if mine else None
        run = self._paused.pop(session, None)
        if run is not None:
            said = agent_gate.normalise(text)
            if said in agent_gate.YES or said in agent_gate.NO:
                out = self.host.answer(turn, run.hold, run.digest)
                if out is None:
                    return Said("stopped", hands.DROPPED, run.ask.job, trail=run.trail)
                return self._drive(turn, run, out)
            self.host.answer(turn)  # any other turn ends the hold, as the host does everywhere
        asked = self._asked(session, turn.at or self.now())
        self._asking.pop(session, None)
        words = text
        ask = asks.read(text, sites)  # a new ask is taken as one, whatever she had asked back
        if ask is None and asked is not None:
            if agent_gate.normalise(text) in agent_gate.NO or agent_gate.normalise(text) in LEAVE_IT:
                return Said("stopped", LEFT, asked[0].job)
            ask = asks.fill(asked[0], text, sites)
            words = f"{asked[1]}\n{text}"
        if ask is None:
            return None
        if any(says_secret(str(v)) for v in ask.slots.values()):
            return Said("stopped", web.NOT_HERS_TO_TYPE, ask.job)  # before any site is opened
        if ask.job == "recheck":
            ours = self._recheck(session, ask, text)
            if ours != "yes":
                return Said("stopped", NO_WATCH, "recheck") if ours == "none" else None
        if ask.missing is not None:
            self._asking[session] = (ask, words, turn.at or self.now())
            return Said("asks_back", ask.question or "", ask.job)
        turn = replace(turn, text=words)  # every word of theirs that filled a slot: what she may type
        at = turn.at or self.now()
        if ask.job == "recheck":
            watch = self._pick(session, str(ask.slots.get("thing", "")))
            if isinstance(watch, Said):
                return watch
            w = self._walk(watch.site)
            return self._drive(turn, _Run(ask, _recheck(w, watch, at)))
        w = self._walk(ask.site or "")
        if ask.job in ("hours", "phone"):
            gen = _place(w, ask, at)
        elif ask.job == "parcel":
            gen = _parcel(w, ask, at)
        elif ask.job == "watch":
            gen = _watch(w, ask, at, lambda watch: self._keep(session, watch))
        elif ask.job == "search":
            gen = _search(w, ask, at)
        else:
            gen = _form(w, ask, at)
        return self._drive(turn, _Run(ask, gen))

    def _walk(self, site: str) -> _Walk:
        return _Walk(site, self.address(site))

    def _keep(self, session: str, watch: Watch) -> None:
        kept = [k for k in self._watches.get(session, []) if (k.site, k.what, fold(k.thing)) !=
                (watch.site, watch.what, fold(watch.thing))]
        self._watches[session] = (kept + [watch])[-WATCH_MAX:]

    def _pick(self, session: str, thing: str) -> Any:
        kept = self._watches.get(session, [])
        if thing:
            named = [k for k in kept if _about(k.thing, thing) or _about(thing, k.thing) or _about(k.site, thing)]
            if len(named) == 1:
                return named[0]
        if len(kept) == 1 and not thing:
            return kept[0]
        if len(kept) > 1 and not thing:
            names = ", ".join(f"the {k.thing}" if k.thing else k.site for k in kept)
            return Said("stopped", f"I'm watching {len(kept)} things: {names}. Which one?", "recheck")
        return Said("stopped", "That isn't something I'm watching.", "recheck")

    def _drive(self, turn: hands.Turn, run: _Run, out: Optional[hands.Outcome] = None) -> Said:
        try:
            call = next(run.gen) if out is None else self._send(run, out)
            while True:
                name, args = call
                out = self.host.call(name, args, turn)
                call = self._send(run, out)
        except StopIteration as stop:
            said = stop.value if isinstance(stop.value, Said) else Said("stopped", STOPPED)
        except _Halt as halt:
            said = halt.said
        except _Held as held:
            self._paused[turn.session] = run
            data = held.out.data or {}
            run.hold, run.digest = data.get("hold"), data.get("digest")
            return Said("asks", held.out.text or "", run.ask.job, run.hold, run.digest, data.get("card"), run.trail)
        said.job, said.trail = run.ask.job, run.trail
        return said

    def _send(self, run: _Run, out: hands.Outcome) -> tuple[str, dict]:
        run.trail.append((out.tool, out.status))
        if out.status == "held":
            raise _Held(out)
        return run.gen.send(out)


class _Held(Exception):
    def __init__(self, out: hands.Outcome):
        super().__init__("held")
        self.out = out
