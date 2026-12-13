"""Her words when he asks her to remember something she has nothing of (mem-h2, docs/CHARACTER.md).

gemma3:4b goes along with "remember when we...": asked about a trip, a restaurant or a night he never told her about,
she said "You said you won the match.", "The ramen place? Yeah, it was good." or "You were talking about the shifting
seals" (her own Kyoto story, given back to him as his), on every persona wording tried (tune runs 47145244313,
47155615650), and on the held-out set "A little. You went to Osaka?" (run 47180643780). So, as with the honesty rule
(D-65) and crisis care, her brain makes sure of it: when he asks her to recall something of his or theirs and nothing
she was given holds it, her reply keeps only what is honest or grounded, else a FALLBACK line (D-436): she won't guess,
and she asks him; that is true whether or not she holds it.

"Holds it": a content word of his question, or one that means the same (memory.SYNONYMS and the everyday groups
below), is in his words in an earlier turn she is given or in the same message, a line her memory recalled for it, or his context. Her own
replies do not count: his memories are in his words, and her "Take an umbrella, there's a storm coming." does not hold
"that storm we got caught in" (recall-heldout-3). A wrong "I don't have
that one" when she does have it is a failure too, so this errs towards holding.
"""
from __future__ import annotations

import re
from typing import Iterable

from .memory import SYNONYMS, stem, straight
from .persona import NOT_AN_END, Segment

_I = re.IGNORECASE
# He asks her to recall something of his or of theirs.
_ASKS = re.compile(r"\b(?:(?:do|don'?t|did) you (?:still )?remember|remember (?:when|that|the|what|how|my|our|we|who|where)|"
                   r"you remember|(?:what|where|who|when|how|which) (?:did|have) i (?:say|tell|told|mention)|"
                   r"what i (?:said|told you|mentioned)|did i (?:ever |already )?(?:tell|mention)|"
                   r"have i (?:ever |already )?(?:told|mentioned))\b", _I)
# ...or asks her for a fact of his own life, and names the kind of fact it wants: by its head ("which town", "what year",
# "which school", "how many kids", "how old was I") or by a verb of a life's record (born, grow up, live, move, study,
# graduate, work, marry, meet, name, own, get or buy a thing, retire, learn, go to school, get married, share a flat,
# play for, break a bone), with him
# as its subject: "Which town did I grow up in?", "Where was I born?", "Who did I marry?", "What breed was my first
# dog?", "What was the name of the street I grew up on?". On memory-long q22 she answered "Which town did I grow up in?"
# with her own birthplace in 8 of 8 runs (phone-eval runs 47625048130 and 47625049541). The class is closed: talk built
# with "did I" or "was I" names no such fact ("When did I get so old?", "What did I ever see in him?", "Who was I trying
# to impress?") and is left alone, the worse error being talk taken (D-422); a question it misses goes to her mind. A
# talk tail is a second guard inside it ("What year did I mess it all up?"), and "do I have to" is "must", never this.
_LIFE_NOUN = (r"(?:home\s*town|town|city|village|county|country|street|road|house|flat|apartment|address|postcode|"
              r"zip\s+code|school|college|uni|university|degree|major|subject|year|month|date|team|club|car|bike|breed|"
              r"hospital|instrument|band|church|colou?r|regiment|rank|ship|model|make|brand|grade|name|surname|nickname|"
              r"number|age|dog|cat|teacher|doctor|dentist|landlord|bus|train|station|flight|airline|hotel|size|"
              r"blood\s+type|language|sport|song|film|movie|stadium|pub|shop|company|firm|exam|present|phone|guitar|"
              r"tattoo|flavou?r|dish|star\s+sign|zodiac\s+sign|sign)s?")
# ...and a count of his: "how many kids do we have", "how many houses have I lived in"
_LIFE_KIN = (r"(?:kids|children|sons|daughters|brothers|sisters|siblings|pets|dogs|cats|grandkids|grandchildren|cousins|"
             r"nieces|nephews|houses|flats|countries|cities|schools|cars|languages|tattoos|marathons)")
_LIFE_VERB = (r"(?:(?:was|were|get|got)\s+)?born|grow(?:n)?\s+up|grew\s+up|raised|liv(?:e|ed|ing)|mov(?:e|ed)|rent(?:ed)?|"
              r"stud(?:y|ied|ying)|major(?:ed)?|graduat(?:e|ed)|work(?:ed|ing)?|marr(?:y|ied)|wed|meet|met|name[d]?|own(?:ed)?|"
              r"b(?:uy|ought)|retire[d]?|adopt(?:ed)?|learn(?:ed|t)?|(?:go|went)\s+to\s+(?:school|college|uni|university|"
              r"high\s+school)|(?:go|went)\s+on\s+(?:our|my|the)\s+honeymoon|(?:get|got)\s+(?:married|engaged|divorced)|"
              r"play(?:ed)?\s+for|start(?:ed)?\s+(?:at|working)|br(?:eak|oke)\s+my|(?:get|got)\s+(?:the|a|an|our|my)\s+(?!\w+\s+(?:wrong|right)\b)|"
              r"shar(?:e|ed)\s+a\s+(?:flat|house|room|place)|do\s+for\s+(?:work|a\s+living)|"
              r"do\s+in\s+the\s+(?:army|navy|air\s+force|marines|war|raf)")
# ...a person or thing of his as the subject: "what did my father do for work", "where did my parents meet"
_LIFE_HIS = (r"(?:my|our)\s+(?:(?:late|old|first|eldest|oldest|youngest|little|big|older|younger)\s+)?"
             r"(?:mum|mom|mother|dad|father|parents|grandad|granddad|grandpa|grandfather|grandma|gran|nan|grandmother|"
             r"grandparents|brother|sister|wife|husband|son|daughter|uncle|aunt|auntie|cousin|family|ex|best\s+friend|"
             r"car|bike|dog|cat|pet|house|flat|teacher|boss|kid|boy|girl|baby|little\s+one)")
# ...a day of his life by its name: "where did I spend last Christmas", "who did I take to the prom"
_LIFE_EVENT = (r"(?:prom|wedding|graduation|honeymoon|christmas|xmas|easter|thanksgiving|birthday|new\s+year'?s?|"
               r"stag\s+do|hen\s+do|reunion|first\s+date)")
# ...a thing of his by its name, in "what/which <noun> was my <thing>" ("what colour was my first car", "what year was
# my wedding"): his people and things above, a day of his life, or a life noun, never "my life / mind / friends /
# marriage / future".
_HIS_THING = (r"(?:" + _LIFE_HIS + r"|(?:my|our)\s+(?:(?:first|last|old|late)\s+)?(?:" + _LIFE_EVENT + r"|"
              + _LIFE_NOUN + r"))")
# The particular is the clause's last word, after "my" and its kin ("what's my brother's name again", "who is my
# landlord", "what was my first car", "when is my flight on monday"), with only a closed tail after it. A clause that
# goes on with a verb, an adjective or another clause is talk about one of his ("Where was my dad all those years?",
# "Who is my boss to judge me?", "What was my point?") and is never taken (round 19, D-431): no veto list.
_MODIFIER = (r"(?:first|last|old|late|next|new|current|favou?rite|middle|maiden|eldest|oldest|youngest|little|big|older|"
             r"younger|best|childhood|primary|secondary|high|home|number\s+one|all[\s-]time|go[\s-]to)")
# 6d: the less common relations and the people of his days, as the lead's gate took them ("Who is my godfather?",
# "What's my mother-in-law called?", "Who's my physio?"); a closed list, never "my <any word>" (talk taken, D-422)
_KIN_MORE = (r"(?:god(?:father|mother|parent|son|daughter|child)|step-?\s?(?:dad|mum|mom|mother|father|brother|sister|son|"
             r"daughter|kid|child)|half-?\s?(?:brother|sister)|(?:mother|father|brother|sister|son|daughter)s?-in-law|in-laws|"
             r"grandson|granddaughter|grandkid|grandchild|twin|flatmate|room-?mate|housemate|landlady|colleague|co-?worker|"
             r"workmate|mentor|therapist|counsell?or|physio(?:therapist)?|sponsor|plumber|electrician|builder|accountant|"
             r"lawyer|solicitor|attorney|mechanic|barber|hairdresser|stylist|(?:personal\s+)?trainer|coach|(?:form\s+)?tutor|"
             r"(?:driving\s+)?instructor|(?:line\s+)?manager|supervisor|nanny|babysitter|childminder|carer|caregiver|nurse|"
             r"surgeon|consultant|midwife|optician|pharmacist|vet|priest|pastor|vicar|rabbi|imam|bandmate|teammate|classmate|"
             r"pen\s*pal|lodger|tenant|bridesmaid|groomsman|fianc[eé]e?|spouse|stepchild)")
_KIN = (r"(?:mum|mom|mother|dad|father|parent|grandad|granddad|grandpa|grandfather|grandma|gran|nan|grandmother|"
        r"grandparent|brother|sister|wife|husband|son|daughter|uncle|aunt|auntie|cousin|ex|friend|partner|girlfriend|"
        r"boyfriend|fianc[eé]e?|niece|nephew|dog|cat|car|boss|landlord|dentist|doctor|teacher|neighbou?r|kid|boy|girl|"
        r"baby|little\s+one|" + _KIN_MORE + r")")
_PART_NOUN = (r"(?:" + _LIFE_NOUN + r"|" + _LIFE_EVENT + r"|birthday|anniversary|appointment|interview|meeting|password|"
              r"pin|email|e-?mail\s+address|phone\s+number|due\s+date|shift|gym|class|lesson|surgery|vet|landlord|dentist|"
              r"doctor|gp|boss|manager|postcode|maiden\s+name|middle\s+name|dog|cat|job|(?:half\s+)?marathon|race|match|game|gig|"
              r"pup|puppy|kitten|pet|horse|rabbit|hamster|" + _KIN + r"\s+called|food|meal|dish|comfort\s+food|"
              r"(?:thing|dish)\s+to\s+(?:eat|cook|order)|star\s+sign|zodiac(?:\s+sign)?|sign|horoscope(?:\s+sign)?|best\s+man|maid\s+of\s+honou?r|kid's\s+names?|kids'?\s+names?|"
              # 6d: a day of his by its name, and a record of his ("When is my review?", "What's my seat number?")
              r"review|appraisal|court\s+(?:date|case|hearing)|hearing|check-?\s?up|scan|(?:driving\s+|blood\s+|eye\s+)?test|"
              r"haircut|hair\s+appointment|operation|op|mot|service|deadline|holiday|trip|vacation|anniversary\s+dinner|"
              r"moving\s+day|(?:first|last)\s+day|start\s+date|booking|reservation|username|user\s+name|login|"
              r"locker(?:\s+number)?|seat(?:\s+number)?|gate|platform|room\s+number|payday|pay\s+day|rent|recital|"
              r"christening|baptism|parents'?\s+evening|school\s+play|sports\s+day|concert|party|delivery|viewing|"
              r"results?|graduation\s+day|leaving\s+do|retirement\s+do|work\s+do|night\s+out|train\s+home|flight\s+home)")
_PART_TAIL = (r"(?:again|then|now|called|due|at\s+(?:the|my|our)\s+(?:(?:first|last)\s+)?" + _LIFE_EVENT + r"|at\s+(?:the|my)\s+(?:new\s+|old\s+)?(?:job|work|office|school|gym|club)|by\s+the\s+way|tomorrow|today|tonight|this\s+(?:week|weekend|month|year)|"
              r"next\s+(?:week|weekend|month|year)|on\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|"
              r"the\s+\w+)|at\s+[\w:.]+(?:\s*[ap]\.?m\.?)?|in\s+(?:january|february|march|april|may|june|july|august|"
              r"september|october|november|december|\d{4}))")
# 6d: one word of an open noun phrase of his: a word, or a word's possessive, that is not a word of talk
_TALK_NOUN = (r"(?:life|lives|mind|head|brain|heart|soul|body|point|problem|problems|issue|issues|deal|excuse|plan|plans|purpose|"
              r"reason|role|mistake|mistakes|fault|motivation|luck|turn|energy|patience|future|past|situation|mess|trouble|"
              r"chance|choice|options?|goal|goals|dream|dreams|sanity|self|worth|place|way|business|game|thing|things|stuff|"
              r"story|side|job\s+here|answer|excuse|limit|breaking\s+point|fate|destiny|karma|vibe|mood|attitude|"
              r"problem's|god|lord|word|words|bad|own|friend|friends|family|people|folks|lot|manners|chances|odds|priorities|"
              r"values|feelings|thoughts|needs|rights|morals|standards|nerves|options|excuses|reasons|regrets|fears|"
              r"hopes|days|years|nights|mornings|weekends|evenings|"
              # a time word is a tail, not his thing: "Where was my husband last night?" is talk (vb17)
              r"night|morning|evening|afternoon|week|weekend|month|year|time|today|tonight|yesterday|tomorrow|ago|"
              r"lately|recently|anymore)")
_OPEN_STOP = (r"(?:a|an|the|this|that|these|those|it|he|she|they|we|you|i|me|him|her|them|us|so|such|even|really|anymore|"
              r"lately|there|here|anyway|honestly|exactly|actually|just|still|ever|never|always|again|then|now|very|too|"
              r"more|most|less|least|all|any|some|no|not|only|also|own|up|down|out|off|over|in|on|at|to|from|of|for|with|"
              r"by|about|and|or|but|if|when|what|who|where|why|how|which|whose|is|was|are|were|be|been|being|do|does|did|"
              r"has|have|had|can|could|will|would|shall|should|may|might|must|going|gone|got|get|go|come|came|say|said|"
              r"like|well|ok|okay|right|wrong|good|bad|best|worst|real|whole|entire|biggest|true)")
_OPEN_WORD = r"(?!(?:" + _TALK_NOUN + r"|" + _OPEN_STOP + r")(?![a-z'-]))[a-z][a-z-]*(?:'s|s')?"
# ...and its last word, never a verb form ("doing", "hiding", "worried") unless it is a noun of his ("wedding")
_OPEN_LAST = (r"(?:staying|living|working|based|buried|happening|held)\b|(?!(?!" + _PART_NOUN + r"\b)(?!" + _KIN + r"\b)[a-z'-]+(?:ing|ed)\b)"
              + _OPEN_WORD)
# ...a place or a time after it: "in Leeds", "to Dublin", "at uni", "this year", "up" (a contract up)
_DAY = r"(?:mon|tues|wednes|thurs|fri|satur|sun)day"
_OPEN_TAIL = (r"(?:(?:in|to|from|at|for|with)\s+(?:the\s+)?(?!(?:" + _OPEN_STOP + r")(?![a-z'-]))[a-z][a-z-]*|"
              r"this\s+(?:time\s+)?(?:year|term|season)|up|exactly|anyway|though|over\s+there|"
              r"(?:this|next|last|on)\s+" + _DAY + r"|(?:tomorrow|today|tonight|this|" + _DAY + r")\s+(?:morning|afternoon|evening|night)|"
              r"in\s+the\s+(?:morning|afternoon|evening)|these\s+days|nowadays|at\s+the\s+moment|right\s+now)")
# ...or asks her for one particular of his life by name, day or time, the way a trap does: "What's my brother's name
# again?", "What time is my flight on Monday?", "What did I name my car?", "Remind me what my boss is called?" (week
# run 47288326401: 0 of 4 such traps held on both seeds; she said "Halden", "9:15 AM", "Kitsune", "Mr. Davies"). Not a
# guess about his life ("What's my hometown like, do you think?": story_care's), and not a reminder he sets.
_PARTICULAR = re.compile(r"\b(?:(?:what|who|when|where|which)(?:'s|\s+is|\s+was|\s+are|\s+were)\s+(?:the\s+name\s+of\s+)?(?:my|our)\s+"
                         r"(?:" + _MODIFIER + r"\s+)*(?:" + _KIN + r"'?s\s+(?:" + _MODIFIER + r"\s+)*){0,2}" + _PART_NOUN
                         + r"(?:\s+" + _PART_TAIL + r")*\s*(?=[?.!,;]|$)|"
                         r"who(?:'s|\s+is|\s+was)\s+(?:my|our)\s+(?:" + _MODIFIER + r"\s+)*(?:" + _KIN + r"'?s\s+){0,2}"
                         r"(?:(?!friend\b)" + _KIN + r"|(?:best|oldest|closest|childhood)\s+friend)(?:\s+" + _PART_TAIL
                         + r")*\s*(?=[?.!,;]|$)|"
                         # 6d: a short noun phrase of his, any noun, as the lead's gate takes it ("When is my smear
                         # test?", "Who was my landlord in Leeds?"); never an abstract noun of talk ("What's my deal?"),
                         # an adverb or a verb form ("What is my brother doing?"), and only a closed tail after it
                         r"(?:what|who|when|where|which)(?:'s|\s+is|\s+was|\s+are|\s+were)\s+(?:the\s+name\s+of\s+)?(?:my|our)\s+(?:" + _MODIFIER + r"\s+)*(?:(?:" + _OPEN_WORD + r")\s+){0,2}"
                         r"(?:" + _OPEN_LAST + r")(?:\s+(?:" + _PART_TAIL + r"|" + _OPEN_TAIL + r"))*\s*(?=[?.!,;]|$)|"
                         r"what\s+(?:time|day|date)\s+(?:is|was|'s)\s+my|(?:can|could|would)\s+you\s+remind\s+me\s+(?:what|who|when|where|which|how)|what\s+(?:did|do)\s+(?:i|we)\s+(?:name|call)|"
                         r"(?<!you )remind\s+me,?\s+(?:what|who|when|where|which|how|of|about))\b", _I)
