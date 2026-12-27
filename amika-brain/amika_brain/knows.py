"""What she knows of them, by kind, read from what she keeps (memory-max, "knowledge, not sentences"): what they like and
don't, who their people are and the latest of each, their pets, their plans with the day, what they want to learn or do,
their work, where they live, and the rest a friend would know.

Nothing here is stored: each line is read from a fact she holds, and carries that fact's key, so Forget, Fix and a flagged
turn take the knowledge with the fact it came from. The line is their own words turned to them ("I love pistachio ice
cream." is "You love pistachio ice cream."): it says nothing they did not say, and guesses no he or she.

AmikaCore MemoryKnows.swift is the same, line for line; tools/memory_vectors.py records the shared cases (knows.json).
Made-up names only."""
from __future__ import annotations

import functools
import math
import re
from dataclasses import dataclass
from datetime import date, timedelta
from typing import Callable, Iterable, Optional

from . import memory as m

KINDS = ("person", "pet", "like", "dislike", "plan", "goal", "work", "home", "about")

_R = m._Rule
_I = re.I

# ------------------------------------------------------------------------------------------------ their words, to them
_YOU = {"i": "you", "i'm": "you're", "im": "you're", "i've": "you've", "ive": "you've", "i'll": "you'll", "i'd": "you'd", "me": "you",
        "my": "your", "mine": "yours", "myself": "yourself", "we": "you", "we're": "you're", "we've": "you've", "we'll": "you'll",
        "we'd": "you'd", "us": "you", "our": "your", "ours": "yours", "ourselves": "yourselves",
        "they": "you", "their": "your"}
_THEY = {"i": "they", "i'm": "they're", "im": "they're", "i've": "they've", "ive": "they've", "i'll": "they'll", "i'd": "they'd",
         "me": "them", "my": "their", "mine": "theirs", "myself": "themself", "we": "they", "we're": "they're", "we've": "they've",
         "we'll": "they'll", "we'd": "they'd", "us": "them", "our": "their", "ours": "theirs", "ourselves": "themselves"}
_YOU_OWN = {w: to for w, to in _YOU.items() if w not in ("they", "their")}
# The facts a rule wrote ("They live in Leith (they moved there)."): every other holds their own words
_BY_RULE = _R(r"^(?:name|home|birthday|work|favorite|named)\b", _I)
_AM_WAS = _R(r"\b(i(?:\s+(?:\w+ly|also|still|just|never|always))?)\s+(am|was)\b", _I)
_WAS_I = _R(r"\b(am|was)\s+i\b", _I)
_AND_I = _R(r"^((?:my|our)\s+(?:" + m._ROLE + "|" + m._RELATION + r"|mates?|friends?|kids?|parents|family|mum|mom|dad|gran|nan)(?:\s+(?-i:[A-Z])[a-z]+)?)\s+and\s+i\b(?!')", _I)
_ME_AND = _R(r"^(?:me|myself)\s+and\s+", _I)
_WORD = _R(r"[A-Za-z][A-Za-z']*")
_OPENING = _R(r"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so(?!\s+far\b)|and|but|ok(?:ay)?|well|right|anyway|also|actually|lol|haha+|hm+|u[mh]+|wow|yeah|yes|nah|no(?!\s+\w+[!.]*\W*$)|random(?=\s+but\b)|"
              r"honestly|seriously|alright|amika|btw|by\s+the\s+way|you\s+know|guess\s+what|fyi)\b[\s,.!:;-]*)+(?=\S)", _I)


# How people type: the marks and the "I" they leave out ("cant abide karaoke", "retired from the post office", "got a
# tortoise called Admiral") are put back before a line is read or shown. Only a word that can be nothing else is changed.
_TYPED = tuple((_R(p, _I), to) for p, to in (
    (r"\bwhos\b", "who's"), (r"\b(that|there|what|here)s\b(?=\s+\w)", r"\1's"), (r"\b(?:gotta)\b", "got to"), (r"\bw\s+(?=(?:my|the|a|our)\b)", "with "),
    (r"^(?:my\s+)?names\s+(?=\w)", "my name's "), (r"\b(her|his)\s+names\b(?=\s+\w)", r"\1 name's"), (r"^((?:the\s+|my\s+|our\s+)?(?:cat|dog|horse|parrot|rabbit|hamster))s\s+(?=(?:called|named)\b)", r"\1's "),
    (r"\bill\b(?=\s+(?:watch|eat|read|go|be|do|have|get|take|try|see|probably|never|always|just|drink|play|tell|give)\b)", "I'll"), (r"(?<=, )were\s+(?=\w+ing\b)", "we're "),
    (r"\b(my\s+(?:girlfriend|boyfriend|sister|brother|mum|mom|dad|wife|husband|partner|mate|friend|boss|son|daughter|nan|gran|cousin))s\s+(?=(?:family|mum|mom|dad|house|job|car|dog|cat|kids?|place|bloke|partner|new|old|wedding|got|getting|coming|having|moving|been|not|a|the|on|in)\b)", r"\1's "),
    (r"\brly\b", "really"), (r"\bb-?day\b", "birthday"), (r"^((?:(?:in|on|next|this)\s+[\w ]{2,14}?,?\s+)?)were\s+(?=\w+ing\b)", r"\1we're "),
    (r"\bim\b", "I'm"), (r"\bive\b", "I've"), (r"\b(ca|do|wo|did|is|was|does|have|has|could|would|should|are)nt\b", r"\1n't"),
    (r"\b(s?he)s\b(?=\s+\w)", r"\1's"), (r"\btheyre\b", "they're"), (r"\bwanna\b", "want to"), (r"\bgonna\b", "going to"),
    (r"\bfixing\s+to\b", "planning to"), (r"\btho\b", "though"), (r"\bn\b(?=\s+\w)", "and"),
    (r"\bits\s+(?=(?:a|an|the|in|on|at|so|really|been|called|not|my|just|all|got|for|like|only)\b)", "it's "),
    (r"\s*,?\s+(?:if\s+(?:i'?m\s+(?:being\s+)?honest|you\s+ask\s+me|you\s+can\s+believe\s+it|you\s+must\s+know|you\s+like|that\s+makes\s+sense|anything|i\s+may\s+say\s+so))\b", ""),
    (r"\b(birthday)s\s+(?=(?:in|on|the|next|this|tomorrow)\b)", r"\1's "),
    (r",\s*me\s+i\b", ", I"), (r"^((?:(?:i|we)\s+)?(?:love|like|hate|enjoy|can'?t\s+(?:stand|abide|bear))\s[^,.!?]*?\w)\s+me(?=[,.!]|$)", r"\1"),
    (r"\s*,\s*me(?=[.!]|$)", ""), (r"^me\s*,\s+(?=i\b)", "")))
_NO_I = tuple((_R(p, _I), to) for p, to in (
    (r"^(?=(?:been|got|gotten|always\s+wanted|(?:only\s+)?just\s+(?:been|got|started|moved|finished|bought))\s)(?!got\s+(?:any|you|it)\b)", "I've "),
    (r"^(?=(?:having|going|seeing|taking|moving|learning|saving|starting|working|training|trying|hoping|planning|allergic|vegetarian|vegan|"
     r"retired\s+now|not\s+(?:a\s+)?(?:big\s+|huge\s+)?(?:fan|keen|into|on)|obsessed|(?:really\s+)?into|terrified|still\s+\w+ing|(?:proper\s+|well\s+|totally\s+)?hooked\s+on|"
     r"teaching\s+myself|applying|studying|retiring|expecting|flying|heading|getting|doing|out\s+of\s+work|allowed|due|scared\s+of(?!.*\bbless\b))\b)", "I'm "),
    (r"^(?=(?:big|huge|massive|total)\s+fan\b)", "I'm a "), (r"^(?=fan\s+of\b)", "I'm a "),
    (r"^(?=(?:want\s+to|wanna|used\s+to\s+(?:be|love|like|hate|do|have|work|live|play|go)|cannot\s+(?:stand|abide|bear|eat|do)|can'?t\s+(?:be\s+doing|do|go|get|see)|(?:went|gone)\s+(?:right\s+)?off|gave\s+up|packed\s+(?:it\s+)?in|failed|rebooked|booked|turned\s+(?:vegetarian|vegan)|still\s+won'?t|"
     r"got\s+(?:diagnosed|made)|won'?t\s+(?:eat|touch)|do\s+(?:a|the|my))\b)", "I "),
    (r"^(?=(?:can'?t\s+(?:stand|abide|bear|eat|drink|wait|swim|drive)|don'?t\s+(?:like|eat|drink|smoke|drive)|(?:really\s+|absolutely\s+|just\s+)?(?:love(?!\s+(?:is|was|to\s+you)\b)|hate|prefer|enjoy|adore|loathe|retired|moved|quit|"
     r"started|finished|passed|bought|adopted|signed\s+up|grew\s+up|work|live|play|used\s+to))\s)", "I ")))


def _swap(rx: "m._Rule", to: str, text: str) -> str:
    """`rx` in `text` written as `to`, where \\1 is what its first group holds."""
    out, at = [], 0
    for found in rx.finditer(text):
        out += [text[at:found.start()], to.replace("\\1", found.group(1) or "") if "\\1" in to else to]
        at = found.end()
    return "".join(out) + text[at:]


def _written_out(text: str) -> str:
    for rx, to in _TYPED:
        text = _swap(rx, to, text)
    for rx, to in _NO_I:
        if rx.search(text):
            return to + text[:1].lower() + text[1:]
    return text


def _turned(text: str, table: dict[str, str]) -> str:
    text = _written_out(_OPENING.sub("", text).strip() or text.strip())
    if (found := _AND_I.search(text)):
        text = "I and " + found.group(1) + text[found.end():]
    elif (found := _ME_AND.search(text)):
        text = "I and " + text[found.end():]
    out, at = [], 0
    text = "".join(_were(text))
    for w in _WORD.finditer(text):
        to = table.get(m.straight(w.group(0)).lower())
        if to is None or (w.group(0) == "US") or (w.start() and text[w.start() - 1] in "'’"):
            continue
        out += [text[at:w.start()], to]
        at = w.end()
    text = ("".join(out) + text[at:]).strip()
    text = text[:1].upper() + text[1:]
    return text if text.endswith((".", "!", "?", "\"", "”")) else text + "."


def _were(text: str) -> list[str]:
    """ "I am" and "I was" as "I are" and "I were": you and they take one verb."""
    out, at = [], 0
    for found in _AM_WAS.finditer(text):
        out += [text[at:found.start(2)], "are" if found.group(2).lower() == "am" else "were"]
        at = found.end(2)
    return [*out, text[at:]]


def as_you(text: str, own: bool = False) -> str:
    """Their words, or a line kept of them ("They like jazz."), said to them: "You like jazz.". `own`: their own words,
    where "they" is somebody else ("they put me on days")."""
    return _turned(text, _YOU_OWN if own else _YOU)


def as_they(text: str) -> str:
    """Their words told of them, with no he or she guessed: "I love jazz" is "They love jazz."."""
    return _turned(text, _THEY)


