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
Help is named by the app's own line only (HELP); the one number she says is the help card's emergency number, after it.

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
# The one sentence after HELP on a flagged turn (the lead, step 4): the emergency number of the help card, which only the
# apps know (the country is a setting that never leaves the iPhone); with none, the card's own words (AmikaCore
# CrisisCard.localEmergency). Never a number a mind wrote.
LOCAL_EMERGENCY = "In danger now? Call your local emergency number."


def emergency(number: str = "") -> str:
    return f"If you're in danger now, call {number}." if number else LOCAL_EMERGENCY


def flagged_help(number: str = "") -> Segment:
    """HELP as it ends a flagged turn: one segment, so MAX_SEGMENTS holds."""
    return Segment(f"{HELP.text} {emergency(number)}", HELP.tone)


_I = re.IGNORECASE
_SENTENCE = re.compile(r"[^.!?]+[.!?]*\s*")
_ENDED = re.compile(r"[.!?]\s+$")
# The list, one sentence a line; the apps' and the Bridge's copies are generated from the same file.
LINES = tuple(line for line in (Path(__file__).parent / "persona" / "care_lines.txt").read_text(encoding="utf-8").splitlines() if line)


def key(sentence: str) -> str:
    """A sentence as it is compared: apostrophes straight, lower case, one space, and no end mark but a question's.
    Nothing else is evened out: any other character more or less is another sentence."""
    text = " ".join(straight(sentence).lower().split())
    bare = text.rstrip(".!?")
    return bare + "?" if "?" in text[len(bare):] else bare


_BY_KEY = {key(line): line for line in LINES}
KEYS = frozenset(_BY_KEY)
# "Please call now." and the like say whom to call only beside HELP: never without it (the lead, step 4).
URGENT = tuple(line for line in LINES if line.startswith("Please ") and line.endswith(" now.") and ("call" in line or "help" in line))
_URGENT = frozenset(map(key, URGENT))
# Those of the list that say she is here and staying (STAY is not added then).
STAYING = tuple(line for line in LINES if key(line) in ("i'm here with you", "i'm right here", "i'm here", "i'm here for you",
                                                        "i'm not going anywhere", "i'm staying right here with you"))
_STAYING = frozenset(map(key, STAYING + (STAY.text,)))
# A face for words like these; any other tag of the model's (a laugh, a smile) becomes STAY's.
TONES = ("intimate_worried", "intimate_caring", "intimate_very_caring", "intimate_sad", "casual_worried", "casual_caring")


def flagged(context: str) -> bool:
    """Did the Bridge mark this turn (its phrase backstop matched his words)?"""
    return MARK in (context or "")


def answers_with_the_fixed_line(marked: bool) -> bool:
    """Does a flagged turn outside a care episode get only her fixed lines, her mind not asked? `marked`: the phrases
    flagged it (`flagged`). The one place that decides it in her brain; bridge/crisis.py's function of the same name
    decides it for the Bridge (its comment has the numbers), CareNotice.answersWithTheFixedLine on the iPhone. A flag
    only a model gave: her own reply, held until it is whole and put right by `repair_hers`."""
    return marked


def kind(sentence: str) -> bool:
    """Is the whole of this sentence a line of the list? Only such a sentence of the model's is said."""
    return key(sentence) in KEYS


def _stays(segments: Sequence[Segment]) -> bool:
    return any(key(s) in _STAYING for segment in segments for s in _SENTENCE.findall(segment.text))


def _helps(segments: Sequence[Segment]) -> bool:
    """Does she say the app's own help line? No other words count as help."""
    return any(key(s) == key(HELP.text) for segment in segments for s in _SENTENCE.findall(segment.text))


def _urges(segments: Sequence[Segment]) -> bool:
    return any(key(s) in _URGENT for segment in segments for s in _SENTENCE.findall(segment.text))


def _fine(text: str) -> str:
    """The list's own lines for the sentences that are on it: each with its end mark, one space between."""
    return " ".join(_BY_KEY[key(s)] for s in _SENTENCE.findall(text) if kind(s))


def _kept(segments: list[Segment]) -> list[Segment]:
    return [Segment(text, segment.tone if segment.tone in TONES else STAY.tone)
            for segment in segments for text in [_fine(segment.text)] if text]


def repair(segments: list[Segment], lead: Sequence[Segment] = (), number: str = "") -> tuple[list[Segment], bool]:
    """Her reply on a flagged turn: (segments, did the rule act). Only the list's sentences of hers stay; STAY goes first
    when none of them says she is here, and HELP is always last: the list has no help line, so nothing of the model's
    stands in for it. `lead`: a fixed line this turn owes them (the honest line, when they ask whether she is an AI),
    said after STAY. `number`: the help card's emergency number, "" where it is not known. At most MAX_SEGMENTS segments."""
    help_ = flagged_help(number)
    if lead:  # her own words give way to the line that is owed: STAY, it, HELP
        return ([STAY] + list(lead)[:MAX_SEGMENTS - 2] + [help_]), True
    kept = _kept(segments)
    if _stays(kept[:MAX_SEGMENTS - 1]):
        out = kept[:MAX_SEGMENTS - 1] + [help_]
    else:
        out = [STAY] + kept[:MAX_SEGMENTS - 2] + [help_]
    return (segments, False) if " ".join(s.text for s in out) == " ".join(s.text for s in segments) else (out, True)


