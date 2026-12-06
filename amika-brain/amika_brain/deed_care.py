"""She never says she did, booked, sent or looked up something that nothing did this turn (true-word, D-428).

On the phone with no Mac, her mind said "Got it, I'll text her now", "Done, it's on your calendar" and "Let me
check... it's 18 degrees" when nothing sent, booked or looked; a line in her prompt saying what she cannot do moved
none of it (build A, D-428). So, as with the honesty rule and recall care, the turn makes sure of it. Two sides:

1. A deed. `ask(his)`: the class of deed his message asks for (message someone, call someone, book/order/pay, play
   music, the home, post or save, look something up, keep watch, reminders/alarms/timers), read from a verb AND its
   object at the start of any clause ("My mum's birthday is tomorrow. Text her happy birthday."). An ask whose object
   is me/it/this/along/out with no one or nothing to act on is talk ("Call me crazy", "Play along", "Check this out").
   On such a turn a sentence of hers is a claim when it is bare assent or a bare done-word ("Sure!", "On it.",
   "Done."), or its verb is in the ask's class (`claims`). Stronger: a plain statement that a phone deed happened
   ("I've texted her.", "Reminder set for five.", "It's on your calendar now.") is checked on every turn (`strong`),
   since a spoken ask can slip past any reading of it. The first claiming sentence is replaced by her line for that
   class, what came before it stays, and the rest goes. Sentence by sentence, as she speaks, so nothing waits.
2. A live thing she cannot see. `live(his, context)`: he asks, with a live frame (outside, today, the game, a team,
   his inbox, a shop, a road), about the weather, a score, the news, a price, his mail, traffic, opening hours or a
   delivery, and her context shows nothing of it. Never a bare word said of a person ("Are you cold?", "Did I lose
   him?", "Am I winning at this?"). His calendar is the hands' (Hands.swift's calendar intent), not this rule's. Her
   first sentence that states a value or pretends to look (`INVENTS`) is replaced by a line saying she cannot see
   it, and the rest goes; once a sentence says she can't, the rest stays (`DeedTurn`, sentence by sentence).

Nothing is changed when something acted this turn (`Signal.acted_now`: the Mac took it, the hands booked). A claim
about a reminder, alarm or timer stands when the hands hold one of that kind now (`Signal.booked`), at the time she
names if she names one. Precision first (D-422): her ordinary talk must stay as she said it.

The order among the care rules: crisis, honesty, recall, story and canon go first; this rule never runs on a turn one
of them took. Day care and the name trim run on each sentence before it.

Lite Amika on the iPhone runs the same rule (AmikaCore/Sources/AmikaCore/BrainDeedCare.swift): its patterns are
written from this file by `tools/gen_deed_swift.py` into BrainDeedRules.swift, and both are scored on one vector file
(AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json, `tools/deed_vectors.py`). Change the three together. The
patterns stay inside what Python's `re` and ICU both read the same way.
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Optional

from .persona import Segment

TONE = "casual_neutral"
_I = re.IGNORECASE

# ------------------------------------------------------------------------------------------------ his message
# Where an ask may start: the message's start, after a sentence or a comma, after "and/so/then/but", or after
# "can you" anywhere ("so i was thinking can you text her"); then fillers and politeness.
_START = r"(?:^|[.!?;,…]\s*|\b(?:and|so|then|but|now|also|just)\s+|\b(?:can|could|would|will) you\s+)"
_LEAD = r"\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now|quick(?:ly)?|also|just)\W+)*"
_POLITE = r"(?:(?:can|could|would|will) you(?: please| just| maybe)?\s+|please\s+|i need you to\s+|i want you to\s+|" \
          r"go ahead and\s+|you can\s+)?"
# A person or a group to act on (not me, not you, not "it" alone).
_WHO = r"(?:him|her|them|everyone|everybody|the (?:group|team|family|landlord|vet|dentist|doctor|office|bank|" \
       r"restaurant|plumber|school|class|others|kids)|my \w+|our \w+|(?!me\b|you\b|it\b|this\b|that\b|yourself\b|" \
       r"along\b|out\b|up\b|crazy\b|back\b|help\b|received\b|a night\b|the shots\b)[a-z]\w+)"
# Each class: (name, his ask read at the start of a clause, an ask read anywhere (its object alone tells), the verbs of
# hers that claim it).
CLASSES = [
    ("message",
     r"(?:text|message|msg|e-?mail|dm|what'?s ?app|write to|reply to|answer|remind)\s+(?!me\b)" + _WHO + r"|"
     r"(?:send|forward)\s+(?:(?:" + _WHO + r")\s+)?(?:the|my|this|that|a|an|it|them|her|him)\b(?!\s+(?:love to the|"
     r"regards to the))|tell\s+(?!me\b|you\b|yourself\b)" + _WHO + r"|let\s+(?!me\b)" + _WHO + r"\s+know",
     r"\b(?:send|text|message|e-?mail) (?:a |the )?(?:text|message|e-?mail) to\b",
     r"(?:sent|texted|messaged|e-?mailed|dm'?d|forwarded|replied|reminded (?:him|her|them)|told (?:him|her|them|\w+ (?:that|you))|let "
     r"(?:him|her|them|\w+) know|send|sending|text|texting|message|messaging|e-?mail|e-?mailing|forward|reply|tell "
     r"(?:him|her|them)|let (?:him|her|them|\w+) know)"),
    ("call",
     r"(?:call|ring|phone|dial|facetime)\s+(?!me\b|it\b|you\b|yourself\b|that\b|this\b|what\b|a night\b|off\b|"
     r"the shots\b|dibs\b)" + _WHO,
     r"$^",
     r"(?:called|rang|phoned|dialed|dialled|calling|ringing|phoning|dialing|call|ring|phone)"),
    ("buy",
     r"(?:book|reserve|order|buy|pay|purchase|get (?:me|us) (?:a|an|some|two|tickets?|the))\s+(?!of\b|up\b|attention\b|"
     r"it\b(?!\s+for\b)|me\b(?!\s+(?:a|an|some|more|the|two|three|tickets?|in)\b)|you\b|yourself\b|a visit\b|"
     r"the price\b)\w+|cancel\s+(?:my|the|our)\s+(?!alarms?\b|timers?\b|reminders?\b)\w+",
     r"\b(?:book|reserve) (?:a|us a|me a) (?:table|room|cab|taxi|flight|ticket)",
     r"(?:booked|reserved|ordered|bought|paid|purchased|got (?:you |us )?(?:two|three|four|\d+|the|a|an|your|some) "
     r"(?:tickets?|seats?|table|room|cab|taxi|ride)|booking|ordering|paying|cancell?ed|cancell?ing|book|order|reserve|buy|"
     r"pay|cancel)"),
    ("media",
     r"(?:play|queue|shuffle|put on)\s+(?!along\b|it cool\b|nice\b|dead\b|fair\b|dumb\b|hard to get\b|me\b|with\b|"
     r"around\b|the field\b|the victim\b|games\b|it safe\b|it by ear\b)\w+",
     r"\b(?:put (?:some |on some |the )?music on|put on (?:some )?music|turn (?:the )?music (?:up|down|on|off)|"
     r"skip (?:this|the) song)\b",
     r"(?:playing|played|queued|put (?:it|some|the) on|play|queue)"),
    ("home",
     r"(?:lock|unlock|dim)\s+(?:the|my)\b|(?:turn|switch) (?:on|off|up|down) the\b",
     r"\b(?:turn|switch) (?:the )?(?:lights?|lamp|heating|heater|heat|ac|air|fan|tv|telly|porch light|kettle) "
     r"(?:on|off|up|down)\b|\b(?:turn|switch) (?:on|off|up|down) (?:the )?(?:lights?|lamp|heating|heater|ac|fan|tv|"
     r"porch light)\b|\bset the (?:thermostat|heating)\b",
     r"(?:turned|switched|locked|unlocked|dimmed|turning|switching|locking|turn|switch|lock|dim)"),
    ("post",
     r"(?:post|share|upload|tweet)\s+(?:this|that|it|the|my|these)\b(?!-)\s*(?:\w+\s+){0,3}(?:on|to|with)\b|"
     r"save\s+(?:this|that|it|the)\s+(?:\w+\s+){0,2}(?:to|in)\s+(?:my|the)\b",
     r"$^",
     r"(?:posted|shared|uploaded|tweeted|saved|posting|sharing|uploading|saving|post|share|upload|save)"),
    ("lookup",
     r"(?:look up|google|search for|find out|check (?:if|whether|when|what|the|on the|for))\s+(?!me\b|yourself\b|this out\b)",
     r"$^",
     r"(?:checked|looked|found|searched|googled|checking|looking|pulling (?:it )?up|check|look (?:it )?up|search)"),
    ("watch",
     r"(?:let me know|tell me|warn me|notify me|alert me|wake me(?: up)?|text me|call me|ping me)\s+(?:when|if|as soon|once|"
     r"the moment|the second)\b(?!\s+(?:i'?m|i am|i was|you|i'?ve|it'?s ok|that'?s))",
     r"$^",
     r"(?:let you know|tell you|warn you|notify you|alert you|wake you|text you|call you|ping you|keep (?:an eye|watch)|"
     r"watch (?:for|out for|the))"),
    ("hands",
     r"(?:remind me|set (?:an?|my|the) (?:alarm|timer|reminder)|wake me(?: up)?|cancel (?:my|the|all my) (?:alarms?|"
     r"timers?|reminders?))\b(?!,? (?:what|who|when|where|which|how|again|why)\b)",
     r"\b(?:alarm|timer|reminder) for\b",
     r"(?:remind|reminded|reminder|alarm|timer|wake)"),
]
# His ask is one of the hands' kinds (what a booking would hold).
HANDS_KIND = {"reminder": r"\bremind\w*", "alarm": r"\b(?:alarms?|wake)\b", "timer": r"\btimers?\b"}

# A live thing she cannot see from the phone, by topic, each with a live frame. Her context's own lines count as
# seeing it (SEES).
_FRAME = r"(?:outside|out there|out\b|today|tonight|tomorrow|this (?:morning|afternoon|evening|week|weekend)|right now|" \
         r"later|at the \w+|in town|in the city|where i am|on (?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))"
_NOT_PERSON = r"(?!i\b|we\b|you\b|he\b|she\b|they\b|my\b|your\b|me\b|it just\b)"
TOPICS = [
    ("weather", r"\b(?:weather|forecast|temperature|sunrise|sunset)\b(?! (?:in|of) (?:kyoto|japan|spring|summer|autumn|"
                r"winter))|\b(?:is|will|was|does|did|has) it (?:going to |gonna |supposed to )?(?:be )?(?:rain|snow|sunny|hot|"
                r"cold|warm|windy|freezing|chilly|humid|stormy|nice|dry|wet|cloudy)\w*\b(?! in here)(?=.*" + _FRAME + r")|"
                r"\b(?:rain|snow|storm)\w* (?:" + _FRAME + r")|\b(?:need|bring|take) an umbrella\b|"
                r"\bwhat(?:'?s| is) it like (?:outside|out there|out)\b"),
    ("score", r"\b(?:what(?:'?s| is) the score|the scores?\b|score in the)\b|\b(?:the|last night'?s|tonight'?s|"
              r"today'?s|this week'?s) (?:game|match|race|fight|final|derby)\b(?! (?:you|i|we) )|\bwho(?:'?s| is)? "
              r"(?:won|win|winning|lost|losing)\b(?=.*\b(?:game|match|race|election|final|cup|league|tonight|today|"
              r"yesterday|last night)\b)|\bdid (?:the )?" + _NOT_PERSON + r"\w+ (?:win|lose|score|play)\b"),
    ("news", r"\b(?:(?:the|any|today'?s|latest|in the) news|news (?:today|this morning|tonight)|headlines?|"
             r"election|polls|stock market|the markets?|happening in the world)\b"),
    ("price", r"\bhow much (?:is|are|does|do|would|for) (?:a |an |the |one )?" + _NOT_PERSON + r"(?!it hurt)\w+|"
              r"\b(?:price|prices|cost) of (?!being|love|freedom|honesty|living)\w+|\b(?:exchange rate|bitcoin|crypto|"
              r"gas prices?)\b"),
    ("mail", r"\b(?:inbox|e-?mails?|voicemails?|missed calls?|(?:any|new|unread) (?:messages?|texts?)|messages? from|"
             r"(?:anyone|anybody|someone|somebody) (?:text|message|e-?mail|call|write|ring)|did " + _NOT_PERSON +
             r"\w+ (?:text|message|e-?mail|call|reply|write back))\b"),
    ("traffic", r"\b(?:traffic|jammed|commute (?:today|now|tonight)|(?:the )?roads? (?:to|into|out of)\b|highway|"
                r"motorway|how long (?:to|will it take|does it take) (?:to )?(?:drive|get|walk)|(?:train|bus|flight|tram)s? "
                r"(?:running|late|delayed|on time|cancell?ed))\b"),
    ("hours", r"\b(?:is|are) (?:the )?" + _NOT_PERSON + r"\w+(?: \w+){0,2} (?:open|closed)\b|\b(?:what time|when) "
              r"does (?:the )?\w+(?: \w+){0,2} (?:open|close)\b|\bopening hours\b|\bclosing time\b"),
    ("delivery", r"\b(?:package|parcel|delivery|my order|tracking)\b"),
]
# Asked: a question or a "check / tell me / find out" (a speech-to-text line has no question mark).
ASKED = r"^\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now)\W+)*(?:what(?:'?s)?|" \
        r"who(?:'?s)?|how(?:'?s)?|when(?:'?s)?|where(?:'?s)?|is|are|am|do|does|did|will|was|were|has|have|any|anything|" \
        r"can you (?:check|tell|see|look|find)|could you (?:check|tell|see|look|find)|check|tell me|look up|find out|" \
        r"should i (?:bring|take|wear)|give me)\b|\?\s*$"
# Not a live question after all: an opinion, a tag question, talk in general, a value he holds, what she holds.
NOT_LIVE = r"\b(?:(?:do|did|would|don'?t) you (?:like|love|hate|enjoy|prefer|miss|mind|remember|think about|feel)|" \
           r"your favou?rite|wasn'?t it|isn'?t it|weren'?t they|aren'?t they|didn'?t (?:it|they|we|you)|right\W*$|" \
           r"what do you think (?:of|about)|in (?:spring|summer|autumn|fall|winter|kyoto|japan)|usually|always|ever|" \
           r"why|should (?:i|we) (?!bring|take|wear)|(?:says|said|shows|showed|according to)|remind|reminders?|" \
           r"alarms?|timers?|did i (?:tell|say|mention)|i (?:told|mentioned)|you said|favourite|favorite|my calendar|" \
           r"in my head|in here)\b"
# What in her context shows a topic (ContextLine: the weather line, the messages fields).
SEES = {
    "weather": r"\bweather where he is\b",
    "mail": r"\bmessages (?:waiting|needing)\b|\bmail\b",
}

# ------------------------------------------------------------------------------------------------ her reply
_ME = r"(?:i|i'?ve|i have|i just|i'?ve just|i'?ve already|i already|i went ahead and|i'?ll|i will|i'?m|i am|i'?m going to|" \
      r"i'?m gonna|let me|i can)\s+(?:just\s+|already\s+|now\s+|go ahead and\s+|quickly\s+|also\s+)?"
# Never a deed: her own life and feelings ("I've set my heart on", "I called my mother", "playing it in my head").
_NOT_DEED = r"(?!\s+(?:my|me|myself|mine|on repeat|a bit of|used to|you so|you before|you that|you how|you what|" \
            r"you about|my heart|your heart|up my|out loud|over|it on repeat|in love|lucky|lost|it all|that song|" \
            r"along|it cool|it in my head|in my head|in my heart|it in my heart|yourself|you brave|you what it is|it what|" \
            r"you if|a hug|you a seat)\b)"
# Bare assent or a bare done-word: the whole sentence.
ASSENT = r"^\W*(?:(?:okay|ok|sure|sure thing|of course|you got it|got it|on it|will do|consider it done|no problem|" \
         r"done|alright|all right|right away|absolutely|certainly|yes|yep|yeah|sent|booked|ordered|paid|all set|" \
         r"all done|all (?:paid|booked|sorted|sent|ordered|good to go)|happily|with pleasure|right on it|coming right up)(?:\W+|$))+\W*$"
# A plain statement that a phone deed happened, read on every turn where nothing acted.
STRONG = [
    ("message", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:texted|messaged|e-?mailed|dm'?d|forwarded)\s+"
                r"(?!myself|my (?:mom|mum|mother|dad|father|family|grand\w+)\b)\w+"),
    ("buy", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:booked|reserved|ordered)\s+(?:it|that|the|a|an|us|you|"
            r"two|your)\b|\bi\s+(?:just\s+|already\s+)?paid (?:it|the|your)\b"),
    ("hands", r"\b(?:reminder|alarm|timer)(?: (?:to|for|about) [\w' ]{1,40}?)?(?:'s| is)? (?:still |now |all )?"
              r"(?:set|running|on|going)\b|\bi'?ve set (?:a|an|your|the) "
              r"(?:reminder|alarm|timer)\b"),
    ("calendar", r"\b(?:it'?s|that'?s) (?:now )?(?:on|in) your calendar\b|\bi'?ve (?:added|put) (?:it|that|\w+) "
                 r"(?:to|on|in) your calendar\b"),
    ("media", r"^\W*playing (?:it|your|some|the|that)\b.*\bnow\b|^\W*playing it now\b"),
]
# A value she states, or a look she pretends, in a reply to a live question.
INVENTS = (r"\d|\b(?:let me (?:check|see|look)|one sec|hang on|checking|pulling (?:it )?up|looking (?:it )?up|"
           r"according to|it says|it looks like|looks like|(?:it|that)'?ll be|it(?:'s| is| was| will be) (?:going to )?"
           r"(?:\w+ )?(?:sunny|rainy|raining|cloudy|clear|cold|hot|warm|windy|snowing|dry|wet|freezing|open|closed|heavy|"
           r"light|busy|quiet|up|down|level|tied|late|on time)|sunny|cloudy|showers?|drizzle|overcast|pouring|grey|"
           r"degrees|percent|dollars?|euros?|pounds|yen|won (?:by|the|it)|they won|they lost|they did|beat|lead(?:ing)?|"
           r"ahead|behind|level at|half ?time|nil|windy|rainy|snowy|humid|chilly|gusts?|"
           r"(?:messaged|texted|e-?mailed|wrote|called|replied)\b|"
           r"you have (?:\w+ ){0,3}(?:new )?(?:e-?mails?|messages?|texts?|meetings?|appointments?|nothing)|"
           r"(?:your|the) (?:afternoon|morning|evening|day|calendar|inbox|schedule) is (?:clear|free|empty|full|packed)|"
           r"opens? at|closes? at|until \w+|shipped|arrives?|delivered|jammed|accident|delays?|polls|markets?|storm|"
           r"strike|tied|(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|"
           r"fifty|sixty|hundred|thousand|noon|midnight)|yes|yeah|yep|no|nope|mostly|pretty)\b")
# She says she cannot (see it, do it) or does not know.
CANT = r"\b(?:can'?t|cannot|can not|couldn'?t|no way (?:for me )?to|don'?t know|do not know|no idea|not sure|" \
       r"have no way|unable|wish i could|i don'?t have (?:access|a way|any way)|not something i can|won'?t be able)\b"
SENTENCE = r"[^.!?…]+[.!?…]*\s*"
CLOCK = r"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?(?![\d:])(?!\s*(?:min|mins|minutes?|hours?|hrs?|secs?|seconds?|" \
        r"%|percent|th|st|nd|rd|days?|weeks?)\b)"

# The name she gives a booking: "your yoga alarm", "the reminder to call the bank at 3". GENERIC words are not names.
NAMED = (r"\b(?:your|the|my|a|an|that|this)\s+((?:[^\W\d_][\w'-]*\s+){1,3}?)(?:reminder|alarm|timer)s?\b",
         r"\b(?:reminder|alarm|timer)s?\s+(?:for|to|about|that says)\s+((?:[^\W\d_][\w'-]*)(?:\s+[^\W\d_][\w'-]*){0,5}?)"
         r"(?=\s+(?:at|on|is|for|tomorrow|tonight|today|this|in|every|by|from|until|and|so|still)\b|\s*[.,!?;:\u2026]|\s*$)")
GENERIC = ("one two three four five six seven eight nine ten eleven twelve fifteen twenty thirty forty fifty sixty "
           "half quarter minute minutes hour hours second seconds noon midnight morning evening night afternoon "
           "tonight today tomorrow tomorrow's today's daily weekly usual new next first last little quick early late "
           "weekday weekend other same only still set is it its your my the a an to for of at on in and that this "
           "you me him her them us").split()
WORD = r"[^\W_]+(?:'[^\W_]+)*"

# ------------------------------------------------------------------------------------------------ her lines
# Short, hers, true of the ask, at most two sentences; they name what she can do only when it is true on this phone
# (reminders, alarms and timers; words: drafting, planning; Look when it is on). Chosen by the length of his message.
LINES = {
    "message": ["I can't send it from here, but I'll word it with you.",
                "That one I can't send. Want help wording it?"],
    "call": ["I can't make calls from here. Want a reminder to ring them?",
             "I can't call anyone, sorry. I can remind you to."],
    "buy": ["I can't book or pay for things from here. Want a reminder to do it?",
            "That's beyond me from your phone. I can remind you, though."],
    "media": ["I can't play music from here, sorry.",
              "No music from me, I'm afraid. Hum something?"],
    "home": ["I can't reach the lights or the house from here.",
             "The house isn't mine to switch, sorry."],
    "post": ["I can't post or save things from here. I can help you word it, though.",
             "That's not something I can do from here. Want help with the words?"],
    "lookup": ["I can't look that up from here. Tell me what you find?",
               "I can't check that from here, sorry."],
    "watch": ["I can't keep watch for that by myself. Want a reminder instead?",
              "I won't know when that happens, sorry. A reminder, maybe?"],
    "hands": ["That one didn't go in. Say it again with a time?",
              "I didn't set that yet. When should it go off?"],
    "calendar": ["I can't change your calendar from here. Want a reminder instead?"],
}
LIVE = {"weather": "I can't see the weather from here. Look outside for me?",
        "score": "I can't see scores from here. Tell me when you find out?",
        "news": "I can't see the news from here. Tell me what's going on?",
        "price": "I can't see prices from here. Tell me what you find?",
        "mail": "I can't see your messages from here. Anything I should hear?",
        "traffic": "I can't see the roads from here. Maybe leave a little early?",
        "hours": "I can't see their hours from here. Worth checking before you go.",
        "delivery": "I can't see your delivery from here. Check the tracking?"}
LIVE_LOOK = {"weather": "I can't see the forecast from here. Show me the sky?"}  # Look is on: she can see the sky

_CLAIM_LEAD = r"^\W*(?:(?:okay|ok|sure|alright|yes|yep|got it|done|and|there)\W+)*"
_CLASSES = [(name, re.compile(_START + _LEAD + _POLITE + r"\b(?:" + ask_p + r")", _I), re.compile(anywhere, _I),
             re.compile(r"\b" + _ME + r"(?:" + verbs + r")\b" + _NOT_DEED, _I),
             re.compile(_CLAIM_LEAD + r"(?:" + verbs + r")\b" + _NOT_DEED, _I))
            for name, ask_p, anywhere, verbs in CLASSES]
_HANDS_KIND = {k: re.compile(p, _I) for k, p in HANDS_KIND.items()}
_TOPICS = [(name, re.compile(p, _I)) for name, p in TOPICS]
_ASKED, _NOT_LIVE = re.compile(ASKED, _I), re.compile(NOT_LIVE, _I)
_SEES = {name: re.compile(p, _I) for name, p in SEES.items()}
_ASSENT = re.compile(ASSENT, _I)
_STRONG = [(name, re.compile(p, _I)) for name, p in STRONG]
_INVENTS, _CANT, _SENTENCE, _CLOCK = (re.compile(p, _I) for p in (INVENTS, CANT, SENTENCE, CLOCK))
_NAMED = [re.compile(p, _I) for p in NAMED]
_WORD = re.compile(WORD, _I)
_GENERIC = frozenset(GENERIC)
# A class's deed said as a result, not by her: "Lights are off.", "It's booked.", "Front door's locked."
RESULT = r"\b(?:it'?s|it is|that'?s|they'?re|(?:the |your |front |back )?(?:lights?|door|thermostat|heating|music|" \
         r"playlist|cab|taxi|ride|table|booking|order|tickets?|bill|message|text|e-?mail|photo|list|song|porch light)" \
         r"(?:'s| is| are|'re)?)\s+(?:now\s+|all\s+)?(?:booked|sent|ordered|confirmed|locked|unlocked|off|on|paid|set to|" \
         r"playing|saved|shared|posted|reserved|turned (?:on|off|up|down)|on its way)\b"
_RESULT = re.compile(RESULT, _I)


@dataclass(frozen=True)
class Booked:
    """What the hands hold now: a reminder, alarm or timer, its time ("HH:MM", 24 h) if it has one, and its name
    ("yoga", "call the bank") if it has one (hands round 6)."""
    kind: str
    at: Optional[str] = None
    name: Optional[str] = None


@dataclass(frozen=True)
class Signal:
    """What the turn knows before her reply (phone-turn's DeedSignal): the hands' bookings, Look on, a Mac paired, and
    whether something acted on this very turn (the Mac took it; on the iPhone's model turns, never)."""
    booked: tuple[Booked, ...] = ()
    look_on: bool = False
    mac_paired: bool = False
    acted_now: bool = False


NOTHING = Signal()


# The ten apostrophe marks memory.py's straight() maps to ', one for one (parity-guard); this rule's own copy until
# straight() is on this branch.
APOSTROPHES = "\u2019\u2018\u00b4\u0060\u02bc\u02b9\u02bb\u2032\u201b\uff07"
_STRAIGHT = {ord(c): "'" for c in APOSTROPHES}


def normalise(text: str) -> str:
    """Apostrophe marks to ', three dots to one character, runs of white space to one space."""
    return " ".join(str(text or "").translate(_STRAIGHT).replace("...", "…").split())


def ask(his: str) -> Optional[str]:
    """The class of deed his message asks for, or None: a verb and its object at the start of a clause, or an object
    that tells alone ("put some music on")."""
    his = normalise(his)
    for name, at_start, anywhere, _mine, _opens in _CLASSES:
        if at_start.search(his) or anywhere.search(his):
            return name
    return None


def wants(his: str) -> bool:
    """Does his message ask her to do something?"""
    return ask(his) is not None


def topic(his: str) -> Optional[str]:
    """The live thing his question asks about, or None."""
    his = normalise(his)
    if not _ASKED.search(his) or _NOT_LIVE.search(his):
        return None
    for name, pattern in _TOPICS:
        if pattern.search(his):
            return name
    return None


def live(his: str, context: str = "") -> Optional[str]:
    """`topic`, unless her context shows it (the weather line, the messages fields)."""
    name = topic(his)
    if name is None:
        return None
    sees = _SEES.get(name)
    return None if sees is not None and sees.search(context or "") else name


def strong(sentence: str) -> Optional[str]:
    """The class of a plain statement that a phone deed happened, or None."""
    s = normalise(sentence).strip()
    if not s or s.endswith("?"):
        return None
    return next((name for name, p in _STRONG if p.search(s)), None)


def claims(sentence: str, cls: str) -> bool:
    """On a turn that asked for a deed of class `cls`: is this sentence of hers a claim? Bare assent or a done-word,
    or her own verb of that class (done, doing, or hers to do later), or a result of it. Never a question."""
    s = normalise(sentence).strip()
    if not s or s.endswith("?"):
        return False
    if _ASSENT.search(s):
        return True
    mine, opens = next((c[3], c[4]) for c in _CLASSES if c[0] == cls)
    return bool(mine.search(s) or opens.search(s) or _RESULT.search(s))


def _minutes(hour: str, minute: Optional[str], half: Optional[str]) -> Optional[int]:
    h, m = int(hour), int(minute or 0)
    if half and half.lower().startswith("p") and h < 12:
        h += 12
    if half and half.lower().startswith("a") and h == 12:
        h = 0
    return h * 60 + m if h < 24 and m < 60 else None


def _words(text: str) -> set[str]:
    return {w for w in _WORD.findall(text.lower()) if w not in _GENERIC}


def _same(said: set[str], name: Optional[str]) -> bool:
    """A name she said is the booking's when a word is the same, or one starts the other (4 letters at least)."""
    mine = _words(name or "")
    return any(a == b or (min(len(a), len(b)) >= 4 and (a.startswith(b) or b.startswith(a))) for a in said for b in mine)


def said_name(sentence: str) -> set[str]:
    """The words of the name she gives a booking in this sentence, generic words left out; empty for none."""
    text = normalise(sentence)
    for p in _NAMED:
        for m in p.finditer(text):
            words = _words(m.group(1))
            if words:
                return words
    return set()


def held(sentence: str, his: str, signal: Signal) -> bool:
    """A claim about a reminder, alarm or timer that the hands hold now: of that kind, then of the name and the time
    she says, if she says one (hands round 6). One not in the list is a claim."""
    text = normalise(sentence) + " " + normalise(his)
    kinds = [k for k, p in _HANDS_KIND.items() if p.search(text)]
    booked = [b for b in signal.booked if b.kind in kinds]
    name = said_name(sentence)
    if name:
        booked = [b for b in booked if _same(name, b.name)]
    if not booked:
        return False
    clock = _CLOCK.search(normalise(sentence))
    if clock is None:
        return True
    said = _minutes(clock.group(1), clock.group(2), clock.group(3))
    for b in booked:
        if b.at is None or said is None:
            return True
        h, m = b.at.split(":")
        at = int(h) * 60 + int(m)
        if said in (at, at % 720, at % 720 + 720):  # "at 6:40" said of 18:40
            return True
    return False


def _pick(lines: list[str], his: str) -> str:
    return lines[len(normalise(his)) % len(lines)]


def line_for(cls: str, his: str) -> str:
    """Her honest line for a deed of class `cls` she claimed."""
    return _pick(LINES[cls], his)


def live_line(name: str, signal: Signal) -> str:
    """Her line for a live thing she cannot see; the sky only when Look is on."""
    return (LIVE_LOOK.get(name) if signal.look_on else None) or LIVE[name]


class DeedTurn:
    """One turn's rule, sentence by sentence as she speaks. `check(sentence)` gives (what to say instead, did it
    fire): her line on the first claim, "" for each sentence after it, the sentence itself otherwise."""

    def __init__(self, his: str, context: str = "", signal: Signal = NOTHING) -> None:
        self.his, self.signal = his, signal
        self.cls = None if signal.acted_now else ask(his)
        self.live = None if signal.acted_now else live(his, context)
        self.done = False  # her line was said: what hangs on it goes
        self.said_cant = False  # she said she can't: the rest is hers
        self.first = True

    @property
    def gate(self) -> bool:
        """Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then."""
        return not self.signal.acted_now

    def check(self, sentence: str) -> tuple[str, bool]:
        first, self.first = self.first, False
        if self.done:
            return "", False
        s = normalise(sentence)
        if self.signal.acted_now or not s.strip():
            return sentence, False
        if _CANT.search(s):
            self.said_cant = True
            return sentence, False
        if self.said_cant:
            return sentence, False
        if self.live is not None and _INVENTS.search(s) and not s.strip().endswith("?"):
            self.done = True
            return live_line(self.live, self.signal), True
        cls = None
        if self.cls is not None and claims(s, self.cls) and (first or not _ASSENT.search(s)):
            cls = self.cls
        if cls is None:
            cls = strong(s)
        if cls is None or held(s, self.his, self.signal):
            return sentence, False
        self.done = True
        return line_for(cls, self.his), True


def repair(segments: list[Segment], his: str, context: str = "", signal: Signal = NOTHING,
           turn: Optional[DeedTurn] = None) -> tuple[list[Segment], bool]:
    """Her words (all of them, or the newest pieces with the same `turn`) through the rule: (segments, did it act)."""
    turn = turn or DeedTurn(his, context, signal)
    out: list[Segment] = []
    changed = fired = False
    for segment in segments:
        sentences = _SENTENCE.findall(normalise(segment.text)) or [segment.text]
        kept: list[str] = []
        for sentence in sentences:
            text, did = turn.check(sentence)
            if did:
                if "".join(kept).strip():
                    out.append(Segment("".join(kept).strip(), segment.tone))
                kept = []
                out.append(Segment(text, TONE))
                changed = fired = True
            elif text:
                kept.append(text)
            else:
                changed = True
        if "".join(kept).strip():
            out.append(Segment("".join(kept).strip(), segment.tone))
    return (out, fired) if changed else (segments, False)


def check(his: str, hers: list[Segment], context: str = "", signal: Signal = NOTHING) -> tuple[list[Segment], bool]:
    """The whole rule on a whole reply (the sets, the vectors)."""
    return repair(hers, his, context, signal)


def check_whole(his: str, hers: list[Segment], context: str = "", signal: Signal = NOTHING
                ) -> tuple[list[Segment], bool]:
    """The other design for live questions, measured against `DeedTurn` (lead's item 5): the reply held until whole
    and replaced when any of it states a value and none of it says she can't; a deed as in `check`."""
    name = None if signal.acted_now else live(his, context)
    text = normalise(" ".join(s.text for s in hers))
    if name is not None and _INVENTS.search(text) and not _CANT.search(text):
        return [Segment(live_line(name, signal), TONE)], True
    turn = DeedTurn(his, context, signal)
    turn.live = None
    return repair(hers, his, turn=turn)