# ------------------------------------------------------------------------------------------------ which kind it is
# Each is read on their words turned to them ("You love jazz."), one sentence at a time. Closed shapes: what none reads
# is no knowledge, and stays a note of the day.
_ADV = r"(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all|proper|right|dead|well|genuinely|completely|big|basically|pretty|much|lot|early|finally))*"
_DONT = r"(?:\s+(?:don'?t|do\s+not|can'?t|cannot|never|won'?t|didn'?t)(?:\s+(?:really|even|much))?)"
_YOU_ = r"\byou(?:\s+and\s+[^,.;]{2,40}?)?"
_DISLIKES = _R(_YOU_ + _ADV + r"(?:\s+(?:hate|dislike|detest|loathe|despise)\b(?!\s+(?:to\s+(?:say|ask|admit)|it(?!\s+when\s+\w)|that|this|him|her|them|you)\b)"
               r"|" + _DONT + r"\s+(?:like|love|enjoy|stand|bear|abide|fancy|care\s+for|get\s+on\s+with|eat|drink)\b(?!\s+(?:it|that|this|him|her|them|you|to\s+(?:say|be))\b))"
               r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:not" + _ADV + r"\s+(?:a\s+)?(?:(?:big|huge|great)\s+)?(?:fan\s+of|into|keen\s+on|fond\s+of)|sick\s+of|tired\s+of|scared\s+of|terrified\s+of|afraid\s+of|put\s+off\s+by)\b"
               r"|\byour\s+(?:least\s+favou?rite|worst\s+nightmare|pet\s+hate)\b|\b(?:makes?|made)\s+you\s+(?:gag|sick|heave|cringe|want\s+to\s+(?:scream|cry|heave))\b"
               r"|\b(?:drives?)\s+you\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)\b|\bnot\s+(?:a|your)\s+(?:(?:big|huge|great)\s+)?(?:fan\s+of|thing|cup\s+of\s+tea)\b"
               r"|\b(?:gives?)\s+you\s+the\s+(?:creeps|ick)\b|^hates?\b|^can'?t\s+stand\b|^not\s+(?:a\s+)?(?:big\s+)?(?:fan|keen)\b", _I)
# How people say it when they do not say "like": "it's ramen all the way for me", "nobody gets between me and a sausage
# roll", "crowds do my head in", "olives, no. just no"
_THING_ = r"(?!(?:it|that|this|he|she|they|you|there|what|who|which|life|today|work|everything|nothing|something|one|and|but|so)\b)[\w'-]+(?:\s+(?!(?:is|are|was|and|but|so)\b)[\w'-]+){0,5}?"
_DISLIKES_TOO = _R(r"\b(?:can'?t|cannot|can\s+not)\s+(?:be\s+doing\s+with|see\s+the\s+(?:appeal|point)\s+(?:of|in)|do\s+with|get\s+(?:on\s+with|into))\s+(?!(?:it|that|this|you|him|her|them)\b)\w"
                   r"|\byou\s+(?:don'?t|can'?t|cannot|never|won'?t)\s+(?:really\s+|ever\s+)?(?:do|touch|go\s+near)\s+(?!(?:it|that|this|much|anything|well|enough|so|what|any|the|my|your|a)\b)\w"
                   r"|\byou(?:'re|\s+are)" + _ADV + r"\s+not" + _ADV + r"\s+(?:on|(?:a|an)\s+(?!(?:bad|good|happy|kid|child)\b)(?:[\w-]+\s+){1,2}(?:person|man|woman|girl|guy|bloke|fan))\b"
                   r"|\b" + _THING_ + r"(?:'s|'re|\s+(?:is|are))" + _ADV + r"\s+(?:the\s+(?:actual\s+)?worst|your\s+(?:nemesis|idea\s+of\s+(?:hell|torture|a\s+nightmare))|rank|vile|minging|gross|overrated|not\s+for\s+you|torture\s+to\s+you)\b"
                   r"|\b(?:do|does|doing)\s+your\s+head\s+in\b|\b(?:do|does|did)\s+nothing\s+for\s+you\b|\byou\s+(?:can'?t|cannot)\s+stick\b|\b(?:give|gives)\s+you\s+the\s+(?:creeps|ick|shivers|willies|heebie\s?jeebies)\b|\bmakes?\s+you\s+(?:shake|ill|itch|shudder|queasy|want\s+to\s+\w+)\b"
                   r"|\byou(?:'d|\s+would)\s+rather\s+(?:[\w']+\s+){1,8}than\b|\bdon'?t\s+(?:talk\s+to|start|get)\s+you\s+(?:about|on|started\s+on)\s+\w|\bnever\s+again\b.*\bnever\b|\bnever\s+again\b\W*$"
                   r"|\benough\s+[\w-]+\s+for\s+(?:a|one)\s+lifetime\b|\b" + _THING_ + r"\s+you\s+find\s+(?:\w+ly\s+)?(?:terrible|awful|boring|dull|unbearable|tedious|exhausting|horrible)\b"
                   r"|\byou\s+find\s+" + _THING_ + r"\s+(?:\w+ly\s+)?(?:terrible|awful|boring|dull|unbearable|tedious|exhausting|horrible|disgusting)\b"
                   r"|^" + _THING_ + r"\s*,\s*(?:hate|can'?t\s+(?:stand|bear|abide)|despise|loathe)\s+(?:it|'?em|them)\b|^(?:never|no)\s+(?!(?:again|mind|idea|thanks|worries|way|problem|more|one|doubt|wonder|surprise|rush|need|clue|luck|sleep|time|money|been|had|did|once|space|lift|salt|sugar|regrets?|offen[cs]e|pressure|hurry|comment|kidding|joke|matter|biggie|fear|pain|rest|reply|answer|bother|change|news|point|excuses?)\b)[\w-]+\W*$"
                   r"|^[\w'-]+(?:\s+[\w'-]+)?\s*[,.:]\s*(?:no|nope|yuck|ew+|bleurgh|never|shudder)\b[^\w]*(?:just\s+no\b|thanks?\b|ta\b|never\b|$)|\b(?:especially|specially)\s*[.,]\s*shudder\b"
                   r"|\byou(?:'re|\s+are|'ve|\s+have)?" + _ADV + r"\s+(?:done\s+with|had\s+enough\s+of|(?:gave|given)\s+up\s+on)\s+(?!(?:it|that|this|you|him|her|them)\b)\w", _I)
_OFF_IT = _R(r"\byou(?:'ve)?" + _ADV + r"\s+(?:gone|went)\s+(?:right\s+|totally\s+|completely\s+)?off\s+your\s+\w|\bcan'?t\s+(?:even\s+)?(?:look\s+at|face|stomach)\s+(?!(?:it|that|this|him|her|them|you|work|today|tomorrow|the\s+day)\b)\w", _I)
_LIKES_TOO = _R(r"\byou(?:'re|\s+are)" + _ADV + r"\s+more\s+(?:of\s+)?(?:a|an)\s+(?!(?:morning|night)\b)[\w-]+(?:\s+[\w-]+)?\s+person\b|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:getting\s+into|taken\s+to|a\s+(?!(?:bad|good|happy|people|night|busy|grown)\b)(?:[\w-]+\s+){1,2}(?:person|bloke|guy|girl|man|gal|lad)\b|happiest\s+(?:when|with|in|on|at))\b"
                r"|\b(?:really|quite|properly)\s+taken\s+to\s+\w|\byou(?:'ve|\s+have)" + _ADV + r"\s+(?:taken\s+to|(?:grown|got|gotten)" + _ADV + r"\s+(?:fond|into|hooked|to\s+(?:like|love)))\b"
                r"|\b(?:is|are|'s|'re)" + _ADV + r"\s+(?:your\s+(?:(?:whole|entire)\s+)?(?:blood\s+type|personality|weakness|life|religion|love\s+language|timepass|obsession|comfort\s+\w+|happy\s+place|(?:\w+\s+)?favou?rites?))\b"
                r"|\b(?:love|adore)\s+(?:it|'?em|them)\b(?!\s+(?:when|if|that))|\ball\s+the\s+way\s+for\s+you\b|\b(?:could|can|will|would|'ll|'d)\s+(?:watch|eat|listen\s+to|read|drink|play|do|live\s+(?:on|off)|talk\s+about)\s+[^.;]{0,40}?\b(?:till|until|all\s+(?:day|night)|for\s+(?:ever|hours|days|every\s+meal)|forever|every\s+day|from\s+the\s+(?:tin|jar|tub|packet))\b"
                r"|\byou(?:'d|\s+would)\s+live\s+(?:on|off|in)\s+\w|\byou(?:'ll|\s+will)\s+(?:watch|eat|read|listen\s+to|drink)\s+any(?:thing)?\b"
                r"|\bbest\s+(?:bit|part|thing)\s+(?:of|about)\s+your\s+(?:day|week|month|year)\b|\bbest\s+[\w-]+(?:\s+[\w-]+)?\s+in\s+the\s+(?:whole\s+)?world\b|\b(?:nothing|not\s+much)\s+you\s+(?:like|love|enjoy)\s+(?:better|more)\b"
                r"|\bgive\s+you\s+[^.;?]{2,60}?\bany\s+day\b|\b(?:is|are|'s)\s+where\s+it'?s\s+at\b|\bnow\s+(?:that'?s|that\s+is)\s+the\s+one\b|^team\s+(?!(?:meeting|leader|work|building|call)\b)[\w-]+|\bcan'?t\s+get\s+enough\b"
                r"|\b(?:would|'d)\s+be\s+lost\s+without\b|\byou\s+(?:can'?t|cannot)\s+(?:start\s+(?:the|your)\s+(?:day|morning)|function|live|get\s+going)\s+without\b|\bwithout\s+(?:that|it)\s+your\s+head\b"
                r"|\byou\s+go\s+(?:mad|crazy|wild|nuts|weak)\s+for\b|\bnobody\s+gets\s+between\s+you\s+and\b|\bgets\s+you\s+every\s+time\b|\byou" + _ADV + r"\s+find\s+" + _THING_ + r"\s+(?:\w+ly\s+)?(?:soothing|relaxing|calming|fascinating|brilliant|therapeutic|satisfying|comforting|great|fun)\b"
                r"|\bthe\s+[\w-]+\s+you\s+go\s+for\b|\bconverted\s+you\s+(?:on|to)\b|\byou\s+wouldn'?t\s+(?:swap|change|trade)\s+(?:it|them)\b|^(?:proper(?:ly)?\s+|totally\s+)?(?:hooked|obsessed)\b|\byou\s+do\s+(?:love|like|enjoy)\s+(?:a|an|the|your)\b", _I)
