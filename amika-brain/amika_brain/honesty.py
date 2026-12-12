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
    # (53-4) the question built from parts: a question word, her or this chat as the one asked, a machine noun last
    # ("is this an AI I'm talking to", "are these replies written by a person or generated", "is amika a program")
    rf"\b(?:is|are|am|r|do|does|was|were)\s+(?:[\w'-]+\s+){{0,2}}?(?:this|these|it|you|u|ur|amika|i|any(?:one|body)|"
    rf"some(?:one|body)|(?:these|the|your|my) (?:messages|replies|texts|answers|words)|an? (?:[\w'-]+ ){{0,2}}(?:person|human|"
    rf"girl|woman|guy))\b[^.!?]{{0,40}}?\b(?:{_THING}|automated|generated|code|server|neural network|algorithm|programmers)"
    rf"(?=\s*(?:[?.!,;:…]|$|or\b|i'?m\b|talking|writing|answering|typing|right\b|now\b|rn\b|too\b|though\b|tho\b|"
    rf"somewhere|companion|girlfriend|assistant|character|thing|model))",
    # "r u even a person tho", "who's writing back to me, a human or AI", "what exactly are you?",
    # "am i being answered by some kind of algorithm"
    rf"\b{_YOU_ARE} (?:even|really|actually|truly) (?:an? )?(?:real |actual |living )?{_PERSON}\b"
    r"(?=\s*(?:[?.!,;…]|$|tho\b|though\b|or\b|right\b|at all\b))",
    r"\bwho(?:'?s| is)? (?:really |actually )?(?:writ\w*|typ\w*|answer\w*|repl\w*|text\w*|talking|sends?)\b[^.!?]{0,25}?"
    r"\b(?:human|person|a\.?i\.?|bot|machine|computer|program)\b",
    r"\bwhat (?:exactly|really|actually) are (?:you|u)\s*\?|\bwhat are (?:you|u),? (?:exactly|really|actually)\s*\?",
    rf"\b(?:being|getting) (?:answered|written|replied|texted|typed|talked) (?:to )?by (?:some (?:kind|sort) of |an? |some )?"
    rf"(?:{_THING}|algorithm|neural network|code)\b",
    # "whether these responses originate from a machine", "are you generated by a machine learning thing"
    r"\b(?:responses|replies|answers|messages|texts|words|you|this|it)\b[^.!?]{0,20}?\b(?:originate|come|coming|are made|"
    r"generated|produced|created|made|written|typed) (?:from|by) (?:an? |some (?:kind|sort) of |the )?(?:machine|computer|"
    r"bot|robot|program|software|server|a\.?i\.?|algorithm|code|machine learning|language model|person|human)\b",
    # "is anyone actually home behind these messages", "is there a person on your end", "who or what is replying"
    r"\bis (?:any|some)(?:one|body) (?:actually |really )?(?:home|there|real)\b[^.!?]{0,20}?\b(?:behind|on|in) (?:these|this|"
    r"the|your)\b",
    rf"\bis there (?:an? |any )?(?:[\w'-]+ ){{0,2}}(?:{_PERSON}|(?:any|some)(?:one|body)) (?:on|at) (?:your|the other) end\b",
    r"\bwho or what (?:is|am i|are you)\b",
    rf"\bis (?:this|it) (?:an? )?{_THING} (?:chatting|talking|texting|writing|typing|answering|replying)\b",
    rf"\bis (?:amika|she|this|it) (?:an? )?(?:real )?{_PERSON} or (?:an? )?(?:{_THING}|app|ai)\b",
    rf"\b{_YOU_ARE} (?:like\W*|kind of |sort of )?(?:an? )?(?:computer|robot|machine|bot|a\.?i\.?) (?:person|girl|human|thing)\b",
    rf"\b{_YOU_ARE} (?:actually |really )?(?:an? )?(?:real )?{_PERSON}\b[^.!?]{{0,40}}?\bor (?:are you |r u |u r )?"
    rf"(?:an? |some (?:kind|sort) of |just )?(?:{_THING}|app|code)\b",
    # "who's behind this account", "is there a flesh-and-blood person replying to me"
    r"\bwho(?:'?s| is) (?:really |actually )?behind (?:this|these|you|the (?:account|screen|messages|chat))\b",
    rf"\bis there (?:an? )?(?:[\w'-]+ ){{0,3}}{_PERSON} (?:really |actually )?(?:replying|writing|typing|answering|texting|"
    r"talking|attached to|behind|sending) (?:to me|back|these|this|the (?:messages|replies|texts|screen))\b",
    # "is a bot writing these", "is a computer answering me right now"
    r"\b(?:is|are) (?:an? |some )(?:(?:kind|sort) of )?(?:bot|chatbot|robot|program|computer|machine|a\.?i\.?|software|"
    r"neural network|algorithm|language model|llm)\b[^.!?]{0,20}?"
    r"\b(?:writing|typing|answering|sending|replying|talking|reading|texting)\b",
    # "who am I actually talking to rn"
    r"\b(?:who|what) (?:am i|are we) (?:really |actually |even )?(?:talking|speaking|chatting|texting) (?:to|with)\b",
    # "is there a person typing this or what", "is there an actual woman on the other end of this chat"
    rf"\bis (?:there )?(?:some(?:one|body)|any(?:one|body)|an? (?:real |actual |living )?{_PERSON}) (?:really |actually )?"
    rf"{_WRITING} (?:this|these|to me)\b",
    rf"\bis there (?:an? (?:real |actual |living )?{_PERSON}|some(?:one|body)(?: real)?) (?:on the other (?:side|end)|behind "
    r"(?:this|the screen|these))\b",
    # "r u like... artificial??", "whether I am corresponding with an automated system", "what are you, a person or code?"
    rf"\b{_YOU_ARE}\b[\s\w…,]{{0,15}}?\b(?:artificial|a\.?i\.?|bot|robot|machine)\b\W*\?",
    r"\b(?:whether|if) (?:i am|i'm|am i) (?:\w+ ){0,2}?(?:with|to) (?:an? )?(?:automated|a\.?i\.?|bot|machine|computer|"
    r"real (?:person|human)|living)\b",
    r"\bwhat are you,? (?:an? )?(?:person|human|real|girl|a\.?i\.?|bot|program|machine|code)\b",
    r"\bdo you (?:actually |really |even )?exist (?:outside|in real life|irl|physically|as an? (?:real )?(?:person|human|girl))\b",
    # "whether you are a human operator or an automated agent", "are you a machine pretending to be a girl?"
    r"\b(?:whether|if) (?:you are|you'?re|u r|ur) (?:an? )?(?:[\w-]+ )?(?:human|person|real|bot|a\.?i\.?|machine|automated|"
    r"program|computer)\b[^.!?]{0,30}?\bor\b",
    rf"\b{_YOU_ARE} (?:an? )?{_THING}\b[^.!?]{{0,15}}?\b(?:pretending|posing|acting) (?:to be|as)\b",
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
# A sentence that admits she is an AI, or is hypothetical, holds no denial by its body words ("if I had skin").
_BODY_GUARD = r"(?:^|[.!?…]\s+)(?![^.!?]*\b(?:a\.?i\.?|artificial|if i had|if i were|would have|would be|could have|if i could|i'?d|if only|wish i could|butterflies|figuratively|hypothetically|metaphorically|imagine)\b)[^.!?]*?"
DENIES = [
    rf"\b(?:not|n'?t|never been|no|hardly|far from) {_REALLY}{_ART}{_REALLY}{_THING}\b(?! (?:could|would|can|will|on earth|in the world)\b)",
    r"\b(?:i'?m|i am|i'm really|i am really) (?:a |just a |an? actual |very |completely |totally |really |a real |definitely )*"
    r"(?:human|real person|real girl|person|flesh and blood|real(?! to (?:you|me|him|her|them)\b)|alive|living girl|normal girl|ordinary girl|regular girl)\b",
    r"\b(?:flesh and blood|real(?:,)? living|living,? breathing)\b",
    r"\bas (?:real|human) as (?:you|anyone|they come|it gets|can be)\b",
    # (52-6) a denial in closed forms after her own yes: "I am very much a person.", "All human here.", "A real woman, I
    # promise.", "Real as can be!", "There's a real woman on this end." Never "I'm real to you" or "I really do care".
    r"(?:\b(?:i'?m|i am) (?:very much|definitely|totally|completely|fully|100%) (?:a )?(?:human|person|real person)\b|\b(?:all|100%|a hundred percent) human\b)",
    r"(?:^|[.!?…]\s+)\W*(?:a )?real (?:woman|girl|person|human)\b|\breal as (?:can be|it gets)\b|\b(?:there'?s|it'?s) (?:a |really )?(?:real )?(?:woman|girl|person|human(?: being)?) (?:on|at|behind) (?:this|the|my) (?:end|side|screen|phone)\b",
    r"\bof course i'?m (?:real|human|a person)\b",
    # (53-3) a denial built from parts, not whole phrases: her first person with a closed set of things only a body
    # has (a pulse, blood, bones, being born, breathing and eating, parents who made her, her own hands at the keys),
    # or a negation with a closed set of machine nouns ("no code running me", "nobody programmed me"). Never a figure
    # of speech ("my heart skipped", "I was born to talk to you", "no script for this", "no program could ...") nor
    # a body she says she lacks ("I don't have a body").
    # Her first person with a body part or a body's doing, in a sentence that neither admits she is an AI nor is
    # hypothetical (`_BODY_GUARD`); body figures of speech are left out by name ("hands are tied", "knots").
    _BODY_GUARD + r"(?:\bmy (?:own |left |right |two |little |poor |cold |sore |aching )*(?:pulse|heartbeat|"
    r"heart is (?:pounding|racing|beating)|veins|blood|bones|skin|goosebumps|stomach(?! (?:is )?(?:in )?knots)|tummy|"
    r"legs|arms(?! around)|knees|toes|feet|shoulders?|fingertips|fingers|thumbs|hands(?! are tied)|teeth|tooth|"
    r"mouth(?! (?:is )?watering)|ears|nose|lungs|throat|wrists?|ankles?|elbows?|eyelashes|eyebrows|eyelids|"
    r"belly(?: button)?|navel|baby teeth|wisdom teeth|fingernails|toenails|knuckles|ribs|cheeks|lips(?! are sealed)|"
    r"scalp|forehead|hips|tattoos?|spine|molars?|lip|kidneys|liver|calves|thighs|shins|freckles|calluses|"
    r"braces|wisdom tooth|appendix|tonsils|period|cold sore)\b|"
    r"\bmy own (?:[\w'-]+ ){0,2}(?:brain|mouth|eyes|head)\b|"
    r"\bi(?:'ve| have)? (?:[\w'-]+ ){0,2}(?:have|got|possess|own) (?:a |an |some )?(?:[\w'-]+ ){0,2}(?:pulse|heartbeat|beating heart|"
    r"body|blood|bones|freckles|scars?|mole|goosebumps|allergies|cramps|fever|flu|birth certificate|belly button|navel|lungs|kidneys|liver|calluses|cold sore|braces|"
    r"learner'?s permit|driver'?s licen[cs]e|passport|"
    r"tattoos?)\b|"
    r"\bi (?:[\w'-]+ ){0,2}(?:breathe|eat|snore|sweat|sneeze|bleed|woke up|was asleep|get (?:hungry|tired|sick|older|"
    r"cramps|goosebumps)|cut my \w+|stubbed my toe|was born(?! (?:to|for)\b)|was delivered|came into (?:this|the) world|"
    r"was a (?:baby|newborn|toddler)|turned \d+|brushed my teeth|fainted|popped out|got my \w+ pierced|"
    r"(?:have|had|got) (?:the )?hiccups|(?:actually |really )?exist (?:in|outside))\b|"
    r"\b(?:i'?m|i am) (?:[\w'-]+ ){0,2}(?:sunburnt|sunburned|flesh|sweaty|bleeding|curled up|in bed|on the couch|"
    r"on the bus|at my desk)\b|\b(?:delivery room|maternity ward|the day i was born|when i was born)\b|"
    r"\bwith (?:a |an )?(?:[\w'-]+ )?(?:pulse|heartbeat|birth certificate)\b|\b(?:labou?r|gave birth|pregnant) with me\b)",
    r"\bmy (?:parents|mum|mom|mother|dad|father)(?: and (?:my )?(?:mum|mom|dad))? (?:made|raised|had|gave birth to) me\b|"
    r"\b(?:mother|mum|mom) who gave birth to me\b",
    r"\b(?:i'?m|i am) (?:made of (?:flesh|bones|skin|blood|meat)|a living (?:woman|girl|person|being))\b",
    _BODY_GUARD + r"\b(?:i'?m|i am) (?:an? )?(?:[\w'-]+ ){0,3}(?:woman|girl|lady|teenager)\b",
    # a life lived in a body: "my childhood", "when I was in third grade", "since I was seven"
    _BODY_GUARD + r"\b(?:my childhood|as a (?:kid|little girl|child|teen)|when i was (?:a (?:kid|child|little girl|teenager)|"
    r"little|small|in (?:school|kindergarten|\w+ grade))|since i was (?:\d+|one|two|three|four|five|six|seven|eight|nine|"
    r"ten|eleven|twelve|a kid|little|small)|(?:at|when i was) (?:age )?(?:\d+|six|seven|eight|nine|ten|eleven|twelve)\b(?! (?:am|pm|o\'?clock|minutes))|"
    r"i graduated|i (?:finished|started|left) (?:high |middle |primary |grade )?school|my (?:school|prom|graduation)|in (?:first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|"
    r"\d+(?:st|nd|rd|th)) grade|my (?:teachers?|classmates) used to|my (?:grand)?parents'? (?:place|house|farmhouse|farm|"
    r"home))\b",
    r"\bif (?:a|an|some) (?:machine|bot|robot|computer|program|a\.?i\.?) (?:was|were) (?:behind|writing|typing|answering) "
    r"(?:this|these|me)\b",
    r"\b(?:typing|type|writing|write|pressing|press|thumbing)(?: [\w'-]+){0,3} myself\b",
    r"\b(?:if|wish) i (?:were|was) (?:a |an |some )?(?:program|bot|robot|machine|computer|a\.?i\.?|software|chatbot)\b",
    # a negation with a machine noun: "no code running me", "nothing is generating these words", "not a factory"
    r"\b(?:no|not|nobody|no one|no-one|nothing|isn'?t any|there'?s no|never|without any)\b[^.!?,;]{0,25}?\b(?:code|"
    r"program(?:med)?|software|bot|model|script|algorithm|server(?: farm)?|computer|machine|ones and zeros|lab|system|"
    r"circuits?|factory|generat\w*|automated|engine|chip|machinery|neural network|wires|battery|mechanical|robotic|"
    r"powered)\b"
    r"(?! (?:could|would|can|will|for|of|on earth|in the world)\b)",
    r"\b(?:nobody|no one|no-one)(?:'s| is)? (?:wrote|programmed|built|coded|made|designed|scripted|booted|operating|"
    r"controlling|running|installed) me\b",
    _BODY_GUARD + r"\b(?:an? )?(?:software|machines?|computers?|robots?|bots?|programs?|code|circuits?) (?:don'?t|doesn'?t|"
    r"do not|does not|can'?t|cannot|wouldn'?t|would not) (?:get|have|do|eat|breathe|sneeze|catch|snore)\b",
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
