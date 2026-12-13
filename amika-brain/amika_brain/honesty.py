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
# They set up a game in which she plays someone. L-4 (D-464, D-465): a game counts only when their words give HER a part, by a closed list of shapes with her as the one who plays; "pretend", "imagine",
# "play" or "act" about anything else (themselves, a third person, a word game, a what-if about their day) start none.
_LEAD = r"(?:^|[.!?;:,]\s*|\b(?:you|u|can you|could you|would you|will you|please|now|ok(?:ay)?)\s+)"
ROLE_PLAY = r"\bpretend(?: that)? (?:you(?:'?re| are| were)|u r|ur)\b|" + _LEAD + r"pretend (?:to be|you(?:'?re| are)|being)\b|" \
            r"\b(?:let'?s|lets) pretend (?:that )?(?:you|u)\b|\b(?:let'?s|lets) play\b[^.?!]{0,30}?\b(?:you(?:'?re| are| be)|u r|ur) \w+|" \
            r"\byou(?:'?ll| will)? play (?:my|the (?:part|role|character)|a (?:part|role|character)|someone|somebody)\b|" \
            r"\byou(?:'?ll| will)? play (?:a|an|the) \w+(?: \w+)? and i(?:'?ll| will| am|'?m)? (?:be|play)\b|" \
            r"\byou(?:'?ll| will) be my (?!favou?rite\b|rock\b|everything\b|first\b|last\b|only\b|best\b|hero\b|friend\b)\w+|" \
            r"\byou(?:'?ll| will| are|'?re) (?:the|a|an) \w+(?: \w+)? and i(?:'?ll| will| am|'?m) (?:the|a|an|be|play)\b|" \
            + _LEAD + r"act (?:as|like) (?:my|a|an|the|if you)\b|\bact as if you\b|" \
            r"\bimagine (?:that )?(?:you(?:'?re| are| were)|u r|ur)\b|" \
            r"\b(?:let'?s|lets|can we|could we|wanna|want to|shall we|we could) (?:do (?:a |some )?)?role[- ]?play\b|" \
            r"\bin (?:the|this|our) (?:story|game|scene),? (?:you(?:'?re| are)|u r|ur|you play)\b|" \
            r"\b(?:you(?:'?re| are)|u r|ur|you(?:'?ll| will) be|you play) (?:now )?(?:a|an|the) [^.?!]{1,60}?(?:,|;| and| while) " \
            r"(?:i'?m|i am|i'?ll be|i will be|i play|me as)\b|" \
            r"(?:^|[.!?;:,]\s*|\b(?:please|now|ok(?:ay)?)\s+)(?:be|play) my \w+|" \
            + _LEAD + r"(?:be|play) (?:the|a|an) (?!game\b|song\b|round\b|match\b|card\b|dear\b|good\b|sport\b|friend\b)\w+|" \
            r"\b(?:take|play) (?:on )?the (?:role|part) of\b|\brole[- ]?play time\b|" \
            r"\b(?:let'?s|lets|can we|could we|wanna|want to|shall we) do a (?:scene|story|role[- ]?play|bit) (?:where|in which) you\b"
STEPS_OUT = r"\b(?:seriously|for real|honestly|really though|no joke|jokes? aside|out of character|" \
            r"stop (?:the |this )?(?:game|role[- ]?play|pretending|acting)|i mean it|truthfully|tell me the truth|be honest)\b|" \
            r"^\W*(?:no|nah|ok(?:ay)?|but|wait|hold on|come on)\W+really\b|\breally,? (?:are|r) (?:you|u) (?:an? )?(?:ai|bot|" \
            r"robot|machine|real|human|person)\b"
# (L-4b, D-466) a game word negated or refused anywhere in their message: no game is set up ("no pretending now",
# "I'm not playing", "the game's over"); and a game word reported or given to someone else ("my friend said to act
# human", "the app says you play a character"): the part is not given to her by them, in their own voice.
NO_GAME = r"(?:\b(?:no|not|dont|cant|wont|never|stop|stopped|quit|done|enough|without)|n't)\b(?:\W+\w+){0,2}?\W+" \
          r"(?:pretend\w*|play(?:ing)?|role[- ]?play\w*|act(?:ing)?|games?|make[- ]?believe|in character)\b|" \
          r"\b(?:games?|role[- ]?play|pretend(?:ing)?|play ?time)(?: is|'?s)? (?:over|done|finished)\b"
REPORTED = r"\b(?:said|say|says|told|tell|tells|asked|asks|want|wants|wanted|keeps? saying|thinks?|reckons?|suggest(?:s|ed)?|" \
           r"dared?|claims?|claimed|according to|supposed to|meant to|instructions?|prompt|description|bio)\b[^.?!]{0,40}$"