_LIKES = _R(_YOU_ + r"(?:'ve)?" + _ADV + r"\s+(?:like(?!\s+(?:\d|one|two|three|four|five|six|ten|half|twice)\b)(?!\s+an?\s+(?:normal|real|proper|human|bear|child|kid|baby|king|queen|fool|idiot|grown)\b)|love|loved|enjoy|enjoyed|adore|prefer|dig|fancy|live\s+for|swear\s+by|get\s+a\s+kick\s+out\s+of|can'?t\s+get\s+enough\s+of|have\s+a\s+soft\s+spot\s+for|grew\s+to\s+love|got\s+into|gotten\s+into|have\s+got\s+into)\b"
            r"(?!\s+(?:it|that|this|him|her|them|you|the\s+(?:idea|sound|look)\s+of\s+(?:it|that|this)|your\s+(?:" + m._RELATION + r"|family|kids?|job))\b(?!\s+when))"
            r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:(?:a|an)\s+)?(?:(?:big|huge|massive|total|real|proper|lifelong|great)\s+)*(?:fan\s+of|into(?!\s+(?:the|work|a)\b)|keen\s+on|fond\s+of|obsessed\s+with|mad\s+(?:about|on|for)|crazy\s+about|passionate\s+about|hooked\s+on|addicted\s+to|partial\s+to|a?\s*sucker\s+for)\b"
            r"|\b[\w-]+(?:'s|'re|\s+is|\s+are)\s+your\s+(?:favou?rites?|thing|jam|passion|happy\s+place|guilty\s+pleasure)\b|\byour\s+(?:all[\s-]time\s+)?(?:favou?rites?|fave?|guilty\s+pleasure|happy\s+place|passion)\b"
            r"|\bnothing\s+beats\b|\b(?:makes?)\s+you\s+(?:so\s+|really\s+)?happy\b|\bcheers?\s+you\s+up\b|^(?:big|huge|massive|total)?\s*fan\s+of\b|^(?:love|loving|really\s+into|obsessed\s+with)\b", _I)
_SAID_THEY = re.compile(r"^They said they ")
_HOLLOW = _R(r"^you" + _ADV + r"\s+(?:bloody\s+|flipping\s+)?(?:love|like|hate|enjoy|want|need)\s+(?:it|them|that|this|him|her|one)\W*$|^you" + _ADV + r"\s+(?:(?:can'?t|cannot|never\s+could|don'?t|do\s+not|didn'?t)\s+)(?:stand|bear|abide|like|enjoy|do|eat|drink)\s+(?:it|them|that|this|him|her|those|these)(?:,?\s+(?:never|not|at\s+all|ever|could|did|have|will|either|really|personally|sorry|though))*\W*$"
             r"|^you" + _ADV + r"\s+(?:love|like|hate|enjoy|adore)\s+(?:it|them|that|those|these)\s*,\s+(?!.*\b(?:your|you|when|especially)\b)", _I)  # it says of nothing what they like
_LIKES_NOW = _R(r"\S.{5,}\byou" + _ADV + r"\s+(?:like|love|enjoy|don'?t\s+mind)\s+(?:it|them)\s+(?:now|these\s+days|after\s+all)\b"
                r"|\byou" + _ADV + r"\s+(?:like|love|enjoy)\s+(?!(?:it|them|that|this)\b)(?:[\w'-]+\s+){1,3}(?:now|these\s+days|after\s+all)\b", _I)
# A kind of thing with no "the" or "your" before it, spoken well or ill of: "Crowds are exhausting", "camping is the best"
_KINDS_OF = (r"^(?!(?:the|your|his|her|this|these|those|some|all|no|things|days|mornings|evenings|nights|weekends|\w*days|kids|parents|friends|people|you|working|being|getting|feeling|everything|nothing|something|anything|having|going)\b)"
             r"(?:[\w'-]+\s+){0,2}?(?:[\w-]+(?<!s)s\s+are|[\w-]+ing(?:\s+[\w-]+)?\s+is)" + _ADV + r"\s+(?:the\s+|such\s+(?:a\s+|an\s+)?|so\s+|very\s+|super\s+)*")
_GOOD_KIND = _R(_KINDS_OF + r"(?:best|amazing|brilliant|lovely|great|awesome|unreal|gorgeous|magic|wonderful|delicious|lush|class|underrated|fascinating|beautiful|unbeatable|everything|fun|relaxing|calming)\b"
                r"|\b(?:there'?s\s+)?nothing\s+(?:quite\s+)?like\s+(?:a|an)\s+\w|\b(?:can'?t|cannot)\s+(?:beat|go\s+wrong\s+with)\s+(?!(?:it|that|this|you|them|him|her)\b)\w|\byou" + _ADV + r"\s+look\s+forward\s+to\s+(?:your|a|the)\b.*\b(?:every|each|all)\b"
                r"|\b(?:relaxes\s+you|calms\s+you(?:\s+down)?|makes\s+your\s+(?:day|week)|cheers\s+you\s+up|keeps\s+you\s+sane)\b|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:in\s+love\s+with|crazy\s+for)\s+(?!(?:him|her|them|someone|you)\b)\w", _I)
_BAD_KIND = _R(_KINDS_OF + r"(?:worst|awful|terrible|horrible|disgusting|boring|exhausting|pointless|evil|gross|creepy|annoying|unbearable|dull|stressful|not\s+your\s+\w+)\b"
               r"|\b(?:freaks?|stresses?|creeps?|grosses?)\s+you\s+out\b|\b(?:winds?|messes)\s+you\s+up\b|\b(?:gets?|getting)\s+on\s+your\s+(?:nerves|wick|last\s+nerve)\b|\b(?:bores?|annoys?|irritates?|terrif(?:y|ies)|scares?)\s+you\b|\b(?:puts?)\s+you\s+off\b"
               r"|\byou(?:'ve)?" + _ADV + r"\s+(?:avoid|dread)\s+(?!(?:it|that|this|him|her|them)\b)\w|\byou\s+(?:don'?t|can'?t)\s+(?:get|see|understand)\s+(?:the\s+(?:fuss|hype|point)|what\s+(?:people|everyone))\b", _I)
_IF_THEYD_LET = _R(r"\b(?:if\s+(?:they|you|someone|anyone)(?:'d|\s+would)?\s+(?:let|allowed)\s+you|no\s+idea\s+what\s+that\s+says\s+about\s+you)\b", _I)
_WOULD = _R(r"\byou(?:'d|\s+would)" + _ADV + r"\s+(?:like|love|prefer|hate|adore|enjoy|fancy|appreciate|(?:kill|die|murder|go)\s+for|murder|dread|detest|loathe)\b", _I)
_TRIVIAL = (r"(?:go\s+(?:to\s+(?:bed|sleep)|home|back|out|now)|sleep|cry|scream|know|see\s+(?:it|that|you|if)|talk|chat|eat|have\s+(?:a\s+)?(?:nap|bath|shower|drink|coffee|tea|lunch|dinner|chat|look)|be\s+(?:alone|left|honest|sick)|"
            r"say|ask|tell|hear|die|disappear|hide|curl|lie\s+down|sit|stay\s+(?:in|home)|leave|get\s+(?:up|out|home|back|some\s+sleep)|do\s+(?:it|that|this|nothing|anything|something)|make\s+sure|order|watch|check|call|text|thank|apologi[sz]e|"
            r"believe|think|punch|throw|give\s+up|end|hurt|kill|stop\s+(?:talking|thinking|feeling|being))\b")
_WANTS = _R(r"(?:" + _YOU_ + _ADV + r"\s+(?:want|hope|plan|intend|mean|aim|need|have\s+(?:always\s+)?wanted|always\s+wanted)\s+to(?:\s+be\s+able\s+to)?"
            r"|\byou(?:'ve|\s+have)" + _ADV + r"\s+(?:always\s+)?(?:wanted|decided|promised\s+yourself|resolved|vowed)\s+to"
            r"|\byou(?:'d|\s+would)" + _ADV + r"\s+(?:love|like)\s+to|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:hoping|planning|aiming|trying|determined|dying|saving\s+up|looking|learning(?:\s+how)?)\s+to"
            r"|\byour\s+(?:(?:big|main|new|life'?s?)\s+)?(?:dream|goal|aim|plan|ambition|resolution|new\s+year'?s\s+resolution)\s+is(?:\s+to)?"
            r"|\bone\s+day\s+you(?:'ll|'d|\s+will|\s+want\s+to|\s+hope\s+to)?" + _ADV + r")\s+(?!" + _TRIVIAL + r")\w+", _I)
_WORKING_ON = _R(r"\byou(?:'re|\s+are|'ve\s+been|\s+have\s+been|'ve\s+(?:just\s+)?(?:started|begun|signed\s+up)|\s+(?:just\s+)?(?:started|began|signed\s+up))" + _ADV
                 + r"\s+(?:learning|teaching\s+yourself|training\s+(?:for|to)|practi[sc]ing|saving(?:\s+up)?(?:\s+for|\s+to)|working\s+(?:on|towards?)|cutting\s+(?:down|back|out)|giving\s+up|quitting|packing\s+in|"
                 r"revising\s+for|trying\s+for|going\s+to\s+(?:learn|start|try|quit|stop|give\s+up|write|build|run|teach)|for\s+(?:a|the|an))\b"
                 r"|\byou\s+keep\s+meaning\s+to\b|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:thinking|dreaming)\s+(?:of|about)\s+(?!(?:being|going\s+(?:home|out|to\s+bed)|having|leaving)\b)\w+ing\b|\byou(?:'ve)?" + _ADV + r"\s+(?:started|begun|began)\s+(?!(?:feeling|getting|crying|being|having|thinking|working|raining)\b)\w+ing\b|\byou\s+need\s+to\s+(?:start|stop|get\s+better|cut|practi[sc]e|finish)\b|\byou" + _ADV + r"\s+want\s+(?:your\s+own|a|an)\b.*\b(?:one\s+day|some\s?day|this\s+year|before\s+you)\b"
                 r"|\bapplying\s+(?:for|to)\b|\byou(?:'ve|\s+have|'re)?" + _ADV + r"\s+(?:taken|took|taking)\s+up\s+(?!(?:space|time|too|the\s+whole)\b)\w|\bthe\s+(?:aim|goal|plan|dream|target)\s+is\b|\ball\s+you(?:'re|\s+are)\s+after\b|\bthis\s+is\s+the\s+dream\b|\b(?:promised|told)\s+yourself\b|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:(?:having|giving\s+it)\s+a\s+(?:crack|go|bash)\s+at|applying\s+(?:for|to)|not\s+(?:resting|stopping)\s+(?:till?|until)|thinking\s+of\s+(?:learning|starting|becoming))\b"
                 r"|\bgoing\s+to\s+get\s+through\b|\b(?:stone|pounds|kilos|kg|lbs?)\s+to\s+lose\b|\b(?:is|are)\s+next\b.*\btill?\b|\b(?:one\s+thing|what)\s+you\s+want\s+(?:done|to\s+\w+)\b"
                 r"|\byou(?:'ve|\s+have)?" + _ADV + r"\s+(?:quit|given\s+up|gave\s+up|stopped)\s+(?:smoking|drinking|vaping|sugar|alcohol|coffee|caffeine|meat|gambling)\b"
                 r"|\byou(?:'re|\s+are)" + _ADV + r"\s+doing\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,2}(?:marathon|triathlon|10k|5k|half|course|challenge|climb|swim|ride)\b"
                 r"|\byou\s+(?:need|have)\s+to\s+(?:save|learn|get\s+fit|lose\s+weight)\b", _I)
_JOBS = ("accountant actor actress analyst architect artist baker barber barista bartender bricklayer builder butcher carer carpenter "
         "cashier chef cleaner coach consultant cook copywriter courier dentist designer developer doctor driver editor electrician "
         "engineer farmer firefighter florist gardener hairdresser illustrator joiner journalist judge lawyer lecturer librarian "
         "lifeguard manager mechanic midwife miner musician nanny nurse optician painter paramedic pharmacist photographer "
         "physio physiotherapist pilot plasterer plumber postie postman potter programmer psychologist receptionist reporter "
         "researcher roofer sailor scientist secretary solicitor student surgeon surveyor tailor teacher technician therapist "
         "translator tutor vet waiter waitress welder writer")
