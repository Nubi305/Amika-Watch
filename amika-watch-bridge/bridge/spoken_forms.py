"""Spoken and typed forms, read as the plain words her hands' rules know (docs/briefs/real-tasks.md, step 2).

People type "tmrw", "remnd me", "pls", and say "give me a nudge in an hour to…" or "don't let me forget to…". The
word rules read "tomorrow", "remind me", "please" and "remind me in an hour to…". `canon` makes that one rewrite,
before the rules read the turn; what it does not know it leaves as it was. AmikaCore's SpokenForms.canon is the same
function (vectors: tools/gen_hands_vectors.py, AmikaCore HandsVectorsTests), so the two ports read a turn alike.

Classes, never single sentences:
- shorthand: a closed table of chat forms (tmrw, tonite, pls, rn);
- a typo of one of the hands' own order words (remind, reminder, alarm, timer, tomorrow, tonight, calendar, cancel,
  minutes): one letter added, dropped, changed or two swapped, in a word of five letters or more that starts with the
  same letter (four letters only for a five-letter order word with one dropped: "alrm") and is not an English word of
  its own (`REAL_WORDS`: "cancer" is never "cancel");
- lengths said as fractions: "an hour and a half" is "90 minutes", "a quarter of an hour" is "15 minutes";
- an indirect reminder order at the start of the turn, read as "remind me…": "don't let me forget to…", "make sure
  I remember to…", "give me a nudge in an hour to…", "I have to <thing> at 5, can you remind me", and "I need to
  remember to <thing>" only when a time is in it (without one it is their own talk); "I need a reminder to…".
The crisis vet still reads their own words too (Hands.reply, reminders.vet): this adds no way past it.
"""
from __future__ import annotations

import re

SHORTHAND = {
    "tmrw": "tomorrow", "tmr": "tomorrow", "tmrow": "tomorrow", "tmw": "tomorrow", "2moro": "tomorrow",
    "2morrow": "tomorrow", "2mrw": "tomorrow", "tomoz": "tomorrow",
    "tonite": "tonight", "2nite": "tonight", "2night": "tonight",
    "pls": "please", "plz": "please", "plss": "please", "plez": "please",
    "rn": "right now", "wats": "what's", "wuts": "what's", "whats": "what's", "wat": "what", "u": "you", "ur": "your", "wkae": "wake", "waek": "wake",
}
ORDER_WORDS = ("remind", "reminder", "reminders", "alarm", "alarms", "timer", "timers", "tomorrow", "tonight",
               "calendar", "cancel", "minutes", "nearest", "directions")
# English words a typo rule would otherwise take for an order word.
REAL_WORDS = frozenset({
    "reminds", "reminded", "remains", "rewind", "remand", "timed", "times", "timber", "timely", "tamer", "tiger",
    "alarmed", "cancer", "cancels", "canceled", "candor", "calendars", "minuets", "minute", "mutes", "tonights",
    "torment", "rewinds", "reminding", "mitten", "taller", "tower", "time", "tamer", "remain", "romance", "neatest",
    "direction",
})


def _one_edit(a: str, b: str) -> bool:
    """One letter added, dropped or changed, or two next to each other swapped."""
    if a == b:
        return False
    la, lb = len(a), len(b)
    if abs(la - lb) > 1:
        return False
    if la == lb:
        diff = [i for i in range(la) if a[i] != b[i]]
        if len(diff) == 1:
            return True
        return len(diff) == 2 and diff[1] == diff[0] + 1 and a[diff[0]] == b[diff[1]] and a[diff[1]] == b[diff[0]]
    if la > lb:
        a, b = b, a
    i = 0
    while i < len(a) and a[i] == b[i]:
        i += 1
    return a[i:] == b[i + 1:]


def _word(w: str) -> str:
    low = w.lower()
    if low in SHORTHAND:
        return SHORTHAND[low]
    if len(low) >= 4 and low.isalpha() and low not in REAL_WORDS and low not in ORDER_WORDS:
        for word in ORDER_WORDS:
            # A four-letter word only as an order word with one letter dropped ("alrm", "timr").
            if low[0] == word[0] and _one_edit(low, word) and (len(low) >= 5 or len(word) == 5):
                return word
    return w


_TOKEN = re.compile(r"[A-Za-z0-9]+")

