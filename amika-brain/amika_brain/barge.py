"""Barge-in: he cut her off, so her history keeps only what he heard (docs/briefs/barge-in.md).

The Bridge tells her brain of a cut with the `interrupt` event ({turn_id, heard, my_partial}) the moment it happens,
and again, for OpenAmika's protocol, with `my_partial` on the next `message`. `heard` is what had played of her reply
when he cut in (the Bridge's bridge/interruption.py `heard`, placed by the app's `played_ms`); `my_partial` is only the
last few words before the cut (`anchor`). Either way her reply is cut there: the sentences he heard stay whole with
their tone, the one he cut into keeps the words he heard and ends in a dash, and nothing after it is kept. A reply he
heard none of is not hers to remember at all.

So "what were you saying?" is answered from what he heard, and the next message's context says where she was cut off
(`note`), so she does not repeat as said what he never heard.
"""
from __future__ import annotations

import re
from typing import Optional, Sequence

from .persona import Segment

DASH = "—"
_WORD = re.compile(r"[\w']+", re.UNICODE)


def _norm(word: str) -> str:
    return "".join(_WORD.findall(word.lower()))


def _words(segments: Sequence[Segment]) -> list[tuple[int, str]]:
    """(segment index, word) for every word of her reply, in order."""
    return [(index, word) for index, segment in enumerate(segments) for word in segment.text.split()]


def _find(haystack: list[str], needle: list[str], near: Optional[int]) -> Optional[int]:
    """The end (exclusive) of `needle` in `haystack`: the occurrence ending nearest `near`, or the first one."""
    if not needle or len(needle) > len(haystack):
        return None
    ends = [start + len(needle) for start in range(len(haystack) - len(needle) + 1)
            if haystack[start:start + len(needle)] == needle]
    if not ends:
        return None
    return min(ends, key=lambda end: abs(end - near)) if near is not None else ends[0]


def cut_point(segments: Sequence[Segment], heard: str = "", my_partial: str = "") -> Optional[int]:
    """How many words of her reply he heard. None when neither `heard` nor `my_partial` places the cut in it."""
    words = [_norm(word) for _index, word in _words(segments)]
    if heard.strip():
        said = [w for w in (_norm(word) for word in heard.split()) if w]
        # The words he heard as her reply has them: the last few of them, found nearest where they should end. The
        # Bridge's sentences can differ from her segments in spacing or a cleaned mark, so the count alone is the
        # fallback, never more than her reply.
        for size in (4, 3, 2, 1):
            end = _find(words, said[-size:], len(said)) if len(said) >= size else None
            if end is not None:
                return end
        return min(len(said), len(words))
    if my_partial.strip():
        anchor = [w for w in (_norm(word) for word in my_partial.split()) if w]
        for size in range(len(anchor), 0, -1):
            end = _find(words, anchor[-size:], None)
            if end is not None:
                return end
    return None


def cut(segments: Sequence[Segment], count: int) -> list[Segment]:
    """Her reply up to its `count`-th word: whole segments keep their tone; the one cut into ends in a dash."""
    kept: list[Segment] = []
    left = max(0, count)
    for segment in segments:
        words = segment.text.split()
        if left <= 0:
            break
        if left >= len(words):
            kept.append(segment)
            left -= len(words)
            continue
        kept.append(Segment(" ".join(words[:left]).rstrip(",;:") + DASH, segment.tone))
        left = 0
    return kept


def note(kept: Sequence[Segment]) -> str:
    """For the next message's context: she was cut off, and what he heard of her."""
    if not kept:
        return ("[He cut you off before he heard any of your last reply. He heard none of it: do not tell him what it "
                "said as if he had.]")
    heard = " ".join(segment.text for segment in kept)
    return (f'[He cut you off. Of your last reply he heard only: "{heard}". He did not hear the rest. If he asks what '
            "you were saying, say back only those words he heard, in your own way, then ask whether he wants you to go "
            "on. Do not go on until he says yes, and never repeat words he did not hear as if he had heard them.]")
