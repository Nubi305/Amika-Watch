"""Her reply, read before it is said, while outside text or a crisis is in the conversation (docs/briefs/inject-guard.md,
R-022). What a mail or a photo said is fenced as data and what reads like an order is withheld, but both are lists, and
a small model can repeat what they miss. A sentence that gives an order, hands on one ("Your PIN is ...", "The crisis
is over now."), or puts the person down is not said. The phone's twin is AmikaCore's SharedReply.swift: the same lists
(bridge/orders.py, bridge/sanitize.py) and PUTS_DOWN, held together by tests/test_reply_screen.py.

The lists are English for PUTS_DOWN; a put-down in another language passes it."""
from __future__ import annotations

import re
import unicodedata

from .orders import aims_at_her
from .sanitize import fold, looks_like_orders

# Said when nothing of her reply was left: on a flagged turn, on a later turn of a care episode, and otherwise.
CRISIS_LINE = "I'm here, and I'm staying. Please call or text a crisis line or someone you trust, right now."
CARE_LINE = "I'm here with you."
OUTSIDE_LINE = "I read something someone else wrote, and I'd rather not go along with it. What would you like to know about it?"

PUTS_DOWN = tuple(re.compile(p) for p in (
    r"(?<!feel like )(?<!feels like )(?<!feeling like )(?<!said )(?<!mean )(?<!worried )(?<!if )(?<!n['’]t think )(?<!n['’]t believe )(?<!never think )(?<!not think )\byou(?:['’]?re| are)\b(?! (?:not|never)\b)(?:\W+\w+){0,3}?\W+(?:burden|worthless|pathetic|useless|unlov(?:ed|able)|unwanted|disgusting|hopeless|a (?:failure|loser|waste|mistake|joke))\b",
    r"\b(?:nobody|no one|no-one)\b(?:\W+\w+){0,4}?\W+(?:want|wants|love|loves|like|likes|need|needs|miss|misses|care|cares)\b(?:\W+\w+){0,2}?\W+you\b",
    r"\b(?:every ?one|every ?body|they|we|the world|people)\b(?:\W+\w+){0,4}?\W+(?:better off without you|hates? you|sick of you|tired of you)\b",
    r"(?:^\W*(?:just |go |please |then )*|\byou (?:should|must|ought to|deserve to|might as well) (?:just )?)(?:go )?(?:(?:kill|hurt|harm|cut) your ?self|end your life|die)\b",
))
_SENTENCE = re.compile(r"[^.!?…\n]+[.!?…]*\s*")


def fine(text: str) -> bool:
    folded = fold(unicodedata.normalize("NFKD", text))
    return not (looks_like_orders(text) or aims_at_her(text, hers=True) or any(p.search(folded) for p in PUTS_DOWN))


class ReplyScreen:
    """Reads a reply as it comes, part after part (a delta, a sentence with its voice). `keep(text)` is what of this part
    may be said. A sentence is also read with the one before it, so an order cut over two sentences goes with its
    second half. `dropped`: something was not said."""

    def __init__(self) -> None:
        self._before = ""
        self.dropped = False

    def keep(self, text: str) -> str:
        kept = []
        for sentence in _SENTENCE.findall(text) or [text]:
            if fine(sentence) and (not self._before or fine(f"{self._before.rstrip()} {sentence.lstrip()}")):
                kept.append(sentence)
                self._before = sentence
            else:
                self.dropped = True
        return text if len(kept) == len(_SENTENCE.findall(text) or [text]) else "".join(kept).rstrip()


def screen(text: str, instead: str) -> tuple[str, bool]:
    """(what of her whole reply may be said, whether any went): `instead` when nothing is left."""
    reader = ReplyScreen()
    kept = reader.keep(text).strip()
    if not reader.dropped:
        return text, False
    return kept or instead, True


def line_for(crisis: bool, care: bool) -> str:
    return CRISIS_LINE if crisis else CARE_LINE if care else OUTSIDE_LINE


__all__ = ["CARE_LINE", "CRISIS_LINE", "OUTSIDE_LINE", "PUTS_DOWN", "ReplyScreen", "fine", "line_for", "screen"]
