"""What she knows of them, by kind, read from what she keeps (memory-max, "knowledge, not sentences"): what they like and
don't, who their people are and the latest of each, their pets, their plans with the day, what they want to learn or do,
their work, where they live, and the rest a friend would know.

Nothing here is stored: each line is read from a fact she holds, and carries that fact's key, so Forget, Fix and a flagged
turn take the knowledge with the fact it came from. The line is their own words turned to them ("I love pistachio ice
cream." is "You love pistachio ice cream."): it says nothing they did not say, and guesses no he or she.

AmikaCore MemoryKnows.swift is the same, line for line; tools/memory_vectors.py records the shared cases (knows.json).
Made-up names only."""
from __future__ import annotations

import functools
import re
from dataclasses import dataclass
from datetime import date, timedelta
from typing import Callable, Iterable, Optional

from . import memory as m

KINDS = ("person", "pet", "like", "dislike", "plan", "goal", "work", "home", "about")

_R = m._Rule
_I = re.I

# ------------------------------------------------------------------------------------------------ their words, to them
_YOU = {"i": "you", "i'm": "you're", "im": "you're", "i've": "you've", "ive": "you've", "i'll": "you'll", "i'd": "you'd", "me": "you",
        "my": "your", "mine": "yours", "myself": "yourself", "we": "you", "we're": "you're", "we've": "you've", "we'll": "you'll",
        "we'd": "you'd", "us": "you", "our": "your", "ours": "yours", "ourselves": "yourselves",
        "they": "you", "their": "your"}
_THEY = {"i": "they", "i'm": "they're", "im": "they're", "i've": "they've", "ive": "they've", "i'll": "they'll", "i'd": "they'd",
         "me": "them", "my": "their", "mine": "theirs", "myself": "themself", "we": "they", "we're": "they're", "we've": "they've",
         "we'll": "they'll", "we'd": "they'd", "us": "them", "our": "their", "ours": "theirs", "ourselves": "themselves"}
_AM_WAS = _R(r"\b(i(?:\s+(?:\w+ly|also|still|just|never|always))?)\s+(am|was)\b", _I)
_WAS_I = _R(r"\b(am|was)\s+i\b", _I)
_AND_I = _R(r"^((?:my|our)\s+(?:" + m._ROLE + "|" + m._RELATION + r"|mates?|friends?|kids?|parents|family|mum|mom|dad|gran|nan)(?:\s+(?-i:[A-Z])[a-z]+)?)\s+and\s+i\b(?!')", _I)
_ME_AND = _R(r"^(?:me|myself)\s+and\s+", _I)
_WORD = _R(r"[A-Za-z][A-Za-z']*")
_OPENING = _R(r"^\W*(?:(?:hey|hi|hello|oh|ah|aw+|so|and|but|ok(?:ay)?|well|right|anyway|also|actually|lol|haha+|hm+|um+|wow|yeah|yes|no|"
              r"honestly|seriously|alright|amika|btw|by\s+the\s+way|you\s+know|guess\s+what|fyi)\b[\s,.!:;-]*)+(?=\S)", _I)


# How people type: the marks and the "I" they leave out ("cant abide karaoke", "retired from the post office", "got a
# tortoise called Admiral") are put back before a line is read or shown. Only a word that can be nothing else is changed.
_TYPED = tuple((_R(p, _I), to) for p, to in (
    (r"\brly\b", "really"), (r"\bb-?day\b", "birthday"), (r"^((?:(?:in|on|next|this)\s+[\w ]{2,14}?,?\s+)?)were\s+(?=\w+ing\b)", r"\1we're "),
    (r"\bim\b", "I'm"), (r"\bive\b", "I've"), (r"\b(ca|do|wo|did|is|was|does|have|has|could|would|should|are)nt\b", r"\1n't"),
    (r"\b(s?he)s\b(?=\s+\w)", r"\1's"), (r"\btheyre\b", "they're"), (r"\bwanna\b", "want to"), (r"\bgonna\b", "going to"),
    (r"\bfixing\s+to\b", "planning to"), (r"\btho\b", "though"), (r"\bn\b(?=\s+\w)", "and"),
    (r"\bits\s+(?=(?:a|an|the|in|on|at|so|really|been|called|not|my|just)\b)", "it's "),
    (r"\b(birthday)s\s+(?=(?:in|on|the|next|this|tomorrow)\b)", r"\1's "),
    (r",\s*me\s+i\b", ", I"), (r"^((?:(?:i|we)\s+)?(?:love|like|hate|enjoy|can'?t\s+(?:stand|abide|bear))\s[^,.!?]*?\w)\s+me(?=[,.!]|$)", r"\1")))
_NO_I = tuple((_R(p, _I), to) for p, to in (
    (r"^(?=(?:been|got|gotten|always\s+wanted|just\s+(?:been|got|started|moved|finished|bought))\s)", "I've "),
    (r"^(?=(?:having|going|seeing|taking|moving|learning|saving|starting|working|training|trying|hoping|planning|allergic|vegetarian|vegan|"
     r"retired\s+now|not\s+(?:a\s+)?(?:big\s+|huge\s+)?(?:fan|keen|into)|obsessed|really\s+into|terrified|scared|still\s+\w+ing)\b)", "I'm "),
    (r"^(?=(?:big|huge|massive|total)\s+fan\b)", "I'm a "), (r"^(?=fan\s+of\b)", "I'm a "),
    (r"^(?=(?:can'?t\s+(?:stand|abide|bear|eat|drink|wait|swim|drive)|don'?t\s+(?:like|eat|drink|smoke|drive)|(?:really\s+|absolutely\s+|just\s+)?(?:love|hate|prefer|enjoy|adore|loathe|retired|moved|quit|"
     r"started|finished|passed|bought|adopted|signed\s+up|grew\s+up|work|live|play|used\s+to))\s)", "I ")))


