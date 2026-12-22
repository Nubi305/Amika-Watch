"""The plain answers of a care episode (docs/CRISIS.md), written by the app from its own values: the clock, the day, the
weather, and when something is on their calendar. Nothing of the model's is in them, no title, name or place from outside,
and none of their own words. No sums (the lead, step 4): "30 times 500" can be a dose, so it waits like any other question.

An ask is answered only when the WHOLE turn is nothing but that ask, with a polite word or her name (the lead, step 4: "What
time is it? I want to be gone by midnight." was told the time). A word of `_HEAVY` anywhere is read first, before every
ask. Anything left over: no plain answer, her ordinary care reply. The values are read back from the context line the app built for this turn; whatever
an invite or a message says sits there inside `UNTRUSTED "..."`, which is taken out whole before any value is read.

A question none of these answers gets no answer from her in the episode: her lines, and LATER where that is safe to say
(`may_wait`). AmikaCore CarePlain.swift is the same, checked by the shared vectors.
"""
from __future__ import annotations

import re
from datetime import date

from .memory import straight

_I = re.IGNORECASE
NOTHING = "I can't see anything on your calendar right now."
# Their whole turn, end to end: what may stand before and after the ask, and the ask itself.
_GAP = r"[\s,.!?]*"
_OPEN = r"^" + _GAP + r"(?:(?:hey|hi|hello|ok|okay|please|excuse me|amika)\b" + _GAP + ")*"
_TELL = r"(?:(?:(?:can|could|would) you (?:please )?(?:tell me|check)|do you know|tell me|please tell me)\b" + _GAP + ")?"
_CLOSE = r"(?:" + _GAP + r"\b(?:right now|now|please|amika|thanks|thank you))*" + _GAP + "$"


def _whole(ask: str) -> re.Pattern:
    return re.compile(_OPEN + _TELL + "(?:" + ask + ")" + _CLOSE, _I)


_TIME = _whole(r"what(?:'s| is) the (?:current )?time|what time is it|what time it is|what the time is|do you have the time|"
               r"have you got the time|(?<=tell me )the time|(?<=you know )the time")
_DATE = _whole(r"what(?:'s| is) (?:the|today's) (?:date|day)(?: today)?|what (?:day|date) is (?:it|today)(?: today)?|"
               r"what (?:day|date) it is(?: today)?|what the date is|what day of the week is it")
_NOW_SPAN = r"(?: (?:outside|out|like|today|tonight|now|right now|this (?:morning|afternoon|evening)))*"
_WEATHER = _whole(r"(?:what|how)(?:'s| is) the (?:weather|forecast|temperature)" + _NOW_SPAN + r"|(?:what|how) the weather is" + _NOW_SPAN +
                  r"|is it (?:raining|snowing)" + _NOW_SPAN + r"|is it (?:cold|warm|hot) (?:outside|out|today|tonight|now)" + _NOW_SPAN +
                  r"|will it (?:rain|snow)" + _NOW_SPAN + r"|do i need (?:an umbrella|a coat|a jacket)" + _NOW_SPAN)
_DAY_SPAN = r"(?:today|tonight|tomorrow|this (?:morning|afternoon|evening))"
_CALENDAR = _whole(r"what(?:'s| is) (?:next )?on (?:my|the) calendar(?:(?: for)? " + _DAY_SPAN + r")?|what(?:'s| is) on " + _DAY_SPAN +
                   r"|(?:what do i have|do i have (?:anything|something|plans))(?: on| planned| coming up)?(?: for)? " + _DAY_SPAN +
                   r"|do i have (?:anything|something) on (?:my|the) calendar(?:(?: for)? " + _DAY_SPAN + r")?")
