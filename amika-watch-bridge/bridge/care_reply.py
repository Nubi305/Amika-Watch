"""care-after, message E: on a turn the crisis screening flags, no text a mind wrote leaves the Bridge unless the whole of
it is on the closed list of amika-brain's crisis_care.py (bridge/care_words.py, its copy); else they get LINE. Her own
brain already holds itself to that list when it is told before it answers; this covers a flag that comes later (the
screen model, the guard) and a mind that does not know the list. A pure function of the words: it always runs. The turns
of the care episode after it are her brain's (`tend`) and, for any other mind, the apps' (CareReply.swift)."""
from __future__ import annotations

import re
from typing import Any

from .care_hook import care_json
from .care_words import FIXED, KIND, KIND_ASK, LINE, SENTENCE

_SENTENCE, _KIND, _KIND_ASK = re.compile(SENTENCE), re.compile(KIND, re.I), re.compile(KIND_ASK, re.I)


def _squash(text: str) -> str:
    return "".join(text.split())


def passes(text: str) -> bool:
    """Is the whole text kind forms and her fixed care lines? Empty: no."""
    sentences = _SENTENCE.findall(text or "")
    if not sentences or _squash("".join(sentences)) != _squash(text):
        return False
    return all(_KIND.fullmatch(s) or _KIND_ASK.fullmatch(s) or _squash(s) in FIXED for s in sentences)


def may_go_on(out: str, whole: str) -> bool:
    """Her whole reply passes, and what already went out (`out`) is the start of it."""
    return passes(whole) and _squash(whole).startswith(_squash(out))


def flagged(care: Any, screening: Any = None) -> bool:
    """Did any layer flag their words? `care`: the turn's Care or its JSON; `screening`: its flag counts with the card
    switched off too (the switch is for the card, not for what she may say)."""
    care = care_json(care)
    if care and care.get("kind") == "crisis" and care.get("sources"):
        return True
    flag = getattr(screening, "flag", None)
    return flag is not None and flag.is_set()
