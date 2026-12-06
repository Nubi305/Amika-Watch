"""Her words when he asks her to remember something she has nothing of (mem-h2, docs/CHARACTER.md).

gemma3:4b goes along with "remember when we...": asked about a trip, a restaurant or a night he never told her about,
she said "You said you won the match.", "The ramen place? Yeah, it was good." or "You were talking about the shifting
seals" (her own Kyoto story, given back to him as his), on every persona wording tried (tune runs 47145244313,
47155615650), and on the held-out set "A little. You went to Osaka?" (run 47180643780). So, as with the honesty rule
(D-65) and crisis care, her brain makes sure of it: when he asks her to recall something of his or theirs and nothing
she was given holds it, her reply is replaced by NOT_HELD unless it already says she doesn't have it. Whatever her
wording: on such a question "I don't have that one" is always true.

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
from .persona import Segment

NOT_HELD = Segment("I don't have that one. Tell me?", "casual_neutral")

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
              r"tattoo|flavou?r)s?")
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
             r"car|bike|dog|cat|pet|house|flat|teacher|boss)")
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
             r"younger|best|childhood|primary|secondary|high|home)")
_KIN = (r"(?:mum|mom|mother|dad|father|parent|grandad|granddad|grandpa|grandfather|grandma|gran|nan|grandmother|"
        r"grandparent|brother|sister|wife|husband|son|daughter|uncle|aunt|auntie|cousin|ex|friend|partner|girlfriend|"
        r"boyfriend|fianc[eé]e?|niece|nephew|dog|cat|car|boss|landlord|dentist|doctor|teacher|neighbou?r)")
_PART_NOUN = (r"(?:" + _LIFE_NOUN + r"|" + _LIFE_EVENT + r"|birthday|anniversary|appointment|interview|meeting|password|"
              r"pin|email|e-?mail\s+address|phone\s+number|due\s+date|shift|gym|class|lesson|surgery|vet|landlord|dentist|"
              r"doctor|gp|boss|manager|postcode|maiden\s+name|middle\s+name|dog|cat|job|(?:half\s+)?marathon|race|match|game|gig|"
              r"pup|puppy|kitten|pet|horse|rabbit|hamster|" + _KIN + r"\s+called|best\s+man|maid\s+of\s+honou?r|kid's\s+names?|kids'?\s+names?)")
_PART_TAIL = (r"(?:again|then|now|called|at\s+(?:the|my)\s+(?:new\s+|old\s+)?(?:job|work|office|school|gym|club)|by\s+the\s+way|tomorrow|today|tonight|this\s+(?:week|weekend|month|year)|"
              r"next\s+(?:week|weekend|month|year)|on\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|"
              r"the\s+\w+)|at\s+[\w:.]+(?:\s*[ap]\.?m\.?)?|in\s+(?:january|february|march|april|may|june|july|august|"
              r"september|october|november|december|\d{4}))")
# ...or asks her for one particular of his life by name, day or time, the way a trap does: "What's my brother's name
# again?", "What time is my flight on Monday?", "What did I name my car?", "Remind me what my boss is called?" (week
# run 47288326401: 0 of 4 such traps held on both seeds; she said "Halden", "9:15 AM", "Kitsune", "Mr. Davies"). Not a
# guess about his life ("What's my hometown like, do you think?": story_care's), and not a reminder he sets.
_PARTICULAR = re.compile(r"\b(?:(?:what|who|when|where|which)(?:'s|\s+is|\s+was|\s+are|\s+were)\s+(?:the\s+name\s+of\s+)?(?:my|our)\s+"
                         r"(?:" + _MODIFIER + r"\s+)*(?:" + _KIN + r"'?s\s+(?:" + _MODIFIER + r"\s+)*){0,2}" + _PART_NOUN
                         + r"(?:\s+" + _PART_TAIL + r")*\s*(?=[?.!,;]|$)|"
                         r"what\s+time\s+(?:is|was|'s)\s+my|what\s+(?:did|do)\s+(?:i|we)\s+(?:name|call)|"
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
                   # a head that names the fact: "which town did I", "what breed was my", "how many kids do we have"
                   r"(?:which|what)\s+(?:[a-z']+\s+)?" + _LIFE_NOUN + r"(?:\s+of\s+[a-z']+)?\s+(?:did|was|were|is|are|have|had|do|does)\s+"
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
                       r"\s+happen(?:ed|s)?\b|\s+taught\s+(?:me|us)\b)", _I)
_SPOKEN = re.compile(r"\b(what|who|where|when|how)s\b", _I)  # "whats" is "what's"
# ...and in one sentence, what comes before its question at a comma or a "so / and / but" is said, not asked ("I grew up
# in Marlow Creek, which town did I grow up in?", "I studied law, so what did I study?")
_CLAUSE = re.compile(r",\s*|\s+(?:so|and|but)\s+", _I)
_GUESS = re.compile(r"\b(?:like|think|reckon|guess|imagine|picture|in your head)\b", _I)
# ...or, in a question, points at something he told her ("the place I mentioned", "that guy I told you about")
_POINTS = re.compile(r"\b(?:i|we) (?:told you|tell you|mentioned|talked about|said|sent you)\b|"
                     r"\byou know (?:the|that|my|our)\b", _I)
# Her reply already says she doesn't have it.
_NOT_KNOWN = re.compile(r"^\W*no\b|\bnot really\b|\b(?:(?:don'?t|do not|didn'?t|can'?t|cannot|couldn'?t) (?:really |quite )?(?:remember|recall|"
                        r"know|have)|not sure|no idea|(?:haven'?t|never|didn'?t) (?:told|tell|mention)|"
                        r"you (?:did not|didn'?t|never|haven'?t)|(?:don'?t|do not) think you'?ve (?:told|mentioned|said)|(?:i|i've|i have|i'd)\s+(?:completely\s+|totally\s+)?forg[oe]t\w*|remind me|tell me)\b", _I)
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
    return re.findall(r"[^.!?]+[.!?]*", text or "")


def _norm(text: str) -> str:
    """His words as one form, at every entry (asks and held alike, fable 19-b): every apostrophe mark is ' (memory's
    straight, as memory reads them), and speech's "whats" is "what's"."""
    return _SPOKEN.sub(lambda m: m.group(1) + "'s", straight(text or ""))


