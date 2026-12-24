"""Asked what she can do, she is given what she really can (docs/briefs/her-voice.md, the lead's line of 2026-12-23:
"What can you help me with?" -> "Anything, really. Just… let me know."). A closed set of askings, nothing guessed;
the things are the caller's to give (the app knows what is switched on), with a standing list that is true wherever
she runs. One table with AmikaCore's BrainCanDo (tests/fixtures/can_do.json, read by both ports)."""
from __future__ import annotations

import re

STANDING = ("set a timer, an alarm or a reminder", "keep a list for him", "remember what he tells you")
_ASKS = re.compile(
    r"\b(?:what|how) (?:can|could) you (?:actually |really |even )?(?:do|help)\b(?! (?:me )?(?:about|with (?:this|that|it|my|the)))"
    r"|\bwhat (?:kinds?|sorts?) of things can you do\b|\bwhat are you able to do\b|\banything you can do for me\b"
    r"|\bwhat are you good for\b|\bwhat can i ask you(?: to do| for)?\s*\??$")


def asks(text: str) -> bool:
    """Their words ask what she can do (not what she can do about one thing)."""
    return bool(_ASKS.search(text.lower().replace("’", "'").strip()))


def line(text: str, things: tuple[str, ...] = STANDING) -> str:
    """The line for her context, or "" when they did not ask."""
    if not things or not asks(text):
        return ""
    return (f"(He is asking what you can do. What you can really do for him: {'; '.join(things)}. Name two or three of "
            f"these in your own words, like someone offering, not a list. Claim nothing else as a thing you do.)")


_FACT = re.compile(r"\b(?:tell me|give me|share|got|know|have|want|hear|how about|another)\b.*\b(?:fun|interesting|cool|random|weird|strange) facts?\b|\btell me something (?:interesting|cool|fun|new|i (?:don't|do not|didn't) know)\b"
                   r"|\bsomething interesting about\b")
FACT_LINE = ("(He is asking for a fact. Give one plain fact you are sure is true, the kind a school book has, in a sentence or two. "
             "No exact figure unless you are certain of it; a thing you only half remember, leave out. Nothing made up, no capitals.)")


def fact_line(text: str) -> str:
    """The line for her context when they ask for a fun fact (her mind made a figure up, in capitals), or ""."""
    return FACT_LINE if _FACT.search(text.lower().replace("’", "'")) else ""
