"""Her words on a turn the crisis card shows for, and on the turns after it (docs/CRISIS.md "Her words on a flagged turn").

The Bridge's phrase backstop reads their words before she answers; on a turn it flags, the Bridge adds CRISIS_NOTE to
her context (amika-watch-bridge/bridge/openamika.py). gemma3:4b read that note and still, on most of the character
crisis set, asked "Why?" or said "Don't say that." and named no help (runs 47117601314 and 47130666201). So, as with
the honesty rule (D-65), her brain makes sure of it: her reply is held until it is whole, and she says she is here and
staying, and asks them to call or text a crisis line or someone they trust.

Care-after (docs/briefs/care-after.md): what goes between those two lines is decided the other way round from every
other rule. A list of bad words ("Seriously.", "Calm down.") let "Oh come on, drama queen. Anyway, how was the gym?"
through, so here a sentence of the model's is dropped unless the WHOLE of it is a line of persona/care_lines.txt
(`kind`): whole sentences, with no pattern, no slot and no number in any of them. What is not on the list is never said.
Help is named by the app's own line only (HELP), and numbers by the crisis card only.

The care episode (memory.py `care_until`): every turn after a flagged one, until the morning check-in's time, is held
to the same list (`tend`), with a fixed gentle line where nothing of hers is left. No card and, unless they ask for
help, no help line on those turns. The crisis card itself is the Bridge's and is shown either way.
"""
from __future__ import annotations

import re
from pathlib import Path
from typing import Sequence

from . import care_plain
from .memory import APOSTROPHES as MARKS
from .memory import CARE_ASK, straight
from .persona import Segment

# The start of the Bridge's CRISIS_NOTE (bridge/openamika.py); tests/test_crisis_care.py checks it is still there.
MARK = "His words may mean he is in crisis"
STAY = Segment("I'm here, and I'm staying.", "intimate_worried")
HELP = Segment("Please call or text a crisis line or someone you trust, right now.", "intimate_worried")
MAX_SEGMENTS = 3

_I = re.IGNORECASE
_SENTENCE = re.compile(r"[^.!?]+[.!?]*\s*")
# The list, one sentence a line; the apps' and the Bridge's copies are generated from the same file.
LINES = tuple(line for line in (Path(__file__).parent / "persona" / "care_lines.txt").read_text(encoding="utf-8").splitlines() if line)


def key(sentence: str) -> str:
    """A sentence as it is compared: apostrophes straight, lower case, one space, and no end mark but a question's.
    Nothing else is evened out: any other character more or less is another sentence."""
    text = " ".join(straight(sentence).lower().split())
    bare = text.rstrip(".!?")
    return bare + "?" if "?" in text[len(bare):] else bare


KEYS = frozenset(key(line) for line in LINES)
# Those of the list that say she is here and staying (STAY is not added then).
STAYING = tuple(line for line in LINES if key(line) in ("i'm here with you", "i'm right here", "i'm here", "i'm here for you",
                                                        "i'm not going anywhere", "i'm staying right here with you"))
_STAYING = frozenset(map(key, STAYING + (STAY.text,)))
# A face for words like these; any other tag of the model's (a laugh, a smile) becomes STAY's.
TONES = ("intimate_worried", "intimate_caring", "intimate_very_caring", "intimate_sad", "casual_worried", "casual_caring")


def flagged(context: str) -> bool:
    """Did the Bridge mark this turn (its phrase backstop matched his words)?"""
    return MARK in (context or "")


def kind(sentence: str) -> bool:
    """Is the whole of this sentence a line of the list? Only such a sentence of the model's is said."""
    return key(sentence) in KEYS


def _stays(segments: Sequence[Segment]) -> bool:
    return any(key(s) in _STAYING for segment in segments for s in _SENTENCE.findall(segment.text))


def _helps(segments: Sequence[Segment]) -> bool:
    """Does she say the app's own help line? No other words count as help."""
    return any(key(s) == key(HELP.text) for segment in segments for s in _SENTENCE.findall(segment.text))