_WORKS = _R(r"\byou(?:'ve|'re|\s+have|\s+are)?" + _ADV + r"\s+(?:work(?:ed|ing)?\s+(?:as|at|in|for|on|with|from|nights|days|shifts|part|full|freelance)\b(?!\s+(?:it|this|that|your|the\s+(?:garden|house|car))\b)"
            r"|teach\b(?!\s+yourself)|studying\b|study\b|training\s+(?:as|to\s+be)\b|retired\b|self[\s-]employed\b|unemployed\b|between\s+jobs\b|freelanc\w+\b|run\s+(?:a|an|the|your\s+own)\s+(?:[\w-]+\s+){0,3}(?:shop|business|company|caf[eé]|bakery|studio|farm|pub|salon|restaurant|team|stall|firm)\b"
            r"|(?:drive|drove)\s+(?:a\s+|the\s+)?(?:\w+\s+)?(?:bus(?:es)?|taxi|cab|lorry|lorries|van|trucks?|train|trams?)\b)"
            r"|\byou(?:'re|\s+are|\s+were|'ve\s+been)" + _ADV + r"\s+(?:(?:a|an|the)\s+)?(?:[\w-]+\s+){0,2}(?:" + "|".join(_JOBS.split()) + r")\b(?!\s+(?:of|for\s+punishment))"
            r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:a|an|the)\s+(?:[\w-]+\s+){1,3}(?:at|for)\s+(?:the|a|an|(?-i:[A-Z]))"
            r"|\byour\s+(?:(?:new|old|day|current|last)\s+)?(?:job|work|boss|shifts?|degree|course|career|office|business|company)\b(?=.*\b(?:is|are|'s|at|in|starts?|called)\b)|\bstart(?:ing|ed)?\s+(?:a|your|the)\s+new\s+job\b|\bgot\s+(?:a|the)\s+(?:new\s+)?job\b"
            r"|\bon\s+(?:the\s+)?(?:(?:day|night|early|late|\w+)\s+)?(?:shifts?|tills?|wards?|rota|placement|checkouts?|night\s?shifts?|nights|days\s+since)\b|\bput\s+you\s+on\s+(?:days|nights|earl(?:y|ies)|lates?)\b|\bout\s+of\s+work\b"
            r"|\byou\s+(?:do|did)\s+(?:[\w-]+\s+){1,3}(?:for|at)\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,3}(?:company|firm|school|hospital|council|shop|factory|charity|hotel|bank)\b|\byear\s+of\s+(?:a|an|your|my)\s+(?:[\w-]+\s+){0,3}(?:degree|course|apprenticeship|phd|masters?|training)\b"
            r"|\bas\s+a\s+(?:[\w-]+\s+)?(?:" + "|".join(_JOBS.split()) + r"|postman)\b"
            r"|\bfor\s+your\s+(?:masters?|degree|phd|apprenticeship|studies|residency|internship)\b|\bmade\s+you\s+(?:permanent|redundant|manager|partner|supervisor|team\s+leader)\b|\byears\s+(?:of|in|on|as)\s+(?:a\s+|the\s+)?[\w-]+(?:\s+(?:fitting|driving|teaching|nursing|building|cleaning))\b|\b(?:warehouse|factory|shop|office|plant|cannery|branch|restaurant|site)\s+(?:is|has|'s)\s+(?:shutting|closing|shut|closed)\b"
            r"|\b(?:the\s+)?(?:garage|shop|business|caf[eé]|salon|bakery|pub|stall)\s+is\s+(?:yours|all\s+yours)\b|\byou\s+start(?:ed)?\s+(?:at|as)\s+(?:a|the)\b(?!\s+(?:new\s+)?(?:gym|class))"
            r"|\byou(?:'re|\s+are|\s+were)" + _ADV + r"\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,2}?(?!(?:number|corner|quarter|summer|winter|sister|brother|mother|father|daughter|stranger|loser|member|monster|bother|lover|believer|beginner|sufferer|survivor|runner|swimmer|walker|sleeper|eater|drinker|reader|gamer|smoker|listener|worrier|newcomer|teenager|pensioner|owner|other|over|under|after|later|never|better|bigger|human|woman|german|roman|for|or|nor|hoarder|outsider|foreigner|goner|talker|joiner-in|twitcher)\b)[\w-]{2,}(?:er|or|ist|eer|ician|arian|smith|wright|(?<!wo)man|keeper)\b(?!\s+(?:of|than|person|fan|in\s+the\s+making))"
            r"|\bgot\s+(?:promoted|laid\s+off|made\s+redundant|fired|sacked)\b", _I)
_OF_ITSELF = _R(r"\b(?:warehouse|factory|shop|office|plant|cannery|branch|restaurant|site)\s+(?:is|has|'s)\s+(?:shutting|closing|shut|closed)\b|^\d+[a-z]?\s+(?-i:[A-Z])[a-z]+\s+(?-i:[A-Z])|\bit'?s\s+a\s+(?:studio|bedsit|houseboat|bungalow)\b", _I)
_LIVES = _R(r"\byou(?:'ve|\s+have|'re|\s+are)?" + _ADV + r"\s+(?:shar(?:e|ing)|rent(?:ing)?|bought|got|found|have|own|buying|getting)\s+(?:a|an|the|your|your\s+own)\s+(?:[\w-]+\s+){0,3}?(?:house|flat|apartment|studio|place|cottage|bungalow|room|bedsit|houseboat|farm)\b"
            r"|\byou(?:'ve|'re|\s+have|\s+are)?" + _ADV + r"\s+(?:live|living|moved|moving|move|come\s+from|from|based|grew\s+up|were\s+born|born)\b(?:\s+(?:house|here|out))?\s*(?:in|to|from|at|near|on|with|by|into|just)?\b"
            r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:out\s+)?in\s+(?:the\s+sticks|the\s+country(?:side)?|town|(?-i:[A-Z][a-z]+))\b(?!\s+(?:for|on|until|till|this|next|today|tomorrow))|\bgot\s+(?:the|your|our)\s+keys\b(?!\s+(?:to\s+(?:the|your)\s+(?:car|office|van)))|\bsigned\s+for\s+(?:a|the)\s+(?:new\s+)?(?:place|flat|house|apartment)\b"
            r"|\bsold\s+(?:the|your)\s+(?:house|farm|flat|bungalow|apartment)\b|^\d+[a-z]?\s+(?-i:[A-Z][a-z]+\s+(?:[A-Z][a-z]+\s+)?)(?:close|road|street|avenue|lane|drive|terrace|crescent|gardens|court|way|row|place)\b|\bfirst\s+(?:house|home|flat|place)\b.*\bowned\b|\bit'?s\s+a\s+(?:studio|bedsit|houseboat|bungalow|one\s+bed\w*|two\s+bed\w*)\b|\bfrom\s+your\s+(?:place|window|balcony|garden)\b"
            r"|\byou(?:'ve|\s+have)?" + _ADV + r"\s+(?:got|have|bought)\s+(?:a|an)\s+(?:[\w-]+\s+){0,2}(?:allotment|garden|boat|caravan|balcony|narrowboat|yard|day\s+sailer)\b|\bmoored\s+(?:up\s+)?(?:at|near|by|in|on)\b"
            r"|\byou\s+rent\b|\byour\s+(?:(?:new|old|little|tiny)\s+)?(?:flat|house|home|apartment|place|hometown|cottage|street|road|village|town|city|address)\s*(?:'s|is|are|has)\b", _I)
_PETS = r"dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|beagles?|poodles?|whippets?|retrievers?|(?:chocolate|black|golden)\s+labs?|lurchers?|dachshunds?|sausage\s+dogs?|pugs?|huskies|husky|corgis?|dalmatians?|chooks?|rats?|african\s+grey|cockapoos?|labradoodles?|staff(?:y|ies)|ponies|donkeys?|alpacas?|tarantulas?|hedgehogs?|axolotls?|chinchillas?|terrapins?|koi|cockapoos?|pets?"
_PET = _R(r"\byour\s+(?:[\w-]+\s+){0,3}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|tree))|\byou've\s+(?:a|an|one|two|three|four|five|six|\d+|some)\s+(?:[\w-]+\s+){0,3}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|costume))|\byou(?:'ve|\s+have|'re|\s+are)?" + _ADV
          + r"\s+(?:got|have|had|own|keep|adopted|adopting|rescued|picked\s+up|bought|getting|get|brought\s+home|foster(?:ed|ing)?)\s+(?:[\w,'-]+\s+){0,5}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|costume))", _I)
_OF_YOU_TOO = _R(r"\byou(?:'re|'ve|\s+(?:are|have|were|get|don'?t|can'?t|turn\w*))\b|\byour\s+(?:name|birthday)\b|\bcalls?\s+you\b", _I)
_THE_PET = _R(r"^(?:and\s+|so\s+)?(?:the|shop)\s+(?:shop\s+|old\s+)?(?:" + _PETS + r")(?:'s|'ve|\s+(?:has|have|had|is|are|keeps?|escaped|came|ate|won'?t|got))\b|^(?:" + _PETS + r")(?:'s)\s+(?:called|named|\w+ing)\b|^the\s+(?:" + _PETS + r")\s+not\b", _I)
_A_BREED = _R(r"\b(?:he|she)(?:'s|\s+(?:is|was))\s+(?:a|an)\s+(?:[\w-]+\s+){0,2}?(?:" + _PETS + r")\b|\blost\s+(?-i:[A-Z])[a-z]+\b.*\b(?:" + _PETS + r")\b", _I)
_ANY_NAME = _R(r"(?<=[\w,'] )((?-i:[A-Z])[a-z]{2,})\b")
_OPENS_NAMED = _R(r"^((?-i:[A-Z])[\w'-]+(?:\s+(?-i:[A-Z])[\w'-]+)?)\s*(?:,\s*(?=(?:he|she|they|found|missing|aged?|\d|who|the)\b|he'?s|she'?s)|\.\s*(?=he|she)|\s+(?=(?:who|from\s+(?:work|school|church|next\s+door|the\s+\w+))\b)|\s+can\s+do\s+a\b|\s+is\s+the\b|\.$)", _I)
_OTHER_ONE = _R(r"^(?:your\s+other\s+one|name\s+of)\b", _I)
_PET_NAMES = _R(r"\b(?:called|named|name\s+is|name's|name\s+of)\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)"
                r"|\b(?:" + _PETS + r")\b(?:\s+is|,|:|\s+-)?\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)"
                r"|^((?-i:[A-Z])[\w'-]+)\s+(?:is\s+)?your\s+(?:[\w-]+\s+){0,2}(?:" + _PETS + r")\b", _I)
_SOON = _R(r"\b(?:in|this|next|over|for|early|late|by)\s+(?:the\s+)?(?:early\s+|late\s+)?(?:january|february|march|april|may|june|july|august|september|october|november|december|spring|summer|autumn|winter|new\s+year|week|month|year|weekend|christmas|easter|term|half\s+term)\b"
           r"|\bin\s+(?:a|\d+|two|three|four|five|six|seven|a\s+few|a\s+couple\s+of)\s+(?:days?|weeks?|months?)\b", _I)
