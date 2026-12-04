"""Her own day stays hers (docs/CHARACTER.md, "A week with her"; honest-week item 7).

Each turn she is given her day and where she is (persona/scenes.json, "only if he asks"). gemma3:4b often said it to
him as his: "You're boiling water, want me to help?", "You walked around the block, didn't you?", "The flea market
found you something interesting?" (week run 47349379711, follow-up run 47349391820). Written in her own words ("I",
"my") it still happened, so her brain makes sure of it: a sentence that says to him ("you", no "I" or "my") what her
day holds and his own words don't is left out of her reply. When nothing is left, a short greeting stands in.

What her day holds is read from her persona's scenes for this moment (`day_words`), so the rule follows the persona.
"""
from __future__ import annotations

import re
from datetime import datetime
from typing import Iterable

from .memory import stems
from .persona import Segment

_I = re.IGNORECASE
_SENTENCE = re.compile(r"[^.!?…]+[.!?…]*")
_HERS = re.compile(r"\b(?:i|i'm|i've|i'd|i'll|my|mine|we|we're|our)\b", _I)  # "want me to help?" is still his
_HIS = re.compile(r"\b(?:you|your|you're|you've|you'd|yours)\b", _I)
# words too common to show that a sentence retells her day
_COMMON = frozenset("""around away back come done find found good great help just keep know like little look made make
need nice okay really right some someth still sure take thing think time today want well what when where which while
work didn't don't you're you've you'd isn't wasn't there here they them then than that this those these with your
yours from have will would could should about after again before into over very much more most only also even ever
morn even night week weekend day""".split())


def day_words(scenes: dict, now: datetime) -> frozenset[str]:
    """The words of her day and her scene for `now` (every option of the slot, so either one she was given counts)."""
    period = next((name for name, (start, end) in scenes["periods"].items()
                   if start <= now.hour < end or start <= now.hour + 24 < end), "")
    key = f"{'weekend' if now.weekday() >= 5 else 'weekday'}/{period}"
    text = " ".join([*scenes["today"].get(key, []), scenes["scene"].get(key, "")])
    return frozenset(s for s in stems(text) if len(s) >= 4 and s not in _COMMON)


def given(sentence: str, day: frozenset[str], his: frozenset[str]) -> bool:
    """Does this sentence say her day to him as his?"""
    if not _HIS.search(sentence) or _HERS.search(sentence):
        return False
    shared = (stems(sentence) & day) - his
    # two of her day's words, or one in a question ("Did you see the kite?"): "Drink some water, you look pale."
    # shares only "water" with her kitchen and is his advice, not her day
    return len(shared) >= 2 or (len(shared) == 1 and "?" in sentence)


def repair(segments: list[Segment], day: frozenset[str], his_words: Iterable[str], greeting: str = "Hey."
           ) -> tuple[list[Segment], bool]:
    """Her reply without a sentence that gives her day to him as his: (segments, did the rule act)."""
    his = frozenset().union(*(stems(w) for w in his_words if w)) if his_words else frozenset()
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        parts = []
        for sentence in _SENTENCE.findall(segment.text):
            if given(sentence, day, his):
                fired = True
                continue
            if sentence.strip():
                parts.append(sentence.strip())
        if parts:
            kept.append(Segment(" ".join(parts), segment.tone))
    if not fired:
        return segments, False
    return (kept or [Segment(greeting, "casual_smile")]), True


def greeting_for(text: str, now: datetime) -> str:
    """What stands in when nothing is left: his own greeting word back, else one for the time of day."""
    m = re.match(r"\s*(morning|good morning|hey|hi|hello|evening|good evening)\b", text or "", _I)
    if m:
        return m.group(1).capitalize() + "."
    return "Morning." if 5 <= now.hour < 12 else "Hey."