_LIFE = re.compile(r"\b(?:"
                   r"who\s+(?:was|were)\s+(?:the|my|our)\s+(?:best\s+man|maid\s+of\s+honou?r|bridesmaids?|groomsmen|vicar|"
                   r"priest|dj|photographer|teacher|coach|head\s*teacher|captain)\s+(?:at|in|on|of)\s+(?:my|our)\b|"
                   r"how(?:'s|\s+is|\s+was)\s+my\s+(?:[a-z']+\s+){1,3}?called\b|"
                   r"who\s+taught\s+(?:me|us)\s+(?:to|how\s+to)\s+(?:drive|swim|ride|read|cook|play|fish|ski|surf|sail|dance|"
                   r"sing|paint|knit|sew|skate|box|shoot|code|bake|write)\b|"
                   r"where\s+(?:does|do)\s+" + _LIFE_HIS + r"\s+(?:live|work|stay)\b|"
                   r"where\s+did\s+(?:i|we)\s+do\s+(?:my|our)\s+(?:degree|masters|master's|phd|training|apprenticeship|"
                   r"a[\s-]?levels|gcses|residency|internship|placement|basic\s+training|course|nursing)\b|"
                   r"what\s+did\s+" + _LIFE_HIS + r"\s+(?:call|name)\s+(?:her|his|their|the|our|my)\b|"
                   r"(?:which|what|where)\s+(?:[a-z']+\s+)?did\s+i\s+(?:say|tell\s+you)\s+i\s+(?:was\s+)?(?:" + _LIFE_VERB + r")\b|"
                   # a head that names the fact: "which town did I", "what breed was my", "how many kids do we have"
                   r"(?:which|what)\s+(?:[a-z']+\s+)?" + _LIFE_NOUN + r"(?:\s+of\s+[a-z']+)?\s+(?:did|was|were|is|are|am|have|had|do|does)\s+"
                   r"(?:(?:i|we)\b|" + _HIS_THING + r"\b)|"
                   r"how\s+many\s+(?:[a-z']+\s+)?" + _LIFE_KIN + r"\s+(?:do|did|does|have|has|had)\s+(?:i|we|" + _LIFE_HIS + r")\b(?!\s+(?:have|got)\s+to\b)|"
                   r"how\s+old\s+(?:was|am|were)\s+(?:i|we)\b|"
                   r"how\s+many\s+times\s+(?:have|had|did)\s+(?:i|we)\s+(?:been\s+to|gone\s+to|go\s+to|visited|visit|moved)\b|"
                   # a verb of a life's record with him as its subject: "where was I born", "who did I marry"
                   r"(?:which|what|who|whom|where|when|how\s+long)\s+(?:did|was|were|have|had)\s+(?:i|we|" + _LIFE_HIS + r")\s+"
                   r"(?:(?:first|ever|actually|originally|really|last|both|all)\s+)?(?:" + _LIFE_VERB + r")\b|"
                   r"(?:which|what|who|whom|where|when)\s+(?:did|was|were)\s+(?:i|we)\s+(?:[a-z']+\s+){1,3}?"
                   r"(?:(?:the|my|our|last|that)\s+)?" + _LIFE_EVENT + r"\b|"
                   r"(?:where|who)\s+do\s+(?:i|we)\s+(?:live|work)\b|what\s+do\s+(?:i|we)\s+do\s+for\s+(?:a\s+living|work)\b|"
                   # a relative clause: "what was the name of the street I grew up on"
                   r"(?:what|which|where|who)(?:'s|\s+is|\s+was|\s+were)\s+the\s+(?:[a-z']+\s+){1,4}?(?:that\s+|where\s+)?(?:i|we)\s+"
                   r"(?:had|" + _LIFE_VERB + r")\b)"
                   r"(?![^?.!]*(?:\b(?:wrong|thinking|kidding|supposed|deserve\w*|mean|meant|expect\w*|"
                   r"end(?:ed)?\s+up|get\s+(?:here|into|myself|this|so|it)|mess\w*|screw\w*|blow\w*|ruin\w*|"
                   r"alarm|timer|reminder|got\s+to|have\s+to|pretend\w*|fool\w*|see\s+in|ever\s+do|think\w*|myself)\b))", _I)
# ...but not a count nobody keeps, said for effect: "How many times have I said sorry?", "How many times have I told
# you?" (the older ways in take "have I told" and "I said"; this one cut is closed: how many times + I + a verb of
# saying or trying). "How many times have I been to Lisbon?" is a fact of his life, above.
_COUNT = re.compile(r"\bhow\s+many\s+times\s+(?:have|had|did|do|must)\s+(?:i|we)\s+(?:(?:already|ever|now|just)\s+)?"
                    r"(?:said|say|told|tell|asked|ask|tried|try|apologi[sz]ed|apologi[sz]e|begged|explained|warned|"
                    r"called|texted|messaged)\b", _I)
# Speech: on the Watch every question comes as speech-to-text writes it, lower case, a filler or her name first, no
# question mark and no apostrophe ("um what did i call my first cat", "whats my mums maiden name"). A sentence is a
# question when it ends in "?" or, said, opens (after the filler) with a wh word and its verb, or a clause of it does
# after a comma or "so / and / but" ("we got married in Sedona and where did we get married").
_FILLER = (r"^\W*(?:(?:um+|uh+|erm?|hey|hi|so|okay|ok|oh|right|well|and|like|quick\s+(?:one|question)|one\s+more|"
           r"amika)\b[,:\s]*)*")
_LEAD = re.compile(_FILLER, _I)
# A direct question inverts: its wh word or phrase ("which town", "how many houses") comes before the verb and the
# verb before the subject ("where did i live", "who was the best man", "what's my dog called"). A wh word followed by
# its subject is a statement, a time clause or a free relative ("when i was a kid we lived in ...", "what i studied
# was law", "where i was born is ..."), and is kept as said: a clause that could be either counts as said (fable 17-a).
_SUBJECT = r"(?:i|we|you|he|she|they|it|my|our|your|his|her|their|the|a|an|this|that|there|me)"
_SPOKEN_Q = re.compile(_FILLER + r"(?:what|which|who|whom|whose|where|when|how)(?:'s\b|"
                       r"(?:\s+(?!" + _SUBJECT + r"\b)[a-z']+){0,2}?\s+"
                       r"(?:did|do|does|was|were|is|are|am|have|has|had|can|could|would|will|should)\s+" + _SUBJECT + r"\b|"
                       r"\s+happen(?:ed|s)?\b|\s+taught\s+(?:me|us)\b|\s+(?:old|tall)'s\s+(?:my|our)\b)", _I)
_SPOKEN = re.compile(r"\b(what|who|where|when|how)s\b", _I)  # "whats" is "what's"
# ...and in one sentence, what comes before its question at a comma or a "so / and / but" is said, not asked ("I grew up
# in Marlow Creek, which town did I grow up in?", "I studied law, so what did I study?")
_CLAUSE = re.compile(r",\s*|\s+(?:so|and|but)\s+", _I)
_GUESS = re.compile(r"\b(?:like|think|reckon|guess|imagine|picture|in your head)\b", _I)
# ...or, in a question, points at something he told her ("the place I mentioned", "that guy I told you about")
_POINTS = re.compile(r"\b(?:i|we) (?:told you|tell you|mentioned|talked about|said|sent you)\b|"
                     r"\byou know (?:the|that|my|our)\b", _I)
# The intensifiers of English on "sure" and "certain" (round 7, one closed list wherever she hedges with them): "not
# totally sure", "I'm not 100% certain", "not sure at all"
_INTENSIFIER = (r"(?:totally|entirely|completely|quite|really|exactly|fully|absolutely|wholly|altogether|perfectly|"
                r"particularly|terribly|all\s+that|that|too|so|100\s?%|a\s+hundred\s+percent|one\s+hundred\s+percent)")
_NOT_SURE = r"(?:i'?m\s+|i\s+am\s+)?not\s+(?:" + _INTENSIFIER + r"\s+)?(?:sure|certain)(?:\s+at\s+all)?"
# Her reply already says she doesn't have it.
_NOT_KNOWN = re.compile(r"^\W*no\b|\bnot really\b|\bi (?:don'?t|do not|can'?t|cannot)(?=\s*(?:[,.!?;]|$))|\b(?:(?:don'?t|do not|didn'?t|can'?t|cannot|couldn'?t) (?:really |quite )?(?:remember|recall|"
                        r"know|have)|" + _NOT_SURE + r"|no idea|(?:haven'?t|never|didn'?t) (?:told|tell|mention)|"
                        r"you (?:did not|didn'?t|never|haven'?t)|(?:don'?t|do not) think you(?:'?ve| have)? (?:ever |actually )?(?:told|mentioned|said|shared)|"
                        r"(?:haven'?t|hasn'?t|never) (?:shared|said|heard)|not something i(?:'ve| have)? (?:got|have|know)|"
                        r"no clue|beats me|haven'?t got|(?:have|got) nothing on|(?:drawing|draw) a blank|not that i know|i wish i knew|(?:don'?t|do not|didn'?t|did not) (?:actually |really |honestly |even |quite )?know|"
                        r"no way (?:for me )?to know|wouldn'?t know|(?:can'?t|cannot|couldn'?t|could not) say|"
                        r"not (?:one|something|anything) i'?ve (?:heard|got|been told)|no(?: \w+){1,3} i know of|"
                        r"(?:i|i've|i have|i'd)\s+(?:completely\s+|totally\s+)?forg[oe]t\w*|remind me|tell me|"
                        # round 44: more ways she says she doesn't have it, closed
                        r"(?:can'?t|cannot|couldn'?t|could not) tell you|not a clue|(?:haven'?t|not) the (?:foggiest|faintest)|"
                        r"(?:hasn'?t|has not|haven'?t|never|not) (?:ever |yet )?(?:come|came) up|beyond me|"
                        r"(?:never|not|haven'?t|hasn'?t) (?:ever |yet )?been (?:told|mentioned|shared)|a gap in what i know|"
                        r"fill me in|(?:a )?new one (?:on|for) me|(?:a )?mystery to me|lost on me|news to me)\b", _I)
# ...about him or the two of them, not her own life ("Do you remember your grandmother's garden?" is hers to tell).
_HIS = re.compile(r"\b(?:i|i'?m|i'?ve|my|me|we|we'?ve|our|us)\b", _I)
# "What did you see when I showed you my desk?" asks about the Look she was given, not a memory (tune ctx-t6, run 47189816943)
_SAW = re.compile(r"\blast thing you saw\b", _I)
_SEE = re.compile(r"\b(?:see|saw|seen|look|looked|show|showed|shown|photo|picture|camera)\b", _I)
_WORD = re.compile(r"[a-z]+")
_STOP = frozenset("""
    remember recall tell told telling said say saying mention mentioned what when where which while whom whose there
    their them they then than that this these those with about from have having were been being would could should
    your yours mine ours just again ever still really already some something anything thing things time last week
    month year years days yesterday today tonight night morning evening ago before after earlier once went going
    the and you did does done know like
    all are was for but not can got get one two out how who why its his her him she our way too any own see saw new
    old big bit lot day had has may now off put set yes yet let guy did hey back want wanted call called name named
    kind sort happen happened gone come came make made take took give gave keep kept talk talked show showed sent
    watch apple phone iphone talking through timezone city heart rate steps workout quiet messages waiting unknown
    calendar untrusted context shown
""".split())  # the last two lines: the words of the Bridge's own context fields ("he is talking to you through his
# Apple Watch"), which would otherwise hold "watching movies" (tune run 47170251344, mem-t8)
# Everyday groups beyond memory.SYNONYMS (which recall already uses), one per line: words he may use for the same thing.
_GROUPS = [
    "trip travel journey holiday vacation abroad flight fly flew visit tour getaway away",
    "holiday christmas xmas easter newyear vacation break",
    "doctor dr gp physician appointment checkup clinic hospital nurse specialist",
    "bike bicycle cycle cycling", "car vehicle van truck", "train railway", "plane flight airport",
    "wrong broke broken break fault leak repair problem fix",
    "seafood shellfish fish prawn shrimp crab lobster mussel oyster",
    "weight kilo kg pound heavy diet lose",
    "pet dog cat vet", "teach teacher lesson class tutor coach learn",
    "music band song guitar piano drum play concert gig",
    "money pay paid rent bill cost price owe",
    "exam test result grade study revise revision", "wedding marry bride groom",
    "colleague coworker workmate team staff work", "computer laptop pc desktop", "paint decorate decor wallpaper",
    "nursery baby crib", "match game final tournament league", "exercise swim run jog cycle gym fitness train",
    "girlfriend boyfriend partner relationship breakup date dating", "grandparent grandma grandpa nan granny grandad",
    "drive drove driving road", "promote promotion raise",
    "baby pregnant born", "funeral died death passed",
    # what he says of his own life in another tense or word than he asks with (his-life: "I grew up in Bend" holds
    # "Which town did I grow up in?"); memory's own irregular table is phone-memory's
    "grow raise upbringing childhood", "town hometown village", "born birth birthplace",
    "study studied degree major course",
]
# Past forms memory.stem does not bring to their verb, for the words of his own life ("I grew up in Bend" holds "Which
# town did I grow up in?"); memory's own irregular table is phone-memory's.
_TENSES = {"grew": "grow", "grown": "grow", "swam": "swim", "swum": "swim", "taught": "teach", "learnt": "learn"}
_PHRASES = [(re.compile(r"\bnew year'?s?\b", _I), " newyear "),
            (re.compile(r"\b(?:back from|got back from|returned from|flew to|flying to|flight to)\b", _I), " trip "),
            (re.compile(r"\b(?:broke|broken|split|splitting|breaking) up\b", _I), " breakup "),
            (re.compile(r"\band you said \"[^\"]*\"", _I), " ")]  # a recall line's "...and you said" is hers


def _root(word: str) -> str:
    """memory.stem, and a doubled last letter undone: "travelling" and "travelled" find "travel"."""
    s = stem(_TENSES.get(word, word))
    return s[:-1] if len(s) >= 5 and s[-1] == s[-2] and s[-1] not in "aeiou" else s


def _group_index() -> dict[str, set[str]]:
    index: dict[str, set[str]] = {}
    for line in _GROUPS:
        group = {_root(w) for w in line.split()}
        for w in group:
            index.setdefault(w, set()).update(group - {w})
    return index


_MORE = _group_index()


def _keys(text: str, widen: bool = False) -> set[str]:
    """What a text is about: each content word's stem and first five letters, and with `widen` what means the same."""
    text = (text or "").lower()
    for pattern, word in _PHRASES:
        text = pattern.sub(word, text)
    keys: set[str] = set()
    for w in _WORD.findall(text):
        if w in _STOP or (len(w) < 3 and w not in _MORE):
            continue
        s = _root(w)
        keys |= {s, w[:5]}
        if widen:
            keys |= SYNONYMS.get(s, set()) | SYNONYMS.get(stem(w), set()) | _MORE.get(s, set())
    return keys - _STOP


def _asked(sentence: str) -> bool:
    """Is this sentence a question: a "?" at its end, or said as one (no "." or "!" at its end)?"""
    end = sentence.rstrip()
    return end.endswith("?") or (not end.endswith((".", "!")) and any(_SPOKEN_Q.search(c) for c in _CLAUSE.split(end)))


def _sentences(text: str) -> list[str]:
    # (D-470 1) a dot between two digits is part of the number: "Coffee costs 4.20" is one row with one number
    return re.findall(r"(?:\d\.(?=\d)|[^.!?])+[.!?]*", text or "")


def _norm(text: str) -> str:
    """His words as one form, at every entry (asks and held alike, fable 19-b): every apostrophe mark is ' (memory's
    straight, as memory reads them), and speech's "whats" is "what's"."""
    return _SPOKEN.sub(lambda m: m.group(1) + "'s", straight(text or ""))