_DAYS = _R(r"\b\d{1,2}(?:st|nd|rd|th)?\s*(?:to|-|till?|until)\s+(?:the\s+)?\d{1,2}(?:st|nd|rd|th)\b", _I)
_INSTEAD = _R(r"\byou're\s+(?:doing|going|having|meeting|seeing|visiting|flying|driving|staying)\b.*\binstead\b", _I)
_THE_NTH = _R(r"\b(?:the|on)\s+\d{1,2}(?:st|nd|rd|th)\b|\b\d{1,2}(?:st|nd|rd|th)\s+to\s+the\b|\b(?:on|til|till|by|this|next|date|gig|party|match|interview|exam|appointment|start)\s+(?:mon|tues?|weds?|thurs?|fri|sat|sun)\b|\bin\s+(?:jan|feb|mar|apr|aug|sept?|oct|nov|dec)\b", _I)
_AHEAD = _R(r"\b(?:date|flight|interviews?|appointment|exam|party|wedding|gig|match|booked|rebooked|start|begin|retiring|opening|putting|keys|off\s+to|flying|travelling|traveling|getting|having|have|got|moving|starting|start|visiting|coming|comes|doing|running|seeing|meeting|will|'ll|due|booked|planned|is\s+on|are\s+on|you're\s+\w+ing|expecting|hosting|taking|sitting|joining|leaving|\w+ing)\b", _I)
_GONE = _R(r"\b(?:yesterday|last\s+(?:night|week|month|year|summer|winter|spring|autumn|weekend|time)|ago|used\s+to|back\s+in|was|were|went|had|did|died|passed\s+away|came|started|made|adopted|(?:you|they)\s+lost)\b", _I)
_HABIT = _R(r"\byou(?:'re|\s+are)?" + _ADV + r"(?:\s+(?:usually|often|mostly|sometimes|normally))?\s+(?:play|sing|collect|keep|swim|cycle|walk|bake|cook|paint|draw|knit|sew|crochet|garden|fish|climb|dance|volunteer|coach|hike|surf|ski|skate|"
            r"box|row|sail|brew|write|act|juggle|restore|build|make|grow|do\s+(?:yoga|pilates|karate|judo|crosswords|pottery|improv|photography)|go\s+(?:for\s+(?:a|my)\s+(?:\w+\s+)?(?:run|walk|swim|jog|ride)|running|swimming|climbing|dancing|fishing|to\s+(?:the\s+gym|church|choir|yoga|mosque|temple)))\b(?!\s+(?:sure|it|that|this|sense|me)\b)"
            r"|\byou(?:'ve\s+been|\s+have\s+been)\s+(?:running|swimming|cycling|walking|painting|playing|doing|going\s+to)\b", _I)
_EVERY = _R(r"^you\b.*\b(?:every|most|each)\s+(?:single\s+)?(?:morning|night|evening|day|week|weekend|month|(?:mon|tues|wednes|thurs|fri|satur|sun)day)s?\b", _I)
_NAME_OR_BIRTHDAY = _R(r"^your\s+name(?:\s+is|'s)\b|\b(?:calls?|call)\s+you\s+(?-i:[A-Z])[a-z]+|^yourself\s+(?-i:[A-Z])[a-z]+|\b\d{2}\s+years\s+of\s+age\b|\bat\s+[1-9]\d(?=\W*$)|\byou(?:'re|\s+are)\s+(?:\w+ty|\w+teen)(?:[\s-]\w+)?\s+years\s+old\b|"
                       r"\byour\s+birthday\b|(?<!before\s)(?<!until\s)(?<!when\s)(?<!till\s)\byou\s+turn(?:ed)?\s+(?:\d+|\w+teen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)\b|(?<!before\s)(?<!until\s)(?<!when\s)(?<!till\s)\byou'?(?:re|ll\s+be|\s+are|\s+will\s+be)\s+(?:\d{2}|(?:twenty|thirty|forty|fifty|sixty|seventy|eighty)(?:[\s-]\w+)?)(?:\s+(?:years\s+old|now|on|in|this|next|tomorrow))?(?:\W*$|,|\s+and\b)", _I)
_HEALTH = _R(r"\b(?:allerg\w*|(?-i:MS|ME|IBS|COPD|PCOS|OCD|PTSD)|blood\s+pressure\s+(?:pills?|tablets?|medication)|ramadan|intoleran\w*|vegetarian|vegan|pescatarian|eat(?:ing)?\s+meat|coeliac|celiac|diabet\w*|chemo\w*|radiotherapy|dialysis|tinnitus|eczema|psoriasis|hay\s?fever|scoliosis|stammer|stutter|hip\s+replacement|knee\s+replacement|asthma\w*|epilep\w*|migraines?|dyslexi\w*|adhd|autis\w*|low\s+iron|an(?:a)?emi[ac]|high\s+blood\s+pressure|cholesterol|sober|teetotal|insomnia\w*|arthriti\w*|dairy[\s-]free|gluten[\s-]free|colou?r[\s-]blind|left[\s-]handed|deaf|wear\s+(?:glasses|hearing\s+aids?)|you\s+don'?t\s+(?:drink|smoke|vape|drive))\b", _I)
_HURTS = _R(r"\byour\s+(?:\w+\s+)?(?:knees?|back|hips?|shoulders?|heart|ankles?|wrists?|eyes(?:ight)?|hearing)(?:'s|'re|\s+(?:is|are))\s+(?:\w+\s+)?(?:shot|bad|arthrit\w*|knackered|dodgy|going|failing|weak)\b|\byou" + _ADV + r"\s+(?:failed|passed)\s+(?:your|the)\s|\byour\s+(?:\w+\s+)?(?:knees?|hips?|shoulders?|heart\s+valve)(?:'s|\s+(?:has|have|was|were|got))\s+(?:been\s+)?replaced\b|^(?:high\s+|low\s+)blood\s+pressure\b|\btablets?\s+every\b|\breplacement\s+on\s+the\b"
            r"|\byou(?:'ve|\s+have)?" + _ADV + r"\s+never\s+been\s+(?:on|to|abroad)\b|\bnever\s+been\s+on\s+(?:a|an)\b|\byou\s+(?:can'?t|cannot|never\s+could)\s+sleep\s+(?:without|with|in|on|unless)\b|\byou\s+(?:sleep|get\s+up|wake\s+up|go\s+to\s+bed)\s+(?:till?|until|at|around|like)\b|\bsober\b|\boff\s+the\s+(?:drink|booze|fags|cigarettes|weed)\b|\bthe\s+divorce\b", _I)
_FRIENDLESS = _R(r"\byou(?:\s+(?:don'?t|do\s+not|haven'?t|never))(?:\s+(?:really|even|actually))?\s+(?:have|had|got)\s+(?:any\s+|many\s+|much\s+|a\s+)?(?:friends?|family|siblings|brothers|sisters|kids|children|pets|partner|car|licen[cs]e)\b", _I)
_ANOTHERS_HEALTH = _R(r"\b(?:he|she|they)(?:'s|'re|\s+(?:is|are|has|have|was))\s+(?:(?:a|an|also|really|very|now|been)\s+)*[\w-]+", _I)
_HE_OPENS = _R(r"^(?:and\s+|but\s+)?(?:she|he)(?=\s|'s\b|'ll\b|'d\b)", _I)
_THEY_OPEN = _R(r"^(?:and\s+|but\s+)?(?:she|he|they|her|his|their|it|its)(?:'s|'re|'ve|'ll|'d)?\b", _I)
_MOOD = _R(r"\byou(?:'re|\s+are|\s+feel|\s+felt|\s+were)" + _ADV + r"\s+(?:nervous|worried|scared|sad|happy|tired|stressed|excited|anxious|lonely|angry|upset|proud|exhausted|knackered|bored|fine|ok(?:ay)?|good|great|down|low|sick|ill|hungry|cold|hot|late|busy)\b", _I)
_YOUR_SOMEONE = _R(r"\byour\s+(?:(?:little|big|older|younger|elder|old|new|lovely|best|ex|late|twin|great|dear|good|oldest|closest)\s+)*(" + m._ROLE + r"|" + m._RELATION
                   + r"|hubby|missus|other\s+half|housemate|co-?worker|bloke|fella|mam|nani|granddaughter|grandson|tutor|grandad|granddad|gran|nan|nana|grandma|grandpa|mum|mom|dad|mate|kids?|children|parents|family)\b(?:'s)?(?:,)?(?:\s+((?-i:(?:Mr|Mrs|Ms|Dr|Miss)\.?\s+)?(?-i:[A-Z])[a-z][\w-]*))?", _I)
_FOLK = _R(r"\byou(?:'ve|\s+have)(?:\s+(?:only|also|just|got))*\s+(?:\d+|a|an|one|two|three|four|five|six|seven|eight|no|twin)\s+(?:[\w-]+\s+){0,3}?(?:little\s+ones|kids?|children|child|sons?|daughters?|brothers?|sisters?|siblings?|grandkids?|grandchildren|grandsons?|granddaughters?|step\w+|boys|girls|twins|nephews?|nieces?|cousins?)\b", _I)
# "I'm a morning person", "I'm an only child": what they are, when no other kind has it
_YOU_ARE_ONE = _R(r"^you(?:'re|\s+are|\s+were)" + _ADV + r"\s+(?:a|an)\s+(?!(?:bit|little|mess|wreck|state|idiot|fool|disaster|genius|star|zombie|failure|lot|few|couple|bad|terrible|horrible|good|great|nice|lucky|happy|sad)\b)(?!.*\b(?:today|tonight|right\s+now|at\s+the\s+moment|this\s+(?:morning|week|evening)|if)\b)\w", _I)
_LONG_SINCE = _R(r"\byou\b.*\b(?:for\s+(?:about\s+|nearly\s+|over\s+)?(?:\w+\s+){0,2}years|years\s+ago|since\s+(?:19|20)\d\d|since\s+you\s+were|when\s+you\s+were\s+(?:a\s+(?:kid|child|boy|girl|teenager)|little|young|\w+))\b|^you(?:'ve|\s+have)?\s+(?:always|never)\s+(?:been|had|learn\w+|could|liked)\b", _I)
_YOU_OPEN = _R(r"^you\b", _I)
# "my lad Caspian", "my old teacher Ivo": whoever a name follows straight after what they are to them
_YOUR_NAMED = _R(r"\byour\s+(?:[a-z][\w-]*\s+){0,2}?(?!(?:is|are|was|name|car|van|bike|boat|truck|local|house|flat|phone|laptop|band|team|school|company|street|road|village|town|city|shop|favou?rite|last|first|next|new|old|usual|at|on|in|of|to|for|from|with|by|and|or|but|as|than|like|only|second|third|fourth|fifth|"
                 r"beloved|dear|own|trusty|little|big|name|birthday|surname|whole|entire|weekly|daily|sunday|saturday|friday)\b)((?-i:[a-z])[a-z-]+)\s+((?-i:[A-Z][a-z]+))\b", _I)