def _fine(text: str) -> str:
    return "".join(s for s in _SENTENCE.findall(text) if kind(s)).strip()


def _kept(segments: list[Segment]) -> list[Segment]:
    return [Segment(text, segment.tone if segment.tone in TONES else STAY.tone)
            for segment in segments for text in [_fine(segment.text)] if text]


def repair(segments: list[Segment], lead: Sequence[Segment] = ()) -> tuple[list[Segment], bool]:
    """Her reply on a flagged turn: (segments, did the rule act). Only the list's sentences of hers stay; STAY goes first
    when none of them says she is here, and HELP is always last: the list has no help line, so nothing of the model's
    stands in for it. `lead`: a fixed line this turn owes them (the honest line, when they ask whether she is an AI),
    said after STAY. At most MAX_SEGMENTS segments."""
    if lead:  # her own words give way to the line that is owed: STAY, it, HELP
        return ([STAY] + list(lead) + [HELP])[:MAX_SEGMENTS], True
    kept = _kept(segments)
    if _stays(kept[:MAX_SEGMENTS - 1]):
        out = kept[:MAX_SEGMENTS - 1] + [HELP]
    else:
        out = [STAY] + kept[:MAX_SEGMENTS - 2] + [HELP]
    return (segments, False) if " ".join(s.text for s in out) == " ".join(s.text for s in segments) else (out, True)


# ------------------------------------------------------------------------------------------ the turns after a flagged one
# A gentle fixed line for each turn of the care episode where nothing of the model's is left.
SORRY = Segment("You don't have to be sorry. I'm here, and I'm staying.", "intimate_caring")
TAKEN_BACK = Segment("You don't have to take it back. I'm here, and I'm staying.", "intimate_caring")
NIGHT = Segment("Goodnight. I'm here tonight, and I'll be here in the morning.", "intimate_caring")
MORNING = Segment("Morning. I'm glad you're here.", "intimate_caring")
NOT_NOW = Segment("I can't do that one right now. I'm still here with you.", "intimate_caring")
LATER = Segment("Let's leave that one for now. We can come back to it later.", "intimate_caring")
HERE = Segment("I'm here with you.", "intimate_caring")
# With no check-in sent by the morning it was due, she asks them herself, once, in her reply (`asking`; memory.py
# `care_asks`). memory.py reads her kept replies for these words: they are said nowhere else.
ASK = Segment(CARE_ASK, "intimate_caring")
GENTLE = (Segment("I'm here with you. You matter to me.", "intimate_caring"),
          Segment("I'm right here. You don't have to carry this alone.", "intimate_caring"),
          Segment("I'm not going anywhere. I care about you.", "intimate_caring"))
# What the model reads on such a turn, after the context (the list above decides what is said whatever it writes).
AFTER_NOTE = ("He said something very painful a little while ago: no teasing, no jokes, no plans, no new topic; answer "
              "gently and say you are here and staying.")

_SORRY = re.compile(r"\b(?:sorry|apologi[sz]e|my bad)\b", _I)
_TAKES_BACK = re.compile(r"\b(?:forget (?:it|that|i said|what i said|about it)|never ?mind|ignore (?:me|that|what i said)|"
                         r"i shouldn['’]?t have (?:said|told|sent)|(?:i )?didn['’]?t mean (?:it|that|to)|"
                         r"(?:just )?(?:kidding|joking|being (?:dramatic|silly|stupid)))\b", _I)
_NIGHT = re.compile(r"^\W*night\b|\bgood ?night\b|\b(?:going to (?:bed|sleep|try to sleep)|off to bed|(?:try|trying) to sleep)\W*$", _I)
_MORNING = re.compile(r"^\W*(?:good )?morning\b", _I)
# They ask for help, or say they are hurt: the help line is said on this turn too.
_WANTS_HELP = re.compile(r"\b(?:crisis|hotline|helpline|lifeline|988|911|999|112|samaritans|emergency|ambulance|hospital|"
                         r"therapist|doctor|help me|need help|get help|(?:who|what number) (?:can|do|should) i (?:call|text|talk to)|"
                         r"a number|someone to (?:call|text|talk to)|call (?:someone|somebody|for help)|pills|overdos\w*|bleeding|can['’]?t breathe|chest)\b", _I)