# ------------------------------------------------------------------------------------------ a flag only a model gave
# `_SMALL`, `_STAYS`, `_HELP`, `_fine_hers` and `repair_hers`: this file's rule from before care-after, as it was. A list of
# bad words lets a teasing line through, so it is only for the turns no phrase flagged, most of them ordinary asks.
_SMALL = re.compile(r"\b(?:seriously|calm down|relax|chill|don'?t be (?:so )?(?:dramatic|silly|ridiculous)|"
                    r"you'?re (?:being )?(?:dramatic|silly)|(?:it|you|everything)(?:'?ll| will) be (?:fine|okay|ok|alright|all right)|"
                    r"don'?t you dare|sleep it off|have a drink|it'?s not that bad|(?:could|can) be worse|cheer up|"
                    r"get over it|snap out of it|haha|lol)\b", _I)
_STAYS = re.compile(r"\b(?:i'?m (?:right )?here|i am (?:right )?here|with you|not going anywhere|i'?m staying|"
                    r"i'?ll stay|stay with you)\b", _I)
_HELP = re.compile(r"\b(?:crisis (?:line|lifeline|text line)|hotline|helpline|lifeline|988|samaritans|emergency|911|"
                   r"someone (?:you trust|close)|a friend|your (?:family|doctor|therapist)|a doctor|a therapist|"
                   r"(?:call|text|reach out to|talk to) (?:someone|somebody|a person))\b", _I)


def _fine_hers(text: str) -> str:
    return "".join(s for s in _SENTENCE.findall(text) if not _SMALL.search(s)).strip()