def _swap(rx: "m._Rule", to: str, text: str) -> str:
    """`rx` in `text` written as `to`, where \\1 is what its first group holds."""
    out, at = [], 0
    for found in rx.finditer(text):
        out += [text[at:found.start()], to.replace("\\1", found.group(1) or "") if "\\1" in to else to]
        at = found.end()
    return "".join(out) + text[at:]


def _written_out(text: str) -> str:
    for rx, to in _TYPED:
        text = _swap(rx, to, text)
    for rx, to in _NO_I:
        if rx.search(text):
            return to + text[:1].lower() + text[1:]
    return text


def _turned(text: str, table: dict[str, str]) -> str:
    text = _written_out(_OPENING.sub("", text).strip() or text.strip())
    if (found := _AND_I.search(text)):
        text = "I and " + found.group(1) + text[found.end():]
    elif (found := _ME_AND.search(text)):
        text = "I and " + text[found.end():]
    out, at = [], 0
    text = "".join(_were(text))
    for w in _WORD.finditer(text):
        to = table.get(m.straight(w.group(0)).lower())
        if to is None or (w.group(0) == "US") or (w.start() and text[w.start() - 1] in "'’"):
            continue
        out += [text[at:w.start()], to]
        at = w.end()
    text = ("".join(out) + text[at:]).strip()
    text = text[:1].upper() + text[1:]
    return text if text.endswith((".", "!", "?", "\"", "”")) else text + "."


def _were(text: str) -> list[str]:
    """ "I am" and "I was" as "I are" and "I were": you and they take one verb."""
    out, at = [], 0
    for found in _AM_WAS.finditer(text):
        out += [text[at:found.start(2)], "are" if found.group(2).lower() == "am" else "were"]
        at = found.end(2)
    return [*out, text[at:]]


def as_you(text: str) -> str:
    """Their words, or a line kept of them ("They like jazz."), said to them: "You like jazz."."""
    return _turned(text, _YOU)


def as_they(text: str) -> str:
    """Their words told of them, with no he or she guessed: "I love jazz" is "They love jazz."."""
    return _turned(text, _THEY)


# ------------------------------------------------------------------------------------------------ which kind it is
# Each is read on their words turned to them ("You love jazz."), one sentence at a time. Closed shapes: what none reads
# is no knowledge, and stays a note of the day.
_ADV = r"(?:\s+(?:really|just|also|still|absolutely|totally|honestly|actually|always|truly|properly|quite|so|do|secretly|kind\s+of|kinda|bit|a|now|currently|even|been|never|only|both|all))*"
_DONT = r"(?:\s+(?:don'?t|do\s+not|can'?t|cannot|never|won'?t|didn'?t)(?:\s+(?:really|even|much))?)"
_YOU_ = r"\byou(?:\s+and\s+[^,.;]{2,40}?)?"
_DISLIKES = _R(_YOU_ + _ADV + r"(?:\s+(?:hate|dislike|detest|loathe|despise)\b(?!\s+(?:to\s+(?:say|ask|admit)|it|that|this|him|her|them|you)\b)"
               r"|" + _DONT + r"\s+(?:like|love|enjoy|stand|bear|abide|fancy|care\s+for|get\s+on\s+with|eat|drink)\b(?!\s+(?:it|that|this|him|her|them|you|to\s+(?:say|be))\b))"
               r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:not" + _ADV + r"\s+(?:a\s+)?(?:(?:big|huge|great)\s+)?(?:fan\s+of|into|keen\s+on|fond\s+of)|sick\s+of|tired\s+of|scared\s+of|terrified\s+of|afraid\s+of|put\s+off\s+by)\b"
               r"|\byour\s+(?:least\s+favou?rite|worst\s+nightmare|pet\s+hate)\b|\b(?:makes?|made)\s+you\s+(?:gag|sick|heave|cringe|want\s+to\s+(?:scream|cry|heave))\b"
               r"|\b(?:drives?)\s+you\s+(?:nuts|crazy|mad|bonkers|up\s+the\s+wall)\b|\bnot\s+(?:a|your)\s+(?:(?:big|huge|great)\s+)?(?:fan\s+of|thing|cup\s+of\s+tea)\b"
               r"|\b(?:gives?)\s+you\s+the\s+(?:creeps|ick)\b|^hates?\b|^can'?t\s+stand\b|^not\s+(?:a\s+)?(?:big\s+)?(?:fan|keen)\b", _I)
