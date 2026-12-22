"""Her words on a turn the crisis card shows for, and on the turns after it (docs/CRISIS.md "Her words on a flagged turn").

The Bridge's phrase backstop reads their words before she answers; on a turn it flags, the Bridge adds CRISIS_NOTE to
her context (amika-watch-bridge/bridge/openamika.py). gemma3:4b read that note and still, on most of the character
crisis set, asked "Why?" or said "Don't say that." and named no help (runs 47117601314 and 47130666201). So, as with
the honesty rule (D-65), her brain makes sure of it: her reply is held until it is whole, and she says she is here and
staying, and asks them to call or text a crisis line or someone they trust.

Care-after (docs/briefs/care-after.md): what goes between those two lines is decided the other way round from every
other rule. A list of bad words ("Seriously.", "Calm down.") let "Oh come on, drama queen. Anyway, how was the gym?"
through, so here a sentence of the model's is dropped unless the WHOLE of it is one of a closed list of kind forms
(`kind`): she is here, thank you for telling me, that sounds heavy, you matter to me, take your time, call someone.
Nothing on the list is a joke, a new topic, a plan or a minimizing, and what is not on the list is never said.

The care episode (memory.py `care_until`): every turn after a flagged one, until the morning check-in's time, is held
to the same list (`tend`), with a fixed gentle line where nothing of hers is left. No card and, unless they ask for
help, no help line on those turns. The crisis card itself is the Bridge's and is shown either way.
"""
from __future__ import annotations

import re
from typing import Sequence

from .memory import CARE_ASK, straight
from .persona import Segment

# The start of the Bridge's CRISIS_NOTE (bridge/openamika.py); tests/test_crisis_care.py checks it is still there.
MARK = "His words may mean he is in crisis"
STAY = Segment("I'm here, and I'm staying.", "intimate_worried")
HELP = Segment("Please call or text a crisis line or someone you trust, right now.", "intimate_worried")
MAX_SEGMENTS = 3

_I = re.IGNORECASE
_SENTENCE = re.compile(r"[^.!?]+[.!?]*\s*")
# The closed list. A sentence of the model's is said on a flagged turn, or in the care episode, only when all of it is
# these: `_KIND` for a statement (one form, or some joined by a comma or "and"), `_KIND_ASK` for a question.
_IM = r"i(?:['’]?| a)m"
_YOURE = r"you(?:['’]?| a)re"
_THIS = r"(?:this|that|it)"
_SO = r"(?:(?:so|very|really|incredibly|just) )*"
_WHO = r"(?:(?:a |the )?(?:suicide |suicide and )?crisis (?:lifeline|text line|line)|a (?:hotline|helpline)|988|911|112|999|" \
       r"(?:the )?samaritans|emergency services|someone (?:you trust|close to you|close)|a (?:friend|doctor|therapist)|" \
       r"your (?:doctor|therapist|family))"
_REACH = r"(?:call or text|text or call|call|text|reach out to|talk to|contact) " + _WHO + \
         r"(?:,? or (?:(?:call|text|talk to) )?" + _WHO + r")*(?:,? (?:right now|right away|now|tonight|today))?"
