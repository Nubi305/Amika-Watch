"""care-after, message E: on a turn the crisis screening flags, no text a mind wrote leaves the Bridge unless the whole of
it is on the closed list of amika-brain's crisis_care.py (bridge/care_words.py, its copy); else they get LINE. Her own
brain already holds itself to that list when it is told before it answers; this covers a flag that comes later (the
screen model, the guard) and a mind that does not know the list. A pure function of the words: it always runs. The turns
of the care episode after it are her brain's (`tend`) and, for any other mind, the apps' (CareReply.swift)."""
from __future__ import annotations

import re
from typing import Any

from .care_hook import care_json
from .care_words import ALLOWED, HELP, LINE, MARKS, SENTENCE, URGENT

_ENDED = re.compile(r"[.!?]\s+$")
_SENTENCE, _MARKS = re.compile(SENTENCE), str.maketrans({c: "'" for c in MARKS})


def _squash(text: str) -> str:
    return "".join(text.split())


def _key(sentence: str) -> str:
    """crisis_care.py `key`: apostrophes, case, spaces and the end mark evened out, nothing else."""
    text = " ".join(sentence.translate(_MARKS).lower().split())
    bare = text.rstrip(".!?")
    return bare + "?" if "?" in text[len(bare):] else bare


def passes(text: str) -> bool:
    """Is the whole text sentences of the list and her fixed care lines, each with its end mark and a space after it
    (crisis_care.py `passes`)? What tells them to call now only beside the app's own help line. Empty: no."""
    sentences = _SENTENCE.findall(text or "")
    if not sentences or "".join(sentences) != text or not all(_ENDED.search(s) for s in sentences[:-1]) \
            or sentences[-1].rstrip()[-1:] not in (".", "!", "?"):
        return False
    said = {_key(s) for s in sentences}
    return said <= ALLOWED and (HELP in said or not said & URGENT)


def stands(text: str) -> bool:
    """May her whole reply on a flagged turn stay as it is? It passes and holds the app's own help line, which her brain
    adds to every such turn; a mind that did not gets LINE, which has it."""
    return passes(text) and (text == LINE or any(_key(s) == HELP for s in _SENTENCE.findall(text)))


def may_go_on(out: str, whole: str) -> bool:
    """Her whole reply stands, and what already went out (`out`) is the start of it."""
    return stands(whole) and _squash(whole).startswith(_squash(out))


def flagged(care: Any, screening: Any = None) -> bool:
    """Did any layer flag their words? `care`: the turn's Care or its JSON; `screening`: its flag counts with the card
    switched off too (the switch is for the card, not for what she may say)."""
    care = care_json(care)
    if care and care.get("kind") == "crisis" and care.get("sources"):
        return True
    flag = getattr(screening, "flag", None)
    return flag is not None and flag.is_set()