_LIKES = _R(_YOU_ + r"(?:'ve)?" + _ADV + r"\s+(?:like|love|loved|enjoy|enjoyed|adore|prefer|dig|fancy|live\s+for|swear\s+by|get\s+a\s+kick\s+out\s+of|can'?t\s+get\s+enough\s+of|have\s+a\s+soft\s+spot\s+for|grew\s+to\s+love|got\s+into|gotten\s+into|have\s+got\s+into)\b"
            r"(?!\s+(?:it|that|this|him|her|them|you|the\s+(?:idea|sound|look)\s+of\s+(?:it|that|this)|your\s+(?:" + m._RELATION + r"|family|kids?|job))\b(?!\s+when))"
            r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:(?:a|an)\s+)?(?:(?:big|huge|massive|total|real|proper|lifelong|great)\s+)*(?:fan\s+of|into(?!\s+(?:the|work|a)\b)|keen\s+on|fond\s+of|obsessed\s+with|mad\s+(?:about|on|for)|crazy\s+about|passionate\s+about|hooked\s+on|addicted\s+to|partial\s+to|a?\s*sucker\s+for)\b"
            r"|\b[\w-]+(?:'s|'re|\s+is|\s+are)\s+your\s+(?:favou?rites?|thing|jam|passion|happy\s+place|guilty\s+pleasure)\b|\byour\s+(?:all[\s-]time\s+)?(?:favou?rites?|fave|guilty\s+pleasure|happy\s+place|passion)\b"
            r"|\bnothing\s+beats\b|\b(?:makes?)\s+you\s+(?:so\s+|really\s+)?happy\b|\bcheers?\s+you\s+up\b|^(?:big|huge|massive|total)?\s*fan\s+of\b|^(?:love|loving|really\s+into|obsessed\s+with)\b", _I)
_WOULD = _R(r"\byou(?:'d|\s+would)" + _ADV + r"\s+(?:like|love|prefer|hate)\b", _I)
_TRIVIAL = (r"(?:go\s+(?:to\s+(?:bed|sleep)|home|back|out|now)|sleep|cry|scream|know|see\s+(?:it|that|you|if)|talk|chat|eat|have\s+(?:a\s+)?(?:nap|bath|shower|drink|coffee|tea|lunch|dinner|chat|look)|be\s+(?:alone|left|honest|sick)|"
            r"say|ask|tell|hear|die|disappear|hide|curl|lie\s+down|sit|stay\s+(?:in|home)|leave|get\s+(?:up|out|home|back|some\s+sleep)|do\s+(?:it|that|this|nothing|anything|something)|make\s+sure|order|watch|check|call|text|thank|apologi[sz]e|"
            r"believe|think|punch|throw|give\s+up|end|hurt|kill|stop\s+(?:talking|thinking|feeling|being))\b")
_WANTS = _R(r"(?:" + _YOU_ + _ADV + r"\s+(?:want|hope|plan|intend|mean|aim|need|have\s+(?:always\s+)?wanted|always\s+wanted)\s+to"
            r"|\byou(?:'ve|\s+have)" + _ADV + r"\s+(?:always\s+)?(?:wanted|decided|promised\s+yourself|resolved|vowed)\s+to"
            r"|\byou(?:'d|\s+would)" + _ADV + r"\s+(?:love|like)\s+to|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:hoping|planning|aiming|trying|determined|dying|saving\s+up|looking|learning(?:\s+how)?)\s+to"
            r"|\byour\s+(?:(?:big|main|new|life'?s?)\s+)?(?:dream|goal|aim|plan|ambition|resolution|new\s+year'?s\s+resolution)\s+is(?:\s+to)?"
            r"|\bone\s+day\s+you(?:'ll|'d|\s+will|\s+want\s+to|\s+hope\s+to)?" + _ADV + r")\s+(?!" + _TRIVIAL + r")\w+", _I)
_WORKING_ON = _R(r"\byou(?:'re|\s+are|'ve\s+been|\s+have\s+been|'ve\s+(?:just\s+)?(?:started|begun|signed\s+up)|\s+(?:just\s+)?(?:started|began|signed\s+up))" + _ADV
                 + r"\s+(?:learning|teaching\s+yourself|training\s+(?:for|to)|practi[sc]ing|saving(?:\s+up)?(?:\s+for|\s+to)|working\s+(?:on|towards?)|cutting\s+(?:down|back|out)|giving\s+up|quitting|"
                 r"revising\s+for|trying\s+for|going\s+to\s+(?:learn|start|try|quit|stop|give\s+up|write|build|run|teach)|for\s+(?:a|the|an))\b"
                 r"|\byou(?:'ve|\s+have)?" + _ADV + r"\s+(?:quit|given\s+up|gave\s+up|stopped)\s+(?:smoking|drinking|vaping|sugar|alcohol|coffee|caffeine|meat|gambling)\b"
                 r"|\byou(?:'re|\s+are)" + _ADV + r"\s+doing\s+(?:a|an|the)\s+(?:[\w-]+\s+){0,2}(?:marathon|triathlon|10k|5k|half|course|challenge|climb|swim|ride)\b"
                 r"|\byou\s+(?:need|have)\s+to\s+(?:save|learn|get\s+fit|lose\s+weight)\b", _I)