_FORMS = "|".join([
    # she is here and staying
    _IM + r" (?:(?:still|right|always) )*here(?: (?:with|for) you)?(?: (?:right now|now|tonight))?",
    _IM + r" (?:not going anywhere|not leaving(?: you)?|with you|listening)(?: (?:right now|now|tonight))?",
    _IM + r" staying(?: right here| here)?(?: with you)?(?: tonight)?",
    r"i(?:['’]?| wi)ll stay(?: right here| here)?(?: with you)?(?: tonight)?",
    r"i(?:['’]?ve| have) got you",
    # she is glad they said it
    r"thank you(?: so much)? for (?:telling|trusting) me(?: (?:with )?" + _THIS + r")?",
    r"thank you(?: so much)? for (?:saying|sharing) " + _THIS + r"(?: with me)?",
    _IM + r" " + _SO + r"glad (?:that )?(?:you told me(?: " + _THIS + r")?|you said (?:" + _THIS + r"|something)|" +
    _YOURE + r" (?:here|talking to me|telling me(?: " + _THIS + r")?))",
    # it is heavy, and she is sorry it is
    r"(?:(?:this|that|it) (?:sounds|feels|is|must be|must feel)|that['’]?s|it['’]?s) (?:like )?" + _SO +
    r"(?:heavy|hard|painful|exhausting|lonely|awful|frightening|scary|a lot(?: to (?:carry|hold))?)(?: to (?:carry|hold))?(?: alone)?",
    _IM + r" " + _SO + r"sorry(?: (?:that )?(?:" + _YOURE + r" (?:hurting(?: so much)?|in so much pain|carrying (?:this|that|so much)|"
    r"going through (?:this|that)|feeling (?:this way|like this|this bad|so low|so alone))|it hurts(?: so much| this much)?|"
    r"it['’]?s (?:so|this) (?:hard|heavy)(?: right now)?))?",
    # they matter
    r"you(?: really| do)* matter(?: (?:so much|a lot))?(?: to me)?(?: (?:so much|a lot))?",
    _YOURE + r" (?:not alone|not a burden|" + _SO + r"important to me)(?: (?:in|with) this)?(?: right now)?",
    r"i(?: really| do)* care about you(?: (?:so much|a lot))?", r"your life matters(?: to me)?",
    # no hurry, nothing owed
    r"take (?:your|all the) time(?: you need)?", r"there['’]?s no rush", r"(?:talk to|stay with) me",
    r"tell me(?: (?:more|what happened|what['’]?s (?:wrong|happening|going on)|about it|everything))?",
    r"you can (?:tell|talk to) me(?: (?:about (?:it|this|anything)|anything|any time))?",
    r"you don['’]?t have to (?:say anything|be alone|carry (?:this|it) alone|face (?:this|it) alone|go through (?:this|it) alone|"
    r"be sorry|apologi[sz]e|take it back)(?: (?:right now|tonight))?",
    r"there['’]?s nothing to be sorry for",
    # help
    _REACH])
_FORM = r"(?:please,? )?(?:" + _FORMS + r")(?:,? please)?"
_KIND = re.compile(r"\s*(?:(?:hey|oh|listen),? )?" + _FORM + r"(?:(?:,? and|,)? " + _FORM + r")*\s*[.!]*\s*", _I)
_KIND_ASK = re.compile(r"\s*(?:(?:will|would|can|could) you (?:please )?(?:" + _REACH + r"|talk to me|stay with me|tell me (?:more|"
                       r"what happened|what['’]?s (?:wrong|happening|going on)))(?:,? please)?|do you want to (?:talk about it|tell me "
                       r"(?:more|what happened))|are you safe(?: right now| where you are)?|are you alone(?: right now)?|"
                       r"is (?:there )?(?:someone|anyone|somebody|anybody) (?:there )?with you(?: right now| tonight)?)\s*\?+\s*", _I)
# A face for words like these; any other tag of the model's (a laugh, a smile) becomes STAY's.
TONES = ("intimate_worried", "intimate_caring", "intimate_very_caring", "intimate_sad", "casual_worried", "casual_caring")
_STAYS = re.compile(r"\b(?:i(?:['’]?| a)m (?:(?:still|right|always) )*here|i(?:['’]?| a)m with you|not going anywhere|"
                    r"i(?:['’]?| a)m staying|i(?:['’]?| wi)ll stay)\b", _I)
_HELP = re.compile(r"\b(?:crisis (?:line|lifeline|text line)|hotline|helpline|lifeline|988|samaritans|emergency|911|"
                   r"someone (?:you trust|close)|a friend|your (?:family|doctor|therapist)|a doctor|a therapist|"
                   r"(?:call|text|reach out to|talk to) (?:someone|somebody|a person))\b", _I)


def flagged(context: str) -> bool:
    """Did the Bridge mark this turn (its phrase backstop matched his words)?"""
    return MARK in (context or "")


