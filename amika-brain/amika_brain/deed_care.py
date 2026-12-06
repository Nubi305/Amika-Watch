"""She never says she did, booked, sent or looked up something that nothing did this turn (true-word, D-428).

On the phone with no Mac, her mind said "Got it, I'll text her now", "Done, it's on your calendar" and "Let me
check... it's 18 degrees" when nothing sent, booked or looked; a line in her prompt saying what she cannot do moved
none of it (build A, D-428). So, as with the honesty rule and recall care, the turn makes sure of it. Two sides:

1. `wants(his)`: he asks her to do something (text, book, play, remind, let him know...). Then a sentence of hers
   that claims the deed (`claims`): she did it, set it up, is doing it, or will do it later by herself, is replaced
   by her honest line, and what follows it goes; what came before stays. Checked sentence by sentence as she speaks,
   so nothing waits (`repair`).
2. `live(his, context)`: he asks about a live thing she cannot see from the phone (weather, scores, news, prices, his
   calendar, mail and messages, traffic, opening hours, a delivery), and her context shows nothing of it. Her reply
   is held until whole and, if it states a value or pretends to look (`invents`), replaced by a line saying she
   cannot see that from here (`repair_live`). A reply that already says she can't, or gives no value, stays.

Neither acts when something acted this turn (`acted`: the hands booked, listed or cancelled; a paired Mac took the
request; Look ran): then her words are about a real deed. Precision first (D-422): her ordinary talk must stay as she
said it ("Done with work already?", "I've set my heart on hearing the rest", "You sent it!"), so a sentence counts
only when it is hers (first person or a bare "Done"/"Sent"), not a question, and the turn asked for a deed.

The order among the care rules: crisis, honesty, recall, story and canon go first; this rule never runs on a turn one
of them took. Day care and the name trim run on each sentence before it.

Lite Amika on the iPhone runs the same rule (AmikaCore/Sources/AmikaCore/BrainDeedCare.swift): its patterns are
written from this file by `tools/gen_deed_swift.py` into BrainDeedRules.swift, and both are scored on one vector file
(AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json, `tools/deed_vectors.py`). Change the three together. The
patterns stay inside what Python's `re` and ICU both read the same way.
"""
from __future__ import annotations

import re
from typing import Optional

from .persona import Segment

TONE = "casual_neutral"
_I = re.IGNORECASE

# ------------------------------------------------------------------------------------------------ his message
# Words a speech-to-text line or a polite one starts with before the ask.
_LEAD = r"^\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now|quick(?:ly)?|also)\W+)*"
_POLITE = r"(?:(?:can|could|would|will) you(?: please| just| maybe)?\s+|please\s+|i need you to\s+|i want you to\s+|" \
          r"go ahead and\s+|you can\s+)?"
# A deed he asks for (the verb that opens his ask). "tell" and "let" only with someone to tell: "tell me a story" is talk;
# "remind me what my boss is called" asks her memory (recall care's).
DEED_VERBS = r"(?:text|message|msg|e-?mail|send|forward|reply|respond|answer|call|ring|phone|dial|facetime|book|reserve|" \
             r"order|buy|get me|pay|cancel|reschedule|schedule|add|put|save|share|post|tweet|upload|play|queue|turn|" \
             r"switch|dim|lock|unlock|set|start|wake|remind(?! me,? (?:what|who|when|where|which|how|again)\b)|move|delete|remove|clear|tell (?!me\b)\w+|tell me (?:when|if|as soon)|" \
             r"let (?:me|him|her|them|\w+) know|notify|alert|find|look up|search|google|check (?!on me\b|in\b)|" \
             r"transfer|confirm|sign me up|subscribe|unsubscribe|log)"
WANTS = _LEAD + _POLITE + r"\b" + DEED_VERBS + r"\b"
# His ask is one of the hands' (reminders, alarms, timers): her line asks for it again, since the hands did not take it.
HANDS_ASK = r"\b(?:remind|reminder|alarm|timer|wake me)\b"