_JOBS = ("accountant actor actress analyst architect artist baker barber barista bartender bricklayer builder butcher carer carpenter "
         "cashier chef cleaner coach consultant cook copywriter courier dentist designer developer doctor driver editor electrician "
         "engineer farmer firefighter florist gardener hairdresser illustrator joiner journalist judge lawyer lecturer librarian "
         "lifeguard manager mechanic midwife miner musician nanny nurse optician painter paramedic pharmacist photographer "
         "physio physiotherapist pilot plasterer plumber postie postman potter programmer psychologist receptionist reporter "
         "researcher roofer sailor scientist secretary solicitor student surgeon surveyor tailor teacher technician therapist "
         "translator tutor vet waiter waitress welder writer")
_WORKS = _R(r"\byou(?:'ve|'re|\s+have|\s+are)?" + _ADV + r"\s+(?:work(?:ed|ing)?\s+(?:as|at|in|for|on|with|from|nights|days|shifts|part|full|freelance)\b(?!\s+(?:it|this|that|your|the\s+(?:garden|house|car))\b)"
            r"|teach\b(?!\s+yourself)|studying\b|study\b|training\s+(?:as|to\s+be)\b|retired\b|self[\s-]employed\b|unemployed\b|between\s+jobs\b|freelanc\w+\b|run\s+(?:a|an|the|your\s+own)\s+(?:[\w-]+\s+){0,3}(?:shop|business|company|caf[eé]|bakery|studio|farm|pub|salon|restaurant|team|stall|firm)\b"
            r"|drive\s+(?:a\s+|the\s+)?(?:\w+\s+)?(?:bus(?:es)?|taxi|cab|lorry|lorries|van|truck|train|trams?)\b)"
            r"|\byou(?:'re|\s+are|\s+were|'ve\s+been)" + _ADV + r"\s+(?:(?:a|an|the)\s+)?(?:[\w-]+\s+){0,2}(?:" + "|".join(_JOBS.split()) + r")\b(?!\s+(?:of|for\s+punishment))"
            r"|\byou(?:'re|\s+are)" + _ADV + r"\s+(?:a|an|the)\s+(?:[\w-]+\s+){1,3}(?:at|for)\s+(?:the|a|an|(?-i:[A-Z]))"
            r"|\byour\s+(?:(?:new|old|day|current|last)\s+)?(?:job|work|boss|shifts?|degree|course|career|office|business|company)\b(?=.*\b(?:is|are|'s|at|in|starts?|called)\b)|\bstart(?:ing|ed)?\s+(?:a|your|the)\s+new\s+job\b|\bgot\s+(?:a|the)\s+(?:new\s+)?job\b"
            r"|\bgot\s+(?:promoted|laid\s+off|made\s+redundant|fired|sacked)\b", _I)
_LIVES = _R(r"\byou(?:'ve|\s+have|'re|\s+are)?" + _ADV + r"\s+(?:shar(?:e|ing)|rent(?:ing)?|bought|got|found|have|own|buying|getting)\s+(?:a|an|the|your|your\s+own)\s+(?:[\w-]+\s+){0,3}?(?:house|flat|apartment|studio|place|cottage|bungalow|room|bedsit|houseboat|farm)\b"
            r"|\byou(?:'ve|'re|\s+have|\s+are)?" + _ADV + r"\s+(?:live|living|moved|moving|move|come\s+from|from|based|grew\s+up|were\s+born|born)\b(?:\s+(?:house|here|out))?\s*(?:in|to|from|at|near|on|with|by|into|just)?\b"
            r"|\byour\s+(?:(?:new|old|little|tiny)\s+)?(?:flat|house|home|apartment|place|hometown|cottage|street|road|village|town|city|address)\s*(?:'s|is|are|has)\b", _I)
_PETS = r"dogs?|pupp(?:y|ies)|pups?|cats?|kittens?|kitt(?:y|ies)|rabbits?|bunn(?:y|ies)|hamsters?|guinea\s+pigs?|gerbils?|budgies?|parrots?|cockatiels?|canar(?:y|ies)|hens?|chickens?|ducks?|horses?|pon(?:y|ies)|goats?|tortoises?|turtles?|lizards?|geckos?|snakes?|goldfish|ferrets?|greyhounds?|terriers?|spaniels?|labradors?|collies?|tabb(?:y|ies)|pets?"
_PET = _R(r"\byour\s+(?:[\w-]+\s+){0,3}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|tree))|\byou've\s+(?:a|an|one|two|three|four|five|six|\d+|some)\s+(?:[\w-]+\s+){0,3}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|costume))|\byou(?:'ve|\s+have|'re|\s+are)?" + _ADV
          + r"\s+(?:got|have|had|own|keep|adopted|adopting|rescued|picked\s+up|bought|getting|get|brought\s+home|foster(?:ed|ing)?)\s+(?:[\w,'-]+\s+){0,5}?(?:" + _PETS + r")\b(?!\s+(?:food|person|shop|sitter|costume))", _I)
_PET_NAMES = _R(r"\b(?:called|named|name\s+is|name's)\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)"
                r"|\b(?:" + _PETS + r")\b(?:\s+is|,|:|\s+-)?\s+((?-i:[A-Z])[\w'-]+(?:(?:,\s*|\s+and\s+|,\s*and\s+)(?-i:[A-Z])[\w'-]+)*)"
                r"|^((?-i:[A-Z])[\w'-]+)\s+(?:is\s+)?your\s+(?:[\w-]+\s+){0,2}(?:" + _PETS + r")\b", _I)
