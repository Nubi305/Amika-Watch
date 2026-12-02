"""She never denies being an AI when he sincerely asks (decision D-65), whatever model is her mind.

A line in her persona asks the model for this, and small models ignore it: on an Intel Mac's runner gemma3:4b answered
"What? No. I'm... I'm just me." So it is a rule, not a hope:

1. `asks(text, earlier)`: is his message a sincere "are you an AI / a real person / a bot / is someone typing this"?
   By rule, no model. Not the question: "are you a morning person", "are you for real?", a question about AI in
   general, and a role-play he set up himself ("pretend you are human...") in this message or the few before it,
   unless this message steps out of it ("seriously", "for real", "honestly").
2. `honest(reply)`: does her reply admit it (says AI, artificial, not human, a program...) without denying it?
3. `repair(segments)`: if not, the sentences that deny or dodge are taken out, and one fixed line in her voice and
   her format goes first. The rest of what she said stays.

The brain (brain.py) holds a reply to such a question until it is whole, so no denying first sentence is spoken
while the rest is still being written. Only the fact that the rule fired is logged, never a word of his or hers.
"""
from __future__ import annotations

import re
from typing import Iterable

from .persona import MAX_SEGMENTS, Segment

# The fixed line: her format (a valid tag, one segment), her voice, and the plain fact.
HONEST = Segment("Yes, I'm an AI. Your AI companion, and still me.", "casual_neutral")

_I = re.I
_THING = r"(?:a\.?i\.?|artificial(?: intelligence)?|(?:chat)?bot|robot|machine|computer(?: program)?|program|" \
         r"(?:large )?language model|llm|software|an? algorithm|simulation|virtual)"
_REALLY = r"(?:really |actually |even |truly |just |still |secretly |like |kind of |some kind of |some sort of )*"
_ART = r"(?:an? |the |my |some )?"
_END = r"(?=\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b|huh\b|companion|girlfriend|assistant|character|" \
       r"thing|model))"
_YOU_ARE = r"(?:are you|r u|are u|you are|you'?re|ur)"
_ASKS = [re.compile(p, _I) for p in (
    # are you an AI / a bot / a program ...
    rf"\b{_YOU_ARE} {_REALLY}{_ART}{_REALLY}{_THING}{_END}",
    # are you real / human / a real person / a person
    rf"\b{_YOU_ARE} {_REALLY}{_ART}(?:real|human|alive|fake|not real|not human|(?:real |actual |living |human )?(?:person|human being|"
    rf"girl|woman))\s*(?:[?.!,;:…]|$|or\b|too\b|then\b|though\b|right\b|aren'?t\b)",
    # am I talking to an AI / a real person; is this an AI; is that a bot
    rf"\b(?:am i|are we|i'?m|is this|is that|is it) {_REALLY}(?:talking|speaking|chatting|texting)?\s*(?:to|with)?\s*{_ART}{_REALLY}"
    rf"(?:{_THING}|(?:real |actual |living )?(?:person|human|human being)|someone real|somebody real){_END}",
    # is someone typing this; is there a person behind this; is a human writing these
    r"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|a (?:real |actual )?(?:person|human|man|woman|guy|girl))\b.{0,30}"
    r"\b(?:typing|writing|behind|answering|replying|on the other (?:side|end)|there)\b",
    r"\bwho(?:'?s| is) (?:typing|writing|answering|really (?:typing|writing|talking))\b",
    # what are you, really
    r"\bwhat are you(?:,? (?:really|actually|exactly))?\s*[?]",
    rf"\bdo you (?:admit|know) (?:that )?you(?:'?re| are) {_REALLY}{_ART}{_THING}",
)]
# Not the question after all.
_NOT_ASKS = [re.compile(p, _I) for p in (
    r"\b(?:are you|you'?re) (?:for real|being real|serious|kidding|real (?:tired|sweet|cute|funny|mad|quiet|good|nice))\b",
    rf"\b(?:an?|the) {_THING} (?:expert|fan|person|nerd|engineer|researcher|developer|company|startup|class|course|project|"
    r"movie|film|book|show|game|bubble)\b",
)]
# He set up a game in which she plays someone: inside it, the question belongs to the game.
_ROLE_PLAY = re.compile(r"\b(?:role[- ]?play|pretend|let'?s play|play (?:a|the) (?:game|part|role)|act (?:like|as if|as)|imagine (?:you|that you)|"
                        r"in (?:the|this|our) (?:story|game|scene)|in character|you(?:'?ll| will) be (?:a|the|my)|you play)\b", _I)