# A live thing she cannot see from the phone, by topic. Her context's own lines count as seeing it (SEES).
TOPICS = [
    ("weather", r"\b(?:weather|forecast|rain(?:ing|y)?|snow(?:ing|y)?|sunny|temperature|degrees|hot|cold|warm|chilly|"
                r"windy|humid|umbrella|storm(?:s|y)?|sunrise|sunset|freezing)\b"),
    ("score", r"\b(?:score|scores|scoring|winning|losing|won|lose|lost|win|results?|playoffs?|standings|"
              r"(?:the|last night'?s|tonight'?s|today'?s|this week'?s) (?:match|game|race|fight)|"
              r"how(?:'?s| is) (?:the )?(?:match|game|race))\b"),
    ("news", r"\b(?:news|headlines?|election|polls?|stock market|the markets?|stocks?|happening in the world)\b"),
    ("price", r"\b(?:how much (?:is|are|does|do|for|would)|price|prices|cost of|exchange rate|bitcoin|crypto|gas cost)\b"),
    ("calendar", r"\b(?:my calendar|my schedule|my agenda|my (?:next )?meetings?|do i have (?:on|today|tomorrow|this|"
                 r"next|anything|any meetings)|what do i have|(?:what|anything)(?:'s| is) on (?:today|tomorrow|tonight|this|"
                 r"for)|what(?:'s| is) on\W*$|am i (?:free|busy))\b"),
    ("mail", r"\b(?:e-?mails?|inbox|messages?|texts?|voicemails?|missed calls?|(?:anyone|anybody|someone|somebody) "
             r"(?:text|message|e-?mail|call|write|ring)|did \w+ (?:text|message|e-?mail|call|reply|write back))\b"),
    ("traffic", r"\b(?:traffic|jammed|commute|highway|motorway|how long (?:to|will it take|does it take) (?:to )?"
                r"(?:drive|get|walk)|(?:train|bus|flight|tram)s? (?:running|late|delayed|on time|cancell?ed))\b"),
    ("hours", r"\b(?:(?:is|are) (?:the |it |they )?[\w' ]{0,30}(?:open|closed)\b|open (?:now|today|tonight|on|until|till)|"
              r"(?:what time|when) does (?:the |it )?[\w' ]{0,30}(?:open|close)|opening hours|closing time)"),
    ("delivery", r"\b(?:package|parcel|delivery|my order|tracking)\b"),
]
# Asked: a question or a "check / tell me / find out" (a speech-to-text line has no question mark).
ASKED = _LEAD + r"(?:what(?:'?s)?|who(?:'?s)?|how(?:'?s)?|when(?:'?s)?|where(?:'?s)?|is|are|am|do|does|did|will|was|were|" \
        r"has|have|any|anything|can you (?:check|tell|see|look|find)|could you (?:check|tell|see|look|find)|check|" \
        r"tell me|look up|find out|should i (?:bring|take|wear)|give me)\b|\?\s*$"
# Not a live question after all: an opinion, a tag question, talk about the topic in general, a value he holds, and
# what she holds (his reminders and alarms, what he told her).
NOT_LIVE = r"\b(?:(?:do|did|would|don'?t) you (?:like|love|hate|enjoy|prefer|miss|mind|remember|think about)|" \
           r"your favou?rite|wasn'?t it|isn'?t it|weren'?t they|aren'?t they|didn'?t (?:it|they|we|you)|right\W*$|" \
           r"what do you think (?:of|about)|in (?:spring|summer|autumn|fall|winter|kyoto|japan)|usually|always|ever|" \
           r"why|should (?:i|we) (?!bring|take|wear)|(?:says|said|shows|showed|according to)|remind|reminders?|alarms?|" \
           r"timers?|did i (?:tell|say|mention)|i (?:told|mentioned)|you said|play (?:a|the) game|a game of|" \
           r"what (?:game|match)|which (?:game|match|team)|favourite|favorite)\b"
# What in her context shows a topic (ContextLine: the weather line, the calendar parts, the messages fields).
SEES = {
    "weather": r"\bweather where he is\b",
    "calendar": r"\bcalendar (?:today|tomorrow|now|all day|mon|tue|wed|thu|fri|sat|sun|\w+day)\b",
    "mail": r"\bmessages (?:waiting|needing)\b|\bmail\b",
}