_FRACTIONS = [
    (re.compile(r"\b(?:an|one) hour and a half\b|\b(?:an|one) and a half hours?\b", re.I), "90 minutes"),
    (re.compile(r"\btwo hours and a half\b|\btwo and a half hours\b", re.I), "150 minutes"),
    (re.compile(r"\bthree hours and a half\b|\bthree and a half hours\b", re.I), "210 minutes"),
    (re.compile(r"\b(?:a|one) quarter of an hour\b|\bquarter of an hour\b", re.I), "15 minutes"),
    (re.compile(r"\bthree quarters of an hour\b", re.I), "45 minutes"),
]
# Review-48 re-check: the same with digits ("2 and a half hours", "3 hours and a half"): SpokenForms.digitHalves.
_DIGIT_HALVES = re.compile(r"\b(\d{1,2})\s+(?:hours?|hrs?)\s+and\s+a\s+half\b|\b(\d{1,2})\s+and\s+a\s+half\s+(?:hours?|hrs?)\b", re.I)

# Fillers that may open an order ("hey", "ok so").
_LEAD = r"^(\W*(?:(?:hey|hi|ok|okay|so|and|also|just|amika|um|uh|oh|well|now|alright|right)\b\W*)*)"
_ASK = r"(?:(?:can|could|would|will) you\s+)?(?:please\s+)?"
_TIME = re.compile(
    r"\b(?:at|by|in)\s+(?:\d|an?\b|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty"
    r"|forty|half|noon|midday|midnight)|\b(?:tomorrow|tonight|today)\b|\bthis (?:morning|afternoon|evening)\b"
    r"|\b\d{1,2}(?::\d{2})?\s*[ap]\.?m\b|\b(?:on )?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b", re.I)
_OPENERS = [
    # "don't let me forget to call Jo", "please don't let me forget about the bins"
    (re.compile(_LEAD + _ASK + r"(?:don'?t|do not) let me forget\s+(to|about)\s+(.+)$", re.I), r"\1remind me \2 \3", False),
    # "make sure I remember to…", "can you make sure I don't forget to…"
    (re.compile(_LEAD + _ASK + r"make sure (?:that )?i (?:remember|don'?t forget|do not forget)\s+(to|about)\s+(.+)$", re.I),
     r"\1remind me \2 \3", False),
    # "give me a nudge in an hour to drink some water", "send me a ping at 5 about the parcel"
    (re.compile(_LEAD + _ASK + r"(?:give|send) me a (?:nudge|ping|shout|heads[- ]up|buzz)\s+(.+)$", re.I), r"\1remind me \2", False),
    # "I need a reminder to call the garage", "set a reminder about the bins at 8"
    (re.compile(_LEAD + _ASK + r"(?:i need|i want|i'd like|can i get|can i have|set|make|create|add) (?:me )?a reminder\s+(to|about)\s+(.+)$", re.I),
     r"\1remind me \2 \3", False),
    # "I need to remember to call the garage at 9" (only with a time: without one it is their own talk)
    (re.compile(_LEAD + r"i (?:need|have|want) to remember\s+(to|about)\s+(.+)$", re.I), r"\1remind me \2 \3", True),
]
# "I have to pick up my prescription at 5pm, can you remind me"
_THEN_ASK = re.compile(
    _LEAD + r"i(?:'ve| have)? (?:have to|need to|got to|gotta|must)\s+(.+?)\s*[,.;]?\s*(?:so\s+)?(?:can|could|would|will) you"
    r"(?: please)? remind me(?: about it| about that| of it| of that| to do it| to do that)?\W*$", re.I)


def canon(text: str) -> str:
    """Their words, in the forms the hands' rules read. Idempotent."""
    if not text:
        return text
    s = text.replace("’", "'")
    s = _TOKEN.sub(lambda m: _word(m.group(0)), s)
    for pattern, repl in _FRACTIONS:
        s = pattern.sub(repl, s)
    s = _DIGIT_HALVES.sub(lambda m: f"{int(m.group(1) or m.group(2)) * 60 + 30} minutes", s)
    m = _THEN_ASK.match(s)
    if m:
        s = f"{m.group(1)}remind me to {m.group(2)}"
    for pattern, repl, needs_time in _OPENERS:
        m = pattern.match(s)
        if m and (not needs_time or _TIME.search(m.group(m.lastindex))):
            s = m.expand(repl)
            break
    return s