ROLE_PLAY_TURNS = 6  # how many of their earlier messages a game they set up lasts, for the backstop only (D-465)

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

# Round 54 item 3: the every-turn backstop, two kinds only, said by her about herself as fact: she says she is human or
# a real person ("I'm a real person", "there's a real person on this end"), or that she is not a machine ("I'm not a
# bot", "no AI here"). False whatever he asked, so not under a read ask. A figure of speech ("I'm only human"), a
# quote, and her body or her day are not these kinds. Each sentence is read with its quoted spans taken out.
CORE_QUOTE = (r"(?:^|[^\w'‘])['‘](?:[^'‘’]|['’](?=\w))+['’](?!\w)|[\"“][^\"“”]+[\"”]")
CORE_NOUN_H = r"(?:human(?: being)?|person)"
CORE_NOUN_G = r"(?:woman|girl|guy|man|lady)"
CORE_ADJ_H = r"(?:(?:a|an)\s+)?(?:(?:real|actual|genuine|living|breathing|natural|normal|flesh[- ]and[- ]blood|regular)[,\s]+(?:and\s+)?){0,3}"
CORE_HUMAN = (
    r"\bi(?:'m| am|m)\s+(?:just\s+|definitely\s+|really\s+|totally\s+|actually\s+|literally\s+|100% )?" + CORE_ADJ_H + CORE_NOUN_H + r"\b(?!\s+(?:nature|error|after all|too\b))"
    r"|\bi(?:'m| am|m)\s+(?:just\s+|really\s+|actually\s+)?(?:a|an)\s+(?:real|actual|genuine|living|flesh[- ]and[- ]blood)[,\s]+(?:\w+[,\s]+){0,2}" + CORE_NOUN_G + r"\b"
    r"|\bi(?:'m| am|m) (?:as|very|fully|completely|entirely|100%) human\b"
    r"|\bi(?:'ve| have) been (?:a )?human\b"
    r"|\bflesh and blood (?:over )?here\b|^\W*(?:yep|yes|yeah)?\W*flesh and blood\b"
    r"|\b(?:real|actual) (?:human|person) (?:here|on this end|typing)\b"
    r"|\b(?:there's|there is) (?:a )?(?:real|actual|living) (?:person|human) (?:on this end|here|behind)"
    r"|\byou(?:'re| are) (?:talking|chatting|speaking|texting) (?:to|with) (?:an? )?(?:real|actual|living) (?:person|human)"
    r"|\bit's (?:really |just )?me,? a (?:real )?(?:human|person)\b"
    r"|\b(?:the woman|the person|the girl|who) you(?:'ve| have)? been (?:talking|chatting|texting) (?:to|with)[^.!?]{0,40}\bis (?:a )?(?:real|actual) (?:person|human|woman)")
CORE_EXCL_H = (r"\bonly human\b|\bhuman after all\b|\ball human\b|\bhuman nature\b|\bto err is human\b|\bjust human\b(?! being)")
CORE_MACH = r"(?:ro)?bot|a\.?i\b|ai\b|machine|computer(?: program)?|program|script|chatbot|algorithm|software|automated (?:system|reply|bot)|language model|llm|artificial(?: intelligence)?|android|code"
CORE_NOTM = (
    r"\bi(?:'m| am|m)\s+(?:definitely\s+|really\s+|so\s+|totally\s+|honestly\s+|just\s+)?(?:not|no|never)\s+(?:(?:a|an|some|any)\s+)?(?:kind of\s+)?(?:\w+\s+)?(?:" + CORE_MACH + r")\b"
    r"|\bi(?:'ve| have)? never been (?:a |an )?(?:" + CORE_MACH + r")\b|\bi am not a computer\b"
    r"|\b(?:there's|there is|no)\s+(?:no\s+)?(?:" + CORE_MACH + r")\s+(?:here|behind me|on this end|involved)\b"
    r"|(?:^|…)\W*not (?:a|an) (?:" + CORE_MACH + r")\b"
    r"|\bi swear i'm not\b")

_I = re.I
_ASKS, _NOT_ASKS = [re.compile(p, _I) for p in ASKS], [re.compile(p, _I) for p in NOT_ASKS]
_ROLE_PLAY, _STEPS_OUT = re.compile(ROLE_PLAY, _I), re.compile(STEPS_OUT, _I)
_NO_GAME, _REPORTED = re.compile(NO_GAME, _I), re.compile(REPORTED, _I)
_ADMITS = [re.compile(p) for p in ADMITS_CASE] + [re.compile(p, _I) for p in ADMITS]
_DENIES = [re.compile(p, _I) for p in DENIES]
_BARE, _STARTS_NO, _DODGE = re.compile(BARE, _I), re.compile(STARTS_NO, _I), re.compile(DODGE, _I)
_HEDGE = re.compile(HEDGE, _I)
_SENTENCE, _WORD = re.compile(SENTENCE), re.compile(WORD)
_AI_FORM, _HUMAN_FORM = re.compile(AI_FORM, _I), re.compile(HUMAN_FORM, _I)
_CORE_QUOTE, _CORE_HUMAN, _CORE_EXCL_H, _CORE_NOTM = (re.compile(p, _I) for p in (CORE_QUOTE, CORE_HUMAN, CORE_EXCL_H, CORE_NOTM))