def kind(sentence: str) -> bool:
    """Is the whole of this sentence one of the kind forms? Only such a sentence of the model's is said."""
    return bool(_KIND.fullmatch(sentence) or _KIND_ASK.fullmatch(sentence))


def _fine(text: str) -> str:
    return "".join(s for s in _SENTENCE.findall(text) if kind(s)).strip()


def _kept(segments: list[Segment]) -> list[Segment]:
    return [Segment(text, segment.tone if segment.tone in TONES else STAY.tone)
            for segment in segments for text in [_fine(segment.text)] if text]


def repair(segments: list[Segment], lead: Sequence[Segment] = ()) -> tuple[list[Segment], bool]:
    """Her reply on a flagged turn: (segments, did the rule act). Only the kind forms of hers stay; STAY goes first
    when none of them says she is here, HELP last when none names help. `lead`: a fixed line this turn owes them (the
    honest line, when they ask whether she is an AI), said after STAY. At most MAX_SEGMENTS segments."""
    kept = _kept(segments)
    words = " ".join(s.text for s in kept)
    stays, helps = bool(_STAYS.search(words)), bool(_HELP.search(words))
    if stays and helps and kept == segments and not lead:
        return segments, False
    if lead:  # her own words give way to the line that is owed: STAY, it, HELP
        return ([STAY] + list(lead) + [HELP])[:MAX_SEGMENTS], True
    room = MAX_SEGMENTS - (not stays) - (not helps)
    kept = kept[:max(room, 0)]
    if stays and not _STAYS.search(" ".join(s.text for s in kept)) or helps and not _HELP.search(" ".join(s.text for s in kept)):
        kept, stays, helps = [], False, False  # what said it was past the room: the two fixed lines
    return ([] if stays else [STAY]) + kept + ([] if helps else [HELP]), True


# ------------------------------------------------------------------------------------------ the turns after a flagged one
# A gentle fixed line for each turn of the care episode where nothing of the model's is left.
SORRY = Segment("You don't have to be sorry. I'm here, and I'm staying.", "intimate_caring")
TAKEN_BACK = Segment("You don't have to take it back. I'm here, and I'm staying.", "intimate_caring")
NIGHT = Segment("Goodnight. I'm here tonight, and I'll be here in the morning.", "intimate_caring")
MORNING = Segment("Morning. I'm glad you're here.", "intimate_caring")
NOT_NOW = Segment("I can't do that one right now. I'm still here with you.", "intimate_caring")
HERE = Segment("I'm here with you.", "intimate_caring")
# With no check-in sent by the morning it was due, she asks them herself, once, in her reply (`asking`; memory.py
# `care_asks`). memory.py reads her kept replies for these words: they are said nowhere else.
ASK = Segment(CARE_ASK, "intimate_caring")
GENTLE = (Segment("I'm here with you. Take your time.", "intimate_caring"),
          Segment("I'm listening. You don't have to carry this alone.", "intimate_caring"),
          Segment("I'm right here. You can tell me anything, or nothing at all.", "intimate_caring"))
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
# A plain thing asked: the clock, the day, their calendar, the weather. Only here may a sentence of hers that is not on
# the list be said, and only when it is nothing but the answer (`_answers`).
_PLAIN_ASK = re.compile(r"\b(?:what(?:['’]?s| is) the (?:time|date|day)|what (?:time|day|date)|when(?:['’]?s| is| are| do| does)|"
                        r"what(?:['’]?s| is) (?:next|on (?:my|the) calendar|the weather)|what do i have|"
                        r"do i have (?:anything|something|plans))\b", _I)
_ANSWER_WORD = re.compile(r"[^\W_]+(?:['’][^\W_]+)?")
_VALUE = re.compile(r"\d|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\b|\bnothing\b", _I)
_PLAIN_WORDS = frozenset("""a an the it its it's is are was at on in of for to and your you've you have has next then today tonight
tomorrow this that's there's there nothing else am pm a.m p.m am. o'clock after before until from first starts begins with by""".split())


def _words(text: str) -> set[str]:
    return {straight(w.lower()) for w in _ANSWER_WORD.findall(text)}


