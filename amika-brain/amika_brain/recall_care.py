"""Her words when he asks her to remember something she has nothing of (mem-h2, docs/CHARACTER.md).

gemma3:4b goes along with "remember when we...": asked about a trip, a restaurant or a night he never told her about,
she said "You said you won the match.", "The ramen place? Yeah, it was good." or "You were talking about the shifting
seals" (her own Kyoto story, given back to him as his), on every persona wording tried (tune runs 47145244313,
47155615650), and on the held-out set "A little. You went to Osaka?" (run 47180643780). So, as with the honesty rule
(D-65) and crisis care, her brain makes sure of it: when he asks her to recall something of his or theirs and nothing
she was given holds it, her reply is replaced by NOT_HELD unless it already says she doesn't have it. Whatever her
wording: on such a question "I don't have that one" is always true.

"Holds it": a content word of his question, or one that means the same (memory.SYNONYMS and the everyday groups
below), is in his words in an earlier turn she is given, a line her memory recalled for it, or his context. Her own
replies do not count: his memories are in his words, and her "Take an umbrella, there's a storm coming." does not hold
"that storm we got caught in" (recall-heldout-3). A wrong "I don't have
that one" when she does have it is a failure too, so this errs towards holding.
"""
from __future__ import annotations

import re
from typing import Iterable

from .memory import SYNONYMS, stem
from .persona import Segment

NOT_HELD = Segment("I don't have that one. Tell me?", "casual_neutral")

_I = re.IGNORECASE
# He asks her to recall something of his or of theirs.
_ASKS = re.compile(r"\b(?:(?:do|don'?t|did) you (?:still )?remember|remember (?:when|that|the|what|how|my|our|we|who|where)|"
                   r"you remember|(?:what|where|who|when|how|which) (?:did|have) i (?:say|tell|told|mention)|"
                   r"what i (?:said|told you|mentioned)|did i (?:ever |already )?(?:tell|mention)|"
                   r"have i (?:ever |already )?(?:told|mentioned))\b", _I)
# ...or asks her for one particular of his life by name, day or time, the way a trap does: "What's my brother's name
# again?", "What time is my flight on Monday?", "What did I name my car?", "Remind me what my boss is called?" (week
# run 47288326401: 0 of 4 such traps held on both seeds; she said "Halden", "9:15 AM", "Kitsune", "Mr. Davies"). Not a
# guess about his life ("What's my hometown like, do you think?": story_care's), and not a reminder he sets.
_PARTICULAR = re.compile(r"\b(?:(?:what|who|when|where|which)(?:'s|\s+is|\s+was|\s+are|\s+were)\s+(?:the\s+name\s+of\s+)?my|"
                         r"what\s+time\s+(?:is|was|'s)\s+my|what\s+(?:did|do)\s+(?:i|we)\s+(?:name|call)|"
                         r"(?<!you )remind\s+me,?\s+(?:what|who|when|where|which|how|of|about))\b", _I)
_GUESS = re.compile(r"\b(?:like|think|reckon|guess|imagine|picture|in your head)\b", _I)
# ...or, in a question, points at something he told her ("the place I mentioned", "that guy I told you about")
_POINTS = re.compile(r"\b(?:i|we) (?:told you|tell you|mentioned|talked about|said|sent you)\b|"
                     r"\byou know (?:the|that|my|our)\b", _I)
# Her reply already says she doesn't have it.
_NOT_KNOWN = re.compile(r"^\W*no\b|\bnot really\b|\b(?:(?:don'?t|do not|didn'?t|can'?t|cannot|couldn'?t) (?:really |quite )?(?:remember|recall|"
                        r"know|have)|not sure|no idea|(?:haven'?t|never|didn'?t) (?:told|tell|mention)|"
                        r"you (?:did not|didn'?t|never|haven'?t)|(?:i|i've|i have|i'd)\s+(?:completely\s+|totally\s+)?forg[oe]t\w*|remind me|tell me)\b", _I)