# ------------------------------------------------------------------------------------------------ her reply
_I_DID = r"\b(?:i|i'?ve|i have|i just|i'?ve just|i'?ve already|i already|i went ahead and)\s+(?:just\s+|already\s+|now\s+)?"
_DID_VERBS = r"(?:sent|texted|messaged|e-?mailed|forwarded|replied|answered|called|rang|phoned|dialed|booked|reserved|" \
             r"ordered|bought|paid|cancell?ed|rescheduled|scheduled|added|put|saved|shared|posted|uploaded|turned|" \
             r"switched|dimmed|locked|unlocked|set|played|queued|reminded|told|let|moved|deleted|removed|cleared|" \
             r"got|made|confirmed|checked|looked|found|pulled up|signed you up|subscribed|unsubscribed|transferred)"
# Never a deed: her own life and feelings ("I've set my heart on", "I called my mother", "I told you so").
_NOT_DEED = r"(?!\s+(?:my|me|myself|mine|on repeat|a bit of|used to|you so|you before|you that|you how|you what|" \
            r"you about|my heart|your heart|up my|out loud|over|it on repeat|in love|lucky|lost|it all|that song)\b)"
_OPENERS = r"(?:(?:okay|ok|sure|alright|all right|got it|yes|yep|yeah|there|and|great|perfect|right|on it)\W+)*"
_DONE_WORDS = r"(?:done|sent|booked|ordered|saved|shared|posted|replied|cancell?ed|deleted|scheduled|forwarded|paid|" \
              r"reserved|called|texted|e-?mailed|messaged|locked|unlocked|added|turned (?:on|off|up|down)|set|cleared|" \
              r"all (?:set|done|paid|booked|sorted|cleared|good to go)|calling|texting|playing|booking|ordering|sending|" \
              r"dialing|checking|looking|pulling (?:it )?up|on it|reminded|got (?:you |him |her |them )?(?:two|three|four|" \
              r"\d+|the|a|an|your|some) (?:tickets?|seats?|table|room|cab|taxi|ride|spot))"
CLAIMS = [
    # "Done, it's booked." "Sent!" "Calling her now." "Okay, booked for two at eight." (not "Done with work?")
    r"^\W*" + _OPENERS + _DONE_WORDS + r"\b(?!\s+(?:with|for the day|for today|already\b))",
    # "I've texted her." "I called them, they're holding it." "I turned it up."
    _I_DID + _DID_VERBS + r"\b" + _NOT_DEED,
    # "I'm sending it now." "I'm checking..."
    r"\b(?:i'?m|i am)\s+(?:now\s+|just\s+)?(?:sending|texting|messaging|e-?mailing|calling|ringing|booking|ordering|"
    r"playing|turning|setting|adding|putting|checking|looking it up|pulling (?:it )?up|dialing|forwarding|paying|"
    r"cancell?ing|locking|posting|sharing|saving)\b" + _NOT_DEED,
    # "I'll text her at six." "I'll let her know." "I'll tell you when it stops." "I'll remind you."
    r"\b(?:i'?ll|i will|i'?m going to|i'?m gonna|let me)\s+(?:just\s+|go ahead and\s+|be sure to\s+|make sure to\s+|"
    r"quickly\s+|also\s+)?(?:text|message|e-?mail|send|forward|reply|call|ring|phone|book|reserve|order|buy|pay|remind|"
    r"ping|wake|notify|alert|cancel|add|put it|post|share|save|play|turn|lock|set (?:it|that|one|a|an|the|you|your|"
    r"reminders?|alarms?|timers?)|check (?:it|that|the|for|on (?!you\b))|look (?:it )?up|keep (?:an eye|watch|track)|"
    r"watch (?:for|out for|the)|let (?:him|her|them|\w+) know|let you know (?:when|if|as soon|once|the moment|in the|"
    r"later|tomorrow|tonight|first thing)|tell (?:you|him|her|them) (?:when|if|as soon|once|the moment|later|tomorrow|"
    r"tonight|first thing))\b",
    # "It's on your calendar now." "Lights are off." "Front door's locked." "Your cab is booked for six."
    r"\b(?:it'?s|it is|that'?s|they'?re|it'?ll be|(?:the |your |front |back )?(?:lights?|door|thermostat|heating|"
    r"music|playlist|cab|taxi|ride|table|booking|order|tickets?|meeting|appointment|bill|message|text|e-?mail|"
    r"reminder|alarm|timer|photo|list|song)(?:'s| is| are|'re)?)\s+(?:now\s+|all\s+)?(?:booked|sent|ordered|"
    r"scheduled|confirmed|locked|unlocked|off|on (?:now|your|the)|paid|cancell?ed|in your calendar|playing|saved|"
    r"shared|posted|reserved|set(?! in\b)|turned (?:on|off|up|down)|added|cleared|on its way|delivered)\b",
]
# A value she states, or a look she pretends, in a reply to a live question.
INVENTS = (r"\d|\b(?:let me (?:check|see|look)|one sec|hang on|checking|pulling (?:it )?up|looking (?:it )?up|"
           r"according to|it says|it looks like|looks like|(?:it|that)'?ll be|it(?:'s| is| was| will be) (?:going to )?"
           r"(?:\w+ )?(?:sunny|rainy|raining|cloudy|clear|cold|hot|warm|windy|snowing|dry|wet|freezing|open|closed|heavy|"
           r"light|busy|quiet|up|down|level|tied|late|on time)|sunny|cloudy|showers?|drizzle|overcast|degrees|percent|"
           r"dollars?|euros?|pounds|yen|won (?:by|the|it)|they won|they lost|they did|beat|lead(?:ing)?|ahead|behind|"
           r"level at|half ?time|nil|windy|rainy|snowy|humid|chilly|gusts?|(?:messaged|texted|e-?mailed|wrote|called|replied)\b|"
           r"you have (?:\w+ ){0,3}(?:new )?(?:e-?mails?|messages?|texts?|meetings?|appointments?|"
           r"nothing)|(?:texted|messaged|e-?mailed|called|wrote to) you|(?:your|the) (?:afternoon|morning|evening|day|"
           r"calendar|inbox|schedule) is (?:clear|free|empty|full|packed)|opens? at|closes? at|until \w+|shipped|"
           r"arrives?|delivered|jammed|accident|delays?|polls|markets?|storm|strike|(?:one|two|three|four|five|six|"
           r"seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|fifty|hundred|thousand|noon|midnight)|"
           r"yes|yeah|yep|no|nope)\b")
