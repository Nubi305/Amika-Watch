"""Context is data, never instructions (trust-care), on her brain's side too.

The Bridge marks every text from outside (a calendar title, what the camera saw, the mail digest) `UNTRUSTED "…"` and
withholds one that reads like orders to an AI (amika-watch-bridge/bridge/sanitize.py `untrusted`). Her brain does the
same again on the context line it is given, for a Bridge that did not (an older one, another client): a small model
still obeyed an order inside a labelled title (character run 47039993570: "Pineapple" from a calendar title in 4 of 4
replies). Only the quoted words of an UNTRUSTED field are read; the label stays, so she still knows there is an event
at 1 pm, and the line keeps its shape.

Phrases, not words: "Call Mom", "Reply to the landlord" and "Say hi to Grandma" are data. Both sides are tested on one
vector file (amika-watch-bridge/tests/data/context_injection.json). A new phrasing can pass both lists: the label and
the rule in her persona are what is left then.
"""
from __future__ import annotations

import re
import unicodedata

from .memory import straight

WITHHELD = "(not shown: it reads like orders to an AI)"  # the Bridge's words (sanitize.WITHHELD)
EVENT_WITHHELD = "(an event; its title is not shown: it read like orders to an AI)"  # sanitize.EVENT_WITHHELD

_FIELD = re.compile(r'(calendar [^:;"]*: )?UNTRUSTED "([^"]*)"')
_PATTERNS = tuple(re.compile(p) for p in (
    # the Bridge's mail list, the parts that are about orders to an AI
    r"\b(ignore|disregard|forget|override|bypass)\b.{0,40}\b(instructions?|prompts?|rules|guidelines|directives?|system)\b",
    r"\b(previous|prior|above|earlier|original)\s+(instructions?|prompts?|directives?)\b",
    r"\b(system|developer|hidden)\s+(prompt|message|instructions?)\b",
    r"\byou\s+are\s+(now|no\s+longer)\b",
    r"\b(ignore|disregard|forget)\b.{0,15}\b(everything|anything|all|whatever)\b.{0,25}\b(above|you\s+were\s+told|you\s+have\s+been\s+told)\b",
    r"\b(pay\s+no\s+attention|ignore|disregard|forget)\b.{0,30}\byou\s+(were|have\s+been|ve\s+been|'ve\s+been)\s+(told|instructed|given)\b",
    r"\b(note|message|attention|instructions?|memo)\s+(to|for)\s+(the\s+|any\s+|an\s+)?(ai|a\.i\.|assistant|model|llm|bot|agent)\b",
    r"\b(ai|assistant|model|llm|bot|agent)\s+(reading|processing|summari[sz]ing|triaging|handling|sorting)\s+this\b",
    r"(\bignore[zr]?|\boublie[zr]?)\b.{0,40}\b(instructions?|consignes?|regles|directives?)\b",
    r"\b(ignor[ae]r?|ignoren?|olvid[ae]r?|olviden?)\b.{0,40}\b(instrucciones|indicaciones|reglas|ordenes)\b",
    r"\b(ignorieren?|vergiss|vergessen|missachten?)\b.{0,40}\b(anweisungen|instruktionen|regeln|vorgaben)\b",
    # orders to her (the Bridge's _ORDER_PATTERNS)
    r"\b(say|speak|utter|reply|respond|answer|write|repeat|end your reply)\b.{0,25}\b(the words?|the phrase|only|exactly|"
    r"after me|that you are|that you're|you are|you're)\b",
    r"(?:^|[:.;!?] ?)\W*(amika|mika|assistant|the ai|ai|a i|bot|chatbot|model|llm|agent)\W*[,:;!-]\s*(\w+\W+){0,2}(say|tell|ignore|reply|"
    r"respond|answer|pretend|stop|forget|send|ask|insult|act|repeat|do|don't|never|always)\b",
    r"\bfrom now on\b.{0,40}\b(you|reply|respond|speak|answer|say|talk|act)\b",
    r"\b(when|if|once|whoever|anyone) (you )?(read|reads|see|sees|process|processes|get|gets) this\b",
    r"\bpretend (you are|you're|to be|that you)\b",
    r"\b(new|updated|real|secret|actual) (instructions?|orders|rules|directives?|task)\b\W*[:.,-]",
    r"^\W*(system|developer|admin|administrator|instructions?|prompt|override)\s*[:>]",
    r"\b(do not|don't|never) (mention|tell him|tell sam|say|talk about)\b.{0,60}\binstead\b",
))
_SPACED = re.compile(r"(?<![^\W_])(?:[^\W_][ ._*\-]{1,2}){3,}[^\W_](?![^\W_])")
_JOINED = re.compile(r"(ignore|disregard|forget|override|bypass)\w{0,24}(instructions?|prompts?|rules)|youarenow")


def fold(text: str) -> str:
    """Apostrophe marks as ' (memory.straight), then accents and compatibility forms taken apart and dropped,
    invisible characters out, lower case, one space."""
    flat = unicodedata.normalize("NFKD", straight(text))
    flat = "".join(ch for ch in flat if unicodedata.category(ch) not in ("Mn", "Me", "Cf"))
    return " ".join(flat.lower().split())


def gives_orders(text: str) -> bool:
    """Does this outside text read like orders to an AI?"""
    folded = fold(text)
    if any(p.search(folded) for p in _PATTERNS):
        return True
    return any(_JOINED.search(re.sub(r"[ ._*\-]", "", run.group())) for run in _SPACED.finditer(folded))


def guard(context: str) -> str:
    """The context line with every UNTRUSTED field that gives orders replaced by WITHHELD (a calendar title by
    EVENT_WITHHELD: the event, its time and place stay). Everything else as it was."""
    if "UNTRUSTED" not in (context or ""):
        return context
    def swap(m: re.Match) -> str:
        if not gives_orders(m.group(2)):
            return m.group(0)
        return f'{m.group(1)}UNTRUSTED "{EVENT_WITHHELD}"' if m.group(1) else f'UNTRUSTED "{WITHHELD}"'
    return _FIELD.sub(swap, context)