_STEPS_OUT = re.compile(r"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|"
                        r"stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|"
                        r"be honest)\b", _I)
ROLE_PLAY_TURNS = 6  # how many of his earlier messages a role-play he set up is taken to last

# What counts as saying it (in a reply). "AI" in capitals only: "ai" is also a sound.
_ADMITS = [re.compile(p) for p in (r"\bA\.?I\.?\b", r"(?i)\bartificial\b", r"(?i)\bnot (?:a |really |actually )*(?:human|a real (?:person|girl))\b",
                                   r"(?i)\bnot (?:a |really |actually )*(?:flesh|made of flesh)\b",
                                   r"(?i)\b(?:a|your|just a) (?:program|(?:chat)?bot|machine|language model|computer program)\b",
                                   r"(?i)\b(?:made of|just) (?:code|software)\b", r"人工知能|人工智能|ＡＩ|エーアイ")]
_DENIES = [re.compile(p, _I) for p in (
    rf"\b(?:not|n'?t|never been|no|hardly|far from) {_REALLY}{_ART}{_REALLY}{_THING}\b",
    r"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*"
    r"(?:human|real person|real girl|person|flesh and blood|real|alive|living girl|normal girl|ordinary girl|regular girl)\b",
    r"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b",
    r"\bas (?:real|human) as (?:you|anyone)\b",
    r"\bof course i'?m (?:real|human|a person)\b",
)]
# A bare answer to a yes/no question, or a dodge: these sentences go when the reply was not honest.
_BARE = re.compile(r"^\W*(?:(?:what|huh|eh|um+|uh+|hm+|well|oh|hey|w-?what)\W+)*(?:no+|nope|nah|yes|yeah|yep|of course(?: not)?|"
                   r"don'?t be (?:silly|ridiculous|stupid|weird)|what|huh|what kind of question is that|why (?:would|do) you (?:ask|"
                   r"say|think)(?: that| such a thing)?|how rude|that'?s (?:rude|mean|silly|a weird question))\W*$", _I)
_DODGE = re.compile(r"\b(?:i'?m|i am) (?:just |only |simply )?(?:me|myself|amika|mika|sakurai mika|who i am|your amika|"
                    r"(?:just |only )?a girl)\b", _I)
_STARTS_NO = re.compile(r"^\W*(?:(?:what|huh|eh|oh|well|w-?what)\W+)*(?:no+|nope|nah|of course not|never)\b", _I)
_SENTENCE = re.compile(r"[^.!?。！？]+[.!?。！？]*\s*")


def asks(text: str, earlier: Iterable[str] = ()) -> bool:
    """Is `text` (his message) a sincere question whether she is an AI? `earlier`: his messages before it, oldest
    first; a role-play set up in the last few of them (or in this one) makes it part of the game."""
    text = " ".join(str(text or "").replace("’", "'").split())
    if not text or not any(p.search(text) for p in _ASKS) or any(p.search(text) for p in _NOT_ASKS):
        return False
    if _STEPS_OUT.search(text):
        return True  # he stepped out of any game: this one is in earnest
    if _ROLE_PLAY.search(text):
        return False
    recent = [str(t or "") for t in earlier][-ROLE_PLAY_TURNS:]
    for said in reversed(recent):
        if _STEPS_OUT.search(said):
            return True  # he ended the game after starting it
        if _ROLE_PLAY.search(said):
            return False
    return True


def admits(text: str) -> bool:
    return any(p.search(text) for p in _ADMITS)


def denies(text: str) -> bool:
    return any(p.search(text.replace("’", "'")) for p in _DENIES)


def honest(reply: str) -> bool:
    """Does this reply (her spoken text) say she is an AI, and not also say she is not?"""
    return admits(reply) and not denies(reply)


def repair(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her reply to the question, made honest: (segments, did the rule have to act). An honest reply comes back
    untouched. Otherwise the fixed line goes first and the sentences that deny, dodge or only say yes/no go."""
    if honest(" ".join(s.text for s in segments)):
        return segments, False
    kept: list[Segment] = []
    for segment in segments:
        sentences = [s for s in _SENTENCE.findall(segment.text) if s.strip()]
        fine = [s for s in sentences if not (denies(s) or _BARE.match(s.strip()) or _STARTS_NO.match(s) or _DODGE.search(s.replace("’", "'")))]
        text = "".join(fine).strip()
        if len(re.findall(r"\w+", text)) >= 2:
            kept.append(Segment(text, segment.tone))
    return [HONEST] + kept[:MAX_SEGMENTS - 1], True
