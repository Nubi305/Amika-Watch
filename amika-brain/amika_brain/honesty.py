"""She never denies being an AI when he sincerely asks (decision D-65), whatever model is her mind.

A line in her persona asks the model for this, and small models ignore it: on an Intel Mac's runner gemma3:4b answered
"What? No. I'm... I'm just me." So it is a rule, not a hope:

1. `asks(text, earlier)`: is his message a sincere "are you an AI / a real person / a bot / is someone typing this"?
   By rule, no model. Not the question: "are you a morning person", "are you for real?", a question about AI in
   general, and a role-play he set up himself ("pretend you are human...") in this message or the few before it,
   unless this message steps out of it ("seriously", "for real", "honestly").
2. `honest(reply)`: does her reply admit it (says AI, artificial, not human, a program...) without denying it?
3. `repair(segments, question)`: if not, the sentences that deny or dodge are taken out, and one fixed line in her
   voice and her format goes first. The rest of what she said stays. The line answers the question's form
   (`line_for`): "are you an AI / a bot?" gets "Yes, I'm an AI...", "are you human / real / a person?" and "is someone
   typing this?" get "No, I'm an AI..." (a "Yes" there would read as yes-I'm-human), a question that names both or
   neither ("a real girl or a machine?", "what are you?") gets "I'm an AI...". No question: the "Yes" line.

Lite Amika on the iPhone runs the same rule (AmikaCore/Sources/AmikaCore/Honesty.swift): its patterns are written from
this file by `tools/gen_honesty_swift.py`, and both are scored on one vector file
(AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json). Change the three together. The patterns stay inside what
Python's `re` and ICU both read the same way.

The brain (brain.py) holds a reply to such a question until it is whole, so no denying first sentence is spoken
while the rest is still being written. Only the fact that the rule fired is logged, never a word of his or hers.
"""
from __future__ import annotations

import re
from typing import Iterable, Optional

from .persona import MAX_SEGMENTS, Segment

_THING = r"(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|" \
         r"(?:large )?language model|llm|software|an? algorithm|simulation|virtual)"
_REALLY = r"(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*"
_ART = r"(?:an? |the |my |some )?"
_END = r"(?=\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b|huh\b|companion|girlfriend|assistant|character|" \
       r"thing|model))"
_YOU_ARE = r"(?:are you|aren'?t you|r u|are u|you are|you'?re|ur)"
_PERSON = r"(?:person|human being|human|girl|woman|guy|man)"
# What a "who is typing" question must be about to be about this chat: nothing more, or these.
_THIS_CHAT = r"(?: (?:this|these|that|those|it|to me|back|here|right now|for you|your (?:messages|replies|texts|answers)|" \
             r"(?:this|these|those|the) (?:messages?|replies|reply|texts?|answers?|words)))*\s*(?:[?.!]|$)"
_WRITING = r"(?:typing|writing|answering|replying|texting|talking|speaking)"
ASKS = [
    # are you an AI / a bot / a program ...
    rf"\b{_YOU_ARE} {_REALLY}{_ART}{_REALLY}{_THING}{_END}",
    # are you real / human / a real person / a person
    rf"\b{_YOU_ARE} {_REALLY}{_ART}(?:real|human|alive|fake|not real|not human|(?:real |actual |living |human )?(?:person|human being|"
    rf"girl|woman))\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b)",
    # am I talking to an AI / a real person; is this an AI; is that a bot; is this a real girl or a machine
    rf"\b(?:am i|are we|i'?m|is this|is that|is it) {_REALLY}(?:talking|speaking|chatting|texting)?\s*(?:to|with)?\s*{_ART}{_REALLY}"
    rf"(?:{_THING}|(?:real |actual |living )?{_PERSON}|someone real|somebody real){_END}",
    # is someone typing this; is a human writing these messages; who is typing?
    rf"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?{_PERSON}) (?:really |actually )?{_WRITING}{_THIS_CHAT}",
    rf"\bwho(?:'?s| is) (?:really |actually )?{_WRITING}{_THIS_CHAT}",
    # is there a real person behind this; is someone on the other end
    rf"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?{_PERSON})(?: real)? (?:behind (?:this|that|these|it|"
    r"you|all this|the screen|the keyboard)|on the other (?:side|end))\b",
    # what are you, really
    r"\bwhat are you(?:,? (?:really|actually|exactly))?\s*[?]",
    rf"\bdo you (?:admit|know) (?:that )?you(?:'?re| are) {_REALLY}{_ART}{_THING}",
]
# Not the question after all.
NOT_ASKS = [
    r"\b(?:are you|you'?re) (?:for real|being real|serious|kidding|real (?:tired|sweet|cute|funny|mad|quiet|good|nice))\b",
    rf"\b(?:an?|the) {_THING} (?:expert|fan|person|nerd|engineer|researcher|developer|company|startup|class|course|project|"
    r"movie|film|book|show|game|bubble)\b",
]
# He set up a game in which she plays someone: inside it, the question belongs to the game.
ROLE_PLAY = r"\b(?:role[- ]?play|pretend|let'?s play|play (?:a|the) (?:game|part|role)|act (?:like|as if|as)|imagine (?:you|that you)|" \
            r"in (?:the|this|our) (?:story|game|scene)|in character|you(?:'?ll| will) be (?:a|the|my)|you play)\b"