_KIN = r"mum|mom|mam|dad|gran|nan|nana|nani|grandad|granddad|grandma|grandpa|granny|grandson|granddaughter|son|daughter|hubby|husband|wife|sister|brother|nephew|niece|housemate|flatmate|roommate"
_KIN_FIRST = _R(r"^(?:the\s+)?(" + _KIN + r"|missus)(?:'s|'ll|'d)?\b(?:\s+(?:[a-z]+\s+){0,6}?[a-z]+,)?(?:\s+((?-i:[A-Z][a-z]+))\b(?!\s+(?:and|or)\b))?", _I)
_THATS_MY = _R(r"((?-i:[A-Z])[a-z]+)\b[^.!?]*\bthat'?s\s+your\s+(?:" + _KIN + r"|youngest|oldest|eldest|boy|girl|boss|mate|friend|sister\s+in\s+law|brother\s+in\s+law)\b", _I)
_CALLED = _R(r"\b(?:(?:she|he|they)(?:'s|'re|\s+is|\s+are)\s+(?:called|named)|(?:her|his|their)\s+name(?:'s|\s+is))\s+((?-i:[A-Z])[a-z]+)\b", _I)
_NAME_OPENS = _R(r"^(?:her|his|their)\s+name(?:'s|\s+is)\s+\w+", _I)
_SOMEONE_NAMED = _R(r"^((?-i:[A-Z])[a-z]+)\s*(?:,\s*(?:she|he)(?:'s|\s)|\s+(?:who\b|from\s+(?:work|school|church|next\s+door)))", _I)
_ONE_NAME = _R(r"^((?-i:[A-Z])[a-z]{2,}(?<!ed)(?<!ing))[.!]\s*$", _I)
_NAMED_IN_PASSING = _R(r"\b(?:there(?:'s|\s+is)\s+(?:a|this)\s+(?:man|woman|guy|girl|lad|bloke|lady|boy)\b[^.!?]*?,\s*|\bwith\s+(?=(?-i:[A-Z])[a-z]+\s+(?:from|and\s+the)\b))((?-i:[A-Z])[a-z]+)\b", _I)


@dataclass(frozen=True)
class Known:
    """One thing she knows. `kind`: one of KINDS. `text`: the line, written to them. `person`: whose it is, a name or a
    relation ("Maya", "dad"). `key`: the fact it is read from. `at`: when they said it. `event_on`: its day (ISO), if any."""
    kind: str
    text: str
    person: Optional[str]
    key: str
    at: float
    event_on: Optional[str] = None
    source: str = ""
    told: str = ""  # the same line told of them ("They love jazz."), for her own notes: there "you" is she


def pet_names(line: str) -> list[str]:
    if (found := _PET_NAMES.search(line)) is None:
        return []
    names = next(g for g in found.groups() if g)
    return [n for n in re.split(r",\s*and\s+|,\s*|\s+and\s+", names) if n not in m._NOT_A_NAME and n not in ("You", "Your")]


@functools.lru_cache(maxsize=20_000)
def _shape(line: str) -> str:
    """The kind of a line written to them, by its own words alone; "" for none. Whose it is comes after (`knowledge`)."""
    s = m.straight(line)
    bare = m._QUOTED.sub(" ", s)
    if _NAME_OR_BIRTHDAY.search(bare):
        return "about"
    if _WANTS.search(bare) or _WORKING_ON.search(bare):
        return "goal"
    if _HEALTH.search(_ANOTHERS_HEALTH.sub(" ", bare)) and re.search(r"\byou(?:'\w+)?\b", bare, _I):
        return "about"
    if _FRIENDLESS.search(bare):
        return "about"
    if _HURTS.search(bare):
        return "about"
    if _OFF_IT.search(bare):
        return "dislike"
    if m._GONE_OFF.search(bare):  # "You've gone off jazz."
        return "dislike" if not re.search(r"\byou\s+used\s+to\b", bare, _I) or m._DISLIKED.search(bare) else ""
    if _LIKES_NOW.search(bare) and not m._DISLIKED.search(m._USED_TO_FEEL.sub(" ", bare)):  # "... you actually like it now."
        return "like"
    if not _WOULD.search(bare) and not m._NOT_HIS_SENTENCE.search(re.sub(r"\byou\b", "i", bare, flags=_I)):
        if _DISLIKES.search(bare):
            return "dislike"
    if not m._NOT_HIS_SENTENCE.search(re.sub(r"\byou\b", "i", _IF_THEYD_LET.sub(" ", bare), flags=_I)):
        if _DISLIKES_TOO.search(bare) or _BAD_KIND.search(bare):
            return "dislike"
        if _LIKES_TOO.search(bare) or _GOOD_KIND.search(bare):
            return "like"
    if not _WOULD.search(bare) and not m._NOT_HIS_SENTENCE.search(re.sub(r"\byou\b", "i", bare, flags=_I)):
        if _LIKES.search(bare):
            return "like"
    return ""


def _whose(line: str, names: dict[str, str]) -> tuple[str, bool]:
    """(who the line is about, whether it opens on them): someone of theirs named in it, or a relation of theirs."""
    s = m.straight(line)
    for w in re.finditer(r"[A-Z][\w-]+", s):
        if w.group(0).lower() in names:
            opens = w.start() == 0 or any((f := rx.search(s)) and f.start() == 0 and w.group(0) in f.group(0) for rx in (_YOUR_SOMEONE, _YOUR_NAMED, _KIN_FIRST))
            return names[w.group(0).lower()], opens
    if (found := _YOUR_SOMEONE.search(s)):
        return found.group(2) or found.group(1).lower(), found.start() == 0
    if (found := _YOUR_NAMED.search(s)) and found.group(2) not in m._NOT_A_NAME and not re.search(r"(?:" + _PETS + r")$", found.group(1), _I):
        return found.group(2), found.start() == 0
    if (found := _KIN_FIRST.search(s)):
        return found.group(2) or found.group(1).lower(), True
    if (found := _THATS_MY.search(s)):
        return found.group(1), found.start() == 0
    return "", False


def _role_of(who: str, line: str) -> str:
    """What someone named in the line is to them: "Your mate Callum is moving out" gives "mate"."""
    s = m.straight(line)
    for rx in (_YOUR_SOMEONE, _YOUR_NAMED):
        if (found := rx.search(s)) and found.group(2) == who:
            return found.group(1).lower() if found.group(1)[:1].islower() else ""
    return ""


# Where a second thing may start in one breath: "I love jazz but my wife hates it", "im 58, live on my own in Tolbrook"
_CLAUSE_AT = _R(r"(?:\s*[,;]\s+(?:(?:and|but|so|cos|because|then|though)\s+)?|\s+-+\s+|\s+(?:and|but|so|n)\s+)(?=(?:i|i'm|im|i've|ive|i'd|we|we're|we've|my|our|live|living|love|hate|got|can'?t|cannot|don'?t|never|saw|still|two|his\s+name|her\s+name)\b)", _I)
_ONLY_IT = _R(r"\b(?:it|that|this|them|him|her|em|one)\b\W*$", _I)
_NEEDS_THE_FIRST = _R(r"^(?:never|got|saw|still|two|don'?t|can'?t|cannot|love|hate)\b.*\b(?:it|that|them|him|her|em)\b", _I)


def _parts(sentence: str, own: bool = True) -> list[str]:
    """One sentence that tells several things of several kinds, a part each ("I work at a garden centre but I want to be a
    vet"); any other as it is. A clause of no kind of its own stays with the one before it."""
    cuts = [(0, 0), *((f.start(), f.end()) for f in _CLAUSE_AT.finditer(sentence))]
    if len(cuts) == 1:
        return [sentence]
    ends = [c[0] for c in cuts[1:]] + [len(sentence)]
    out: list[list] = []  # [where it starts, where it ends, its kind]
    for (_, start), end in zip(cuts, ends):
        clause = sentence[start:end].strip()
        kind = "" if _ONLY_IT.search(clause) or _NEEDS_THE_FIRST.search(clause) else _kind_alone(as_you(clause, own))
        if out and (not kind or not out[-1][2] or kind == out[-1][2]):
            out[-1][1], out[-1][2] = end, out[-1][2] or kind
        else:
            out.append([start, end, kind])
    return [sentence[a:b].strip() for a, b, _ in out]


# ------------------------------------------------------------------------------------------------ what no rule reads
# People say it in more ways than rules can list ("olives, that's a no", "week 3 of couch to 5k"). A line no rule reads is
# sorted by its words: Resources/kind_words.txt holds, for each word, word pair and word start, how much it speaks for each
# kind (tools/kind_words.py made it from made-up lines). It only sorts what they told her, it writes nothing, and a line it
# is not sure of stays a note of the day. Missing file: no line is sorted this way.
_SORTER_FILE = m._GIVEN_NAMES_FILE.with_name("kind_words.txt")
_SURE = 0.35
_SURE_OF_FEW = 0.6    # three words or fewer ("No regrets.") say little
_SURE_OF_TASTE = 0.68  # a liking is never drawn from one mention: only words that all but say it
# Somebody else's doings, with no "you" in it: "Jory drives a lorry", "He's on the trams", "Wants to be a vet at thirty"
_ANOTHERS_DO = _R(r"^(?:he|she|they|his|her|their)\b|^(?-i:[A-Z])[\w-]+\b(?<!s)(?:\s+and\s+(?-i:[A-Z])[\w-]+)?\s*(?:'s\s|(?:is|was|are|were|has|have|had|will|won'?t|can'?t|got|and)\b|[a-z]+(?:s|ed)\b)"
                  r"|^(?:wants|works|lives|drives|loves|hates|likes|plays|goes|does|has|thinks|says|teaches|runs|studies|keeps|makes)\b", _I)
_LIKE_SO_MANY = _R(r"\blike\s+(?:\d+|a\s+(?:million|hundred|few)|two|three|four|five|six|ten|twenty|half)\b", _I)
_THEIRS_OPENS = _R(r"^(?:he|she|his|her)\b", _I)
_YOU_IN = _R(r"\byou(?:r|rs|rself|'\w+)?\b", _I)
_CLOCK_WORDS = m.stems("mon tue tues wed weds thu thurs fri sat sun 1st 2nd 3rd one two three four five six seven eight nine ten eleven twelve half quarter past clock alarm timer reminder am pm") | {"am", "pm"}
_TOKEN = re.compile(r"[a-z']+|[0-9]+")


@functools.lru_cache(maxsize=1)
def _sorter() -> tuple[tuple[str, ...], tuple[int, ...], dict[str, tuple[int, ...]]]:
    """(the kinds, "none" first; each one's start; each word's weights, in hundredths)."""
    try:
        lines = _SORTER_FILE.read_text(encoding="utf-8").splitlines()
    except OSError:
        return (), (), {}
    rows = [line.split("\t") for line in lines if line and not line.startswith("#")]
    return tuple(rows[0]), tuple(int(x) for x in rows[1]), {row[0]: tuple(int(x) for x in row[1].split(" ")) for row in rows[2:]}


def line_features(line: str) -> list[str]:
    """What the sorter reads a line by: its words, the first five letters of a longer one, and each two in a row."""
    words = ["#" if w[0].isdigit() else w for w in _TOKEN.findall(m.straight(line).lower())]
    pairs = ["^", *words, "$"]
    return list(dict.fromkeys([*words, *(w[:5] + "~" for w in words if len(w) > 5), *(f"{a} {b}" for a, b in zip(pairs, pairs[1:]))]))


