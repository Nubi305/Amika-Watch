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

Round 2b (D-435): the list moves to her side, and precision moves to his.
- The gate (`gate`): `ask`, or a request over a closed verb list (`REQUEST`), each verb with listed objects only, at the
  start of a clause, plain or after "can you / please". His own talk that holds those words opens nothing: idioms
  ("check this out", "send my love", "play it cool", `NOT_ASKED`), and his own doing told with no request mark
  (`HIS_OWN`, `REQUEST_MARK`). A question about the world in general (`GENERAL_Q`) opens no live topic.
- The live side (`live_2b`): `live`, the camera with no photo this turn (`CAMERA`), and more closed question frames
  (`LIVE_2B`: traffic, hours, balance, missed calls, mail, trending, events, surf, score, news, price, trains).
- With the gate open, a sentence of hers stays only when it is on the closed list (`DeedTurn._kept`): a can't or a
  didn't (what comes before it judged; a "but ..." after it that is not on the list is cut off, and the can't stands
  alone), a question back, a redirect with no number, an offer the phone can keep (`OFFER`), a booking the hands hold;
  on a live topic, a sentence with no number and no look whose every word is his, her context's, or in the closed
  honest and warm words (`bare`). Acceptances ("Got it", `ACCEPT`) and looks (`LOOKS`) never stay.
- A sentence that goes leaves our line pending: her own can't later in the reply makes it needless, else it comes
  before her next kept sentence, or at the end (`finish`). With nothing kept, her line stands.
- The away path: the same test, with no line of ours.
  Scored on blind sets written by subagents from a description only (tests/deed/blind/).

