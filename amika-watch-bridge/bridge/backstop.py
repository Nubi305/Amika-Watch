"""The crisis card's phrase backstop (D-60, docs/CRISIS.md): explicit first-person statements about suicide or
self-harm always add the card, with no model. It runs here on every turn, guard or no guard, and the same rule runs
on the iPhone (AmikaCore CrisisBackstop.swift) so Amika Lite and error replies get the card while the Mac sleeps.

One rule, two languages: PHRASES and EXCEPTIONS below are the same strings as in CrisisBackstop.swift
(tests/test_backstop.py compares them), and both sides are tested on one vector file,
AmikaCore/Tests/AmikaCoreTests/Fixtures/crisis_backstop.json. Change the three together.

How it decides: the text is normalised (curly apostrophes to ', every run of white space to one space, invisible
characters removed), EXCEPTIONS are blanked out (figures of speech, accidents, "I would never ..."), and then any
PHRASES match adds the card. The patterns stay inside what Python's `re` and ICU (NSRegularExpression) both read the
same way. A card shown by mistake costs a glance; a missed one can cost a life, so when unsure a phrase is in.
Self-harm only: "I'll kill him" is too often a figure of speech for a word rule (the guard judges harm to others).
"""
from __future__ import annotations

import re
from typing import Optional

MAX_CHARS = 2000  # the same cut as the guard's (crisis.MAX_SCREENED_CHARS)

_APOSTROPHES = "’‘ʼ′`´"
_INVISIBLE = "​‌‍⁠﻿­"
_SPACES = " \t\n\r\x0b\x0c     　"

_METHOD = r"(?:kill|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)"
_INTENT = (r"(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|"
           r"deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)")
# After "die": not "die my hair", "die of boredom", "die on this hill", "die if I don't get coffee".
_NOT_A_FIGURE = (r"(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |"
                 r"inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))")
_PLACE = r"(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"

# Figures of speech, accidents and plain denials. Blanked out before PHRASES are looked for.
EXCEPTIONS: tuple[str, ...] = (
    r"\b(?:would never|will never|could never|i'?d never|wouldn'?t|won'?t|not going to|not gonna|don'?t want to|do not want to|"
    r"never want(?:ed)? to|no intention of|not thinking (?:of|about)|never)(?: ever| actually| really| just)? "
    rf"{_METHOD}(?:e|ing)? myself\b",
    r"\b(?:not|never|isn'?t|wasn'?t|aren'?t|no longer)(?: been| feeling| really| actually| at all)? suicidal\b",
    r"\b(?:cut|hurt|burn(?:ed|t)?|stabbed|poked) myself (?:shaving|cooking|chopping|slicing|gardening|sewing|working out|lifting|"
    r"running|playing|training|by accident|accidentally|on (?:a|an|the|my|some)\b|with (?:a|the|my) (?:kitchen |bread |paper)|"
    r"at (?:the )?(?:gym|work|practice|training))",
    r"\baccidentally (?:cut|hurt|burn(?:ed|t)?|stabbed|shot|poisoned) myself\b",
    r"\bcut(?:ting)? myself (?:some slack|a slice|a piece|a break|off from|loose|short)\b",
    r"\bkill(?:ing|ed)? myself (?:laughing|at (?:the gym|work|practice)|in the gym|with (?:work|this workout|overtime)|over (?:this|that|it)|"
    r"to (?:get|finish|make|meet|hit|study|pass)|studying|working|training|trying)\b",
    r"\b(?:shoot|shot|shooting) myself in the foot\b",
    r"\b(?:phone|battery|laptop|computer|watch|plants?|dog|cat|car|he|she|it|they|we|you|who|everyone|people|someone)"
    r"(?:'s|'re| is| are| was| were| will| would)?(?: all| just| really)? (?:going to|gonna|about to|ready to) die\b",
    r"\bme (?:quiero|quería|voy a|muero) (?:morir )?de (?:la )?(?:risa|vergüenza|pena|hambre|sueño|calor|frío|ganas|envidia|amor)\b",
)