_SOON = _R(r"\b(?:in|this|next|over|for|early|late|by)\s+(?:the\s+)?(?:early\s+|late\s+)?(?:january|february|march|april|may|june|july|august|september|october|november|december|spring|summer|autumn|winter|new\s+year|week|month|year|weekend|christmas|easter|term|half\s+term)\b"
           r"|\bin\s+(?:a|\d+|two|three|four|five|six|seven|a\s+few|a\s+couple\s+of)\s+(?:days?|weeks?|months?)\b", _I)
_AHEAD = _R(r"\b(?:going|off\s+to|flying|travelling|traveling|getting|having|have|got|moving|starting|start|visiting|coming|comes|doing|running|seeing|meeting|will|'ll|due|booked|planned|is\s+on|are\s+on|you're\s+\w+ing|expecting|hosting|taking|sitting|joining|leaving)\b", _I)
_GONE = _R(r"\b(?:yesterday|last\s+(?:night|week|month|year|summer|winter|spring|autumn|weekend|time)|ago|used\s+to|back\s+in|was|were|went|had|did|died|passed\s+away)\b", _I)
_HABIT = _R(r"\byou(?:'re|\s+are)?" + _ADV + r"(?:\s+(?:usually|often|mostly|sometimes|normally))?\s+(?:play|sing|collect|keep|swim|cycle|walk|bake|cook|paint|draw|knit|sew|crochet|garden|fish|climb|dance|volunteer|coach|hike|surf|ski|skate|"
            r"box|row|sail|brew|write|act|juggle|restore|build|make|grow|do\s+(?:yoga|pilates|karate|judo|crosswords|pottery|improv|photography)|go\s+(?:for\s+(?:a|my)\s+(?:\w+\s+)?(?:run|walk|swim|jog|ride)|running|swimming|climbing|dancing|fishing|to\s+(?:the\s+gym|church|choir|yoga|mosque|temple)))\b(?!\s+(?:sure|it|that|this|sense|me)\b)"
            r"|\byou(?:'ve\s+been|\s+have\s+been)\s+(?:running|swimming|cycling|walking|painting|playing|doing|going\s+to)\b", _I)
_EVERY = _R(r"^you\b.*\b(?:every|most|each)\s+(?:single\s+)?(?:morning|night|evening|day|week|weekend|month|(?:mon|tues|wednes|thurs|fri|satur|sun)day)s?\b", _I)
_NAME_OR_BIRTHDAY = _R(r"^your\s+name\s+is\b|\byour\s+birthday\b|\byou\s+turn(?:ed)?\s+(?:\d+|\w+teen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)\b|\byou'?(?:re|ll\s+be|\s+are|\s+will\s+be)\s+(?:\d{2}|(?:twenty|thirty|forty|fifty|sixty|seventy|eighty)(?:[\s-]\w+)?)(?:\s+(?:years\s+old|now|on|in|this|next|tomorrow))?(?:\W*$|,|\s+and\b)", _I)
_HEALTH = _R(r"\b(?:allerg\w*|intoleran\w*|vegetarian|vegan|pescatarian|coeliac|celiac|diabetic|asthma\w*|epilep\w*|migraines?|dyslexi\w*|adhd|autis\w*|low\s+iron|an(?:a)?emi[ac]|high\s+blood\s+pressure|cholesterol|sober|teetotal|insomnia\w*|arthriti\w*|dairy[\s-]free|gluten[\s-]free|colou?r[\s-]blind|left[\s-]handed|deaf|wear\s+(?:glasses|hearing\s+aids?)|you\s+don'?t\s+(?:drink|smoke|vape|drive))\b", _I)
_ANOTHERS_HEALTH = _R(r"\b(?:he|she|they)(?:'s|'re|\s+(?:is|are|has|have|was))\s+(?:(?:a|an|also|really|very|now|been)\s+)*[\w-]+", _I)
_HE_OPENS = _R(r"^(?:and\s+|but\s+)?(?:she|he)(?=\s|'s\b|'ll\b|'d\b)", _I)
_THEY_OPEN = _R(r"^(?:and\s+|but\s+)?(?:she|he|they|her|his|their|it|its)(?:'s|'re|'ve|'ll|'d)?\b", _I)
_MOOD = _R(r"\byou(?:'re|\s+are|\s+feel|\s+felt|\s+were)" + _ADV + r"\s+(?:nervous|worried|scared|sad|happy|tired|stressed|excited|anxious|lonely|angry|upset|proud|exhausted|knackered|bored|fine|ok(?:ay)?|good|great|down|low|sick|ill|hungry|cold|hot|late|busy)\b", _I)
_YOUR_SOMEONE = _R(r"\byour\s+(?:(?:little|big|older|younger|elder|old|new|lovely|best|ex|late|twin|great|dear|good|oldest|closest)\s+)*(" + m._ROLE + r"|" + m._RELATION
                   + r"|grandad|granddad|gran|nan|nana|grandma|grandpa|mum|mom|dad|mate|kids?|children|parents|family)\b(?:'s)?(?:,)?(?:\s+((?-i:(?:Mr|Mrs|Ms|Dr|Miss)\.?\s+)?(?-i:[A-Z])[a-z][\w-]*))?", _I)