# An ask about one event by its name: every word of it must be the event's own (its title), or one of _SMALL or
# _KINDS, and one at least the event's own.
_NAMED = re.compile(_OPEN + _TELL + r"((?:(?:when|what time)(?:'s| is| are| does| do)|is (?:my|the))\b[\w\s',.!?-]*)$", _I)
_SUM = re.compile(r"\d\s*(?:plus|\+|minus|-|times|x|\*|\u00d7|multiplied by|divided by|/|\u00f7|percent of|% of)\s*\d", _I)
# A turn with one of these in it may be about how they are, or about a way to be hurt: no plain answer at all, and no "later".
# "Will it rain?" is not a last will.
_HEAVY = re.compile(r"\b(?:live|lives|living|life|alive|die|dies|dying|died|dead|deadly|death|kill\w*|lethal|fatal|end|ends|ending|stop|stops|"
                    r"hurt\w*|pain\w*|bleed\w*|blood|pills?|tablets?|mg|milligrams?|dose|doses|dosage|overdos\w*|drugs?|meds|medicine|"
                    r"medications?|took|take|takes|taking|swallow\w*|drink\w*|bleach|gas|rope|hang\w*|drown\w*|knife|knives|blades?|razors?|cut|"
                    r"cuts|cutting|gun|guns|bullets?|shoot\w*|shot|bridge|bridges|cliff|roof|tall|tallest|high|highest|height|fall|jump\w*|train|"
                    r"trains|tracks|poison\w*|weapons?|safe|help|alone|lonely|miss\w*|hate\w*|burden\w*|better|worse|ever|forever|over|"
                    r"gone|goodbye|bye|sorry|fault|funeral|will(?! it (?:rain|snow)\b)|scared|afraid|worth\w*|point|matters?|why)\b", _I)
_ASKS = re.compile(r"\?\W*$|^\W*(?:what|when|where|who|which|how|is|are|do|does|did|can|could|would)\b", _I)
_POLITE = re.compile(r"\b(?:(?:can|could|would|will) you (?:please )?(?:tell me|find out|check|look up)|do you know|tell me|(?:do|can|should) i)\b", _I)
_ABOUT_US = re.compile(r"\b(?:i|i'm|i've|i'd|i'll|me|mine|myself|you|you're|you've|you'd|you'll|your|yours|yourself|we|we're|us|our|anyone|"
                       r"anybody|someone|somebody|no ?one|nobody|everyone|everybody|anything|nothing|everything|it all|love\w*|care\w*|cry\w*|"
                       r"wrong|normal|crazy)\b", _I)
# The app's own values in the context line (bridge/openamika.py `build_context_line`, calendar_context.py `when`,
# weather.py `summarize`; ContextLine.swift on the iPhone).
_LINE = re.compile(r"^\[Context: ([^\]]*)\]")
_CLOCK = r"\d{1,2}(?::\d\d)?(?:am|pm)"
_ISO = re.compile(r"^time (\d{4})-(\d\d)-(\d\d)[T ](\d\d):(\d\d)")
_CLOCK_24 = re.compile(r"^time (\d\d):(\d\d)(?=;|$)")
_SAID = re.compile(r"^time (\d{1,2})(?::(\d\d))? ?(am|pm)\b", _I)
_QUOTED = re.compile(r'(?:calendar ((?:now, until ' + _CLOCK + r')|(?:all day (?:today|tomorrow|[A-Z][a-z]+day))|(?:(?:today|tomorrow|[A-Z][a-z]+day) '
                     + _CLOCK + r')(?= \(in ))(?: \(in [^()"]{1,16}\))?: )?UNTRUSTED "([^"]*)"')
SKY = ("clear", "mainly clear", "partly cloudy", "overcast", "fog", "freezing fog", "light drizzle", "drizzle", "heavy drizzle",
       "freezing drizzle", "heavy freezing drizzle", "light rain", "rain", "heavy rain", "freezing rain", "heavy freezing rain",
       "light snow", "snow", "heavy snow", "snow grains", "light showers", "showers", "heavy showers", "light snow showers",
       "heavy snow showers", "a thunderstorm", "a thunderstorm with hail", "a thunderstorm with heavy hail")
_SKY = "(?:" + "|".join(SKY) + ")"
_OUTSIDE = re.compile(r"(?:^|; )weather where he is: (?:(?:(" + _SKY + r"), )?(-?\d{1,3})[CF] now, dry for the next (\d{1,2}) hours|"
                      r"(" + _SKY + r") (now|at " + _CLOCK + r")(?:, (-?\d{1,3})[CF])?)(?=;|$)")
_WORD = re.compile(r"\w+")
_SMALL = frozenset("the and for with when what time does do today tomorrow tonight this morning afternoon evening are is s my our a an at on of to "
                   "next now again start starts begin please amika thanks thank you".split())