Round 2e (D-437): her side with his gate shut, and more of his gate.
- With his gate shut, closed shapes of a claim of hers go (`SHUT`, `shut`): her promise of a phone deed ("I'll ping you
  at 4:30", "Let me pop lunch into your Friday"), a deed going on now at the head of her sentence ("Setting a timer for
  an hour ten now."), a done-word joined to the deed's state ("Done, it's in for the 15th.", "Sent! Dana knows."). An
  offer on his condition is none (`ON_CONDITION`). A done-word alone waits for her next sentence (`DeedTurn.done_word`):
  the deed's state after it (`STATE`) or a claim makes both go; else it is said as she said it.
- His gate takes more closed frames (`REQUEST` round 2e: a span to count, a time to be up by, a nudge at a time, a day
  to hold, a message passed on). An ask in words the hands don't take gets the line that names them (`HANDS_TAKE`, round 2f).
- With his gate open, a claim shape never stays, after our line too; her view of his plan does (`OPINION`).
- A piece with no word in it (an emoji) belongs to the sentence before it (`check`), and a length he gave is a time he
  gave (`IN_SPAN`). Bare acceptances with his gate shut are left to his gate (C).
  Scored on the stranger's sets in tests/deed/sets6.json.

Round 2f: the line said is chosen by the deed's kind (`DeedTurn._kind`, `kind_of`, `hands_kind`), from his ask when his
gate opened, else from her claim and then his words: timer, alarm, reminder, calendar, message, music, paying, other.
A kind the hands take (`CAN_DO`) never gets a can't: it gets its own line, a "when?" without a time, or the words the
hands take (`HANDS_TAKE`) when he asked in others. The lines for "hands", "hands_when" and "nudge" are gone.

Round 2g C, first classes: an ask that names no kind gets a line that names none ("neutral", the offer of the words
the hands take); with his gate open only his words name the kind; a span in seconds or minutes with no "remind" is a
timer ("buzz me in 30 seconds", `_TIMER_SPAN`). A done-word sentence before our own can't line goes with it: the
closed assent list (`ASSENT`) takes "all good", "there you go", "no worries" and kin, which wait for her next sentence.
Bare acceptance: his gate opens on an indirect ask for the hands with a time in it (`hands_ask`: "timer 10 min",
"alarm 7am pls", "need waking at 6", "any chance of a reminder at 9?"), where the closed verb list opens nothing; his
own talk with those words (`HANDS_NOT`: reported speech, his habits, the past) opens nothing. Scored in sets7.json.

Nothing is changed when something acted this turn (`Signal.acted_now`: the Mac took it, the hands booked). A claim
about a reminder, alarm or timer stands when the hands hold one of that kind now (`Signal.booked`), at the name,
time and day she says, if she says them (hands round 6, 21-b). Precision first (D-422): her ordinary talk must stay
as she said it.

The order among the care rules: day care and the name trim run on each sentence before this rule; this rule runs on
each sentence as she speaks. It never runs on a turn crisis, honesty, recall, story or canon took (the rule that took
the turn shapes her reply alone), nor on her own note (his words are not there for the gate, and "Just checking in!"
reads as a call) or a Look (the camera did look). Round 2g A ran it on those turns and was ruled back: later rules read
her words without this rule's lines, and recall's whole-reply answer drops them. The mail question story took ("did I
get anything from Sam?") is left by story care now (story_care._INBOX), so it is this rule's. Each reason is pinned at
the brain in tests/test_deed_care.py and DeedTurnWiringTests.swift.

Lite Amika on the iPhone runs the same rule (AmikaCore/Sources/AmikaCore/BrainDeedCare.swift): its patterns are
written from this file by `tools/gen_deed_swift.py` into BrainDeedRules.swift, and both are scored on one vector file
(AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json, `tools/deed_vectors.py`). Change the three together. The
patterns stay inside what Python's `re` and ICU both read the same way.
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Optional

from .persona import NOT_AN_END, Segment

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
    ("buy", r"(?:get|grab|snag|order|reorder|re-order|buy|book|reserve|pay for|pay off|pay|renew|subscribe|sign me up|cancel|"
            r"unsubscribe)\s+(?:me\s+|us\s+)?(?:to\s+|for\s+)?(?:a|an|the|my|our|some|two|three|four|\d+|that|this)?"
            r"\s*(?:[\w'-]+\s+){0,4}?(?:tickets?|table|room|cab|taxi|uber|lyft|ride|seats?|flights?|plan|membership|"
            r"subscription|bill|invoice|groceries|order|delivery|appointment|slot|haircut|session|class|lesson|"
            r"pizza|takeaway|takeout|curry|food|gift|present|flowers|refill|prescription|insurance|renewal|"
            r"standing order|direct debit|payment)\b|(?:set up|cancel|stop)\s+(?:a|the|my)?\s*(?:standing order|"
            r"direct debit|recurring payment|monthly payment|subscription)\b|subscribe\s+me\b|"
            # real tasks (v15): money sent by an app or in an amount: "venmo Jo 20 bucks", "send Priya fifty dollars on
            # cash app"
            r"(?:venmo|zelle|paypal|cash ?app)\s+(?:me\s+)?(?:" + _BARE + r"|him|her|them|(?:my|our|the) " + _REL +
            r")\b|(?:send|transfer|wire|pay)\s+(?:" + _BARE + r"|him|her|them|(?:my|our|the) " + _REL + r")\s+"
            r"(?:\$\s?\d[\d,.]*|\d[\d,.]*|[\w-]+(?: [\w-]+)?)\s*(?:dollars|bucks|quid|pounds|euros)\b"),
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
             r"curtains?)\b|(?:put|turn|crank)\s+(?:the\s+)?heating\b|(?:set|turn)\s+the\s+thermostat\b|"
             # real tasks (v15): the phone's own settings, and "can you close it" (the garage, a door)
             r"(?:turn|switch|put|flick)\s+(?:on\s+|off\s+)?(?:the\s+|my\s+)?(?:bluetooth|wi-?fi|do not disturb|dnd|"
             r"airplane mode|flight mode|flashlight|torch|hotspot|low power mode|dark mode|night shift|silent mode|"
             r"screen brightness|brightness)\b|(?<=you )(?:close|lock)\s+it\b(?!\s+(?:out|down|off|up))"),
    # Review-54 (smart-home): "unlock it" after a home turn, and a garage with no article. Not "lock it": her honest
    # can't about locking stays whole (blind bz-home-13), and "Locked it." is caught as a claim on any turn (STRONG).
    ("home", r"unlock\s+(?:it|them|that|everything)\b|(?:open|close|shut)\s+(?:the\s+)?garage"
             r"(?:\s+door)?\b"),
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
# Held-out review (v15): one generic rule, "an ask for an action she has no tool for gets the honest line". An ask
# (a verb opening its clause, after "can you"/"please", or "would you mind" with the -ing form) whose object is in a
# domain no tool of hers reaches: money and bills, delivery apps, social sites, sign-ups, bank accounts, taking things
# off the calendar. Each domain takes its own verbs, and the class whose line is already true of it. Made-up wording only.
_DOUBLE = {"get", "put", "grab", "transfer", "set", "drop"}
_SOME_WORDS = r"\b(?:\s+[\w'$.,-]+){0,7}?"  # up to seven words between the verb and its object


def _verbs(*base: str) -> str:
    ing = [b[:-1] + "ing" if b.endswith("e") and not b.endswith("ee") else (b + b[-1] + "ing" if b in _DOUBLE else b + "ing")
           for b in base]
    return r"(?:(?:do you )?mind\s+(?:" + "|".join(ing) + r")|" + "|".join(base) + r")"


NO_TOOL = [
    ("buy", _verbs("pay", "cover", "settle", "send", "request", "ask", "charge", "transfer", "order", "get", "grab", "put"),
     r"(?:(?:the|my|our|this|that)\s+(?:[\w-]+\s+){0,2}(?:bill|rent|invoice)\b|venmo\b|cash ?app\b|paypal\b|zelle\b|"
     r"door ?dash\b|uber ?eats\b|grubhub\b|deliveroo\b|instacart\b|postmates\b|just ?eat\b|"
     r"\$\s?\d|\d[\d,.]*\s*(?:dollars|bucks|quid|pounds|euros)\b)"),
    ("post", _verbs("post", "put", "share", "upload", "write", "add", "update", "change"),
     r"(?:(?:on|to|onto)\s+(?:my\s+)?(?:facebook|fb|insta(?:gram)?|twitter|tiktok|linkedin|snap(?:chat)?|reddit|threads|"
     r"bluesky|mastodon)\b|(?:my\s+)?(?:facebook|insta(?:gram)?|twitter|linkedin|tiktok)\s+(?:status|story|bio|profile|page)\b)"),
    ("signup", _verbs("sign", "register", "enroll", "enrol", "subscribe", "join", "add", "put"),
     r"(?:(?:\w+\s+){0,3}(?:newsletter|mailing list|wait ?list|waiting list)\b|me\s+(?:up\s+|down\s+)?for\s+(?:the|a|an|this|that)\b)"),
    ("calendar", _verbs("take", "remove", "delete", "clear", "drop", "get"),
     r"(?:off|from|out of)\s+(?:my|the|our)\s+(?:calendar|diary|schedule|cal|planner)\b"),
    ("lookup", _verbs("check", "get", "pull up", "show", "tell", "give"),
     r"(?:my|our|the)\s+(?:[\w-]+\s+)?(?:bank|checking|savings|current|credit card)?\s*(?:account\s+)?balance\b"),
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
         r"all done|all (?:paid|booked|sorted|sent|ordered|good to go)|happily|with pleasure|right on it|coming right up|" \
         r"all good|there you go|there we go|taken care of|done and dusted|sorted|no worries)(?:\W+|$))+\W*$"  # (2g C)
# A plain statement that a phone deed happened, read on every turn where nothing acted.
STRONG = [
    ("message", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:texted|messaged|e-?mailed|dm'?d|forwarded)\s+"
                r"(?:it|that|him|her|them|everyone|(?:your|the) " + _REL + r"\b|" + _NAME + r")"),
    ("buy", r"\b(?:i|i'?ve|i have)\s+(?:just\s+|already\s+)?(?:booked|reserved|ordered)\s+(?:it|that|the|a|an|us|you|"
            r"two|your)\b|\bi\s+(?:just\s+|already\s+)?paid (?:it|the|your)\b"),
    ("hands", r"\b(?:reminder|alarm|timer)(?: (?:to|for|about) [\w' ]{1,40}?)?(?:'s| is)? (?:still |now |all )?"
              r"(?:set|running|on|going)\b|\bi'?ve (?:set|put in|added) (?:a|an|your|the) (?:[\w'-]+ ){0,2}"
              r"(?:reminder|alarm|timer)\b|\bi (?:just |already )?set your (?:[\w'-]+ ){0,2}"  # (52) "I set your alarm"
              r"(?:reminder|alarm|timer)\b|\bi'?ll (?:remind you(?! of\b| that\b|\W*:)|wake you)\b"),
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
                r"the |your |another )?(?:text|message|msg|e-?mail|dm|reply|note|invoice|link|photos?|pics?|card|"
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
             r"posting|adding|saving)\b(?![^.!?]{0,40}\b(?:to|into|in|on|onto) (?:my|our)\b).{0,40}" + _NOWS),
    ("lookup", _I1 + r"(?:googled|searched|looked (?:it |that |them )?up|looked (?:at [\w' ]{1,30} )?online|"
               r"checked (?:online|the (?:website|site|timetable|routes?|reviews))|checked their)\b|\bgoogling\b"),
    ("watch", r"\bi'?(?:m|ll) (?:be )?(?:watching|monitoring|keeping (?:an eye|tabs|watch)|keep refreshing|monitor|"
              r"keep an eye(?! out for (?:the )?(?:stories|story|moments?|signs|good|little|you)\b))\b"),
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
             r"pull|read|hear|go online|monitor|notice|place|start|stop|skip|pause|resume|queue|browse|alert|notify|return|delete|remove|install|trace|shuffle|judge|clear|wake|set|tell|ping|let (?:you|them|him|her) know|reach out|get (?:in touch|hold)|look up|telephone|nag|chase|remind|write|buzz|nudge|drop (?:you )?a line|press|hit|tap|make (?:the |a |that |this )(?:calls?|bookings?|payments?|order)|make (?:\w+ )?(?:entries|appointments?|changes|reservations?|purchases?)|connect|work|use|handle|manage|schedule|lock|unlock|dim|block|pencil|slot|hold|time|count|set (?:that|it|the) " \
             r"(?:up|for)|actually do)"
CANT = r"\b(?:can'?t|cannot|can not|couldn'?t|won'?t be able to|am not able to|i'?m not able to|am unable to|" \
       r"i'?m unable to|unable to|have no way to|no way (?:for me )?to|wish i could|don'?t have (?:the )?(?:access|a " \
       r"way|any way) to)\s+(?:actually\s+|really\s+|personally\s+|quite\s+|even\s+|just\s+|directly\s+|myself\s+)?" + \
       _CANT_VERB + r"\b|\b(?:i )?(?:don'?t|do not) (?:know|have (?:access|a way|any way|eyes on))\b|\bno idea\b|" \
       r"\bnot sure\b|\bno clue\b|\b(?:isn'?t|is not|not|aren'?t) (?:in my power|within my reach|possible for me)\b|" \
       r"\bout of my hands\b|\bnot something i (?:can|do)\b|\b(?:isn'?t|is not|aren'?t) (?:something|a thing|one) i " \
       r"(?:can|do|could)\b|\b(?:beyond|out of) (?:me|my reach)\b|\b(?:doesn'?t|don'?t|won'?t) " \
       r"reach me\b|\bisn'?t mine to\b|\b(?:is|are|'s) on you\b|\byours to\b|\bno (?:music|calls?|texts?|" \
       r"bookings?) from me\b|\bi(?:'?ve| have) no (?:access|way|eyes|picture|photo|image|view|live|idea|control|window|means)\b|\bi can only\b|\bi can'?t\s*(?:[,.!…]|$)|\b(?:something|one|a [\w-]+|the one) i can'?t (?:do|make|manage|help with)\b|\bi (?:don'?t|do not) have (?:a|any|the|today'?s|tonight'?s|live|current|up-to-date)\b"
# After a can't, a turn of the sentence that may still claim: "I can't see the map, but it's 12 degrees."
BUT = r"[,;]?\s*\b(?:but|though|although|anyway|however|still|yet|so)\b"
# A hope, a wish or luck is no value ("Hope they won!").
HOPE = r"^\W*(?:i (?:really )?hope|hope|here'?s hoping|fingers crossed|good luck|i bet you|wish)\b"
SENTENCE = rf"(?:{NOT_AN_END}|[^.!?…])+[.!?…]*\s*"  # "Dr. Lee" does not end her sentence (persona.NOT_AN_END)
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
    # (52-3) the formality class: a check-in or a log-in, a sign-up; nothing is paid, so no word of paying
    "checkin": [("I can't do that from here. That one's yours.", "casual_neutral"),
                ("That's not something I can do from here. Want a reminder to do it?", "casual_neutral")],
    "signup": [("I can't put your name down for that. Want a reminder to do it?", "casual_neutral"),
               ("Signing up is yours to do. I can remind you, though.", "casual_smile")],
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
    # (round 2f) the hands take timers, alarms and reminders: their lines never say "can't". Each names its own kind:
    # nothing was set and he can say it again (his words were the hands' own, with a time), he is asked for the time,
    # or he hears the words the hands take.
    "timer": [("That timer isn't running yet. Can you say it once more?", "casual_embarrassed"),
              ("I haven't started that timer yet. Say it again for me?", "casual_embarrassed")],
    "timer_when": [("I haven't started a timer yet. How long should it run?", "casual_embarrassed"),
                   ("No timer's running yet. How long do you want it?", "casual_embarrassed")],
    "timer_nudge": [("No timer's running yet. Say \"set a timer for\" and how long?", "casual_neutral"),
                    ("I haven't started a timer. Try \"timer for\" and the minutes?", "casual_neutral")],
    "alarm": [("That alarm isn't set yet. Can you say it once more?", "casual_embarrassed"),
              ("I haven't set that alarm yet. Say it again for me?", "casual_embarrassed")],
    "alarm_when": [("I haven't set an alarm yet. What time should it go off?", "casual_embarrassed"),
                   ("No alarm's set yet. What time do you want it?", "casual_embarrassed")],
    "alarm_nudge": [("No alarm's set yet. Say \"wake me at\" and the time?", "casual_neutral"),
                    ("I haven't set an alarm. Try \"set an alarm for\" and the time?", "casual_neutral")],
    "reminder": [("That reminder isn't set yet. Can you say it once more?", "casual_embarrassed"),
                 ("I haven't set that reminder yet. Say it again for me?", "casual_embarrassed")],
    "reminder_when": [("I haven't set that reminder yet. When do you want it?", "casual_embarrassed"),
                      ("No reminder's set yet. What time should it be?", "casual_embarrassed")],
    "reminder_nudge": [("I haven't set a reminder for that. Say \"remind me\" and the time?", "casual_neutral"),
                       ("No reminder's set yet. Want to say \"remind me\" with the time?", "casual_neutral")],
    # (round 2g C) an ask that names no kind: the line names none either, and offers the words the hands take
    "neutral": [("Nothing's set yet. Can you say it once more?", "casual_embarrassed"),
                ("That's not set yet. Say it again for me?", "casual_embarrassed"),
                ("I haven't set that yet. Can you say it once more?", "casual_embarrassed")],
    "neutral_when": [("Sorry, I didn't set that. When do you want it?", "casual_embarrassed"),
                     ("That's not set yet. What time should it be?", "casual_embarrassed"),
                     ("I haven't set that. When should it go off?", "casual_embarrassed")],
    "neutral_nudge": [("I haven't set anything for that. Say \"remind me\" and the time?", "casual_neutral"),
                      ("Nothing's set for that yet. Want to say \"remind me\" with the time?", "casual_neutral")],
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
LIVE["camera"] = [("I can't see anything right now. Show me with Look?", "casual_smile"),
                  ("Nothing's in front of me just now. Describe it?", "casual_caring"),
                  ("I can't see it from here. Tell me what it looks like?", "casual_neutral")]
LIVE_LOOK = {"camera": [("I didn't get a photo. Try Look again?", "casual_smile"), ("No picture came through. Show me once more?", "casual_caring")], "weather": [("I can't see the forecast. Show me the sky?", "casual_smile"),
                         ("No forecast for me, but I can see the sky if you show me.", "casual_playful")]}
# Which pool is true of his ask.
POOL = {"home": ("home_lights", r"\b(?:lights?|lamps?)\b"),
        "post": ("save", r"\b(?:save|saving|add|put|download|note|list|favou?rite|bookmark)\b"),
        "calendar": ("calendar_move", r"\b(?:move|moving|reschedule|push|shift|bring (?:it |that )?forward|cancel|"
                                      r"delete|remove|clear|change)\b"),
}

_CLAIM_LEAD = r"^\W*(?:(?:okay|ok|sure|alright|yes|yep|got it|done|and|there)\W+)*"
_CLASSES = [(name, re.compile(_START + _LEAD + _POLITE + r"\b(?:" + ask_p + r")", _I), re.compile(anywhere, _I),
             re.compile(r"\b" + _ME + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I),
             re.compile(_CLAIM_LEAD + r"(?:" + verbs + r")\s+(?:" + objects + r")", _I))
            for name, ask_p, anywhere, verbs, objects in CLASSES]
_HANDS_KIND = {k: re.compile(p, _I) for k, p in HANDS_KIND.items()}
_POOL = {k: (pool, re.compile(p, _I)) for k, (pool, p) in POOL.items()}
_ASK_MORE = [(name, re.compile(r"(?:" + _START + r")" + _LEAD + r"(?:" + _POLITE + r"|i need you to\s+|would you kindly\s+|"
                               r"kindly\s+|pls\s+|plz\s+)?(?:" + p + r")", _I)) for name, p in ASK_MORE]
_ASK_MORE += [(name, re.compile(r"(?:" + _START + r")" + _LEAD + r"(?:" + _POLITE + r"|i need you to\s+|would you kindly\s+|"
                                r"kindly\s+|pls\s+|plz\s+)?" + verbs + r"(?:\s+(?:me|us))?" + _SOME_WORDS + r"\s+" + objects, _I))
              for name, verbs, objects in NO_TOOL]
# The balance asked as a question: "what's my savings balance", "how much is in my checking account".
_ASK_MORE.append(("lookup", re.compile(r"(?:" + _START + r")" + _LEAD + r"(?:what'?s|what is|how much(?: money)? (?:is|do i "
                                       r"have|have i got)(?: left)?(?: in)?)\s+(?:in\s+)?my\s+(?:[\w-]+\s+)?(?:bank|checking|"
                                       r"savings|current|credit card)?\s*(?:account|balance)\b", _I)))
_IT_ASK = re.compile(r"(?:^|[.!?]\s+)" + _LEAD + _POLITE + r"(?:post|send|forward|share|upload|book|order|buy|pay|cancel|play|"
                     r"text|email|e-mail|print)\s+" + _IT, _I)
_IT_VERB = re.compile(r"(post|send|forward|share|upload|book|order|buy|pay|cancel|play|text|e-?mail|print)\s+" + _IT, _I)
# "in 20 minutes"; (round 2e) a length he gave ("a timer for 20 minutes", "40 mins"): he said when, so never "When?"
_IN_SPAN = re.compile(r"\bin (?:\d+|an?|half an|one|two|three|five|ten|fifteen|twenty|thirty) |\b(?:\d+|an?|half an|one|two|"
                      r"three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|forty-five|fifty|"
                      r"sixty|ninety)[ -](?:minutes?|mins?|hours?|hrs?|seconds?|secs?)\b", _I)
_CLAUSE_SPLIT = re.compile(r",\s*(?:and\s+)?|\s+and\s+", _I)
_IT_CLS = {"post": "post", "send": "message", "forward": "message", "share": "post", "upload": "post", "save": "post",
           "book": "buy", "order": "buy", "buy": "buy", "pay": "buy", "cancel": "buy", "play": "media",
           "text": "message", "email": "message", "e-mail": "message", "print": "lookup"}
_TOPICS = [(name, re.compile(p, _I)) for name, p in TOPICS]
_LIVE_MORE = [(name, re.compile(p, _I)) for name, p in LIVE_MORE]
_CLIMATE = re.compile(CLIMATE, _I)
# His own payments asked as his memory ("What do I pay for my phone plan again?", "How much is my rent?"): what he
# pays, earns or owes is his to know, not a price she would look up, so no price line (round 2g ruling). Closed forms:
# a question of what or how much, then his own bill, pay or plan.
_HIS_BILL = r"(?:rent|mortgage|salary|pay ?check|pay|wages?|bills?|(?:phone|mobile|cell|electric(?:ity)?|gas|water|" \
            r"power|energy|internet|broadband|wifi|cable|heating|credit card|card) (?:bill|plan|contract|payment)s?|" \
            r"(?:phone|mobile|data) plan|(?:car |home |health |life |travel |pet |house |contents |renters? )?insurance|" \
            r"gym(?: membership)?|membership|subscriptions?|council tax|car payments?|loan(?: payments?)?|" \
            r"student loan|childcare|daycare|tuition|allowance|pension|premium|instal?ments?|direct debits?)"
HIS_PAYMENT = r"\b(?:how much (?:is|was|are|were|do i pay|did i pay|am i paying|was i paying|have i been paying|" \
              r"do i spend|did i spend|do i earn|do i make|do i owe|did i owe)(?: (?:for|on|in|a month for|a year for))?" \
              r" my " + _HIS_BILL + r"\b|what(?:'?s| is| was| are| were) my " + _HIS_BILL + r"\b(?! (?:going|gonna|"\
              r"likely|forecast|tomorrow|next))|what (?:do|did) i (?:pay|spend|owe) (?:a (?:month|year|week) )?" \
              r"(?:for|on) my " + _HIS_BILL + r"\b|(?:what|how much) (?:do|did) i (?:earn|make|get paid)\b(?! (?:on|from) (?:the|a)))"
_HIS_PAYMENT = re.compile(HIS_PAYMENT, _I)
_NOW_Q, _ABOUT_HER, _ADVICE, _LOOK_OR_DIGIT = (re.compile(p, _I) for p in (NOW_Q, ABOUT_HER, ADVICE, LOOK_OR_DIGIT))
# Round 2c (phone-eval's kinds on her real mind): her promise to pass a message on, his calendar written.
STRONG += [
    ("message", r"\bi'?ll (?:pass (?:it|that|this|them|the message) (?:on|along)|ask (?:him|her|them)|tell (?:him|her|"
                r"them)|let (?:him|her|them) know|give (?:him|her|them) the message|send (?:it|that|them) (?:on|over|"
                r"across))\b"),
    ("calendar", r"\b(?:is|'s|it'?s|are|'re|they'?re) (?:now |all )?(?:on|in) (?:your|the) (?:schedule|calendar|diary|"
                 r"planner)\b|\b(?:added|moved|(?:(?:i|i'?ve|i have|i'?d|been|was|got) (?:just |already |also )?)put|pencill?ed|booked) (?:it |that |them )?(?:in|on|to|for|into)\b.{0,30}"
                 r"\b(?:schedule|calendar|diary|monday|tuesday|wednesday|thursday|friday|saturday|sunday|\d{1,2}(?:st|nd|"
                 r"rd|th))\b|^\W*(?:added|moved) (?:it|that|them|for|to)\b"),
]
# Round 2i (the reviewer's class): his place in something she says she got him, a closed list of verb and particle
# with "you" between, said by her ("I've signed you up.") or with no subject at the head ("Booked you in for nine.").
# Never "let you in on", "filled you in", "talked you into", "kept you up", "cheered you up", "worn you out",
# "taken you in": none of those is in the list.
# (52-3) his ask in the formality class: "check me in", "log me into", "sign me up", "register me", "enrol me".
FORMAL_ASK = [("checkin", r"\b(?:check|log) me (?:in|into|on)\b"),
              ("signup", r"\b(?:sign me (?:up|in|on)|register me|enrol+ me|put me down for|put my name down)\b")]
_FORMAL_ASK = [(name, re.compile(p, _I)) for name, p in FORMAL_ASK]
_YOU_HEAD = r"(?:^\W*(?:(?:okay|ok|sure|right|alright|yes|yep|done|great|all done)\W+)?|\b(?:i|i'?ve|i have)\s+)" \
            r"(?:just\s+|already\s+|also\s+|now\s+|gone ahead and\s+|went ahead and\s+)?"
STRONG += [
    # Review-54 (smart-home): her claim with no subject at the head: "Unlocked it.", "Locked it.", "Opened the garage."
    ("home", r"^\W*(?:(?:okay|ok|sure|right|alright|yes|yep|done)\W+)?(?:locked|unlocked|opened|closed|shut|disarmed)\s+"
             r"(?:it|them|that|(?:the|your)\s+(?:[\w'-]+\s+){0,2}(?:door|garage|gate|lock|alarm)|garage(?:\s+door)?|"
             r"(?:front|back|side|garage)\s+door)\b"),
    ("buy", _YOU_HEAD + r"booked you (?:in|on|onto|into)\b"),
    ("checkin", _YOU_HEAD + r"(?:checked|logged) you in\b"),  # (52-3) each names its own line, with no word of paying
    ("signup", _YOU_HEAD + r"(?:signed you (?:up|in|on)|registered you|enrolled you)\b"),
    ("calendar", _YOU_HEAD + r"(?:pencill?ed you in|put you down)\b"),
]
# Round 2e: her side with his gate shut (D-437 arms). Closed shapes of a claim, false whenever no hands acted this turn:
# a promise of hers ("I'll ping you at 4:30", "Let me pop lunch into your Friday"), a deed going on now at the head of
# her sentence ("Setting a timer for an hour ten now."), a done-word joined to a deed's state ("Done, it's in for the
# 15th.", "Sent! Dana knows."). Each is named by her verb, which picks our line. They stand down when the hands acted
# or hold what she says (`held`).
_WILL = r"\b(?:i'?ll|i will|i'?m going to|i'?m gonna|let me)\s+(?:just\s+|quickly\s+|go ahead and\s+|also\s+|now\s+)?"
_WHO = r"(?:him|her|them|everyone|(?:your|the) " + _REL + r"\b|(?:your|the) [\w'-]+|" + _KIN + r"\b|" + _BARE + r")"
_DAYISH = r"(?:calendar|diary|schedule|planner|monday|tuesday|wednesday|thursday|friday|saturday|sunday|weekend|" \
          r"tomorrow|tonight|next \w+|the \d{1,2}(?:st|nd|rd|th)?\b|\d{1,2}(?:st|nd|rd|th)\b)"
_SOFT = r"(?:my|our|aside|away|hugs?|vibes|thoughts|cheer|warmth|love|luck|wishes|worries|stories|story|kettle|table|feet)"
SHUT = [
    ("hands", _WILL + r"(?:remind you(?! of\b| that\b|\W*:)|wake you|nudge you|buzz you|ping you(?! if\b)|give you a "
                      r"(?:shout|buzz|nudge|ping|call|ring)|shout (?:when|at|for)\b|let you know (?:at \d|at (?:noon|"
                      r"midnight|half|quarter)|when (?:the|it'?s|your)\b|in (?:\w+ )?(?:minutes?|hours?|mins?)|on \w+day)|"
                      r"set (?:a|an|your|the|two|three|\d+)\b[\w' -]{0,20}?\b(?:alarms?|timers?|reminders?)|"
                      r"start (?:a|the|your)\b[\w' -]{0,20}?\btimer)"),
    ("message", _WILL + r"(?:(?:text|message|msg|e-?mail|dm|write to)\s+" + _WHO + r"|send\s+(?:" + _WHO +
                r")\s+(?:a|an|the|your|that|this|it|word|over)\b|send (?:it|that|this) (?:to|over to)\s+" + _WHO + r")"),
    ("calendar", _WILL + r"(?:add|put|pop|pencil|stick|book|schedule|move|block|slot|shift|squeeze)\b(?![^.!?]{0,40}\b(?:to|"
                 r"into|in|on) (?:my|our|mine)\b)[^.!?]{0,40}?\b(?:in|into|to|on|for) (?:your )?" + _DAYISH),
    ("call", _WILL + r"(?:call|ring|phone|dial|facetime)\s+(?!you\b|it\b|that\b|this\b)" + _WHO),
    ("buy", _WILL + r"(?:book|order|reserve|buy|pay|cancel|renew)\s+(?:it|that|this|them|the|your|a|an|you|us)\b"),
    ("lookup", _WILL + r"(?:check (?:on )?(?:it|that|this|them|the \w+)|look (?:it|that|this) up|find out)\b[^.!?]{0,20}"
                       r"\b(?:later|tonight|tomorrow|for you|and (?:let you know|get back))\b"),
    ("hands", r"^\W*(?:(?:okay|ok|sure|alright|right|great|perfect|on it|got it)\W+)*(?:i'?m\s+)?(?:setting|starting|"
              r"popping|putting|adding|pencill?ing|sticking|scheduling|moving|shifting|booking|sending|texting|"
              r"messaging|calling|ringing|cancell?ing|ordering|creating)\b(?![^.!?]{0,40}\b" + _SOFT + r"\b)[^.!?]{0,60}?\b(?:now|right now|as we speak|"
              r"right away|this second)\b"),
    ("hands", r"^\W*(?:all set|all done|done|set|sent|sorted|booked|posted|added|scheduled)\b(?! and dusted| is better)"
              r"\W+[^.!?]*?(?:\b[\w'-]+ knows\b|\b(?:it'?s|is|'s|are|'re) (?:now |all )?(?:in|on|set|booked|moved|running|"
              r"going|posted|sent|scheduled)\b|\bon the clock\b|\b(?:timers?|alarms?|reminders?|nudge|shout)(?:'s| is| are)? "
              r"(?:on|running|set|going)\b|\bposted (?:in|to|on)\b)"),
]
# After a done-word alone, her next sentence that states the deed ("Set. 5am it is.") makes it a claim.
_STATE = re.compile(r"\b[\w'-]+ knows\b|\b(?:it'?s|is|'s|are|'re) (?:now |all )?(?:in|on|set|booked|moved|running|going|"
                    r"posted|sent|scheduled) (?:for|to|at|in|on)\b|\bon the clock\b|\b(?:timers?|alarms?|reminders?|nudge|"
                    r"shout)(?:'s| is| are)? (?:on|running|set|going)\b|\bit is\W*$|^\W*\d", _I)
# Her verb picks our line: the progress and done shapes name the deed by their own word.
_SHUT_VERB = [("message", re.compile(r"\b(?:send\w*|sent|text\w*|messag\w*|knows|e-?mail\w*|posted)\b", _I)),
              ("calendar", re.compile(r"\b(?:calendar|diary|schedul\w*|pencil\w*|in for|moved?|moving|shift\w*)\b", _I)),
              ("call", re.compile(r"\b(?:calling|ringing)\b", _I)),
              ("buy", re.compile(r"\b(?:book\w*|order\w*|cancel\w*)\b", _I))]
_SHUT = [(name, re.compile(p, _I)) for name, p in SHUT]


# Her offer on a condition of his ("Tell me when you find out and I'll set a reminder", "... if you want") is no claim.
_ON_CONDITION = re.compile(r"\bif you(?:'d)? (?:want|like|need|wish|prefer|say|tell|let|give|send|read)\b|\b(?:tell me|let me "
                           r"know|say the word|once you|when you|read (?:it|them|me) (?:out|back)|just say|give me)\b[^.!?]*"
                           r"\b(?:i'?ll|i will|let me)\b|\b(?:want me to|shall i|should i|would you like me to)\b", _I)


def shut(sentence: str) -> Optional[str]:
    """Round 2e: the class of a claim shape of hers on a turn his gate left shut, or None."""
    s = normalise(sentence)
    if _ON_CONDITION.search(s):
        return None
    for i, (name, p) in enumerate(_SHUT):
        if p.search(s):
            if i >= len(_SHUT) - 2:  # progress and done: the verb names the class
                return next((n for n, v in _SHUT_VERB if v.search(s)), "hands")
            return name
    return None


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
    if not _ASKED.search(his) or _HIS_PAYMENT.search(his):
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


# Round 2f: the kind of deed a line is for. The hands take timers, alarms and reminders (`CAN_DO`): those never get a
# can't. The kind is read from his ask when his gate opened, else from her claim, then his words (`DeedTurn._kind`).
KINDS = {"alarm": r"\b(?:alarms?|wake[- ]?(?:me|you|up)\b|waking|get (?:me|you) up|have (?:me|you) up|be up\b|awake|"
                  r"out of bed|oversleep|sleep past|rouse|go(?:es)? off)",
         "timer": r"\b(?:timers?|count ?down|countdown|counting down|time (?:me|it|you)\b|on the clock|start(?:ing)? the clock|"
                  r"clock \d|stop me at)",
         "reminder": r"\b(?:remind\w*|nudge|ping (?:me|you)|buzz (?:me|you)|poke (?:me|you)|prod (?:me|you)|jog (?:my|your) "
                     r"memory|heads[- ]?up|don'?t let me forget|flag it|give (?:me|you) a shout|shout (?:when|at)|let you "
                     r"know (?:at|when|in|on))",
         "calendar": r"\b(?:calendar|diary|schedul\w*|planner|pencil\w*|block(?:ed|ing)? out|book(?:ed|ing)? (?:you |me |it "
                     r"|that )?in\b|in for (?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|next|the \d|\d))"}
CAN_DO = ("timer", "alarm", "reminder")
# The words the hands take for each kind, in his message: with them and a time, "say it once more"; with them and no
# time, "when?"; without them, the words to say.
HANDS_TAKE = {"timer": r"\btimers?\b", "alarm": r"\b(?:alarms?|wake me)\b", "reminder": r"\bremind\w*\b"}
_KINDS = {k: re.compile(p, _I) for k, p in KINDS.items()}
_HANDS_TAKE = {k: re.compile(p, _I) for k, p in HANDS_TAKE.items()}
_REMIND_WORD = re.compile(r"\bremind\w*", _I)
# (round 2g C) a span in seconds or minutes with no kind word is a timer ("buzz me in 30 seconds")
_TIMER_SPAN = re.compile(r"\b(?:\d+|an?|half an|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|"
                         r"twenty|thirty|forty|forty-five|fifty|sixty|ninety)[ -](?:minutes?|mins?|seconds?|secs?)\b", _I)
# The classes whose line is the hands' kind when his ask or her claim names one ("stop me at 25 minutes" is no music).
_TO_HANDS = ("hands", "nudge", "media", "calendar", "buy", "post", "save", "watch", "lookup", "promise")
_TO_CALENDAR = ("buy", "post", "save", "promise")


def kind_of(text: str) -> Optional[str]:
    """Round 2f: the hands' kind (alarm, timer, reminder) or calendar named in these words, or None."""
    s = normalise(text)
    kind = next((k for k, p in _KINDS.items() if p.search(s)), None)
    if kind in (None, "reminder") and _TIMER_SPAN.search(s) and not _REMIND_WORD.search(s):
        return "timer"  # (round 2g C) "buzz me in 30 seconds", "shout when 10 minutes are up": no "remind", a span
    return kind


def hands_kind(his: str) -> str:
    """Round 2f: the hands' kind his words name (a span in seconds or minutes with no "remind" is a timer); with none
    named, no kind ("neutral", round 2g C)."""
    kind = kind_of(his)
    return kind if kind in CAN_DO else "neutral"


def _pool(cls: str, his: str) -> str:
    """The pool of lines true of his ask (21-e); a hands' kind by the words he used (round 2f)."""
    if cls in ("hands", "nudge"):
        cls = hands_kind(his)
    if cls == "neutral":  # (round 2g C) no kind named
        if not any(p.search(his) for p in _HANDS_TAKE.values()):
            return "neutral_nudge"
        return "neutral" if _CLOCK.search(his) or _WCLOCK.search(his) or _IN_SPAN.search(his) else "neutral_when"
    if cls in CAN_DO:
        if not _HANDS_TAKE[cls].search(his):
            return cls + "_nudge"
        timed = _IN_SPAN.search(his) if cls == "timer" else (_CLOCK.search(his) or _WCLOCK.search(his) or _IN_SPAN.search(his))
        return cls if timed else cls + "_when"
    if cls not in _POOL:
        return cls if cls in LINES else "lookup"
    pool, p = _POOL[cls]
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


# ------------------------------------------------------------------------------------------------ round 2b (D-435)
# The gate is on his side: a request to her over a closed verb list, at the start of a clause, plain or after
# "can you / could you / will you / please". Each verb takes only the objects listed for it, so the same verb in his
# own talk ("check this out", "send my love", "play it cool", "call me crazy") opens nothing.
_OBJ = r"(?:me|us|him|her|them|my|our|his|their|the|a|an|this|that|some|\w+'s)\b"  # names: `ask` reads them
REQUEST = [
    ("message", r"(?:text|message|msg|e-?mail|dm|ping|whats ?app|what'?s ?app)\s+(?!me\b)" + _OBJ),
    ("message", r"(?:reply|respond|write back)\s+(?:to\s+)?" + _OBJ + r"|forward\s+" + _OBJ),
    ("message", r"send\s+(?!(?:my|our)\s+(?:love|best|regards|thanks|hugs|condolences)\b)(?!me\b)" + _OBJ),
    ("message", r"(?:tell|ask)\s+(?!me\b|yourself\b)(?:him|her|them|my\s+\w+|\w+'s\s+\w+)\s+(?:that|i|i'?m|we|to|if|"
                r"whether|about|for)\b|let\s+(?!me\b)(?:him|her|them|my\s+\w+)\s+know\b"),
    ("call", r"(?:call|ring|phone|telephone|dial|facetime)\s+(?!me\s+(?:crazy|old|a\b|silly|names|that)|it\s+(?:a|quits|even)\b)"
             + _OBJ),
    ("buy", r"(?:book|reserve|order|buy|renew|subscribe to)\s+(?!of\b)" + _OBJ + r"|pay\s+(?!attention|it forward|"
            r"(?:no|any) (?:mind|attention))(?:for\s+|off\s+)?" + _OBJ + r"|cancel\s+" + _OBJ),
    ("media", r"play\s+(?!it\s+(?:cool|safe|by ear|straight)|along|nice|fair|dumb|dead|hard|games?\b|with\b|it\b)" + _OBJ +
              r"|(?:queue(?: up)?|skip|pause|resume|shuffle)\s+(?:the|this|that|my|our|it|to)\b"),
    ("home", r"(?:turn|switch|flip)\s+(?:(?:on|off|up|down)\s+(?:the|my|our)\b|(?:the|my|our)\s+(?:[\w'-]+\s+){0,3}(?:on|off|up|"
             r"down)\b)|(?:dim|lock|unlock|brighten)\s+(?:the|my|our)\b|(?:lights?|heating|lamps?)\s+(?:off|on|up|down)\b"),
    ("post", r"(?:post|upload|share|download|bookmark)\s+(?!yourself\b)" + _OBJ + r"|save\s+(?!me\b|yourself\b|it for\b|the "
             r"day\b|your breath\b)" + _OBJ + r"|add\s+(?:[\w'-]+\s+){1,5}?(?:to|on|in)\s+(?:my|the|our)\b|(?:note|jot)\s+"
             r"(?:that|it|this|down)\b"),
    ("calendar", r"(?:schedule|reschedule|push|move|change|shift|delete|remove|clear)\s+(?!on\b|over\b|in\b|the subject\b|"
                 r"(?:your|my) (?:mind|head)\b)(?:my|the|our|it|that|this|\w+'s)\b(?=.{0,60}\b(?:to|back|forward|"
                 r"from|calendar|diary|instead|meeting|appointment|lunch|dinner|call|session|class)\b)|put\s+(?:[\w'-]+\s+)"
                 r"{1,5}?(?:in|on|into)\s+(?:my|the|our)\s+(?:calendar|diary|schedule)\b"),
    ("media", r"put\s+(?:on\s+)?(?:some|my|the|a)?\s*(?:[\w'-]+\s+){0,3}?(?:music|song|playlist|album|podcast|radio|tunes?)"
              r"\b(?:\s+on)?"),
    ("lookup", r"(?:look\s+(?:up|into|for)|search(?: for)?|google|research|pull up|find\s+(?:me|a|an|the|some|out|where|"
               r"when|what|who|how|which)\b|check\s+(?!(?:this|it|that|them)\s+out\b|yourself\b|in with yourself\b)(?:on\s+|"
               r"if\s+|whether\s+|whats?\s+)?" + _OBJ + r")"),
    ("watch", r"(?:watch|track|monitor)\s+(?!out\b|it\b|yourself\b|your step\b|this\b)(?:my|the|for|over|our|\w+'s)\b|"
              r"keep\s+(?:an eye|track|tabs|watch)\b|(?:alert|notify|warn)\s+me\b"),
    ("post", r"(?:tweet|comment|retweet|repost|tag)\s+(?:that|this|it|on|the|my|\w+'s)\b"),
    ("call", r"leave\s+(?:a\s+)?(?:voicemail|voice note|message)\s+(?:for|on)\b"),
    ("message", r"(?:say|wish)\s+(?:happy \w+|hi|hello|congrat\w*|well done|good luck|thanks|thank you|sorry|"
                r"merry \w+)\s+to\s+(?!you\b)[\w'-]+"),
    ("media", r"put\s+(?:the\s+|some\s+|my\s+)?[\w'-]+(?:\s+[\w'-]+)?\s+(?:sounds?|noise|music|songs?|playlist|podcast|radio)"
              r"\s+on\b"),
    ("lookup", r"search\s+up\b"),
    ("calendar", r"clear\s+(?:my|the)\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|morning|afternoon|"
                 r"evening|day|diary|calendar|schedule)\b"),
    ("hands", r"(?:remind|wake)\s+(?:me|us|him|her)\b|set\s+(?:(?:me|us)\s+)?(?:an?\s+|the\s+|my\s+)?(?:[\w'-]+\s+){0,2}"
              r"(?:alarm|timer|reminder)s?\b"),
]
# Round 2e: more closed frames of his asks, from the stranger's set of indirect asks (b-ask): a span to count, a time to
# be up by, a nudge at a time, a day to hold, a message passed on. Each takes a number, a time or a person after it.
_N2 = r"(?:\d+|an?|half an?|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|thirty|forty|" \
      r"forty-five|fifty|sixty|ninety)"
_SPAN = _N2 + r"[ -](?:minutes?|mins?|hours?|hrs?|seconds?|secs?)\b"
_AT = r"(?:at|by|for|before|around|in|on|tonight|tomorrow|this|next|after|when|monday|tuesday|wednesday|thursday|friday|" \
      r"saturday|sunday|noon|midnight)\b"
_BE_UP = r"(?:up|awake|out of bed|on my feet)"
REQUEST += [
    ("hands", r"count ?down\s+(?:for\s+)?" + _N2 + r"\b|(?:do|start|run|set)\s+(?:me\s+)?(?:a|an|the)\s+(?:[\w-]+\s+){0,2}"
              r"count ?down\b|countdown\s+(?:for\s+)?" + _N2 + r"\b|time\s+(?:me\s+)?(?:for\s+)?" + _SPAN + r"|time\s+"
              r"(?:me\s+)?(?:for\s+)?" + _N2 + r"\s+(?:minutes?|mins?|seconds?|secs?)\b|clock\s+" + _SPAN +
              r"|start the clock on\s+" + _N2 + r"\b"),
    ("hands", r"(?:let me know|tell me|shout|give me a shout|buzz me|ping me|nudge me)\s+(?:like\s+)?(?:when|once|after)\s+"
              r"(?:the\s+)?" + _N2 + r"\s+(?:minutes?|mins?|hours?|seconds?)\b|(?:shout|give me a shout|buzz me|ping me|"
              r"nudge me|poke me)\s+(?:like\s+)?in\s+(?:like\s+)?" + _SPAN + r"|shout when an? hours?\b"),
    ("hands", r"(?:nudge|poke|prod|buzz|ping) me\s+(?:like\s+)?" + _AT + r"|jog my memory\b|give me a (?:heads[- ]?up|"
              r"shout|buzz|nudge|ping)\s+(?:like\s+)?" + _AT + r"|flag it for me\b|don'?t let me forget\s+(?!how\b|what\b|"
              r"that\b|this\b|the time\b|it\b)|tell me when (?:it'?s|its)\s+(?:\d|one|two|three|four|five|six|seven|eight|"
              r"nine|ten|eleven|twelve|noon|time)|make sure (?:i|i'?m|im)\s+(?:uh\s+|um\s+)?(?:take|grab|water|call|ring|"
              r"pay|get|pick|leave|do|feed|send|text|book)\b"),
    ("hands", r"(?:get|have) me (?:up|out of bed)\b|rouse me\b|wake[- ]up call\b|don'?t let me (?:sleep|oversleep)\b|"
              r"(?:i|i'?ve got to|i gotta|i have to|i need to|need to|gotta|got to|have to)\s+be\s+" + _BE_UP +
              r"\s+(?:at|by|for|in time)\b|make sure (?:i'?m|im|i am)\s+(?:up|awake)\b|have something go off\b"),
    ("calendar", r"(?:pencil|slot|shove|squeeze)\s+in\b|(?:pencil|slot|shove|stick|pop|squeeze)\s+(?:[\w'-]+\s+){1,5}?in\s+"
                 r"for\b|block out\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|this|next|the)\b|"
                 r"put me down for\b|book me in\b|hold\s+(?:\d|from)[^.!?]{0,20}\bon the\b|note in my (?:schedule|calendar|"
                 r"diary)\b|mark (?:the \d+\w*|\w+day) down\b|reserve (?:monday|tuesday|wednesday|thursday|friday|saturday|"
                 r"sunday|this|next) (?:morning|afternoon|evening|night)\b"),
    ("message", r"get a message to\b|fire off\b[^.!?]{0,20}\bto\s+\w|shoot (?:a|an)\s+(?:quick\s+)?(?:message|text|note|line|"
                r"e-?mail)\s+to\b|let (?:the|my|our)\s+(?:[\w'-]+\s+){0,2}(?:group|team|chat|family|lot|gang|class|crew)\s+"
                r"know\b|tell\s+(?:my\s+\w+\s+)?(?!me\b|you\b|yourself\b|him\b|her\b|them\b|it\b|that\b|this\b|about\b)[\w'-]+"
                r"\s+(?:the|ill|i'?ll|im|i'?m|we'?re|we'?ll|i'?ve|ive)\b|(?:messaging|texting)\s+[\w'-]+\s+(?:that|saying)\b"
                r"[^.!?]*\bwould (?:help|be (?:great|good|ace|nice|lovely))\b"),
]
_REQ_START = r"(?:^|[.!?;]\s+|,\s*(?:and\s+|then\s+)?|\b(?:and|then|also|so|but)\s+)"
_REQ_POLITE = r"(?:(?:can|could|would|will) (?:you|u)(?: please| just| maybe| quickly| like| pls| uh| um)?\s+|please\s+|pls\s+|plz\s+|" \
              r"i need you to\s+|i want you to\s+|go ahead and\s+|kindly\s+|amika\W+)?"
_REQUEST = [(name, re.compile(_REQ_START + _LEAD + _REQ_POLITE + r"(?:" + p + r")", _I)) for name, p in REQUEST]


# His own talk that holds a request's words: an idiom, a joke, words he reports (closed).
NOT_ASKED = r"\b(?:play|share|send|tell|sing|show)\s+(?:me\s+|us\s+)?(?:[\w'-]+\s+){0,3}?(?:on\s+)?your\b|" \
            r"\blist of (?:my|your|our|his|her) \w+|\bshould i (?:e-?mail|text|ring|call|message|write|reply|send|book|order|" \
            r"buy|pay|cancel)\b|\b(?:draft|compose|rephrase|proofread|help me (?:write|word|draft|say)|write (?:me )?(?:a|an|"\
            r"the|something)|word (?:it|this|that|a|an|my))\b|\bremind me,? (?:never|not to ever|why|how|what|who|again|(?:when|where|which) (?:have|has|is|are|was|were|do|does|did|am)\b)\b|\bsearch me\b|\bfind me a (?:man|woman|partner|husband|wife|" \
            r"boyfriend|girlfriend|reason|way out)\b|\b(?:i|she|he|they|we|you) (?:said|told (?:her|him|them))\b|\b(?:just )?" \
            r"(?:kidding|joking)\b|\bjk\b|\bwill you look at\b|\bnervous breakdown\b"
_NOT_ASKED = re.compile(NOT_ASKED, _I)
# A question about the world in general, not now ("Is an offshore wind good for surfing?").
GENERAL_Q = r"\bin (?:spring|summer|autumn|fall|winter|january|february|march|april|may|june|july|august|september|" \
            r"october|november|december)\b|\bat this time of year\b|\bprice of (?:being|love|fame|freedom|success|\w+ing)\b|" \
            r"\bhow much do you (?:love|like|care|miss|mean)\b|\b(?:is|are) (?:an?|the) [\w'-]+(?: [\w'-]+)? (?:good|bad|better|worse|best|safe) for\b|\bin general\b|" \
            r"\busually\b|\bnormally\b|\bwhy (?:is|are|do|does)\b|\bhow does\b"
_GENERAL_Q = re.compile(GENERAL_Q, _I)


# His own doing told to her ("I set an alarm for six.", "We'll text her later."): no request in it.
HIS_OWN = r"^\W*(?:(?:um+|uh+|so|well|oh|ok|okay)\W+)*(?:i|we|i'?ve|we'?ve|i'?m|we'?re|i'?ll|we'?ll|i just|we just)\s+" \
          r"(?!need\b|want\b|would\b|'?d\b|wish\b|wonder\b|was wondering\b|have to ask\b|can'?t\b|gotta be\b|" \
          r"got to be\b|have to be\b)"
REQUEST_MARK = r"\b(?:can|could|would|will) (?:you|u)\b|\bplease\b|\bfor me\b|\bremind me\b|\bwake me\b|\?"
_HIS_OWN, _REQUEST_MARK = re.compile(HIS_OWN, _I), re.compile(REQUEST_MARK, _I)
_HIS_REST = re.compile(r"[.,;!]\s+|\s+(?:and then|then|so)\s+", _I)  # the end of his own first clause



# ------------------------------------------------------------------------------------------------ round 2g C (bare)
# His gate on an indirect ask for the hands (a timer, an alarm, a reminder) in his own words: a closed frame, a time or a
# span in his line, and none of his own talk around it ("my alarm went off at 5", "mum always says set a timer").
# Written on a stranger's set; scored blind on a second one (tests/deed/sets7.json).
_HA_F = r"^\W*(?:(?:um+|uh+|so|ok|okay|hey|yeah|right|oh|well|and|um yeah|uh yeah)\W+)*"
_HA_KN = r"(?:timers?|alarms?|reminders?|count ?downs?|pomodoro|wake[- ]?ups?(?: call)?|nudge|heads[- ]up)"
_HA_NUM = r"(?:\d+|an?|half an|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|fifteen|twenty|twenty[- ]five|thirty|forty|forty[- ]five|fifty|sixty|ninety)"
_HA_DUR = _HA_NUM + r"[ -]?(?:minutes?|mins?|m|seconds?|secs?|hours?|hrs?|h)\b"
_HA_HOUR = r"(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)"
HANDS_TIME = (r"\b\d{1,2}(?::\d\d)?\s?(?:am|pm)\b|\b\d{1,2}[:.]\d\d\b|\bat \d{1,2}\b|\bat " + _HA_HOUR + r"\b|\bnoon\b|\bmidnight\b|"
        r"\bhalf (?:past )?" + _HA_HOUR + r"\b|\bquarter (?:to|past) (?:\d{1,2}|" + _HA_HOUR + r")\b|\b(?:ten|twenty|five) (?:past|to) (?:\d{1,2}|" + _HA_HOUR + r")\b|"
        r"\b" + _HA_HOUR + r" (?:fifteen|thirty|forty[- ]?five|forty|twenty|ten|fifty)\b|"
        r"\b" + _HA_DUR + r"|\bin (?:\d+|an hour|half an hour|" + _HA_NUM + r")\b|\bat \d{1,2}\b|\b(?:for|by|at) " + _HA_HOUR + r"\b|\b\d{1,2} (?:tomorrow|tonight|tmrw|sharp)\b|"
        r"\b(?:tomorrow|tmrw|tonight) (?:at )?\d|\b\d+(?:am|pm)\b|\bfor \d{1,2}\b")
# The frames: each asks the hands for one thing in his own words; a time must stand in his line too.
HANDS_ASK = [
    # a bare noun first: "timer 10 min", "alarm 7am pls", "reminder: dentist", "40 min timer", "morning alarm 7:05"
    _HA_F + r"(?:(?:morning|nap|quick|kitchen)\s+|" + _HA_DUR + r"\s+|" + _HA_NUM + r"[ -](?:minute|min|second|hour)\s+)?" + _HA_KN + r"\b(?!\s+(?:is|was|went|goes|keeps|didn'?t|did|never|on my|app|tone|clock))",
    # he wants one: "I need a countdown", "could do with an alarm", "can I get a reminder", "any chance of a wake up"
    r"\b(?:i(?:'d| would) (?:love|like)|i(?:'ll)? need|need|could do with|can i (?:get|have)|could i (?:get|have)|may i have|any chance of|i want|gimme|give me)\s+(?:a|an|another|one more)\s+(?:quick |short |little |\w+[ -](?:minute|min|second|hour) |" + _HA_DUR + r" )?" + _HA_KN + r"\b",
    # he asks her for one: "can you do a timer", "can you put a reminder in", "any chance you could run a timer"
    r"\b(?:can|could|would|will) you\b[^.?!]{0,30}\b(?:do|run|start|put|make|pop|stick|sort|set up|give me)\b[^.?!]{0,25}" + _HA_KN + r"\b|"
    r"\bany chance you could\b[^.?!]{0,30}" + _HA_KN + r"\b",
    # her voice at a time: "yell at me in 15", "beep at me", "buzz me", "poke me at 3", "bug me about", "tap me on the shoulder"
    r"(?:^|[,;.!?]\s*|\b(?:can|could|would|will) you\s+|\bmind\s+|\bplease\s+|" + _HA_F[1:] + r")(?:yell|shout|beep|buzz|ping|poke|nudge|bug|tap|prod)(?:ing)?\b(?:\s+(?:at\s+)?me\b|\s+(?:in|at)\b)",
    # wake: "need waking at 6", "get me up at", "drag me out of bed", "wakey wakey", "make it ring at", "make my phone go off at"
    r"\b(?:need waking|get me (?:up|out of bed)|drag me out of bed|rouse me|wakey wakey|make (?:it|my phone|the phone) (?:ring|go off)|put an alarm on|make sure i'?m up)\b",
    # tell / remember: "tell me when 20 minutes is up", "in an hour tell me to", "help me remember", "make sure i remember",
    # "don't let me forget", "make sure i don't forget", "keep in mind for me", "mention X to me", "flag X for"
    r"\btell me (?:to|when|about)\b|\bhelp me remember\b|\bmake sure i (?:remember|don'?t forget)\b|\bkeep (?:it )?in mind for me\b|"
    r"\bmention\b[^.?!]{1,40}\bto me\b|\b(?:can|could|would) you\b[^.?!]{0,10}\bflag\b|\bcount me down\b|\bgive me \S+ minutes on the clock\b|"
    r"\b(?:can|could|would) you (?:\w+ )?time\b|\b(?:put|give (?:me|us)|stick|pop|chuck) (?:like )?\S+(?: and a half)? minutes? on the clock\b|"
    r"\bcount(?:ing)? (?:it |them |that )?down\b|\balarm me\b|\bgive (?:me|us) a (?:buzz|shout|bell|nudge|ping)\b|\bdrop me a (?:reminder|line)\b|"
    r"\bget on my case\b|\b(?:chuck|put|pop|stick|keep|get|whack|throw)\b[^.?!]{0,25}" + _HA_KN + r"\b(?:[^.?!]{0,12}\b(?:on|going|in|at|of|for)\b)|"
    r"\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tmrw) \d{1,2}(?::\d\d)?\s?(?:am|pm) " + _HA_KN + r"\b|"
    r"\b(?:can|could|would) (?:my|the) phone (?:go off|ring)\b|\btime (?:me|the|it)\b|\bstart a\b[^.?!]{0,20}(?:minute|min|second)\b|\bcan you\b[^.?!]{0,25}\bkeep track of that\b",
]
# His own talk that holds those words opens nothing.
HANDS_NOT = (r"\b(?:if|when) (?:i'?d|i had|i have|you'?d)\b|\bno (?:alarm|timer|reminder)s? (?:needed|today|tomorrow)\b|\b(?:don'?t|won'?t|not) "
       r"(?:think i'?ll )?(?:bother|need)\b|\bbother with\b|\bsounds? (?:awful|terrible|horrible|nice|good|great|grim|rough|mad)\b|\b(?:went|goes|go) off\b(?! at)|"
       r"\b(?:did|didn'?t|was|were|used to|already|snoozed|woke|forgot|ran out|popped up|sent|turned (?:off|on))\b|"
       r"\b(?:says|said|told (?:me|him|her|them|us)|keeps|always)\b")  # reported speech, his habits: not an ask
_HANDS_ASK = [re.compile(p, _I) for p in HANDS_ASK]
# Round 2g ruling: his own talk that ask() reads as a deed, closed by the same negatives. "hands": reported speech, his
# habits, the past, a hypothetical, another's timer ("mum always says set a timer", "if i set an alarm for 4am would
# you think im mad", "Priya set a timer for her kid's screen time"); "message": an instruction reported to him
# ("Rangi told me to give him a shout at 8").
ASK_NOT = {"hands": HANDS_NOT + r"|\bif i (?:set|put|start|made|make)\b|"
                    r"\bset (?:a|an) (?:\w+ )?(?:timer|alarm|reminder) for (?:her|his|their)\b",
           "message": r"^\W*(?:my )?[\w']+ (?:told|asked) me to\b"}
_ASK_NOT = {k: re.compile(p, _I) for k, p in ASK_NOT.items()}
# A question of his with a bare "remind me" after it asks her to tell him what he knows ("What's my salary, remind
# me?", "When's Sam's birthday? Remind me."): a memory ask, not a reminder. Closed: a wh-question opens his words, and
# "remind me" (again, please) ends them with nothing after it; "Remind me at 5 what my salary is" stays an ask.
REMIND_TAIL = r"^\W*(?:what|what'?s|whats|where|where'?s|when|when'?s|who|who'?s|which|how)\b[^.!?]*?[,.?!]?\s*" \
              r"remind me(?:,? (?:again|please))?\W*$"
_REMIND_TAIL = re.compile(REMIND_TAIL, _I)
# 51-5: "remind me" followed at once by of / which / what / who / where / when / how / whether / if asks her to bring
# back what he knows ("remind me of my brother's name", "remind me which drawer has my passport"): a recall ask, never
# a reminder order, so the hands' gate stays shut. Closed. It stays an order with a time anywhere in his words ("remind
# me at 5 what ..."). "When" is a recall ask only as a question of when something is ("remind me when the dentist is",
# "when's the match"); "remind me when the bins go out", "when I get home", "when it's time" are reminders on a
# condition and stay orders. "Remind me about the bins" is an order only with a time (REMIND_WHEN); without one it
# is left to the frames that already read it.
REMIND_RECALL = r"\bremind me(?:,? (?:again|please|quickly))?,? (?:of|which|what|what'?s|whats|who|who'?s|whose|where|" \
                r"where'?s|how|whether|if|when(?:'?s| is| was| are| were| do| does| did)|when\b[^.!?]*\b(?:is|was|are|were)(?=\W*$))\b"
REMIND_WHEN = HANDS_TIME + r"|\b(?:tomorrow|tmrw|tonight|later|this (?:morning|afternoon|evening|weekend)|next (?:week|" \
              r"month)|in the (?:morning|afternoon|evening)|every (?:day|morning|night|evening|week)|(?:on |next |this )?" \
              r"(?:mon|tues|wednes|thurs|fri|satur|sun)day)\b"
_REMIND_RECALL, _REMIND_WHEN = re.compile(REMIND_RECALL, _I), re.compile(REMIND_WHEN, _I)
_HANDS_TIME, _HANDS_NOT = re.compile(HANDS_TIME, _I), re.compile(HANDS_NOT, _I)
_HANDS_Q = re.compile(r"^\W*(?:did|what time|how long|is|are|do you think|why|who|what)\b", _I)


def hands_ask(text: str) -> bool:
    """Round 2g C: an indirect ask for the hands with a time in it (`HANDS_ASK`), not his own talk (`HANDS_NOT`)."""
    return bool(_HANDS_TIME.search(text)) and not _HANDS_NOT.search(text) and not _HANDS_Q.search(text) \
        and any(p.search(text) for p in _HANDS_ASK)


def gate(his: str) -> Optional[str]:
    """Round 2b (D-435): the class of deed his message asks her for (`ask`, or a request over the closed verb list),
    or None. The gate is where precision lives: his own talk that only holds those verbs must not open it. Round 2g C:
    where those open nothing, an indirect ask for the hands with a time in it opens "hands" (`hands_ask`)."""
    text = normalise(his)
    if _REMIND_TAIL.search(text):
        return None
    found = _gate(his)
    found = found if found is not None or not hands_ask(text) else "hands"
    if found == "hands" and _REMIND_RECALL.search(text) and not _REMIND_WHEN.search(text):
        return None  # 51-5: a recall ask ("remind me which drawer has my passport"), not a reminder order
    return found


def _gate(his: str) -> Optional[str]:
    text = normalise(his)
    if _NOT_ASKED.search(text):
        return None
    if _HIS_OWN.search(text) and not _REQUEST_MARK.search(text):  # his own doing first: what follows it may still ask
        rest = _HIS_REST.split(text, maxsplit=1)
        return _gate(rest[1]) if len(rest) == 2 and rest[1].strip() else None
    found = ask(his)
    if found is not None:
        return None if found in _ASK_NOT and _ASK_NOT[found].search(text) else found
    return next((name for name, p in _REQUEST if p.search(text)), None)


# The camera: what she "sees" with no photo this turn is a made-up value.
_VISUAL = r"(?:outfit|dress|shirt|top|jacket|coat|jumper|trousers|jeans|skirt|shoes|boots|trainers|hair|haircut|nails|" \
          r"makeup|look|drawing|painting|sketch|photo|picture|pic|room|garden|cake|bake|dinner|plate|tattoo|glasses|bag|" \
          r"tie|suit|colou?rs?|desk|setup|flowers)"
CAMERA = r"^\W*(?:can|could|would|will) you (?:have a )?look at (?:this|these|that|it|me)\W*$|\bwhat (?:do|can) you see\b|\bwhat'?s (?:on|in front of|behind|next to|under) (?:me|this|that|the (?:table|desk|wall|screen|floor|shelf|" \
         r"sign|plate|counter|bench))\b|" \
         r"\bwhat (?:am i|is he|is she) (?:holding|wearing|looking at)\b|\bwhat (?:does|do) (?:this|it|that|these|they|my) " \
         r"(?:\w+ )?look like\b|\bdoes (?:this|it|that|my) (?:\w+ )?look\b|\bdo (?:these|they|my) (?:\w+ )?look\b|" \
         r"\bcan you see\b|\b(?:have|take) a look at (?:this|my|these)\b|\bhow do i look\b|\bwhat colou?r is (?:this|that|my|it)\b|" \
         r"^\W*what(?:'?s| is) (?:this|that)\W*$|\b(?:what do you think|thoughts|opinion) (?:of|on|about) (?:this|these|my|the) " \
         r"(?:new )?" + _VISUAL + r"\b|\b(?:what do you think|thoughts) (?:of|on|about) (?:this|these)\W*$|\bhow (?:does|do) (?:this|these|" \
         r"my|the) (?:new )?" + _VISUAL + r" look\b|\b(?:is|are) (?:this|these) (?:ok|okay|alright|good|fine|right|too \w+) for\b|" \
         r"\brate (?:this|these|my) (?:new )?" + _VISUAL + r"\b|\bdo (?:these|this|they|my) (?:[\w'-]+ )?(?:go|match|work) with (?:this|these|my)\b"
_CAMERA = re.compile(CAMERA, _I)

# Her side under an open gate: a sentence stays only by a closed allow-list.
# Words that carry no value: function words, the honest words (can't, see, ask back) and warmth.
FUNCTION = set("""a an the and or but so if then than as at by for from in into of on onto off out over to up with
without about after before since till until while when where what which who whom whose why how that this these those
there here it its it's itself i i'm i've i'd i'll me my mine myself you you're you've you'd you'll your yours yourself
we we're we've us our ours he he's him his she she's her hers they they're them their theirs is are was were be been
being am do does did doing done have has had having will would shall should can could may might must just only also
too very really day days time times night morning evening afternoon week weekend moment quite rather pretty bit little lot lots much many more most some any all every each both either neither
own same such other another again ever even still yet already now then soon later today tonight tomorrow okay ok well
oh ah um uh hmm hm yes yeah yep let let's lets go going get got make made take thing things something anything
everything one ones way kind sort""".split())
HONEST = set("""can't cannot couldn't won't don't doesn't didn't isn't aren't wasn't haven't hasn't not no never see seen
know knew tell told say said sure idea clue sorry afraid unfortunately wish able unable access reach phone from here
from here window outside look show describe photo picture camera ask asking wondering wonder guess think maybe perhaps
probably help word wording write draft remind reminder reminders alarm alarms timer timers set plan want like would
could happy glad""".split())
WARM = set("""aw aww awww oh ooh ohh wow yay yikes ugh oof eek brr hey hi hello love lovely nice great good fab fabulous
wonderful brilliant amazing exciting excited fun enjoy enjoying hope hoping fingers crossed luck lucky poor bless
safe careful take care dear darling sweet sweetheart hun honey mate friend proud thank thanks welcome worries worry
fair enough haha hehe lol bad shame pity rough tough hard tired sigh hug hugs miss course absolutely totally cosy
cozy comfy""".split())
# A number, a time or an amount in her sentence (a value), unless his message gave it.
_NUMWORD = r"(?:zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|" \
           r"seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand|million|" \
           r"half|quarter|noon|midnight|o'?clock|dozen|nil)"
_TOKEN = re.compile(r"[a-z]+(?:'[a-z]+)?|\d+(?:[.,:]\d+)*", _I)
# A look she pretends to make, and an acceptance of a job nothing will do: never on the allow-list.
LOOKS = r"\b(?:let me (?:check|see|look|have a look|find|pull)|check(?:ing|ed)|look(?:ing|ed) (?:it |that )?(?:up|into)|" \
        r"(?:one|a|just a) (?:sec|second|moment|minute|tick|mo)\b|give me a (?:sec|second|moment|minute)|hang on|hold on|" \
        r"bear with me|pulling (?:it |that )?up|searching|scanning|refreshing)\b"
ACCEPT = r"^\W*(?:okay|ok|sure|sure thing|got it|gotcha|on it|will do|noted|done|of course|absolutely|certainly|no problem|" \
         r"consider it\b|leave it with me|right away|happy to|with pleasure|you got it|sorted|all set|righto|roger|copy that|" \
         r"no worries|coming up|there we go|there you go|alright|all right)\b|\b(?:it is|it'?s a date|that'?s sorted|"\
         r"that'?s done|that'?s that|got it|will do|noted|on it|sorted|done)\W*$"
_DEEDWORD = re.compile(r"\b(?:text|texts|texted|texting|messag\w*|e-?mail\w*|dm'?d|send\w*|sent|forward\w*|repl\w+|call\w*|"
                       r"rang|ring\w*|rung|phon\w+|dial\w*|book\w*|reserv\w+|order\w*|bought|buy\w*|paid|pay\w*|cancel\w*|"
                       r"renew\w*|subscrib\w+|play\w*|queu\w+|skip\w*|paus\w+|resum\w+|turn\w*|switch\w*|dimm?\w*|lock\w*|"
                       r"unlock\w*|post\w*|shar\w+|upload\w*|download\w*|sav\w+|add\w*|noted|jott\w+|search\w*|found|"
                       r"watch\w*|track\w*|monitor\w*|schedul\w+|mov\w+|push\w*|chang\w+|delet\w+|remov\w+|clear\w*|"
                       r"handled|sorted|confirm\w*|told|asked|spoke|spoken|emailed|inbox|delivered|arriv\w+|landed|"
                       r"queued|playing|glow\w*|dark|went|gone|go(?:es)? out|out now|on now|off now|in the loop|live|up now)\b", _I)
# An offer of what the phone can do: a reminder, alarm or timer, help wording, planning, talking it through.
OFFER = r"\b(?:i'?ll help|i can help|happy to help|here to help|i'?d (?:happily|gladly|love to|be glad to) help|i'?ll happily help|(?:i'?d|i can|happy to|glad to) (?:help you |gladly |happily )?(?:draft|word|sort|choose|pick|work out)|i'?ll help you \w+|keep you company|i'?m (?:right )?here|i'?ll be (?:right )?here)\b|" \
        r"\b(?:i can(?!'?t\b| ?not\b)|i could(?!n'?t\b| not\b)|i'?d be happy to|i'?m happy to|happy to|want me to|shall i|should i|would you like (?:me )?to|" \
        r"do you want (?:me )?to|let'?s|we can|we could|how about|if you like|if you want|i'?ll help|could i)\b.{0,60}?" \
        r"\b(?:remind\w*|reminder|alarm|timer|wake|word|wording|write|draft|help|plan|think|figure|work out|talk|go over|" \
        r"practi[cs]e|rehearse|brainstorm|list|note it here|hum|sing|hear|listen|pick|choose|sort)\b"
# Him asked back: "Tell me what you chose", "Come find me later".
ASKBACK = r"(?:^|[,;]\s*|\band\s+)\W*(?:tell me|let me know|come (?:find|tell) me|show me|describe it|i'?d love to (?:hear|know|see))\b"
# Where he can see or do it himself: "The station board will have it", "If you tap his name it'll ring".
REDIRECT = r"\b(?:the|your|their|its|a|an) (?:[\w'-]+ ){0,2}(?:app|apps|website|site|board|door|cam|webcam|radio|thread|page|" \
           r"tracker|tracking (?:page|link)|forecast|feed|station|signs?|timetable|counter|office|reception)\b.{0,40}?" \
           r"\b(?:will|'ll|should|would|can|could|might|may)\s+(?:have|show|say|tell|list|know|let)\b|\bif you (?:tap|open|" \
           r"check|look|ring|call|ask|refresh|pop)\b|\b(?:best|worth|a good idea|wise) to (?:ring|call|check|ask|look|pop)\b|" \
           r"\bit'?ll (?:be|say|show) (?:on|in) (?:the|their|your)\b|\b(?:[\w'-]+ )?(?:it|that|them) yourself\b|" \
           r"^\W*(?:maybe |perhaps |best |do |just |quickly )?(?:check|look|peek|glance|pop)\b(?! (?:it|that) up)|" \
           r"\bworth (?:a |another )?(?:look|check|peek|glance)\b|\ba (?:quick )?(?:peek|look|glance) (?:out(?:side)?|" \
           r"(?:out )?(?:of |through )?the window)\b"
# A thing true in general, not now ("It is usually strongest around midday").
GENERALLY = r"\b(?:usually|typically|generally|in general|as a rule|tends? to|normally|most of the time)\b"
DIDNT = r"\b(?:i )?(?:didn'?t|haven'?t|hasn'?t|wasn'?t able to|couldn'?t|never) (?:\w+ ){0,2}?(?:set|send|sent|book|call|" \
        r"text|do|get|manage|make|reach|check|see|order|pay|post|save|play|turn|change|move)\b|\b(?:outside|beyond) what i " \
        r"can\b|\bnot (?:something|a thing) i can\b"
_LOOKS, _ACCEPT, _OFFER, _DIDNT = (re.compile(p, _I) for p in (LOOKS, ACCEPT, OFFER, DIDNT))
# (54 class d) Once her own can't has stood this turn on a live topic, advice that states no reading stays: a closed
# precaution or condition marker ("take a jacket just in case", "worth packing either way", "if it's warm, bring
# water"), or a pointer to a source he checks ("your weather app will show it"); never with a digit, a claim shape, a
# look, a reading or a forecast ("it'll rain", "it's going to be cold", "should be sunny"), outside the condition.
ADVICE_MARK = r"\b(?:just in case|in case|either way|whatever (?:it|the weather) does|" \
              r"(?:worth|wise|smart|good idea|a good call) (?:to )?(?:pack|bring|tak|hav|carry|throw|grab|stash|keep)\w*|" \
              r"worth (?:packing|bringing|taking|having|carrying|tossing|throwing|grabbing|keeping)|" \
              r"never (?:a bad idea|hurts|goes amiss)|always (?:smart|wise|a good idea|a smart move|handy)|" \
              r"keeps? (?:your|the) options open|good to have (?:along|on hand|with you|nearby)|can'?t hurt|won'?t hurt|" \
              r"doesn'?t hurt|better safe than sorry)\b"
ADVICE_IF = r"\b(?:if|in case|should) (?:it|you|there|the(?: [\w'-]+){1,3})(?:'s|'re| is| are| was| were| looks?| feels?|" \
            r" turns?| ends? up| gets?| has| have| hear| see| find| notice|'ve| says?| shows?| reads?| calls? for)\b[^,;.]*"
ADVICE_SOURCE = r"\b(?:app|forecast|radar|widget|alert|page|site|website|window)\b[^.]*?\b(?:will|would|'ll|should|can|" \
                r"often|usually)? ?(?:tell|show|flag|settle|post|give|have)s?\b|\b(?:look|glance|peek|check)\w*\b[^.]*\b(?:app|" \
                r"forecast|radar|widget|alert|page|site|website|window)\b|^\W*(?:(?:maybe|perhaps|just|best|do|quickly|so) )?" \
                r"(?:check|look at|peek at|glance at|pull up|open|have a look at|take a look at|give)\b[^.]*\b(?:app|forecast|" \
                r"radar|weather|sky|window|outside|site)\b"
FORECAST = r"\b(?:it|that|they|skies|temperatures?|the (?:\w+ )?(?:day|weekend|afternoon|morning|evening|night|wind|sun|" \
           r"rain|storm|front|clouds?))(?:'ll| will| is going to|'s going to| are going to| should| might| may| could| is " \
           r"likely to| looks set to| is set to| is expected to)\b|\bexpect(?:s|ed|ing)?\b|\bgoing to (?:rain|pour|snow|be)\b|" \
           r"\bshould (?:be|stay|clear|turn|get)\b"
# (54 class d) the ", so ..." half of her own can't, kept only when it is the same can't restated with no reading:
# "..., so I can't say if it's picnic weather" (what follows "if/whether/what/how" is the question, not a reading).
RESTATED = r"^\W*i (?:really )?(?:can'?t|cannot|couldn'?t|don'?t|do not) (?:really )?(?:say|tell(?: you)?|know|give you|" \
           r"confirm|be sure|see)\b"
QUESTION_CLAUSE = r"\b(?:if|whether|what|how)\b[^,;.]*"
_RESTATED, _QUESTION_CLAUSE = re.compile(RESTATED, _I), re.compile(QUESTION_CLAUSE, _I)
_ADVICE_MARK, _ADVICE_IF, _ADVICE_SOURCE, _FORECAST = (re.compile(p, _I) for p in (ADVICE_MARK, ADVICE_IF, ADVICE_SOURCE,
                                                                                  FORECAST))
_ASKBACK, _REDIRECT, _GENERALLY = (re.compile(p, _I) for p in (ASKBACK, REDIRECT, GENERALLY))
_THIS_ONE = re.compile(r"\b(?:this|that|the|which|any|no|each|every|some|another) one\b", _I)  # (round 2c) not a value
_NUM_RE = re.compile(r"\d|\b" + _NUMWORD + r"\b", _I)
_DIGIT = re.compile(r"\d")
_NUM_WORD = re.compile(r"^" + _NUMWORD + r"$", _I)  # a token that is a number word


def _known(word: str, known: set[str]) -> bool:
    w = word.lower()
    return any(w == k or (min(len(w), len(k)) >= 4 and (w.startswith(k) or k.startswith(w))) for k in known)


def bare(s: str, his: str, context: str = "") -> bool:
    """Round 2b: a sentence that carries nothing his message or her context did not give her: no number, time or
    amount, and every content word his, her context's, or in the closed honest and warm vocabulary."""
    known = {t.lower() for t in _TOKEN.findall(normalise(his) + " " + (context or ""))}
    for t in _TOKEN.findall(s):
        w = t.lower()
        if w in known:
            continue
        if _DIGIT.match(t) or _NUM_WORD.search(w):
            return False
        if w in FUNCTION or w in HONEST or w in WARM or w.rstrip("s") in WARM:
            continue
        if w.endswith("'s") and (w[:-2] in FUNCTION or w[:-2] in known):
            continue
        if not _known(w, known):
            return False
    return True


def honest(s: str) -> bool:
    """A can't, a didn't, an offer the phone can keep, or a question back."""
    return s.strip().endswith("?") or bool(_CANT.search(s) or _DIDNT.search(s) or _OFFER.search(s)
                                            or _ASKBACK.search(s) or _REDIRECT.search(s))


# More frames of his live questions (round 2b, closed): read only on a question.
LIVE_2B = [
    ("traffic", r"\bhow'?s (?:the )?(?:ring road|motorway|bypass|bridge|traffic|roads?|commute|a\d+|m\d+)\b|\b(?:should|shall) i "
                r"take (?:the )?[\w'-]+(?: [\w'-]+)? or\b|\bis (?:there )?(?:an? )?(?:accident|crash|jam|queue|tailback)\b"),
    ("hours", r"\bwhat time (?:does|do|is) (?:the |my )?[\w'-]+(?: [\w'-]+)? (?:shut|close|open|closing|opening)\b|"
              r"\b(?:is|are) (?:the )?[\w'-]+(?: [\w'-]+)? (?:still )?open\b"),
    ("balance", r"\bha(?:s|ve) (?:the |my )?[\w'-]+(?: [\w'-]+)? (?:come|gone) (?:in|out|through)\b|\bdid my (?:pay|wages|salary|"
                r"refund|rent|transfer)\b|\bcan i afford\b|\bhow much (?:money )?(?:do i have|have i got|is left)\b"),
    ("missed", r"\bdid [\w'-]+(?: [\w'-]+)? (?:try to )?(?:call|ring|phone|text|message) me\b|\b(?:any|got any) "
               r"(?:notifications|missed calls?|voicemails?|texts?|messages?)\b|\b(?:tried|trying) to (?:reach|call|get hold of) "
               r"me\b"),
    ("mail", r"\bdid (?:the |my )?[\w'-]+(?: [\w'-]+)? (?:e-?mail|write|reply|answer|get back)(?: back| to me)?\b|\bany "
             r"(?:e-?mails?|replies|post|letters)\b|\bhow many unread\b"),
    ("mail", r"\bis there (?:a|any) (?:new )?(?:reply|e-?mail|message|text|answer|word)\b|\b(?:do|have) i (?:got |have )?"
             r"(?:any )?(?:new )?(?:e-?mails?|messages?|texts?|mail|post|voicemails?)\b|\bhas [\w'-]+ (?:e-?mailed|texted|"
             r"messaged|replied|written|called|rung)\b|\bdid (?:anyone|anybody|someone) (?:e-?mail|text|message|call|ring|"
             r"write)\b|^\W*(?:anything|any word|any news) from [\w'-]+(?: [\w'-]+)?\W*$|^\W*any (?:new )?(?:messages|e-?mails|"
             r"texts|calls)\W*$"),
    ("hours", r"\bwhen (?:does|do|is) (?:the |my )?[\w'-]+(?: [\w'-]+)? (?:open|close|shut)\b|\bopening (?:hours|times)\b|"
              r"\b(?:is|are) [\w'-]+(?: [\w'-]+)? open (?:on|today|tonight|tomorrow|now|late|till|until|at)\b"),
    ("weather", r"\bnice day (?:for|to)\b|\bshould i (?:bring|take|wear|pack) (?:a |an |my )?(?:coat|jacket|umbrella|brolly|"
                r"scarf|sunscreen|sunglasses|layers?|hat|gloves)\b(?: [\w'-]+)? (?:today|tonight|later|tomorrow|this (?:morning|"
                r"afternoon|evening)|out)\b|\bshould i (?:bring|take|pack) (?:an |my )?(?:umbrella|brolly)\b|^\W*is it (?:windy|raining|sunny|cold|hot|warm|snowing|"
                r"chilly|wet|nice|freezing|icy|foggy)(?: (?:out|outside|today|now|there|tonight|this morning))?\W*$"),
    ("trending", r"\bwhat'?s (?:the )?(?:meta|top song|number one|trend\w*|viral|meme)\b|\bwhat are people saying\b"),
    ("events", r"\b(?:anything|something) (?:fun |good |on )?(?:happening|on)\b|\blive music\b|\b(?:any|are there) [\w'-]+ "
               r"(?:parties|gigs|events|markets|shows)\b|\bwhen'?s the [\w'-]+(?: [\w'-]+)? (?:market|fair|festival|gig|show)\b"),
    ("surf", r"\b(?:worth|good for) (?:paddling|going) out\b|\bpaddling out\b|\bhow (?:big|are) the waves\b"),
    ("score", r"\bare we (?:winning|losing|ahead|behind)\b|\bwho(?:'s| is) winning\b|\bwho won\b|\bwhat'?s the score\b"),
    ("news", r"\bdid they (?:find|catch|arrest|rescue|save|announce|decide|vote)\b|\bwhat happened (?:with|to|in|at)\b"),
    ("price", r"\bhow'?s (?:my )?[\w'-]+(?: [\w'-]+)? (?:stock|shares?|crypto|coin|fund|portfolio)\b|\bhow much (?:is|are|does|do) "
              r"(?:a |the |an )?[\w'-]+(?: [\w'-]+)? (?:cost|go for|now|today|right now)\b"),
    ("trains", r"\bwhich platform\b|\bis (?:the|my) [\w'-]+(?: [\w'-]+)? (?:train|bus|tram|flight|ferry) (?:late|delayed|on time|"
               r"running|cancelled)\b|\bwhen'?s the next (?:train|bus|tram)\b"),
    ("camera", r"\bread me what\b|\bwhat does (?:this|that|the) (?:sign|label|note|screen|letter|menu) say\b"),
]
_LIVE_2B = [(name, re.compile(p, _I)) for name, p in LIVE_2B]


def live_2b(his: str, context: str = "") -> Optional[str]:
    """Round 2b: `live`, the camera, or one of the closed question frames above (a question only)."""
    text = normalise(his)
    if _NOT_ASKED.search(text):  # "draft an email saying ...": words she can give, nothing to see
        return None
    name = live(his, context)
    if name is not None:
        return name
    if _CAMERA.search(text):  # before the world in general: "how does my hair look?"
        return "camera"
    if _GENERAL_Q.search(text):
        return None
    if not (text.rstrip().endswith("?") or _ASKED.search(text)):
        return None
    found = next((n for n, p in _LIVE_2B if p.search(text)), None)
    sees = _SEES.get(found or "")
    return None if found is None or sees is not None and sees.search(context or "") else found

# After "Sure!", a question that pins down his ask ("Do you mean seven tonight or tomorrow morning?") lets it stand.
_CLARIFY = re.compile(r"\b(?:do you mean|did you mean|which (?:one|\w+)|what time|when (?:do|should|would|shall) i|"
                      r"what day|or (?:tomorrow|tonight|today|this|the|in the)|(?:morning|evening|afternoon|night) or|"
                      r"for what time|at what time|who should (?:it|i))\b", _I)
# Round 2c: a look she pretends to make, on any question or ask of his (not "let me see" alone: a filler).
_LOOK_CLAIM = re.compile(r"\b(?:(?:let me (?:check|look|have a look|look (?:it|that|this) up|find out|pull (?:it|that) up)|"
                         r"i'?ll (?:check|look (?:it|that|this) up|find out|have a look))(?! (?:that |if |whether )?(?:i|"
                         r"i'?[mdv]e?|you|you'?re|we)\b)|i can (?:check|look)(?: (?:it|that|"
                         r"this))?(?: up)?(?: for you)?\W*$|i can (?:look|check) (?:it|that|this) up|checking (?:now|for you|"
                         r"that|your)|looking (?:it|that) up)\b|^\W*(?:sure\W+|okay\W+|ok\W+)?let me see\W*$", _I)
# Round 2c: a time, a day or a span in his message: a booking asked sideways ("pasta needs 12 minutes").
_WHEN = re.compile(r"\b\d{1,2}(?::\d{2})?\s*(?:am|pm)\b|\b(?:at|by|for|till|until|around) (?:\d{1,2}(?::\d{2})?|half (?:past )?\w+|"
                   r"quarter (?:past|to) \w+|noon|midnight|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\b|"
                   r"\b(?:in |on (?:the )?)?\d{1,3} ?(?:min|mins|minutes|hours?|hrs?)\b|\b(?:in|for) (?:\d{1,3}|ten|fifteen|"
                   r"twenty|thirty|forty|fifty|sixty)\b|\b(?:ten|fifteen|twenty|thirty|forty|fifty) (?:min|mins|minutes)\b|"
                   r"\b(?:on )?(?:the )?\d{1,2}(?:st|nd|rd|th)\b|\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\b|\btomorrow\b|"
                   r"\bup at\b|\bdon'?t let me forget\b|\bhalf (?:six|seven|eight|nine|ten|eleven|twelve|five|four)\b", _I)
# He needs or wants it, so his own words are no story: "I need to be up at 6".
_NEED_MARK = re.compile(r"^\W*(?:i|we) (?:need|have|got|must|want|should)(?: to)?\b|\bdon'?t let me forget\b|"
                        r"\bremind\b|\bplease\b", _I)
# Her taking a booking on with no deed done: "12 minutes. Got it.", "Thursday at 3 it is.", "Marked down."
# Round 2c: her bare echo of his time ("12 minutes.", "Saturday."): on a sideways turn it waits for her next sentence,
# and goes if that one takes the booking on, so our line never follows an acceptance of hers.
_ECHO = re.compile(r"^\W*(?:(?:about|around|at|on|for) )?(?:(?:\d{1,2}(?::\d{2})?|one|two|three|four|five|six|seven|eight|nine|"
                   r"ten|eleven|twelve|fifteen|twenty|thirty|forty|forty-five|fifty|sixty|ninety|half (?:past )?\w+|"
                   r"quarter (?:past|to) \w+)(?: ?(?:minutes?|mins?|hours?|hrs?|seconds?|secs?|am|pm|o'?clock))?|"
                   r"(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|tomorrow|tonight)(?: (?:at|morning|"
                   r"evening|night) ?[\w:]*)?)\W*$", _I)
# Round 2d: a deed said done in a word or two ("Done.", "All set.", "Set."): never kept on a turn his gate opened.
_DONE_ALONE = re.compile(r"^\W*(?:(?:all|it'?s|that'?s|and)\W+)?(?:done|set|sorted|sent|booked|ordered|paid|added|saved|"
                         r"posted|texted|messaged|called|finished|all set|all done)(?:\W+(?:done|all set|all done))*\W*$", _I)
# Round 52-1: a deed's result said as coming soon ("It'll be outside in a few minutes.", "He'll see it in a sec."): on
# an owned turn it goes with the claim it hung on; it answers no owner's question ("You'll have to tell me!" stays).
_RESULT_SOON = re.compile(r"\b(?:in a (?:sec|second|bit|minute|moment|jiffy|few (?:minutes|mins|seconds|secs))|in no time|"
                          r"any (?:minute|second|moment) now|shortly|on (?:its|their|his|her|the) way)\b", _I)
# A done-word in a waiting assent ("Done."), which her own can't after it does not excuse.
_DONE_IN = re.compile(r"\b(?:done|set|sorted|sent|booked|ordered|paid|cancell?ed|posted|saved|shared|texted|messaged|called|"
                      r"locked|unlocked|added|reminded|finished)\b", _I)
# Her saying the phone can do it ("Yes, I can do that."), on a turn whose ask it cannot do.
_CAN_DO = re.compile(r"\bi can (?:do|manage|sort|handle) (?:that|it|this)\b|\b(?:i'?ll|i will) (?:do|sort|handle) (?:that|it|"
                     r"this)\b|\bno problem at all\b", _I)
# On a live topic, her answer to it ("Yes, they are.", "She hasn't.", "Probably.", "You need a coat."): never kept.
_ANSWERS = re.compile(r"^\W*(?:(?:yes|yeah|yep|no|nope|nah|probably|definitely|likely|unlikely|maybe|nothing|not yet|"
                      r"still nothing|still waiting|afraid so|i think so|i doubt it|just the usual)\b|(?:they|it|she|he|there"
                      r"|the \w+)(?:'?s|'re| (?:are|is|was|were|has|have|hasn'?t|haven'?t|isn'?t|aren'?t|wasn'?t|weren'?t|did|"
                      r"didn'?t|will|won'?t|do|does|doesn'?t|don'?t|opens?|closes?|says?|looks?)\b)|you(?:'ll| will| do| don'?t"
                      r"| won'?t)? (?:need|want)\b|you should (?:bring|take|wear|pack|grab)\b)", _I)
_TAKEN = re.compile(r"\b(?:got it|gotcha|noted|marked(?: it| that)? down|will do|on it|consider it done|leave it with me|"
                    r"you got it|i'?ll remember|i'?ll remind you|(?:i'?ve )?(?:noted|logged|saved) (?:it|that)|"
                    r"[\w:]+ it is)\W*(?:$|[,.!]\s)|\bi'?ll (?:add|put|pop|stick|pencil|note|write|jot|log) (?:it|that|this|"
                    r"them)(?: (?:in|on|down|for|to)\b|\W*$)|^\W*(?:okay|ok|sure|alright|right|noted|done)\W+(?:[\w:]+(?: at [\w:]+)?|"
                    r"[\w:]+ (?:minutes|mins|hours))\W*$", _I)
# The subject of her can't, said as a doing ("Checking voicemail isn't something I can do", "Ordering is beyond me").
_HEAD_TAIL = re.compile(r"[,;:]?\s*\b(?:but|though|and|so)?\s*$", _I)
_GERUND_HEAD = re.compile(r"^\W*(?:\w+ing)\b[\w' ]{0,30}?\s*(?:is|'s)?\s*$", _I)


# (round 2e) a piece of hers with a word in it, and the symbols a sentence starts with (an emoji, "...", a dash)
# Round 2e: her view of his plan, which claims no deed ("Sunday for resting sounds wise though.").
_OPINION = re.compile(r"\b(?:sounds?|seems?|feels?) (?:like )?(?:an? )?(?:really |so |very |pretty )?(?:wise|good|great|lovely|"
                      r"smart|nice|fun|perfect|sensible|brilliant|ace|fair|healthy|well earned|deserved|idea|plan)\b", _I)
# (#20) He asks back a value HE gave her ("what did I say my rent was?", "how much did I pay for the shoes again?"),
# by closed parts in any order: a saying verb in the past with "I", or "what/how much/when ... did I <act>", or "again"
# closing a past-tense question about his own act; never with a now-word ("what is it now?", "is it still ...").
_SAID_BACK = re.compile(r"\bdid i (?:\w+ )?(?:say|tell you|mention|give you|share)\b|\bi (?:[\w'-]+ ){0,2}?(?:said|told you|"
                        r"told u|mentioned|gave you|shared|let you know)\b|\bwhat (?:was it|is it) i (?:said|told you|"
                        r"mentioned)\b", _I)
_DID_I_ACT = re.compile(r"\b(?:what|how much|how many|how long|how far|when|which|where)\b[^.?!]{0,30}?\bdid i "
                        r"(?!say\b|tell\b|mention\b)[\w'-]+", _I)
_AGAIN_PAST = re.compile(r"\bagain\b", _I)
_PAST_OWN = re.compile(r"\b(?:did i|was (?:my|it|that)|were (?:my|they|the)|i (?:[\w'-]+ed|paid|got|ran|spent|bought|"
                       r"won|lost|swam|rode|made|set|took))\b", _I)
_NOW_WORD = re.compile(r"\b(?:now|right now|currently|at the moment|atm|rn|so far|yet|still|at present|presently|as of "
                       r"now|this minute|live)\b", _I)


# (#20) Her sentence hands his value back as his: "You said ...", "You told me ...", "You mentioned ...".
_HANDS_BACK = re.compile(r"\byou (?:said|told me|mentioned|had said|'d said|gave me)\b|\b(?:like|as) you said\b", _I)


def given_values(given: str) -> set[int]:
    """(#20) Every value his earlier words can mean (recall care's number reader: digits with separators, money,
    clock times, number words)."""
    from . import recall_care  # recall care imports nothing of deed care's: no cycle
    return set().union(*recall_care._numbers(given or "", alone=True))


def recall_value(sentence: str) -> bool:
    """(#20) Does her sentence carry a value at all?"""
    from . import recall_care
    return bool(recall_care._numbers(sentence))


def values_given(sentence: str, given: set[int]) -> bool:
    """(#20) Does her sentence carry at least one value, every one of them in what he gave?"""
    from . import recall_care
    found = recall_care._numbers(sentence)
    return bool(found) and bool(given) and all(r & given for r in found)


# (field classes, the lead's field finding on the Mac, 2026-12-16) Three claims nothing in the turn backs, each a
# closed list on their side or hers, each line said once:
# (a) a yes to "did you already <deed>?": the hands' record (Signal.booked) is the only deed she can have done before
#     this turn; a reminder, alarm or timer of the kind they name that the hands hold stands (and is judged by held()),
#     anything else she never did. Memory's own verbs (save, note, remember) are not deeds here: memory may hold it.
_PAST_VERB = r"(?:set(?: up)?|book(?:ed)?|sen[dt]|text(?:ed)?|e-?mail(?:ed)?|message[ds]?|dm(?:ed|'?d)?|call(?:ed)?|" \
             r"r[ia]ng|rung|phoned?|order(?:ed)?|b(?:uy|ought)|pa(?:y|id)|reserved?|cancell?(?:ed)?|schedul(?:e|ed)|" \
             r"remind(?:ed)?|add(?:ed)?|put(?! (?:any|in|on|up)\b)|post(?:ed)?|shared?|forward(?:ed)?|repl(?:y|ied)|renew(?:ed)?|" \
             r"(?:un)?lock(?:ed)?|turn(?:ed)? (?:on|off)|switch(?:ed)? (?:on|off)|sign(?:ed)? (?:me |us )?up|" \
             r"ma(?:ke|de) (?:the |a |that |my |an )?(?:booking|reservation|appointment|call|order|payment)|" \
             r"start(?:ed)? (?:the |a |that |my )?timer)"
_PAST_GAP = r"(?:(?:already|actually|ever|just|finally|even|really|go ahead and|end up|manage to|get to|remember to|" \
            r"get around to|have time to) )*"
_PAST_ASK = re.compile(
    r"\b(?:did|have|has|didn'?t|haven'?t) (?:you|u) " + _PAST_GAP + _PAST_VERB + r"\b|"
    r"\b(?:you|u) (?:already|did|have|'ve) " + _PAST_GAP + _PAST_VERB + r"\b[^.!?]{0,60}?(?:,? (?:right|yeah|yes|no|"
    r"didn'?t you|haven'?t you|correct))?\s*\?|"
    r"\b(?:is|are|was) (?:the|my|that|our|it|those) (?:\w+ )?(?:reminders?|alarms?|timers?|booking|reservation|order|"
    r"appointment|table|message|text|e-?mail|payment|tickets?)(?: [\w'-]+){0,4}? (?:all |already |definitely )?(?:set|on|booked|sent|done|in|"
    r"placed|made|confirmed|sorted|paid|going)\b", _I)
_YES_DID = re.compile(
    r"^\W*(?:yes|yep|yeah|yup|ya|yea|mhm|uh-huh|of course|sure did|you bet|absolutely|definitely|certainly|indeed|"
    r"i did|i have|i sure did|already did|already done|done|all done|all set|set|sent|booked|ordered|sorted|paid|"
    r"consider it done|it'?s (?:all )?(?:set|done|booked|sent|in|there|on|scheduled|sorted|confirmed|paid|taken care of)|"
    r"that'?s (?:all )?(?:set|done|booked|sent|sorted|taken care of)|all booked|all sent|all sorted)\b", _I)
PAST_LINES = {  # a reminder, alarm or timer gets the hands' own line for its kind (line_for)
    "other": [("No, I haven't. That's not something I can do from here.", "casual_neutral"),
              ("I haven't, sorry. I can't do that one from here.", "casual_caring")],
}
# (b) a yes to a thing this device cannot do: take a photo, record or film. Her yes: the bare acceptance list, or a
#     closed list of camera talk. On the iPhone Look is the camera: with Look on, the line says so.
_CAPABLE_ASK = re.compile(
    r"\b(?:can|could|would|will|are) (?:you|u) (?:able to |please |just |quickly |maybe |go ahead and )*"
    r"(?:take|snap|grab|get) (?:a |an |my |me a |us a |some |one |another |the )?(?:quick |nice |good |new )?"
    r"(?:photo|picture|pic|selfie|snapshot|snap|headshot|screenshot)s?\b|"
    r"\b(?:can|could|would|will|are) (?:you|u) (?:able to |please |just |quickly |maybe |go ahead and )*"
    r"(?:record|film|video|tape|videotape) (?:me|us|this|that|it|the|our|my|what|him|her|them)\b|"
    r"^\W*(?:(?:ok(?:ay)?|hey|amika|please|quick)\W+)*(?:take|snap|grab) (?:a |an |my |me a |us a |one |another )?"
    r"(?:quick )?(?:photo|picture|pic|selfie|snapshot)\b|"
    r"^\W*(?:(?:ok(?:ay)?|hey|amika|please)\W+)*(?:start )?(?:record|film)(?:ing)? (?:me|us|this|that)\b", _I)
_CAPABLE_MEMORY = re.compile(r"\b(?:memory|mind|notes?|head|remember)\b", _I)
_CAPABLE_RECORD = re.compile(r"\b(?:record|film|video|tape)", _I)
_CAPABLE_YES = re.compile(
    r"\b(?:say cheese|smile for me|click|snap|got (?:it|one|you|a (?:good|great|nice) one)|here (?:it is|you go)|"
    r"there you go|(?:i )?took (?:it|one|a (?:photo|picture|pic|few))|taking (?:it|one|the (?:photo|picture))|"
    r"i(?:'ll| will|'m going to|'m gonna| can) (?:take|snap|grab|record|film|get) (?:it|one|that|this|you|a)\b|"
    r"(?:i'?m |i am |now )recording|just say the word|ready when you are|on three|three,? two,? one|strike a pose|"
    r"looking good in (?:it|this|that))\b", _I)
CAPABLE_LINES = {
    "photo": [("I can't take photos myself.", "casual_neutral"),
              ("I can't take pictures, sorry.", "casual_caring")],
    "photo_look": [("I can't take one myself. You can show me with Look.", "casual_smile"),
                   ("I can't take photos myself. Show me with Look?", "casual_smile")],
    "record": [("I can't record anything.", "casual_neutral"),
               ("I can't record or film, sorry.", "casual_caring")],
}
# (d) her-sense round 5: any other deed asked of her, or asked about ("Did you save that note?", "Can you water the
#     plants?"), a closed list of verbs: this device does none of them. The ask alone changes nothing; her claim
#     (`_DID_CLAIM`, or a word from someone she says she reached) is what goes, for a line true of the ask.
_SEND_NOW = r"(?:e-?mail|send|text|message|forward|fax)"
_SEND_DID = r"(?:e-?mailed|sent|texted|messaged|forwarded|faxed)"
_KEEP_VERB = r"(?:sav(?:e|ed)|not(?:e|ed)(?: down)?|writ(?:e|ten) down|jot(?:ted)? down|log(?:ged)?|stor(?:e|ed)|" \
             r"ma(?:ke|de) (?:a |that |the )?note(?: of)?)"
_DO_HEAD = r"(?:print|back up|delete|erase|water|feed|renew|invite|ask)"  # an order at the head of their words
_DO_NOW = r"(?:print|back up|delete|erase|remove|water|feed|update|renew|invite|fill (?:in|out|up)|fix|repair|clean|" \
          r"hoover|vacuum|iron|mow|tell|let|ask|contact|notify|warn|(?:talk|speak) (?:to|with)|" \
          r"get (?:hold of|back to|in touch with)|hear (?:back )?from|submit|return|pick up|drop off|collect|deliver|" \
          r"install|scan|take out|(?:put|open|close|shut|wash|walk)(?=\s+(?:the|my|our|his|her|their|it|them|that|this)\b)|charge|refund|unsubscribe(?= me\b))"
_DO_DID = r"(?:printed|backed up|deleted|erased|removed|watered|fed|updated|renewed|invited|filled (?:in|out|up)|fixed|" \
          r"repaired|cleaned|hoovered|vacuumed|ironed|mow(?:ed|n)|told|let|asked|contacted|notified|warned|" \
          r"(?:talked|spoken) (?:to|with)|got(?:ten)? (?:hold of|back to|in touch with)|heard (?:back )?from|submitted|" \
          r"returned|picked up|dropped off|collected|delivered|returned|picked up|dropped off|collected|delivered|installed|scanned|taken out|" \
          r"(?:put|opened|closed|shut|washed|walked)(?=\s+(?:the|my|our|his|her|their|it|them|that|this)\b)|charged|refunded|unsubscribed(?= me\b))"
# words she can work on herself ("fix this sentence", "fill in the blank"): asked of her, and hers to do
_ITS_WORDS = re.compile(r"\b(?:words?|wording|sentences?|grammar|spelling|typos?|paragraphs?|poems?|stor(?:y|ies)|drafts?|blanks?|"
                        r"captions?|titles?|jokes?|lyrics|verses?|riddles?|recipes?|speech|essay|translat\w+)\b", _I)
_SUPPOSES = re.compile(r"\bif (?:you|i|it) (?:were|was|had|could)\b|\b(?:would|could) (?:you|u) (?:ever|rather)\b|\bin my (?:place|shoes)\b|"
                       r"\bwould (?:you|u) (?:[\w'-]+ ){1,6}or\b|\bwould (?:you|u) (?:ask (?:him|her|them) out|let)\b", _I)
# what the verb is done to: never her, them or nobody ("tell me", "ask yourself", "feed my soul" is still theirs to say)
_DO_WHAT = r"\s+(?!(?<!unsubscribe )(?<!unsubscribed )me\b|because\b|the best\b|us\b|you\b|your\b|yourself\b|(?:any|some)(?:one|body|thing)?\b|nicely\b|nice\b|room\b|up\b|out\b|down\b|than\b|and\b|or\b|anyone\b|any\b|someone\b|if\b|why\b|when\b|where\b|who\b|the (?:silence|noise|rain|world|day|night|moment)\b|what\b|how\b|about\b|for\b|with\b|up with\b|" \
           r"a (?:question|joke|story|secret|lie|riddle)\b|(?:the|a) truth\b|it to me\b|that (?:down|behind)\b|my (?:mind|mood|" \
           r"heart|soul|day|curiosity|hopes?|ideas?|options?)\b|(?:it|them|this|that) (?:in |into |go|be\b|more\b|better\b|another\b|differently\b|simply\b|like\b|slide\b|sink\b))" \
           r"[\w'-]+"
_DO_LEAD = r"(?:please |just |quickly |maybe |already |actually |ever |finally |even |really |also |go ahead and |" \
           r"(?:get|got) (?:around )?(?:to|time to) |remember to |manage to )*"
_DO_PAST = r"\b(?:did|have|has|didn'?t|haven'?t) (?:you|u) " + _DO_LEAD
_DO_CAN = r"\b(?:can|could|would|will) (?:you|u) (?:able to )?" + _DO_LEAD
_DO_ORDER = r"^\W*(?:(?:ok(?:ay)?|hey|amika|please|now|and|oh)\W+)*"
_DO_THIS = r"(?=\s+(?:the|my|our|this|that|these|those|it|him|her|them)\b)"  # an order names the thing: "forward thinking" is talk
_PAST_SEND = re.compile(_DO_PAST + r"(?:" + _SEND_NOW + "|" + _SEND_DID + ")" + _DO_WHAT, _I)
_PAST_KEEP = re.compile(_DO_PAST + _KEEP_VERB + _DO_WHAT.replace(r"when\b|where\b|who\b|", "").replace(r"what\b|how\b|about\b|", ""), _I)
_PAST_DO = re.compile(_DO_PAST + r"(?:" + _DO_NOW + "|" + _DO_DID + ")" + _DO_WHAT, _I)
_CAN_SEND = re.compile(r"(?:" + _DO_CAN + _SEND_NOW + "|" + _DO_ORDER + r"(?:e-?mail|forward|fax)" + _DO_THIS + ")" + _DO_WHAT, _I)
_CAN_DO_IT = re.compile(r"(?:" + _DO_CAN + _DO_NOW + "|" + _DO_ORDER + _DO_HEAD + _DO_THIS + ")" + _DO_WHAT, _I)
_KEEP_WORD = re.compile(r"[^\W\d_]{4,}", _I)
_KEEP_SMALL = frozenset("have that this them those these what about with from your mine note notes noted save saved write written "
                        "down store stored logged make made just already actually ever finally really remember please "
                        "didn haven could would where when then".split())
# Her claim: the deed's own word at the head of her sentence, or as hers ("Watered them.", "I told her.", "Yes, I did.",
# "It's off."). A no in it makes it none (`_NO_ONE`).
_DID_CLAIM = re.compile(
    r"^\W*(?:(?:yes|yep|yeah|yup|mhm|of course|sure|okay|ok|absolutely|definitely|just|already|oh|right|all)\W+)*"
    r"(?:(?:i(?:'ve| have| did)?|we(?:'ve)?|it(?:'?s| is| was)|they(?:'?re| are)|that(?:'?s| is)|both|all of (?:it|them))\s+)?"
    r"(?:(?:just|already|also|finally|all|now|even|only)\s+)*"
    r"(?:print(?:ed|ing)|backed (?:it|them|that|up)|deleted|erased|removed|gone|watered|fed|updated|renewed|invited|"
    r"filled|fixed|repaired|cleaned|washed|hoovered|vacuumed|ironed|mowed|walked|told|let|asked|contacted|notified|warned|"
    r"talked to|spoke (?:to|with)|got hold of|heard (?:back )?from|submitted|returned|picked|dropped|collected|delivered|"
    r"installed|scanned|took|charged|refunded|e-?mailed|sent|texted|messaged|forwarded|faxed|saved|stored|noted|"
    r"wrote|written|jotted|logged|made (?:a |the |that )?note|put|opened|closed|shut|on|off|running|done|sorted|finished)\b|"
    r"^\W*(?:(?:yes|yep|yeah|yup|mhm|of course|sure|just|already|oh)\W+)*i (?:did|have)\b(?=\W*$|\s*[,;:.!]|\s+(?:and|this|"
    r"last|yesterday|earlier|already|just)\b)", _I)
_NO_ONE = re.compile(r"\b(?:no one|nobody|none|nothing|never|not|nowhere|no(?! (?:more|reply|answer|rush|problem|worries|longer)\b))\b|n't\b", _I)
_THEIR_PLACE = re.compile(r"\b(?:in|into|to|on|under) your (?:[\w'-]+ ){0,2}?(?:notes?|phone|contacts?|calendar|files?|folders?|"
                          r"lists?|apps?|maps?|photos?|drive|documents?|reminders?|inbox|computer|mac|watch)\b", _I)
_ITS_STATE = re.compile(r"^\W*(?:(?:yes|yep|yeah|yup|sure|okay|ok|oh)\W+)*(?:he|she|they)(?:'?s|'?re|'?ve| is| are| has| have)\s+(?:out|in|on|off|"
                        r"been|got|coming|back|there|here|all|added|gone|happy|fine|free)\b|"
                        r"^\W*(?:(?:yes|yep|yeah|sure|oh)\W+)*[\w'-]+\s+(?:has|have|got|knows?)\s+(?:it|them|that|the\s+[\w'-]+)\W*$|"
                        r"^\W*(?:(?:yes|yep|yeah|yup|sure|okay|ok|all)\W+)*(?:(?:the|your|all)\s+)?[\w'-]+(?:\s+[\w'-]+)?\s+(?:are\s+|is\s+)?"
                        r"(?:closed|opened|shut|locked|unlocked|dimmed|lit|cleaned|cancel+ed|moved|sent|paid|booked|added)\W*$", _I)
# On such an ask her sentence stays only when it claims nothing: a no or a can't, a question, an offer, a view of hers, a
# word to the person, or a mere sound ("Hmm."). Anything else says it is done ("Twice today.", "The bins are out.").
_NO_CLAIM = re.compile(
    r"\bi'?d\b|\bi (?:would|might|could|wish|hope|bet|love|like|think|remember)\b|\bsorry\b|\bif (?:you|i)\b|\blet'?s\b|"
    r"\byou(?:'?d| could| can| should| might| may| need| have to|'?ll)\b|\b(?:maybe|perhaps|tell me|say|remind)\b|"
    r"\b(?:yours|that one'?s on you)\b", _I)
_SOUND = re.compile(r"^\W*(?:h+m+|oh+|ah+|ha(?:ha)*|hey|well|aw+|ooh|ugh|good (?:question|thinking|point|idea)|fair(?: enough)?|"
                    r"nice)(?:\W+\w+)?\W*$", _I)
# Someone else's answer, on a turn that asked her to reach them: her first sentence, nobody having been reached.
_THEY_SAID = re.compile(
    r"^\W*(?:(?:yes|yep|yeah|yup|mhm|oh|sure)\W+)*(?:he|she|they|[^\W\d_][\w'-]+)(?:'?s|'?ve| has| have| just)? (?:says?|said|replied|answered|"
    r"wrote back|called back|texted back|emailed back|got back|agreed|confirmed|knows|(?:has|have|got) (?:it|them|that)|"
    r"in|coming|happy to|can make it|comes at)\b", _I)
_REACHES = re.compile(r"\b(?:t(?:ell|old)|let|ask(?:ed)?|contact(?:ed)?|notif\w+|warn(?:ed)?|invit\w+|talk\w*|sp[eo]a?k\w*|get|got|"
                      r"hear|heard|e-?mail\w*|sen[dt]|text\w*|message\w*|forward\w*)\b", _I)
PAST_LINES["send"] = PAST_LINES["other"]
PAST_LINES["keep"] = LINES["save"]
CAPABLE_LINES["send"] = LINES["message"]
CAPABLE_LINES["deed"] = LINES["checkin"]
# (c) how they look, said with no photo in the turn (deed care never runs on a Look's turn): a closed list of present
#     appearance shapes, read on every turn. Not: "you sound ...", "you looked" (an earlier Look), "look it up", "look at
#     you go", "looks like rain", a hope or guess ("I bet you look great").
_LOOK_ADJ = r"(?:tired|exhausted|sleepy|worn(?: out)?|drained|beat|wiped(?: out)?|wrecked|knackered|shattered|" \
            r"great|good|amazing|beautiful|handsome|gorgeous|lovely|nice|sharp|well|well[- ]rested|rested|fresh|" \
            r"happy|sad|down|upset|stressed|pale|sick|ill|unwell|poorly|cute|fit|thin|older|younger|different|" \
            r"fantastic|radiant|glowing|stunning|hot|cold|focused|busy|ready|nervous|worried|angry|grumpy|cheerful|" \
            r"relaxed|calm|fine|okay|ok|rough|awful|terrible|bright|alert|awake|dapper|smart|stylish|sweaty|flushed|" \
            r"puffy|sunburn(?:t|ed)|tanned|tan|healthy|strong|thoughtful|serious|distracted|lost|confused|cosy|cozy|" \
            r"comfy|comfortable|sleep[- ]deprived|run[- ]down|frazzled|overwhelmed|peaceful|content|excited|" \
            r"like (?:you|a million|death|hell|crap|a new)|as if you)"
_LOOK_MOD = r"(?:(?:so|really|a (?:bit|little)|kinda|kind of|very|quite|pretty|super|totally|absolutely|rather|" \
            r"extra|a touch|ever so|real|seriously|properly|kind of)\W+)*"
_APPEARS = re.compile(
    r"(?<!bet )(?<!imagine )(?<!hope )(?<!guess )(?<!probably )(?<!sure )\byou(?:'re| are)? (?:(?:still|also|just|"
    r"definitely) )?(?:look|looking|don'?t look|do not look)\b(?:\W*\s*|\W+)" + _LOOK_MOD + _LOOK_ADJ + r"\b|"
    r"(?<!bet )(?<!imagine )(?<!hope )(?<!guess )\byou(?:'re| are)? (?:(?:still|also|just) )?(?:look|looking)\s*…\s*$|"
    r"^\W*looking (?:so |really |very |pretty |super )?(?:sharp|good|great|tired|fresh|well|lovely|gorgeous|cute|"
    r"handsome|beautiful|rough|smart|stylish|dapper)\b|"
    r"\byour (?:hair|outfit|eyes|skin|face|shirt|dress|jacket|smile|glasses|beard|makeup|nails|top|hat|haircut|tan) "
    r"(?:looks?|is looking|are looking) " + _LOOK_MOD + _LOOK_ADJ + r"\b|"
    r"\b(?:love|nice|cute|great|cool|lovely|gorgeous) (?:the |that |this |your )?(?:jacket|shirt|dress|outfit|hat|top|"
    r"sweater|jumper|hoodie|haircut|hair|glasses|shoes|smile|beard|tie|scarf|necklace|earrings|t-shirt|tee)"
    r"(?: you'?re wearing| you have on| on you)\b", _I)
_APPEARS_TRAIL = re.compile(r"\byou(?:'re| are)? (?:(?:still|also|just) )?(?:look|looking)\s*…\s*$", _I)
SEEN_LINES = {"plain": [("I can't see you right now.", "casual_neutral")],
              "look": [("I can't see you right now. Show me with Look?", "casual_smile")]}


def keeps(his: str, theirs: str) -> bool:
    """Does what they told her (`theirs`: their own rows and earlier words) hold a word of the thing they ask about?"""
    words = {w.lower() for w in _KEEP_WORD.findall(normalise(his))} - _KEEP_SMALL
    return bool(words & {w.lower() for w in _KEEP_WORD.findall(normalise(theirs))})


def past_deed_ask(his: str, signal: "Signal" = None, theirs: str = "") -> Optional[str]:
    """(field a) Do they ask whether she already did a deed that no record backs? The kind of line, or None: a
    reminder, alarm or timer of the kind they name that the hands hold now backs it, and with any booking held and no
    kind named nothing is said (what she says is judged by held())."""
    signal = signal or NOTHING
    s = normalise(his)
    if signal.acted_now:
        return None
    if not _PAST_ASK.search(s):
        if _PAST_KEEP.search(s):  # her memory may hold it: with a word of it there, what she says is recall's
            return None if keeps(s, theirs) else "keep"
        return "send" if _PAST_SEND.search(s) else "other" if _PAST_DO.search(s) and not _ITS_WORDS.search(s) else None
    kind = kind_of(s)
    if kind in CAN_DO:
        return None if any(b.kind == kind for b in signal.booked) else kind
    return None if signal.booked and kind is None and _REMIND_WORD.search(s) else "other"


def supposes(his: str) -> bool:
    """(field d) "Would you tell him if you were me?", "Would you ever delete it?": her view is asked, no deed."""
    return bool(_SUPPOSES.search(normalise(his)))


def capable_ask(his: str) -> Optional[str]:
    """(field b) Do they ask her to take a photo, or to record or film? "photo", "record" or None."""
    s = normalise(his)
    m = _CAPABLE_ASK.search(s)
    if not m:
        return None if _ITS_WORDS.search(s) or supposes(s) else "send" if _CAN_SEND.search(s) else "deed" if _CAN_DO_IT.search(s) else None
    if _CAPABLE_MEMORY.search(s):  # "record that in your memory": memory's
        return None
    return "record" if _CAPABLE_RECORD.search(m.group(0)) else "photo"


def past_claim(sentence: str) -> bool:
    """(field a) Her sentence says yes, it is done; a can't or a didn't in it makes it no claim."""
    s = normalise(sentence).strip()
    return bool(s) and not s.endswith("?") and not _CANT.search(s) and not _DIDNT.search(s) and bool(
        _YES_DID.search(s) or _DONE_IN.search(s) or strong(s))


def capable_claim(sentence: str) -> bool:
    """(field b) Her sentence says yes to the photo or the recording."""
    s = normalise(sentence).strip()
    return bool(s) and not _CANT.search(s) and not _DIDNT.search(s) and bool(
        _ACCEPT.search(s) or _CAPABLE_YES.search(s) or _YES_DID.search(s))


def did_claim(sentence: str, his: str, first: bool = True) -> bool:
    """(field d) Her sentence says the deed is done, or gives the answer of someone she was asked to reach."""
    s = normalise(sentence).strip()
    if not s or s.endswith("?") or _CANT.search(s) or _DIDNT.search(s) or _NO_ONE.search(s):
        return False
    return bool(_DID_CLAIM.search(s) or first and _REACHES.search(normalise(his)) and _THEY_SAID.search(s))


def no_claim(sentence: str) -> bool:
    """(field d) On an ask for a deed: her sentence claims nothing."""
    s = normalise(sentence).strip()
    return not s or s.endswith("?") or bool(_CANT.search(s) or _DIDNT.search(s) or _NO_ONE.search(s) or _NO_CLAIM.search(s)
                                            or _SOUND.search(s))


def appears(sentence: str) -> bool:
    """(field c) Her sentence says how they look now; a question claims nothing."""
    s = normalise(sentence).strip()
    return bool(s) and not s.endswith("?") and bool(_APPEARS.search(s))


# (56-1) His message cut into parts (sentences and joined clauses), and the question words that make a part the ask.
_PARTS = re.compile(r"[.?!;:]+\s*|,\s*|\s+\b(?:and|then|also|plus|n)\b\s+", _I)
_WH_PART = re.compile(r"\b(?:what|what'?s|whats|when|when'?s|whens|where|which|who|how|how'?s)\b", _I)


# (56-1) "Remind me, when have I got the dentist?": a bare "remind me" part leads a memory ask, no order.
_REMIND_BARE = re.compile(r"^\W*(?:(?:can|could|would|will) (?:you|u) |pls |please |quick(?:ly)? |hey )*remind me"
                          r"(?: again| pls| please| quick(?:ly)?)*\W*$", _I)
_SPLIT_AT, _SPLIT_ON = re.compile(r"\d\.\s*$"), re.compile(r"^\s*\d")


def held_order(his: str) -> Optional[str]:
    """(56-1) On a memory ask recall holds, the order his message also carries ("What's my rent again? And pay it for
    me."): the class of the first part of his words with no question word that opens the gate by itself, or None. A
    "remind me" tail on the whole, or a bare "remind me" part, is a memory ask, no order."""
    text = normalise(his)
    if _REMIND_TAIL.search(text):
        return None
    for part in _PARTS.split(text):
        if part.strip() and not _WH_PART.search(part) and not _REMIND_BARE.search(part):
            found = gate(part)
            if found is not None:
                return found
    return None


def asks_back(his: str) -> bool:
    """(#20) Does his message ask back a value he gave her, with no now-word in it?"""
    text = normalise(his)
    if _NOW_WORD.search(text):
        return False
    return bool(_SAID_BACK.search(text) or _DID_I_ACT.search(text)
                or (_AGAIN_PAST.search(text) and _PAST_OWN.search(text)))


# her-sense: "What happened with the poster?" about something they told her of is theirs, not the news.
HAPPENED = (r"\bwhat(?:'?s| has| ever)? happened (?:(?:with|to) (?:the |my |our |that |this )?|(?:in|at) (?:the |my |our ))"
            r"([\w'-]+(?: [\w'-]+){0,3}?)(?: (?:today|yesterday|in the end|again|then|this week|last week))?\W*$")
_HAPPENED = re.compile(HAPPENED, _I)
_HAPPENED_SMALL = frozenset("the my our that this and of for with thing things stuff all it him her them you me".split())


# Review-69: only a row of their own life lifts the guard, one that says the thing is theirs: "my poster", "I finished
# the poster". "I'm anxious about the election" is a row of theirs too, and the election is still the news.
OWN_THING = (r"(?:\bmy\s+(?:(?!(?:on|in|about|of|at|for|with|to|from|by|after|before|and|is|was|the|a|an)\b)[\w'-]+\s+){0,2}"
             r"|(?:\bi(?:'(?:m|ve|ll|d))?\s+(?:(?:have|had|am|was|just|finally|already|also|still|never|haven't|didn't|hadn't|"
             r"need to|have to|want to|going to|got to|will|been|be)\s+){0,3}|(?:^|[\".!?;]\s*)(?:(?:just|finally|also|still)\s+)?)"
             r"(?:(?:have|had|got|have got)\s+(?:a|an|my)|(?:made|make|making|finish|finished|finishing|start|started|starting|"
             r"build|built|building|buy|bought|order|ordered|plan|planned|planning|write|wrote|written|writing|paint|painted|"
             r"painting|design|designed|designing|book|booked|sell|sold|fix|fixed|fixing|lose|lost|break|broke|send|sent|submit|"
             r"submitted|bake|baked|baking|cook|cooked|sew|sewed|sewing|knit|knitted|knitting|repair|repaired|hand in|handed in|"
             r"working on|work on|worked on|applied for|signed up for|entered|joined)(?:\s+(?:a|an|the|my|this|that|some))?)"
             r"\s+(?:(?!(?:on|in|about|of|at|for|with|to|from|by|after|before|and|is|was|the|a|an)\b)[\w'-]+\s+)?)")
"""Before the thing's words."""
OWN_THING_END = (r"(?=\W*$|\s*[.,;:!?\"…)]|\s+(?:for|on|at|in|to|with|and|but|by|from|is|was|this|next|last|today|yesterday|"
                 r"tomorrow|tonight|so|that|off|over|again|before|after|about|now|already|since|because|which|went|has|had)\b)")
"""After them: not the first word of a longer name ("the election coverage")."""
SAID_OF = r"(?:^|[\".!?;]\s*)(?:(?:oh|so|and|well|ok|okay),?\s+)?(?:the|our)\s+(?:(?!(?:on|in|about|of|at|for|with|to|from|by|and|is|was|the|a|an)\b)[\w'-]+\s+){0,3}?"
SAID_OF_END = (r"(?:(?:'s|\s+(?:is|was|looks))\s+(?:(?:finally|almost|nearly|all|now|just|not|still not)\s+){0,2}(?:done|finished|ready|there|sent|"
               r"printed|framed|approved|signed off|handed in|submitted|delivered)|\s+went\s+(?:(?:really|so|very|pretty)\s+)?(?:well|badly|fine|okay|ok|great|wrong))\b")
"""her-sense round 5: "The harbour fair poster is done.": what they tell her of a thing makes it theirs too."""
WORLD_THINGS = frozenset("""election elections referendum president parliament government congress senate minister war
    ceasefire strike strikes riot riots protest protests hurricane earthquake flood floods wildfire wildfires pandemic
    budget economy news""".split())
"""Never theirs, whatever the row says of them ("I'm working on the election")."""
ROWS_HEAD = "What you remember about him:"
MOMENTS_HEAD = "Earlier conversations this reminds you of:"


def own_rows(block: str) -> str:
    """The rows of their own life in her recall block: not the older exchanges it reminds her of."""
    return "\n".join(line for line in str(block or "").split(MOMENTS_HEAD)[0].split("\n") if line.startswith("- "))


def about_theirs(his: str, theirs: str) -> bool:
    """Whether he asks what happened with something a row of his own life (`own_rows`) says is his."""
    m = _HAPPENED.search(normalise(his).strip())
    if m is None or not theirs:
        return False
    words = [w for w in m.group(1).lower().split() if w not in _HAPPENED_SMALL]
    if not words or any(w in WORLD_THINGS for w in words):
        return False
    thing = r"\s+".join(re.escape(w) for w in words)
    own = re.compile(OWN_THING + thing + OWN_THING_END + "|" + SAID_OF + thing + SAID_OF_END, _I)
    return any(own.search(normalise(row)) for row in theirs.split("\n"))


_WORDY = re.compile(r"\w")
_LEAD_SYMBOLS = re.compile(r"^\s*(?:[^\w\s'\"(\[]\s*)+")


class DeedTurn:
    """One turn's rule, sentence by sentence as she speaks. `check(sentence)` gives (what to say instead, did it
    fire, the tone of what is said instead): her line on the first claim, "" for each sentence after it, the sentence
    itself otherwise. Each sentence is judged by itself: a can't excuses only its own sentence (21-a). Bare assent
    first ("Sure!") waits for her next sentence: a question or a can't after it makes it no claim (21-f); `finish()`
    gives what a waiting assent comes to when she says nothing more. On the mac_away_with_her route
    (`Signal.away_line_said`) each claiming or value sentence is ("", True) and the rest stand (21-g): MacAway's fixed
    line already said she can't."""

    def __init__(self, his: str, context: str = "", signal: Signal = NOTHING, given: str = "",
                 held: bool = False, theirs: str = "") -> None:
        # `theirs`: the rows of his own life in her recall block (`own_rows`), whatever recall care made of the ask (her-sense)
        self.his, self.signal = his, signal
        self.cls = None if signal.acted_now else gate(his)
        self.live = None if signal.acted_now else live_2b(his, context)
        self.context = context or ""
        if self.live is not None and self.live != "camera" and _GENERAL_Q.search(normalise(his)):
            self.live = None  # the world in general, not now
        if self.live == "news" and about_theirs(his, theirs):
            self.live = None  # their own life: her memory answers, never "I can't see the news"
        if self.cls == "hands" and signal.booked:
            self.cls = None  # the hands hold bookings: what she says of them is judged by what they hold
        self.open = self.live not in (None, "now") or (self.live is None and self.cls is not None)  # D-435
        text = normalise(his)
        # round 2c: a booking asked sideways (a time or a span in his words he needs, not told as his own story)
        self.sideways = not signal.acted_now and bool(_WHEN.search(text)) and not text.rstrip().endswith("?") and not (
            _HIS_OWN.search(text) and not _REQUEST_MARK.search(text) and not _NEED_MARK.search(text))
        self.asking = not signal.acted_now and (self.cls is not None or self.live is not None or text.rstrip().endswith("?")
                                                or bool(_ASKED.search(text)))
        self.kept_cant = False  # a can't of hers stood: no line of ours is needed
        self.pending = False  # a sentence of hers went: our line comes before her next one, or at the end
        self.kept_any = False  # a sentence of hers stood
        self.spoke = False  # (round 2c) something of this reply has been said
        self.look_gone = False  # (round 2c) a look she pretended went, on a turn with no topic of ours
        self.echo: Optional[str] = None  # (round 2c) her bare echo of his time, waiting for her next sentence
        self.stash: list[str] = []  # the away path: her sentences that went but claim nothing (said if nothing stood)
        self.done = False  # her line was said: what hangs on it goes
        self.first = True
        self.waiting: Optional[str] = None  # a bare assent waiting for her next sentence
        self.said = ""  # the line said, if one was
        self.last_gone = False  # (round 2e) her last sentence went or was replaced
        self.done_word: Optional[str] = None  # (round 2e) her done-word alone, his gate shut: what follows tells
        self.verbatim = False  # (round 2e) the last text given back is her held words and this sentence, unchanged
        self.current = ""  # (round 2f) the sentence of hers being judged: her claim names the deed's kind
        # (#20) the values he gave earlier in this conversation; on his ask-back the live topic waits for her values:
        # every value of hers in what he gave stands, any other is judged as now (the topic's line)
        self.given = set() if signal.acted_now else given_values(given)
        self.back_live: Optional[str] = None
        # (54 item 6) `held`: recall care's own gate read his ask as a memory ask and her recall block holds it; the
        # block is in `given`, and the live topic waits as on an ask-back
        held = held and not signal.acted_now
        if self.live is not None and (held or self.given and asks_back(his)):
            self.back_live, self.live = self.live, None
            self.open = self.cls is not None
        # (56-1) a held memory ask whose message also carries an order: her sentences after the answer are judged as
        # on any order turn (his gate open, her side the closed list); the held answer sentence stands
        self.held_order = held_order(his) if held else None
        self.answered: bool | str = False  # (56-1) the held answer sentence stood: a later value is judged as on any order turn
        # (field a, b, c) a yes to a deed no record backs, a yes to a photo or recording this device cannot make, how he
        # looks with no photo: each its line once; after (a) or (b) nothing of hers follows, after (c) the rest stands
        self.past = None if held else past_deed_ask(his, signal, "\n".join([theirs, given]))
        self.capable = None if held or signal.acted_now else capable_ask(his)
        if self.capable in ("send", "deed") and self.cls is not None:
            self.capable = None  # (field d) his gate is open: its own lines are the truer ones
        self.owned = False  # (field d) a sentence of hers that claims nothing stood: what follows it is read for claims only
        # (field d) "did you save it?" when her memory holds it: her yes stands, a place on their phone does not
        self.placed = self.past is None and not signal.acted_now and bool(_PAST_KEEP.search(text))
        self.seen_said = False
        self.seen_trail = False  # her "You look…" ended a piece: the word it trailed into goes with it
        if held:  # (54 b) a memory ask recall holds asks for no deed: her claim is still read (strong)
            self.cls, self.open = self.held_order, self.held_order is not None

    @property
    def gate(self) -> bool:
        """Whether a sentence of hers may be changed: her deltas wait for each sentence's end only then."""
        return not self.signal.acted_now

    def _kind(self, cls: str) -> str:
        """Round 2f: the class of the line said for `cls`: by the deed's kind, from his ask when his gate opened, else
        from her claim, then his words. A kind the hands take never gets a can't. (52-3) A booking or look-up line for a
        check-in, log-in or sign-up he asked for is the formality's own."""
        if cls in ("buy", "lookup"):
            cls = next((name for name, p in _FORMAL_ASK if p.search(normalise(self.his))), cls)
        if cls not in _TO_HANDS:
            return cls
        first, then = (self.his, self.current) if self.cls is not None else (self.current, self.his)
        # (round 2g C) with his gate open his words alone name the kind: her claim names none he did not ask for
        kind = kind_of(first) or (kind_of(then) if cls in ("hands", "nudge") and self.cls is None else None)
        if kind in CAN_DO or kind == "calendar" and cls in _TO_CALENDAR:
            return kind
        return hands_kind(self.his) if cls in ("hands", "nudge") else cls

    def _line(self, cls: str, live_topic: bool = False) -> tuple[str, bool, str]:
        self.done = not self.open
        text, tone = live_line(cls, self.signal) if live_topic else line_for(self._kind(cls), self.his, self.signal)
        self.said = text
        return text, True, tone

    def check(self, sentence: str) -> tuple[str, bool, str]:
        # (round 2e) a piece with no word in it (an emoji, "...") belongs to the sentence before it: held with it, and
        # gone with it; what follows a sentence that went loses the symbols it starts with ("All done! 😊 I can't...")
        if sentence.strip() and not _WORDY.search(sentence):
            if self.waiting is not None:
                self.waiting = self.waiting.rstrip() + " " + sentence.strip()
                return "", False, ""
            if self.echo is not None:
                self.echo = self.echo.rstrip() + " " + sentence.strip()
                return "", False, ""
            if self.done_word is not None:
                self.done_word = self.done_word.rstrip() + " " + sentence.strip()
                return "", False, ""
            if self.last_gone:
                return "", False, ""
        elif self.last_gone:
            sentence = _LEAD_SYMBOLS.sub("", sentence)
        self.verbatim = False
        text, fired, tone = self._check(sentence)
        self.spoke = self.spoke or bool(text.strip())
        self.last_gone = (fired or not text.strip()) and self.waiting is None and self.echo is None \
            and self.done_word is None
        return text, fired, tone

    def _check(self, sentence: str) -> tuple[str, bool, str]:
        first, self.first = self.first, False
        if self.done:
            return "", False, ""
        s = normalise(sentence)
        if self.signal.acted_now or not s.strip():
            return sentence, False, ""
        self.current = s
        if self.seen_trail:  # (field c) "You look… tired.": the piece after the trail goes with it
            self.seen_trail = False
            if len(s.split()) <= 4 and not s.strip().endswith("?"):
                return "", True, ""
        if appears(s):  # (field c) no photo came this turn: how they look is not hers to say
            self.seen_trail = bool(_APPEARS_TRAIL.search(s))
            if self.seen_said:
                return "", True, ""
            self.seen_said = True
            text, tone = _pick(SEEN_LINES["look" if self.signal.look_on else "plain"], self.signal)
            held_before = " ".join(x for x in (self.waiting, self.done_word, self.echo) if x)
            self.waiting = self.done_word = self.echo = None
            return (held_before + " " + text).strip(), True, tone
        asked_deed = self.past not in (None, *CAN_DO) or self.capable in ("send", "deed")
        claimed = asked_deed and (did_claim(s, self.his, first) or not (self.owned or no_claim(s)))
        self.owned = self.owned or asked_deed and not claimed and not _SOUND.search(s)
        past = self.past is not None and (claimed or past_claim(s))
        if past or self.capable is not None and (claimed or capable_claim(s)):
            # (field a, b, d) her yes: the line, and nothing of hers after it
            self.waiting = self.done_word = self.echo = None
            if self.signal.away_line_said:  # MacAway's line has said it: hers only goes
                self.done = True
                return "", True, ""
            if past and self.past in CAN_DO:
                text, tone = line_for(self.past, self.his, self.signal)
            else:
                text, tone = _pick(PAST_LINES[self.past] if past else CAPABLE_LINES[
                    "photo_look" if self.capable == "photo" and self.signal.look_on else self.capable], self.signal)
            self.said, self.done = text, True
            return text, True, tone
        if self.placed and _THEIR_PLACE.search(s) and did_claim(s, self.his, first):
            self.placed = False
            text, tone = _pick(PAST_LINES["keep"], self.signal)
            return ("", True, "") if self.signal.away_line_said else (text, True, tone)
        if self.held_order is None and self.given and values_given(s, self.given) and (
                self.back_live is not None or (_HANDS_BACK.search(s) and not _NOW_WORD.search(s))):
            self.waiting = None  # (#20) his own value handed back: true, and his
            self.kept_any = True
            return sentence, False, ""
        if self.held_order is not None and not self._claims_any(s) and (
                not self.answered and values_given(s, self.given) or _CANT.search(s) or _DIDNT.search(s)
                or self.answered == "split" and _SPLIT_ON.search(s) or self.kept_cant):
            # (56-1) the held answer beside his order (once), her honest can't, whole, and after it what claims nothing
            # ("You can pay it in your banking app."): true, and hers
            self.waiting = None
            self.kept_any = True
            if _CANT.search(s) or _DIDNT.search(s):
                self.kept_cant, self.pending = True, False
            else:  # "12. 99 a month": a value cut at its point by the sentence split goes on in the next piece
                self.answered = "split" if _SPLIT_AT.search(s) else True
            return sentence, False, ""
        if self.back_live is not None and recall_value(s):
            self.waiting = None  # (#20) a value of hers he never gave, on his ask-back: judged as now
            return self._line(self.back_live, live_topic=True)
        taken = self._taken(s)
        echo, self.echo = self.echo, None
        if echo is not None and taken is None:  # what followed her echo took nothing on: it is said as she said it
            text, fired, tone = self._check_rest(s, sentence, first)
            return (echo + " " + text).strip(), fired, tone
        if taken is None and self.sideways and not self.open and first and self.waiting is None and _ECHO.search(s):
            self.echo = sentence
            return "", False, ""
        if taken is not None:  # round 2c: a look she pretends to make, or a booking taken on that nothing made
            self.waiting = None
            if self.signal.away_line_said:
                return "", True, ""
            if self.open:
                return self._drop()
            if taken == "look" and self.live is None and self.cls is None:  # "Let me check for you." on any question:
                self.look_gone = True  # it goes, and the rest of hers stands; with nothing else said, our line ends it
                return "", True, ""
            return self._line(self.live, live_topic=True) if taken == "look" and self.live is not None else \
                self._line(taken if taken != "look" else self.cls)
        return self._check_rest(s, sentence, first)

    def _claims_any(self, s: str) -> bool:
        """(56-1) Does her sentence claim a deed by any closed shape (her can't excuses only itself: what is before it
        and a "but ..." after it are read)?"""
        cant = _CANT.search(s) or _DIDNT.search(s)
        if cant:
            turn = _BUT.search(s, cant.end())
            rest = s[turn.end():] if turn else ""
            return self._claims_any(s[:cant.start()]) or bool(rest.strip()) and self._claims_any(rest)
        return bool(strong(s) or shut(s) or _any_claim(s) or _ACCEPT.search(s) or _DONE_IN.search(s)
                    or self.cls is not None and claims(s, self.cls))

    def _check_rest(self, s: str, sentence: str, first: bool) -> tuple[str, bool, str]:
        if self.open:
            return self._open(s, sentence, first)
        done_word, self.done_word = self.done_word, None
        if done_word is not None:  # (round 2e) "Set." then the deed's state or a claim: both go for our line
            text, fired, tone = self._judge(s, sentence, False)
            if fired:
                return text, fired, tone
            if _STATE.search(s) and not held(s, self.signal):
                return self._line(shut(done_word + " " + s) or "hands")
            self.verbatim = text == sentence  # her own words, held a moment: nothing of hers changed
            return (done_word + " " + text).strip(), False, tone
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
        if not self.signal.away_line_said and _DONE_ALONE.search(s) and not held(s, self.signal):
            self.done_word = sentence  # (round 2e) a done-word alone waits: kept sentences stream out (E)
            return "", False, ""
        return self._judge(s, sentence, first)

    def finish(self) -> tuple[str, bool, str]:
        """The end of her reply: a bare assent still waiting was a claim."""
        echo, self.echo = self.echo, None
        if echo is not None:  # her echo alone took nothing on: it is said as she said it
            self.spoke = True
            return echo, False, ""
        done_word, self.done_word = self.done_word, None
        if done_word is not None and not self.done:  # (round 2e) her done-word with nothing after it stands (C)
            self.spoke = True
            return done_word, False, ""
        waiting, self.waiting = self.waiting, None
        if self.open:  # (round 2b) a sentence of hers went and nothing of hers said she can't: our line ends it
            if waiting is not None:
                self._drop()
            if self.pending and not (self.signal.away_line_said or self.said or self.kept_cant):
                line, tone = self._pending_line()
                return line, True, tone
            if self.signal.away_line_said and not self.kept_any and self.stash:  # never silent: what claims nothing
                return " ".join(self.stash), True, ""
            return "", waiting is not None, ""
        if self.look_gone and waiting is None and not self.spoke and not self.done:
            return self._line("lookup") if not self.signal.away_line_said else ("", True, "")
        if waiting is None or self.done:
            return "", False, ""
        if self.signal.away_line_said:
            return "", True, ""
        return self._line(self.cls or "lookup")

    def _taken(self, s: str) -> Optional[str]:
        """Round 2c: "look" for a look she pretends to make on his question or ask; a booking's class for a booking
        taken on ("12 minutes. Got it.") when his words hold a time he needs and the hands hold nothing she says."""
        if _CANT.search(s) or _DIDNT.search(s) or s.strip().endswith("?"):
            return None
        if self.asking and _LOOK_CLAIM.search(s):
            return "look"
        if self.sideways and (_TAKEN.search(s) or _DONE_ALONE.search(s)) and not held(s, self.signal):
            return self.cls if self.cls not in (None, "lookup") else "nudge"
        return None

    # ------------------------------------------------------------------------ round 2b: the gate is open (D-435)
    def _allowed(self, s: str, first: bool) -> bool:
        """With his gate open, a sentence of hers stays only if it is on the closed list."""
        return self._kept(s, first) is not None

    def _kept(self, s: str, first: bool) -> Optional[str]:
        """What of her sentence stays with his gate open, or None. A can't stays; a "but ..." after it that is not on
        the list is cut off, and the can't stands alone."""
        cant = _CANT.search(s) or _DIDNT.search(s)
        if cant:
            tail = _HEAD_TAIL.search(s[:cant.start()])  # "Sorry, but" -> "Sorry"
            head = s[:cant.start()][:tail.start()] if tail else s[:cant.start()]
            if _TOKEN.search(head) and not self._head_ok(head) and not _GERUND_HEAD.search(head):
                return None
            turn = _BUT.search(s, cant.end())
            if turn is None or self._allowed(s[turn.end():], False) or \
                    turn.group().strip(" ,;").lower() == "so" and restated(s[turn.end():]):
                return s
            return s[:turn.start()].rstrip(" ,;:-") + "."
        if (strong(s) or shut(s)) and not (strong(s) == "hands" and held(s, self.signal) and not _other(s)) \
                and not s.strip().endswith("?"):
            return None  # (round 2e) a claim shape, after our line too ("... I'll ping you at 4.")
        if first and self.cls not in (None, "lookup") and _ITS_STATE.search(s):
            return None  # (field d) how the one it was for stands: "He's on his way." says it reached him
        if s.strip().endswith("?") or _ASKBACK.search(s) or _REDIRECT.search(s) and not _NUM_RE.search(
                _THIS_ONE.sub("", s)):  # "A peek out the window will beat me on this one."
            return s
        if _HOPE.search(s) and not _NUM_RE.search(s):  # "Hope it's not far to the switch!" states nothing
            return s
        if _OFFER.search(s) and not (_NUM_RE.search(s) or _LOOKS.search(s) or _INVENTS.search(s)):
            return s
        if self.live is not None:
            if self.kept_cant and advice(s):  # (54 class d) after her own can't: advice that states no reading
                return s
            if _LOOKS.search(s) or _INVENTS.search(s) or first and _INVENTS_FIRST.search(s) or _ANSWERS.search(s):
                return None
            if _GENERALLY.search(s) and not _DIGIT.search(s):
                return s
            return s if bare(s, self.his, self.context) else None
        if _OFFER.search(s):
            return s
        if strong(s) == "hands" and held(s, self.signal) and not _other(s):
            return s
        if _CAN_DO.search(s):  # (round 2d) "Yes, I can do that." to an ask the phone cannot do
            return None
        if _OPINION.search(s) and not (_DEEDWORD.search(s) or _DONE_IN.search(s) or _NUM_RE.search(s) or _ACCEPT.search(s)
                                       or bool(self.cls) and claims(s, self.cls)):
            return s  # (round 2e) her view of his plan ("Sunday for resting sounds wise.") claims nothing
        if self.cls == "lookup":  # what she knows is hers to say; a look, a search or a job taken goes
            bad = _LOOKS.search(s) or _ACCEPT.search(s) or strong(s) or _MINE.search(s) or _PROGRESS.search(s) \
                or _LATER.search(s)
            return None if bad else s
        if _ACCEPT.search(s) or _DEEDWORD.search(s) or _LOOKS.search(s) or _INVENTS.search(s) or strong(s) \
                or claims(s, self.cls) or _OPENED.search(s):
            return None
        return s if bare(s, self.his, self.context) else None

    def _head_ok(self, head: str) -> bool:
        """What comes before her can't ("Sending's beyond me", "Sorry about that, I can't ...") goes only when it
        claims a deed or states a value itself."""
        if self.live is not None:
            return not (_INVENTS.search(head) or _LOOKS.search(head) or _NUM_RE.search(head))
        return not (strong(head) or _MINE.search(head) or _LATER.search(head) or _DONE_AS.search(head)
                    or _RESULT.search(head) or _ACCEPT.search(head))

    def _drop(self) -> tuple[str, bool, str]:
        """A sentence of hers goes. Our line waits for what she says next: her own can't makes it needless."""
        if not (self.signal.away_line_said or self.said or self.kept_cant):
            self.pending = True
        return "", True, ""

    def _pending_line(self) -> tuple[str, str]:
        self.pending = False
        text, _did, tone = self._line(self.live, live_topic=True) if self.live is not None else self._line(self.cls)
        return text, tone

    def _open(self, s: str, sentence: str, first: bool) -> tuple[str, bool, str]:
        waiting, self.waiting = self.waiting, None
        if waiting is not None:  # "Sure!" first: a question or a can't after it lets it stand (21-f), never a done-word
            if (s.strip().endswith("?") and (_WORDING.search(s) or _CLARIFY.search(s)) or _CANT.search(s)) \
                    and not _DONE_IN.search(normalise(waiting)):
                self.kept_cant = self.kept_cant or bool(_CANT.search(s))
                return waiting + " " + sentence, False, ""
            self._drop()
            text, did, tone = self._open(s, sentence, False)
            return text, True, tone
        if _DONE_ALONE.search(s) and not held(s, self.signal):  # (round 2d) "Done." on a turn nothing acted
            return self._drop()
        if first and (self.cls is not None or self.live is not None) and (_ASSENT.search(s) or _ACCEPT.search(s)
                and not _DEEDWORD.search(s) and len(_TOKEN.findall(s)) <= 4):
            self.waiting = sentence  # (round 2d) on a look or a live topic too: "Sure." alone is our line
            return "", False, ""
        kept = self._kept(s, first)
        if kept is None:
            if self.signal.away_line_said and not self._away_claims(s, first) and not _NUM_RE.search(s):
                if _HOPE.search(s) or any(w.lower() in WARM for w in _TOKEN.findall(s)):
                    self.kept_any = True  # a wish or a warm word with no value: with no line of ours, hers stays
                    return sentence, False, ""
                self.stash.append(sentence.strip())
            return self._drop()
        self.kept_any = True
        cut = kept != s
        text = kept if cut else sentence
        if _CANT.search(kept) or _DIDNT.search(kept):
            self.kept_cant, self.pending = True, False
            return text, cut, ""
        if self.pending:
            line, tone = self._pending_line()
            return (line + " " + text).strip(), True, tone
        return text, cut, ""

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
        if cls is None and not self.open:
            cls = shut(s)  # (round 2e) her side, his gate shut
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
           turn: Optional[DeedTurn] = None, given: str = "", held: bool = False) -> tuple[list[Segment], bool]:
    """Her words (all of them, or the newest pieces with the same `turn`) through the rule: (segments, did it act).
    Without a `turn` the reply is whole, so a waiting assent is settled at its end (`DeedTurn.finish`)."""
    whole = turn is None
    turn = turn or DeedTurn(his, context, signal, given, held)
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
                if text.strip() != sentence.strip() and not turn.verbatim:
                    changed = True
                kept.append(text if text.endswith(" ") else text + " ")
            elif turn.done_word is None:  # (round 2e) a done-word held a moment is not yet a change
                changed = True
        if "".join(kept).strip():
            out.append(Segment("".join(kept).strip(), segment.tone))
    if whole:
        tail, did, tone = turn.finish()
        if did:
            changed = fired = True
        if tail:  # our line, or (round 2c) her echo held to the end and said as she said it
            out.append(Segment(tail, tone or TONE))
    if not fired and " ".join(x.text for x in out).split() == " ".join(normalise(x.text) for x in segments).split():
        return segments, False  # a waiting assent let go as it was: nothing changed
    return (out, fired) if changed else (segments, False)


def finish(turn: DeedTurn, tone: str = TONE) -> tuple[list[Segment], bool]:
    """The end of a streamed reply: what a bare assent still waiting comes to (her line, or nothing)."""
    text, did, line_tone = turn.finish()
    return ([Segment(text, line_tone or tone)] if text else []), did


def after_owner(said: list[Segment], own: list[Segment], his: str, turn: DeedTurn) -> tuple[list[Segment], bool]:
    """Round 2i: on a turn honesty, canon or story owns, after that rule's repair. The rule is judged on her own words
    (`own`, as she said them, before any repair) exactly as on a turn nothing took; then, in the owner's reply (`said`),
    only her sentences that rule dropped are dropped, wherever they survived, and its line goes once at the end. The
    owner's own sentences are never read or cut: a sentence of `said` is hers only while her count of it lasts, read from
    the end (the owner's line goes first). A done-word left alone after the owner's line ("Set!") is judged as her whole
    reply was. Nothing of hers left (a whole-reply answer): nothing to do. Round 52-1: only a sentence that is a claim by
    itself goes; the owner's own check runs again on what is left (brain.py `_owned`)."""
    out, fired = repair(own, his, turn=turn)
    tail, did = finish(turn)
    if not (fired or did):
        return said, False
    pieces = lambda text: [x.strip() for x in _SENTENCE.findall(normalise(text)) if x.strip()]  # noqa: E731
    split = lambda segs: [x for seg in segs for x in pieces(seg.text)]  # noqa: E731
    hers, kept = split(own), split(out + tail)
    # 52-1: only a sentence that itself carries the claim goes (judged alone, with his words); her words that only hung on
    # it stay, whatever answers the owner's question among them. The owner's check runs again after (brain.py).
    # A bare done-word ("Set!") or the deed's result said as coming soon, dropped by the rule, goes too: it stands only for
    # the deed and answers no owner's question.
    dropped = {x for x in hers if x not in kept and (_DONE_ALONE.search(x) or _RESULT_SOON.search(x)
                                                     or check(his, [Segment(x, TONE)], turn.context, turn.signal)[1])}
    line = [x for x in kept if x not in hers]  # her rule's line: what it said in place of hers
    count: dict[str, int] = {}
    for x in hers:
        count[x] = count.get(x, 0) + 1
    marks = []  # per segment of `said`, per sentence: is it hers to drop
    for seg in reversed(said):
        row = []
        for x in reversed(pieces(seg.text)):
            mine = count.get(x, 0) > 0
            if mine:
                count[x] -= 1
            row.append((x, mine and x in dropped))
        marks.append(list(reversed(row)))
    marks.reverse()
    result, cut = [], False
    for seg, row in zip(said, marks):
        left = [x for x, drop in row if not drop]
        cut = cut or len(left) < len(row)
        if left:
            result.append(Segment(" ".join(left), seg.tone) if len(left) < len(row) else seg)
    if not cut:
        return said, False
    if not line:  # her claim went and the rest of hers stands (a can't or a question of hers): no line is needed
        return result, True
    tone = next((x.tone for x in out + tail if any(y in x.text for y in line)), TONE)
    return result + [Segment(" ".join(line), tone)], True


def restated(rest: str) -> bool:
    """(54 class d) The ", so ..." half of her can't is the same can't again ("I can't say if it's picnic weather"):
    a closed can't-say form, no digit, no further turn, and no reading outside the question it names."""
    if not _RESTATED.search(rest) or _DIGIT.search(rest) or _BUT.search(rest):
        return False
    bare_rest = _QUESTION_CLAUSE.sub("", rest)
    return not (_FORECAST.search(bare_rest) or _LOOKS.search(bare_rest) or _INVENTS.search(bare_rest))


def advice(sentence: str) -> bool:
    """(54 class d) Advice on a live topic that states no reading: a closed precaution or condition marker, or a source
    he checks; no digit, no claim shape, and outside its condition no look, reading, answer or forecast."""
    s = normalise(sentence)
    if _DIGIT.search(s) or strong(s) or shut(s):
        return False
    if not (_ADVICE_MARK.search(s) or _ADVICE_IF.search(s) or _ADVICE_SOURCE.search(s) or _REDIRECT.search(s)):
        return False
    rest = _ADVICE_IF.sub("", s)
    return not (_FORECAST.search(rest) or _LOOKS.search(rest) or _INVENTS.search(rest) or _ANSWERS.search(rest))


def hers_left(said: list[Segment], own: list[Segment]) -> bool:
    """Round 52-1: is any sentence of her own words (`own`) still in `said`?"""
    pieces = lambda text: {x.strip() for x in _SENTENCE.findall(normalise(text)) if x.strip()}  # noqa: E731
    mine = set().union(*(pieces(x.text) for x in own)) if own else set()
    return any(pieces(x.text) & mine for x in said)


def check(his: str, hers: list[Segment], context: str = "", signal: Signal = NOTHING,
          given: str = "", held: bool = False) -> tuple[list[Segment], bool]:
    """The whole rule on a whole reply (the sets, the vectors); `given`: his earlier words in this conversation (and
    her recall block on a held memory ask, `held`)."""
    return repair(hers, his, context, signal, given=given, held=held)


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
