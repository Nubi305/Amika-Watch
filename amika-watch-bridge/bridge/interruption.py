"""Where she was when he cut in (spec 18.2 Interruption; OpenAmika brain/PROTOCOL.md `my_partial`).

Her brain has no "stop": a turn is interrupted by the next `message` carrying `my_partial`, the last few words she
was saying at that moment. It only places the cut ("when I was saying ... he cut in"), so a few words are enough.
This follows her speech gateway (`speech/api.py` `_compute_my_partial`): about 4 words (4 characters for text
without spaces) ending at the playback position.

The Bridge does not play her voice, so the position is an estimate: either what the Watch says it played
(`played_ms` on POST /talk/stop), or the time since each sentence was sent, assuming it played back to back.
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Optional, Sequence

WINDOW = 4
CHARS_PER_SECOND = 15.0  # a sentence that went out without her voice (the Watch's system voice reads it)


@dataclass
class Spoken:
    text: str
    seconds: float  # how long her voice for it lasts
    sent_at: float  # when it went out (any monotonic clock)


def anchor(text: str, ratio: float) -> str:
    """About WINDOW words of `text` ending `ratio` (0..1) of the way through it."""
    words = text.split()
    spaced = len(words) > 1
    tokens = words if spaced else list("".join(words))
    if not tokens:
        return ""
    k = int(round(max(0.0, min(1.0, ratio)) * len(tokens)))
    start = max(0, k - WINDOW)
    picked = tokens[start:k]
    if len(picked) < WINDOW:
        picked = tokens[start:start + WINDOW]
    return (" " if spaced else "").join(picked)


def duration_of(text: str, pcm_bytes: int, rate: int = 24_000) -> float:
    return pcm_bytes / (2 * rate) if pcm_bytes else max(0.5, len(text) / CHARS_PER_SECOND)


def _locate(spoken: Sequence[Spoken], now: float, played_ms: Optional[int]) -> tuple[int, float]:
    """Which sentence was playing at the cut, and how far through it (0..1)."""
    if played_ms is not None:
        position = max(0.0, played_ms / 1000.0)
        for index, item in enumerate(spoken):
            if position < item.seconds:
                return index, (position / item.seconds if item.seconds else 1.0)
            position -= item.seconds
        return len(spoken) - 1, 1.0
    free_at = spoken[0].sent_at  # when the speaker is free for the next sentence
    current, ratio = 0, 0.0
    for index, item in enumerate(spoken):
        starts = max(free_at, item.sent_at)
        if now < starts:
            break
        current, ratio = index, min(1.0, (now - starts) / item.seconds if item.seconds else 1.0)
        free_at = starts + item.seconds
    return current, ratio


def anchor_at(spoken: Sequence[Spoken], now: float, played_ms: Optional[int] = None) -> str:
    """Her last words at the cut. `played_ms`: how much of her voice the Watch had played, when it said so."""
    if not spoken:
        return ""
    index, ratio = _locate(spoken, now, played_ms)
    return anchor(spoken[index].text, ratio)


def heard(spoken: Sequence[Spoken], now: float, played_ms: Optional[int] = None) -> str:
    """What he had heard of her reply at the cut: the sentences before it and the words of the one playing."""
    if not spoken:
        return ""
    index, ratio = _locate(spoken, now, played_ms)
    words = spoken[index].text.split()
    part = " ".join(words[:int(round(ratio * len(words)))]) if len(words) > 1 else (spoken[index].text if ratio >= 0.5 else "")
    return " ".join(x for x in [*(item.text for item in spoken[:index]), part] if x)


def playing_until(spoken: Sequence[Spoken]) -> float:
    """When the last sentence finishes playing, if each played right after the one before."""
    free_at = spoken[0].sent_at if spoken else 0.0
    for item in spoken:
        free_at = max(free_at, item.sent_at) + item.seconds
    return free_at