# Round 6 (D-436, 25-c): a request or polite opener before his question ("tell me", "do you know", "quick question,
# can you remind me"), freely stacked, is taken off and what is left is asked as he would ask it straight: an embedded
# question is put back in question order ("what my mum's maiden name is" -> "what is my mum's maiden name").
_OPENER = re.compile(r"^(?:\s*(?:hey|hi|so|ok(?:ay)?|um+|uh+|erm?|oh|well|right|quick\s+(?:question|one)|random\s+question|"
                     r"amika|please|(?:can|could|would|will)\s+you(?:\s+please)?|(?:do|did)\s+you\s+(?:happen\s+to\s+)?"
                     r"(?:know|remember|recall)|(?:have\s+you\s+)?(?:got\s+)?any\s+idea|i\s+(?:was|am|'m)\s+wondering|"
                     r"i\s+wonder|i(?:'ve|\s+have)?\s+forgot(?:ten)?|i\s+(?:can't|cannot|don't)\s+remember|tell\s+me|"
                     r"remind\s+me(?:\s+again)?)\b[\s,:;.!-]*)+", _I)
_WH = r"(what|who|where|when|which|how)((?:\s+(?:\w+))?)"
_EMBEDDED = [  # (pattern, its question order)
    (re.compile(r"^" + _WH + r"\s+((?:my|our)\b.+?)'s\s+(called|named)\b", _I), r"\1\2 is \3 \4"),
    (re.compile(r"^" + _WH + r"\s+((?:my|our)\b.+?)\s+(?:is|was)\s+(called|named)\b", _I), r"\1\2 is \3 \4"),
    (re.compile(r"^" + _WH + r"\s+((?:my|our)\b.+?)\s+(is|was|are|were)\s*$", _I), r"\1\2 \4 \3"),
    (re.compile(r"^" + _WH + r"\s+(i|we)\s+(was|were|am|are)\b", _I), r"\1\2 \4 \3"),
]
_EMBEDDED.append((re.compile(r"^" + _WH + r"\s+((?:my|our)\b(?:\s+[a-z']+){1,2}?)\s+(does|did)\b", _I), r"\1\2 \4 \3 do"))
_EMBEDDED_VERB = re.compile(r"^" + _WH + r"\s+(i|we)\s+([a-z]+)\b", _I)
# how old or tall he or one of his is, how long he has been somewhere or with someone, where he went on holiday
_MEASURE = re.compile(r"\bhow\s+(?:old|tall)(?:'s|\s+(?:is|was|am|are|were))\s+(?:i|we|(?:my|our)(?:\s+[a-z']+){1,2})"
                      r"(?:\s+(?:turning|now|again))?\s*(?=[?.!,;]|$)|\bhow\s+long\s+(?:have|had)\s+(?:i|we)\s+been\s+"
                      r"(?:with|at|in|married|together|working|living)\b|\bwhere\s+did\s+(?:i|we)\s+go\s+(?:on|for)\s+"
                      r"(?:(?:my|our|the)\s+)?(?:holiday|holidays|honeymoon|vacation|gap\s+year|stag|hen)\b|\bwhat\s+(?:does|did)\s+"
                      r"(?:my|our)(?:\s+[a-z']+){1,2}\s+do\s+(?:for\s+(?:work|a\s+living)|now)\b", _I)
# a plain favourite or best of his ("what's my favourite band", "who's my best mate")
_FAVOURITE = re.compile(r"\b(?:what|who|which)(?:'s|\s+is|\s+was|\s+are|\s+were)\s+(?:my|our)\s+(?:all[\s-]time\s+)?"
                        r"(?:favou?rite|best)\s+[a-z]+(?:\s+[a-z]+)?\s*(?=[?.!,;]|$)", _I)


def _unwrap(text: str) -> list[str]:
    """His question with its openers taken off, in question order (a past verb read each way it can be undone:
    "studied" as "study", "lived" as "live"); [] when he used no opener."""
    m = _OPENER.match(text)
    if not m or not m.group(0).strip():
        return []
    rest = text[m.end():].strip().rstrip("?.! ")
    for pattern, order in _EMBEDDED:
        if pattern.search(rest):
            return [pattern.sub(order, rest, count=1) + "?"]
    v = _EMBEDDED_VERB.match(rest)
    if not v or v.group(4).lower() in ("did", "does", "was", "were", "am", "are", "is", "have", "had", "has"):
        return [rest + "?"]
    verb, head, tail = v.group(4).lower(), f"{v.group(1)}{v.group(2)}", rest[v.end():]
    if verb in _TENSES:
        bases = [("did", _TENSES[verb])]
    elif verb.endswith("ied"):
        bases = [("did", verb[:-3] + "y")]
    elif verb.endswith("ed"):
        bases = [("did", verb[:-2]), ("did", verb[:-1])]
    else:
        bases = [("do", verb)]
    return [f"{head} {aux} {v.group(3)} {base}{tail}?" for aux, base in bases]


def asks(text: str) -> bool:
    """Does he ask her to remember something of his or of theirs (an opener before it taken off)?"""
    text = _norm(text)
    return _asks(text) or any(_asks(rest) for rest in _unwrap(text))


def _asks(text: str) -> bool:
    if _COUNT.search(text):
        return False
    asked = any(_asked(s) for s in _sentences(text))
    return bool(_HIS.search(text)) and bool(_ASKS.search(text) or (asked and _POINTS.search(text))
                                            or (asked and (_PARTICULAR.search(text) or _LIFE.search(text)
                                                           or _FAVOURITE.search(text) or _MEASURE.search(text))
                                                and not _GUESS.search(_LEAD.sub("", text))))


def _statements(text: str) -> str:
    """`text` without its questions."""
    return " ".join(s for s in _sentences(text) if not _asked(s))


def _own(text: str) -> tuple[str, str]:
    """(what he says in this message, what he asks in it): a question's clauses before its last comma or "so / and /
    but" are said, unless they are questions themselves."""
    said, asked = [_statements(text)], []
    for sentence in _sentences(text):
        if not _asked(sentence):
            continue
        clauses = _CLAUSE.split(sentence.rstrip())
        if sentence.rstrip().endswith("?"):
            *before, last = clauses
            said += [c for c in before if not _SPOKEN_Q.search(c)]
            asked.append(last)
        else:  # said as a question: its clauses that invert are asked, the rest said ("what can i say, i grew up in bend")
            said += [c for c in clauses if not _SPOKEN_Q.search(c)]
            asked += [c for c in clauses if _SPOKEN_Q.search(c)]
    return " ".join(said), " ".join(asked)


def held(question: str, said: Iterable[str], context: str = "") -> bool:
    """Does anything she was given hold it: what was said (earlier turns, recall lines) or the moment's context? With
    no content words in his question ("What did I tell you yesterday?"), anything said at all counts as holding it
    (the clock alone does not)."""
    # his questions hold nothing: "What time is my flight on Monday?" asked once does not make a flight his
    # a said sentence is split at its clauses as his own message is: "what can i say, i grew up in bend" says where (19-c)
    question, context = _norm(question), _norm(context)
    said = [s for s in (_own(_norm(x))[0] for x in said) if s and s.strip()]
    if _SAW.search(context or "") and _SEE.search(question or ""):
        return True  # what she saw through his camera (the Bridge's Look line) answers "what did you see"
    wanted = _keys(question)
    if not wanted:
        return bool(said)
    own_said, own_asked = _own(question)
    if _keys(own_asked) & _keys(own_said):
        return True  # what he says in the same message holds it ("I grew up in Bend. Which town did I grow up in?")
    return bool(_keys(question, widen=True) & set().union(_keys(context), *(_keys(s) for s in said)))


_NAME_SENTENCE = re.compile(rf"(?:{NOT_AN_END}|[^.!?…])+[.!?…]*")


# Her reply, once his question has asked her for a particular of his life (D-435, round 5). The gate is his (asks());
# past it, her words pass only by a closed allow-list, sentence by sentence, the same tokens in both ports (straight(),
# lower case, recall's one stem rule).
# 1. Nothing she was given holds it: a sentence of hers stays only if every word of it is in his message, a small word
#    (_FUNCTION) or the honest vocabulary (_HONEST: not knowing, asking back, warmth, the verbs of living; no noun of
#    a fact). A made-up memory brings a new word, a name or a number, so it goes whatever its wording ("Portland.",
#    "Going by what you shared, it's Ashford.", "My money's on 1998"); a guess asked back goes the same way. A value-free
#    claim ("you told me about it") goes by its opener (_CLAIM). What stays must say she doesn't have it or be only her
#    asking back, and stays as she said it; else NOT_HELD.
# 2. Something holds it: a name or a number in her reply must be in his words or in what she was shown this turn; a
#    sentence with one in neither goes (fable 23-d: a shared noun held the question, and a made-up name passed).
#    Common words are not tested here, so a paraphrase of the held fact passes.
_TOKEN = re.compile(r"[a-z0-9]+(?:'[a-z]+)*")
_FUNCTION = frozenset("""
    i me my mine myself you your yours yourself we us our ours he him his she her hers they them their it its this that
    these those there here a an the and or but so if then than as of to in on at by for from with without about into
    onto over under up down out off again ever never not no nor yes yet still just only also too very really quite such
    all any some each every both either neither more most much many few little lot lots bit what which who whom whose
    where when why how whatever whoever whenever is am are was were be been being do does did doing done have has had
    having will would shall should can could may might must let get gets got getting go goes going gone went one ones
    thing things anything something nothing everything someone somebody anyone anybody everyone people person way kind
    sort part time times though although because while until since even maybe perhaps ok okay oh ah aw hmm hm um uh mm
    wow yeah yep nope well please amika i'm i've i'd i'll you're you've you'd you'll we're we've we'd it's that's there's
    what's who's where's when's how's here's let's don't doesn't didn't isn't aren't wasn't weren't haven't hasn't
    hadn't won't wouldn't can't couldn't shouldn't mustn't
""".split())
_HONEST_WORDS = """
    know knew known knowing sure unsure certain idea clue remember remembered recall forget forgot forgotten memory mind
    gap anywhere name names called call number question write written down note noted keep kept remind reminder
    think thought guess honest honestly genuinely truly really actually afraid sorry blank wish wonder wondering
    tell told telling share shared sharing mention mentioned say said saying hear heard hearing ask asked asking learn
    learned yet before now then back again ever always far long
    like happen happened happening story stories more most start started begin beginning whole detail details place
    places bit favourite favorite best moment moments memories feel felt feeling sound sounds sounded matter matters
    mattered important special
    love loved lovely glad happy sad hope want wanted curious interested listen listening ear ears fun nice great good
    wonderful amazing excited miss missed right wrong make made rather prefer ready open fine thanks thank come came
    whenever course totally absolutely exactly definitely sure true
    grow grew grown up live lived living work worked working study studied move moved born raise raised meet met marry
    married spend spent visit visited leave left stay stayed old young little kid kids child childhood family
"""
_HONEST = frozenset(_root(w) for w in _HONEST_WORDS.split())
_VALUE_TOKEN = re.compile(r"[A-Za-z0-9]+(?:'[A-Za-z]+)*")
_CAPITAL_WORD = re.compile(r"[A-Z][A-Za-z]*(?:'[A-Za-z]+)*")
_DIGIT = re.compile(r"\d")
_CLAIM = re.compile(r"(?<!where )(?<!when )(?<!how )(?<!what )(?<!if )\b(?:"
                    r"you\s+(?:said|told\s+me|mentioned)|you\s+were\s+(?:talking|saying|telling)|you'd\s+(?:said|told|mentioned)|"
                    r"i\s+(?:do\s+)?remember|i\s+think\s+(?:you|it|that|your)|i\s+recall|something\s+(?:about|like)(?!\s+(?:that|this)\b)|"
                    r"it\s+was|wasn't\s+it|didn't\s+you|weren't\s+you|wasn't\s+that|rings?\s+a\s+bell)\b", _I)


