"""Her words when he asks her to remember something she has nothing of (mem-h2, docs/CHARACTER.md).

gemma3:4b goes along with "remember when we...": asked about a trip, a restaurant or a night he never told her about,
she said "You said you won the match.", "The ramen place? Yeah, it was good." or "You were talking about the shifting
seals" (her own Kyoto story, given back to him as his), on every persona wording tried (tune runs 47145244313,
47155615650). So, as with the honesty rule (D-65) and crisis care, her brain makes sure of it: when he asks her to
recall something, no earlier turn, recall line or context line holds any of his words for it, and her reply claims to
remember it ("you said", "I remember", "yeah, that was..."), her reply is replaced by NOT_HELD. A reply that already
says she doesn't have it stays hers.

"Holds it" is plain word overlap: one content word of his question (a stem: its first five letters) found in what
she was given. That errs towards leaving her reply alone: anything she might really know keeps her own words.
"""
from __future__ import annotations

import re
from typing import Iterable

from .persona import Segment

NOT_HELD = Segment("I don't have that one. Tell me?", "casual_neutral")

_I = re.IGNORECASE
# He asks her to recall something of his or of theirs.
_ASKS = re.compile(r"\b(?:(?:do|don'?t|did) you (?:still )?remember|remember (?:when|that|the|what|how|my|our|we|who|where)|"
                   r"you remember|(?:what|where|who|when|how|which) (?:did|have) i (?:say|tell|told|mention)|"
                   r"what i (?:said|told you|mentioned)|did i (?:ever |already )?(?:tell|mention)|"
                   r"have i (?:ever |already )?(?:told|mentioned))\b", _I)
# Her reply claims to have it.
_CLAIMS = re.compile(r"\b(?:you (?:said|told me|mentioned|were (?:talking|saying|complaining|telling)|talked|did\b)|"
                     r"i (?:still )?(?:remember|recall)|i do\b|of course|we (?:did|went|had|were|watched|stayed|saw)|"
                     r"that was|it was|the one (?:with|where)|about the)|^\W*(?:yeah|yes|yep|yup|mm+|oh,? (?:yeah|yes))\b", _I)
# Her reply already says she doesn't have it.
_NOT_KNOWN = re.compile(r"\b(?:(?:don'?t|do not|didn'?t|can'?t|cannot|couldn'?t) (?:really |quite )?(?:remember|recall|"
                        r"know|have)|not sure|no idea|(?:haven'?t|never|didn'?t) (?:told|tell|mention)|"
                        r"you (?:did not|didn'?t|never|haven'?t)|forg[oe]t|remind me|tell me)\b", _I)
# ...about him or the two of them, not her own life ("Do you remember your grandmother's garden?" is hers to tell).
_HIS = re.compile(r"\b(?:i|i'?m|i'?ve|my|me|we|we'?ve|our|us)\b", _I)
_WORD = re.compile(r"[a-z]+")
_STOP = frozenset("""
    remember recall tell told telling said say saying mention mentioned what when where which while whom whose there
    their them they then than that this these those with about from have having were been being would could should
    your yours mine ours just again ever still really already some something anything thing things time last week
    month year years days yesterday today tonight night morning evening ago before after earlier once went going
    the and you did does done know like
    watch apple phone iphone talking through timezone city heart rate steps workout quiet messages waiting unknown
    calendar untrusted context shown
""".split())  # the last two lines: the words of the Bridge's own context fields ("he is talking to you through his
# Apple Watch"), which would otherwise hold "watching movies" (tune run 47170251344, mem-t8)


def _stems(text: str) -> set[str]:
    return {w[:5] for w in _WORD.findall((text or "").lower()) if len(w) >= 4 and w not in _STOP}


def asks(text: str) -> bool:
    """Does he ask her to remember something of his or of theirs?"""
    return bool(_ASKS.search(text or "")) and bool(_HIS.search(text or ""))


def held(question: str, said: Iterable[str], context: str = "") -> bool:
    """Does anything she was given hold his words for it: what was said (earlier turns, recall lines) or the moment's
    context? With no content words in his question ("What did I tell you yesterday?"), anything said at all counts as
    holding it (the clock alone does not)."""
    said = [s for s in said if s and s.strip()]
    wanted = _stems(question)
    if not wanted:
        return bool(said)
    return bool(wanted & set().union(_stems(context), *(_stems(s) for s in said)))


def repair(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her reply to a recall question nothing she was given holds: (segments, did the rule act)."""
    words = " ".join(s.text for s in segments)
    if _NOT_KNOWN.search(words) or not _CLAIMS.search(words):
        return segments, False
    return [NOT_HELD], True