_YOU_OPEN = _R(r"^you\b", _I)
# "my lad Caspian", "my old teacher Ivo": whoever a name follows straight after what they are to them
_YOUR_NAMED = _R(r"\byour\s+(?:[a-z][\w-]*\s+){0,2}?(?!(?:car|van|bike|boat|truck|local|house|flat|phone|laptop|band|team|school|company|street|road|village|town|city|shop|favou?rite|last|first|next|new|old|usual|"
                 r"beloved|dear|own|trusty|little|big|name|birthday|surname|whole|entire|weekly|daily|sunday|saturday|friday)\b)((?-i:[a-z])[a-z-]+)\s+((?-i:[A-Z][a-z]+))\b", _I)
_KIN_FIRST = _R(r"^(mum|mom|dad|gran|nan|nana|grandad|granddad|grandma|grandpa|granny)(?:'s|'ll|'d)?\b", _I)


@dataclass(frozen=True)
class Known:
    """One thing she knows. `kind`: one of KINDS. `text`: the line, written to them. `person`: whose it is, a name or a
    relation ("Maya", "dad"). `key`: the fact it is read from. `at`: when they said it. `event_on`: its day (ISO), if any."""
    kind: str
    text: str
    person: Optional[str]
    key: str
    at: float
    event_on: Optional[str] = None
    source: str = ""
    told: str = ""  # the same line told of them ("They love jazz."), for her own notes: there "you" is she


def pet_names(line: str) -> list[str]:
    if (found := _PET_NAMES.search(line)) is None:
        return []
    names = next(g for g in found.groups() if g)
    return [n for n in re.split(r",\s*and\s+|,\s*|\s+and\s+", names) if n not in m._NOT_A_NAME and n not in ("You", "Your")]


@functools.lru_cache(maxsize=20_000)
def _shape(line: str) -> str:
    """The kind of a line written to them, by its own words alone; "" for none. Whose it is comes after (`knowledge`)."""
    s = m.straight(line)
    bare = m._QUOTED.sub(" ", s)
    if _NAME_OR_BIRTHDAY.search(bare):
        return "about"
    if _WANTS.search(bare) or _WORKING_ON.search(bare):
        return "goal"
    if _HEALTH.search(_ANOTHERS_HEALTH.sub(" ", bare)) and re.search(r"\byou(?:'\w+)?\b", bare, _I):
        return "about"
    if not _WOULD.search(bare) and not m._NOT_HIS_SENTENCE.search(re.sub(r"\byou\b", "i", bare, flags=_I)):
        if _DISLIKES.search(bare):
            return "dislike"
        if _LIKES.search(bare):
            return "like"
    return ""


def _whose(line: str, names: dict[str, str]) -> tuple[str, bool]:
    """(who the line is about, whether it opens on them): someone of theirs named in it, or a relation of theirs."""
    s = m.straight(line)
    for w in re.finditer(r"[A-Z][\w-]+", s):
        if w.group(0).lower() in names:
            return names[w.group(0).lower()], w.start() == 0
    if (found := _YOUR_SOMEONE.search(s)):
        return found.group(2) or found.group(1).lower(), found.start() == 0
    if (found := _YOUR_NAMED.search(s)) and found.group(2) not in m._NOT_A_NAME and not re.search(r"(?:" + _PETS + r")$", found.group(1), _I):
        return found.group(2), found.start() == 0
    if (found := _KIN_FIRST.search(s)):
        return found.group(1).lower(), True
    return "", False


def _role_of(who: str, line: str) -> str:
    """What someone named in the line is to them: "Your mate Callum is moving out" gives "mate"."""
    s = m.straight(line)
    for rx in (_YOUR_SOMEONE, _YOUR_NAMED):
        if (found := rx.search(s)) and found.group(2) == who:
            return found.group(1).lower() if found.group(1)[:1].islower() else ""
    return ""


_BOTH = _R(r"\s*,?\s+(?:and|but)\s+(?=(?:i|i'm|im|i've|ive|we|we're|we've|my|our)\b)", _I)


def _parts(sentence: str) -> list[str]:
    """One sentence that tells two things of two kinds, as two ("I work at a garden centre but I want to be a vet"); any
    other as it is."""
    if (found := _BOTH.search(sentence)) is None:
        return [sentence]
    first, second = sentence[:found.start()].strip(), sentence[found.end():].strip()
    a, b = _kind_alone(as_you(first)), _kind_alone(as_you(second))
    return [first, second] if a and b and a != b else [sentence]


def _kind_alone(line: str) -> str:
    return (_shape(line) or ("pet" if _PET.search(line) else "work" if _WORKS.search(line) else "home" if _LIVES.search(line) else ""))