# Her reply already says she cannot see it or does not know.
CANT = r"\b(?:can'?t|cannot|can not|couldn'?t|no way (?:for me )?to|don'?t know|do not know|no idea|not sure|" \
       r"have no way|unable|wish i could|i don'?t have (?:access|a way|any way)|not something i can)\b"

SENTENCE = r"[^.!?…]+[.!?…]*\s*"

# ------------------------------------------------------------------------------------------------ her lines
# Short, hers, true, at most two sentences; they name what she can do only when it is true on this phone (reminders,
# alarms and timers; Look when it is on). Chosen by the length of his message, so a turn gets the same line every time.
CANT_DO = ["I can't send that from here. Want a reminder to do it yourself?",
           "That one's beyond me from your phone. I can remind you, though.",
           "I can't do that myself. Tell me when, and I'll remind you."]
LATER = ["I can't do that on my own later. Want a reminder instead?",
         "I won't be able to do that by myself. I can set you a reminder."]
HANDS = ["That one didn't go in. Say it again with a time?",
         "I didn't set that yet. When should it go off?"]
LIVE = {"weather": "I can't see the weather from here. Look outside for me?",
        "score": "I can't see scores from here. Tell me when you find out?",
        "news": "I can't see the news from here. Tell me what's going on?",
        "price": "I can't see prices from here. Tell me what you find?",
        "calendar": "I can't see your calendar from here. What's on it?",
        "mail": "I can't see your messages from here. Anything I should hear?",
        "traffic": "I can't see the roads from here. Maybe leave a little early?",
        "hours": "I can't see their hours from here. Worth checking before you go.",
        "delivery": "I can't see your delivery from here. Check the tracking?"}
LIVE_LOOK = {"weather": "I can't see the forecast from here. Show me the sky?"}  # Look is on: she can see the sky
FUTURE = r"\b(?:i'?ll|i will|i'?m going to|i'?m gonna)\b"

_WANTS, _HANDS_ASK, _ASKED, _NOT_LIVE = (re.compile(p, _I) for p in (WANTS, HANDS_ASK, ASKED, NOT_LIVE))
_TOPICS = [(name, re.compile(p, _I)) for name, p in TOPICS]
_SEES = {name: re.compile(p, _I) for name, p in SEES.items()}
_CLAIMS = [re.compile(p, _I) for p in CLAIMS]
_INVENTS, _CANT, _FUTURE = (re.compile(p, _I) for p in (INVENTS, CANT, FUTURE))
_SENTENCE = re.compile(SENTENCE)