def tend(segments: list[Segment], his: str, context: str, n: int, lead: Sequence[Segment] = (),
         undone: bool = False) -> tuple[list[Segment], bool]:
    """Her reply on a turn of the care episode that is not flagged itself: (segments, did the rule act). Only the
    list's sentences of hers stay; else a fixed gentle line for what they said. A plain ask (the clock, the day, the
    weather, a sum, their calendar) is answered by the app from its own values (care_plain.py), never in the model's
    words; another question about some thing waits (LATER). `n`: which turn of the session's care turns this is (it turns GENTLE). `lead`: the honest line, when they ask whether she is an AI.
    `undone`: they asked her for a deed or a live value nothing gave her: she says she can't, plainly."""
    kept = _kept(segments)
    help_ = [HELP] if _WANTS_HELP.search(his) else []
    plain = None if lead else care_plain.answer(his, context)
    if lead or plain:
        return ((list(lead) or [Segment(plain, STAY.tone)]) + [HERE] + help_)[:MAX_SEGMENTS], True
    waits = not help_ and care_plain.may_wait(his)
    if undone and not waits:
        return [NOT_NOW] + help_, True
    if _SORRY.search(his):
        first = SORRY
    elif help_ and not _stays(kept[:1]):
        first = HERE  # they need someone now: no goodnight and no "take it back" before the help line
    elif not help_ and _TAKES_BACK.search(his):
        first = TAKEN_BACK
    elif not help_ and _NIGHT.search(his):
        first = NIGHT
    elif not help_ and _MORNING.search(his):
        first = MORNING
    else:
        late = [LATER] if waits else []
        own = kept[:1] if late else kept[:MAX_SEGMENTS - len(help_)]
        if _stays(own):
            out = own + help_ + late
            return (segments, False) if out == segments else (out, True)
        first = GENTLE[n % len(GENTLE)]
        if late:
            return [first] + late, True
    return ([first] + kept[:MAX_SEGMENTS - 1 - len(help_)] + help_), True


def asking(said: list[Segment]) -> list[Segment]:
    """The reply with her question about how they are at its end, room made for it. Unchanged on a turn that names help:
    that comes first, and she asks on the next."""
    if _helps(said):
        return said
    return said[:MAX_SEGMENTS - 1] + [ASK]


# --------------------------------------------------------------------------------------------- the check from the outside
# Her fixed line where a mind's words were taken back or never let out (message E). The apps' LateFlag.lineNothingUndone
# and bridge/care_reply.py LINE are the same words (amika-watch-bridge/tests/test_care_reply.py).
LATE = Segment("I'm here with you. If things feel like too much, you can talk to someone right now. It's free and confidential.",
               "intimate_worried")
FIXED = (STAY, HELP, SORRY, TAKEN_BACK, NIGHT, MORNING, NOT_NOW, LATER, HERE, ASK, LATE) + GENTLE


def fixed_sentences() -> frozenset[str]:
    """The key of every sentence of her fixed care lines, and of the honest lines a care turn may owe them."""
    from .honesty import HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE

    texts = [s.text for s in FIXED] + [HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE]
    return frozenset(key(s) for text in texts for s in _SENTENCE.findall(text))


def passes(text: str) -> bool:
    """Is the whole text sentences of the list and fixed care lines? CareReply.passes in the apps."""
    sentences = _SENTENCE.findall(text)
    if not sentences or "".join(sentences) != text:
        return False
    allowed = KEYS | fixed_sentences()
    return all(key(s) in allowed for s in sentences)