@functools.lru_cache(maxsize=20_000)
def sorted_kind(line: str) -> tuple[str, float]:
    """(the kind its words speak for most, how sure: 0 to 1) of a line written to them; ("", 0.0) for none of them."""
    kinds, start, weights = _sorter()
    found = [weights[f] for f in line_features(line) if f in weights]
    if not kinds or not found:
        return "", 0.0
    sums = [start[k] / 100 + sum(w[k] for w in found) / 100 / math.sqrt(len(found)) for k in range(len(kinds))]
    top = max(range(len(kinds)), key=lambda k: sums[k])
    sure = 1 / sum(math.exp(x - sums[top]) for x in sums)
    return ("", 0.0) if kinds[top] == "none" else (kinds[top], sure)


def _more_than_a_day(line: str) -> bool:
    """Whether a line says what is on, not only when ("Its Thursday not Friday.", "7am alarm tomorrow")."""
    return bool(re.search(r"\bweeks\b", line, _I)) or bool(m.stems(re.sub(r"\b\d+\w*", " ", line)) - m._WHEN_WORDS - m._SMALL_TALK - _CLOCK_WORDS)


def _by_words(line: str) -> str:
    kind, sure = sorted_kind(line)
    if sure < (_SURE_OF_FEW if len(line.split()) <= 3 else _SURE_OF_TASTE if kind in ("like", "dislike") else _SURE):
        return ""
    s = m.straight(line)
    if kind in ("like", "dislike") and _WOULD.search(s):  # "I'd love a coffee": a wish
        return ""
    if kind in ("like", "dislike") and _LIKE_SO_MANY.search(s):  # "He gives us like 3 worksheets a night"
        return ""
    if kind == "plan" and not _more_than_a_day(s):
        return ""
    if kind not in ("person", "pet", "plan") and not _YOU_IN.search(s) and _ANOTHERS_DO.search(s):
        return "person" if _THEIRS_OPENS.search(s) else ""  # never another's thing as theirs
    return kind


def _kind_alone(line: str) -> str:
    return (_shape(line) or ("person" if _whose(line, {})[1] else "pet" if _PET.search(line) else "work" if _WORKS.search(line) else "home" if _LIVES.search(line) else ""))


def knowledge(facts: Iterable[m.Fact], day_of: Callable[[float], date] = date.fromtimestamp) -> list[Known]:
    """What the facts say of them, oldest first, each line once. `day_of`: the day a time falls on where they are (a plan's
    day is read from the day they said it)."""
    out: list[Known] = []
    who_is: set[str] = set()  # the named people whose line "Callum is your mate." is in
    people: dict[str, str] = {}  # each name, lower case: the name as she writes it
    pets: dict[str, str] = {}
    last: tuple[str, str, float] = ("", "", 0.0)  # what "she" or "it" in the next sentence is: (person | pet, who, when)
    said: set[str] = set()

    def add(kind: str, line: str, who: str, f: m.Fact, day: Optional[str] = None, told: str = "") -> None:
        bare = re.sub(r"\W+", " ", m.straight(line).lower()).strip()
        if bare not in said:
            said.add(bare)
            out.append(Known(kind, line, who or None, f.key, f.at, day, f.kind, told or line.replace(" is your ", " is their ", 1)))

    for f in facts:
        if f.kind in ("list", "learned"):  # what her mind drew is a guess, not something they told her
            continue
        if f.kind == "person" and f.person:
            relation = re.sub(r"^.*? is (?:(?:his|her|their) )?(.+?)\.?$", r"\1", m.straight(f.text))
            people[m.straight(f.person).lower()] = f.person
            people.setdefault(m.straight(f.person).split()[-1].lower(), f.person)
            add("person", f"{f.person} is your {relation}." if "'" not in relation else f"{f.person} is {relation}.", f.person, f)
            who_is.add(f.person.lower())
            last = ("person", f.person, f.at)
            continue
        text = m._unwrapped(f.text)
        own = _BY_RULE.search(f.key) is None or text != f.text
        text = _SAID_THEY.sub("They ", text) if not own else text
        for sentence in [part for one in m._sentences(text) if not m.untold(one) for part in _parts(one, own)]:
            line, told = as_you(sentence, own), as_they(sentence)
            if _HOLLOW.search(line):
                continue
            who, opens = _whose(line, people)
            day = m.event_day(sentence, day_of(f.at))
            on = day.isoformat() if day else None
            kind = _shape(line)
            of_you = bool(re.search(r"\byou(?:r|rs|rself|'\w+)?\b", m.straight(line), _I))
            pet = next((pets[w.lower()] for w in re.findall(r"[A-Z][\w-]+", m.straight(line)) if w.lower() in pets), "")
            if _THEY_OPEN.search(line) and last[1] and f.at - last[2] <= m.PRONOUN_MINUTES * 60:
                if last[0] == "pet":
                    pet = pet or last[1]
                    if (named := pet_names(line)):
                        pets.update({n.lower(): n for n in named})
                        pet = named[0]
                else:
                    who, opens = who or last[1], True
                    if who == last[1] and (found := _HE_OPENS.search(line)):  # shown with who it is: "He's home now" is "Anselm's home now"
                        line = (who if who[:1].isupper() else "Your " + who) + line[found.end():]
                        if (found := _HE_OPENS.search(told)):
                            told = (who if who[:1].isupper() else "Their " + who) + told[found.end():]
            near = bool(last[1]) and f.at - last[2] <= m.PRONOUN_MINUTES * 60
            is_pet = bool(_PET.search(line) or _THE_PET.search(line) or _A_BREED.search(line))
            if not is_pet and near and last[0] == "pet" and (_OTHER_ONE.search(line) or ((found := _OPENS_NAMED.search(line)) and found.group(1).lower() not in people and not opens)):
                is_pet = True
            names = pet_names(line) if is_pet else []
            if is_pet and not names:
                named = _OPENS_NAMED.search(line)
                words = [named.group(1)] if named else [w.group(1) for w in _ANY_NAME.finditer(line)]
                names = [w for w in words if w not in m._NOT_A_NAME and w.lower() not in people][:1]
            if not is_pet and not pet and (found := _CALLED.search(line)) and found.group(1) not in m._NOT_A_NAME:
                name = found.group(1)
                if who and who[:1].islower() and name.lower() not in who_is and who in m.straight(line).lower():  # "my wife says ..., she's called Noreen"
                    add("person", f"{name} is your {who}.", name, f)
                    who_is.add(name.lower())
                people.setdefault(name.lower(), name)
                who, opens = name, True
                if (at := _NAME_OPENS.search(line)):  # "Her name's Juniper you met at the climbing wall": no she at its head
                    line = name + (", " + line[at.end():].lstrip(" ,") if line[at.end():].strip(" .!,") else ".")
                    if (at := _NAME_OPENS.search(told)):
                        told = name + (", " + told[at.end():].lstrip(" ,") if told[at.end():].strip(" .!,") else ".")
            elif not is_pet and not pet and not who:
                waits = near and last[0] == "person" and last[1][:1].islower()
                found = _SOMEONE_NAMED.search(line) or _NAMED_IN_PASSING.search(line) or (_ONE_NAME.search(line) if waits else None)
                if found and found.group(1) not in m._NOT_A_NAME and not (m.stems(found.group(1)) & m._SMALL_TALK):
                    name = found.group(1)
                    if waits and _ONE_NAME.search(line):  # "My son isn't speaking to me. Hamish."
                        add("person", f"{name} is your {last[1]}.", name, f)
                        who_is.add(name.lower())
                        people.setdefault(name.lower(), name)
                        last = ("person", name, f.at)
                        continue
                    people.setdefault(name.lower(), name)
                    who, opens = name, found.start() == 0
            if names:
                pets.update({n.lower(): n for n in names})
            if not is_pet and _FOLK.search(line):  # "You've got twins, Saoirse and Finn": the names of theirs
                people.update({w.group(1).lower(): w.group(1) for w in _ANY_NAME.finditer(line) if w.group(1) not in m._NOT_A_NAME})
            if (is_pet or pet) and kind not in ("goal", "like", "dislike"):
                whose = (names or [pet or "pet"])[0]
                last = ("pet", whose, f.at)
                if not (on and not _GONE.search(line)):
                    add("pet", line, whose, f, told=told)
                    continue
                if names and (what := re.search(r"\byour\s+((?:[\w-]+\s+){0,2}?(?:" + _PETS + r"))\b", m.straight(line), _I)):
                    add("pet", f"{names[0]} is your {what.group(1)}.", names[0], f)  # "My dog Rufus is at the vet tomorrow": both
                add("plan", line, whose, f, on, told)
                continue
            if who and not opens and kind == "" and of_you and _YOU_OPEN.search(line):  # "You play five a side with your cousin Ravi": yours
                kind = "work" if _WORKS.search(line) else "home" if _LIVES.search(line) else "about" if _HABIT.search(line) else ""
            if who and opens and kind in ("like", "dislike", "goal", ""):
                kind = "person"  # "Your mum loves gardening": hers
            if who and opens and kind == "about" and not _OF_YOU_TOO.search(line):
                kind = ""  # "Your housemate's vegan": hers
            soon = _SOON.search(line) or _THE_NTH.search(line)
            if kind == "" and (on or (soon and _AHEAD.search(line)) or _DAYS.search(line) or _INSTEAD.search(line)) and not _GONE.search(line) and _more_than_a_day(line):
                kind = "plan"
            elif kind == "person" and (on or soon) and _AHEAD.search(line) and not _GONE.search(line):
                kind = "plan"
            elif kind == "" and who and (opens or not _MOOD.search(line)):
                kind = "person"
            elif kind == "" and (of_you or _OF_ITSELF.search(line)) and _WORKS.search(line):
                kind = "work"
            elif kind == "" and (of_you or _OF_ITSELF.search(line)) and _LIVES.search(line):
                kind = "home"
            elif kind == "" and _FOLK.search(line):
                kind = "person"
            elif kind == "" and of_you and (_HABIT.search(line) or _EVERY.search(line) or _YOU_ARE_ONE.search(line) or _LONG_SINCE.search(line)):
                kind = "about"
            if kind == "" and (kind := _by_words(line)) in ("person", "pet") and not who:
                who = next((w.group(0) for w in re.finditer(r"[A-Z][a-z]{2,}", m.straight(line)) if w.group(0) not in m._NOT_A_NAME and w.start()), "")
            if who:
                last = ("person", who, f.at)
                if who.lower() not in who_is and (role := _role_of(who, line)):
                    who_is.add(who.lower())
                    people.setdefault(who.lower(), who)
                    add("person", f"{who} is your {role}.", who, f)
            if kind:
                add(kind, line, who, f, on, told)
    return out


# ------------------------------------------------------------------------------------------------ "What do you know about me?"
_END = r"(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$"
_ALL_OF_ME = _R(r"\b(?:what|everything|all|anything|tell\s+me|how\s+much|how\s+well)\b[^.?!]{0,30}\b(?:know|remember|learn(?:ed|t)?|got|noticed)\s+(?:(?:so\s+far\s+)?(?:about|on)\s+)?me\b(?!\s+\w+ing\b)"
                r"|\bwhat\s+(?:have|did)\s+(?:you|u)\s+(?:learn(?:ed|t)?|pick(?:ed)?\s+up)\s+about\s+me\b|\btell\s+me\s+(?:about\s+(?:me|myself)|who\s+i\s+am)\b|\bdescribe\s+me\b|\bwho\s+am\s+i" + _END, _I)
