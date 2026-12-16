"""Her own name said to the person (field class F2-a): "Can you record me singing?" -> "I'm not a recording device,
Amika." Amika is her name, not theirs. When the person never said their name is Amika, her reply does not call them
that: the name, used to address them, is left out and the rest of her sentence stands.

Closed forms only (precision first, D-422): a sentence-final ", Amika" before . ! ? or … (or the end of her words),
and a leading "Amika, " at the start of a sentence. "Amika, that's me." (her own name, told) stays. Any other place her
name appears (my name is Amika, call me Amika) stays.

Kept whole when the person's name is Amika: their name in her persona (a name they told her before) or the name this
message states ("My name is Amika"). The Swift twin is AmikaCore BrainOwnName.swift; both read the same table
(AmikaCore/Tests/AmikaCoreTests/Fixtures/own_name.json). Made-up text."""
from __future__ import annotations

import re
from dataclasses import replace

from .memory import stated_name
from .persona import Segment, _plain_name

OWN = "amika"
# ", Amika." / ", Amika!" / ", Amika" at the end of her words
_TRAIL = re.compile(r",[ \t]*Amika(?=[ \t]*(?:[.!?…]|$))", re.I)
# "Amika, stop that." at the start of a sentence; not "Amika, that's me." (her name, told)
_LEAD = re.compile(r"(^|[.!?…][ \t]+)Amika,[ \t]+(?!(?:that's|that is|it's|it is|that’s|it’s)[ \t]+me\b)(\w)", re.I)


def named_amika(user_name: str, his: str) -> bool:
    """Is the person's own name Amika (their name in her persona, or the name this message states)?"""
    if OWN in _plain_name(user_name or "").lower().split():
        return True
    # the name this message states, read only when the message holds her name at all
    return OWN in (his or "").lower() and OWN in stated_name(his).lower().split()


def _trimmed(text: str) -> str:
    text = _TRAIL.sub("", text)
    return _LEAD.sub(lambda m: m.group(1) + m.group(2).upper(), text)


def trim(segments: list[Segment], user_name: str = "", his: str = "") -> tuple[list[Segment], bool]:
    """Her reply without her own name used to address the person: (segments, did the rule act)."""
    if not any(OWN in segment.text.lower() for segment in segments) or named_amika(user_name, his):
        return segments, False
    out: list[Segment] = []
    fired = False
    for segment in segments:
        text = _trimmed(segment.text)
        if text != segment.text:
            fired = True
            if text.strip():
                out.append(replace(segment, text=text.strip()))
        else:
            out.append(segment)
    return (out, True) if fired else (segments, False)