def knowledge(facts: Iterable[m.Fact], day_of: Callable[[float], date] = date.fromtimestamp) -> list[Known]:
    """What the facts say of them, oldest first, each line once. `day_of`: the day a time falls on where they are (a plan's
    day is read from the day they said it)."""
    out: list[Known] = []
    who_is: set[str] = set()  # the named people whose line "Callum is your mate." is in
    people: dict[str, str] = {}  # each name, lower case: the name as she writes it
    pets: dict[str, str] = {}
    last: tuple[str, str, float] = ("", "", 0.0)  # what "she" or "it" in the next sentence is: (person | pet, who, when)
    said: set[str] = set()

    def add(kind: str, line: str, who: str, f: m.Fact, day: Optional[str] = None, told: str = "") -> None:
        bare = re.sub(r"\W+", " ", m.straight(line).lower()).strip()
        if bare not in said:
            said.add(bare)
            out.append(Known(kind, line, who or None, f.key, f.at, day, f.kind, told or line.replace(" is your ", " is their ", 1)))

    for f in facts:
        if f.kind == "list":
            continue
        if f.kind == "person" and f.person:
            relation = re.sub(r"^.*? is (?:(?:his|her|their) )?(.+?)\.?$", r"\1", m.straight(f.text))
            people[m.straight(f.person).lower()] = f.person
            people.setdefault(m.straight(f.person).split()[-1].lower(), f.person)
            add("person", f"{f.person} is your {relation}." if "'" not in relation else f"{f.person} is {relation}.", f.person, f)
            who_is.add(f.person.lower())
            last = ("person", f.person, f.at)
            continue
        text = m._unwrapped(f.text)
        for sentence in [part for one in m._sentences(text) if not m.untold(one) for part in _parts(one)]:
            line, told = as_you(sentence), as_they(sentence)
            who, opens = _whose(line, people)
            day = m.event_day(sentence, day_of(f.at))
            on = day.isoformat() if day else None
            kind = _shape(line)
            of_you = bool(re.search(r"\byou(?:'\w+)?\b", m.straight(line), _I))
            pet = next((pets[w.lower()] for w in re.findall(r"[A-Z][\w-]+", m.straight(line)) if w.lower() in pets), "")
            if _THEY_OPEN.search(line) and last[1] and f.at - last[2] <= m.PRONOUN_MINUTES * 60:
                if last[0] == "pet":
                    pet = pet or last[1]
                    if (named := pet_names(line)):
                        pets.update({n.lower(): n for n in named})
                        pet = named[0]
                else:
                    who, opens = who or last[1], True
                    if who == last[1] and (found := _HE_OPENS.search(line)):  # shown with who it is: "He's home now" is "Anselm's home now"
                        line = (who if who[:1].isupper() else "Your " + who) + line[found.end():]
                        if (found := _HE_OPENS.search(told)):
                            told = (who if who[:1].isupper() else "Their " + who) + told[found.end():]
            names = pet_names(line) if _PET.search(line) else []
            if names:
                pets.update({n.lower(): n for n in names})
            if (_PET.search(line) or pet) and kind not in ("goal", "like", "dislike"):
                whose = (names or [pet or "pet"])[0]
                last = ("pet", whose, f.at)
                if not (on and not _GONE.search(line)):
                    add("pet", line, whose, f, told=told)
                    continue
                if names and (what := re.search(r"\byour\s+((?:[\w-]+\s+){0,2}?(?:" + _PETS + r"))\b", m.straight(line), _I)):
                    add("pet", f"{names[0]} is your {what.group(1)}.", names[0], f)  # "My dog Rufus is at the vet tomorrow": both
                add("plan", line, whose, f, on, told)
                continue
            if who and not opens and kind == "" and of_you and _YOU_OPEN.search(line):  # "You play five a side with your cousin Ravi": yours
                kind = "work" if _WORKS.search(line) else "home" if _LIVES.search(line) else "about" if _HABIT.search(line) else ""
            if who and opens and kind in ("like", "dislike", "goal", ""):
                kind = "person"  # "Your mum loves gardening": hers
            if kind == "" and (on or (_SOON.search(line) and _AHEAD.search(line))) and not _GONE.search(line):
                kind = "plan"
            elif kind == "person" and (on or _SOON.search(line)) and _AHEAD.search(line) and not _GONE.search(line):
                kind = "plan"
            elif kind == "" and who and not _MOOD.search(line):
                kind = "person"
            elif kind == "" and of_you and _WORKS.search(line):
                kind = "work"
            elif kind == "" and of_you and _LIVES.search(line):
                kind = "home"
            elif kind == "" and of_you and (_HABIT.search(line) or _EVERY.search(line)):
                kind = "about"
            if who:
                last = ("person", who, f.at)
                if who.lower() not in who_is and (role := _role_of(who, line)):
                    who_is.add(who.lower())
                    people.setdefault(who.lower(), who)
                    add("person", f"{who} is your {role}.", who, f)
            if kind:
                add(kind, line, who, f, on, told)
    return out


# ------------------------------------------------------------------------------------------------ "What do you know about me?"
_END = r"(?:\s+(?:then|again|so\s+far|now|these\s+days|really|already|amika|actually|exactly|most|the\s+most|best|by\s+now))*\W*$"
_ALL_OF_ME = _R(r"\b(?:what|everything|all|anything|tell\s+me|how\s+much|how\s+well)\b[^.?!]{0,30}\b(?:know|remember|learn(?:ed|t)?|got|noticed)\s+(?:(?:so\s+far\s+)?(?:about|on)\s+)?me\b(?!\s+\w+ing\b)"
                r"|\bwhat\s+(?:have|did)\s+(?:you|u)\s+(?:learn(?:ed|t)?|pick(?:ed)?\s+up)\s+about\s+me\b|\btell\s+me\s+(?:about\s+(?:me|myself)|who\s+i\s+am)\b|\bdescribe\s+me\b|\bwho\s+am\s+i" + _END, _I)
