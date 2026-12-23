"""The ask reader for web-act's scripted jobs (docs/briefs/web-act.md, the lead's ruling of 2026-12-23).

Her model does not plan a web job. A job is a script (bridge/eyes/jobs.py); this reader picks the script and fills
its slots from the person's own turn, by a closed grammar: a turn is a job only when the whole of it is one of
these shapes and (for most) names a site the person turned on, by a name they gave it in WEB_SITES.txt. Anything
else is None: talk for her brain. When the job is clear and a slot is missing, `Ask.missing` names it and she asks
back with a fixed line (`QUESTIONS`); `fill` reads the answer.

Only the person's turn is read here. Nothing a page says ever reaches this module. Every slot is a stretch of
their own words, in their own case, so what a script types is what they said (bridge/eyes/act.py checks it again).
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field, replace
from typing import Optional

JOBS = ("hours", "phone", "parcel", "watch", "recheck", "search", "contact", "booking")
QUESTIONS = {
    "site": "Which site should I use? It has to be one you've turned on for me.",
    "number": "What's the tracking or order number?",
    "message": "What should the message say?",
    "date": "What day is it for?",
    "time": "What time?",
    "people": "For how many people?",
    "query": "What should I search for?",
}


@dataclass(frozen=True)
class Ask:
    """One job and its slots. `site` is a host the person turned on, or None while it is `missing`."""
    job: str
    site: Optional[str] = None
    slots: dict = field(default_factory=dict)
    missing: Optional[str] = None

    @property
    def question(self) -> Optional[str]:
        return QUESTIONS.get(self.missing or "")


_DAYS = ("monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday")
_MONTHS = ("january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
           "november", "december")
_DAY = (r"(?:" + "|".join(_DAYS) + r")s?|today|tomorrow|tonight|now|right now|this weekend|the weekend|weekends|"
        r"bank holidays?|this morning|this afternoon|this evening")
_CODE = r"(?=[A-Za-z0-9-]*\d)[A-Za-z0-9][A-Za-z0-9-]{3,29}"
_PARCEL = r"(?:parcel|package|order|delivery|shipment|item|box)"
_NUM_WORDS = ("one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve")
_LEAD = re.compile(r"^(?:(?:hey|hi|ok|okay|so|and|now|amika|please|kindly|quickly)[,:]? )*"
                   r"(?:(?:can|could|would|will) you |i want you to |i'd like you to |i need you to |"
                   r"go and |go to (?=site)|go )?(?:please )?(?:just )?", re.I)
_TAIL = re.compile(r"(?:,? (?:please|for me|thanks|thank you|if you can|when you can))+$", re.I)
_ASKS = (r"(?:what(?:'s| is| are|'re)|tell me|give me|find(?: me| out)?|check|look up|get(?: me)?|do you know|"
         r"can i have|i need|show me|read me)")
_READ_TOP = (r"(?:,? (?:and|then|and then) (?:read|tell|give|say)(?: me)?(?: out)?(?: aloud)? (?:the |its )?"
             r"(?:top|first|best) (?:result|one|hit|match|answer)(?: aloud| out loud| to me| out)?)")
_THINGS = (r"table|appointment|booking|reservation|slot|room|visit|haircut|check-?up|consultation|viewing|"
           r"test drive|lesson|class|session|fitting|tour")


def _p(pattern: str) -> re.Pattern[str]:
    return re.compile("^" + pattern + "$", re.I)


# (pattern, job, fixed slots). The first that matches the whole turn wins; the order is from narrow to wide.
RULES: list[tuple[re.Pattern[str], str, dict]] = [
    # 1. a place's opening hours
    (_p(rf"(?:{_ASKS} )?(?:the |their )?(?:site(?:'s)? )?(?:opening |open |business |store |shop |office )?"
        rf"(?:hours|times)(?: (?:on |for |this )?(?P<day>{_DAY}))?"), "hours", {}),
    (_p(rf"(?:when|what time|how late|how early) (?:does|do|will|is|are) (?:site|it|they) "
        rf"(?P<edge>open|close|shut|opening|closing|open until|open till|open from)"
        rf"(?: (?:on |this |for )?(?P<day>{_DAY}))?"), "hours", {}),
    (_p(rf"(?:when|what time|how late|how early) (?:is|are) (?:site|it|they) open(?: (?:on |this |for )?"
        rf"(?P<day>{_DAY})| until| till)?"), "hours", {}),
    (_p(rf"(?:is|are) (?:site|it|they) (?:open|closed|shut)(?: (?:on |this |for )?(?P<day>{_DAY}))?"), "hours", {}),
    # 1. a place's phone number
    (_p(rf"(?:{_ASKS} )?(?:the |their |a )?(?:site(?:'s)? )?(?:phone |telephone |contact |tel |customer service )?"
        r"(?:phone )?number"), "phone", {}),
    (_p(r"how (?:do|can|would|should) i (?:call|phone|ring|reach|telephone) (?:site|them)(?: by phone| on the phone)?"),
     "phone", {}),
    (_p(r"(?:what|which) number (?:do|can|should|would) i (?:call|ring|phone|use)(?: for site| to reach site)?"),
     "phone", {}),
    # 2. a parcel by its number
    (_p(rf"(?:where(?:'s| is)|track|trace|find|check(?: on)?|look up|locate|chase|"
        rf"what(?:'s| is) (?:the )?(?:status|latest|news) (?:of|on|for|with)|what(?:'s| is) happening with|"
        rf"any news on|status of|how(?:'s| is)) (?:my |the |our |that )?(?:site )?(?P<thing>{_PARCEL})?"
        rf"(?: number| no\.?| id| ref(?:erence)?)?[ ,:]*#?(?P<number>{_CODE})?"
        rf"(?: (?:doing|coming along|up to|got to|now|right now|at the moment))?"), "parcel", {}),
    (_p(rf"when (?:does|will|is|should) (?:my |the |our )?(?:site )?(?P<thing>{_PARCEL})?[ ,:]*#?(?P<number>{_CODE})? "
        r"(?:arrive|arriving|come|coming|get here|be here|be delivered|due|turn up|show up)"), "parcel",
     {"wants": "arrival"}),
    (_p(rf"(?:has|did|have) (?:my |the |our )?(?:site )?(?P<thing>{_PARCEL})?[ ,:]*#?(?P<number>{_CODE})? "
        r"(?:arrived|shipped|been delivered|been sent|been dispatched|come|left|gone out|been posted)(?: yet)?"),
     "parcel", {}),
    # 3. a page watched for a price or a change
    (_p(r"(?:watch|monitor|keep (?:an eye|watch|tabs) on|track|follow) (?:the )?price (?:of|for|on) "
        r"(?:the |a |an |their )?(?P<thing>.+?)"), "watch", {"what": "price"}),
    (_p(r"(?:watch|monitor|keep (?:an eye|watch|tabs) on|track|follow) (?:the |a |an |their )?(?P<thing>.+?)(?:'s)? "
        r"price(?: for (?:a |any )?(?:changes?|drops?))?"), "watch", {"what": "price"}),
    (_p(r"(?:tell|let|alert|warn|ping|notify) me(?: know)? (?:when|if|once) (?:the )?price (?:of|for|on) "
        r"(?:the |a |an |their )?(?P<thing>.+?) (?:changes|drops|falls|goes down|goes up|moves|is lower|comes down)"),
     "watch", {"what": "price"}),
    (_p(r"(?:tell|let|alert|warn|ping|notify) me(?: know)? (?:when|if|once) (?:the |a |an |their )?(?P<thing>.+?)"
        r"(?:'s)?(?: price)? (?:drops|falls|goes down|goes up|gets cheaper|is cheaper|comes down|is on sale|"
        r"goes on sale|price changes|price drops|is reduced|changes price)(?: in price)?"), "watch", {"what": "price"}),
    (_p(r"(?:tell|let|alert|warn|ping|notify) me(?: know)? (?:when|if|once) (?:site|it|(?:the |a |their )?"
        r"(?P<thing>.+?))(?: page)? (?:changes|updates|is updated|has changed|gets updated|is changed)"),
     "watch", {"what": "change"}),
    (_p(r"(?:watch|monitor|keep (?:an eye|watch|tabs) on) (?:site|it|(?:the |a |their )?(?P<thing>.+?))(?: page)?"
        r"(?: for (?:a |any )?(?:changes?|updates?|news))?"), "watch", {"what": "change"}),
    # 3. looking again at a watch
    (_p(r"(?:any|are there any|is there any|anything) (?:changes?|news|updates?|new|different)"
        r"(?: (?:on|to|with|at|for) (?:the |my )?(?P<thing>.+?))?(?: yet)?"), "recheck", {}),
    (_p(r"(?:has|did|have) (?:it|anything|the page|the price|site|(?:the |my )?(?P<thing>.+?)(?:'s)?"
        r"(?: price| page)?) (?:changed?|moved|dropped|gone down|gone up|been updated|updated)(?: yet| at all)?"),
     "recheck", {}),
    (_p(r"check (?:my |the |your )?watches(?: again)?|what am i watching|what are you watching"), "recheck", {}),
    (_p(r"check (?:on )?(?:the |my )?(?P<thing>.+?)(?:'s)? (?:price|page)(?: again)?"), "recheck", {}),
    # 5. a booking form
    (_p(rf"(?:book|reserve|get|make|request|arrange|schedule)(?: me| us)? (?:a |an |my )?(?P<thing>{_THINGS})\b"
        r"(?P<rest>.*)"), "booking", {}),
    (_p(rf"(?:i need|i want|i'd like|we need|we'd like|we want) (?:to book |to reserve )?(?:a |an )?"
        rf"(?P<thing>{_THINGS})\b(?P<rest>.*)"), "booking", {}),
    # 5. a contact form
    (_p(r"(?:fill in|fill out|use|complete) (?:the |their )?(?:site(?:'s)? )?contact form(?: with| saying)?[,:]?\s*"
        r"(?P<rest>.+)"), "contact", {}),
    (_p(r"(?:and )?(?:tell|message|write to|contact|email|ask|let) (?:site|them)(?: know)?(?: that| this)?[,:]?\s+"
        r"(?P<rest>.+)"), "contact", {}),
    (_p(r"(?:send|write)(?: site| them)? (?:a |this |the |my )?"
        r"(?:(?:message|note|enquiry|inquiry|question|line)\b)?(?: to them)?(?: that says| saying)?[,:]?\s*"
        r"(?P<rest>.*)"), "contact", {}),
    (_p(r"(?:leave|drop|give)(?: site| them)? (?:a |this |the |my )?"
        r"(?:message|note|enquiry|inquiry|question|line)\b(?: to them)?(?: that says| saying)?[,:]?\s*"
        r"(?P<rest>.*)"), "contact", {}),
    # 4. search a site and read the top result
    (_p(rf"search (?:site |there |their site )?for (?P<query>.+?){_READ_TOP}?"), "search", {}),
    (_p(rf"(?:read|tell|give) me (?:the )?(?:top|first|best) (?:result|hit|match) for (?P<query>.+?)"), "search", {}),
    (_p(rf"what does site (?:say|have|know|tell us) (?:about|on|for) (?P<query>.+?)"), "search", {}),
    (_p(rf"search(?: site| there| their site)?{_READ_TOP}?"), "search", {}),  # no query: she asks back
    (_p(rf"(?:look for|look up|find(?: me)?|search for|search|look) (?P<query>.+?){_READ_TOP}?"), "search", {}),
]
NEEDS_SITE_NAMED = ("hours", "phone", "watch", "search", "contact")  # with no site named these are not ours


def _mention(text: str, sites: dict[str, list[str]]) -> tuple[Optional[str], str]:
    """(the host the turn names, the turn with that mention taken out). With a word like "at" or "for" before it the
    whole phrase goes; standing bare ("tell the kettle shop ...") it becomes the word "site"."""
    best: Optional[tuple[int, int, str, re.Match[str]]] = None
    for host, names in sites.items():
        for name in {*names, host}:
            if len(name) < 3:
                continue
            m = re.search(r"(?<![\w.-])(?:(?P<prep>at|on|from|with|of|for|to|in|by|via|through)\s+)?(?:the\s+)?"
                          + re.escape(name).replace(r"\ ", r"\s+")
                          + r"(?P<poss>'s|\u2019s)?(?:\s+(?:website|web site|site|page)\b)?(?![\w-])", text, re.I)
            if m and (best is None or (len(name), -m.start()) > (best[0], best[1])):
                best = (len(name), -m.start(), host, m)
    if best is None:
        return None, text
    host, m = best[2], best[3]
    if m.group("prep") and not m.group("poss"):
        word = ""
    else:
        word = (m.group("prep") + " " if m.group("prep") else "") + "site" + ("'s" if m.group("poss") else "")
    out = text[:m.start()] + word + text[m.end():]
    return host, re.sub(r"\s+([,:?.!])", r"\1", " ".join(out.split()))


def _tidy(text: str) -> str:
    t = " ".join((text or "").replace("\u2019", "'").split()).strip()
    t = re.sub(r"[?.!\s]+$", "", t)
    while True:
        cut = _TAIL.sub("", t)
        cut = _LEAD.sub("", cut, count=1) if _LEAD.match(cut) else cut
        if cut == t:
            return t
        t = cut


def _name(text: str) -> Optional[str]:
    skip = {*_DAYS, *_MONTHS, "today", "tomorrow", "tonight"}
    for m in re.finditer(r"(?i:\bmy name is|\bmy name's|\bi am|\bi'm|\bthis is|\bit's|\bunder(?: the name(?: of)?)?|"
                         r"\bin the name of|\bname(?: is)?|\bfrom|\bfor|\bsigned)[,:]? "
                         r"(?P<name>[A-Z][\w'-]+(?: [A-Z][\w'-]+){0,2})", text):
        words = m.group("name").split()
        while words and words[-1].lower() in skip:
            words.pop()
        if words and words[0].lower() not in skip:
            return " ".join(words)
    return None


_EMAIL = re.compile(r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+")
_PHONE = re.compile(r"(?:\b(?:phone|mobile|cell|telephone|tel)(?: number)?(?: is|:)? ?)(\+?\d[\d ()-]{5,16}\d)", re.I)
_TOPIC = re.compile(r"(?:^|[,;] ?|\band )(?:it's |it is )?about (?:the |my |a )?(?P<topic>[\w' -]{2,30}?)(?=[:,;]|$)", re.I)
_MESSAGE = re.compile(r"(?:\b(?:the |my )?message(?: is| says| reads| should say)?|\bsaying|\bsay|\bthat says|"
                      r"\bthis|\bthe following|\bthem)[,:]? +(?P<m>.+)$", re.I)


def _contact(rest: str) -> dict:
    """The slots of a contact form in what the person said after "tell the shop ...": name, email, phone, topic and
    the message (their own words, to the end)."""
    slots: dict = {}
    text = rest.strip()
    copy = re.search(r"[,;]? ?(?:and )?(?:copy me|send me a copy|cc me)(?: in)?$", text, re.I)
    if copy:
        text = text[:copy.start()].rstrip()
    if (m := _EMAIL.search(text)):
        slots["email"] = m.group()
    if (m := _PHONE.search(text)):
        slots["phone"] = m.group(1)
    if (name := _name(text)):
        slots["name"] = name
    message = None
    marked = re.search(r"\b(?:the |my )?message(?: is| says| reads| should say)?[,:]? +(?P<m>.+)$", text, re.I) \
        or re.search(r"(?:\bsaying|\bthat says|\bthis|\bthe following)[,:]? +(?P<m>.+)$", text, re.I) \
        or re.search(r":\s+(?P<m>[^:]+)$", text)
    if marked:
        message, head = marked.group("m"), text[:marked.start()]
    else:
        head, message = "", text
        # no marker: what is left when the clauses that named them are taken off the front
        lead = re.match(r"(?:(?:and |, ?)?(?:(?:that )?(?i:my name is|my name's|i am|i'm|this is|from) "
                        r"[A-Z][\w'-]+(?: [A-Z][\w'-]+){0,2}|(?:my )?email(?: address)?(?: is)? \S+@\S+|"
                        r"\S+@\S+))+[,;:]?\s*(?:and )?", message)
        if lead:
            head, message = message[:lead.end()], message[lead.end():]
    topic = _TOPIC.search(message or "") or _TOPIC.search(head)
    if topic:
        slots["topic"] = topic.group("topic").strip()
        if message and topic.re.search(message) and topic.end() >= len(message.rstrip()):
            message = message[:topic.start()]
    message = (message or "").strip(" ,;:")
    message = re.sub(r"^(?:that |and )", "", message)
    if len(message) >= 2 and not _EMAIL.fullmatch(message):
        slots["message"] = message
    return slots


def _booking(thing: str, rest: str) -> dict:
    slots: dict = {"thing": thing}
    num = r"\d{1,2}|" + "|".join(_NUM_WORDS)
    if (m := re.search(rf"\b(?:for|party of|table of|table for|of) (?P<n>{num})(?: people| persons| guests| of us|"
                       rf" adults| diners)?\b(?!\s*(?:am|pm|[:.]\d|o'clock))", rest, re.I)):
        slots["people"] = m.group("n")
    months = "|".join(_MONTHS)
    if (m := re.search(rf"\b(?P<d>(?:(?:next|this) )?(?:{'|'.join(_DAYS)})|tomorrow|today|tonight|"
                       rf"(?:the )?\d{{1,2}}(?:st|nd|rd|th)?(?: of)? (?:{months})|(?:{months}) \d{{1,2}}(?:st|nd|rd|th)?|"
                       rf"\d{{1,2}}/\d{{1,2}}(?:/\d{{2,4}})?|\d{{4}}-\d{{2}}-\d{{2}})\b", rest, re.I)):
        slots["date"] = m.group("d")
    for m in re.finditer(r"\b(?P<w>at|for|around|from) (?P<t>\d{1,2}(?:[:.]\d{2})?\s?(?:am|pm)|\d{1,2}[:.]\d{2}|noon|"
                         r"midday|\d{1,2}(?= ?o'clock)|\d{1,2}(?=\s*(?:$|,|\bon\b|\bunder\b|\bfor\b|\bin\b|"
                         r"\btomorrow\b|\btonight\b|\btoday\b)))", rest, re.I):
        bare = re.fullmatch(r"\d{1,2}", m.group("t")) is not None
        if bare and m.group("w").lower() != "at":
            continue  # "for 2" is how many, not when
        slots["time"] = m.group("t")
        break
    if (name := _name(rest)):
        slots["name"] = name
    if (m := _EMAIL.search(rest)):
        slots["email"] = m.group()
    if (m := _PHONE.search(rest)):
        slots["phone"] = m.group(1)
    return slots


def _missing(ask: Ask, sites: dict) -> Optional[str]:
    s = ask.slots
    if ask.job == "recheck":
        return None
    if ask.site is None:
        return "site"
    if ask.job == "parcel" and not s.get("number"):
        return "number"
    if ask.job == "search" and not s.get("query"):
        return "query"
    if ask.job == "contact" and not s.get("message"):
        return "message"
    if ask.job == "booking":
        for slot in ("date", "time"):
            if not s.get(slot):
                return slot
        if s.get("thing", "").lower() == "table" and not s.get("people"):
            return "people"
    return None


def read(text: str, sites: dict[str, list[str]]) -> Optional[Ask]:
    """The job this turn asks for, or None. `sites`: host -> the names the person calls it (act.site_names)."""
    if not text or len(text) > 600 or not sites:
        return None
    host, rest = _mention(" ".join(text.replace("\u2019", "'").split()), sites)
    t = _tidy(rest)
    for pattern, job, fixed in RULES:
        m = pattern.match(t)
        if not m:
            continue
        if host is None and job in NEEDS_SITE_NAMED:
            continue
        d = {k: v.strip() for k, v in m.groupdict().items() if v and v.strip()}
        slots = dict(fixed)
        if job == "hours":
            if "day" in d:
                slots["day"] = d["day"].lower()
            if "edge" in d:
                slots["edge"] = "open" if d["edge"].lower().startswith("open") and "until" not in d["edge"].lower() \
                    and "till" not in d["edge"].lower() else "close"
        elif job == "parcel":
            if "thing" not in d and "number" not in d:
                continue  # "where is the kettle shop" is not a parcel
            if "number" in d:
                slots["number"] = d["number"]
            if re.search(r"\b(?:arriv|when|due|get here|be here)", t, re.I):
                slots["wants"] = "arrival"
        elif job == "watch":
            if "thing" in d:
                if re.fullmatch(r"(?:site|it|this|that|them|the page|page)", d["thing"], re.I):
                    d.pop("thing")
                else:
                    slots["thing"] = d["thing"]
        elif job == "recheck":
            if "thing" in d and not re.fullmatch(r"(?:it|that|this|site|them)", d["thing"], re.I):
                slots["thing"] = d["thing"]
        elif job == "search":
            query = d.get("query", "").strip(" ,")
            if "query" in pattern.groupindex:
                if re.fullmatch(r"(?:site|it|them|there)?", query, re.I):
                    continue
                slots["query"] = query
        elif job == "contact":
            slots.update(_contact(d.get("rest", "")))
        elif job == "booking":
            slots.update(_booking(d["thing"], d.get("rest", "")))
        if host is None and job == "parcel" and "number" not in slots:
            continue  # "where is the box": with no site and no number it is not a parcel of theirs to trace
        if host is None and job == "booking" and not re.match(r"(?:book|reserve)\b", t, re.I):
            continue  # "I need a haircut" is talk; "book a table ..." with no site named is asked back
        if not re.search(r"\bsite\b", text, re.I) and any(
                re.search(r"\bsite\b", str(slots.get(k, "")), re.I) for k in ("query", "message", "thing", "name", "topic")):
            continue  # the site's name stood inside what they said ("look up the kettle shop returns policy")
        ask = Ask(job, host, slots)
        return replace(ask, missing=_missing(ask, sites))
    return None


def fill(ask: Ask, text: str, sites: dict[str, list[str]]) -> Optional[Ask]:
    """`ask` with its missing slot read from the person's answer, or None when the answer is not one."""
    reply = " ".join((text or "").replace("\u2019", "'").split()).strip()
    slot, slots, site = ask.missing, dict(ask.slots), ask.site
    if not reply or slot is None or len(reply) > 600:
        return None
    if slot == "site":
        site, _ = _mention(reply, sites)
        if site is None:
            return None
    elif slot == "number":
        m = re.fullmatch(rf"(?:(?:it's|it is|its|that's|the (?:tracking |order |reference )?(?:number|code|ref) is|"
                         rf"number|no\.?)[,:]? *)?#?({_CODE})[.!]?", reply, re.I)
        if not m:
            return None  # the number alone, or "it's <number>": any other turn is not the answer
        slots["number"] = m.group(1)
    elif slot in ("message", "query"):
        said = re.sub(r"^(?:say|tell them|write|search for|look for|the message is|message)[,:]? +", "", reply,
                      flags=re.I).strip(" .")
        if len(said) < 2:
            return None
        slots[slot] = said
    else:
        got = _booking(slots.get("thing", ""), " " + reply)
        if slot == "time" and "time" not in got:
            m = re.fullmatch(r"(?:at |around )?(\d{1,2}(?:[:.]\d{2})?\s?(?:am|pm)?|noon|midday)(?: o'clock)?[.!]?", reply,
                             re.I)
            if m:
                got["time"] = m.group(1)
        if slot == "people" and "people" not in got:
            m = re.fullmatch(r"(?:just |only )?(\d{1,2}|" + "|".join(_NUM_WORDS) + r")(?: people| of us| guests)?[.!]?",
                             reply, re.I)
            if m:
                got["people"] = m.group(1)
        if slot not in got:
            return None
        slots[slot] = got[slot]
    filled = Ask(ask.job, site, slots)
    return replace(filled, missing=_missing(filled, sites))
