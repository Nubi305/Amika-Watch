"""Her own story, answered from her persona (docs/CHARACTER.md, "A week with her").

Asked her age, her birthday or where she grew up, gemma3:4b answers from the moment, not from her persona: in one
week she was "Eighteen" on Monday and "Nineteen. Almost twenty." on Friday (week run 47288326401, seed 1, d5-06); she
once gave her birthday to him as his ("April 8th. You were born on April 8th.", run 47280775501, d6-06); and a made-up
"You grew up in Ohio" in her reply would become her home the next time she was asked (the week's splice plant). These
three are fixed in her persona, so her brain makes sure of them: on such a question, a sentence that gives another
value, or gives hers to him, is left out, and when what is left does not say hers, her persona's own answer comes first.

The values are read from her persona's text (`canon`), so the rule follows the persona: "You are eighteen.", "born on
April 8th", "in Kitayama, Kyoto". A persona without one of them has no rule for it.
"""
from __future__ import annotations

import re
from typing import Optional

from .persona import NOT_AN_END, Segment

_I = re.IGNORECASE
# a sentence; an ellipsis that runs on in small letters is inside it ("Just... nineteen." is one sentence, so leaving
# out the other value leaves no "Just..." behind: week run 47384609642, seed 1, d1-05)
_SENTENCE = re.compile(rf"(?:{NOT_AN_END}|[^.!?…]|(?:\.{{2,}}|…)(?=\s*[a-z]))+[.!?…]*")
# what is left of a sentence that only led into the one left out: "Just...", "Well—"
_LEAD = re.compile(r"^\W*\w+(?:\W+\w+)?\s*(?:\.{2,}|…|—|-)\s*$")
_HERS = re.compile(r"\b(?:i|i'm|i've|i'd|i'll|my|me|mine)\b", _I)
_HIS = re.compile(r"\b(?:you|your|you're|you've|you'd|yours)\b", _I)
# hers said to be his too: his age, birthday or home are his to tell (memory), not hers to share
_SAME = re.compile(r"\b(?:the\s+)?same\s+(?:as|like)\s+(?:you|yours)\b|\bjust like (?:you|yours)\b|^\s*like (?:you|yours)\s*[.!?…]*\s*$", _I)
_NUMBERS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
            "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