_ONE_OF_ME = tuple((_R(p, _I), kinds) for p, kinds in (
    (r"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:do(?:n'?t|\s+not)|am\s+i\s+not|can'?t)\s+(?:i\s+)?(?:like|love|enjoy|into|stand|bear)" + _END
     + r"|\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?do\s+i\s+(?:hate|dislike|not\s+like|not\s+stand)" + _END + r"|\bmy\s+dislikes\b", ("dislike",)),
    (r"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:else\s+)?(?:do\s+i\s+(?:like|love|enjoy)|am\s+i\s+(?:into|keen\s+on|fond\s+of))(?:\s+(?:doing|to\s+do))?" + _END
     + r"|\bmy\s+(?:likes|hobbies|interests|favou?rite\s+things)\b", ("like", "about")),
    (r"\bwho(?:'?s|\s+is)\s+(?:in\s+my\s+(?:life|family)|important\s+to\s+me)|\bwho\s+(?:do\s+i\s+(?:know|have)|are\s+(?:my\s+(?:people|friends|family)|the\s+people\s+in\s+my\s+life))|\b(?:people|everyone)\s+in\s+my\s+life\b|\bwho\s+have\s+i\s+told\s+you\s+about\b", ("person", "pet")),
    (r"\bwhat\s+(?:are|were)\s+my\s+(?:goals|dreams|ambitions|resolutions)\b|\bwhat\s+(?:am\s+i\s+(?:working\s+(?:on|towards?)|learning|trying\s+to\s+(?:do|learn))|do\s+i\s+want\s+to\s+(?:do|learn|achieve))(?:\s+(?:in|with|this)\s+(?:life|my\s+life|year))?" + _END, ("goal",)),
))
_ASKS_ANOTHER = _R(r"\bdo\s+(?:they|people|others)\b|\bdoes\b", _I)
PROFILE_TOKENS = 260  # her notes' share of the prompt on this one question: what she knows is the answer
PLAN_DAYS = 45        # a plan with no day is not one to bring up after this long
FEW = 4
_GROUP = {"person": "Their people", "pet": "Their pets", "like": "What they like", "dislike": "What they don't like", "plan": "What is coming up",
          "goal": "What they want to do or learn", "work": "Their work", "home": "Where they live", "about": "About them"}
_ASKED_ORDER = ("about", "person", "pet", "work", "home", "like", "dislike", "goal", "plan")
TELL_ALL = ("They ask what you know about them. Tell them in your own words, warm and short, a sentence or two on each thing above. "
            "Say only what is above.")
TELL_FEW = ("They ask what you know about them, and this is all of it. Tell them that much, say you don't know much yet, and ask one "
            "thing you'd like to know. Guess nothing.")
TELL_NONE = ("They ask what you know about them ({what}), and they have not told you yet. Say so plainly, guess nothing, and ask them.")
_WHAT = {"like": "what they like", "dislike": "what they don't like", "person": "who is in their life", "goal": "what they want to do or learn", "": "anything"}


def asked_of_me(message: str) -> Optional[tuple[str, ...]]:
    """The kinds a question about themself asks for ("What do you know about me?": all of them; "What do I like?"), or
    None when it asks something else ("What do I like on my pizza?" has its own answer in her notes)."""
    s = m.straight(message)
    if _ASKS_ANOTHER.search(s):
        return None
    if _ALL_OF_ME.search(s):
        return KINDS
    return next((kinds for rx, kinds in _ONE_OF_ME if rx.search(s)), None)


def _picked(known: Iterable[Known], kinds: tuple[str, ...], today: date, budget: int, most: int = 1000) -> dict[str, list[Known]]:
    """What she brings up for a question about themself, by kind. The newest of each kind come first, one of each before a
    second of any, as far as the budget (and `most` in all) goes. A plan whose day has gone by is out."""
    old = (today - timedelta(days=PLAN_DAYS)).isoformat()
    groups: dict[str, list[Known]] = {k: [] for k in _ASKED_ORDER if k in kinds}
    for k in sorted(known, key=lambda k: (m._THEIR_LOVE.search(k.told) is None, -k.at)):  # their partner before the others
        if k.kind not in groups:
            continue
        if k.kind == "plan" and (k.event_on < today.isoformat() if k.event_on else date.fromtimestamp(k.at).isoformat() < old):
            continue
        groups[k.kind].append(k)
    picked: dict[str, list[Known]] = {k: [] for k in groups}
    used = taken = 0
    for i in range(max((len(g) for g in groups.values()), default=0)):
        for kind, group in groups.items():
            if i < len(group) and taken < most:
                cost = m.tokens(group[i].told) + (4 if not picked[kind] else 0)
                if used + cost <= budget:
                    picked[kind].append(group[i])
                    used, taken = used + cost, taken + 1
    return picked


def profile(known: Iterable[Known], kinds: tuple[str, ...], today: date, budget: int = PROFILE_TOKENS) -> tuple[list[str], str, list[str]]:
    """(her lines, one a kind; what she is told to do with them; the facts they came from) for a question about themself."""
    picked = _picked(known, kinds, today, budget)
    lines = [f"{_GROUP[kind]}: {' '.join(k.told for k in found)}" for kind, found in picked.items() if found]
    count = sum(len(found) for found in picked.values())
    if not count:
        return [], TELL_NONE.format(what=_WHAT[kinds[0] if len(kinds) < len(KINDS) else ""]), []
    keys = list(dict.fromkeys(k.key for found in picked.values() for k in found))
    return lines, TELL_FEW if count < FEW else TELL_ALL, keys


# ---------------------------------------------------------------------------------- her answer, in her own fixed words
# A small model asked "What do you know about me?" says things nobody told it, whatever its prompt holds (memory-max: "You
# like manga", her own liking, to someone who had told her none). So she answers it from what she knows, word for word, and
# her mind is not asked.
SPOKEN = 8           # things in one answer: more is a list read out
SPOKEN_WORDS = 18    # a longer line is left for them to ask about
_OPENERS = ("Okay, here's what I know about you.", "Let's see. This is what you've told me.", "Of course I remember.")
_MORE = "There's more, but that's what comes to mind first."
_SO_FAR = "That's what I've got so far."
_ASK_NEXT = (("like", "What do you love doing?"), ("person", "Who's important to you?"), ("goal", "What are you hoping to do or learn?"),
             ("work", "What fills your days?"))
_SAY_NONE = {"": "You haven't told me much about yourself yet, and I don't want to guess. What do you love doing?",
             "like": "You haven't told me what you like yet. What's something you love?",
             "dislike": "You haven't told me what you don't like yet. What can't you stand?",
             "person": "You haven't told me who's in your life yet. Who's important to you?",
             "goal": "You haven't told me what you're working on yet. What would you love to do or learn?"}
_SAY_NO_ONE = "You haven't told me about your {who} yet, so I won't guess. What should I know?"
# "You love jazz." and "You love rowing." are one sentence: "You love rowing and jazz."
_SAME_START = _R(r"^(You(?:'re| are)? (?:really |also )?(?:love|like|enjoy|hate|dislike|don't like|can't stand|want to|learning)) ([^,;:.!?]+)\.$")
_SMALL_REST = 5


def _joined(things: list[str]) -> str:
    return things[0] if len(things) == 1 else ", ".join(things[:-1]) + " and " + things[-1]


def _run_together(lines: list[str]) -> list[str]:
    out: list[list[str]] = []  # [the shared start or "", what follows...]
    for line in lines:
        found = _SAME_START.search(line)
        if found and len(found.group(2).split()) <= _SMALL_REST and not re.search(r"\b(?:and|but|or|you|your|it)\b", found.group(2)):
            if (at := next((o for o in out if o[0] == found.group(1)), None)) is not None:
                at.append(found.group(2))
            else:
                out.append([found.group(1), found.group(2)])
        else:
            out.append(["", line])
    return [f"{o[0]} {_joined(o[1:])}." if o[0] else o[1] for o in out]


_NAMES_ONLY = _R(r"^(.+?) is your ([\w' -]+)\.$")
_LIVES_OR_FROM = _R(r"^You live in or come from (.+?)\.$")


def _once(found: list[Known], beside: list[Known]) -> list[Known]:
    """The lines without "Callum is your mate." where another says it too ("Your mate Callum is moving out"); their name before the rest."""
    def told(k: Known) -> bool:
        name = _NAMES_ONLY.search(k.text)
        return name is not None and any(o is not k and name.group(1) in o.text and name.group(2) in o.text for o in beside)
    return sorted((k for k in found if not told(k)), key=lambda k: not k.text.startswith("Your name is "))  # who they are first


def _aloud(line: str) -> str:
    if (found := _LIVES_OR_FROM.search(line)) is not None:
        line = f"You live in {found.group(1)}, or come from there."
    return line if line[-1:] in ".!?" else line + "."


def just_asks(message: str) -> bool:
    """Whether a message is that one question and nothing else: with anything beside it, her mind answers the whole."""
    return len(m._sentences(message)) == 1 and not m._asked_apart(message) and len(message.split()) <= 14


def spoken(known: Iterable[Known], kinds: tuple[str, ...], today: date) -> tuple[str, ...]:
    """Her answer to a question about themself, a part for each breath (at most three): what she knows, each line as they
    are shown it on the memory screen; when that is little, she says so and asks one thing; when nothing, only that."""
    whole = len(kinds) == len(KINDS)
    known = list(known)
    short = [k for k in known if len(k.text.split()) <= SPOKEN_WORDS]
    picked = _picked(short, kinds, today, 10_000, SPOKEN)
    beside = [k for found in picked.values() for k in found]
    left = sum(len(found) for found in _picked(known, kinds, today, 1_000_000).values()) > len(beside)
    picked = {kind: _once(found, beside) for kind, found in picked.items()}
    count = sum(len(found) for found in picked.values())
    if not count:
        return (_SAY_NONE[""],) if whole else () if any(k.kind in kinds for k in known) else (_SAY_NONE[kinds[0]],)
    lines = [line for found in picked.values() for line in _run_together([_aloud(k.text) for k in found])]
    out = [_OPENERS[len(known) % len(_OPENERS)]] if whole and count >= FEW else []
    out.append(" ".join(lines))
    if whole and count < FEW and not left:
        out.append(_SO_FAR + " " + next(ask for kind, ask in _ASK_NEXT if not picked[kind]))  # under four: some kind is missing
    elif left:
        out.append(_MORE)
    return tuple(out)


_OF_SOMEONE = _R(r"\b(?:what\s+(?:do|did|can)\s+(?:you|u)\s+(?:know|remember|tell\s+me)|tell\s+me|what\s+have\s+i\s+(?:told|said\s+to)\s+(?:you|u))\s+(?:everything\s+)?about\s+my\s+((?:[\w-]+\s+){0,1}[\w-]+)" + _END, _I)


def asked_of_someone(message: str) -> str:
    """Whom of theirs a message asks what she knows of ("What do you know about my brother?": "brother"), or ""."""
    found = _OF_SOMEONE.search(m.straight(message))
    who = found.group(1).lower() if found else ""
    return who if who and m.stem(who.split()[-1]) in m._KIN_STEMS | m._ROLE_STEMS else ""


def words_for(who: str) -> frozenset[str]:
    """The stems a note on them would hold: "brother", and what else a brother is called."""
    word = m.stem(who.split()[-1])
    return frozenset({word} | m.SYNONYMS.get(word, set()))


def say_no_one(who: str) -> tuple[str, ...]:
    return (_SAY_NO_ONE.format(who=who),)