_ONE_OF_ME = tuple((_R(p, _I), kinds) for p, kinds in (
    (r"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:do(?:n'?t|\s+not)|am\s+i\s+not|can'?t)\s+(?:i\s+)?(?:like|love|enjoy|into|stand|bear)" + _END
     + r"|\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?do\s+i\s+(?:hate|dislike|not\s+like|not\s+stand)" + _END + r"|\bmy\s+dislikes\b", ("dislike",)),
    (r"\bwhat\s+(?:(?:sort|kind)s?\s+of\s+(?:things?|stuff)\s+)?(?:else\s+)?(?:do\s+i\s+(?:like|love|enjoy)|am\s+i\s+(?:into|keen\s+on|fond\s+of))(?:\s+(?:doing|to\s+do))?" + _END
     + r"|\bmy\s+(?:likes|hobbies|interests|favou?rite\s+things)\b", ("like", "about")),
    (r"\bwho(?:'?s|\s+is)\s+(?:in\s+my\s+(?:life|family)|important\s+to\s+me)|\bwho\s+(?:do\s+i\s+(?:know|have)|are\s+(?:my\s+(?:people|friends|family)|the\s+people\s+in\s+my\s+life))|\b(?:people|everyone)\s+in\s+my\s+life\b|\bwho\s+have\s+i\s+told\s+you\s+about\b", ("person", "pet")),
    (r"\bwhat\s+(?:are|were)\s+my\s+(?:goals|dreams|ambitions|resolutions)\b|\bwhat\s+(?:am\s+i\s+(?:working\s+(?:on|towards?)|learning|trying\s+to\s+(?:do|learn))|do\s+i\s+want\s+to\s+(?:do|learn|achieve))(?:\s+(?:in|with|this)\s+(?:life|my\s+life|year))?" + _END, ("goal",)),
))
_ASKS_ANOTHER = _R(r"\bdo\s+(?:they|people|others)\b|\bdoes\b", _I)
PROFILE_TOKENS = 260  # her notes' share of the prompt on this one question: what she knows is the answer
PLAN_DAYS = 45        # a plan with no day is not one to bring up after this long
FEW = 4
_GROUP = {"person": "Their people", "pet": "Their pets", "like": "What they like", "dislike": "What they don't like", "plan": "What is coming up",
          "goal": "What they want to do or learn", "work": "Their work", "home": "Where they live", "about": "About them"}
_ASKED_ORDER = ("about", "person", "pet", "work", "home", "like", "dislike", "goal", "plan")
TELL_ALL = ("They ask what you know about them. Tell them in your own words, warm and short, a sentence or two on each thing above. "
            "Say only what is above.")
TELL_FEW = ("They ask what you know about them, and this is all of it. Tell them that much, say you don't know much yet, and ask one "
            "thing you'd like to know. Guess nothing.")
TELL_NONE = ("They ask what you know about them ({what}), and they have not told you yet. Say so plainly, guess nothing, and ask them.")
_WHAT = {"like": "what they like", "dislike": "what they don't like", "person": "who is in their life", "goal": "what they want to do or learn", "": "anything"}


def asked_of_me(message: str) -> Optional[tuple[str, ...]]:
    """The kinds a question about themself asks for ("What do you know about me?": all of them; "What do I like?"), or
    None when it asks something else ("What do I like on my pizza?" has its own answer in her notes)."""
    s = m.straight(message)
    if _ASKS_ANOTHER.search(s):
        return None
    if _ALL_OF_ME.search(s):
        return KINDS
    return next((kinds for rx, kinds in _ONE_OF_ME if rx.search(s)), None)


def profile(known: Iterable[Known], kinds: tuple[str, ...], today: date, budget: int = PROFILE_TOKENS) -> tuple[list[str], str, list[str]]:
    """(her lines, one a kind; what she is told to do with them; the facts they came from) for a question about
    themself. The newest of each kind come first, one of each before a second of any, as far as the budget goes. A plan
    whose day has gone by is out."""
    old = (today - timedelta(days=PLAN_DAYS)).isoformat()
    groups: dict[str, list[Known]] = {k: [] for k in _ASKED_ORDER if k in kinds}
    for k in sorted(known, key=lambda k: (m._THEIR_LOVE.search(k.told) is None, -k.at)):  # their partner before the others
        if k.kind not in groups:
            continue
        if k.kind == "plan" and (k.event_on < today.isoformat() if k.event_on else date.fromtimestamp(k.at).isoformat() < old):
            continue
        groups[k.kind].append(k)
    picked: dict[str, list[Known]] = {k: [] for k in groups}
    used = 0
    for i in range(max((len(g) for g in groups.values()), default=0)):
        for kind, group in groups.items():
            if i < len(group):
                cost = m.tokens(group[i].told) + (4 if not picked[kind] else 0)
                if used + cost <= budget:
                    picked[kind].append(group[i])
                    used += cost
    lines = [f"{_GROUP[kind]}: {' '.join(k.told for k in found)}" for kind, found in picked.items() if found]
    count = sum(len(found) for found in picked.values())
    if not count:
        return [], TELL_NONE.format(what=_WHAT[kinds[0] if len(kinds) < len(KINDS) else ""]), []
    keys = list(dict.fromkeys(k.key for found in picked.values() for k in found))
    return lines, TELL_FEW if count < FEW else TELL_ALL, keys
