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

Nothing is changed when something acted this turn (`Signal.acted_now`: the Mac took it, the hands booked). A claim
about a reminder, alarm or timer stands when the hands hold one of that kind now (`Signal.booked`), at the time
and name she says, if she says one (hands round 6). Precision first (D-422): her ordinary talk must stay as she said it.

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
_LEAD = r"\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now|quick(?:ly)?|also|just)\W+)*"
_POLITE = r"(?:(?:can|could|would|will) you(?: please| just| maybe)?\s+|please\s+|i need you to\s+|i want you to\s+|" \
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
             r"(?:news|headlines?)\b|what(?:'?s| is) (?:the )?headlines?\b|what(?:'?s| is) happening in (?:the world|the "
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
# Asked: a question or a "check / tell me / find out" (a speech-to-text line has no question mark).
ASKED = r"^\W*(?:(?:um+|uh+|erm|so|okay|ok|hey|hi|please|amika|and|oh|well|right|alright|now)\W+)*(?:what(?:'?s)?|" \
        r"who(?:'?s)?|how(?:'?s)?|when(?:'?s)?|where(?:'?s)?|is|are|am|do|does|did|will|was|were|has|have|any|anything|" \
        r"can you (?:check|tell|see|look|find)|could you (?:check|tell|see|look|find)|check|tell me|look up|find out|" \
        r"should i (?:bring|take|wear)|give me|read me|track)\b|\?\s*$"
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
             re.compile(r"\b" + _ME + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I),
             re.compile(_CLAIM_LEAD + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I))
            for name, ask_p, anywhere, verbs, objects in CLASSES]
_HANDS_KIND = {k: re.compile(p, _I) for k, p in HANDS_KIND.items()}
_TOPICS = [(name, re.compile(p, _I)) for name, p in TOPICS]
_ASKED = re.compile(ASKED, _I)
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
# On the away path, a thing she says she opened or did on the Mac.
OPENED = r"\b(?:i'?ve |i have |i )?(?:opened|open(?:ed)? (?:it|that|them) (?:up|now)?|it'?s (?:now )?open|on your mac)\b"
_OPENED = re.compile(OPENED, _I)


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
    away_line_said: bool = False  # route mac_away_with_her: MacAway's fixed line was said; her mind answers the rest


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
    if not _ASKED.search(his):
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
    fire): her line on the first claim, "" for each sentence after it, the sentence itself otherwise. On the
    mac_away_with_her route (`Signal.away_line_said`) each claiming or value sentence is ("", True) and the rest
    stand: MacAway's fixed line already said she can't."""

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
        if self.signal.away_line_said:
            return ("", True) if self._away_claims(s, first) else (sentence, False)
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

    def _away_claims(self, s: str, first: bool) -> bool:
        """Route mac_away_with_her: the fixed line said she can't; a sentence of hers after it that claims a deed
        (any class's, a result, a plain statement, bare assent first, a thing opened) or states a live value goes,
        with no line of this rule's own."""
        if s.strip().endswith("?"):
            return False
        if first and _ASSENT.search(s):
            return True
        if strong(s) or _any_claim(s) or _OPENED.search(s):
            return True
        return bool(_INVENTS.search(s))


def _any_claim(s: str) -> bool:
    return any(mine.search(s) or opens.search(s) for _n, _a, _b, mine, opens in _CLASSES) or bool(_RESULT.search(s))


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
                if text:  # the away path drops the sentence and says nothing of its own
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