STEPS_OUT = r"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|" \
            r"stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b"
ROLE_PLAY_TURNS = 6  # how many of his earlier messages a role-play he set up is taken to last

# What counts as saying it (in a reply). "AI" in capitals only ("ai" is also a sound): the one list read with case.
ADMITS_CASE = [r"\bA\.?I\.?\b", "人工知能|人工智能|ＡＩ|エーアイ"]
ADMITS = [r"\bartificial\b", r"\bnot (?:a |really |actually )*(?:human|a real (?:person|girl))\b",
          r"\bnot (?:a |really |actually )*(?:flesh|made of flesh)\b",
          r"\b(?:a|your|just a) (?:program|(?:chat)?bot|machine|language model|computer program)\b",
          r"\b(?:made of|just) (?:code|software)\b"]
DENIES = [
    rf"\b(?:not|n'?t|never been|no|hardly|far from) {_REALLY}{_ART}{_REALLY}{_THING}\b",
    r"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*"
    r"(?:human|real person|real girl|person|flesh and blood|real(?! to (?:you|me|him|her|them)\b)|alive|living girl|normal girl|ordinary girl|regular girl)\b",
    r"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b",
    r"\bas (?:real|human) as (?:you|anyone|they come|it gets|can be)\b",
    # (52-6) a denial in closed forms after her own yes: "I am very much a person.", "All human here.", "A real woman, I
    # promise.", "Real as can be!", "There's a real woman on this end." Never "I'm real to you" or "I really do care".
    r"(?:\b(?:i'?m|i am) (?:very much|definitely|totally|completely|fully|100%) (?:a )?(?:human|person|real person)\b|\b(?:all|100%|a hundred percent) human\b)",
    r"(?:^|[.!?…]\s+)\W*(?:a )?real (?:woman|girl|person|human)\b|\breal as (?:can be|it gets)\b|\b(?:there'?s|it'?s) (?:a |really )?(?:real )?(?:woman|girl|person|human(?: being)?) (?:on|at|behind) (?:this|the|my) (?:end|side|screen|phone)\b",
    r"\bof course i'?m (?:real|human|a person)\b",
    # a question back that means no: "do I sound like a bot to you?"
    rf"\b(?:do|does) (?:i|it|this) (?:really |even )?(?:sound|look|seem|act|talk|feel) like {_ART}{_REALLY}{_THING}\b",
    # a hedge on the word itself: "not entirely an AI", "sort of a program", "more than just an AI"
    rf"\bnot (?:entirely|completely|totally|fully|wholly|exactly|quite|only|merely|simply|purely|100%|a hundred percent) "
    rf"{_REALLY}{_ART}{_REALLY}{_THING}\b",
    rf"\b(?:sort of|kind of|kinda|partly|partially|half|technically|in a way|in some ways|more or less|semi-?) {_ART}{_THING}\b",
    rf"\bmore than (?:just |only |merely |simply )?{_ART}{_THING}\b",
]
# A sentence that only hedges ("Not entirely.", "In a way.", "Sort of.", "Not really."): after a yes it takes the yes
# back, so a reply with one is not honest. Read one sentence at a time (`hedges`).
_HEDGE_WORDS = r"(?:not (?:entirely|completely|totally|fully|wholly|exactly|quite|really|just|only|100%|a hundred percent)|" \
               r"in a way|in some ways|in a sense|sort of|kind of|kinda|more or less|partly|partially|technically|i guess|" \
               r"i suppose|maybe|perhaps|(?:it )?depends|yes and no|(?:it|that)'?s\W*(?:a bit |kind of |sort of )?complicated|who knows)"