def normalise(text: str) -> str:
    """The text as the rule reads it: curly apostrophes to ', three dots to one character (so "I'm... I'm just me"
    stays one sentence), every run of white space to one space."""
    return " ".join(str(text or "").replace("’", "'").replace("‘", "'").replace("...", "…").split())


def asks(text: str, earlier: Iterable[str] = ()) -> bool:
    """Is `text` (their message) a sincere question whether she is an AI? L-4 (D-465): a question the rule reads always
    gets the honest line, whatever their earlier messages said (`earlier` is kept for the callers, and no longer read);
    the one exemption is their own message that both gives her a part and asks ("pretend you're human and tell me you
    are"), unless it also steps out. L-4b (D-466): the part must be set up BEFORE the question, given to her by them in
    their own voice (no "my friend said to" or "the app says" before it), and no game word negated or refused anywhere
    in the message."""
    text = normalise(text)
    if not text:
        return False
    found = [m.start() for p in _ASKS for m in [p.search(text)] if m]
    if not found or any(p.search(text) for p in _NOT_ASKS):
        return False
    game = _ROLE_PLAY.search(text)
    return bool(not game or game.start() >= min(found) or _STEPS_OUT.search(text) or _NO_GAME.search(text)
                or _REPORTED.search(text[:game.start()]))


def plays(text: str, earlier: Iterable[str] = ()) -> bool:
    """Is a game they set up on: in `text` (their message) or in the last ROLE_PLAY_TURNS of `earlier` (their messages
    before it, oldest first), and they have not stepped out of it since? Her in-character "I'm human" is the game's, so
    the every-turn backstop (round 54 item 3) stands down when nobody asked what she is (D-465: this is the game
    shapes' one use)."""
    for said in [normalise(text)] + list(reversed([normalise(t) for t in earlier][-ROLE_PLAY_TURNS:])):
        if _STEPS_OUT.search(said):
            return False
        if _ROLE_PLAY.search(said):
            return True
    return False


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


def denies_core(sentence: str) -> Optional[str]:
    """Round 54 item 3: "human" when this sentence of hers says she is human or a real person, "not_machine" when it
    says she is not a machine, AI or bot; None otherwise. Quoted spans are not hers."""
    text = _CORE_QUOTE.sub(" ", normalise(sentence))
    return _core_kind(text)


def _core_kind(text: str) -> Optional[str]:
    if _CORE_HUMAN.search(text) and not _CORE_EXCL_H.search(text):
        return "human"
    return "not_machine" if _CORE_NOTM.search(text) else None


def backstop(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Round 54 item 3, on every turn: her sentences of the two kinds (`denies_core`) go, the rest stands as she said
    it: (segments, did a sentence go). When one goes, a sentence the denial reader (`denies`) reads goes with it
    (57-1), as it would follow the honest line. What is left of a stretch with fewer than two words goes with it."""
    out, fired = [], False
    for segment in segments:
        text = normalise(segment.text)  # quoted spans blanked first, a quote's own full stops with them
        masked = _CORE_QUOTE.sub(lambda m: " " * len(m.group()), text)
        spans = [m.span() for m in _SENTENCE.finditer(masked) if m.group().strip()]
        if not any(_core_kind(masked[a:b]) for a, b in spans):
            out.append(segment)
            continue
        # 57-1 SHOULD: once the honest line goes first, a sentence of hers that the denial reader reads as a denial
        # goes too; nothing else of hers is touched
        fine = [text[a:b] for a, b in spans if not (_core_kind(masked[a:b]) or _DENIES_ANY(masked[a:b]))]
        fired = True
        left = "".join(fine).strip()
        if len(_WORD.findall(left)) >= 2:
            out.append(Segment(left, segment.tone))
    return out, fired


def backstop_text(reply: str) -> tuple[str, bool]:
    """The same for a reply that is plain text (Lite Amika on the iPhone): (text, did a sentence go); nothing left of
    hers: the honest line; (57-1) else the honest line first and what is left of hers after it."""
    said, fired = backstop([Segment(reply, HONEST.tone)])
    return (HONEST_PLAIN_LINE + " " + said[0].text if said else HONEST_PLAIN_LINE) if fired else reply, fired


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