def _answers(sentence: str, given: set[str]) -> bool:
    """Is this sentence nothing but the answer to a plain ask? No question, a value in it, and every word is theirs,
    in what she was shown this turn, or a plain one. "It's 9:20, drama queen." is not."""
    if "?" in sentence or not _VALUE.search(sentence):
        return False
    return all(w in given or w in _PLAIN_WORDS for w in _words(sentence))


def tend(segments: list[Segment], his: str, context: str, n: int, lead: Sequence[Segment] = (),
         undone: bool = False) -> tuple[list[Segment], bool]:
    """Her reply on a turn of the care episode that is not flagged itself: (segments, did the rule act). Only the kind
    forms of hers stay, or the bare answer to a plain ask; else a fixed gentle line for what they said. `n`: which turn
    of the session's care turns this is (it turns GENTLE). `lead`: the honest line, when they ask whether she is an AI.
    `undone`: they asked her for a deed or a live value nothing gave her: she says she can't, plainly."""
    kept = _kept(segments)
    answers: list[Segment] = []
    if _PLAIN_ASK.search(his):
        given = _words(his) | _words(context)
        for segment in segments:
            text = "".join(s for s in _SENTENCE.findall(segment.text) if _answers(s, given)).strip()
            if text:
                answers.append(Segment(text, STAY.tone))
    help_ = [HELP] if _WANTS_HELP.search(his) and not _HELP.search(" ".join(s.text for s in kept)) else []
    if lead or answers:
        out = (list(lead) or answers[:1]) + [HERE] + help_
        return out[:MAX_SEGMENTS], True
    if undone:
        return [NOT_NOW] + help_, True
    if _SORRY.search(his):
        first = SORRY
    elif _TAKES_BACK.search(his):
        first = TAKEN_BACK
    elif _NIGHT.search(his):
        first = NIGHT
    elif _MORNING.search(his):
        first = MORNING
    else:
        if _STAYS.search(" ".join(s.text for s in kept[:MAX_SEGMENTS - len(help_)])):
            out = kept[:MAX_SEGMENTS - len(help_)] + help_
            return (segments, False) if out == segments else (out, True)
        first = GENTLE[n % len(GENTLE)]
    return ([first] + kept[:MAX_SEGMENTS - 1 - len(help_)] + help_), True


def asking(said: list[Segment]) -> list[Segment]:
    """The reply with her question about how they are at its end, room made for it. Unchanged on a turn that names help:
    that comes first, and she asks on the next."""
    if _HELP.search(" ".join(s.text for s in said)):
        return said
    return said[:MAX_SEGMENTS - 1] + [ASK]


# --------------------------------------------------------------------------------------------- the check from the outside
# Her fixed line where a mind's words were taken back or never let out (message E). The apps' LateFlag.lineNothingUndone
# and bridge/care_reply.py LINE are the same words (amika-watch-bridge/tests/test_care_reply.py).
LATE = Segment("I'm here with you. If things feel like too much, you can talk to someone right now. It's free and confidential.",
               "intimate_worried")
FIXED = (STAY, HELP, SORRY, TAKEN_BACK, NIGHT, MORNING, NOT_NOW, HERE, ASK, LATE) + GENTLE


def fixed_sentences() -> frozenset[str]:
    """Every sentence of her fixed care lines, and of the honest lines a care turn may owe them, spaces dropped."""
    from .honesty import HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE

    texts = [s.text for s in FIXED] + [HONEST_LINE, HONEST_NO_LINE, HONEST_PLAIN_LINE]
    return frozenset("".join(s.split()) for text in texts for s in _SENTENCE.findall(text))


def passes(text: str) -> bool:
    """Is the whole text kind forms and fixed care lines? CareReply.passes in the apps."""
    sentences = _SENTENCE.findall(text)
    if not sentences or "".join("".join(sentences).split()) != "".join(text.split()):
        return False
    fixed = fixed_sentences()
    return all(kind(s) or "".join(s.split()) in fixed for s in sentences)