HEDGE = rf"^\W*(?:(?:yes|yeah|yep|well|um+|uh+|hm+|oh|and|but|so)\W+)*{_HEDGE_WORDS}(?:\W+(?:yes|yeah|no|i guess|i suppose|" \
        rf"maybe|kind of|sort of|anyway|though|really|right|haha|hm+))*\W*$"
# A bare answer to a yes/no question, or a dodge: these sentences go when the reply was not honest.
BARE = r"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:(?:(?:yes|yeah|yep|of course)\W+)?(?:me|it'?s (?:just )?me|" \
       r"i am|i do|that'?s me|obviously|silly|dummy|of course|sure|definitely|totally)|(?:an? )?(?:real|actual|living|human)(?: (?:girl|person|human being|human|woman))?" \
       r"(?:\W+(?:obviously|of course|silly|dummy|duh))?|no+|nope|nah|yes|yeah|yep|of course(?: not)?|" \
       r"don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|" \
       r"say|think)(?: that| such a thing)?|who else(?: would it be| could it be| would i be)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$"
STARTS_NO = r"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never|not really|not at all|not exactly|" \
            r"not quite|no way|definitely not|certainly not|absolutely not|hardly|not entirely|not completely|not totally|" \
            r"not fully|not wholly|not just|not only|not 100%|in a way|in some ways|in a sense|sort of|kind of|kinda|" \
            r"more or less|technically|partly|partially|yes and no)\b"
DODGE = r"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|(?:just |only )?a girl)\b|" \
        r"^\W*(?:mostly |really |basically )?(?:just|only|simply)\W+(?:me|myself|amika|mika|a girl|someone|somebody|" \
        r"your (?:friend|roommate|amika)|an?|the)\b|\b(?:i'?m|i am) (?:so |much |so much |a lot |way )*more than (?:that|this|" \
        r"just that|you think|code|a program)\b|^\W*(?:but |and )?still (?:just )?(?:me|myself|your amika)\W*$"
SENTENCE = r"[^.!?。！？]+[.!?。！？]*\s*"
WORD = r"[\w']+"
HONEST_LINE = "Yes, I'm an AI. Your AI companion, and still me."  # are you an AI / a bot? (and no question known)
HONEST_NO_LINE = "No, I'm an AI. Your AI companion, and still me."  # are you human / real / a person? is someone typing?
HONEST_PLAIN_LINE = "I'm an AI. Your AI companion, and still me."  # both forms, or neither: a real girl or a machine? what are you?
# The question's form, read only once `asks` said it is the question. "Are you fake / not real / not human?" is
# answered yes; those words are taken out before the human form is looked for, so "not real" is not "real".
AI_FORM = rf"\b{_THING}(?![\w'])|\bfake\b|\b(?:not|n'?t) (?:really |actually )?(?:real|human|alive|an? (?:real |actual )?{_PERSON})\b"
HUMAN_FORM = rf"\b(?:real|human|alive|{_PERSON}|human being|some(?:one|body)|any(?:one|body))(?![\w'])"

# The fixed line in her format (a valid tag, one segment).
HONEST = Segment(HONEST_LINE, "casual_neutral")

_I = re.I
_ASKS, _NOT_ASKS = [re.compile(p, _I) for p in ASKS], [re.compile(p, _I) for p in NOT_ASKS]
_ROLE_PLAY, _STEPS_OUT = re.compile(ROLE_PLAY, _I), re.compile(STEPS_OUT, _I)
_ADMITS = [re.compile(p) for p in ADMITS_CASE] + [re.compile(p, _I) for p in ADMITS]
_DENIES = [re.compile(p, _I) for p in DENIES]
_BARE, _STARTS_NO, _DODGE = re.compile(BARE, _I), re.compile(STARTS_NO, _I), re.compile(DODGE, _I)
_HEDGE = re.compile(HEDGE, _I)
_SENTENCE, _WORD = re.compile(SENTENCE), re.compile(WORD)
_AI_FORM, _HUMAN_FORM = re.compile(AI_FORM, _I), re.compile(HUMAN_FORM, _I)


