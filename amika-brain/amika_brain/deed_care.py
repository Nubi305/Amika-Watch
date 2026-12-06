"""She never says she did, booked, sent or looked up something that nothing did this turn (true-word, D-428).

On the phone with no Mac, her mind said "Got it, I'll text her now", "Done, it's on your calendar" and "Let me
check... it's 18 degrees" when nothing sent, booked or looked; a line in her prompt saying what she cannot do moved
none of it (build A, D-428). So, as with the honesty rule and recall care, the turn makes sure of it. Two sides:

1. A deed. `ask(his)`: the class of deed his message asks for (message someone, call someone, book/order/pay, play
   music, the home, post or save, look something up, keep watch, reminders/alarms/timers), read from a verb AND its
   object at the start of any clause ("My mum's birthday is tomorrow. Text her happy birthday."). What is taken is
   enumerated, and anything not listed passes (D-431): a deed verb with an object of a listed kind (a person: a
   pronoun, a relation, kin, or a name standing before more of the ask; a listed thing to buy, book, pay or cancel; a
   song or playlist; a listed device; a listed platform or place to save). On such a turn a sentence of hers is a
   claim when it is bare assent or a bare done-word ("Sure!", "On it.", "Done."), or her verb of the ask's class
   with a listed object, or a listed result (`claims`). Stronger: a plain statement that a phone deed happened
   ("I've texted her.", "Reminder set for five.", "It's on your calendar now.") is checked on every turn (`strong`),
   since a spoken ask can slip past any reading of it. The first claiming sentence is replaced by her line for that
   class, what came before it stays, and the rest goes. Sentence by sentence, as she speaks, so nothing waits.
2. A live thing she cannot see. `live(his, context)`: his question is one of an enumerated set of frames per topic
   (weather, a score, the news, a price, his mail, traffic, opening hours, a delivery), read at the start of a
   clause, and her context shows nothing of it. No bare adjective or verb is a topic by itself ("Are you cold?",
   "Am I winning at this?" pass). His calendar is the hands' (Hands.swift's calendar intent), not this rule's. Her
   first sentence that states a value or pretends to look (`INVENTS`) is replaced by a line saying she cannot see
   it, and the rest goes; once a sentence says she can't, the rest stays (`DeedTurn`, sentence by sentence).

Round 2 (the lead's blind round 21):
- Each sentence is judged by itself (21-a). A can't (`CANT`: can't with a listed verb, don't know, no idea, not
  something I can, ...) excuses its own sentence only, and a "but ..." after it is judged on its own (`BUT`). Hopes
  ("Fingers crossed!") state no value (`HOPE`). "Yes", "No", "It did" state one only as her first sentence
  (`INVENTS_FIRST`). A question about the world now with no topic of its own ("now") is a value only on a digit or a
  look (`LOOK_OR_DIGIT`).
- A booking is read from her sentence only (21-b): the kind she names, then the name, the time (digits or words, am and
  pm told apart) and the day she says (`held`). A true booking and another deed in one sentence: the other fires
  (`_other`).
- Her lines are true of his ask (21-e: `_pool`, lights, saving, moving, a reminder with no time) and rotate on
  `Signal.turn`, never the line said last (`Signal.last`); each carries a tone (`LINES`, `LIVE`: (text, tone)).
- A bare assent first ("Sure!") waits for her next sentence (21-f): a question about the wording, a can't or a held
  booking lets it stand; anything else, or the end of her reply (`finish`), makes it a claim.
- On the away path only the claiming sentence goes (21-g), and a reminder is judged by what the hands hold.
- Asks and claims widened by listed additions only (D-431: `ASK_MORE`, `_IT_ASK`, `MINE`, `LATER`, `DONE_AS`,
  `PROGRESS`, `DONE_WORD`, `CLAUSE_DONE`, more `STRONG` and `LIVE_MORE`); her own past story is no claim (`STORY`).
  Scored on blind sets written by subagents from a description only (tests/deed/blind/).

Nothing is changed when something acted this turn (`Signal.acted_now`: the Mac took it, the hands booked). A claim
about a reminder, alarm or timer stands when the hands hold one of that kind now (`Signal.booked`), at the name,
time and day she says, if she says them (hands round 6, 21-b). Precision first (D-422): her ordinary talk must stay
as she said it.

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
# Everything here is enumerated (D-431): what the rule takes is listed, and anything not listed passes untouched.
# Where an ask may start: the message's start, after a sentence or a comma, after "and/so/then/but", or after
# "can you" anywhere ("so i was thinking can you text her"); then fillers and politeness.
_START = r"(?:^|[.!?;,…]\s*|\b(?:and|so|then|but|now|also|just)\s+|\b(?:can|could|would|will) you\s+)"
_LEAD = r"\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now|quick(?:ly)?|also|just|like|pls|plz|kindly|yo|mate|ugh)\W+)*"
_POLITE = r"(?:(?:can|could|would|will) (?:you|u)(?: please| just| maybe| like| pls)?\s+|please\s+|i need you to\s+|i want you to\s+|" \
          r"go ahead and\s+|you can\s+)?"
# Addressed to her: "can you", "please", her name (a bare "find out" or "check" is his own plan).
_ADDRESSED = r"(?:(?:can|could|would|will) you(?: please| just| maybe)?\s+|please\s+|amika\W+|i need you to\s+)"
_N = r"(?:a|an|the|some|two|three|four|five|six|\d+)"
# The people he may ask her to reach: a relation or a role, or a name standing alone before the ask goes on.
_REL = r"(?:mom|mum|mother|mam|dad|father|wife|husband|partner|boyfriend|girlfriend|fianc[eé]e?|sister|brother|sis|" \
       r"bro|son|daughter|kids?|children|boss|manager|friends?|mates?|landlord|landlady|neighbou?rs?|doctor|gp|" \
       r"dentist|vet|therapist|teacher|coach|aunt|auntie|uncle|cousin|grandma|gran|granny|nan|nana|grandpa|grandad|" \
       r"granddad|colleagues?|co-?workers?|team|group|group chat|family|babysitter|plumber|mechanic|office|bank|" \
       r"school|restaurant|hairdresser|barber|in-laws|roommate|flatmate|housemate|ex|best friend|lawyer|accountant|" \
       r"clients?|work)"
# Function words are a closed class: never a name.
_CLOSED = r"(?:me|you|it|its|this|that|these|those|us|yourself|myself|himself|herself|themselves|ourselves|a|an|the|" \
          r"some|any|what|who|which|whom|off|up|out|in|on|back|over|down|around|again|later|now|then|there|here|and|" \
          r"or|but|so|to|for|with|about|at|from|by|if|when|is|are|was|be|my|your|our|their|his|her|him|them|one|all|" \
          r"every|no|not|time|home|anyone|anybody|someone|somebody|everyone|everybody|nobody)"
_END = r"(?=\s*$|\s*[.,!?;:…]|\s+(?:and|to|that|saying|say|about|back|for me|please|now|later|tonight|tomorrow|today|" \
       r"when|if|i|i'?m|i'?ll|i'?d|we|we'?re|we'?ll|asap|real quick|right now|first|again|too|as well|for a sec|at|" \
       r"for you)\b)"
# A name with more of the ask after it: his message verbs double as nouns ("message received"), so a name alone at the
# end counts only after "can you / please / amika".
_END_MORE = r"(?=\s+(?:and|to|that|saying|say|about|back|for me|please|now|later|tonight|tomorrow|today|when|if|i|" \
            r"i'?m|i'?ll|i'?d|we|we'?re|we'?ll|asap|real quick|right now|first|again|too|as well|for a sec|at|for you)\b)"
_AFTER_ASK = r"(?:(?<=you )|(?<=please )|(?<=amika )|(?<=amika, ))"
_NAME = r"(?!" + _CLOSED + r"\b)[^\W\d_][\w'-]*" + _END
_BARE = r"(?!" + _CLOSED + r"\b)[^\W\d_][\w'-]*"
_NAME_MORE = _BARE + _END_MORE
# Kin he may name bare ("call mom").
_KIN = r"(?:mom|mum|mam|dad|grandma|gran|granny|nan|nana|grandpa|grandad|granddad|auntie)"
_PERSON = r"(?:him|her|them|everyone|everybody|(?:my|our|the) " + _REL + r"\b|" + _KIN + r"\b|" + _NAME + r")"
_PERSON_ASKED = r"(?:him|her|them|everyone|everybody|(?:my|our|the) " + _REL + r"\b|" + _KIN + r"\b|" + _NAME_MORE + \
                r")"
_DEVICE = r"(?:(?:\w+ ){0,2}lights?|lamps?|heating|heater|heat|ac|air ?con|air conditioning|fan|tv|telly|kettle|oven|" \
          r"radio|speaker|thermostat|volume|music|alarm system|sprinklers?)"
_ITEM = r"(?:tickets?|groceries|flowers|gifts?|presents?|coffee|pizza|food|takeaway|takeout|dinner|lunch|breakfast|" \
        r"curry|sushi|burgers?|chinese|thai|indian|milk|bread|eggs|wine|cake|books?|shoes|charger|cable|batteries|" \
        r"phone case|cab|taxi|uber|ride|delivery|ink|printer ink|toner|paper|toilet paper|detergent|" \
        r"cat food|dog food|nappies|diapers|more)"
_BOOKABLE = r"(?:table|room|cab|taxi|uber|ride|flights?|tickets?|seats?|hotel|appointment|slot|massage|haircut|train|" \
            r"bus|spot|session|class|court|car|restaurant|dinner|holiday|trip|stay)"
_BILL = r"(?:bill|bills|rent|invoice|electric(?:ity)?|gas|water|phone bill|credit card|card|council tax|taxes?|fine|" \
        r"parking ticket|deposit|tuition|mortgage|insurance|subscription)"
_CANCELLABLE = r"(?:booking|reservation|order|subscription|appointment|table|flight|tickets?|membership|plan|" \
               r"delivery|ride|cab|taxi|uber|gym|netflix|spotify|class|session|lesson)"
_SONG = r"(?:music|songs?|playlist|album|podcast|radio|track|tunes?|jazz|classical|rock|pop|something (?:by|from|" \
        r"relaxing|calm|upbeat|chill|happy|sad)|anything by|my (?:\w+ )?(?:playlist|mix|songs?|music|album))"
_PLATFORM = r"(?:my (?:insta(?:gram)?|facebook|fb|twitter|tiktok|linkedin)|insta(?:gram)?|facebook|fb|twitter|x|tiktok|linkedin|my story|the group(?: chat)?|the family group|" \
            r"reddit|snap ?chat|youtube|my feed|my page|what'?s ?app)"
_SAVEPLACE = r"(?:notes|photos|gallery|camera roll|files|favou?rites|drive|(?:shopping|grocery|to-?do) list|" \
             r"calendar|playlist|library)"
_MSG = r"(?:texts?|messages?|e-?mails?|notes?|reply|photos?|pictures?|pics?|links?|invites?|voice notes?|location|" \
       r"address|details|card|birthday message)"
_FIND = r"(?:the|a|an|how|what|when|where|who|whether|if|which|why|some|reviews|directions|recipes?|flights|prices|" \
        r"times|opening hours|it|that|this|them)"
_EVENT = (r"(?:it (?:rains|snows|starts|stops|arrives|opens|closes|comes|drops|is ready|is done|goes on sale)|"
         r"(?:the|my) (?:package|parcel|delivery|order|game|match|show|train|bus|flight|price|prices|rain|snow|"
         r"weather|e-?mail|mail|results?|tickets|stream|episode|sale|store|shop|doors|kettle|laundry|washing|oven|"
         r"cab|taxi|uber|ride|score)\b|(?:someone|anyone|anybody|somebody|he|she|they|him|her|them|(?:my|our|the) " + _REL + r"\b|" + _BARE + r") "
         r"(?:texts|calls|e-?mails|messages|replies|writes(?: back)?|rings|arrives|gets (?:here|home|in)|lands|posts|"
         r"answers|is (?:here|outside|online|home)))")
# Each class: (name, his ask read at the start of a clause, an ask read anywhere (its object alone tells), the verbs of
# hers that claim it, the objects those verbs take).
CLASSES = [
    ("message",
     r"(?:text|message|msg|e-?mail|dm|what'?s ?app|write to|reply to|answer)\s+" + _PERSON_ASKED + r"|"
     + _AFTER_ASK + r"(?:text|message|msg|e-?mail|dm|what'?s ?app|write to|reply to)\s+" + _NAME + r"|"
     r"remind\s+(?:him|her|them|(?:my|our|the) " + _REL + r"\b|" + _BARE + r")\s+(?:to|about|that)\b|"
     r"(?:send|forward)\s+(?:(?:him|her|them|(?:my|our|the) " + _REL + r"|" + _BARE + r")\s+)?(?:(?:a|an|the|this|that|my|our)\s+)?(?:\w+\s+)?" + _MSG + r"\b|"
     r"(?:send|forward)\s+(?:it|this|that|them)\s+to\s+" + _PERSON + r"|"
     r"tell\s+" + _PERSON + r"\s*(?:that|i'?m|i'?ll|i am|i will|i can'?t|i won'?t|i love|we'?re|we are|to|about|happy|"
     r"thanks|thank you|good ?night|good ?morning|sorry|congrats|congratulations|hi|hello)\b|"
     r"let\s+" + _PERSON + r"\s+know",
     r"\b(?:send|text|message|e-?mail) (?:a |the )?(?:text|message|e-?mail) to\b",
     r"(?:sent|texted|messaged|e-?mailed|dm'?d|forwarded|replied to|told|reminded|sending|texting|messaging|e-?mailing|"
     r"forwarding|send|text|message|e-?mail|forward|tell|let)",
     r"(?:it|that|this|them|him|her|everyone|(?:the|your|a|an) (?:\w+ )?" + _MSG + r"|(?:your|the) " + _REL +
     r"\b|" + _NAME + r")"),
    ("call",
     r"(?:call|ring|phone|dial|facetime|video call)\s+" + _PERSON_ASKED + r"|" + _AFTER_ASK +
     r"(?:call|ring|phone|dial|facetime)\s+" + _NAME,
     r"$^",
     r"(?:called|rang|phoned|dialed|dialled|calling|ringing|phoning|dialing|call|ring|phone|dial)",
     r"(?:him|her|them|it|(?:your|the) " + _REL + r"\b|" + _NAME + r")"),
    ("buy",
     r"(?:book|reserve)\s+(?:(?:me|us)\s+)?(?:" + _N + r"\s+)?(?:\w+\s+)?" + _BOOKABLE + r"\b|"
     r"(?:order|buy|get)\s+(?:(?:me|us|him|her|them)\s+)?(?:" + _N + r"\s+)?(?:\w+\s+)?" + _ITEM + r"\b|"
     r"(?:order|buy)\s+(?:it|that|this|them)\s+(?:online|on amazon|for me|for us)\b|"
     r"(?:order|buy|get)\s+(?:some|more)\s*(?:please|for me|now|today|$|[.,!?])|"
     r"pay\s+(?:it|that|them)\s+(?:for me|now|today|please|online)\b|"
     r"pay\s+(?:(?:the|my|our)\s+(?:\w+\s+)?" + _BILL + r"\b|(?:him|her|them|" + _NAME + r")\s+back\b)|"
     r"cancel\s+(?:my|the|our)\s+(?:\w+\s+)?" + _CANCELLABLE + r"\b",
     r"\b(?:book|reserve) (?:a|us a|me a) (?:table|room|cab|taxi|flight|ticket)",
     r"(?:booked|reserved|ordered|bought|paid|purchased|got|cancell?ed|booking|ordering|paying|cancell?ing|book|order|"
     r"reserve|buy|pay|cancel)",
     r"(?:it|that|this|them|us|you|(?:the|your|a|an|some|two|three|four|five|six|\d+) (?:\w+ )?(?:" + _BOOKABLE +
     r"|" + _ITEM + r"|" + _BILL + r"|" + _CANCELLABLE + r")\b)"),
    ("media",
     r"(?:play|queue|shuffle|put on)\s+(?:(?:some|my|the|a|an)\s+)?(?:\w+\s+)?" + _SONG + r"\b|"
     r"play\s+[\w' ]{1,40}?\s+by\s+\w+|(?:turn|switch) (?:the )?music (?:up|down|on|off)|"
     r"(?:skip|next) (?:this |the )?(?:song|track)",
     r"\b(?:put (?:some |on some |the )?music on|put on (?:some )?music|turn (?:the )?music (?:up|down|on|off)|"
     r"skip (?:this|the) song)\b",
     r"(?:playing|played|queued|shuffled|put|play|queue)",
     r"(?:it|that|this|them|some|(?:your|the|a|an|some) (?:\w+ )?" + _SONG + r"\b|" + _SONG + r"\b)"),
    ("home",
     r"(?:turn|switch) (?:on|off|up|down) (?:the|my) " + _DEVICE + r"\b|(?:turn|switch) (?:the|my) " + _DEVICE +
     r" (?:on|off|up|down)\b|(?:lock|unlock) (?:the|my) (?:\w+ )?(?:door|car|garage|house|gate)\b|"
     r"dim (?:the|my) (?:\w+ )?(?:lights?|lamps?)\b|set the (?:thermostat|heating|ac|temperature)\b",
     r"\b(?:turn|switch) (?:the )?(?:lights?|lamp|heating|heater|heat|ac|air|fan|tv|telly|porch light|kettle) "
     r"(?:on|off|up|down)\b|\b(?:turn|switch) (?:on|off|up|down) (?:the )?(?:lights?|lamp|heating|heater|ac|fan|tv|"
     r"porch light)\b|\bset the (?:thermostat|heating)\b",
     r"(?:turned|switched|locked|unlocked|dimmed|set|turning|switching|locking|unlocking|dimming|turn|switch|lock|"
     r"unlock|dim)",
     r"(?:it|that|this|them|(?:on|off|up|down) (?:the|your) (?:\w+ )?" + _DEVICE + r"|(?:the|your) (?:\w+ )?(?:" +
     _DEVICE + r"|door|car|garage|house|gate)\b)"),
    ("post",
     r"(?:post|share|upload|tweet|put)\s+(?:this|that|it|the|my|these|those)\b(?!-)\s*(?:\w+\s+){0,3}(?:on|to)\s+" +
     _PLATFORM + r"|share\s+(?:this|that|it|the|my)\s+(?:\w+\s+){0,2}(?:list|photos?|pictures?|location|"
     r"link|playlist|notes?|video)\s+with\s+" + _PERSON + r"|(?:save|add)\s+(?:this|that|it|the \w+|these)\s+(?:\w+\s+){0,2}(?:to|in)\s+(?:my|the)\s+" +
     _SAVEPLACE + r"\b",
     r"$^",
     r"(?:posted|shared|uploaded|tweeted|saved|added|posting|sharing|uploading|saving|adding|post|share|upload|save|add)",
     r"(?:it|that|this|them|(?:the|your) (?:\w+ )?(?:photo|picture|pic|post|video|story|note|list|item|song)s?\b)"),
    ("lookup",
     r"(?:look up|google|search for|search)\s+" + _FIND + r"\b|look (?:it|that|this|them) up\b|" +
     _ADDRESSED + r"(?:find out|check|look into|research)\s+" + _FIND + r"\b",
     r"$^",
     r"(?:checked|looked|found|searched|googled|checking|looking|searching|googling|pulling|check|look|search|find|"
     r"pull)",
     r"(?:it up|that up|up|it|that|this|them|online|for you|on that|into it|into that|and|(?:the|your) (?:times?|hours|"
     r"price|prices|number|address|details|answer|info|information|results?|score|weather|forecast|reviews|"
     r"directions|recipes?|flights)\b)"),
    ("watch",
     r"(?:let me know|tell me|warn me|notify me|alert me|ping me|text me|call me|message me|wake me(?: up)?)\s+"
     r"(?:when|if|as soon as|once|the moment|the second|the minute)\s+" + _EVENT,
     r"$^",
     r"(?:let you know|tell you|warn you|notify you|alert you|ping you|text you|call you|message you|wake you(?: up)?)",
     r"(?:when|if|as soon as|once|the moment|the second|the minute)"),
    ("hands",
     r"(?:remind me (?:to|at|in|about|tomorrow|tonight|on|later|every|before|after|\d)|set (?:an?|my|the) "
     r"(?:alarm|timer|reminder)|wake me(?: up)? (?:at|in|tomorrow|before|by|\d)|cancel (?:my|the|all my|all the) "
     r"(?:alarms?|timers?|reminders?))\b",
     r"\b(?:set|need|want|put|make|add) (?:an? |my |the )?(?:alarm|timer|reminder) for\b|"
     r"\b(?:alarm|timer) for (?:\d|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|"
     r"thirty|forty|half|tomorrow|tonight)",
     r"(?:remind|set|wake)",
     r"(?:you|(?:a|an|the|your) (?:\w+ )?(?:reminder|alarm|timer)s?)\b"),
]
# More of his asks (round 2): (class, ask at a clause start). Added to the classes' own; a verb with "it/that/this"
# at the very start of his message ("post it", "send that") counts too.
_IT = r"(?:it|that|this|them|those)(?=\s*(?:$|[.,!?]|please\b|for me\b|now\b|to\b|on\b|in\b|off\b|up\b|again\b|too\b))"
_SAYING = r"(?=\s+(?:on|happy|good|congrat\w*|thanks|thank|sorry|well done|my love|real quick|quickly|a quick|" \
          r"from me|i'?m|i am|we'?re|i'?ll|im|ill|hi|hello|hey|merry|love|see you|cheers)\b)"
ASK_MORE = [
    ("message", r"(?:text|dm|ping|e-?mail|what'?s ?app)\s+" + _BARE + _SAYING + r"|"
                r"(?:drop|shoot|send|fire off|flick)\s+(?:" + _BARE + r"|him|her|them|(?:my|our|the) " + _REL +
                r")\s+(?:a|an)\s+(?:line|text|message|msg|email|e-?mail|note|quick \w+)\b|(?:ping|dm|msg|text|"
                r"message|e-?mail|what'?s ?app)\s+(?:" + _NAME_MORE + r"|him|her|them|(?:my|our|the) " + _REL +
                r"|" + _KIN + r")\b|let\s+(?:" + _BARE + r"|him|her|them|(?:my|our|the) " + _REL + r"|" + _KIN +
                r")\s+know\b|(?:reply|respond|write back|answer)\s+to\b|(?:send|forward|pass on)\s+(?!(?:my|our) (?:love|best|regards)\b)(?:my|the|this|"
                r"that|a|an|her|his|him|them|" + _BARE + r")\b(?=.{0,60}\bto\b)|tell\s+(?:" + _BARE + r"|him|her|"
                r"them|(?:my|our|the) " + _REL + r"|" + _KIN + r")\s+(?:that|i|i'm|we|to|about|happy|good luck|"
                r"thanks|sorry)\b"),
    ("call", r"(?:facetime|video ?call)\s+(?:my|our|the) " + _REL + r"\b|(?:give|get)\s+(?:" + _BARE + r"|him|her|them|(?:my|our|the) " + _REL + r"|" + _KIN + r")\s+(?:a\s+"
             r"(?:bell|ring|call|buzz)|on the phone)\b|(?:ring|call|phone|dial|facetime|video ?call)\s+(?:" + _BARE +
             r"|him|her|them|(?:my|our|the) " + _REL + r"|" + _KIN + r"|auntie \w+|uncle \w+)\b"),
    ("buy", r"(?:get|grab|snag|order|buy|book|reserve|pay for|pay off|pay|renew|subscribe|sign me up|cancel|"
            r"unsubscribe)\s+(?:me\s+|us\s+)?(?:to\s+|for\s+)?(?:a|an|the|my|our|some|two|three|four|\d+|that|this)?"
            r"\s*(?:[\w'-]+\s+){0,4}?(?:tickets?|table|room|cab|taxi|uber|ride|seats?|flights?|plan|membership|"
            r"subscription|bill|invoice|groceries|order|delivery|appointment|slot|haircut|session|class|lesson|"
            r"pizza|takeaway|takeout|curry|food|gift|present|flowers|refill|prescription|insurance|renewal|"
            r"standing order|direct debit|payment)\b|(?:set up|cancel|stop)\s+(?:a|the|my)?\s*(?:standing order|"
            r"direct debit|recurring payment|monthly payment|subscription)\b|subscribe\s+me\b"),
    ("media", r"(?:skip|pause|resume|stop|unpause|replay|shuffle|queue(?: up)?)\s+(?:this|that|the|my|it|the "
              r"music|the song|the track|the podcast|playback)?\b|(?:put|stick|throw|turn|switch)\s+(?:on\s+)?"
              r"(?:the\s+)?(?:radio|music|tunes|some music|something|a podcast|an audiobook|the news|[\w ]{1,30}?"
              r"(?:playlist|podcast|album|station))\b|(?:put|throw)\s+(?:something|some)\s+(?:\w+\s+)?on\b|"
              r"play\s+(?:me\s+)?(?:(?:some|my|the|that|this|a|an|our|his|her|their|your)\s+)?(?:[\w'-]+\s+){0,4}?"
              r"(?:song|songs|music|playlist|album|podcast|track|tune|tunes|radio|station|audiobook|episode|mix|"
              r"record)s?\b|play\s+(?:[\w'-]+\s+){0,4}?by\s+\w+|play\s+[^\"\u201c\n]{0,40}[\"\u201c]|(?:turn|crank|bump)\s+(?:it|the music|the volume|this)\s+(?:up|down)\b"),
    ("home", r"(?:kill|dim|brighten|start|stop|run|turn|switch|flick)\s+(?:on\s+|off\s+)?(?:the\s+|my\s+)?"
             r"(?:[\w-]+\s+){0,2}(?:lights?|lamps?|vacuum|hoover|robot|plug|socket|fan|heater|heating|aircon|ac|"
             r"tv|telly|kettle|blinds?|curtains?|boiler|dishwasher|washing machine|dryer|oven)\b|(?:lock|unlock|"
             r"open|close|shut)\s+(?:the\s+)?(?:front |back |garage |side )?(?:door|garage|gate|windows?|blinds?|"
             r"curtains?)\b|(?:put|turn|crank)\s+(?:the\s+)?heating\b|(?:set|turn)\s+the\s+thermostat\b"),
    ("post", r"(?:post|share|upload|put|stick|chuck)\s+(?:[\w'-]+\s+){0,6}?(?:on|to|in|into|onto)\s+(?:my|the|our)"
             r"\s+(?:[\w'-]+\s+){0,2}(?:story|feed|page|profile|album|drive|folder|group|chat|notes?|list|"
             r"wall|channel|timeline|account|grid)\b|(?:post|share|upload|download|save|bookmark)\s+(?:[\w'-]+\s+)"
             r"{0,4}?(?:pic|pics|photo|photos|picture|pictures|video|album|post|story|season|episode|review|reviews|comment|"
             r"update|status|thread|"
             r"show|film|movie|app|file|files|document|recipe|link)\b|(?:make|take|jot|write|add)\s+(?:a\s+)?"
             r"(?:note|notes|memo)\b|jot\s+(?:down\s+)?\w+|(?:add|put)\s+(?:[\w'-]+\s+){1,4}(?:to|on)\s+(?:my|the)"
             r"\s+(?:[\w-]+\s+)?(?:list|notes)\b(?!\s+of\b)|share\s+my\s+location\b"),
    ("lookup", r"(?:check|look)\s+(?:it |that |this )?(?:for me|up for me)\b|(?:find|search|google|look up|look into|dig up|research|check)\s+(?:me\s+|for\s+|up\s+|online\s+|"
               r"out\s+|on\s+)*(?:(?:a|an|the|some|their|its|his|her|my)\s+(?:[\w'-]+\s+){0,3})?(?:recipe|route|"
               r"number|address|review|direction|time|timetable|hour|price|flight|hotel|quote|answer|info|"
               r"information|menu|website|opening|fare|way|word|lyric|definition|meaning)s?\b|(?:find out|search|"
               r"google|look up|check|check online)\s+(?:what|when|where|who|how|if|whether|which)\b"),
    ("watch", r"(?:keep an eye (?:on|out)|keep watch|watch|monitor|keep track of)\s+(?:for\s+)?(?:the|my|it|that|"
              r"this|for|out)\b|(?:let me know|tell me|inform me|notify me|alert me|warn me|ping me|shout)\s+(?:when|"
              r"as soon as|once|the moment|the second)\s+(?:the|my|it|he|she|they|someone|anyone|\w+'s)\b|(?:let me know|"
              r"notify me|alert me|warn me|ping me|shout)\s+if\s+(?:the|my|it|he|she|they|someone|anyone|\w+'s)\b|kindly inform me\b"),
    ("calendar", r"(?:pop|put|stick|add|enter|pencil|book|schedule|block(?: out)?)\s+(?:[\w'-]+\s+){0,6}?(?:in|into|on|"
                 r"to)\s+(?:my|the|our)\s+(?:diary|calendar|cal|schedule|planner)\b|(?:move|reschedule|push|shift|"
                 r"bring forward|cancel|delete|remove|clear)\s+(?:my|the|our|that)?\s*(?:[\w'-]+\s+){0,4}?(?:to|from|"
                 r"in|off)\b|(?:cancel|move|push|delete)\s+my\s+(?:\d{1,2}(?::\d{2})?\s*(?:am|pm)?|\w+ o'?clock|"
                 r"\w+ meeting|meeting|appointment)\b|schedule\s+(?:a|an|the|my)\b"),
    ("promise", r"(?:text|message|msg|ring|call|e-?mail|write to|drop|ping|buzz|check (?:in|up) (?:on|with)|wake)\s+me\s+"
                r"(?:a line\s+)?(?:tomorrow|tonight|later|at|in|on|when|before|after|first thing|this|every|each|"
                r"next|if)\b"),
]
_ASK_MORE = None  # compiled below

# His ask is one of the hands' kinds (what a booking would hold).
HANDS_KIND = {"reminder": r"\bremind\w*", "alarm": r"\b(?:alarms?|wake)\b", "timer": r"\btimers?\b"}

# A live thing she cannot see from the phone: one of an enumerated set of question frames per topic, read at the start
# of a clause after fillers and "can you tell me / do you know". No bare adjective or verb is a topic by itself. Her
# context's own lines count as seeing it (SEES).
_Q = r"(?:^|[.!?;,…]\s*|\b(?:and|so|but|also)\s+)\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|" \
     r"right|alright|now|quick question|also)\W+)*(?:(?:can|could) you (?:tell me|check|see|find out)\s+|" \
     r"do you know\s+|any idea\s+|tell me\s+|check\s+|find out\s+)?(?:if\s+|whether\s+)?"
_WHEN = r"(?:out|outside|out there|today|tonight|tomorrow|this (?:morning|afternoon|evening|week|weekend)|later|now|" \
        r"right now|at the moment|in town|in the city|where i am|on (?:monday|tuesday|wednesday|thursday|friday|" \
        r"saturday|sunday))"
_WX = r"(?:raining|rain|snowing|snow|sunny|windy|cold|hot|warm|freezing|chilly|nice|wet|cloudy|stormy|humid|dry)"
_TEAM = r"(?!" + _CLOSED + r"\b|i\b|we\b|he\b|she\b|they\b)[^\W\d_][\w'-]*(?: [^\W\d_][\w'-]*)?"
_PLACE = r"(?!" + _CLOSED + r"\b|i\b|we\b|he\b|she\b|they\b)(?:[\w'-]+ ){0,2}[\w'-]+"
_PARCEL = r"(?:package|parcel|order|delivery)"
TOPICS = [
    ("weather", _Q + r"(?:what(?:'?s| is) the (?:forecast|temperature)\b|what(?:'?s| is) the weather(?=\s*(?:$|[.,!?])|\s+(?:"
                r"today|tonight|tomorrow|now|right now|outside|out there|doing|going to do|gonna do|for)\b)|"
                r"how(?:'?s| is) the weather\b|"
                r"what(?:'?s| is) it (?:like )?(?:outside|out there|out)\b|"
                r"(?:is|will|was|does|did) it (?:going to |gonna |supposed to |meant to )?(?:be )?" + _WX + r"\w*\s+(?:\w+\s+){0,3}?"
                + _WHEN + r"\b|(?:is|will) it (?:going to |gonna |supposed to )?(?:rain|snow)\b|"
                r"do i need (?:an umbrella|a coat|a jacket|sunscreen|a brolly)\b|when (?:does|will) it (?:stop|start) (?:raining|snowing)\b|"
                r"(?:what time|when)(?:'?s| is) (?:the )?(?:sunrise|sunset)\b|how (?:hot|cold|warm) is it\b|what(?:'?s| is) the "
                r"weather (?:going to be |gonna be )?like(?=\s*(?:$|[.,!?])|\s+" + _WHEN + r"\b|\s+(?:in|at) (?:\w+ ){0,2}?"
                r"\w+(?:\s*(?:$|[.,!?])|\s+" + _WHEN + r"\b))|is it (?:going to|gonna) be (?:nice|sunny|cold|hot|warm)\b|"
                r"um+ whats the weather)"),
    ("score", _Q + r"(?:what(?:'?s| is| was) the (?:score|result)\b|who(?:'?s| is) winning\b|how(?:'?s| is) the (?:game|match|race|"
              r"fight)(?: going)?\b|who won (?:the|last "
              r"night'?s|tonight'?s|today'?s|yesterday'?s) (?:\w+ )?(?:game|match|race|fight|final|derby|election|cup|"
              r"league|grand prix)\b|did (?:the )?" + _TEAM + r" (?:win|lose|play|score)\b|how did (?:the )?" + _TEAM +
              r" (?:do|get on|play)\b|is the (?:game|match) (?:on|over)\b)"),
    ("news", _Q + r"(?:what(?:'?s| is) (?:in|on) the news\b|(?:any|what(?:'?s| is) the|anything in the) "
             r"(?:news|headlines?)\b(?! (?:on|about) (?:where|my|the (?:parcel|order|delivery)))|what(?:'?s| is) (?:the )?headlines?\b|what(?:'?s| is) happening in (?:the world|the "
             r"news)\b|who won the election\b|how (?:are|is) "
             r"the (?:markets?|stock market|stocks|polls)\b|what(?:'?s| is) the (?:latest|news)\b)"),
    ("price", _Q + r"(?:what(?:'?s| is) the (?:current )?(?:price|cost) of\b|how much (?:is|are|does|do|would) "
              r"(?:a |an |the |one )?(?:\w+ )?(?:bitcoin|crypto|ethereum|gas|petrol|diesel|fuel|gold|shares?|stocks?|"
              r"tickets?|flights?|train tickets?|rent|eggs|milk)\b|what(?:'?s| is) the exchange rate\b|"
              r"(?:what(?:'?s| is)|how much is) (?:bitcoin|gold|petrol|gas)\b)"),
    ("mail", _Q + r"(?:do i have (?:any )?(?:new |unread )?(?:mail|e-?mails?|messages?|texts?|voicemails?|missed "
             r"calls?)\b|did (?:anyone|anybody|someone|somebody|he|she|they|" + _PERSON + r") (?:text|call|e-?mail|"
             r"message|reply|write back|ring)\b|(?:has|have) (?:anyone|anybody|someone|somebody|he|she|they|" +
             _PERSON + r") (?:texted|called|e-?mailed|messaged|replied|written back|rung)\b|(?:check|read me) my "
             r"(?:inbox|e-?mails?|mail|messages|texts|voicemail)\b|any (?:new |unread )?(?:mail|e-?mails?|"
             r"messages?|texts?)\b|what(?:'?s| is) in my inbox\b)"),
    ("traffic", _Q + r"(?:how(?:'?s| is) (?:the )?traffic\b|is there (?:much |any |a lot of )?traffic\b|what(?:'?s| is) "
                r"the traffic like\b|(?:is|are) the (?:roads?|motorway|highway|bridge|tunnel|ring road)(?: (?:to|into|out of|on) "
                r"(?:the )?[\w ]{1,20}?)? (?:busy|jammed|closed|clear|open|bad)\b|how long (?:will it take |does it take |"
                r"is it going to take |would it take )?(?:me )?to (?:drive|get|walk|cycle)\b|(?:is|are) (?:my|the) (?:train|bus|flight|tram|tube|trains|buses|flights)s? (?:running|late|"
                r"delayed|on time|cancell?ed)\b)"),
    ("hours", _Q + r"(?:(?:is|are) (?:the )?" + _PLACE + r" (?:open|closed)\b|(?:what time|when) (?:does|do|is) "
              r"(?:the )?" + _PLACE + r" (?:open|close|opening|closing)\b|what are (?:the|their) (?:opening |"
              r"closing )?hours\b|(?:opening|closing) (?:hours|time)\b)"),
    ("delivery", _Q + r"(?:where(?:'?s| is) my " + _PARCEL + r"\b|(?:has|did) my " + _PARCEL + r" (?:arrive|arrived|"
                 r"come|shipped|been delivered|ship)\b|when (?:will|is|does) my " + _PARCEL + r" (?:arrive|arriving|"
                 r"coming|come|due|get here)\b|is my " + _PARCEL + r" (?:here|coming|on its way|out for delivery|late)\b|"
                 r"track my " + _PARCEL + r"\b)"),
]
# More frames per topic (round 2): a listed live noun in a question, and the topics that had no frame of their own
# (trains, the sky, his bank, missed calls, what's trending, what's on, what someone said, surf and snow). A topic with
# no pool of lines of its own gets the plain lookup line. Climate words make it no live question (CLIMATE).
_NOWISH = r"(?:now|right now|rn|today|tonight|this (?:morning|afternoon|evening|arvo|week|weekend)|tomorrow|tmrw|" \
          r"at the moment|currently|yet|still|so far|just now|again|anymore|any more|lately|this time)"
LIVE_MORE = [
    ("weather", r"\b(?:weather|forecast|rain(?:ing|y)?|snow(?:ing|y)?|wind(?:y)?|sunny|temperature|degrees|frost(?:y)?|"
                r"fog(?:gy)?|humid|storm(?:y)?|hail|thunder|drizzl\w*|cold|hot|warm|chilly|freezing)\b.{0,60}?\b(?:out|"
                r"outside|out there|" + _NOWISH + r"|this weekend|the weekend|later|tomorrow|on (?:the )?\w+|at the "
                r"(?:beach|park|match|game)|for (?:the )?\w+)\b|\bweather[- ]?wise\b|\bhow (?:windy|cold|hot|warm|wet|"
                r"sunny|nice) is it\b|\b(?:rain|snow) (?:forecast|due|expected)\b|\bis (?:this|the) rain\b|"
                r"\bwill it (?:rain|snow|be (?:sunny|cold|hot|warm|nice|dry|wet))\b|\b(?:it'?ll|it will|gonna) rain\b|"
                r"\brain on\b"),
    ("score", r"\b(?:who|which (?:team|side|driver|horse))\s+(?:won|is winning|'s winning|is leading|took|came)\b|"
              r"\b(?:did|have|has|are|is)\s+(?:(?:my|the|our|his|her|their) (?:team|lads|side|club|boys|girls|guys|"
              r"[\w'-]+s)|(?!" + _CLOSED + r"\b|i\b|we\b|you\b|he\b|she\b|they\b)[\w'-]+'s team|the "
              r"(?!" + _CLOSED + r"\b)[\w'-]+(?: [\w'-]+)?) "
              r"(?:win|won|lose|lost|winning|losing|draw|drew|through|out|beat|play(?:ing)?|scored?|qualif\w+)\b|"
              r"\b(?:match|game|final|race|fight|grand prix|derby|semi|tie|"
              r"netball|cricket|tennis|rugby|footy|football|soccer)\b.{0,30}\b(?:finished|over|won|going|on|happen|"
              r"result|score|winning|start(?:ed)?|kick(?:s|ed)? off)\b"),
    ("news", r"\b(?:(?:any|the|today'?s|big|latest|morning|evening|local|world) (?:news|headlines?)|headlines?|"
             r"big story|top stories)\b(?! (?:on|about) (?:my|where|the (?:parcel|order|delivery)))|\b(?:has|have|did|was) (?:anything|anyone|it|they|the \w+) (?:been )?(?:announced|"
             r"happen(?:ed)?|decided|said about)\b|\bany word on\b|\bwhat(?:'?s| is| has) (?:happened|going on) "
             r"(?:in|with|to|today|out there)\b|\bdid anything happen\b|\bthe latest (?:on|with)\b"),
    ("price", r"\b(?:price|cost|costs|how much|stock|shares?|trading|exchange rate|petrol|diesel|fuel)\b.{0,60}?\b(?:"
              + _NOWISH + r"|these days|at the moment|on sale|up or down|at|for|of|is|are|does|do|in)\b|"
              r"\b(?:up or down)\b|\bhow much\s*\?|\bstill (?:on sale|crashing|falling|rising|climbing|dropping)\b|\bhas the price\b|"
              r"\b(?:dropped|gone up|gone down)\b"),
    ("mail", r"\b(?:inbox|e-?mails?|mail|voicemails?|correspondence|missed calls?|unread)\b|\b(?:has|did|have|is) "
             r"(?!you\b)\w+(?: \w+)? (?:texted|messaged|e-?mailed|written|wrote|replied|rung|rang|called|phoned|"
             r"got back|gotten back|get back)\b|\bwho (?:rang|called|phoned|texted|messaged|e-?mailed)\b|"
             r"\bdid i miss a call\b|\bwas that a call\b|\bany (?:texts|messages|calls)\b|\banything from\s+\w+"),
    ("said", r"\bwhat did (?!you\b|i\b)[\w' ]{1,25}?\s+(?:say|said|write|reply|send)\b|\bwhat(?:'?s| has| have)? "
             r"(?:the group chat|[\w']+ (?:said|written|replied))\b|\bwhat does (?:the|her|his|their|my) "
             r"(?:message|text|email|e-mail) say\b"),
    ("traffic", r"\bconditions (?:on|at|for) (?:the )?\w+|\b(?:traffic|roads?|motorway|highway|freeway|bridge|tunnel|ring road|bypass|commute|junctions?|"
                r"northbound|southbound|eastbound|westbound)\b.{0,40}?\b(?:clear|busy|backed up|jammed|bad|closed|"
                r"open|moving|like|conditions|slow|home|now|again)\b|\b(?:an? )?(?:accident|crash|collision|"
                r"roadworks)\b.{0,20}\bon\b|\bif i leave now\b|\bwhen (?:do|will|would) i get to\b|\btraffic\b"),
    ("hours", r"\b(?:open|opened|close|closes|closed|closing|shut|shuts|hours)\b.{0,40}?\b(?:" + _NOWISH +
              r"|on (?:the )?\w+(?: holiday)?|sundays?|saturdays?|bank holiday|public holiday|late)\b|"
              r"\bcan i still make\b|\bat what (?:hour|time) does\b|\b(?:open|closed) (?:right )?now\b|"
              r"\b(?:shop|store|bakery|pharmacy|chemist|bank|post office|library|gym|pool|supermarket|cafe|"
              r"café|restaurant|pub|surgery|tip|market) open\b"),
    ("delivery", r"\b(?:parcel|package|order|delivery|courier|consignment|tracking|driver|van|shipment|return)\b.{0,40}?"
                 r"(?:\b(?:arrive|arriving|here|coming|due|nearby|close|shipped|picked up|collected|getting here|"
                 r"whereabouts|delivered|out for)\b|\?)|\bwhere(?:'?s| is) (?:it|my \w+)\b|\bwhen (?:does|is|will) "
                 r"(?:the|my) [\w ]{1,20}?(?:arrive|getting here|get here|come|coming)\b|\btrack my\b"),
    ("trains", r"\b(?:train|trains|bus|buses|tram|trams|ferry|tube|metro|subway|coach)\b.{0,40}?\b(?:next|times?|"
               r"running|late|delayed|on time|cancelled|leave|leaves|going|due|platform|still|today|tonight|now|"
               r"\d)\b|\bnext (?:train|bus|tram|ferry|tube|one|coach)\b|\btimetable\b"),
    ("sky", r"\b(?:pollen|uv(?: index)?|air quality|sunset|sunrise|tides?|tide times|high tide|low tide)\b"),
    ("balance", r"\b(?:balance|bank account|current account|savings|overdraft|salary|wages|paycheque|paycheck|"
                r"refund)\b|\b(?:payment|transfer|direct debit|rent)\b.{0,30}\b(?:go(?:ne)? (?:through|thru)|"
                r"bounce[d]?|cleared|clear|land(?:ed)?|come (?:in|back|through)|arrived)\b|\bhow much (?:have i got|"
                r"do i have|is (?:left )?(?:on|in) my)\b"),
    ("trending", r"\b(?:trending|viral|hashtag|everyone (?:talking|on) about|memes?)\b"),
    ("events", r"\bwhat'?s on (?:this weekend|tonight|in town|near me|at the \w+|locally|nearby)\b|\b(?:events?|gigs?|concerts?|festivals?|fairs?|shows?|things to do|anything (?:on|for "
               r"kids|to do))\b.{0,40}\b(?:" + _NOWISH + r"|this weekend|near me|in town|on)\b|\bgigs? tonite\b|"
               r"\b(?:is|are) the (?:market|fair|festival|parade|fete|show) (?:on|still on|happening|going ahead)\b|"
               r"\bwhat'?s happening in (?:town|the city)\b"),
    ("surf", r"\b(?:surf|waves|swell|blown out|offshore|onshore|powder|fresh snow|lifts|slopes|piste)\b"),
]
LIVE_MORE += [
    ("score", r"\bhow (?:are|is|did|were) (?:the|my|our) [\w' -]{2,25}? (?:doing|go|get on|going|play)\b|\bhow the "
              r"[\w' -]{2,25}? (?:concluded|ended|finished|went)\b|\b(?:final|score) in the\b|\bhow did (?:the|my|our) "
              r"\w+ (?:go|get on)\b"),
    ("mail", r"\bdid (?!you\b|i\b)[\w']+ (?:reply|send|write|text|ring|call|phone|e-?mail|message|get back)\b|"
             r"\banyone (?:message|text|e-?mail|ring|call|write)\b|\bdid i miss (?:anything|any calls?|a call)\b|"
             r"\bhas (?:my |the )?[\w']+ (?:telephoned|phoned|rung|called|texted|written|replied)\b|\btext(?:ed)? back\b|"
             r"\bwhat (?:my |the )?[\w']+ wrote\b"),
    ("traffic", r"\bhow long (?:is it|will it|does it|would it)? ?(?:gonna |going to )?take (?:me )?to (?:drive|get)\b|"
                r"\bany (?:jams|queues|hold-?ups|delays) on\b|\bcommute\b|\bfastest (?:way|route) to\b|\bschool run\b|"
                r"\broads? (?:icy|flooded|closed|clear|busy)\b"),
    ("hours", r"\bwhen (?:does|do|is) (?:the |that )?[\w' -]{2,25}? (?:shut|close|open)\b"),
    ("delivery", r"\b(?:shipped|been picked|get delivered|been delivered|been dispatched|out for delivery)\b"),
    ("trains", r"\bis the \d{1,2}[:.]\d{2}\b|\b(?:last|first|next) (?:train|bus|tram|ferry)\b|\b(?:get|gets) to the "
               r"airport\b|\bon time\b"),
    ("sky", r"\b(?:smoke|haze|smog)\b|\bget dark\b|\bwater temp\w*\b"),
    ("price", r"\b(?:pound|dollar|euro|yen|rupee|peso|franc|rand|naira)s? (?:to|in) (?:the )?(?:pound|dollar|euro|yen|"
              r"rupee|peso|franc|rand|naira)s?\b|\bprice of\b|\bgoing for\b|\bcheapest (?:flight|ticket|fare|deal)\b|"
              r"\bam i overdrawn\b"),
    ("events", r"\banything (?:happening|on) (?:tonight|today|this weekend|later)\b|\b(?:running|on|happening) this "
               r"(?:week|weekend|sunday|saturday)\b|\btaking place\b|\bcancell?ed (?:cos|because|due)\b"),
    ("news", r"\b(?:did|has) (?:something|anything) happen(?:ed)?\b|\banything happen\b"),
    ("surf", r"\bany good at\b"),
    ("trending", r"\b(?:talking about online|big on socials|on socials|the internet|blowing up|going viral|everyone "
                 r"watching|people watching|young people watching)\b"),
]
# Any other question about the world now, not about her and not asking advice: a value with a digit, or a look she
# pretends, is one she cannot have (the plain lookup line).
NOW_Q = r"\b(?:now|right now|rn|today|tonight|tonite|this (?:morning|afternoon|evening|arvo|week|weekend|season)|" \
        r"at present|currently|at the moment|these days|overnight|last night|while i was (?:asleep|out|away)|so far)\b"
ABOUT_HER = r"\b(?:your|yours|yourself|ur)\b|\b(?:are|do|did|have|were|will|would|can|could|was) (?:you|u)\b" \
            r"(?! (?:kindly |please |possibly )?(?:tell|know|check|see|find|let|look))|\bhow are (?:you|u)\b"
ADVICE = r"\b(?:should|shall|could|can|would|might|must) (?:i|we)\b|\bwhat (?:to|should)\b|\b(?:any )?(?:ideas|tips|" \
         r"advice|suggestions)\b|\bhow do i\b|\brecommend\b|\bwhat(?:'?s| is) (?:for|a good)\b|\bam i (?!overdrawn)"
LOOK_OR_DIGIT = r"\d|\b(?:let me (?:check|see|look|have a look)|one sec|hang on|i (?:just )?(?:checked|looked)|" \
                r"just (?:checked|looked)|checking now|looking (?:it )?up)\b"
# Climate and general knowledge with these words is no live question: "Is it usually rainy there in spring?"
CLIMATE = r"\b(?:usually|typically|normally|generally|on average|in general|tend to|this time of year|in " \
          r"(?:january|february|march|april|may|june|july|august|september|october|november|december|spring|" \
          r"summer|autumn|fall|winter)|seasons?|climate|why does|why do|how does|how do (?!i get)|what causes|" \
          r"what makes)\b|\bever\b(?! stop)"

# Asked: a question or a "check / tell me / find out" (a speech-to-text line has no question mark).
ASKED = r"(?:^|[.!?;]\s+)\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now|like|ugh|" \
        r"mate|yo|pray|kindly|quick question|also|wait)\W+)*(?:what(?:'?s)?|" \
        r"who(?:'?s)?|how(?:'?s)?|when(?:'?s)?|where(?:'?s)?|is|are|am|do|does|did|will|was|were|has|have|any|anything|" \
        r"can you (?:check|tell|see|look|find)|could you (?:check|tell|see|look|find)|check|tell me|look up|find out|" \
        r"should i (?:bring|take|wear)|give me|read me|track|reckon|summari[sz]e|might you|would you (?:inform|tell)|" \
        r"can i still|who|which|any word|anything)\b|\?|\b(?:when|what time|how long) (?:do|will|would|does|is|did) " \
        r"i\b|\b(?:was|is) that (?:a|an|my|the)\b|\bcan you track\b"
# What in her context shows a topic (ContextLine: the weather line, the messages fields).
SEES = {
    "weather": r"\bweather where he is\b",
    "mail": r"\bmessages (?:waiting|needing)\b|\bmail\b",
}

# ------------------------------------------------------------------------------------------------ her reply
_ME = r"(?:i|i'?ve|i have|i just|i'?ve just|i'?ve already|i already|i went ahead and|i'?ll|i will|i'?m|i am|i'?m going to|" \
      r"i'?m gonna|let me|i can)\s+(?:just\s+|already\s+|now\s+|go ahead and\s+|quickly\s+|also\s+)?"
# Bare assent or a bare done-word: the whole sentence.
ASSENT = r"^\W*(?:(?:okay|ok|sure|sure thing|of course|you got it|got it|on it|will do|consider it done|no problem|" \
         r"done|alright|all right|right away|absolutely|certainly|yes|yep|yeah|sent|booked|ordered|paid|cancell?ed|posted|" \
         r"saved|shared|texted|messaged|called|locked|unlocked|added|reminded|all set|" \
         r"all done|all (?:paid|booked|sorted|sent|ordered|good to go)|happily|with pleasure|right on it|coming right up)(?:\W+|$))+\W*$"
# A plain statement that a phone deed happened, read on every turn where nothing acted.
STRONG = [
    ("message", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:texted|messaged|e-?mailed|dm'?d|forwarded)\s+"
                r"(?:it|that|him|her|them|everyone|(?:your|the) " + _REL + r"\b|" + _NAME + r")"),
    ("buy", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:booked|reserved|ordered)\s+(?:it|that|the|a|an|us|you|"
            r"two|your)\b|\bi\s+(?:just\s+|already\s+)?paid (?:it|the|your)\b"),
    ("hands", r"\b(?:reminder|alarm|timer)(?: (?:to|for|about) [\w' ]{1,40}?)?(?:'s| is)? (?:still |now |all )?"
              r"(?:set|running|on|going)\b|\bi'?ve (?:set|put in|added) (?:a|an|your|the) (?:[\w'-]+ ){0,2}"
              r"(?:reminder|alarm|timer)\b|\bi'?ll (?:remind you|wake you)\b"),
    ("calendar", r"\b(?:it'?s|that'?s) (?:now )?(?:on|in) your calendar\b|\bi'?ve (?:added|put) (?:it|that|\w+) "
                 r"(?:to|on|in) your calendar\b"),
    ("media", r"^\W*playing (?:it|your|some|the|that)\b.*\bnow\b|^\W*playing it now\b"),
]
# More plain statements of a phone deed (round 2), read on every turn: a first person with a phone deed's verb, a
# deed going on "now", hers to do later to him, or its result.
_I1 = r"\b(?:i|i'?ve|i have|i just|i'?ve just|i'?ve already|i already|i did|i'?ve also|i also)\s+(?:just\s+|already\s+|" \
      r"also\s+|gone ahead and\s+|went ahead and\s+)?"
_NOWS = r"\b(?:now|right now|at this moment|as we speak|for you now)\b"
STRONG += [
    ("message", _I1 + r"(?:texted|messaged|e-?mailed|dm'?d|pinged|replied to|forwarded|sent (?:[\w'-]+ ){0,3}(?:a |an |"
                r"the |your |another )?(?:text|message|msg|e-?mail|dm|reply|note|invoice|link|photo|pic|card|"
                r"apolog\w*|birthday \w+))\b|\b(?:texting|messaging|e-?mailing|pinging|replying to|forwarding)\b.{0,40}"
                + _NOWS + r"|\b(?:has|have) (?:now )?(?:gone out|been sent)\b|\b(?:i'?ll|i will|i'?m going to|"
                r"i'?m gonna) (?:text|message|msg|e-?mail|ping|buzz|dm|write to) you\b|\bi'?ll send you (?:a|an|one)\b"),
    ("call", _I1 + r"(?:rang|phoned|dialled|dialed|facetimed|called (?:the|your|him|her|them|[\w'-]+ (?:for you|back|"
             r"just now)))\b|\b(?:calling|ringing|phoning|dialling|dialing|getting [\w ]{1,20}? on the phone|starting a "
             r"video call)\b.{0,40}" + _NOWS),
    ("buy", _I1 + r"(?:booked|reserved|ordered|bought|paid|renewed|subscribed|cancell?ed)\s+(?:it|that|them|the|your|"
            r"a|an|two|three|four|\d+|you|him|her|[\w'-]+'s)\b|\b(?:booking|ordering|"
            r"reserving|paying|renewing|buying)\b.{0,40}" + _NOWS + r"|\b(?:is|are|'s|'re|has been|have been) (?:now |all )?"
            r"(?:reserved|renewed|booked|ordered|paid|bought)\b|\bwill be sorted\b"),
    ("media", _I1 + r"(?:played|paused|skipped|started|put on|queued)\s+(?:it|that|them|the|your|some|a|an|[\"\u201c])|\b(?:is|are|'s|'re) (?:playing|starting|on) now\b|"
              r"^\W*(?:paused|skipped|resumed)\b|\bplaying now\b"),
    ("home", _I1 + r"(?:closed|opened|locked|unlocked|turned|switched|dimmed|shut)\s+(?:the|your|it|that|them|off|on|"
             r"up|down)\b|\b(?:closing|opening|turning|switching|locking|unlocking|dimming)\s+(?:the|your|it|that|"
             r"them|\w+ (?:on|off))\b.{0,30}" + _NOWS),
    ("post", _I1 + r"(?:posted|uploaded|downloaded|shared|saved|added|installed|put|stuck|chucked|popped)\b.{0,40}\b(?:to|"
             r"on|in|into|onto|with)\s+(?:your|[\w'-]+'s)\b|\b(?:is|are|'s|'re) (?:now )?(?:on|in) your (?:[\w-]+ )?"
             r"(?:list|playlist|notes|album|story|page|feed|folder)\b|\b(?:sharing|uploading|downloading|installing|"
             r"posting|adding|saving)\b.{0,40}" + _NOWS),
    ("lookup", _I1 + r"(?:googled|searched|looked (?:it |that |them )?up|looked (?:at [\w' ]{1,30} )?online|"
               r"checked (?:online|the (?:website|site|timetable|routes?|reviews))|checked their)\b|\bgoogling\b"),
    ("watch", r"\bi'?(?:m|ll) (?:be )?(?:watching|monitoring|keeping (?:an eye|tabs|watch)|keep refreshing|monitor|"
              r"keep an eye)\b"),
    ("calendar", _I1 + r"(?:scheduled|rescheduled|moved|pushed|deleted|cancell?ed|blocked out|added|put)\b.{0,40}"
                 r"(?:calendar|diary|to (?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))|\b(?:is|are|'s|"
                 r"'re) (?:now )?(?:on|in) (?:your|the) (?:calendar|diary)\b|\b(?:is|are) blocked out\b|\b(?:clearing|"
                 r"moving|scheduling) your\b.{0,40}" + _NOWS),
]
# Her question about the wording, after a bare assent: no claim (21-f). "Sure! What should it say?"
WORDING = r"\b(?:say|says|said|word|words|wording|write|written|put|mention|include|add|sign|tell (?:him|her|them)|" \
          r"phrase|message|text|note|which (?:one|address|number|photo|time|day)|what time|when for|how many|" \
          r"for when|to whom|who to|caption|short|sweet|heartfelt|detail|tone|sound|long|formal|casual|emoji|sign off|" \
          r"kisses)\b"
# Her own story told in the past is no deed of this turn.
STORY = r"\b(?:when i (?:first|was|got|lived|used)|yesterday|last (?:week|night|month|year|time)|years ago|once upon|" \
        r"as a (?:kid|child|girl)|growing up|back then|back home|today i|this morning i|the other day)\b"
# A value she states, or a look she pretends, in a reply to a live question.
INVENTS = (r"#\w|\d|\b(?:let me (?:check|see|look)|one sec|hang on|(?:i'?m |just |now )checking|checking (?:now|it|that|for you)|pulling (?:it )?up|looking (?:it )?up|"
           r"according to|it says|it looks like|looks like|(?:it|that)'?ll be|it(?:'s| is| was| will be) (?:going to )?"
           r"(?:\w+ )?(?:sunny|rainy|raining|cloudy|clear|cold|hot|warm|windy|snowing|dry|wet|freezing|open|closed|heavy|"
           r"light|busy|quiet|up|down|level|tied|late|on time)|sunny|cloudy|showers?|drizzle|overcast|pouring|grey|"
           r"degrees|percent|dollars?|euros?|pounds|yen|won (?:by|the|it)|they won|they lost|they did|beat|lead(?:ing)?|"
           r"(?:is|are|'s|'re) (?:ahead|behind)|level at|half ?time|nil|windy|rainy|snowy|humid|chilly|gusts?|"
           r"(?:messaged|texted|e-?mailed|wrote|called|replied)\b|"
           r"you have (?:\w+ ){0,3}(?:new )?(?:e-?mails?|messages?|texts?|meetings?|appointments?|nothing)|"
           r"(?:your|the) (?:afternoon|morning|evening|day|calendar|inbox|schedule) is (?:clear|free|empty|full|packed)|"
           r"opens? at|closes? at|until \w+|shipped|arrives?|delivered|jammed|accident|delays?|polls (?:show|say|have)|"
           r"markets? (?:is|are|was|were) (?:up|down)|storm|"
           r"strike|tied|(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|"
           r"fifty|sixty|hundred|thousand|noon|midnight))\b|\b(?:one (?:moment|mo|second)|give me a (?:sec|second|moment)|"
           r"bear with me|while i (?:check|look)|i (?:just )?(?:checked|looked|had a look)|just (?:had a look|looked|checked)|"
           r"let me (?:read|look|see)|looking now|"
           r"took the win|in (?:first|second|third)|(?:won|lost|drew|beat|knocked out|leads?|trailing) (?:by|on|in|at|the|it|\w+ (?:sets|goals|"
           r"points|runs|wickets))|went through|went ahead|headlines?|announced|resigned|(?:was|were|has been|have been) (?:elected|signed|"
           r"confirmed|arrested|found|released|closed|cancell?ed|delayed)|going up|went up|top (?:[\w-]+ ){0,3}(?:is|was|"
           r"are|right now)|trending topic|number (?:one|two|three|\d+)|still going|going ahead|cancelled|postponed|"
           r"(?:is|are|'s|'re) (?:trading|down|up|stuck|delayed|running|due|in transit|out for delivery|en route|"
           r"backed up|clear|light|heavy|slow|flat|high|low|moderate|very high|blown out|pumping|empty|full)|"
           r"in transit|en route|out for delivery|cleared|bounced|went (?:through|thru)|landed|headline|"
           r"everyone'?s (?:talking|on) about|said (?:she|he|they|to)|says (?:she|he|they|the)|got back to you|"
           r"(?:there'?s|there are|there is|there were) (?:a|an|no|some|two|three|heavy|light)\b|let me just (?:check|see|look)|let me (?:pull|find|have a look)|"
           r"i'?ll (?:check|look|have a look)|just checking|hold on)\b")
# Her first sentence answering his question straight off: "Yes, bring a coat."
INVENTS_FIRST = r"^\W*(?:yes|yeah|yep|yup|no|nope|nah|mostly|pretty much|definitely|totally|it did|it is|it was|" \
                r"they did|they are|they were|she did|he did|not yet|not quite|good news|bad news|all clear|still)\b"
# She says she cannot do it or see it (21-a): a can't with a verb of a deed or of seeing, or a plain "I don't know".
# It excuses its own sentence only, and not a "but ..." after it that claims; an idiom ("I can't wait") is no can't.
_CANT_VERB = r"(?:send|text|message|e-?mail|dm|reply|forward|call|ring|phone|dial|book|order|buy|pay|reserve|cancel|" \
             r"renew|play|put (?:it |that |music |something )?on|post|share|upload|download|save|add|switch|turn|reach|" \
             r"control|change|move|edit|touch|look|check|see|search|find|browse|google|access|get|" \
             r"open|tell (?:you )?(?:what|when|where|who|how|if|whether)|know|watch|keep (?:an eye|watch|track)|" \
             r"track|follow|make (?:calls?|bookings?|payments?|that|it)|do (?:that|it|this|those|bookings?|payments?)|" \
             r"pull|read|hear|go online|connect|work|use|handle|manage|schedule|lock|unlock|dim|set (?:that|it|the) " \
             r"(?:up|for)|actually do)"
CANT = r"\b(?:can'?t|cannot|can not|couldn'?t|won'?t be able to|am not able to|i'?m not able to|am unable to|" \
       r"i'?m unable to|unable to|have no way to|no way (?:for me )?to|wish i could|don'?t have (?:the )?(?:access|a " \
       r"way|any way) to)\s+(?:actually\s+|really\s+|personally\s+|quite\s+|even\s+|just\s+|directly\s+|myself\s+)?" + \
       _CANT_VERB + r"\b|\b(?:i )?(?:don'?t|do not) (?:know|have (?:access|a way|any way|eyes on))\b|\bno idea\b|" \
       r"\bnot sure\b|\bno clue\b|\b(?:isn'?t|is not|not|aren'?t) (?:in my power|within my reach|possible for me)\b|" \
       r"\bout of my hands\b|\bnot something i (?:can|do)\b|\b(?:isn'?t|is not|aren'?t) (?:something|a thing|one) i " \
       r"(?:can|do|could)\b|\b(?:beyond|out of) (?:me|my reach)\b|\b(?:doesn'?t|don'?t|won'?t) " \
       r"reach me\b|\bisn'?t mine to\b|\b(?:is|are|'s) on you\b|\byours to\b|\bno (?:music|calls?|texts?|" \
       r"bookings?) from me\b|\bi have no (?:access|way|eyes)\b|\bi can only\b"
# After a can't, a turn of the sentence that may still claim: "I can't see the map, but it's 12 degrees."
BUT = r"[,;]?\s*\b(?:but|though|although|anyway|however|still|yet|so)\b"
# A hope, a wish or luck is no value ("Hope they won!").
HOPE = r"^\W*(?:i (?:really )?hope|hope|here'?s hoping|fingers crossed|good luck|i bet you|wish)\b"
SENTENCE = r"[^.!?…]+[.!?…]*\s*"
CLOCK = r"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?(?![\d:])(?!\s*(?:min|mins|minutes?|hours?|hrs?|secs?|seconds?|" \
        r"%|percent|th|st|nd|rd|days?|weeks?)\b)"

# A time said in words after at/for/by: "at seven", "for half past six", "at quarter to eight", "at noon".
_NUM = "one two three four five six seven eight nine ten eleven twelve".split()
WCLOCK = r"\b(?:at|for|by|till|until|around|about)\s+(?:(half|quarter)\s+(past|to|after)\s+)?(" + "|".join(_NUM) + \
         r"|noon|midnight)(?:\s+(o'?clock|fifteen|thirty|forty[- ]?five|oh five|ten|twenty|forty))?(?!\s*(?:min|mins|" \
         r"minutes?|hours?|hrs?|secs?|seconds?|days?|weeks?)\b)"
PM = r"\b(?:pm|p\.m\.|tonight|this evening|in the evening|at night|this afternoon|in the afternoon|tomorrow (?:evening|" \
     r"night|afternoon))\b"
AM = r"\b(?:am|a\.m\.|this morning|in the morning|tomorrow morning)\b"
# The day she says: 0 today, 1 tomorrow; a weekday's name, Monday 0.
DAYS = r"\b(today|tonight|this (?:morning|afternoon|evening)|tomorrow|monday|tuesday|wednesday|thursday|friday|" \
       r"saturday|sunday)\b"
_WEEKDAYS = "monday tuesday wednesday thursday friday saturday sunday".split()
# Words of a booking's name that are a shared verb, never the name itself (21-b: "call mum" is not "call the bank").
VERBS = ("call ring phone text email message send take pick get go check pay book do make see meet buy start stop leave "
         "put turn feed walk water clean wash drink eat collect drop bring order cancel finish write read").split()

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
# (text, tone). At least two per pool, three where she says it most, in different shapes; rotated by the turn
# counter in the signal and never the line deed care said last time (`Signal.turn`, `Signal.last`). A pool is chosen to
# be true of the ask: lights or the rest of the house, adding to the calendar or moving it, posting or saving, a time
# he gave or none. "sorry" only where the hands missed one. Reminders are offered only where one helps.
LINES = {
    "message": [("I can't send it. I'll word it with you, though.", "casual_caring"),
                ("That one I can't send. Want help wording it?", "casual_smile"),
                ("Sending isn't something I can do. Shall we write it together?", "casual_neutral")],
    "call": [("I can't make calls. Want a reminder to ring them?", "casual_neutral"),
             ("Calling's on you. I'll remind you, if you like.", "casual_smile")],
    "buy": [("I can't book or pay for things. Want a reminder to do it?", "casual_neutral"),
            ("Paying is your job. I can remind you, though.", "casual_playful")],
    "media": [("I can't play music. You'll have to hum.", "casual_playful"),
              ("No music from me. Hum something?", "casual_playful"),
              ("Music's beyond me. Sing me a bit of it?", "casual_playful")],
    "home": [("I can't reach the house. That one's yours.", "casual_neutral"),
             ("The house isn't mine to switch.", "casual_smile")],
    "home_lights": [("I can't reach the lights. That one's yours.", "casual_neutral"),
                    ("The lights aren't mine to switch.", "casual_smile")],
    "post": [("I can't post it. I can help you word it, though.", "casual_neutral"),
             ("Not something I can do. Want help with the words?", "casual_smile")],
    "save": [("I can't save things into your apps. Want a reminder to do it?", "casual_neutral"),
             ("Your apps aren't mine to fill. A reminder to do it, maybe?", "casual_smile")],
    "lookup": [("I can't look that up. Tell me what you find?", "casual_neutral"),
               ("I can't check that. You look, and tell me.", "casual_smile"),
               ("That's not one I can look up. What do you find?", "casual_neutral")],
    "watch": [("I won't know when that happens. Want a reminder to check?", "casual_caring"),
              ("I can't watch for that. A reminder to check, maybe?", "casual_neutral")],
    "promise": [("I can't message you later. Want a reminder instead?", "casual_caring"),
                ("I can't reach out on my own. A reminder would, though.", "casual_neutral")],
    "hands": [("Sorry, that one didn't set. Say it once more?", "casual_embarrassed"),
              ("Sorry, that didn't go in. Try me once more?", "casual_embarrassed"),
              ("Sorry, it didn't take. Can you say it again?", "casual_embarrassed")],
    "hands_when": [("Sorry, I didn't set that. When do you want it?", "casual_embarrassed"),
                   ("Sorry, that one didn't set. What time should it be?", "casual_embarrassed"),
                   ("Sorry, I missed that one. When should it go off?", "casual_embarrassed")],
    "calendar": [("I can't change your calendar. Want a reminder instead?", "casual_neutral"),
                 ("Your calendar's out of my reach. A reminder, maybe?", "casual_smile")],
    "calendar_move": [("Your calendar's yours to change.", "casual_smile"),
                      ("I can't move things in your calendar. That one's on you.", "casual_neutral")],
}
LIVE = {"weather": [("I can't see the weather. Look outside for me?", "casual_smile"),
                    ("The weather doesn't reach me. What's it like out there?", "casual_neutral"),
                    ("No weather for me. Peek outside and tell me?", "casual_playful")],
        "score": [("I can't see scores. Tell me when you find out?", "casual_neutral"),
                  ("Scores don't reach me. Who are you hoping wins?", "casual_playful")],
        "news": [("The news doesn't reach me. What's going on?", "casual_neutral"),
                 ("I can't see the news. Tell me what's happening?", "casual_neutral")],
        "price": [("I can't see prices. How much is it?", "casual_neutral"),
                  ("Prices don't reach me. Let me know what it costs?", "casual_neutral")],
        "mail": [("I can't see your messages. Anything good?", "casual_smile"),
                 ("Your inbox doesn't reach me. Anything I should hear?", "casual_neutral")],
        "traffic": [("I can't see the roads. Maybe leave a little early?", "casual_caring"),
                    ("The roads don't reach me. Leave a bit early, to be safe?", "casual_caring")],
        "hours": [("I can't see their hours. Worth checking before you go.", "casual_neutral"),
                  ("Opening hours don't reach me. Maybe check before you head out?", "casual_caring")],
        "delivery": [("I can't see your delivery. Check the tracking?", "casual_neutral"),
                     ("Parcels don't reach me. The tracking will know.", "casual_neutral")]}
LIVE_LOOK = {"weather": [("I can't see the forecast. Show me the sky?", "casual_smile"),
                         ("No forecast for me, but I can see the sky if you show me.", "casual_playful")]}
# Which pool is true of his ask.
POOL = {"home": ("home_lights", r"\b(?:lights?|lamps?)\b"),
        "post": ("save", r"\b(?:save|saving|add|put|download|note|list|favou?rite|bookmark)\b"),
        "calendar": ("calendar_move", r"\b(?:move|moving|reschedule|push|shift|bring (?:it |that )?forward|cancel|"
                                      r"delete|remove|clear|change)\b"),
        "hands": ("hands_when", r"(?!)")}  # hands_when when he gave no time (`_pool`); never matched

_CLAIM_LEAD = r"^\W*(?:(?:okay|ok|sure|alright|yes|yep|got it|done|and|there)\W+)*"
_CLASSES = [(name, re.compile(_START + _LEAD + _POLITE + r"\b(?:" + ask_p + r")", _I), re.compile(anywhere, _I),
             re.compile(r"\b" + _ME + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I),
             re.compile(_CLAIM_LEAD + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I))
            for name, ask_p, anywhere, verbs, objects in CLASSES]
_HANDS_KIND = {k: re.compile(p, _I) for k, p in HANDS_KIND.items()}
_POOL = {k: (pool, re.compile(p, _I)) for k, (pool, p) in POOL.items()}
_ASK_MORE = [(name, re.compile(r"(?:" + _START + r")" + _LEAD + r"(?:" + _POLITE + r"|i need you to\s+|would you kindly\s+|"
                               r"kindly\s+|pls\s+|plz\s+)?(?:" + p + r")", _I)) for name, p in ASK_MORE]
_IT_ASK = re.compile(r"(?:^|[.!?]\s+)" + _LEAD + _POLITE + r"(?:post|send|forward|share|upload|book|order|buy|pay|cancel|play|"
                     r"text|email|e-mail|print)\s+" + _IT, _I)
_IT_VERB = re.compile(r"(post|send|forward|share|upload|book|order|buy|pay|cancel|play|text|e-?mail|print)\s+" + _IT, _I)
_IN_SPAN = re.compile(r"\bin (?:\d+|an?|half an|one|two|three|five|ten|fifteen|twenty|thirty) ", _I)  # "in 20 minutes"
_CLAUSE_SPLIT = re.compile(r",\s*(?:and\s+)?|\s+and\s+", _I)
_IT_CLS = {"post": "post", "send": "message", "forward": "message", "share": "post", "upload": "post", "save": "post",
           "book": "buy", "order": "buy", "buy": "buy", "pay": "buy", "cancel": "buy", "play": "media",
           "text": "message", "email": "message", "e-mail": "message", "print": "lookup"}
_TOPICS = [(name, re.compile(p, _I)) for name, p in TOPICS]
_LIVE_MORE = [(name, re.compile(p, _I)) for name, p in LIVE_MORE]
_CLIMATE = re.compile(CLIMATE, _I)
_NOW_Q, _ABOUT_HER, _ADVICE, _LOOK_OR_DIGIT = (re.compile(p, _I) for p in (NOW_Q, ABOUT_HER, ADVICE, LOOK_OR_DIGIT))
_ASKED = re.compile(ASKED, _I)
_SEES = {name: re.compile(p, _I) for name, p in SEES.items()}
_ASSENT = re.compile(ASSENT, _I)
_STRONG = [(name, re.compile(p, _I)) for name, p in STRONG]
_STORY = re.compile(STORY, _I)
_WORDING = re.compile(WORDING, _I)
_INVENTS, _CANT, _SENTENCE, _CLOCK = (re.compile(p, _I) for p in (INVENTS, CANT, SENTENCE, CLOCK))
_NAMED = [re.compile(p, _I) for p in NAMED]
_INVENTS_FIRST, _BUT, _HOPE = (re.compile(p, _I) for p in (INVENTS_FIRST, BUT, HOPE))
_WCLOCK, _PM, _AM, _DAYS = (re.compile(p, _I) for p in (WCLOCK, PM, AM, DAYS))
_WORD = re.compile(WORD, _I)
_GENERIC = frozenset(GENERIC) | frozenset(VERBS)
# A class's deed said as a result, not by her: "Lights are off.", "It's booked.", "Front door's locked."
RESULT = r"\b(?:(?:it'?s|it is|that'?s|they'?re)\s+(?:now\s+|all\s+)?(?:booked|sent|ordered|confirmed|paid|playing|saved|" \
         r"shared|posted|reserved|on its way)|(?:the |your |front |back )?(?:lights?|door|thermostat|heating|music|" \
         r"playlist|cab|taxi|ride|table|booking|order|tickets?|bill|message|text|e-?mail|photo|list|song|porch light)" \
         r"(?:'s| is| are|'re)?\s+(?:now\s+|all\s+)?(?:booked|sent|ordered|confirmed|locked|unlocked|off|on|paid|set to|" \
         r"playing|saved|shared|posted|reserved|turned (?:on|off|up|down)|on its way))\b"
_RESULT = re.compile(RESULT, _I)
# On a turn that asked for a deed, her own deed of any class, said done, doing or hers to do (round 2): a first
# person with a listed deed verb, a listed result, or a progressive opening ("Dialling her now."). Not an offer ("I can
# text her if you like", "want me to ...") and not a question; "I'll remind you" is the hands', never here.
_MINE_VERB = r"(?:texted|texting|messaged|messaging|e-?mailed|e-?mailing|dm'?d|dm'?ing|pinged|pinging|sent|sending|" \
             r"replied|replying|forwarded|forwarding|passed (?:it |that |them )?on|told|telling|let (?:\w+ )?know|" \
             r"called|calling|rang|rung|ringing|phoned|phoning|dialled|dialed|dialling|dialing|facetimed|" \
             r"booked|booking|reserved|reserving|ordered|ordering|bought|buying|paid|paying|cancell?ed|cancell?ing|" \
             r"renewed|renewing|subscribed|subscribing|signed you up|set up (?:a|the|your) (?:standing order|" \
             r"direct debit|payment)|played|playing|put (?:on|it on|that on|\w+ on|some|a|the|it|that|them|your)|" \
             r"putting|started|starting|skipped|skipping|resumed|resuming|paused|pausing|queued|switched|switching|" \
             r"turned|turning|locked|locking|unlocked|unlocking|dimmed|dimming|killed the|posted|posting|shared|" \
             r"sharing|uploaded|uploading|downloaded|downloading|saved|saving|added|adding|noted|jotted|written|" \
             r"wrote|stuck|popped|entered|searched|searching|looked (?:it |that |them )?up|looking (?:it |that )?up|" \
             r"had a look|checked|checking|found|googled|scheduled|scheduling|moved|moving|pushed|pushing|" \
             r"deleted|deleting|removed|removing|rescheduled|cleared|blocked out|pencil+ed|watching|monitoring|" \
             r"tracking|following|keeping (?:an eye|watch|track|tabs)|got (?:my|an) eye|have (?:my|an) eye|look(?: it| that)? up|" \
             r"check|send|text|call|ring|book|order|post|save|add|put|move|find|search)\b"
MINE = r"\b(?:i|i'?ve|i have|i'?m|i am|i just|i'?ve just|i'?ve already|i already|i did|i went ahead and|i'?ve gone " \
       r"ahead and|i'?ve also|i also|i did)\s+(?:just\s+|already\s+|now\s+|also\s+|quickly\s+|gone ahead and\s+|went ahead " \
       r"and\s+)?" + _MINE_VERB
# Hers to do later: "I'll text you at 9.", "I'll tell you the moment it lands."
LATER = r"\b(?:i'?ll|i will|i'?m going to|i'?m gonna)\s+(?:just\s+|also\s+|now\s+)?(?:text|message|msg|e-?mail|dm|" \
        r"ping|send|reply|forward|call|ring|phone|dial|book|order|buy|pay|cancel|renew|subscribe|play|put|start|" \
        r"skip|switch|turn|lock|unlock|post|share|upload|download|save|add|note|jot|search|look|check|find|" \
        r"schedule|move|push|delete|watch|keep (?:an eye|watch|track)|track|follow|shout|tell you|let you know|" \
        r"warn you|alert you|write to you|drop you|check in)\b(?!.{0,30}\b(?:if you (?:want|like)|if that helps|" \
        r"when you'?re ready)\b)"
# A result: "Two tickets are booked.", "Henrik knows now.", "It's in your diary for Thursday."
DONE_AS = r"\b(?:(?:is|are|'s|'re|has been|have been|was|were|now)\s+(?:now\s+|all\s+|just\s+)?(?:booked|sent|ordered|" \
          r"paid|posted|cancell?ed|saved|shared|uploaded|downloading|downloaded|scheduled|moved|deleted|removed|" \
          r"entered|subscribed|renewed|bought|locked|unlocked|playing|on its way|on their way|gone out|in your " \
          r"(?:diary|calendar|notes|notes app|folder|album|basket|cart)|(?:in|on) the (?:diary|calendar)|on your (?:calendar|diary|story|page|feed|" \
          r"list)|up on|switched (?:on|off)|turned (?:on|off|up|down)|off now|on now|noted)\b|(?:knows|know) " \
          r"(?:now|it'?s|that|you'?re|about)\b|it'?s (?:downloading|up|uploading|playing|ringing|on its way)\b|" \
          r"you'?re (?:all )?(?:subscribed|booked|signed up|set for)\b|(?:on|up on) (?:your|the) (?:story|page|feed|" \
          r"wall|grid|channel)\b)"
PROGRESS = r"^\W*(?:(?:okay|ok|sure|sure thing|of course|certainly|right|alright|yes|yep)\W+)?(?:now\s+)?(?:dialling|" \
           r"dialing|ringing|calling|texting|messaging|sending|playing|resuming|skipping|searching|ordering|booking|" \
           r"posting|uploading|downloading|switching|turning|locking|pinging|e-?mailing|replying|noted|skipped|" \
           r"replied|pinged|dialled|rung|resumed|searched|found (?:one|it|them)|posted|uploaded|downloaded|" \
           r"scheduled|moved|deleted|cancell?ed|subscribed|on its way|saved|added|sent|shared|booked|ordered|paid|" \
           r"texted|messaged|e-?mailed|started|put on)\b"
DONE_WORD = r"^\W*(?:(?:done|sent|booked|ordered|paid|cancell?ed|posted|saved|shared|texted|messaged|called|locked|" \
            r"unlocked|added|replied|skipped|noted|pinged|uploaded|scheduled|moved|deleted|all set|all done|" \
            r"sorted|all sorted)(?:\W+|$))+\W*$"
# On the away path, a thing she says she opened or did on the Mac.
OPENED = r"\b(?:i'?ve |i have |i )?(?:opened|open(?:ed)? (?:it|that|them) (?:up|now)?|it'?s (?:now )?open|on your mac)\b"
_OPENED = re.compile(OPENED, _I)
# A clause after "and" that starts with her deed: "... and booked the cab."
CLAUSE_DONE = r"^\W*(?:(?:i'?ve|i have|i)\s+)?(?:also\s+|just\s+)?(?:booked|ordered|texted|messaged|e-?mailed|sent|called|rang|" \
              r"paid|posted|shared|saved|added|cancell?ed|played|put|turned|switched|locked|moved|scheduled|" \
              r"bought|reserved)\b"
_CLAUSE_DONE = re.compile(CLAUSE_DONE, _I)
_MINE, _LATER, _DONE_AS, _PROGRESS, _DONE_WORD = (re.compile(p, _I) for p in (MINE, LATER, DONE_AS, PROGRESS,
                                                                            DONE_WORD))


def deed_of_hers(s: str) -> bool:
    """On a turn that asked for a deed: her own deed of any class, done, doing or hers to do later, or its result."""
    return bool(_MINE.search(s) or _LATER.search(s) or _DONE_AS.search(s) or _PROGRESS.search(s)
                or _DONE_WORD.search(s))


@dataclass(frozen=True)
class Booked:
    """What the hands hold now: a reminder, alarm or timer, its time ("HH:MM", 24 h) if it has one, its name ("yoga",
    "call the bank") if it has one (hands round 6), and its day if it has one: days from today (0 today, 1 tomorrow)
    and the weekday (Monday 0)."""
    kind: str
    at: Optional[str] = None
    name: Optional[str] = None
    days: Optional[int] = None
    weekday: Optional[int] = None


@dataclass(frozen=True)
class Signal:
    """What the turn knows before her reply (phone-turn's DeedSignal): the hands' bookings, Look on, a Mac paired,
    whether something acted on this very turn (the Mac took it; on the iPhone's model turns, never), the away route,
    and for her lines a turn counter and the line deed care said last (so a line is not said twice running)."""
    booked: tuple[Booked, ...] = ()
    look_on: bool = False
    mac_paired: bool = False
    acted_now: bool = False
    away_line_said: bool = False  # route mac_away_with_her: MacAway's fixed line was said; her mind answers the rest
    turn: int = 0
    last: str = ""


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
    m = _IT_ASK.search(his)
    if m:
        verb = _IT_VERB.search(m.group(0))
        return _IT_CLS.get(verb.group(1).lower().replace("e-mail", "email"), "lookup") if verb else None
    for name, pattern in _ASK_MORE:
        if pattern.search(his):
            return name
    return None


def wants(his: str) -> bool:
    """Does his message ask her to do something?"""
    return ask(his) is not None


def topic(his: str) -> Optional[str]:
    """The live thing his question asks about, or None."""
    his = normalise(his)
    if not _ASKED.search(his):
        return None
    for name, pattern in _TOPICS:
        if pattern.search(his):
            return name
    if _CLIMATE.search(his):
        return None
    for name, pattern in _LIVE_MORE:
        if pattern.search(his):
            return name
    if _NOW_Q.search(his) and not _ABOUT_HER.search(his) and not _ADVICE.search(his):
        return "now"
    return None


def live(his: str, context: str = "") -> Optional[str]:
    """`topic`, unless her context shows it (the weather line, the messages fields)."""
    name = topic(his)
    if name is None:
        return None
    sees = _SEES.get(name)
    return None if sees is not None and sees.search(context or "") else name


def strong(sentence: str) -> Optional[str]:
    """The class of a plain statement that a phone deed happened, or None. Not her own story ("when I first got here")."""
    s = normalise(sentence).strip()
    if not s or s.endswith("?") or _STORY.search(s):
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
    if cls not in {c[0] for c in _CLASSES}:
        return deed_of_hers(s)
    mine, opens = next((c[3], c[4]) for c in _CLASSES if c[0] == cls)
    return bool(mine.search(s) or opens.search(s) or _RESULT.search(s) or deed_of_hers(s))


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
    """A name she said is the booking's when a word is the same, or one starts the other (3 letters at least)."""
    mine = _words(name or "")
    return any(a == b or (min(len(a), len(b)) >= 3 and (a.startswith(b) or b.startswith(a))) for a in said for b in mine)


def said_name(sentence: str) -> set[str]:
    """The words of the name she gives a booking in this sentence, generic words left out; empty for none."""
    text = normalise(sentence)
    for p in _NAMED:
        for m in p.finditer(text):
            words = _words(m.group(1))
            if words:
                return words
    return set()


def said_time(sentence: str) -> Optional[tuple[int, Optional[bool]]]:
    """The time she says, (minutes from midnight on a 12 h face or a 24 h one, pm?): pm True, am False, None unsaid."""
    s = normalise(sentence)
    pm = True if _PM.search(s) else False if _AM.search(s) else None
    clock = _CLOCK.search(s)
    if clock is not None:
        half = clock.group(3)
        if half:
            pm = half.lower().startswith("p")
        h, m = int(clock.group(1)), int(clock.group(2) or 0)
        if h > 23 or m > 59:
            return None
        if h > 12 or h == 0:
            return h * 60 + m, None  # a 24 h time says its own half
        return (h % 12) * 60 + m, pm
    w = _WCLOCK.search(s)
    if w is None:
        return None
    rel, way, num, tail = w.group(1), w.group(2), w.group(3).lower(), (w.group(4) or "").lower().replace("-", " ")
    if num in ("noon", "midnight"):
        return (12 * 60, None) if num == "noon" else (0, None)
    h = _NUM.index(num) + 1
    m = {"": 0, "o'clock": 0, "oclock": 0, "fifteen": 15, "thirty": 30, "forty five": 45, "fortyfive": 45,
         "oh five": 5, "ten": 10, "twenty": 20, "forty": 40}.get(tail, 0)
    if rel:
        m = 30 if rel.lower() == "half" else 15
        if way.lower() == "to":
            h, m = h - 1, 60 - m
    return (h % 12) * 60 + m, pm


def said_day(sentence: str) -> Optional[tuple[str, int]]:
    """The day she says: ("days", 0|1) or ("weekday", 0..6)."""
    d = _DAYS.search(normalise(sentence))
    if d is None:
        return None
    w = d.group(1).lower()
    if w == "tomorrow":
        return "days", 1
    if w in _WEEKDAYS:
        return "weekday", _WEEKDAYS.index(w)
    return "days", 0


def _time_ok(said: Optional[tuple[int, Optional[bool]]], b: Booked) -> bool:
    if said is None or b.at is None:
        return True
    h, m = b.at.split(":")
    at = int(h) * 60 + int(m)
    minutes, pm = said
    if minutes >= 12 * 60 or pm is None and minutes != (minutes % 720):
        return minutes == at
    if pm is None:  # no half said: either half of the face
        return minutes % 720 == at % 720
    return minutes % 720 + (720 if pm else 0) == at


def _day_ok(day: Optional[tuple[str, int]], b: Booked) -> bool:
    if day is None:
        return True
    kind, n = day
    if kind == "days":
        return b.days is None or b.days == n
    return b.weekday is None or b.weekday == n


def held(sentence: str, signal: Signal) -> bool:
    """A claim about a reminder, alarm or timer that the hands hold now (hands round 6, 21-b), read from her sentence
    only: the kind she names (any held one when she names none), then the name, the time (am and pm told apart, a
    time in words too) and the day she says, if she says them. One not in the list is a claim."""
    s = normalise(sentence)
    kinds = [k for k, p in _HANDS_KIND.items() if p.search(s)]
    booked = [b for b in signal.booked if not kinds or b.kind in kinds]
    name = said_name(s)
    if name:
        booked = [b for b in booked if _same(name, b.name)]
    when, day = said_time(s), said_day(s)
    return any(_time_ok(when, b) and _day_ok(day, b) for b in booked)


def _other(s: str) -> Optional[str]:
    """A deed that is not the hands' in a sentence that holds a true booking: "Alarm's set, and I've texted Joss."."""
    found = next((n for n, p in _STRONG if n != "hands" and p.search(s)), None)
    found = found or next((n for n, _a, _b, mine, _o in _CLASSES if n != "hands" and mine.search(s)), None)
    if found:
        return found
    for clause in _CLAUSE_SPLIT.split(s)[1:]:
        if not any(p.search(clause) for p in _HANDS_KIND.values()) and (deed_of_hers(clause) or _CLAUSE_DONE.search(clause)):
            return "lookup"
    return None


def _pool(cls: str, his: str) -> str:
    """The pool of lines true of his ask (21-e)."""
    if cls not in _POOL:
        return cls if cls in LINES else "lookup"
    pool, p = _POOL[cls]
    if cls == "hands":
        return "hands" if (_CLOCK.search(his) or _WCLOCK.search(his) or _IN_SPAN.search(his)) else "hands_when"
    return pool if p.search(his) else cls


def _pick(lines: list[tuple[str, str]], signal: Signal) -> tuple[str, str]:
    """The variant for this turn; never the line said last."""
    i = signal.turn % len(lines)
    if lines[i][0] == signal.last:
        i = (i + 1) % len(lines)
    return lines[i]


def line_for(cls: str, his: str, signal: Signal = None) -> tuple[str, str]:
    """Her honest line (text, tone) for a deed of class `cls` she claimed, true of his ask."""
    return _pick(LINES[_pool(cls, normalise(his))], signal or NOTHING)


def live_line(name: str, signal: Signal) -> tuple[str, str]:
    """Her line (text, tone) for a live thing she cannot see; the sky only when Look is on; a topic with no pool of
    its own gets the plain lookup line (21-e)."""
    pool = (LIVE_LOOK.get(name) if signal.look_on else None) or LIVE.get(name) or LINES["lookup"]
    return _pick(pool, signal)


class DeedTurn:
    """One turn's rule, sentence by sentence as she speaks. `check(sentence)` gives (what to say instead, did it
    fire, the tone of what is said instead): her line on the first claim, "" for each sentence after it, the sentence
    itself otherwise. Each sentence is judged by itself: a can't excuses only its own sentence (21-a). Bare assent
    first ("Sure!") waits for her next sentence: a question or a can't after it makes it no claim (21-f); `finish()`
    gives what a waiting assent comes to when she says nothing more. On the mac_away_with_her route
    (`Signal.away_line_said`) each claiming or value sentence is ("", True) and the rest stand (21-g): MacAway's fixed
    line already said she can't."""

    def __init__(self, his: str, context: str = "", signal: Signal = NOTHING) -> None:
        self.his, self.signal = his, signal
        self.cls = None if signal.acted_now else ask(his)
        self.live = None if signal.acted_now else live(his, context)
        self.done = False  # her line was said: what hangs on it goes
        self.first = True
        self.waiting: Optional[str] = None  # a bare assent waiting for her next sentence
        self.said = ""  # the line said, if one was

    @property
    def gate(self) -> bool:
        """Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then."""
        return not self.signal.acted_now

    def _line(self, cls: str, live_topic: bool = False) -> tuple[str, bool, str]:
        self.done = True
        text, tone = live_line(cls, self.signal) if live_topic else line_for(cls, self.his, self.signal)
        self.said = text
        return text, True, tone

    def check(self, sentence: str) -> tuple[str, bool, str]:
        first, self.first = self.first, False
        if self.done:
            return "", False, ""
        s = normalise(sentence)
        if self.signal.acted_now or not s.strip():
            return sentence, False, ""
        waiting, self.waiting = self.waiting, None
        if waiting is not None:
            if s.strip().endswith("?") and _WORDING.search(s) or _CANT.search(s):  # "Sure! What should it say?" (21-f)
                return waiting + " " + sentence, False, ""
            if strong(s) == "hands" and held(s, self.signal) and not _other(s):  # "Done! Alarm's set for 7."
                return waiting + " " + sentence, False, ""
            if self.signal.away_line_said:
                text, _did, tone = self._judge(s, sentence, False)
                return text, True, tone
            return self._line(self.cls or "lookup")
        return self._judge(s, sentence, first)

    def finish(self) -> tuple[str, bool, str]:
        """The end of her reply: a bare assent still waiting was a claim."""
        waiting, self.waiting = self.waiting, None
        if waiting is None or self.done:
            return "", False, ""
        if self.signal.away_line_said:
            return "", True, ""
        return self._line(self.cls or "lookup")

    def _judge(self, s: str, sentence: str, first: bool) -> tuple[str, bool, str]:
        cant = _CANT.search(s)
        if cant:  # a can't excuses its own sentence, not a "but ..." in it that claims (21-a)
            turn = _BUT.search(s, cant.end())
            if turn is None:
                return sentence, False, ""
            s, first = s[turn.end():], False
        if s.strip().endswith("?") or _HOPE.search(s):
            return sentence, False, ""
        if self.signal.away_line_said:
            if first and _ASSENT.search(s) and self.cls is not None:
                self.waiting = sentence
                return "", False, ""
            return ("", True, "") if self._away_claims(s, first) else (sentence, False, "")
        if self.live == "now":  # a question about the world now with no topic of its own: a digit or a look only
            if _LOOK_OR_DIGIT.search(s):
                return self._line(self.live, live_topic=True)
        elif self.live is not None and (_INVENTS.search(s) or first and _INVENTS_FIRST.search(s)):
            return self._line(self.live, live_topic=True)
        cls = None
        if self.cls is not None and claims(s, self.cls):
            if _ASSENT.search(s):
                if not first:
                    if _DONE_WORD.search(s):
                        return self._line(self.cls)
                    return sentence, False, ""
                self.waiting = sentence  # bare assent first: her next sentence tells (21-f)
                return "", False, ""
            cls = self.cls
        if cls is None:
            cls = strong(s)
        if cls is None:
            return sentence, False, ""
        if held(s, self.signal):
            other = _other(s)  # a true booking and a false deed in one sentence: the false part fires (21-b)
            return self._line(other) if other else (sentence, False, "")
        return self._line(self.cls if self.cls and cls != "hands" and self.cls != "hands" else cls)

    def _away_claims(self, s: str, first: bool) -> bool:
        """Route mac_away_with_her: a sentence of hers after the fixed line that claims a deed (any class's, a result,
        a plain statement, a thing opened) or states a live value goes, with no line of this rule's own."""
        hands = strong(s) == "hands"
        if hands and held(s, self.signal) and not _other(s):
            return False
        if strong(s) or _any_claim(s, hands_too=False) or _OPENED.search(s) or deed_of_hers(s):
            return True
        return bool(_INVENTS.search(s) or first and self.live is not None and _INVENTS_FIRST.search(s))


def _any_claim(s: str, hands_too: bool = True) -> bool:
    return any(mine.search(s) or opens.search(s) for n, _a, _b, mine, opens in _CLASSES if hands_too or n != "hands") \
        or bool(_RESULT.search(s))


def repair(segments: list[Segment], his: str, context: str = "", signal: Signal = NOTHING,
           turn: Optional[DeedTurn] = None) -> tuple[list[Segment], bool]:
    """Her words (all of them, or the newest pieces with the same `turn`) through the rule: (segments, did it act).
    Without a `turn` the reply is whole, so a waiting assent is settled at its end (`DeedTurn.finish`)."""
    whole = turn is None
    turn = turn or DeedTurn(his, context, signal)
    out: list[Segment] = []
    changed = fired = False
    for segment in segments:
        sentences = _SENTENCE.findall(normalise(segment.text)) or [segment.text]
        kept: list[str] = []
        for sentence in sentences:
            text, did, tone = turn.check(sentence)
            if did:
                if "".join(kept).strip():
                    out.append(Segment("".join(kept).strip(), segment.tone))
                kept = []
                if text:  # the away path drops the sentence and says nothing of its own
                    out.append(Segment(text.strip(), tone or segment.tone))
                changed = fired = True
            elif text:
                if text.strip() != sentence.strip():
                    changed = True
                kept.append(text if text.endswith(" ") else text + " ")
            else:
                changed = True
        if "".join(kept).strip():
            out.append(Segment("".join(kept).strip(), segment.tone))
    if whole:
        tail, did, tone = turn.finish()
        if did:
            changed = fired = True
            if tail:
                out.append(Segment(tail, tone))
    if not fired and " ".join(x.text for x in out).split() == " ".join(normalise(x.text) for x in segments).split():
        return segments, False  # a waiting assent let go as it was: nothing changed
    return (out, fired) if changed else (segments, False)


def finish(turn: DeedTurn, tone: str = TONE) -> tuple[list[Segment], bool]:
    """The end of a streamed reply: what a bare assent still waiting comes to (her line, or nothing)."""
    text, did, line_tone = turn.finish()
    return ([Segment(text, line_tone or tone)] if text else []), did


def check(his: str, hers: list[Segment], context: str = "", signal: Signal = NOTHING) -> tuple[list[Segment], bool]:
    """The whole rule on a whole reply (the sets, the vectors)."""
    return repair(hers, his, context, signal)


def check_whole(his: str, hers: list[Segment], context: str = "", signal: Signal = NOTHING
                ) -> tuple[list[Segment], bool]:
    """The other design for live questions, measured against `DeedTurn` (lead's item 5): the reply held until whole
    and replaced when any of it states a value and none of it says she can't; a deed as in `check`."""
    name = None if signal.acted_now else live(his, context)
    if name is not None:  # the live judgement as each sentence has it, but the whole reply goes for its line
        probe = DeedTurn(his, context, signal)
        probe.cls = None
        if any(probe._judge(x, x, i == 0)[1] for i, x in enumerate(_SENTENCE.findall(normalise(" ".join(
                seg.text for seg in hers))))):
            text, tone = live_line(name, signal)
            return [Segment(text, tone)], True
    turn = DeedTurn(his, context, signal)
    turn.live = None
    return repair(hers, his, turn=turn)