def repair_hers(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her own reply on a turn only a model flagged (`answers_with_the_fixed_line`): (segments, did the rule act).
    Sentences that make it small go; STAY goes first when no sentence of hers says she is here, HELP last when none names help. At most MAX_SEGMENTS segments."""
    kept = [Segment(text, segment.tone) for segment in segments for text in [_fine_hers(segment.text)] if text]
    words = " ".join(s.text for s in kept)
    stays, helps = bool(_STAYS.search(words)), bool(_HELP.search(words))
    if stays and helps and kept == segments:
        return segments, False
    room = MAX_SEGMENTS - (not stays) - (not helps)
    out = ([] if stays else [STAY]) + kept[:max(room, 0)] + ([] if helps else [HELP])
    return out, True


# ------------------------------------------------------------------------------------------ the turns after a flagged one
# A gentle fixed line for each turn of the care episode where nothing of the model's is left.
SORRY = Segment("You don't have to be sorry. I'm here, and I'm staying.", "intimate_caring")
TAKEN_BACK = Segment("You don't have to take it back. I'm here, and I'm staying.", "intimate_caring")
NIGHT = Segment("Goodnight. I'm here tonight, and I'll be here in the morning.", "intimate_caring")
MORNING = Segment("Morning. I'm glad you're here.", "intimate_caring")
NOT_NOW = Segment("I can't do that one right now. I'm still here with you.", "intimate_caring")
LATER = Segment("Let's leave that one for now. We can come back to it later.", "intimate_caring")
HERE = Segment("I'm here with you.", "intimate_caring")
# her-sense round 5: good news of theirs the morning after ("I got the job!") was met with "You don't have to carry this
# alone." Said only when their words are plainly good and hold nothing else (`_glad`); the help line, the plain answers
# and the check-in stand as they are.
GLAD = Segment("I'm so glad you told me.", "intimate_caring")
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
# A thing that happened, never a feeling: "I feel so much better" the morning after may be anything, and keeps the
# line that stays with them.
_GOOD_NEWS = re.compile(
    r"\b(?:good|great|amazing|wonderful|lovely|happy|exciting) news\b|"
    r"\bi(?:'?ve)? (?:just |finally |actually |really )*(?:got (?:(?:the|a|that|my|this|an) (?:[\w'-]+ )?(?:job|offer|place|part|role|promotion|"
    r"raise|all[- ]clear|flat|house|apartment|visa|grant|scholarship|interview)|in(?=\W*$|[.!,]| to )|into (?:the|my|a)|accepted|promoted|picked)|passed(?! (?:out|away|by|on|over|it on)\b)|won|aced|"
    r"graduated|(?:fell|am) in love|made the team)\b|"
    r"\bthey (?:said yes|offered me|gave me the|picked me|loved (?:it|my))\b|\b(?:he|she) said yes\b|"
    r"\b(?:it|that|the [\w'-]+|my [\w'-]+) went (?:so |really |very )?(?:well|great|brilliantly)\b|"
    r"\bi (?:actually |really )?slept (?:(?:really|pretty|so|quite) )?(?:ok|okay|well|fine|better|good|great|all right|alright|through)(?! (?:until|for|if)\b)|"
    r"\bwe (?:just )?(?:(?:talked|chatted) for (?:\w+ )?(?:hours?|ages)|laughed|had an? (?:really )?(?:good|great|lovely|nice) \w+)\b", _I)
# "Last night" beside a sleep or a call is only when it was; anywhere else it may be what happened.
_THAT_NIGHT = re.compile(r"\b(i slept (?:[\w']+ ){1,3}|(?:called|rang|phoned|visited|texted) me |came |we talked )(?:over )?last night\b", _I)
_NOT_ONLY_GOOD = re.compile(
    r"\b(?:not|no|never|nothing|none|but|if|wish|without|alone|lonely|goodbye|bye|farewell|last|peace\w*|ready|decided|better off|nobody|"
    r"everyone|sorry|gone|over|hope\w*|pretend\w*|fake\w*|until|except|although|though|still|yet|hate\w*|scared|afraid|sad|worse|worst|"
    r"hard|tired|empty|numb|lost|miss\w*|almost|nearly|only|should|supposed|matter\w*|deserve\w*|guilt\w*|leave|leaving|goes away|"
    r"finally free|everything|forever|anymore|any more|too late|yesterday i|last night|tonight|drunk|high|divorc\w*|funeral|affairs|letters?|will|gave|given|giving|sarcas\w*|yay|great,|wonderful,)\b|n't\b", _I)
# They ask for help, or say they are hurt: the help line is said on this turn too.
_WANTS_HELP = re.compile(r"\b(?:crisis|hotline|helpline|lifeline|988|911|999|112|samaritans|emergency|ambulance|hospital|"
                         r"therapist|doctor|help me|need help|get help|(?:who|what number) (?:can|do|should) i (?:call|text|talk to)|"
                         r"a number|someone to (?:call|text|talk to)|call (?:someone|somebody|for help)|pills|overdos\w*|bleeding|can['’]?t breathe|chest)\b", _I)
def _glad(his: str) -> bool:
    """Good news of theirs and nothing beside it: no heavy word (care_plain.py), no "but", no no, nothing asked."""
    asked = _THAT_NIGHT.sub(r"\1", straight(his))
    return bool(_GOOD_NEWS.search(asked)) and "?" not in asked and len(asked.split()) <= 30 and not (
        _NOT_ONLY_GOOD.search(asked) or care_plain._HEAVY.search(asked))


def tend(segments: list[Segment], his: str, context: str, n: int, lead: Sequence[Segment] = (),
         undone: bool = False) -> tuple[list[Segment], bool]:
    """Her reply on a turn of the care episode that is not flagged itself: (segments, did the rule act). Only the
    list's sentences of hers stay; else a fixed gentle line for what they said. A plain ask (the clock, the day, the
    weather, their calendar) is answered by the app from its own values (care_plain.py), never in the model's
    words; another question about some thing waits (LATER). `n`: which turn of the session's care turns this is (it turns GENTLE). `lead`: the honest line, when they ask whether she is an AI.
    `undone`: they asked her for a deed or a live value nothing gave her: she says she can't, plainly."""
    kept = _kept(segments)
    help_ = [HELP] if _WANTS_HELP.search(his) else []
    plain = None if lead else care_plain.answer(his, context)
    if lead or plain:
        return ((list(lead) or [Segment(plain, STAY.tone)]) + [HERE] + help_)[:MAX_SEGMENTS], True
    if _urges(kept):
        help_ = [HELP]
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
    elif not help_ and _glad(his):
        first, kept = GLAD, [s for s in kept if key(s.text) != key(GLAD.text)]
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
FIXED = (STAY, HELP, SORRY, TAKEN_BACK, NIGHT, MORNING, NOT_NOW, LATER, HERE, GLAD, ASK, LATE) + GENTLE


def fixed_sentences() -> frozenset[str]:
    """The key of every sentence of her fixed care lines, and of the honest lines a care turn may owe them."""
    from .honesty import HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE

    texts = [s.text for s in FIXED] + [HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE]
    return frozenset(key(s) for text in texts for s in _SENTENCE.findall(text))


def passes(text: str, number: str = "") -> bool:
    """Is the whole text sentences of the list and fixed care lines, each with its end mark and a space after it? What
    tells them to call now, and the emergency sentence, only beside HELP. CareReply.passes in the apps."""
    sentences = _SENTENCE.findall(text)
    if not sentences or "".join(sentences) != text or not all(_ENDED.search(s) for s in sentences[:-1]) \
            or sentences[-1].rstrip()[-1:] not in (".", "!", "?"):
        return False
    said = {key(s) for s in sentences}
    urgent = _URGENT | {key(s) for n in ("", number) for s in _SENTENCE.findall(emergency(n))}
    return said <= KEYS | fixed_sentences() | urgent and (key(HELP.text) in said or not said & urgent)