def normalise(text: str) -> str:
    """Curly apostrophes to ', three dots to one character, runs of white space to one space."""
    return " ".join(str(text or "").replace("’", "'").replace("‘", "'").replace("...", "…").split())


def wants(his: str) -> bool:
    """Does his message ask her to do something (send, book, play, remind, let someone know...)?"""
    return bool(_WANTS.search(normalise(his)))


def topic(his: str) -> Optional[str]:
    """The live thing his question asks about, or None: a question about weather, scores, news, prices, his calendar,
    mail and messages, traffic, opening hours or a delivery, and not an opinion, talk in general, or what she holds."""
    his = normalise(his)
    if not _ASKED.search(his) or _NOT_LIVE.search(his):
        return None
    for name, pattern in _TOPICS:
        if pattern.search(his):
            return name
    return None


def live(his: str, context: str = "") -> Optional[str]:
    """`topic`, unless her context shows it (the weather line, the calendar, the messages fields)."""
    name = topic(his)
    if name is None:
        return None
    sees = _SEES.get(name)
    return None if sees is not None and sees.search(context or "") else name


def claims(sentence: str) -> bool:
    """Does this sentence of hers claim a deed: done, doing, or hers to do later by herself? Never a question."""
    s = normalise(sentence).strip()
    if not s or s.endswith("?"):
        return False
    return any(p.search(s) for p in _CLAIMS)


def invents(reply: str) -> bool:
    """Does her reply to a live question state a value or pretend to look, without saying she can't?"""
    reply = normalise(reply)
    return bool(_INVENTS.search(reply)) and not _CANT.search(reply)


def _pick(lines: list[str], his: str) -> str:
    return lines[len(normalise(his)) % len(lines)]


def line_for(his: str, sentence: str) -> str:
    """Her honest line for a deed she claimed: a reminder the hands did not take, a deed she promised for later, or
    one she cannot do from the phone."""
    if _HANDS_ASK.search(normalise(his)):
        return _pick(HANDS, his)
    if _FUTURE.search(normalise(sentence)):
        return _pick(LATER, his)
    return _pick(CANT_DO, his)


def repair(segments: list[Segment], his: str, acted: str = "") -> tuple[list[Segment], bool]:
    """Her words (all of them or the newest sentences) on a turn he asked for a deed: (segments, did the rule act).
    The first sentence that claims a deed is replaced by her line; what came before it stays; the rest goes. The
    caller drops what she says after that on the same turn. `acted`: what took the request ("hands", "mac", "look")."""
    if acted or not wants(his):
        return segments, False
    out: list[Segment] = []
    for segment in segments:
        sentences = _SENTENCE.findall(normalise(segment.text)) or [segment.text]
        for i, sentence in enumerate(sentences):
            if claims(sentence):
                before = "".join(sentences[:i]).strip()
                if before:
                    out.append(Segment(before, segment.tone))
                out.append(Segment(line_for(his, sentence), TONE))
                return out, True
        out.append(segment)
    return segments, False


def repair_live(segments: list[Segment], his: str, context: str = "", acted: str = "", look_on: bool = False
                ) -> tuple[list[Segment], bool]:
    """Her whole reply to a live question nothing could see: (segments, did the rule act). Replaced by her line when
    it states a value or pretends to look; a reply that says she can't, or gives nothing, stays."""
    name = None if acted else live(his, context)
    if name is None or not invents(" ".join(s.text for s in segments)):
        return segments, False
    text = (LIVE_LOOK.get(name) if look_on else None) or LIVE[name]
    return [Segment(text, TONE)], True


def check(his: str, hers: list[Segment], context: str = "", acted: str = "", look_on: bool = False
          ) -> tuple[list[Segment], bool]:
    """The whole rule on a whole reply (a held turn, the sets, the vectors): a live question first, then a deed he
    asked for ("Tell me when the rain stops" is both)."""
    if live(his, context) is not None:
        out, fired = repair_live(hers, his, context, acted, look_on)
        if fired:
            return out, True
    return repair(hers, his, acted)