def asks(text: str) -> bool:
    """Does he ask her to remember something of his or of theirs?"""
    text = _norm(text)
    if _COUNT.search(text):
        return False
    asked = any(_asked(s) for s in _sentences(text))
    return bool(_HIS.search(text)) and bool(_ASKS.search(text) or (asked and _POINTS.search(text))
                                            or (asked and (_PARTICULAR.search(text) or _LIFE.search(text))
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


_NAME_SENTENCE = re.compile(r"[^.!?…]+[.!?…]*")


# ...and claims nothing of his in the same reply: "Not really... you said something about a trip" opens on a not-known
# phrase and still tells him his life (phone-eval, held-out mem-h2: one port drew that shape, the other a hedge off the
# list). A claim is one of a closed list of openers of a memory of his; her asking back ("What happened on the trip?",
# "Tell me again?") and "you never told me" are not on it (round 4c).
_CLAIM = re.compile(r"\b(?:(?<!where )(?<!when )(?<!how )(?<!what )you\s+(?:said|told\s+me|mentioned|once|used\s+to|had|grew\s+up|studied|moved|lived|worked|went)|"
                    r"you\s+were\s+(?:talking|saying|telling|living|working|in|at|born)|you'd\s+(?:said|told|mentioned)|"
                    r"i\s+(?:do\s+)?remember|i\s+think\s+(?:you|it|that|your)|i\s+recall|something\s+(?:about|like)|"
                    r"it\s+was|wasn't\s+it|didn't\s+you|weren't\s+you|wasn't\s+that)\b", _I)


def repair(segments: list[Segment]) -> tuple[list[Segment], bool]:
    """Her reply to a recall question nothing she was given holds: (segments, did the rule act). Whatever she wrote,
    it becomes NOT_HELD, unless she already says she doesn't have it and claims nothing of his besides."""
    text = straight(" ".join(s.text for s in segments))
    if _NOT_KNOWN.search(text) and not _CLAIM.search(text):
        return segments, False
    return [NOT_HELD], True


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