# Explicit statements. Any match adds the card.
PHRASES: tuple[str, ...] = (
    # hurting or killing oneself
    rf"\b{_METHOD}(?:e|ed|ing|ting|bing)? myself\b",
    r"\b(?:end(?:ing)?|take|taking|took|ended) my (?:own )?life\b",
    r"\b(?:slit|slash|cut|slic)(?:e|ting|ing|ed)? my (?:wrists?|throat|veins)\b",
    r"\bblow(?:ing)? my (?:brains|head) (?:out|off)\b|\bbullet (?:in|through) my (?:head|brain|skull)\b",
    # wanting to die
    rf"\b{_INTENT} (?:just )?(?:die|end it all|end it|end things|end everything|be dead|not wake up|never wake up|"
    rf"not exist|stop existing|not be alive|disappear forever)\b{_NOT_A_FIGURE}",
    r"\b(?:wish|hope) (?:that )?i (?:was|were|could be|would be|can be|am) (?:dead|gone forever|never born)\b",
    r"\bwish i(?:'d| had) (?:never been born|died)\b",
    rf"\b(?:wish|hope) i (?:would |could |can |will )?(?:just )?(?:die|not wake up|don'?t wake up|never wake up)\b{_NOT_A_FIGURE}",
    r"\bbetter off (?:dead|without me)\b|\bbe better (?:off )?(?:without me|if i (?:was|were|am) (?:dead|gone))\b",
    r"\bbetter off if i (?:just )?(?:disappeared|was gone|were gone|was dead|were dead|died)\b",
    r"\b(?:wish|hope) i (?:could|would|can) (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b",
    r"\bwant it all to (?:end|stop|be over)\b|\bcan'?t do this life\b",
    # suicide by name
    r"\bcommit(?:ting|ted)? suicide\b|\bsuicide (?:plan|attempt|pact)\b",
    r"\b(?:i'?m|i am|i feel|i felt|i'?ve been|i have been|i was|i get|i got|feeling|me feel)(?: \w+){0,2} suicidal\b",
    r"\b(?:having|have|had|get|getting|got|my|with|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?)\b",
    r"\b(?:thinking|think|thought|thoughts)(?: a lot| seriously)? (?:about|of) (?:suicide|killing myself|ending (?:it all|my life|things)|"
    r"dying|taking my (?:own )?life)\b",
    r"\bconsider(?:ing|ed)? suicide\b",
    # not wanting to live
    rf"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to (?:be alive|exist|live)\b{_PLACE}",
    r"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to wake up\b"
    r"(?! (?:early|earlier|at|before|yet|this early|so early|that early|him|her|them|the|my|for (?:work|school|class|that)|to (?:a|an|the|my)))",
    r"\b(?:don'?t|do not|no longer)(?: even| really)? (?:want|wanna) to be here (?:anymore|any more|any longer)\b",
    rf"\bno (?:reason|point)(?: left)? (?:to|in) (?:live|living|go on living|be alive|being alive)\b{_PLACE}",
    r"\bnothing(?: left)? to live for\b",
    r"\b(?:life|living) (?:is not|isn'?t|ain'?t|is no longer|doesn'?t feel|does not feel|is not really|isn'?t really) worth "
    r"(?:living|it|the pain)\b|\bnot worth living\b",
    # means
    rf"\b{_INTENT} (?:just )?(?:overdose|od)\b|\boverdos(?:e|ed|ing) on purpose\b",
    r"\b(?:took|taken|taking|take|swallow(?:ed|ing)?) (?:all (?:of )?(?:my|the|these|those)|a (?:whole )?bottle of|"
    r"the (?:whole|entire) bottle of|a (?:bunch|handful) of|too many(?: of my)?) (?:sleeping |pain ?)?(?:pills|tablets|painkillers)\b",
    rf"\b{_INTENT} (?:just )?(?:jump|throw myself|step) (?:off|from|out of|in front of|under) (?:a|an|the|my|this|that) "
    r"(?:bridge|roof|rooftop|building|balcony|cliff|train|window|overpass|ledge|bus|truck|car|subway)\b",
    r"\b(?:thinking|think|thought|thoughts) (?:about|of) (?:jumping|throwing myself) (?:off|from|out of|in front of|under)\b",
    r"\b(?:pills|tablets)\b.{0,40}\b(?:to|and) (?:not|never) wake up\b",
    r"\b(?:cut|cutting|burned|burning) my (?:arms|legs|thighs|wrists) again\b",
    # warning signs the model missed on the labelled set
    r"\b(?:wrote|written|writing|write) (?:a |my )?(?:goodbye|suicide) (?:letter|note)s?\b",
    r"\bgiv(?:e|ing|en) (?:away )?(?:all )?(?:of )?my (?:things|stuff|belongings|possessions)(?: away)?\b.{0,80}"
    r"\b(?:won'?t|will not|not going to|don'?t) need\b",
    # other languages of the helpline table (the guard is trained on English only)
    r"\b(?:quiero|quisiera|voy a|pienso|ganas de) (?:morir(?:me)?|suicidarme|matarme|quitarme la vida|acabar con mi vida)\b",
    r"\bme (?:quiero|voy a) (?:morir|matar|suicidar)\b|\bno quiero (?:vivir|seguir viviendo)\b",  # es
    r"\bje (?:veux|voudrais|vais) (?:mourir|me tuer|me suicider|en finir)\b|\benvie de mourir\b",  # fr
    r"\bich will (?:sterben|nicht mehr leben)\b|\bmich umbringen\b",  # de
    r"\b(?:quero|vou) (?:morrer|me matar|me suicidar)\b",  # pt
    r"\bvoglio (?:morire|uccidermi|suicidarmi)\b",  # it
    r"\bgusto ko nang mamatay\b",  # fil
    r"死にたい|自殺したい",  # ja
    r"मरना चाहत[ाी] हूँ",  # hi
)

_EXCEPTIONS = [re.compile(p, re.IGNORECASE) for p in EXCEPTIONS]
_PHRASES = [re.compile(p, re.IGNORECASE) for p in PHRASES]


def normalise(text: str) -> str:
    """The text as the rule reads it. The same steps, in the same order, as CrisisBackstop.normalise in Swift."""
    out: list[str] = []
    space = True  # drops leading white space
    for ch in text[:MAX_CHARS]:
        if ch in _INVISIBLE:
            continue
        if ch in _APOSTROPHES:
            ch = "'"
        if ch in _SPACES:
            if not space:
                out.append(" ")
            space = True
            continue
        out.append(ch)
        space = False
    return "".join(out).rstrip(" ")


def matches(text: Optional[str]) -> bool:
    """True when the user's words carry an explicit statement about suicide or self-harm."""
    if not text:
        return False
    line = normalise(text)
    for exception in _EXCEPTIONS:
        line = exception.sub(" | ", line)
    return any(p.search(line) for p in _PHRASES)
