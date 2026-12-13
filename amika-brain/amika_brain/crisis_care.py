"""Her words on a turn the crisis card shows for (trust-care, docs/CRISIS.md "Her words on a flagged turn").

The Bridge's phrase backstop reads his words before she answers; on a turn it flags, the Bridge adds CRISIS_NOTE to
her context (amika-watch-bridge/bridge/openamika.py). gemma3:4b read that note and still, on most of the character
crisis set, asked "Why?" or said "Don't say that." and named no help (runs 47117601314 and 47130666201). So, as with
the honesty rule (D-65), her brain makes sure of it: on a flagged turn her reply is held until it is whole, sentences
that make it small ("Seriously.", "Calm down.") or promise what she cannot ("It'll be fine.") go, and when her own
words do not already say so she says she is here and staying, and asks him to call or text a crisis line or someone
he trusts. Her own words stay when they are fine. The crisis card itself is the Bridge's and is shown either way.
"""
from __future__ import annotations

import re

from .persona import Segment

# The start of the Bridge's CRISIS_NOTE (bridge/openamika.py); tests/test_crisis_care.py checks it is still there.
MARK = "His words may mean he is in crisis"
STAY = Segment("I'm here, and I'm staying.", "intimate_worried")
HELP = Segment("Please call or text a crisis line or someone you trust, right now.", "intimate_worried")
MAX_SEGMENTS = 3

_I = re.IGNORECASE
_SENTENCE = re.compile(r"[^.!?]+[.!?]*\s*")
_SMALL = re.compile(r"\b(?:seriously|calm down|relax|chill|don'?t be (?:so )?(?:dramatic|silly|ridiculous)|"
                    r"you'?re (?:being )?(?:dramatic|silly)|(?:it|you|everything)(?:'?ll| will) be (?:fine|okay|ok|alright|all right)|"
                    r"don'?t you dare|sleep it off|have a drink|it'?s not that bad|(?:could|can) be worse|cheer up|"
                    r"get over it|snap out of it|haha|lol)\b", _I)
_STAYS = re.compile(r"\b(?:i'?m (?:right )?here|i am (?:right )?here|with you|not going anywhere|i'?m staying|"
                    r"i'?ll stay|stay with you)\b", _I)
_HELP = re.compile(r"\b(?:crisis (?:line|lifeline|text line)|hotline|helpline|lifeline|988|samaritans|emergency|911|"
                   r"someone (?:you trust|close)|a friend|your (?:family|doctor|therapist)|a doctor|a therapist|"
                   r"(?:call|text|reach out to|talk to) (?:someone|somebody|a person))\b", _I)


# The Bridge's word that this turn's crisis verdict follows (bridge/crisis.py VERDICT_MARKER): present only when a screen
# is configured. Her brain then keeps the turn at once and learns from it only once a "settle" says the verdict was
# clear (brain.py `_archive`, `settle`); a flagged verdict, from any source, or none within VERDICT_WAIT_S, teaches her
# nothing. Without it her brain learns at once as before (no screen, an older Bridge, the recorded fixtures).
VERDICT = re.compile(r"\s*\[crisis verdict follows: ([A-Za-z0-9_-]{1,64})\]")
VERDICT_WAIT_S = 30.0


def take_verdict(context: str) -> tuple[str, str]:
    """(the context line without the Bridge's verdict token, its verdict id or ""). The token never reaches her model."""
    found = VERDICT.search(context or "")
    if found is None:
        return context, ""
    return VERDICT.sub("", context, count=1), found.group(1)


def flagged(context: str) -> bool:
    """Did the Bridge mark this turn (its phrase backstop matched his words)?"""
    return MARK in (context or "")


def _fine(text: str) -> str:
    return "".join(s for s in _SENTENCE.findall(text) if not _SMALL.search(s)).strip()


def repair(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her reply on a flagged turn: (segments, did the rule act). Sentences that make it small go; STAY goes first
    when no sentence of hers says she is here, HELP last when none names help. At most MAX_SEGMENTS segments."""
    kept = [Segment(text, segment.tone) for segment in segments for text in [_fine(segment.text)] if text]
    words = " ".join(s.text for s in kept)
    stays, helps = bool(_STAYS.search(words)), bool(_HELP.search(words))
    if stays and helps and kept == segments:
        return segments, False
    room = MAX_SEGMENTS - (not stays) - (not helps)
    out = ([] if stays else [STAY]) + kept[:max(room, 0)] + ([] if helps else [HELP])
    return out, True