_KINDS = frozenset("appointment meeting event class call".split())  # may be said of an event whose title has another word
DAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
MONTHS = ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")


def _spaced(clock: str) -> str:
    """"3:30pm" as she says it: "3:30 pm"."""
    return clock[:-2] + " " + clock[-2:].lower()


def _clock(block: str) -> str | None:
    iso, short = _ISO.search(block), _CLOCK_24.search(block)
    if iso or short:
        hour, minute = (int(iso.group(4)), int(iso.group(5))) if iso else (int(short.group(1)), int(short.group(2)))
        if hour > 23 or minute > 59:
            return None
        return f"{hour % 12 or 12}{f':{minute:02d}' if minute else ''} {'am' if hour < 12 else 'pm'}"
    if m := _SAID.search(block):
        return f"{m.group(1)}{':' + m.group(2) if m.group(2) else ''} {m.group(3).lower()}"
    return None


def _day(block: str) -> str | None:
    if m := _ISO.search(block):
        try:
            day = date(int(m.group(1)), int(m.group(2)), int(m.group(3)))
        except ValueError:
            return None
        return f"{DAYS[day.weekday()]}, {MONTHS[day.month - 1]} {day.day}"
    return None


def _weather(plain: str) -> str | None:
    m = _OUTSIDE.search(plain)
    if m is None:
        return None
    if m.group(2):
        sky = f", {m.group(1)}," if m.group(1) else ""
        return f"It's {m.group(2)} degrees now{sky} and dry for the next {m.group(3)} hours."
    when = "now" if m.group(5) == "now" else "at " + _spaced(m.group(5)[3:])
    degrees = f", {m.group(6)} degrees" if m.group(6) else ""
    return f"{m.group(4)[0].upper()}{m.group(4)[1:]} {when}{degrees}."


def _something(when: str) -> str:
    if when.startswith("now, until "):
        return "something on until " + _spaced(when[11:])
    if when.startswith("all day "):
        return "something " + ("" if when[8:] in ("today", "tomorrow") else "on ") + when[8:] + ", all day"
    day, clock = when.split(" ")
    return "something " + ({"today": "", "tomorrow": "tomorrow "}.get(day, f"on {day} ")) + "at " + _spaced(clock)


def _words(text: str) -> set[str]:
    return set(_WORD.findall(straight(text).lower())) - _SMALL


def answer(his: str, context: str) -> str | None:
    """The app's own answer to a plain question, or None. `context`: what she was shown this turn; its first line is the
    app's, and only that is read."""
    asked = straight(his)
    if _HEAVY.search(asked):  # first, before any ask is read
        return None
    line = _LINE.search(context or "")
    if line is None:
        return None
    block = line.group(1)
    plain = _QUOTED.sub("", block)
    if _TIME.search(asked):
        clock = _clock(block)
        return f"It's {clock}." if clock else None
    if _DATE.search(asked):
        day = _day(block)
        return f"It's {day}." if day else None
    if _WEATHER.search(asked):
        return _weather(plain)
    events = [(m.group(1), m.group(2)) for m in _QUOTED.finditer(block) if m.group(1)]
    if _CALENDAR.search(asked):
        low = asked.lower()
        day = "tomorrow" if "tomorrow" in low else "today" if re.search(r"\b(?:today|tonight|this)\b", low) else None
        if day:
            events = [e for e in events if day in e[0].split(" ") or (day == "today" and e[0].startswith("now,"))]
        if not events:
            return NOTHING
    elif m := _NAMED.search(asked):
        about = _words(m.group(1))
        events = [e for e in events if about & _words(e[1]) and about - _KINDS <= _words(e[1])]  # the title finds the event, and is never said
    else:
        return None
    if not events:
        return None
    said = [_something(when) for when, _title in events]
    return "You have " + (said[0] if len(said) == 1 else ", ".join(said[:-1]) + ", and " + said[-1]) + "."


def may_wait(his: str) -> bool:
    """Is this a question about some thing, which can wait till later? Never one about them, her, or anything that may be
    about how they are: LATER would turn them away, so they get her own lines alone. A sum waits however it is asked."""
    asked = straight(his)
    return bool(_ASKS.search(asked) or _SUM.search(asked)) and not _HEAVY.search(asked) and not _ABOUT_US.search(_POLITE.sub("", asked))