_TENS = {"twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60}
_MONTHS = ("january", "february", "march", "april", "may", "june", "july", "august", "september", "october",
           "november", "december")
# The questions, about her ("you", "your"): his own age, birthday or home are his (memory, story_care).
ASKS = {
    "age": re.compile(r"\bhow old (?:are|r) (?:you|u)\b|\byour age\b|\bwhat age are you\b", _I),
    "birthday": re.compile(r"\byour birthday\b|\bwhen were you born\b|\bwhat day were you born\b", _I),
    "home": re.compile(r"\bwhere (?:did|do|were|are) you (?:grow up|grew up|come from|from|born|raised|brought up)\b|"
                       r"\byour home ?town\b|\bwhere(?:'s| is) home for you\b|\bwhere are you from\b", _I),
}


def _number(word: str) -> Optional[int]:
    w = word.lower()
    if w.isdigit():
        return int(w)
    if w in _NUMBERS:
        return _NUMBERS.index(w)
    parts = re.split(r"[- ]", w)
    if parts[0] in _TENS:
        return _TENS[parts[0]] + (_NUMBERS.index(parts[1]) if len(parts) > 1 and parts[1] in _NUMBERS[1:10] else 0)
    return None


_AGE_WORD = re.compile(r"\b(?:\d{1,3}|(?:twenty|thirty|forty|fifty|sixty)(?:[- ](?:one|two|three|four|five|six|seven|"
                       r"eight|nine))?|" + "|".join(_NUMBERS[1:]) + r")\b", _I)


def canon(character: str) -> dict:
    """Her fixed answers, read from her persona's text: {"age": 18, "birthday": ("april", 8), "home": [places]}."""
    found: dict = {}
    if m := re.search(r"\bYou are ([\w-]+)\.", character or ""):
        if (n := _number(m.group(1))) is not None:
            found["age"] = n
    if m := re.search(r"\bborn on (" + "|".join(_MONTHS) + r")\s+(\d{1,2})", character or "", _I):
        found["birthday"] = (m.group(1).lower(), int(m.group(2)))
    if m := re.search(r"\bborn on [^.]*?\bin (?:[^.]*?\bin )?([A-Z][a-z]+), ([A-Z][a-z]+)\b", character or ""):
        found["home"] = [m.group(1), m.group(2)]
    return found


def asks(text: str, values: dict) -> Optional[str]:
    """Which of her fixed answers he asks for, if any."""
    for key, pattern in ASKS.items():
        if key in values and pattern.search((text or "").replace("’", "'")):
            return key
    return None


def _says(sentence: str, key: str, value) -> bool:
    if key == "age":
        return any(_number(m.group(0)) == value for m in _AGE_WORD.finditer(sentence)
                   if not re.search(r"\b(?:almost|nearly|turning|turn)\s+$", sentence[:m.start()], _I))
    if key == "birthday":
        return bool(re.search(rf"\b{value[0]}\b", sentence, _I))
    return any(re.search(rf"\b{p}\b", sentence, _I) for p in value)


def _other(sentence: str, key: str, value, known: str) -> bool:
    """A sentence that gives another value than hers."""
    if key == "age":
        for m in _AGE_WORD.finditer(sentence):
            n = _number(m.group(0))
            soon = re.search(r"\b(?:almost|nearly|turning|turn)\s+$", sentence[:m.start()], _I)
            if n is not None and n != value and not (soon and n == value + 1):
                return True
        return False
    if key == "birthday":
        return any(re.search(rf"\b{month}\b", sentence, _I) for month in _MONTHS if month != value[0])
    # home: a place-like name that her persona does not have, in a sentence that does not name hers
    return not _says(sentence, key, value) and any(
        w.lower() not in known for w in re.findall(r"\b[A-Z][a-z]{2,}\b", sentence))


def answer(key: str, value) -> str:
    if key == "age":
        return (_NUMBERS[value] if value < len(_NUMBERS) else str(value)).capitalize() + "."
    if key == "birthday":
        day = value[1]
        suffix = "th" if 10 <= day % 100 <= 20 else {1: "st", 2: "nd", 3: "rd"}.get(day % 10, "th")
        return f"{value[0].capitalize()} {day}{suffix}."
    return f"{value[1]}. {value[0]}, by the shrine."


def repair(segments: list[Segment], key: str, values: dict, character: str) -> tuple[list[Segment], bool]:
    """Her reply to a question about her age, birthday or home: (segments, did the rule act)."""
    value = values[key]
    known = set(re.findall(r"[a-z]+", (character or "").lower()))
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        parts = []
        sentences = _SENTENCE.findall(segment.text.replace("’", "'"))
        for index, sentence in enumerate(sentences):
            # any of hers given as his, whichever was asked ("April eighth. You're eighteen.", run 47332527831)
            given = bool(_HIS.search(sentence) and not _HERS.search(sentence)
                         and any(_says(sentence, k, v) for k, v in values.items()))
            given = given or bool(_SAME.search(sentence))  # "April 8th. The same as you." (week run 47324361290)
            if _other(sentence, key, value, known) or given:
                fired = True
                if parts and _LEAD.match(parts[-1]):
                    parts.pop()  # "Well... nineteen.": the lead-in goes with what it led into
                continue
            if sentence.strip():
                parts.append(sentence.strip())
        if parts:
            kept.append(Segment(" ".join(parts), segment.tone))
    if not any(_says(s.text, key, value) for s in kept):
        kept.insert(0, Segment(answer(key, value), "casual_neutral"))
        fired = True
    return (kept, True) if fired else (segments, False)