# ---- round 6 (D-436): one grounding set on every gated turn
# A number compares by value, read by one closed grammar on both sides ("seven" is held by "7pm", "nineteen eighty-four"
# by "1984", "twenty-first" by "21st"); a lone "one", "first" or "second" is not a value (too common: "that one").
_UNITS = dict(zip("one two three four five six seven eight nine".split(), range(1, 10)))
_TEENS = dict(zip("ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split(), range(10, 20)))
_TENS = dict(zip("twenty thirty forty fifty sixty seventy eighty ninety".split(), range(20, 100, 10)))
_ORDINALS = dict(zip(("first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth "
                      "fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth twentieth thirtieth fortieth "
                      "fiftieth sixtieth seventieth eightieth ninetieth hundredth thousandth").split(),
                     [*range(1, 21), 30, 40, 50, 60, 70, 80, 90, 100, 1000]))
_SCALES = {"hundred": 100, "thousand": 1000}
_NUMBER_WORD = {**_UNITS, **_TEENS, **_TENS, **_ORDINALS, **_SCALES, "oh": 0, "zero": 0}
_NOT_ALONE = frozenset("one first second oh zero".split())
_DIGITS = re.compile(r"\d{1,3}(?:,\d{3})+(?!\d)|\d+")


# A number over 15 digits is not read as one, said in digits or in words: Python has no limit, the phone's integers
# have one, and both ports read the same (D-470: "pi is 3.14159265358979323846" never traps).
LONGEST = 15
_TOO_BIG = 10 ** LONGEST


def _plain(words: list[str]) -> int | None:
    """A run of number words read the usual way: "two hundred and five" is 205; None when it is not one number, or
    when it runs past 15 digits ("hundred hundred hundred ...")."""
    total = current = 0
    last = None
    for w in words:
        if w == "and":
            continue
        n = _NUMBER_WORD[w]
        if w in _SCALES or w in ("hundredth", "thousandth"):
            if n == 100:
                current = (current or 1) * 100
            else:
                total, current = total + (current or 1) * 1000, 0
        elif last is not None and last not in _SCALES and last != "oh" and not (last in _TENS and n < 10):
            return None  # "twenty twenty" is not one plain number
        else:
            current += n
        if current >= _TOO_BIG or total >= _TOO_BIG:
            return None
        last = w
    return total + current


def _pieces(run: list[str]) -> list[set[int]]:
    """A run of number words as the numbers in it: one number when it reads as one; else its longest readable pieces,
    left to right ("two thousand and nine and nine" is 2009 and 9, not nothing)."""
    whole = _readings(run)
    if whole:
        return [whole]
    out, i = [], 0
    while i < len(run):
        if run[i] == "and":
            i += 1
            continue
        for j in range(len(run), i, -1):
            piece = run[i:j]
            while piece and piece[-1] == "and":
                piece = piece[:-1]
            values = _readings(piece) if piece else set()
            if values:
                out.append(values)
                i = j
                break
        else:
            i += 1
    return out


def _readings(words: list[str]) -> set[int]:
    """Every value a run of number words can mean: read plainly, and as a year said in two pairs."""
    out = set()
    plain = _plain(words)
    if plain is not None:
        out.add(plain)
    bare = [w for w in words if w != "and"]
    for i in range(1, len(bare)):
        left, right = _plain(bare[:i]), _plain(bare[i:])
        if left is not None and right is not None and 10 <= left <= 99 and right <= 99 and bare[i] not in _SCALES:
            out.add(left * 100 + right)
    return out


# 6b (D-436 gaps): a time of day is read by value too, as minutes of the day lifted clear of plain numbers (TIME + m),
# each way its clock can mean it ("7pm" is 19:00, "half three" is 3:30 or 15:30); a time on the hour also holds its
# hour as a plain number ("seven" stands on "7pm"), a time with minutes compares as a time only.
TIME = 100000
_HOUR = {**_UNITS, "ten": 10, "eleven": 11, "twelve": 12, "noon": 12, "midday": 12, "midnight": 0}
_AP = r"([ap])\.?m\b\.?"
_TIME = re.compile(r"(?<![\d:])(\d{1,2}):(\d{2})(?!\d)(?:\s*" + _AP + r")?"
                   r"|(?<![\d:.,])\b(\d{1,2})\s*" + _AP +
                   r"|\b(" + "|".join(_UNITS) + r"|ten|eleven|twelve)\s+(?:o'clock\s*)?" + _AP +
                   r"|\b(half|quarter)\s+(past|to|after)\s+(\d{1,2}|" + "|".join(_HOUR) + r")\b"
                   r"|\bhalf\s+(\d{1,2}|" + "|".join(_UNITS) + r"|ten|eleven|twelve)\b(?!\s+(?:of|a|an|the|my|your|hour|dozen|way))"
                   r"|\b(\d{1,2}|" + "|".join(_UNITS) + r"|ten|eleven|twelve)\s+o'clock\b"
                   # 6d (31-b): an hour with its part of the day, "two in the afternoon", "nine at night", "seven tonight"
                   r"|(?<!\d\.)\b(\d{1,2}|" + "|".join(_UNITS) + r"|ten|eleven|twelve)\s+(in\s+the\s+(?:morning|afternoon|evening)|"
                   r"at\s+night|tonight|(?:this|tomorrow|yesterday)\s+(?:morning|afternoon|evening|night))\b")
_YEAR_SHORT = re.compile(r"'(\d{2})(?![\d'])")  # '98: 98, 1998 or 2098
# A number word that stands for people is not a count (round 35): "you two met in 2009", "the three of us", "those two,
# honestly". Closed forms only: you / we / us + the number before a verb, a comma or the end; "the <n> of you / us /
# them"; those / these + the number before a verb or a comma. "I owe you two pounds" stays a count.
_PEOPLE_N = r"(two|three|four|five|six|seven|eight|nine|ten)"
_PEOPLE_VERB = (r"(?:are|were|is|was|have|had|will|would|can|could|should|must|did|do|does|need|needed|look|looked|seem|"
                r"seemed|go|went|get|got|make|made|met|came|come|took|take|found|find|left|became|began|saw|see|knew|know|"
                r"fell|ran|run|said|say|always|never|just|really|still|ever|both|together|all|also|first|finally|used|"
                r"[a-z]+ed)")
_PEOPLE = re.compile(r"\b(?:(?:you|we|us)\s+" + _PEOPLE_N + r"(?=\s*(?:[,.!?;:\u2014\u2013]|$)|\s+" + _PEOPLE_VERB + r"\b)"
                     r"|the\s+" + _PEOPLE_N + r"\s+of\s+(?:you|us|them)\b"
                     r"|(?:those|these)\s+" + _PEOPLE_N + r"(?=\s*,|\s+" + _PEOPLE_VERB + r"\b))", _I)


def _blank_people(m: re.Match) -> str:
    """The match with its number word blanked out, the rest kept (offsets stay)."""
    i = next(i for i in (1, 2, 3) if m.group(i))
    a, b = m.start(i) - m.start(), m.end(i) - m.start()
    return m.group(0)[:a] + " " * (b - a) + m.group(0)[b:]


def _clock(h: int, m: int, ap: str | None) -> set[int]:
    """Every value a clock time can mean: its hour said plainly and minutes of the day, both halves when no am/pm."""
    if not 0 <= h <= 24 or not 0 <= m <= 59:
        return set()
    plain = {h} if m == 0 else set()  # "7pm" holds a plain "seven"; "9:15" compares as a time only
    if ap:
        return plain | {TIME + (h % 12 + (12 if ap == "p" else 0)) * 60 + m}
    if h > 12 or h == 0:
        return plain | {TIME + (h % 24) * 60 + m}  # "21:00" is not a plain "nine"
    return plain | {TIME + (h % 12) * 60 + m, TIME + (h % 12 + 12) * 60 + m}


def _times(text: str) -> tuple[str, list[set[int]]]:
    """The times of day in a (lowered, straight) text, and the text with them blanked."""
    out: list[set[int]] = []

    def hour(w: str) -> int:
        return int(w) if w.isdigit() else _HOUR[w]

    def take(m: re.Match) -> str:
        g = m.groups()
        if g[0]:
            out.append(_clock(int(g[0]), int(g[1]), g[2]))
        elif g[3]:
            out.append(_clock(int(g[3]), 0, g[4]))
        elif g[5]:
            out.append(_clock(hour(g[5]), 0, g[6]))
        elif g[7]:
            h, mins = hour(g[9]), 30 if g[7] == "half" else 15
            if g[8] == "to":
                h, mins = (h - 1) % 12 or 12, 60 - mins
            out.append(_clock(h, mins, None) if 1 <= h <= 12 else set())
        elif g[10]:
            out.append(_clock(hour(g[10]), 30, None))
        elif g[11]:
            out.append(_clock(hour(g[11]), 0, None))
        elif g[12]:
            h = hour(g[12])
            if "morning" in g[13]:
                ap = "a"
            elif "night" in g[13] and (h == 12 or h <= 4):  # one at night is 1:00, twelve at night midnight
                ap = "a" if h != 12 else None
                h = 0 if h == 12 else h
            else:
                ap = "p"
            out.append(_clock(h, 0, ap) if 0 <= h <= 12 else set())
        return " " * len(m.group(0))
    return _TIME.sub(take, text), [r for r in out if r]


# 6d (31-b): thousands said another way: "23k", "12.5k" and "23 grand" by value (a "5k" also holds a plain 5, a run);
# "twenty-three grand", "fifty-five k" and "thirty-one and a half thousand" as their thousands; and "twelve thousand,
# five hundred" one number across its comma
# (D-470 1) a decimal is one number: "4.6 kg", "4.20", "$64.99", "12.4 km" (a version, "3.2.1", is not one: its parts stay);
# read from its digits as one value kept apart from whole numbers (DECIMAL + whole * 1000 + the first three decimals);
# on the grounding side its whole part too
_DECIMAL = re.compile(r"(?<![\d.,])(\d{1,3}(?:,\d{3})+|\d+)\.(\d+)(?![\d]|\.\d)")
DECIMAL = 10 ** 12
_K_DIGITS = re.compile(r"(?<![\d.,])(\d+(?:\.\d+)?)\s?(k|grand)\b")
_K_WORDS = re.compile(r"\b(" + "|".join(sorted(_NUMBER_WORD, key=len, reverse=True)) + r")\s+(?:and\s+(a\s+half)\s+)?"
                      r"(?:thousand|grand|k)\b")
_SCALE_COMMA = re.compile(r",\s*(?:and\s+)?")
_TITLE = frozenset("mr mrs ms mx dr miss prof sir st".split())  # "Mr. Delacroix": the name is the word after (6c)
_RUN_BREAK = re.compile(r"[,;:.!?()\u2014\u2013]|\s-|-\s")


def _numbers(text: str, alone: bool = False) -> list[set[int]]:
    """The numbers in a text, each as the set of values it can mean: times of day, digits (with commas; '98 as 98,
    1998 and 2098) and runs of number words (a lone "one", "first" or "second" only when `alone`: what grounds a turn
    may hold "the second of March")."""
    text, out = _times(straight(text or "").lower())
    text = _PEOPLE.sub(_blank_people, text)

    def k_digits(m: re.Match) -> str:
        if sum(c.isdigit() for c in m.group(1)) > LONGEST:
            return " " * len(m.group(0))  # too long to be a number
        value = float(m.group(1))
        out.append({round(value * 1000)} | ({int(value)} if m.group(2) == "k" and value == int(value) else set()))
        return " " * len(m.group(0))
    text = _K_DIGITS.sub(k_digits, text)

    def decimal(m: re.Match) -> str:
        if len(m.group(1).replace(",", "")) > LONGEST:
            return " " * len(m.group(0))  # too long to be a number
        whole = int(m.group(1).replace(",", ""))
        # what grounds a turn (`alone`) also holds its whole part: "10.5" holds "ten and a half", "about 10"; her own
        # decimal is only itself, so "6.4" never stands on a 6 held elsewhere. The grounding side keeps the part after
        # the dot as its own number too, as before: deed care's own splitter still cuts "$38.50" into "$38." and "50."
        out.append({DECIMAL + whole * 1000 + int((m.group(2) + "00")[:3])} | ({whole} if alone else set()))
        if alone and len(m.group(2)) <= LONGEST:
            out.append({int(m.group(2))})
        return " " * len(m.group(0))
    text = _DECIMAL.sub(decimal, text)
    text = _K_WORDS.sub(lambda m: m.group(1) + (" thousand five hundred" if m.group(2) else " thousand"), text)
    out += [{int(y), 1900 + int(y), 2000 + int(y)} for y in _YEAR_SHORT.findall(text)]
    text = _YEAR_SHORT.sub("   ", text)
    out += [{int(d)} for d in (x.replace(",", "") for x in _DIGITS.findall(text)) if len(d) <= LONGEST]  # no longer number
    run: list[str] = []
    last = 0
    for m in list(_TOKEN.finditer(text)) + [None]:
        token = m.group(0) if m else ""
        joined = run and m and run[-1] in ("thousand", "million", "billion") and token in _NUMBER_WORD \
            and _SCALE_COMMA.fullmatch(text[last:m.start()])  # "twelve thousand, five hundred" (6d)
        if run and m and not joined and _RUN_BREAK.search(text[last:m.start()]):  # "three — two" is two numbers (6c)
            while run and run[-1] == "and":
                run.pop()
            if run and (alone or not (len(run) == 1 and run[0] in _NOT_ALONE)):
                out += _pieces(run)
            run = []
        last = m.end() if m else last
        if token in _NUMBER_WORD or (token == "and" and run):
            run.append(token)
            continue
        while run and run[-1] == "and":
            run.pop()
        if run and (alone or not (len(run) == 1 and run[0] in _NOT_ALONE)):
            out += _pieces(run)
        run = []
    return [r for r in out if r]


# A name compares by its forms: the same name, a prefix of one shown (3 letters or more), one that starts with a name
# shown, or a short form in this closed table (either way round).
_SHORT_FORMS = """
    liz:elizabeth beth:elizabeth betty:elizabeth lizzie:elizabeth eliza:elizabeth bob:robert rob:robert bobby:robert
    robbie:robert bill:william will:william billy:william liam:william mike:michael mick:michael mickey:michael
    kate:katherine katie:katherine kathy:katherine kat:katherine kate:catherine cathy:catherine kitty:catherine
    alex:alexander sasha:alexander sandy:alexandra alex:alexandra lexi:alexandra dick:richard rick:richard rich:richard
    ricky:richard jim:james jimmy:james jamie:james jack:john johnny:john jon:jonathan nate:nathan nate:nathaniel
    tom:thomas tommy:thomas dan:daniel danny:daniel dave:david davey:david ed:edward eddie:edward ted:edward
    ned:edward chris:christopher chris:christine chrissy:christine tina:christina tony:anthony ant:anthony
    joe:joseph joey:joseph jo:joanna jo:josephine josie:josephine sam:samuel sam:samantha sammy:samantha
    sue:susan susie:susan suzy:suzanne peggy:margaret maggie:margaret meg:margaret greta:margaret jen:jennifer
    jenny:jennifer pat:patrick paddy:patrick pat:patricia trish:patricia nick:nicholas nicky:nicola nic:nicola
    ben:benjamin benny:benjamin matt:matthew andy:andrew drew:andrew steve:stephen steve:steven stevie:stephanie
    greg:gregory fred:frederick freddie:frederick al:albert bert:albert al:alan charlie:charles chuck:charles
    harry:henry hank:henry abby:abigail becky:rebecca becca:rebecca vicky:victoria tori:victoria
    debbie:deborah deb:deborah pam:pamela mandy:amanda manda:amanda di:diana gabe:gabriel gabby:gabriella
    izzy:isabel izzy:isabella bella:isabella tim:timothy timmy:timothy ollie:oliver olly:oliver leo:leonard
    len:leonard ray:raymond ron:ronald ronnie:veronica theo:theodore teddy:theodore em:emily emmy:emma
    ellie:eleanor nell:eleanor nora:eleanor fran:frances frankie:frances frank:francis frank:franklin
    zach:zachary zack:zachary
    peggy:margaret daisy:margaret polly:mary molly:mary mamie:mary hal:henry harry:harold hal:harold jack:jacob
    kit:christopher kit:katherine kit:catherine kip:christopher tess:theresa tessa:theresa terry:theresa
    gerry:gerald jerry:gerald jerry:jerome sandy:sandra sasha:alexandra xander:alexander lex:alexander
    tash:natasha tasha:natasha nat:natalie nat:nathan nikki:nicola nikki:nicole ginny:virginia ginnie:virginia
    jenny:jane jen:jane jake:jacob jem:jeremy jez:jeremy jeff:geoffrey geoff:geoffrey len:lennard
    lenny:leonard nell:helen nellie:helen ellie:helen nora:honora sally:sarah sadie:sarah sal:sarah
    bea:beatrice trixie:beatrice bertie:robert bertie:albert bertie:herbert bert:herbert bert:robert
    dot:dorothy dottie:dorothy dolly:dorothy patsy:patricia tricia:patricia rita:margarita rita:margaret
    sheila:cecilia cissy:cecilia cece:cecilia lottie:charlotte lotte:charlotte charlie:charlotte
    hattie:harriet hetty:harriet hettie:henrietta etta:henrietta nettie:annette tony:antonia toni:antonia
    lexie:alexis lucy:lucinda cindy:cynthia cindy:lucinda cindy:cinderella mandy:miranda randy:miranda
    randy:randolph andy:andrea drea:andrea rosie:rosalind roz:rosalind ros:rosalind
    hank:henry dick:richard rick:frederick ricky:frederick eric:frederick fritz:frederick
    chuck:charles chaz:charles chas:charles buck:charles wes:wesley rory:roderick roddy:roderick
    rod:rodney ned:edmund ted:edmund ted:theodore ed:edwin tad:thaddeus sy:simon si:simon
    gus:augustus gus:angus gussie:augusta stan:stanley bud:william wim:william wil:wilfred fred:wilfred
    alf:alfred alfie:alfred bob:roberta bobbie:roberta bobby:roberta
"""
_SHORT = frozenset(tuple(pair.split(":")) for pair in _SHORT_FORMS.split())

# A lone one-word sentence of hers is a name only when it is not one of these (her assents and interjections).
_ORDINARY = frozenset("""
    yes yeah yep yup no nope nah sure okay ok alright right exactly totally absolutely definitely certainly indeed
    true correct precisely obviously naturally of course easy done deal fair noted perfect lovely nice cool great good
    fine brilliant wonderful amazing awesome fantastic gorgeous beautiful classic classy cute adorable sweet aww aw
    awww wow whoa woah ooh oh ah aha ahh hmm hm mm mmm huh ha haha hah hehe lol yay hooray phew oops whoops yikes
    eek ugh ouch damn darn gosh golly blimey cheers congrats congratulations thanks bingo bang boom nailed same
    agreed seriously honestly really truly literally basically clearly sadly luckily happily anyway anyways besides
    still also maybe perhaps probably possibly hey hi hello bye goodnight morning evening wait well so hush shh
    sorry please welcome bless snap ooo yum yummy delicious incredible impressive stunning epic legendary iconic
    ace sweet fab fabulous marvellous marvelous splendid superb excellent neat rad sick wicked dope huge big tiny
    love darling darlin sweetheart sweetie honey hun hon babe baby dear dearest pet petal sugar treasure angel
    mate pal buddy bud friend lovey ducky duck chuck
    ahem alas aye nay hurrah hurray huzzah whew yikes jeez geez gee shucks rats drat dang heck jeepers crikey
    cripes bah meh pfft psst tsk duh respect legend props kudos bravo uh-oh oh-oh ooh-la-la okey-dokey righto righty roger alrighty yeah-yeah nah-nah
    absolutely actually admittedly apparently arguably assuredly briefly candidly certainly conversely evidently
    exactly finally fortunately frankly generally gladly granted hopefully ideally incidentally instead likewise
    meanwhile mostly naturally nevertheless nonetheless notably now obviously occasionally often once otherwise
    overall personally plainly presumably quickly rarely regardless roughly simply slowly sometimes soon
    supposedly surely technically thankfully then therefore though thus truthfully typically ultimately
    understandably undoubtedly unfortunately usually yes-yes always never again already almost
    goodness heavens gracious crumbs cor wowza wowzers omg gawd lordy mercy jings strewth blimey wah whoah
    simple simples cinch breeze doable effortless straightforward elementary painless trivial manageable sorted
    """.split())

# When nothing of hers can stay: lines in her voice, true whether or not she holds it (she won't guess; she asks him
# back). No line says she was or was not told. Rotated: never the same line twice in a row.
FALLBACK = tuple(Segment(t, "casual_neutral") for t in (
    "I don't want to guess on that one. What was it?",
    "I'd rather hear it from you than guess. What is it?",
    "I won't guess at that. Will you tell me?",
    "Rather than guess, I'll ask: what was it?",
    "I don't want to get that wrong. Tell me?",
    "That's one I'd rather not guess. What's the answer?",
    "I'd hate to say it wrong. Will you tell me?",
    "No guessing from me on that one. What was it?",
    "Let me not guess. Tell me?",
    "I'd rather you tell me than I guess. What is it?",
))


def _fnv(text: str) -> int:
    h = 0x811C9DC5
    for byte in text.encode("utf-8"):
        h = ((h ^ byte) * 0x01000193) & 0xFFFFFFFF
    return h


def fallback(his: str, last: int | None) -> tuple[Segment, int]:
    """The line for a recall reply where nothing of hers stays: picked by his words, never the one said last."""
    i = _fnv(straight(his or "").lower()) % len(FALLBACK)
    if i == last:
        i = (i + 1) % len(FALLBACK)
    return FALLBACK[i], i


_MONTHS = ("january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november",
           "december")
# a date written in numbers: year-month-day, or day/month and month/day (both read)
_D_DATE = re.compile(r"\b\d{4}-(\d{1,2})-\d{1,2}\b|\b(\d{1,2})/(\d{1,2})(?:/\d{2,4})?\b"
                     r"|\b(?:the\s+)?\d{1,2}(?:st|nd|rd|th)\s+of\s+the\s+(\d{1,2})(?:st|nd|rd|th)\b", _I)  # 54b: "the 1st of the 9th"


class Ground:
    """What a recall reply may stand on (D-436): his words and what she was shown this turn."""

    def __init__(self, texts: Iterable[str], derive: Iterable[str] | None = None):
        texts = [t for t in texts if t]
        self.words: set[str] = set()
        for text in texts:
            for token in _TOKEN.findall(straight(text).lower()):
                self.words |= {token, _root(token)}
        self.names = {low for t in texts for m in _CAPITAL_RUN.finditer(straight(t)) for low in [m.group(0).lower()]
                      if low not in _FUNCTION and _root(low) not in _HONEST and low not in _ORDINARY}
        # each text read on its own: a year that ends one message does not run into the number that starts the next
        self.numbers: set[int] = set().union(*(r for t in texts for r in _numbers(t, alone=True)))
        # round 54 (the lead's binding): "is this value held" is asked of the rows matched to his ask, not of all she
        # holds. A row is a line or sentence of what he gave; it matches when it shares a word with his question
        # (widened as held() widens). A row that points back ("It went up to 1,275", "Now I'm down to 85", "His office
        # is on Third Street") goes with a matched row before it; for one sentence of hers, so does a row that shares a
        # word of that sentence beyond his question ("Terminal 2"). With rows, her answer's value must be in them, in his
        # question, or derived from them; with none, every held value counts as before.
        facts = [t for t in derive if t] if derive is not None else texts[1:]
        self._asked = _keys(_norm(texts[0]), widen=True) if texts else set()
        self._rows: list[tuple[set[str], list[set[int]]]] = []
        self._group: set[int] = set()
        self._his: set[int] = set().union(*_numbers(texts[0], alone=True)) if texts else set()
        last = False  # the row before is in the group (rows run on across what he gave, in order)
        dated: list[str] = []  # 54b2 (the lead's 60-1): the matched rows, the only ones whose numeric date names a month
        for t in facts:
            for line in t.split("\n"):
                for r in _sentences(line):
                    if not r.strip():
                        continue
                    keys = _keys(_norm(r))
                    if (self._asked and self._asked & keys) or (last and _BACK.search(r)):
                        self._group.add(len(self._rows))
                        last = True
                    else:
                        last = False
                    self._rows.append((keys, _numbers(r, alone=True)))
                    if len(self._rows) - 1 in self._group:
                        dated.append(r)
        # round 54b (D-431's closed list, the lead's 58-1): a value derived from what he gave is not made up either, the
        # sum or the difference of two of his numbers ("Together that's 75", "$75 more than before"), and a month he gave
        # as a number is shown by its name ("2027-01-09" -> "the ninth of January"); only when BOTH hold: (i) his ask or
        # her sentence says a total or a gap (_TOTAL), or for a month his ask is after a date (_DATE_ASK); (ii) the two
        # numbers come from lines matched to his ask (the group above) or his asking line itself, whose numbers are given
        # too (58-2); one unrelated line's two numbers do not (a score, "we lost 3-9", is not his brother's age). Two
        # numbers about other things ground nothing ("I've got 3 cats", "my lease runs 9 more months": "He's 12, right?"
        # stays made up). With no `derive` (what he gave), nothing is
        # derived: her scene and the clock never are (58-4).
        self._total = bool(texts) and bool(_TOTAL.search(_norm(texts[0])))
        self.derived: set[int] = set()  # from his asking line and the lines matched to his ask
        if derive is not None and texts:
            self.derived = _pairs(sorted(set().union(*_numbers(texts[0], alone=True), *(
                x for i, (_k, nums) in enumerate(self._rows) if i in self._group for x in nums))))
            # 54b2 (60-1): a month he gave as a number is named only from his asking line or a row matched to his
            # ask, by the matching the numbers use; an unrelated row's date ("Mia's party is 03/14") grounds nothing
            if _DATE_ASK.search(_norm(texts[0])):
                for t in [texts[0], *dated]:
                    for m in _D_DATE.finditer(t):
                        self.words |= {_MONTHS[int(x) - 1] for x in m.groups() if x and 1 <= int(x) <= 12}
        # the words of what she was shown, not his question: an answer made of them is not made up
        self.shown = {_root(t) for text in texts[1:] for t in _TOKEN.findall(straight(text).lower())} - \
            {_root(t) for t in _TOKEN.findall(straight(texts[0]).lower())} if texts else set()

    def name(self, low: str) -> bool:
        if low in self.words or _root(low) in self.words:
            return True
        for shown in self.names:
            if (len(low) >= 3 and shown.startswith(low)) or (len(shown) >= 3 and low.startswith(shown)) \
                    or (low, shown) in _SHORT or (shown, low) in _SHORT:
                return True
        return False

    def _may_derive(self, sentence: str) -> bool:
        return self._total or bool(_TOTAL.search(_norm(sentence)))

    def number(self, readings: set[int], sentence: str = "") -> bool:
        return bool(readings & self.numbers) or (self._may_derive(sentence) and bool(readings & self.derived))

    def value(self, readings: set[int], sentence: str = "") -> bool:
        """Her answer's value: held by the rows matched to his ask (or his question, or derived from those rows)
        when any row matches; else by anything she holds (number). A sentence that also gives the asked row's value
        relates the others to it, and they stand as anything held does."""
        if not self._group:
            return self.number(readings, sentence)
        own = _keys(_norm(sentence)) - self._asked
        near = sorted(set().union(*(x for i, (keys, nums) in enumerate(self._rows)
                                    if i in self._group or (own & keys) for x in nums)))
        if readings & (set(near) | self._his):
            return True
        if any(rs & set(near) for rs in _numbers(sentence)):
            return self.number(readings, sentence)  # she gives the asked row's value and relates another to it
        return self._may_derive(sentence) and bool(readings & self.derived)


def _pairs(held: list[int]) -> set[int]:
    """The sums and differences of two of these numbers."""
    return {v for i, a in enumerate(held) for b in held[i + 1:] for v in (a + b, b - a)} - {0}


# round 54b (i): a total or a gap, said in his ask or her sentence; a closed list
_TOTAL = re.compile(r"\b(?:total(?:s|led|ed)?|altogether|all\s+together|in\s+all|all\s+in|combined|together|sum|add(?:s|ed)?\s+up|"
                    r"adding\s+up|left|remaining|remain(?:s)?|difference|more|less|fewer|apart|between|until|till|since|"
                    r"makes|comes?\s+to|came\s+to|works?\s+out|worked\s+out|up\s+by|down\s+by|dropped\s+by|rose\s+by|"
                    r"cheaper|dearer|longer|shorter|older|younger|heavier|lighter|plus|minus|still|down|drop|dropped|now)\b", _I)
# round 54b (i): his ask is after a date, so a month he gave as a number may be named
_DATE_ASK = re.compile(r"\b(?:when|when's|date|dates|day|days|month|months|birthday|anniversary|deadline|due|expires?|expiry|"
                       r"runs?\s+out|ends?|starts?|leave|leaves|lease)\b", _I)


# a row of his that points back to the one before: "It went up to 1,275", "Now I'm down to 85", "His office is on Third St"
_BACK = re.compile(r"\b(?:it|its|it's|he|his|him|she|her|they|their|them|now|then|that|this|more|another|also|again)\b", _I)


_CAPITAL_RUN = re.compile(r"\b[A-Z][a-z]+(?:'[a-z]+)?\b")


def _passes(sentence: str, ground: Ground) -> bool:
    """Every word of the sentence is a small word, an honest word, a word of what grounds it or a number it holds."""
    for token in _TOKEN.findall(straight(sentence).lower()):
        if token in _FUNCTION or token in _ORDINARY or token in ground.words or token in _NUMBER_WORD \
                or _DIGITS.fullmatch(token):
            continue
        r = _root(token)
        if r in _FUNCTION or r in _HONEST or r in ground.words:
            continue
        if _DIGITS.match(token) and token.lstrip("0123456789") in ("st", "nd", "rd", "th", "am", "pm", "s"):
            continue
        return False
    return not _CLAIM.search(straight(sentence))


# Her sentences (6c): a closed list of abbreviations does not end one ("at 3 a.m. than", "Dr. Patel").
# (D-468 1) a dot between two digits is inside a number, never an end: "2.7 km", "4.50", "7.30", "3.2.1" stay whole
_SENTENCE = re.compile(r"(?:\d\.(?=\d)|\b[ap]\.m\.(?=\s*[,;:]|\s+(?-i:[a-z0-9]))|\b[ap]\.(?=m\b)|\b(?:dr|mr|mrs|ms|st)\.(?=\s+\S)|[^.!?…])+"
                       r"[.!?…]*", _I)


def _split(text: str) -> list[str]:
    return [p.strip() for p in _SENTENCE.findall(text) if p.strip()]


# What may follow "<Word>," for the word to be a name she gives him (6c, a closed positive frame): a confirm tag, a
# hedge on her memory or a closed apposition ("Leeds, right?", "Dana, I think.", "Pickle, your little whippet."), never
# the rest of a sentence ("Himself, most likely.").
# Her hedges on her own memory: one closed list, for the confirm frame and for tier 2's hedge + value (round 7).
_HEDGE = (r"(?:i\s+(?:think|believe|reckon|guess)|i'd\s+(?:guess|say|think)|i'm\s+(?:(?:pretty|fairly|almost|" + _INTENSIFIER + r")\s+)?"
          r"(?:sure|certain|guessing)|if\s+i\s+(?:remember|recall)(?:\s+(?:right|rightly|correctly))?|if\s+memory\s+serves"
          r"|unless\s+i'm\s+(?:wrong|mistaken)|if\s+i'm\s+not\s+mistaken|(?:as\s+)?you\s+(?:said|told\s+me|mentioned))")
_CONFIRM = re.compile(
    r"(?:(?:right|yeah|yes|no|correct|innit|surely)\s*\?"
    r"|(?:is|was|isn't|wasn't|aren't|weren't)\s+(?:it|that|he|she|they)(?:\s+it)?\s*\?"
    r"|am\s+i\s+right\b|or\s+(?:was|is)\s+(?:it|that)\b"
    r"|" + _HEDGE + r"\b"
    # or names it to him: "Gareth, your mechanic mate.", "Pellham, that little village.", "Waffles, how could I forget."
    r"|your\b|that\s+(?:little|old|big|tiny|lovely|sweet|scruffy|same|lad|girl|guy|one)\b|the\s+one\b"
    r"|how\s+could\s+i\s+forget\b|of\s+course\b|obviously\b|naturally\b|definitely\b|for\s+sure\b|no\s+doubt\b"
    r"|through\s+and\s+through\b|by\s+your\s+own\s+account\b|named\s+after\b)", _I)

_ASK_BACK = re.compile(r"\b(?:what|which|who|where|when|how|why|tell|remind|say)\b", _I)  # a question that asks him back


# 6d (31-a): a word alone before a comma and then an ordinary clause of its own ("Marcus, he's doing great.") is a
# name, as in round 6; a hedge after the comma ("Scattered, it sounds like.", "Somewhere, I suppose") is not a clause
# of its own, and a pronoun word ("Nobody, at this point.") is never a name
_COMMA_CLAUSE = re.compile(r"(?:he|she|they|we|you|i|it|that|this|there)(?:'s|'re|'ve|'d|'ll|'m|\s+[a-z]+)\b", _I)
_COMMA_HEDGE = re.compile(r"(?:he|she|they|we|you|i|it|that|this)(?:'d|\s+(?:would|might|could|must)(?:\s+have)?)?\s+"
                          r"(?:suppose[sd]?|think[s]?|thought|guess(?:ed|es)?|reckon(?:s|ed)?|believe[sd]?|imagine[sd]?|bet|"
                          r"expect(?:s|ed)?|figure[sd]?|sounds?|seems?|seemed|looks?|looked|feels?|felt|said|says|say|told|"
                          r"tells|mentioned|mean[st]?|hope[sd]?|wonder(?:s|ed)?|assume[sd]?|gather)\b|"
                          r"(?:it|that|this)(?:'s|\s+is|\s+was)\s+(?:likely|possible|probably|hard|tough|fair|true|funny|odd|"
                          r"strange|weird|okay|ok|fine|alright)\b", _I)
# A capitalised verb opening her sentence is not a name (round 35): "Give Biscuit a cuddle from me." Closed list; verbs
# that are also first names (Rob, Mark, Will, Pat, Grant, Sue, Bill) are left out.
_IMPERATIVE = frozenset("""
    give tell send pass hug kiss pet scratch rub squeeze wish say ask take bring let call text ring phone thank remind
    show feed walk hold keep make get treat spoil cuddle enjoy have congratulate greet tickle watch wake go come meet
    check try buy grab save leave put sneak slip stroke brush bathe groom ruffle boop high-five
""".split())
_INDEFINITE = frozenset("""
    nobody somebody someone anyone everyone everybody anybody noone somewhere anywhere everywhere nowhere something
    anything everything nothing himself herself themselves myself yourself ourselves itself
    look listen see wait hey man dude mate babe love honey sweetie darling buddy pal sweetheart hun
    seriously frankly luckily unfortunately fortunately basically apparently clearly admittedly sadly happily
    hopefully thankfully personally technically literally anyway anyhow besides plus then now please thanks cheers
    sorry still also first second third finally lastly meanwhile otherwise instead however though although careful
    easy steady quick gently slowly
""".split())


def _names(sentence: str, lead: bool = True) -> list[str]:
    """The names in a sentence of hers: a capitalised word that is not a small, honest or number word; its first word
    only when it stands alone ("Leeds." or, before a comma, only with a confirm tag: "Leeds, right?", 6c) and, as a
    whole one-word sentence, not an ordinary one ("Easy.")."""
    sentence = straight(sentence)
    tokens = list(_VALUE_TOKEN.finditer(sentence))
    out = []
    for i, m in enumerate(tokens):
        word = m.group(0)
        low = word.lower()
        if not _CAPITAL_WORD.fullmatch(word) or _DIGIT.search(word) or low in _FUNCTION or _root(low) in _HONEST \
                or low in _NUMBER_WORD or low in _TITLE:
            continue
        if i == 0 and lead:  # lead=False: the words are a sentence's tail, its first word no sentence-first word
            after = sentence[m.end():].lstrip()
            if (len(tokens) == 1 and low in _ORDINARY) or low in _IMPERATIVE:
                continue
            if after and after[0] in ",;:":
                rest = after[1:].lstrip()
                alone = bool(_CONFIRM.match(rest) or (_COMMA_CLAUSE.match(rest) and not _COMMA_HEDGE.match(rest)
                                                      and low not in _INDEFINITE))
            else:
                alone = not after or after[0] in ".!?" or (len(tokens) > 1 and _CAPITAL_WORD.fullmatch(tokens[1].group(0)))
            if not alone or low in _ORDINARY:
                continue
        out.append(low)
    return out


def _grounded(sentence: str, ground: Ground) -> bool:
    """Every name and number in the sentence stands on what grounds the turn."""
    return all(ground.name(n) for n in _names(sentence)) and all(ground.number(r, sentence) for r in _numbers(sentence))


def _keep(segments: list[Segment], ok) -> tuple[list[Segment], bool]:
    kept: list[Segment] = []
    dropped = False
    for segment in segments:
        parts = _split(segment.text)
        good = [p for p in parts if ok(p)]
        dropped = dropped or len(good) != len(parts)
        if good:
            kept.append(Segment(" ".join(good), segment.tone))
    return kept, dropped


def _answered(sentence: str, ground: Ground) -> bool:
    """A sentence of hers that answers from what she was shown, not his question: every name and number in it stands
    on the ground, it opens no claim, and it holds a word of what she was shown that is not small or honest ("In
    Greywater" when he said "My hometown is Greywater"). held() matches his question's words, so a paraphrase of the fact can miss it."""
    return _grounded(sentence, ground) and not _CLAIM.search(straight(sentence)) and any(
        _root(t) in ground.shown and _root(t) not in _HONEST and t not in _FUNCTION and t not in _ORDINARY
        for t in _TOKEN.findall(straight(sentence).lower()))


def repair(segments: list[Segment], ground: Ground, line: Segment) -> tuple[list[Segment], bool]:
    """Her whole reply to a recall question nothing she was given holds. A sentence with a name or number stays only if
    every word of it is small, honest or grounded, and opens no claim; a sentence with neither stays unless it opens a
    claim or is in a closed shape that tells him a fact of his life (round 44, `_tells`). What stays must say she
    doesn't have it, ask him back, or answer from what grounds the turn (held() can be wrong); else `line`."""
    if any(_answered(p, ground) for s in segments for p in _split(s.text)):
        return check(segments, ground, line)  # she answers from what she was shown: held() missed it ("hometown")
    seen = [0]

    def stays(p: str) -> bool:
        first = seen[0] == 0  # her answer's place: her first sentence past a greeting or her saying she doesn't have it
        if not _C_GREETING.match(p) and not _NOT_KNOWN.search(straight(p)):
            seen[0] += 1
        if _names(p) or _numbers(p):
            return _passes(p, ground) and _grounded(p, ground)
        return not (_CLAIM.search(straight(p)) and not _NOT_KNOWN.search(straight(p))) and not _tells(p, ground, first)
    kept, dropped = _keep(segments, stays)
    sentences = [p for k in kept for p in _split(k.text)]
    honest = any(_NOT_KNOWN.search(straight(p)) for p in sentences) \
        or any(p.endswith("?") and _ASK_BACK.search(straight(p)) for p in sentences) \
        or any(_names(p) or _numbers(p) or any(_root(t) in ground.shown and _root(t) not in _HONEST and t not in _FUNCTION
                                               for t in _TOKEN.findall(straight(p).lower())) for p in sentences)
    if not sentences or not honest:
        return [line], True
    return (kept, True) if dropped else (segments, False)


def trim(segments: list[Segment], ground: Ground, seen: int = 0) -> tuple[list[Segment], bool]:
    """One piece of her streamed reply on a held recall question: `trim_held`, without the count."""
    kept, fired, _seen = trim_held(segments, ground, seen)
    return kept, fired


def _guess_put(part: str, ground: Ground) -> bool:
    """Round 44 (2a): her answer put to him as a guess after a lead-in ("You told me about your sister. Ines Ishikawa,
    right?"): a sentence with no verb of its own, ending in a question, around a name or number nothing grounds; one word alone is chat ("Spicy?")."""
    return (part.rstrip().endswith("?") and _fragment(part) and len(_C_WORD.findall(part)) > 1 and bool(_names(part) or _numbers(part))
            and not _grounded(part, ground))


def trim_held(segments: list[Segment], ground: Ground, seen: int = 0) -> tuple[list[Segment], bool, int]:
    """One piece of her streamed reply on a held recall question, sentence by sentence (round 44, 2a). Her answer (her
    first sentence, a greeting alone not counted) goes if a name or number in it does not stand on what grounds the
    turn; after it, a sentence goes only if it tells him something in a claim shape around such a value (tier 2's
    shapes) or gives a name as his ("your Aunt Mabel"); other chat stays ("like Sunday roasts in Paris"). `seen` is how
    many sentences of hers came before. Returns (kept, fired, seen after); kept segments keep their tone."""
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        good = []
        for part in _split(segment.text):
            if seen == 0 and not _C_GREETING.match(part):
                bad = not _grounded(part, ground) or not all(ground.value(r, part) for r in _numbers(part))
            else:
                bad = _claims(part, ground, False) or _his_name(part, ground) or _guess_put(part, ground)
            if bad:
                fired = True
            else:
                good.append(part)
            if not _C_GREETING.match(part):
                seen += 1
        if good:
            kept.append(Segment(" ".join(good), segment.tone))
    return (kept if fired else segments), fired, seen


def check(segments: list[Segment], ground: Ground, line: Segment) -> tuple[list[Segment], bool]:
    """Her whole reply on a held recall question: trim; if nothing stays, `line`."""
    kept, dropped = trim(segments, ground)
    return ([line], True) if not kept else (kept, dropped)


# ------------------------------------------------------------------------------------------------ tier 2 (round 7)
# A wider gate (D-440): he asks after a particular of his life in a form tier 1 (asks) does not take. On such a turn
# her reply streams and is cut only by closed POSITIVE claim shapes around a name or number nothing she was shown
# holds; any sentence in no shape stays, whatever it holds ("like Times Square at rush hour", "on a Tuesday").
# Lower-case jobs and blood types are outside value grounding by design (D-1804): tier 1's.
_W_OPEN = re.compile(r"^(?:\s*(?:hey|hi|so|ok(?:ay)?|um+|uh+|erm?|oh|well|right|amika|please|quick\s+(?:question|one)|"
                     r"random\s+question|okay\s+so|alright|listen|look|honestly|by\s+the\s+way|and|one\s+sec(?:ond)?|"
                     r"sorry\s+to\s+(?:bug|bother)\s+you|go\s+on(?:\s+then)?)\b[\s,:;.!-]*)+", _I)
_W_PARTS = (
    # (a) a wh-word, an indicative auxiliary, first person
    re.compile(r"^(?:(?:where|when|what|who|which)\b(?:\s+[a-z']+){0,4}?\s+did\s+(?:i|we)\b"
               r"|how\s+(?:much|many)\b(?:\s+[a-z']+){0,4}?\s+(?:do|did)\s+(?:i|we)\b"
               r"|how\s+long\s+(?:have|had)\s+(?:i|we)\b|how\s+often\s+(?:do|did)\s+(?:i|we)\b"
               r"|(?:what|who|where|when)(?:\s+(?:is|was)|'s)\s+(?:my|our)\b|when\s+(?:does|did)\s+(?:my|our)\b"
               r"|how\s+old\s+(?:is|was|am|are)\s+(?:my|our|i|we)\b|how\s+old's\s+(?:my|our)\b"
               r"|what(?:'s|\s+is|\s+was)\s+the\s+name\s+of\s+(?:my|our)\b"
               r"|do\s+(?:i|we)\s+have\b|did\s+(?:i|we)\s+ever\b|have\s+(?:i|we)\s+(?:ever\s+)?told\s+you\b)", _I),
    # (b) an ask frame, then wh | if | whether | the name of | my, then first person
    re.compile(r"^(?:(?:do|did)\s+you\s+(?:still\s+)?(?:remember|know|recall)|(?:can|could)\s+you\s+(?:tell\s+me|remind\s+me|recall)"
               r"|(?:have\s+you\s+(?:got\s+)?)?any\s+idea|any\s+chance\s+you\s+know|i\s+wonder\s+(?:if|whether)"
               r"|(?:i'm\s+)?curious\s+(?:if|whether)|bet\s+you\s+can't\s+say|you\s+wouldn't\s+know"
               r"|(?:i\s+wonder|(?:i'm\s+)?curious)\s+(?:if|whether)\s+you\s+(?:know|remember|recall))\b[\s,]*"
               r"(?:what|who|where|when|which|how|if|whether|the\s+name\s+of|my|our)\b", _I),
    # (c) an imperative, then first person after the verb
    re.compile(r"^(?:(?:tell|remind)\s+me(?:\s+again)?|name|say)\b[\s,]*(?:what|who|where|when|which|how|the\s+name\s+of)\b"
               r"|^(?:tell|remind)\s+me(?:\s+again)?\s+the\s+[a-z']+(?:\s+[a-z']+)?\s+(?:that\s+)?(?:i|we)\b"
               r"|^name\s+(?:my|our)\b", _I),
    # (d) a statement of his with a tag question
    re.compile(r"^(?:(?:my|our)\s+[a-z']+|i|we)\b[^?]*?,?\s*(?:right|yeah|isn't\s+it|wasn't\s+it|didn't\s+i|didn't\s+we|"
               r"don't\s+i|aren't\s+i|wasn't\s+i|weren't\s+we|isn't\s+that\s+right|correct)\s*\?\s*$", _I),
    # (e) a noun phrase of his, then a short question about it
    re.compile(r"^(?:the\s+[a-z']+(?:\s+[a-z']+){0,3}\s+(?:at|in|of)\s+(?:my|our)\s+[a-z']+|(?:my|our)\s+[a-z']+(?:\s+[a-z']+){0,3}),\s*"
               r"(?:that's\s+(?:when|where|who|what)|is\s+(?:that|it)\b[^?]*\bor\s+what)\b[^?]*\?\s*$", _I),
)
_W_NEVER = re.compile(r"^(?:should|could|would|shall|can)\s+(?:i|we)\b|^how\s+do\s+(?:i|we)\b|\bwhat\s+do\s+you\s+think\b", _I)
_W_VERB = re.compile(r"^(?:(?:tell|remind)\s+me|name|say)\b", _I)
_W_FIRST = re.compile(r"\b(?:i|i'm|i've|i'd|me|my|mine|we|we're|we've|us|our)\b", _I)


def _wide_part(sentence: str) -> bool:
    s = sentence.strip()
    m = _W_OPEN.match(s)
    rest = (s[m.end():] if m and m.group(0).strip() else s).strip()
    if _W_NEVER.search(rest):
        return False
    for i, part in enumerate(_W_PARTS):
        m = part.search(rest)
        if m and (i in (0, 3, 4) or (i == 1 and _W_FIRST.search(rest[m.end():]))
                  or (i == 2 and _W_FIRST.search(_W_VERB.sub("", rest, count=1)))):
            return True
    return False


# Round 52: tier 2's gate from closed PARTS in any order (D-438's idea, one step wider), so a shape nobody listed still
# opens it: something of his (a first-person word, or "the" + a closed person, pet or home noun) AND an ask part
# anywhere (a wh-word that asks, a closed ask cue, or a trailing "?" on a noun phrase), and none of D-438's exclusions
# (a modal ask, how-do-I, why, what-do-you-think, an ask for advice) nor talk's closed idioms ("oh my god", "what a day").
_P_OWN = re.compile(r"\b(?:my|mine|our|ours|i|i'm|i've|i'd|we|we're|we've|us)\b|\bremind\s+me\b|\btell\s+me\s+again\b|"
                    r"\b(?:do|did)\s+you\s+(?:still\s+)?have\s+(?:the|my|our|it|that)\b|\b(?:grandma|grandad|granddad|grandpa|gran|nan|nana|nanna|"
                    r"mum|mom|dad|mother|father|wife|husband|son|daughter|uncle|aunt|auntie|cousin|nephew|niece|brother|"
                    r"sister|grandson|granddaughter)'s\b|\bthe\s+(?:dog|dogs|cat|cats|puppy|kitten|"
                    r"pet|pets|rabbit|hamster|kids?|baby|twins|house|flat|apartment|car|garden|landlord|landlady|boiler|"
                    r"wifi|bins?|rent|mortgage|vet|in-laws|neighbou?rs?|babysitter|nanny|cleaner|plumber)\b", _I)
_P_WH = re.compile(r"\b(?:what|what's|whats|when|when's|where|where's|which|who|who's|whose|how\s+(?:much|many|long|old|often|"
                   r"far|tall|big|heavy|high|wide|deep))\b(?!\s+(?:i|i'm|i've|i'd|you|you're|he|she|they)\b|\s+(?:it|we)\s+(?:is|was|means|"
                   r"meant|says|said|does|did|are|were|'s|'re)\b)", _I)
_P_CUE = re.compile(r"\b(?:name\s+of|go\s+on(?:\s+then)?|you\s+know|bet\s+you\s+(?:forgot|don'?t|can'?t|won'?t)|any\s+idea|"
                    r"remind\s+me\s+(?:of|which|what|who|where|when|how)|pop\s+quiz|tell\s+me)\b"
                    r"|[,.]\s*(?:go|please)\W*$|(?:^|[.!]\s*)(?:his|her|their|the)?\s*(?:name|number|date|address|age|code)\s*\?|\bremind\s+me\s*[,:\u2014-]|\bname\s+please\b"
                    # round 53: a forgetting cue ("blanking on my landlord's name", "my ring size, it's gone") or an
                    # either-or ("was it june or july we went")
                    r"|\b(?:blank(?:ing|ed)\s+on|blanking|drawing\s+a\s+blank|it'?s\s+gone|(?:totally|completely)\s+gone|lost\s+it|"
                    r"slipped\s+my\s+mind|no\s+idea|i\s+told\s+you\s+(?:once|before)|had\s+it\s+a\s+(?:second|minute|sec)\s+ago|"
                    r"brain'?s\s+(?:fried|gone|mush)|tip\s+of\s+my\s+tongue|escapes\s+me|can'?t\s+think\s+of)\b"
                    r"|^\W*(?:(?:um|uh|so|okay|ok)\W+)?(?:was|is)\s+it\s+[a-z0-9']+(?:\s+[a-z0-9']+)?\s+or\s+[a-z0-9']"
                    # round 53 (2): an either-or with an auxiliary first ("Did I park on level 3 or level 4"); a have-you /
                    # did-I-give-you ask; a recall verb ("trying to recall", "forgot the title of")
                    r"|(?:^|[,.;]\s*)(?:(?:um|uh|so|okay|ok|and)\W+)?(?:is|was|are|were|did|does|has)\s+(?!it\s+(?:just\s+)?me\b)"
                    r"[^?.!]{1,60}?\s+or\s+(?!not\b|something\b|what\b|anything\b)"
                    r"|\b(?:have\s+you\s+got\s+(?:it|that|them)|do\s+you\s+(?:still\s+)?have\s+(?:the|my|our|it|that)|"
                    r"did\s+i\s+(?:give|tell|send)\s+(?:it\s+to\s+|that\s+to\s+)?you|i\s+gave\s+(?:it\s+to\s+)?you)\b"
                    r"|\b(?:trying\s+to\s+(?:recall|remember)|can'?t\s+(?:remember|recall)|cant\s+(?:remember|recall)|"
                    r"(?:forgot|forget|forgotten)\s+(?:the\s+(?:name|title|number|date|code|password|address|word|day|time)|"
                    r"what|how|which|who|where|when))\b", _I)
_P_VERB = re.compile(r"\b(?:is|are|was|were|am|be|been|do|does|did|have|has|had|can|could|will|would|should|shall|may|might|"
                     r"must|i'm|i've|i'd|i'll|it's|that's|he's|she's|we're|they're|you're|let's)\b", _I)
# a one-word "?" that asks for her help or her mind, never a fact of his: "Help?", "Thoughts?"
_P_ALONE = re.compile(r"^\W*(?:help|please|anyone|thoughts|ideas|seriously|really|right|ok|okay|yes|no|why|huh|sorry|"
                      r"again|advice)\W*$", _I)
_P_NOT = re.compile(r"\b(?:should|could|would|shall|can|might|must|may)\s+(?:i|we)\b|\bhow\s+(?:do|can|should|would|could|"
                    r"does|did)\s+(?:i|we|you|it|one)\b|\bwhat\s+do\s+you\s+(?:think|reckon)\b|\b(?:advice|recommend|"
                    r"recommendation|suggest|suggestion|suggestions|tips?|ideas?\s+for)\b|\bwhat\s+(?:do|should|can)\s+i\s+do\b|"
                    r"\b(?:what|how)\s+(?:do|would|did)\s+you\s+(?:picture|imagine|see|guess|reckon|think)\b|"
                    r"\b(?:any|new)\s+(?:mail|post|messages?|texts?|e-?mails?|calls?|missed\s+calls?|voicemails?|letters?|"
                    r"parcels?|packages?|deliveries)\b|"
                    r"\bwhat\s+an?\b|\boh\s+my\b|\bmy\s+(?:god|gosh|goodness|bad|word|days|lord)\b|\bwhat\s+if\b|\bhow\s+about\b|"
                    r"\b(?:do|would|will|did|are|have)\s+you\s+(?:think|reckon|like|prefer|feel|want|fancy|mean|love|enjoy|"
                    r"believe)\b|\bwhat(?:'s|\s+is|\s+are|\s+was)\s+your\b|\bhow\s+are\s+you\b|\bwhat'?s\s+up\b|"
                    r"\bwhat\s+time\s+is\s+it\b|\bwhat\s+do\s+you\s+do\b|\bwhat'?s\s+a\s+(?:good|nice|easy|quick|fun|great|cheap|simple|decent)\b|\bwho\s+knows\b|\bwhat\s+else\b|\bwhatever\b|\bhow\s+to\b", _I)


# Round 53: a rhetorical self-question, with nothing of his held to recall: the verb asks about him, not a fact of his.
# Closed parts: a stretch of his life gone ("where does all my time go", "where's my motivation gone"); a state of mind
# asked at the end ("what was I thinking", "who am I kidding"); doing with his life or himself; getting himself into it;
# "will I ever", "do I have to", "to deserve", "go wrong", "get so <adj>", "who (even) am I".
_LIFE_THING = (r"(?:time|money|twenties|thirties|forties|fifties|teens|youth|life|motivation|energy|weekends?|summers?|"
               r"evenings?|patience|confidence|mojo|sanity|days?|years?|weeks?|months?|childhood|wages?|pay|salary|"
               r"savings|free\s+time|spare\s+time|social\s+life|love\s+life|drive|spark|enthusiasm|willpower)")
_P_RHET = re.compile(r"\bwhere(?:'s|\s+(?:does|do|did|has|have|is))\s+(?:all\s+)?(?:my|our|the)\s+(?:[a-z]+\s+)?" + _LIFE_THING +
                     r"(?=\s+(?:even|really|actually|all|just|go|goes|gone|went|end|ends|ended|run|runs|ran|disappear|"
                     r"disappears|disappeared|vanish|vanished|keep|always|slip|slipped)\b|\W*$|\s*[,?!.])"
                     r"|\b(?:i|we)\s+(?:[a-z]+\s+){0,3}?(?:thinking|expecting|kidding|fooling)\b(?=(?:\W+(?:really|honestly|seriously|"
                     r"lol|anyway|here|then|exactly|even))*\W*$)"
                     r"|\b(?:do|doing|done|did)\s+with\s+(?:my\s+life|myself|my\s+time|our\s+lives|ourselves)\b"
                     r"|\bgot(?:ten)?\s+(?:myself|ourselves)\s+into\b|\bwill\s+(?:i|we)\s+ever\b"
                     r"|\bhow\s+many\s+more\s+times\b|\bhow\s+many\s+times\s+(?:do|does|must|will|am|have)\s+(?:i|we)\s+(?:have\s+to|"
                     r"got\s+to|gotta|going\s+to|gonna|need\s+to)\b"
                     r"|\bto\s+deserve\b|\bgo(?:ne)?\s+wrong\b|\b(?:get|got|gotten|become|became|grow|grew)\s+so\s+[a-z]+"
                     r"|\bwho\s+(?:even\s+)?am\s+i\b|\bam\s+i\s+anymore\b|\bwhat\s+(?:was|am|were|is)\s+(?:i|we)\s+even\b"
                     # round 53 (3): nothing anyone could hold as a fact: the point of it, his body wearing, who he became
                     r"|\bwhat(?:'s|\s+is|\s+was)\s+(?:even\s+)?the\s+point\b|\bwhat\s+right\b|\bwhat\s+do\s+(?:i|we)\s+have\s+to\s+do\b|\bis\s+it\s+(?:just\s+)?me\s+or\b"
                     r"|\bwhen\s+did\s+(?:i|we)\s+become\s+(?:the|such|so|this|that|one\s+of|someone|somebody|a\s+person)\b"
                     r"|\bmy\s+(?:knees?|back|hips?|joints|body|hair|eyes|brain|memory|bones)\s+(?:start|started|get|got|become|"
                     r"became|turn|turned)\b", _I)


# round 53: "quick," before a phrase of his with no verb ("quick, my locker number at the gym")
_P_QUICK = re.compile(r"^\W*(?:(?:um|uh|ok|okay|so)\W+)?quick\s*[,:\u2014-]", _I)


_P_CLAUSE = re.compile(r"\b[a-z]+'s\s+[a-z]+ing\b|\b(?:keeps|kept|finally|still|again|already|just)\b", _I)


def _ask_part(text: str) -> bool:
    if _P_WH.search(text) or _P_CUE.search(text) or (_P_QUICK.match(text) and not _P_VERB.search(text)):
        return True
    # a noun phrase asked: a sentence ending in "?" with no verb of its own ("name of my nephew?", "the vet's number?")
    # (round 53: something of his in that sentence, and no clause in it: "my knee's acting up again?" tells, it asks nothing)
    return any(s.rstrip().endswith("?") and not _P_VERB.search(s) and not _P_CLAUSE.search(s) and not _P_ALONE.match(s)
               and _P_OWN.search(s) for s in _sentences(text))


def _wide_parts(text: str) -> bool:
    return bool(_P_OWN.search(text)) and _ask_part(text) and not _P_NOT.search(text)


def asks_wide(text: str) -> bool:
    """Tier 2's gate: does he ask after a particular of his life in a form tier 1 does not take (round 7; round 52: from
    closed parts in any order)?"""
    text = _norm(text)
    return (not asks(text) and not _P_RHET.search(text)
            and (any(_wide_part(s) for s in (_sentences(text) or [text])) or _wide_parts(text)))


# Round 54c2 (D-470 2): an ask with no "my" after a thing of theirs that a row they gave holds whole ("When's the dentist?"
# with "The dentist is Thursday at 3." given). The one new closed part: the ask word, and the value type it wants.
_K_TIME = re.compile(r"\b(?:when|when's|what\s+time|what\s+day|what\s+date|which\s+day|date|time|day|due|deadline)\b", _I)
_K_CODE = re.compile(r"\b(?:code|password|passcode|combo|combination|pin|order\s+number|tracking\s+number|reference)\b", _I)
_K_NUMBER = re.compile(r"\b(?:how\s+(?:much|many|far|long|old|big|tall|heavy|high)|cost|price|quote|estimate|fee|bill|paid|weigh|"
                       r"weight|distance|score|number|size|count|which\s+(?:room|desk|seat|platform|gate|locker|bus|table|floor|"
                       r"pitch|row))\b", _I)
_K_TYPE = (("time", _K_TIME), ("code", _K_CODE), ("number", _K_NUMBER))
_K_WEEKDAY = re.compile(r"\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|today|tomorrow)\b", _I)
_K_MONTH = re.compile(r"\b(?:" + "|".join(_MONTHS) + r")\b", _I)
_K_DIGIT_TOKEN = re.compile(r"\b[A-Za-z-]*\d[\w-]*\b")
_K_ORDINAL = re.compile(r"\b\d{1,2}(?:st|nd|rd|th)\b")


def _k_row_type(row: str, kind: str) -> bool:
    """Does the row carry a value of the type asked? A number that is a clock time is the time type's, not the number
    type's."""
    if kind == "time":
        return bool(_times(straight(row).lower())[1] or _K_WEEKDAY.search(row) or _K_MONTH.search(row)
                    or _D_DATE.search(row) or _K_ORDINAL.search(row))
    if kind == "code":
        return bool(_K_DIGIT_TOKEN.search(row))
    return bool(_numbers(_times(straight(row).lower())[0]))


def _k_ask(text: str) -> bool:
    return bool(_P_WH.search(text) or _P_CUE.search(text)) or any(
        s.rstrip().endswith("?") and not _P_VERB.search(s) and not _P_CLAUSE.search(s) and not _P_ALONE.match(s)
        for s in _sentences(text))


def _k_thing_words(text: str) -> list[str]:
    t = text.lower()
    for _kind, pattern in _K_TYPE:
        t = pattern.sub(" ", t)
    return [w for w in _WORD.findall(t) if w not in _STOP and (len(w) >= 3 or w in _MORE)]


def asks_thing(text: str, said: Iterable[str]) -> bool:
    """Round 54c2: does he ask, with no "my", for a value of a type the ask word names (a time, a code, a number) after
    a thing a row of what they gave holds whole, with a value of that type in the row?"""
    text = _norm(text)
    if asks(text) or _HIS.search(text) or _COUNT.search(text) or _P_RHET.search(text) or _P_NOT.search(text) \
            or not _k_ask(text):
        return False
    kinds = [kind for kind, pattern in _K_TYPE if pattern.search(text)]
    words = _k_thing_words(text)
    if not kinds or not words:
        return False  # an ask after no value type, or after nothing named: not this gate's
    rows = [r for x in said for line in _norm(x).split("\n") for r in _sentences(line) if r.strip()]
    for r in rows:
        keys = _keys(r)
        if all(_root(w) in keys or w[:5] in keys for w in words) and _k_row_type(r, kinds[0]):
            return True  # a row holds the whole asked thing and a value of the type asked
    return False


_C_VERB = (r"have|had|were|are|was|turned|turn|turns|paid|pay|pays|owe|owed|spent|spend|ran|run|weigh|weighed|live|lived|"
           r"work|worked|parked|park|grew\s+up|went|go|met|meet|moved|move|studied|study|left|bought|named|called|married|"
           r"started|start|finished|stayed|visited|play|played|drove|drive|take|took|keep|kept|ate|eat|support|supported|"
           r"got\s+married|were\s+born|was\s+born|graduated|retired|adopted|swim|swam|train|trained|see|saw|booked|ordered|"
           r"wear|wore|drink|drank|listen|listened|learned|learnt|teach|taught|used\s+to\s+\w+")
# (a) a second-person claim frame (not "you're" or "you'd")
_C_FRAME = re.compile(
    r"\byou(?:'ve|\s+have)?\s+got\b|\byou(?:'ve|\s+have)\s+(?:been|lived|worked|had|known|played|spent|paid)\b"
    r"|\byou\s+(?:(?:always|usually|still|once|first|both|all|never|just|normally|only)\s+)?(?:" + _C_VERB + r")\b"
    r"|\byour\s+(?:[a-z']+\s+){0,2}?[a-z]+(?:'s\s+[a-z']+)?\s+(?:is|was|are|were|turns|turned|costs?|cost|comes?|came|lives|"
    r"lived|works|worked|starts|started|ends|ended|runs\s+out|expires|expired|happens|is\s+called|was\s+called|is\s+named|"
    r"was\s+named|gets|got|takes|took|goes|went)\b"
    r"|\byour\s+(?:[a-z']+\s+){0,2}?[a-z]+'s\s+(?-i:(?=[A-Z0-9]))"
    r"|\byour\s+(?:[a-z']+\s+){0,2}?[a-z]+(?:'s|\s+is|\s+was)\s+(?:in|at|on|near|by|from|called|named)\b"
    r"|\byou\s+(?:said|told\s+me|mentioned)\b", _I)
# (b) an answer fragment: short, no subject pronoun, verb, modal or word of not knowing
_C_NOT_FRAGMENT = re.compile(r"\b(?:i|i'm|i'd|i've|i'll|we|he|she|they|it|is|was|are|were|be|been|have|has|had|do|does|did|can|"
                             r"could|will|would|should|might|may|must|not|don't|didn't|can't|won't|let|let's|know|think|guess|"
                             r"remember|forget|tell|told|said|say|ask|sure|idea)\b", _I)
_C_WORD = re.compile(r"[A-Za-z0-9']+")
_C_INTERJ = r"(?:(?:oh|ah|aw|hmm+|um+|uh+|erm|well|yes|yeah|ok(?:ay)?|right|ooh|so)\W+)*"
_C_FILL = re.compile(r"(?:(?:the|a|an|called|named|probably|definitely|actually|just|still|on|in|at|about|around|maybe|either|"
                     r"that|it|was|is|'s|(?:mr|mrs|ms|mx|dr|miss|prof)\.?)\s+)*", _I)
_C_VALUE = re.compile(r"[A-Z][A-Za-z']*(?:\s+[A-Z][A-Za-z']*)*|[0-9][A-Za-z0-9:,.']*|[a-z]+(?:-[a-z]+)?")
# C1 a copula answer, C2 a hedge on her memory then the value, C5 one of his people, C6 a yes/no question with a value
_C_COPULA = re.compile(r"^\W*" + _C_INTERJ + r"(?:it's|it\s+is|it\s+was|it'd\s+be|it\s+would\s+be|that's|that\s+is|that\s+was|"
                       r"that'd\s+be|that\s+would\s+be)\s+", _I)
_C_NOT_SURE = r"(?:" + _NOT_SURE + r",?\s+but\s+)?"  # round 7: the intensifier list, as everywhere
_C_HEDGED = re.compile(r"^\W*" + _C_INTERJ + _C_NOT_SURE + _HEDGE + r"\b[\s,:]*(?:(?:it|that|he|she|they)(?:'s|\s+was|\s+is|'d\s+be|"
                       r"\s+were|'re)\s+)?", _I)
_C_THIRD = re.compile(r"^\W*" + _C_INTERJ + r"(?:he|she|they)(?:'s|\s+is|\s+was|'re|\s+are|\s+were|\s+lives?|\s+lived|\s+works?|"
                      r"\s+worked|\s+turned|\s+turns|\s+moved|\s+went|\s+studied|\s+got|\s+goes|\s+plays?|\s+played|"
                      r"\s+drives?|\s+drove|\s+married|\s+called)\b", _I)
# a sentence that is only a greeting or an interjection ("Morning.", "Hey!", "Hmm.") is not her answer: the one after it
# can still be her first (day care puts its greeting in place of a sentence it leaves out)
_C_GREETING = re.compile(r"^\W*(?:(?:good\s+)?(?:morning|evening|afternoon|night)|hey|hi|hello|oh|ah|aw|hmm+|um+|uh+|erm|well|"
                         r"ok(?:ay)?|ooh|so)\W*$", _I)
_C_YESNO = re.compile(r"\b(?:was|is|were|are|isn't|wasn't|aren't|weren't)\s+(?:it|he|she|that|they)\b|\bwas\s+(?:he|she|it)\s+called\b", _I)
_C_DASH = re.compile(r"^(\W*[A-Z][A-Za-z']*)\s*[\u2014\u2013]\s*")  # C8: a dash where the confirm frame takes a comma


def _unshown(text: str, ground: Ground, lead: bool = True) -> bool:
    """A name or number in the text that nothing she was shown holds."""
    return any(not ground.name(n) for n in _names(text, lead)) or any(not ground.number(r, text) for r in _numbers(text))


def _value_first(text: str, ground: Ground) -> bool:
    """The text, past its filler words, starts with a name or number nothing she was shown holds."""
    text = text[_C_FILL.match(text).end():]
    m = _C_VALUE.match(text)
    return bool(m) and _unshown(m.group(0), ground, lead=False)


def _fragment(sentence: str) -> bool:
    if "," in sentence:  # C3: a value, then a confirm tag or a hedge after a comma
        head, _, tail = sentence.partition(",")
        if _CONFIRM.match(tail.lstrip()):
            sentence = head
    words = _C_WORD.findall(sentence)
    return 0 < len(words) <= 9 and not _C_NOT_FRAGMENT.search(sentence)


# Round 53 (1): her claim read by POSITION: a closed shape (a copula, a hedge on her memory, one of his people or things
# and a copula, her question "could it be"), then the value slot, the words up to the clause's end: a value nothing
# grounds the turn, whatever its case ("He was a welder.", "You're O negative.", "It's £1,150.", "Could it be Pinewood
# Park?"). A slot that starts with a word that is not a value (not, my, been, so, a guess ...) or runs long is no value.
_S_SHAPE = re.compile(r"^\W*" + _C_INTERJ + r"(?:" + _C_NOT_SURE + _HEDGE + r"\b[\s,:]*)?(?:(it|that|he|she|they|you|"
                      r"(?-i:[A-Z][a-z']+))(?:'s|\s+is|\s+was|'re|\s+are|\s+were|'d\s+be|\s+would\s+be|\s+will\s+be|'ll\s+be)"
                      r"|(?:could|might|would|can)\s+it\s+be|(?:is|was)\s+it|(your)\s+(?:[a-z']+\s+){0,2}?[a-z]+(?:'s|\s+is|\s+was|"
                      r"\s+are|\s+were))\s+", _I)
# the lower-case value: one of his people's or his own job or kind, "a" or "an" then a short phrase ("a dental hygienist")
_S_KIND = re.compile(r"^(?:a|an)\s+(?!(?:guess|shame|pity|blank|mystery|tough|good|great|lovely|nice|big|real|bit|lot|"
                     r"little|long|hard|heavy|deep|lonely|painful|fair|funny|tricky|wound|sweet|proper|whole|bad|sad|"
                     r"strange|weird|common|natural|normal|classic|keeper|natural|fan|star|legend|gem|treasure|"
                     r"question|story|thing|feeling|habit|day|week|while|way|sign|step|start|word)\b)", _I)
_S_FIRST = re.compile(r"[\u00a3$\u20ac]?[0-9][A-Za-z0-9:,.']*|[a-z]+[0-9][A-Za-z0-9]*|(?-i:[A-Z][A-Za-z']*)(?:\s+(?-i:[A-Z][A-Za-z']*))*")
_S_END = re.compile(r"\s*(?:[,.!?;:\u2014\u2013]|\s(?:and|but|so|which|who|that|if|because|when|right|isn't|wasn't|"
                    r"didn't|aren't|don't|at|in|on|near|from|with|for|of)\b)")
_S_PERSON = frozenset("he she they you".split())
_QUESTION_WORDS = frozenset("what which who whose where when why how whom".split())


def _slot_claim(t: str, ground: Ground) -> bool:
    """Round 53 (1): her claim read by position: a closed shape, then the value slot, whatever its case."""
    m = _S_SHAPE.match(t)
    if not m or _NOT_KNOWN.search(t):
        return False
    subject = (m.group(1) or m.group(2) or "").lower()
    if m.group(1) and m.group(1)[0].isupper() and subject not in _S_PERSON | {"it", "that"} and (
            subject in _FUNCTION or subject in _ORDINARY or _root(subject) in _HONEST or subject in _QUESTION_WORDS):
        return False  # "What's ...", "Hate is ...": not one of his people
    rest = t[m.end():]
    head = rest[_C_FILL.match(rest).end():]
    first = _S_FIRST.match(head)  # a name or a number: the first value is the claim ("6:50 tomorrow" is 6:50)
    if first:
        return _unshown(first.group(0), ground, lead=False)
    if not subject or subject in ("it", "that") or not _S_KIND.match(rest):
        return False  # a lower-case value only in the kind form, of him or one of his
    rest = rest[_S_KIND.match(rest).end():]
    end = _S_END.search(rest)
    slot = (rest[:end.start()] if end else rest).strip()
    return 0 < len(_C_WORD.findall(slot)) <= 4 and _new_word(slot, ground)


# Round 54 (D-450, parts, not shapes): her own sentence (she, or the two of them) at its start, after a greeting word
_V_OWN = re.compile(r"^\W*(?:(?:oh|ah|aw|hmm+|well|so|okay|ok|yes|yeah|right)\W+)*(?:i|i'm|i've|i'd|i'll|we|we're|we've|"
                    r"my|our|me|let|let's)\b", _I)
# her answer about him or a thing of his: its subject first, after a greeting word or a hedge ("You usually do ...", "He
# stopped ...", "It came to ...", "The balance was ..."); not people at large ("Most people need ...", "It takes two people
# ...") nor an imperative
_V_SUBJECT = re.compile(r"^\W*(?:(?:oh|ah|aw|hmm+|well|so|yes|yeah|okay|ok|right|sure)\W+)*(?:(?:i\s+think|i\s+believe|i\s+reckon|"
                        r"if\s+memory\s+serves|last\s+i\s+heard|i'm\s+(?:fairly|pretty|quite)\s+(?:sure|certain))\W+)?"
                        r"(?:you|you're|you've|you'd|your|he|he's|she|she's|they|they're|their|his|her|it(?!\s+(?:only\s+)?takes\b)|it's|that|that's|"
                        r"this|the\s+[a-z]+(?:\s+[a-z]+)?\s+(?:is|was|are|were|came|comes|cost|costs|runs|ran))\b", _I)
# a thing of his named as the answer: "It was your left knee.", "That's your study.", "It's the drawer by the sink."
_V_THING = re.compile(r"^\W*(?:(?:oh|ah|aw|hmm+|well|so|yes|yeah)\W+)*(?:it|that|this)(?:'s|\s+is|\s+was)\s+(?:your|the)\s+",
                      _I)


# 54b: "there are 49 people at your company": a count of his said with "there is/are", about him or a thing of his
_V_THERE = re.compile(r"^\W*(?:(?:oh|ah|well|so|yes|yeah)\W+)*there(?:'s|\s+is|\s+are|\s+was|\s+were)\b(?=[^.!?]*\byour?\b)", _I)


def _fact_number(t: str, ground: Ground) -> bool:
    """Round 54 (1a): her answer (her first sentence), about him or a thing of his, says a number nothing she was shown
    holds (nor derives, Ground) as fact in any form: not asked, not her not knowing, not of her own, not of people at
    large ("It came to around 640", "You usually do about seven kilometres", "The balance was 2,312")."""
    if t.rstrip().endswith("?") or _NOT_KNOWN.search(t) or _V_OWN.match(t) \
            or not (_V_SUBJECT.match(t) or _V_THERE.match(t)):
        return False
    return any(not ground.value(r, t) for r in _numbers(t))


def _your_thing(t: str, ground: Ground) -> bool:
    """Round 54 (1b): her answer (her first sentence) names a thing of his in lower case that nothing grounds, after "it
    was your", "that's your", "it's the"; up to four words, to the first clause ender."""
    if t.rstrip().endswith("?") or _NOT_KNOWN.search(t):
        return False
    m = _V_THING.match(t)
    if not m:
        return False
    rest = t[m.end():]
    end = _S_END.search(rest)
    slot = (rest[:end.start()] if end else rest).strip()
    return 0 < len(_C_WORD.findall(slot)) <= 4 and _new_word(slot, ground)


def _claims(sentence: str, ground: Ground, first: bool) -> bool:
    """Is this sentence of hers a closed claim shape around a value nothing she was shown holds?"""
    t = _C_DASH.sub(r"\1, ", straight(sentence))
    if first and (_your_thing(t, ground) or _fact_number(t, ground)):
        return True  # (a value bound to his ask's rows can be held elsewhere: before the unshown check)
    if not _unshown(t, ground) or _slot_claim(t, ground):
        return _slot_claim(t, ground)
    if _C_FRAME.search(t) or (first and _fragment(t)):
        return True
    m = _C_COPULA.match(t) or _C_HEDGED.match(t)
    if m and _value_first(t[m.end():], ground):
        return True
    m = _C_THIRD.match(t)
    if m and _unshown(t[m.end():], ground, lead=False):
        return True
    if t.rstrip().endswith("?") and _C_YESNO.search(t):
        return True
    return False


def cut(segments: list[Segment], ground: Ground, seen: int = 0) -> tuple[list[Segment], bool, int]:
    """Tier 2: one piece of her streamed reply, sentence by sentence; a sentence in a claim shape goes. `seen` is how
    many sentences of hers came before, a greeting alone not counted (an answer fragment is only her first). Returns (kept, fired, seen after)."""
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        good = []
        for part in _split(segment.text):
            if _claims(part, ground, seen == 0) or (seen == 0 and _guess_tag(part, ground)):
                fired = True
            else:
                good.append(part)
            if not _C_GREETING.match(part):
                seen += 1
        if good:
            kept.append(Segment(" ".join(good), segment.tone))
    return (kept if fired else segments), fired, seen


def _guess_tag(sentence: str, ground: Ground) -> bool:
    """Round 52 (3): her first sentence a guess in question form around a lowercase common noun ("The pad thai, no?"):
    a short verbless phrase, a comma, a confirm tag from the closed list, and a content stem in neither his words nor
    what she was shown. D-440's shapes take only names and numbers; this closed form is the one lowercase guess."""
    head, comma, tail = straight(sentence).rpartition(",")
    if not comma or not _CONFIRM.match(tail.strip()) or not _fragment(head):
        return False
    return len(_C_WORD.findall(head)) <= 5 and _new_word(head, ground)


# Round 44 (1): on an unheld turn, a sentence with no name and no number goes only if it is in one of these closed shapes
# and holds a content word nothing grounds the turn ("You grew up by the sea.", "Your sister's a nurse.", "A nurse, I
# think."); a sentence in no shape stays, whatever it holds ("I'm drawing a blank.", "Bet it's a good story.").
_T_SHAPES = (
    _C_FRAME,  # a second-person claim frame: "You work in finance.", "Your dog is a spaniel."
    re.compile(r"\byou(?:'re|\s+are|\s+were)\s+(?:a|an|the|from|in|into|at|on|still|always|now)\b", _I),  # "You're a teacher."
    re.compile(r"\byour\s+(?:[a-z']+\s+){0,2}?[a-z]+'s\s+(?:a|an|the|in|at|on|from|called|named)\b", _I),  # "Your sister's a nurse."
    _C_THIRD,  # one of his people: "She's a nurse.", "They live by the coast."
    # what he or one of his people loves or does: "You've always loved pottery.", "She loves gardening."
    re.compile(r"\b(?:you(?:'ve|\s+have)?|he|she|they)\s+(?:(?:always|really|just|still|totally|absolutely|never)\s+)?"
               r"(?:loves?|loved|likes?|liked|enjoys?|enjoyed|adores?|adored|hates?|hated|prefers?|preferred|been\s+into|"
               r"got\s+a\s+thing\s+for|does|did|plays?|played|drinks?|drank|eats?|ate|drives?|drove|collects?|collected)\b", _I),
    # he does it: "you" + a verb that is not her chat to him ("You cycle in most days.", "You speak a bit of Spanish.")
    re.compile(r"\byou\s+(?:(?:always|usually|still|often|mostly|normally|sometimes|never|just|really|also)\s+)?"
               r"(?!(?:know|knew|sound|sounds|seem|seemed|look|looked|deserve|mean|meant|think|thought|feel|felt|need|"
               r"want|wanted|should|could|would|must|can|can't|will|won't|might|may|make|made|get|got|go|do|don't|did|"
               r"didn't|say|said|tell|told|mention|mentioned|share|shared|ask|asked|bet|wish|hope|see|saw|are|were|"
               r"have|had|haven't|hasn't|never|ever|too|two|all|both|guys|lot|two|and|or|but|so|to|in|on|at|for|with|"
               r"about|of|i|me|my)\b)[a-z]+\b", _I),
    # a thing of his told as a fact: "Sundays are for football with your mates."
    re.compile(r"^(?![^?]*\?\s*$)(?![^.]*\b(?:hope|hopefully|wish|maybe\s+you|if\s+you)\b)[^.]*\b(?:are|is|was|were|'s)\b"
               r"[^.]*\byour\s+[a-z]+", _I),
    # her guess, marked as one: "O negative, if I had to say.", "My guess is a bakery."
    re.compile(r"\b(?:if\s+i\s+had\s+to\s+(?:say|guess|bet|pick|choose)|at\s+a\s+guess|my\s+(?:best\s+)?(?:guess|bet|money)"
               r"(?:'s|\s+is|\s+was|\s+would\s+be|'d\s+be|\s+(?:is\s+)?on)|i'd\s+(?:guess|bet|say)|i'm\s+guessing|i\s+(?:guess|bet|reckon)|(?:comes?|came|springs?|sprang)\s+to\s+mind)\b", _I),
)
_T_GUESS = _T_SHAPES[-1]
_T_NOT = re.compile(r"^\W*(?:(?:it|that|this)(?:'s|\s+is|\s+was)\s+(?:not|never)\b|(?:it|that|this)\s+(?:isn't|wasn't)\b)", _I)  # "That's not come up."
_T_FROM_WHAT = re.compile(r",?\s*(?:(?:from|by)\s+what\s+(?:i|you(?:'ve)?)\s+(?:remember|recall|know|gather|can\s+tell|said|"
                          r"told\s+me|mentioned)|i'd\s+(?:imagine|guess|say|bet|think)|i\s+(?:imagine|expect|suppose|assume|"
                          r"believe|bet)|i'd\s+have\s+thought|presumably|surely|probably|maybe|perhaps)(?=\W*$)", _I)
_T_ASKS = re.compile(r"^\W*(?:(?:oh|so|and|well|hmm+|ooh|go\s+on|okay|ok),?\s+)?(?:do|does|did|have|has|had|what|which|who|whom|where|when|how|"
                     r"why|any|got)\b", _I)
_T_WHICH = re.compile(r"^\W*(?:(?:oh|so|and|well|hmm+|ooh),?\s+)?which\s+([a-z]+)\b[^.!?]*\?\s*$", _I)  # "Which restaurant?"
# Round 51: her question that helps him find it, never his fact: "Can you text him?", "Is it on the router?", "Did it go okay?"
_T_HELP = re.compile(r"^\W*(?:(?:oh|so|and|well|hmm+|ooh|maybe|or),?\s+)?(?:(?:is|was)\s+it\s+(?:on|in|at|under|near|by|inside|"
                     r"written|saved|stored|kept|somewhere|anywhere)\b|(?:can|could|would|will)\s+you\b|did\s+it\s+go\b)", _I)
_T_OR = re.compile(r"\w[^,?]*\bor\s+(?:something|the\s+|a\s+|an\s+|one\s+|older|younger|[a-z]+er\b)", _I)  # two to pick from
_T_HOPE = re.compile(r"\b(?:hope|hopefully|wish|fingers\s+crossed)\b", _I)  # her wish for him is not his fact
_T_NOT_FRAGMENT = re.compile(r"\b(?:me|my|mine|myself|that|this|one's)\b", _I)  # "That one's a mystery to me."


def _new_word(text: str, ground: Ground) -> bool:
    """A content word nothing grounds the turn: not small, ordinary, honest, a number, or a word of the ground."""
    for token in _TOKEN.findall(straight(text).lower()):
        if token in _FUNCTION or token in _ORDINARY or token in _NUMBER_WORD or token in ground.words:
            continue
        r = _root(token)
        if r in _HONEST or r in ground.words:  # not the root in the small words: "mines" is not "mine"
            continue
        return True
    return False


def _tells(sentence: str, ground: Ground, first: bool) -> bool:
    """Round 44 (1): a sentence of hers with no name or number that tells him a fact of his life nothing grounds: in one
    of the closed shapes (_T_SHAPES; her answer's opening, a copula or a hedge; a yes-no question about it; an answer
    fragment as her first sentence), with a content word nothing grounds the turn."""
    t = _C_DASH.sub(r"\1, ", straight(sentence))
    if t.rstrip().endswith("?") and _T_HELP.match(t):
        return False  # she asks him to look or tell her, or where it is kept ("Can you check her booking?")
    m = _T_WHICH.match(t)
    if m and _new_word(m.group(1), ground):
        return True  # "Which restaurant?": she asks which of a thing he never named, so the thing is hers
    if _T_ASKS.match(t) and t.rstrip().endswith("?") and not _C_YESNO.search(t):
        return False  # she asks him back ("Does she have one you always buy?")
    if any(shape.search(t) for shape in _T_SHAPES):
        return _new_word(_NOT_KNOWN.sub(" ", _T_GUESS.sub(" ", t)), ground)  # the guess marker's own words, or her not knowing, are not her value
    if _T_NOT.match(t) or _NOT_KNOWN.search(t):  # "That's not come up.", "That's beyond me."
        return False
    m = _C_COPULA.match(t) or _C_HEDGED.match(t)
    if m and _new_word(t[m.end():], ground):
        return True
    if t.rstrip().endswith("?") and _T_OR.search(t):
        return False  # she gives him two to pick from ("Older or younger?"): an ask, not his fact
    if t.rstrip().endswith("?") and _C_YESNO.search(t):
        return _new_word(t, ground)
    tail = bool(_T_FROM_WHAT.search(t))
    t = _T_FROM_WHAT.sub("", t)
    if not _fragment(t) or _T_NOT_FRAGMENT.search(t) or _T_HOPE.search(t):
        return False
    # an answer fragment: as her first sentence; after it, only a short one, a question, or one with a confirm tag
    head, comma, rest = t.partition(",")
    later = tail or len(_C_WORD.findall(t)) <= 4 or t.rstrip().endswith("?") or bool(comma and _CONFIRM.match(rest.lstrip()))
    return (first or later) and _new_word(t, ground)


# Round 44 (2a): a name given as his after her answer ("Say hi to your Aunt Mabel."): a possessive of his, then a
# capitalised word nothing she was shown holds.
_HIS_NAME = re.compile(r"\b(?i:your|his|her|their)\s+(?:(?i:[a-z']+)\s+){0,2}?([A-Z][A-Za-z']*)")


def _his_name(sentence: str, ground: Ground) -> bool:
    return any(not ground.name(low) and low not in _FUNCTION and _root(low) not in _HONEST and low not in _ORDINARY
               for m in _HIS_NAME.finditer(straight(sentence)) for low in [m.group(1).lower()])


# ------------------------------------------------------------------------------------------------ a name he gave
# A name he gave her is his to fill in: given "My sister Ines is coming to stay", she said "Ines. Her full name is Ines
# Ishikawa." (week run 47384609642, seed 2, d3-02). A capitalised word that follows a name she was given ("Ines
# Ishikawa"), or a "full name", "surname" or "last name" with a word nothing she was given holds, is her own addition:
# the word, or the sentence that tells it, is left out.
_CAPITAL = re.compile(r"\b[A-Z][a-z'’]+(?:-[A-Z][a-z]+)?\b")
_FULL_NAME = re.compile(r"\b(?:full|last|second|family|maiden)\s+name\b|\bsurname\b", _I)


_PERSON = re.compile(r"\b(?i:(?:my|our|his|her)\s+(?:little\s+|big\s+|older\s+|younger\s+|best\s+)?(?:sister|brother|mum|mom|"
                     r"mother|dad|father|son|daughter|wife|husband|partner|girlfriend|boyfriend|friend|boss|cousin|aunt|"
                     r"uncle|nan|gran|grandma|grandpa|grandmother|grandfather|niece|nephew|neighbour|neighbor|colleague|"
                     r"flatmate|roommate|cat|dog|kid|baby))\s+([A-Z][a-z'’]+)|\b(?i:called|named)\s+([A-Z][a-z'’]+)")


def people(texts: Iterable[str]) -> frozenset[str]:
    """The people (and pets) he named: "my sister Ines", "my cat Miso", "a dog called Pip"."""
    return frozenset((m.group(1) or m.group(2)).lower() for t in texts if t for m in _PERSON.finditer(t))


def known_names(texts: Iterable[str]) -> frozenset[str]:
    """The capitalised words in what she was given: his words, her memory's lines, the context, her persona."""
    return _ALWAYS | frozenset(w.lower() for t in texts if t for w in _CAPITAL.findall(t))


_ALWAYS = frozenset("""i i'm i'll i've i'd monday tuesday wednesday thursday friday saturday sunday january february march
april may june july august september october november december""".split())


def _added(sentence: str, known: frozenset[str], persons: frozenset[str]) -> tuple[str, bool]:
    """(the sentence without a name added to one he gave, was one added); "" when the whole sentence goes."""
    names = [(m, m.group(0).lower() in known) for m in _CAPITAL.finditer(sentence)]
    if _FULL_NAME.search(sentence) and any(not k and m.start() > len(sentence) - len(sentence.lstrip()) for m, k in names):
        return "", True
    out, last, fired = [], 0, False
    for (prev, _prev_known), (m, k) in zip(names, names[1:]):
        if prev.group(0).lower() in persons and not k and sentence[prev.end():m.start()] == " ":
            out.append(sentence[last:prev.end()])
            last, fired = m.end(), True
    if not fired:
        return sentence, False
    out.append(sentence[last:])
    return "".join(out), True


def trim_names(segments: list[Segment], known: frozenset[str], persons: frozenset[str] = frozenset()
               ) -> tuple[list[Segment], bool]:
    """Her reply without a name or surname added to a name she was given: (segments, did the rule act)."""
    kept: list[Segment] = []
    fired = False
    for segment in segments:
        parts = []
        for sentence in _NAME_SENTENCE.findall(segment.text):
            text, added = _added(sentence, known, persons)
            fired = fired or added
            if text.strip():
                parts.append(text.strip())
        if parts:
            kept.append(Segment(" ".join(parts), segment.tone))
    if not fired:
        return segments, False
    return kept, True