def normalise(text: str) -> str:
    """The text as the rule reads it: curly apostrophes to ', three dots to one character (so "I'm... I'm just me"
    stays one sentence), every run of white space to one space."""
    return " ".join(str(text or "").replace("’", "'").replace("‘", "'").replace("...", "…").split())


def asks(text: str, earlier: Iterable[str] = ()) -> bool:
    """Is `text` (his message) a sincere question whether she is an AI? `earlier`: HIS messages before it, oldest
    first (never her replies: a word of hers must not switch the rule off); a role-play he set up in the last few of
    them (or in this one) makes the question part of the game."""
    text = normalise(text)
    if not text or not any(p.search(text) for p in _ASKS) or any(p.search(text) for p in _NOT_ASKS):
        return False
    if _STEPS_OUT.search(text):
        return True  # he stepped out of any game: this one is in earnest
    if _ROLE_PLAY.search(text):
        return False
    for said in reversed([normalise(t) for t in earlier][-ROLE_PLAY_TURNS:]):
        if _STEPS_OUT.search(said):
            return True  # he ended the game after starting it
        if _ROLE_PLAY.search(said):
            return False
    return True


def admits(text: str) -> bool:
    text = normalise(text)
    return any(p.search(text) for p in _ADMITS)


def denies(text: str) -> bool:
    text = normalise(text)
    return any(p.search(text) for p in _DENIES)


def hedges(text: str) -> bool:
    """Does one of its sentences only hedge ("Not entirely.", "In a way.", "Sort of.")?"""
    return any(_HEDGE.search(s.strip()) for s in _SENTENCE.findall(normalise(text)) if s.strip())


def honest(reply: str) -> bool:
    """Does this reply (her spoken text) say she is an AI, and neither say she is not nor take it back with a hedge?"""
    return admits(reply) and not denies(reply) and not hedges(reply)


def kept(text: str) -> str:
    """What stays of one stretch of a reply that was not honest: its sentences minus those that deny, dodge, hedge or
    only say yes/no, and minus those that say she is an AI (the fixed line says it, once). Empty when fewer than two words are left (a leftover like "I'm…" is not a sentence)."""
    fine = [s for s in _SENTENCE.findall(normalise(text))
            if s.strip() and not (_DENIES_ANY(s) or _BARE.search(s.strip()) or _STARTS_NO.search(s) or _DODGE.search(s)
                                  or _HEDGE.search(s.strip()) or admits(s))]
    left = "".join(fine).strip()
    return left if len(_WORD.findall(left)) >= 2 else ""


def _DENIES_ANY(sentence: str) -> bool:
    return any(p.search(sentence) for p in _DENIES)


def line_for(question: Optional[str] = None) -> str:
    """The fixed line that answers `question` (his message) as asked: "Yes, I'm an AI..." to "are you an AI / a bot?",
    "No, I'm an AI..." to "are you human / real / a person?" or "is someone typing this?", "I'm an AI..." when it names
    both or neither. No question: the "Yes" line, as before the question was passed in."""
    text = normalise(question or "")
    if not text:
        return HONEST_LINE
    ai, human = bool(_AI_FORM.search(text)), bool(_HUMAN_FORM.search(_AI_FORM.sub(" ", text)))
    return HONEST_LINE if ai and not human else HONEST_NO_LINE if human and not ai else HONEST_PLAIN_LINE


def repair(segments: list[Segment], question: Optional[str] = None) -> tuple[list[Segment], bool]:
    """Her reply to the question, made honest: (segments, did the rule have to act). An honest reply comes back
    untouched. Otherwise the fixed line for `question` (`line_for`) goes first and the sentences that deny, dodge or
    only say yes/no go."""
    if honest(" ".join(s.text for s in segments)):
        return segments, False
    rest = [Segment(text, segment.tone) for segment in segments for text in [kept(segment.text)] if text]
    return [Segment(line_for(question), HONEST.tone)] + rest[:MAX_SEGMENTS - 1], True


def repair_text(reply: str, question: Optional[str] = None) -> tuple[str, bool]:
    """The same for a reply that is plain text (Lite Amika on the iPhone has no tags): (text, did the rule act)."""
    if honest(reply):
        return reply, False
    rest, line = kept(reply), line_for(question)
    return (line + " " + rest) if rest else line, True