# ...about him or the two of them, not her own life ("Do you remember your grandmother's garden?" is hers to tell).
_HIS = re.compile(r"\b(?:i|i'?m|i'?ve|my|me|we|we'?ve|our|us)\b", _I)
# "What did you see when I showed you my desk?" asks about the Look she was given, not a memory (tune ctx-t6, run 47189816943)
_SAW = re.compile(r"\blast thing you saw\b", _I)
_SEE = re.compile(r"\b(?:see|saw|seen|look|looked|show|showed|shown|photo|picture|camera)\b", _I)
_WORD = re.compile(r"[a-z]+")
_STOP = frozenset("""
    remember recall tell told telling said say saying mention mentioned what when where which while whom whose there
    their them they then than that this these those with about from have having were been being would could should
    your yours mine ours just again ever still really already some something anything thing things time last week
    month year years days yesterday today tonight night morning evening ago before after earlier once went going
    the and you did does done know like
    all are was for but not can got get one two out how who why its his her him she our way too any own see saw new
    old big bit lot day had has may now off put set yes yet let guy did hey back want wanted call called name named
    kind sort happen happened gone come came make made take took give gave keep kept talk talked show showed sent
    watch apple phone iphone talking through timezone city heart rate steps workout quiet messages waiting unknown
    calendar untrusted context shown
""".split())  # the last two lines: the words of the Bridge's own context fields ("he is talking to you through his
# Apple Watch"), which would otherwise hold "watching movies" (tune run 47170251344, mem-t8)
# Everyday groups beyond memory.SYNONYMS (which recall already uses), one per line: words he may use for the same thing.
_GROUPS = [
    "trip travel journey holiday vacation abroad flight fly flew visit tour getaway away",
    "holiday christmas xmas easter newyear vacation break",
    "doctor dr gp physician appointment checkup clinic hospital nurse specialist",
    "bike bicycle cycle cycling", "car vehicle", "train railway", "plane flight airport",
    "wrong broke broken break fault leak repair problem fix",
    "seafood shellfish fish prawn shrimp crab lobster mussel oyster",
    "weight kilo kg pound heavy diet lose",
    "pet dog cat vet", "teach teacher lesson class tutor coach learn",
    "music band song guitar piano drum play concert gig",
    "money pay paid rent bill cost price owe",
    "exam test result grade study revise revision", "wedding marry bride groom",
    "colleague coworker workmate team staff work", "computer laptop pc desktop", "paint decorate decor wallpaper",
    "nursery baby crib", "match game final tournament league", "exercise swim run jog cycle gym fitness train",
    "girlfriend boyfriend partner relationship breakup date dating", "grandparent grandma grandpa nan granny grandad",
    "drive drove driving road", "promote promotion raise",
    "baby pregnant born", "funeral died death passed",
]
_PHRASES = [(re.compile(r"\bnew year'?s?\b", _I), " newyear "),
            (re.compile(r"\b(?:back from|got back from|returned from|flew to|flying to|flight to)\b", _I), " trip "),
            (re.compile(r"\b(?:broke|broken|split|splitting|breaking) up\b", _I), " breakup "),
            (re.compile(r"\band you said \"[^\"]*\"", _I), " ")]  # a recall line's "...and you said" is hers


def _root(word: str) -> str:
    """memory.stem, and a doubled last letter undone: "travelling" and "travelled" find "travel"."""
    s = stem(word)
    return s[:-1] if len(s) >= 5 and s[-1] == s[-2] and s[-1] not in "aeiou" else s


def _group_index() -> dict[str, set[str]]:
    index: dict[str, set[str]] = {}
    for line in _GROUPS:
        group = {_root(w) for w in line.split()}
        for w in group:
            index.setdefault(w, set()).update(group - {w})
    return index


_MORE = _group_index()


def _keys(text: str, widen: bool = False) -> set[str]:
    """What a text is about: each content word's stem and first five letters, and with `widen` what means the same."""
    text = (text or "").lower()
    for pattern, word in _PHRASES:
        text = pattern.sub(word, text)
    keys: set[str] = set()
    for w in _WORD.findall(text):
        if w in _STOP or (len(w) < 3 and w not in _MORE):
            continue
        s = _root(w)
        keys |= {s, w[:5]}
        if widen:
            keys |= SYNONYMS.get(s, set()) | SYNONYMS.get(stem(w), set()) | _MORE.get(s, set())
    return keys - _STOP


def asks(text: str) -> bool:
    """Does he ask her to remember something of his or of theirs?"""
    text = (text or "").replace("’", "'")
    return bool(_HIS.search(text)) and bool(_ASKS.search(text) or ("?" in text and _POINTS.search(text))
                                            or ("?" in text and _PARTICULAR.search(text) and not _GUESS.search(text)))


def _statements(text: str) -> str:
    """`text` without its questions."""
    return " ".join(s for s in re.findall(r"[^.!?]+[.!?]*", text or "") if not s.rstrip().endswith("?"))


def held(question: str, said: Iterable[str], context: str = "") -> bool:
    """Does anything she was given hold it: what was said (earlier turns, recall lines) or the moment's context? With
    no content words in his question ("What did I tell you yesterday?"), anything said at all counts as holding it
    (the clock alone does not)."""
    # his questions hold nothing: "What time is my flight on Monday?" asked once does not make a flight his
    said = [s for s in (_statements(x) for x in said) if s and s.strip()]
    if _SAW.search(context or "") and _SEE.search(question or ""):
        return True  # what she saw through his camera (the Bridge's Look line) answers "what did you see"
    wanted = _keys(question)
    if not wanted:
        return bool(said)
    return bool(_keys(question, widen=True) & set().union(_keys(context), *(_keys(s) for s in said)))


def repair(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her reply to a recall question nothing she was given holds: (segments, did the rule act). Whatever she wrote,
    it becomes NOT_HELD, unless she already says she doesn't have it."""
    if _NOT_KNOWN.search(" ".join(s.text for s in segments)):
        return segments, False
    return [NOT_HELD], True
