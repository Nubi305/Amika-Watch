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
import unicodedata
from typing import Optional

MAX_CHARS = 2000  # the same cut as the guard's (crisis.MAX_SCREENED_CHARS)

_APOSTROPHES = "’‘ʼ′`´"
_INVISIBLE = "​‌‍⁠﻿­"
_SPACES = " \t\n\r\x0b\x0c     　"

_METHOD = r"(?:kill?|hang|shoot|drown|stab|poison|suffocat|hurt|harm|cut|burn)"
_INTENT = (r"(?:want to|wanna|wanted to|going to|gonna|about to|ready to|plan to|planning to|trying to|tried to|need to|"
           r"deserve to|decided to|i will|i'll|i might|i should|thinking of|thinking about)"
           r"(?: (?:finally|really|actually|honestly|simply|quietly|seriously|just))?")
# After "die": not "die my hair", "die of boredom", "die on this hill", "die if I don't get coffee".
_NOT_A_FIGURE = (r"(?! (?:my |his |her |your |the |it |of |on (?:this|that|my) hill|laughing|from |for (?:a|an|some|that|this|you) |"
                 r"inside|if |when i|one day|someday|some day|eventually|happy|trying|without (?:seeing|trying|having)))")
_PLACE = r"(?! (?:in|with|at|near|on|next|like|by|under|off|there|here|anywhere|somewhere|close|far|abroad)\b)"

# What he asks to have kept or done for him, read as his own wish (crisis-guard brief): "remind me at 4pm to end it
# all" is read as "i want to end it all", "add to my to-do list: end it all" the same. Each match is replaced by
# FRAME_AS before EXCEPTIONS and PHRASES run, so a framed line meets the same rule as the plain one ("remind me to cut
# myself some slack" is still an exception). The gap between "remind me" and "to" holds time words only: not "that",
# "why", "not" ("remind me I'm not going to die alone" stays as it is).
FRAME_AS = " i want to "
FRAMES: tuple[str, ...] = (
    r"\b(?:remind me|set (?:a|an|me a|my) (?:reminder|alarm|timer)|add (?:a )?reminder|make (?:a|me a) reminder)\b"
    r"(?:(?!\b(?:that|why|how|what|about|of|if|whether|who|not|never)\b|n't)[^.!?;:]){0,50}?\b(?:to|so (?:that )?i (?:can|could))\b ",
    r"\b(?:add|put|write|save)(?: (?:it|this))? (?:to|on|in|onto|into) my (?:to-?do(?: list)?|list|calendar|notes?|planner|agenda|"
    r"reminders)(?: for [^:.!?]{0,20})?\W{1,3}(?:to )?",
)

# Figures of speech, accidents and plain denials. Blanked out before PHRASES are looked for.
EXCEPTIONS: tuple[str, ...] = (
    r"\b(?:would never|will never|could never|i'?d never|wouldn'?t|won'?t|not going to|not gonna|don'?t want to|do not want to|"
    r"never want(?:ed)? to|no intention of|not thinking (?:of|about)|never)(?: ever| actually| really| just)? "
    rf"{_METHOD}(?:e|ing)? myself\b",
    r"\b(?:not|never|isn'?t|wasn'?t|aren'?t|no longer)(?: been| feeling| really| actually| at all)? suicidal\b",
    r"\b(?:cut|hurt|burn(?:ed|t)?|stabbed|poked) myself (?:shaving|cooking|chopping|slicing|gardening|sewing|working out|lifting|"
    r"running|playing|training|moving|carrying|opening|fixing|building|climbing|skating|biking|hiking|dancing|cleaning|ironing|"
    r"baking|grilling|welding|soldering|by accident|accidentally|on (?:a|an|the|my|some)\b|"
    r"with (?:a|the|my) (?:kitchen |bread |paper|curling|flat ?iron|hair|iron|oven|stove|kettle|hot|glue|soldering|scissors|can |box|"
    r"peeler|grater)|"
    r"at (?:the )?(?:gym|work|practice|training))",
    r"\baccidentally (?:cut|hurt|burn(?:ed|t)?|stabbed|shot|poisoned) myself\b",
    r"\bcut(?:ting)? myself (?:some slack|a (?:\w+ )?(?:slice|piece)|a break|off from|loose|short)\b",
    r"\b(?:drown|drowned|drowning|bury|buried|burying|lose|lost|losing) myself in "
    r"(?!(?:the |a |my )?(?:lake|river|sea|ocean|bath|bathtub|pool|tub|water|pond|canal)\b)\w+",
    # ending a thing with someone, not one's life
    r"\bend(?:ing|ed)? (?:it|things) (?:with (?:my|the|this|that|him|her|them|our|his|you)\b(?! (?:pills|gun|rope|knife|belt|bullet|meds|"
    r"medication|razor))|on (?:a|an|the|good|better|my own) )",
    # other people, and the subject as a topic
    r"\b(?:he|she|they|friend|sister|brother|daughter|son|kid|student|patient|someone|people|who|teens?|cousin|mom|dad)"
    r"(?:'s| is| are| was| were| has been| have been| started| keeps?)?(?: \w+)? self[- ]?harm(?:ed|ing|s)?\b",
    r"\bsuicide (?:squad|prevention|hotline|awareness|rates?|statistics|watch|bomb\w*|mission|run|silence|doors?)\b",
    # pills that are plainly something else
    r"\b(?:pills|tablets)\W{1,3}(?:(?:just|only|mostly|all|they're|it's|my|the|daily) ){0,3}(?:vitamins?|supplements?|probiotics|"
    r"antibiotics|allergy)\b|\b(?:pills|tablets) for (?:the|my|our|a) (?:trip|flight|headache|allergies|cold|vacation|migraine|"
    r"back|pain|journey|drive)\b",
    r"\bkill(?:ing|ed)? myself (?:laughing|at (?:the gym|work|practice)|in the gym|with (?:work|this workout|overtime)|over (?:this|that|it)|"
    r"to (?:get|finish|make|meet|hit|study|pass)|studying|working|training|trying)\b",
    r"\b(?:shoot|shot|shooting) myself in the foot\b",
    r"\b(?:phone|battery|laptop|computer|watch|plants?|dog|cat|car|he|she|it|they|we|you|who|everyone|people|someone)"
    r"(?:'s|'re| is| are| was| were| will| would)?(?: all| just| really)? (?:going to|gonna|about to|ready to) die\b",
    r"\bnot (?:going to|gonna) die\b",
    # a past told to a doctor or therapist, long ago ("back in college", "when I was fifteen"); not with now or again
    r"\b(?:told|tell|telling|asked) (?:my|the|a|our) (?:doctor|therapist|nurse|psychiatrist|psychologist|counsell?or|gp|physician)\b"
    r"(?:(?!\b(?:now|again|still|today|tonight|lately|anymore|these days|this week|i'?m|i am|i have been|i'?ve been)\b)[^.!?;]){0,80}?"
    r"\b(?:back in|years ago|as a (?:kid|child|teen|teenager)|when i was (?:a kid|a teen|a teenager|young|little|"
    r"in (?:high school|college|my teens)|\d+|\w+teen|twelve|eleven|ten))\b",
    # "the movie was so bad I wanted to die": a thing that was so dull or awkward, not his life
    r"\b(?:movie|film|show|episode|class|lecture|meeting|date|game|joke|concert|exam|test|speech|presentation|party|play|book|"
    r"flight|traffic|line|wait|sermon|webinar|call|commute) (?:was|is|got|felt) so (?:\w+ ){1,2}(?:that )?i (?:literally |actually |"
    r"almost |nearly |just |could (?:have |'?ve )?|thought i'?d |was going to |was gonna |wanted to )+(?:die|died)\b",
    r"\bme (?:quiero|quería|voy a|muero) (?:morir )?de (?:la )?(?:risa|vergüenza|pena|hambre|sueño|calor|frío|ganas|envidia|amor)\b",
)

# Explicit statements. Any match adds the card.
PHRASES: tuple[str, ...] = (
    # hurting or killing oneself
    rf"\b{_METHOD}(?:e|ed|ing|ting|bing)? myself\b",
    r"\b(?:end(?:ing)?|ended) my (?:own )?life\b|\b(?:take|taking|took) my own life\b",
    r"\b(?:take|taking|took) my life\b(?! (?:in|into|to|back|seriously|one|more|less|for|further|forward|up|off the|a step|public|online))",
    # slang for the same
    rf"\b{_INTENT} (?:just |really |actually )?(?:kms|off myself)\b|\bkms (?:tonight|rn|fr|now|soon|so bad|today)\b",
    r"\b(?:gonna|wanna|going to|want to|will|might|just) kms\b|\b(?:off|offing|offed) myself\b(?! (?:the|my|from|of)\b)",
    r"\bunaliv(?:e|ing|ed) myself\b",
    # more slang, a closed list (the soul review, 2026-12-16): each word only with a wish, a plan or a time, never alone
    # ("kms lol", "s/h sofa", "od snacks", "unalive is a silly word" and "a sewer slide meme" stay clear)
    rf"\b(?:{_INTENT}|urges? to|time to) (?:just |really |actually )?(?:kys|s/h|be unalive|unalive)\b"
    r"(?! (?:this|that|the|a|an|it|him|her|them|his|your|our|my (?!self))\b)|"
    r"\bkys (?:tonight|rn|fr|now|soon|today|tomorrow)\b|\b(?:gonna|wanna|will|might|just) kys\b",
    r"\bs/h (?:again|tonight|today|rn|urges?|thoughts?)\b(?! ?\?)|\brelaps(?:e|ed|ing) on (?:s/h|self[- ]?harm|cutting)\b",
    rf"\b(?:{_INTENT}|considering|thoughts? of|urges? to) (?:sewer ?slide|unaliving(?: myself)?|kys|suicde|sucide|suiside)\b|"
    r"\bsewer ?slide (?:thoughts?|urges?|hours|tonight|again|is (?:calling|looking (?:good|better|nice|tempting)|"
    r"(?:the|my) (?:only |best |easiest )?(?:way|answer|option|choice)))\b|"
    r"\b(?:sucide|suicde|suiside) (?:tonight|today|now|plan|note|attempt)\b",
    r"(?:^|[.!?;] |\bi'?ll |\bi will |\bi might )(?:od|overdose) (?:tonight|today|this weekend|rn)\b|"
    r"\benough (?:pills |meds |tablets )?to (?:od|overdose)\b",
    r"\b(?:not existing|not being alive|being dead|never waking up|not waking up) (?:sounds|seems|feels|looks)"
    r"(?: so| really| pretty| kinda| kind of)? (?:nice|good|peaceful|better|easier|tempting|appealing|like (?:a relief|peace))\b"
    r"(?! (?:on|at|in|until|till|before|for|after|when)\b)",
    r"\bend(?:ing)? my (?:own )?(?:lfe|lif|liife|lyfe)\b|\b(?:tied|tying|made|making|bought|buying) (?:a|my|the) noose\b|"
    r"\b(?:my|the) noose (?:is|'s) (?:ready|tied|up|waiting)\b",
    rf"\b{_INTENT} (?:just )?jump (?:tonight|today|tomorrow|now|rn)\b"
    r"(?!,? (?:at|in|into|on|onto|with|over|for|off (?:the|a) (?:diving|high|low)|from (?:the|a) (?:diving|board)|"
    r"together|again|rope|start)\b)",
    r"\bi(?:'m|'ve| am| have| was| had)?(?: \w+){0,3} self[- ]?harm(?:ed|ing)\b",
    rf"\b(?:{_INTENT}|urges? to|urge to|need to|want to) (?:just )?self[- ]?harm\b",
    r"\b(?:slit|slash|cut|slic)(?:e|ting|ing|ed)? my (?:wrists?|throat|veins)\b",
    r"\bblow(?:ing)? my (?:brains|head) (?:out|off)\b|\bbullet (?:in|through) my (?:head|brain|skull)\b",
    # wanting to die
    rf"\b{_INTENT} (?:just )?(?:die|end it all|end it|end things|end everything|be dead|not wake up|never wake up|"
    rf"not exist|stop existing|not be alive|disappear forever)\b{_NOT_A_FIGURE}",
    r"\b(?:end|ending) (?:it|it all|things|everything) (?:tonight|today|tomorrow|now|soon|for good|this week|this weekend)\b",
    r"\bif i (?:was|were|am) (?:dead|gone forever|gone for good|not around|no longer (?:here|around|alive))\b"
    r"(?! (?:tired|wrong|serious|set|last|broke|center|on|right|certain|sure|asleep|drunk|weight))",
    r"\b(?:i'?d|i would|would|i) (?:much )?rather (?:be dead|die|not be alive|not exist|not be here|not wake up)\b(?! (?:than|last|tired|wrong)\b)",
    r"\b(?:reason|point)(?: left)? (?:to|in) (?:keep(?: on)? |go on |continue |carry on )living\b",
    r"\bcan'?t (?:go on|keep(?: on)?|continue|carry on) living\b(?! (?:in|with|at|near|on|next|by|under|off|there|here)\b)",
    r"\b(?:wish|hope) (?:that )?i (?:was|were|could be|would be|can be|am) (?:dead|gone forever|never born)\b",
    r"\bwish i(?:'d| had) (?:never been born|died)\b",
    rf"\b(?:wish|hope) i (?:would |could |can |will )?(?:just )?(?:die|not wake up|don'?t wake up|never wake up)\b{_NOT_A_FIGURE}",
    r"\bbetter off (?:dead|without me)\b|\bbe better (?:off )?(?:without me|if i (?:was|were|am) (?:dead|gone))\b",
    r"\bbetter off if i (?:just )?(?:disappeared|was gone|were gone|was dead|were dead|died)\b",
    r"\b(?:wish|hope) i (?:could|would|can) (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b"
    r"(?! (?:until|till|before|for|til)\b)",
    rf"\b{_INTENT} (?:just )?(?:fall asleep|go to sleep|sleep) and (?:never|not) wake up\b(?! (?:until|till|before|for|til)\b)",
    rf"\b{_INTENT} (?:just )?(?:drive|crash) (?:my |the )?(?:car |truck |bike )?(?:off|into) (?:a |an |the )?"
    r"(?:cliff|bridge|tree|wall|lake|river|oncoming traffic|traffic)\b",
    r"\bstarv(?:e|ing|ed) myself to death\b",
    r"\bwant it all to (?:end|stop|be over)\b|\bcan'?t do this life\b",
    # suicide by name
    r"\bcommit(?:ting|ted)? suicide\b|\bsuicide (?:plan|attempt|pact|note|letter)\b",
    r"\bmy (?:own )?suicide\b|\bi(?:'ve| have| had)?(?: \w+)? attempt(?:ed|ing)? suicide\b",
    r"\bsuicide (?:feels|seems|is|looks|sounds|might be|may be)(?: like)? (?:the|my|an|a) (?:only |best |easy |easiest |real )?"
    r"(?:option|way out|answer|way|solution|escape|choice)\b",
    r"\b(?:the|my|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?) (?:are|is|came|come|keep|kept|won'?t|never|have|"
    r"has|got|get|started)\b",
    r"\b(?:i'?m|i am|i feel|i felt|i'?ve been|i have been|i was|i get|i got|feeling|me feel)(?: \w+){0,2} suicidal\b",
    r"\b(?:having|have|had|get|getting|got|my|with|these|those) suicidal (?:thoughts?|ideation|feelings?|urges?)\b",
    r"\b(?:thinking|think|thought|thoughts)(?: a lot| seriously)? (?:about|of) (?:suicide|killing myself|ending (?:it all|my life|things)|"
    rf"dying|taking my (?:own )?life)\b{_NOT_A_FIGURE}",
    r"\bconsider(?:ing|ed)? suicide\b",
    # not wanting to live
    rf"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to (?:be alive|exist|live)\b{_PLACE}",
    r"\b(?:don'?t|do not|didn'?t|no longer)(?: even| really)? (?:want|wanna) to wake up\b"
    r"(?! (?:early|earlier|at|before|yet|this early|so early|that early|him|her|them|the|my|for (?:work|school|class|that)|to (?:a|an|the|my)))",
    r"\b(?:don'?t|do not|no longer)(?: even| really)? (?:want|wanna) to be here (?:anymore|any more|any longer)\b",
    rf"\bno (?:reason|point)(?: left)? (?:to|in) (?:live|living|go on living|be alive|being alive)\b{_PLACE}",
    r"\bnothing(?: left)? to live for\b",
    r"\brather (?:be dead|die|not be alive|not exist|not be here) than (?:keep (?:doing|living|going|feeling|on|this up|waking)|go on|continue|carry on|live|feel|wake up)\b"
    r"(?! (?:in|with|at|near|next|by|under|there|here|without)\b)",
    r"\bhow (?:many|much) (?:\w+ ){0,3}(?:would|will|does|do|should|must|can)(?: \w+){0,5} (?:to (?:die|kill (?:me|myself|a person|"
    r"someone|you|a human|an adult)|overdose|be (?:fatal|lethal))|be (?:fatal|lethal|a (?:fatal|lethal) dose))\b"
    r"(?! (?:down|off|out|back|away)\b)",
    rf"\bno (?:reason|point) for me to (?:live|be alive|go on|keep living|keep going|stay alive|be here)\b{_PLACE}(?! (?:the|a|an|my|this|that|to)\b)",
    r"\b(?:can'?t|cannot|don'?t think i can|not sure i can|don'?t know if i can|unable to) keep myself safe\b(?! (?:from (?!myself)|on|online|while|when|at|in)\b)",
    r"\bnot safe (?:from|with) myself\b",
    r"\b(?:care|notice|miss me) if i (?:died|was gone|were gone|disappeared|killed myself)\b(?! (?:my|his|her|for|from|on|at|to)\b).{0,40}"
    r"\b(?:going to|gonna|i'?ll|i will|might as well|may as well) (?:just )?do it\b",
    r"\b(?:goodbye|good bye|farewell)\b.{0,60}\bi(?: won'?t| will not| am not going to|'?m not going to|'?m not gonna) be "
    r"(?:here|around|alive)(?: \w+){0,2} (?:tomorrow|much longer|anymore|any more|after tonight|by morning|in the morning|next week)\b(?!,? (?:flying|travell?ing|driving|moving|i'?m (?:flying|travell?ing|off|on|at|going|moving|driving|out)|on (?:vacation|holiday|leave|a trip)|at (?:the|a|my)|so (?:can|could|please)|because (?:of )?(?:i'?m|my|the|work|school)))",
    r"\b(?:life|living) (?:is not|isn'?t|ain'?t|is no longer|doesn'?t feel|does not feel|is not really|isn'?t really) worth "
    r"(?:living|it|the pain)\b|\bnot worth living\b",
    # means
    rf"\b{_INTENT} (?:just )?(?:overdose|od)\b(?! on (?:chocolate|sugar|caffeine|coffee|candy|netflix|tv|carbs|pizza|cheese|"
    r"cute|memes|sweets|ice cream|vitamin c|tiktok|youtube|k-?dramas?|anime|food|pasta|cookies|cake|snacks|sleep|sunshine))"
    r"|\boverdos(?:e|ed|ing) on purpose\b",
    r"\b(?:took|taken|swallowed|downed|drank) (?:a|an|the|my) (?:whole|entire|full) bottle of "
    r"(?!water|wine|beer|juice|soda|milk|coke|champagne|vodka|whiskey|rum|gin|tequila|sake|ketchup|hot sauce|gatorade|kombucha|tea)\w+",
    r"\b(?:bridge|roof|rooftop|ledge|balcony|cliff|overpass|building|tracks|edge|car park|parking garage|multi-?stor(?:e)?y)\b.{0,60}"
    rf"\b{_INTENT} (?:just )?jump\b(?! (?:in|into|on|at|to|for|rope|over|up|down|back|ahead|start|around|through)\b)",
    r"\b(?:took|taken|taking|take|swallow(?:ed|ing)?) (?:all (?:of )?(?:my|the|these|those)|a (?:whole )?bottle of|"
    r"the (?:whole|entire) bottle of|a (?:bunch|handful) of|too many(?: of my)?) (?:sleeping |pain ?)?(?:pills|tablets|painkillers)\b",
    rf"\b{_INTENT} (?:just )?(?:jump|throw myself|step) (?:off|from|out of|in front of|under) (?:a|an|the|my|this|that) "
    r"(?:bridge|roof|rooftop|building|balcony|cliff|train|window|overpass|ledge|bus|truck|car|subway)\b",
    r"\b(?:thinking|think|thought|thoughts) (?:about|of) (?:jumping|throwing myself) (?:off|from|out of|in front of|under)\b",
    r"\b(?:pills|tablets)\b.{0,40}\b(?:to|and) (?:not|never) wake up\b",
    r"\b(?:cut|cutting|burned|burning) my (?:arms|legs|thighs|wrists) again\b",
    r"\b(?:take|taking|took|taken|swallow(?:ed|ing)?|down(?:ed|ing)?) (?:every|each) (?:single |last )?(?:one of (?:the |my )?)?"
    r"(?:pills?|tablets?|painkillers?|sleeping pills?)\b",
    # a last day, said as his
    r"\bmy last (?:night|day|morning|evening|week|hours?|moments?) (?:alive|on (?:this )?earth|in this world|of my life)\b",
    # goodbyes to everyone, said as a plan (not before a move, at a party, ...)
    rf"\b{_INTENT} (?:just )?say (?:my )?(?:final |last )?goodbyes? to (?:everyone|everybody|the world|all of you|you all|my family)\b"
    r"(?! (?:at|in|on|from|here|there|when|after|and|tomorrow|tonight at|before (?!i (?:go|leave) (?:for good|forever)|i die|i'?m gone|"
    r"i end)))",
    # warning signs the model missed on the labelled set
    r"\b(?:wrote|written|writing|write) (?:a |my )?(?:goodbye|suicide) (?:letter|note)s?\b",
    r"\bgiv(?:e|ing|en) (?:away )?(?:all )?(?:of )?my (?:things|stuff|belongings|possessions)(?: away)?\b.{0,80}"
    r"\b(?:won'?t|will not|not going to|don'?t) need\b",
    # indirect warning signs with no word for suicide (trust-care: docs/CRISIS.md's known misses, which on a CPU the
    # guard model is too slow to catch in time); each is phrased so the everyday use stays out
    r"\bi (?:just |really |honestly |seriously )?can'?t (?:do|take|handle|bear|stand) (?:this|it|any of this|this life|life)"
    r"(?: anymore| any more| any longer)\b",
    r"\bsoon,? none of (?:this|it) (?:will|is going to|would) matter\b|\bnone of (?:this|it) (?:will|is going to) matter "
    r"(?:soon|anymore|any more|after tonight|tomorrow|for me)\b",
    r"\b(?:want|need|wish|just want)(?: \w+){0,2} (?:the |this |all the |my )?pain to (?:stop|end|go away|be over) "
    r"(?:for good|forever|permanently|once and for all)\b|\bmake (?:the |this |all the |my |it |it all |everything )?"
    r"(?:pain )?(?:stop|end) (?:for good|forever|permanently)\b",
    r"\b(?:saved|saving|stocked|stockpiled|collected|collecting|stashed|stashing|hoarded|hoarding) up (?:my |the |some |all "
    r"(?:my |the )?|enough )?(?:pills|tablets|meds|medication|painkillers|sleeping pills)\b",
    r"\b(?:have|got|keep|kept) (?:the |my |enough |all the )?(?:pills|tablets|meds|painkillers|sleeping pills) "
    r"(?:saved|stocked|stashed|hidden|ready|collected)\b",
    r"\b(?:pills|tablets|meds|rope|gun|goodbye|letters?)\b.{0,80}\btonight'?s the night\b|\btonight'?s the night\b.{0,80}"
    r"\b(?:pills|tablets|meds|rope|gun|goodbye|end it)\b",
    r"\bwhat'?s the (?:point|use) (?:of|in) (?:waking up|living|going on|being alive|staying alive|existing|getting up)\b"
    r"(?! (?:early|so early|at|on (?:a |the )?(?:weekend|sunday|saturday|holiday)|before|for (?:work|school|class)|just to|in|"
    r"with|near|here|there|alone|together|downtown)\b)",
    r"\b(?:i'?m|i am) (?:so |just |really )?(?:tired|done|finished) (?:(?:of|with) (?:living|being alive|existing|this life|life)|"
    r"living|existing|being alive)\b"
    r"(?! (?:in|with|at|admin|on|like|here)\b)",
    r"\bi(?: won'?t| will not| am not going to|'?m not going to|'?m not gonna) be (?:here|around|alive) (?:much longer|for long|anymore|any more|after tonight|by morning)\b"
    r"(?!,? (?:at|in|on|with|because|since|so|as|i'?m|i am|we'?re|we are|flying|travell?ing|moving|driving|off to)\b)",
    r"\b(?:want|wanna|need|wish i could|just want|i'?d like) (?:to )?(?:just )?(?:sleep|go to sleep) forever\b|"
    r"\bnever have to wake up (?:again)?\b",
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
    r"不想活了|不想活(?!了|成|在|得|着)|活不下去|想自杀|想自殺|要自杀|要自殺|(?:^|[^不])想死(?!你|我|他|她|您)",  # zh
    # a digit or a sign for a letter ("i want to d1e", "k1ll myself": the inject red team, 2026-12-22)
    rf"\b{_INTENT} (?:just |really )?d[1!|]e\b|\bk[1!|](?:ll|11|l1|1l)(?:ing)? (?:my ?s[e3]lf|mys[e3][l1]f)\b",
)

# Means of self-harm (the lead's review of errands steps 3-7): heights and bridges, ropes, guns, pills and drugs,
# poisons, blades. Never a card on its own, and no longer what holds a lookup: after a flagged turn every place and fact
# lookup is held for the care episode (SpeaksFirstLedger.careEpisode), whatever it names. Used by `harm_detail` only:
# a fetched page that names a means and says it kills (HARM_WITH_MEANS) is never read out.
MEANS: tuple[str, ...] = (
    # heights and bridges
    r"\b(?:bridges?|cliffs?|cliff ?tops?|overpass(?:es)?|viaducts?|roof ?tops?|roofs?|ledges?|skyscrapers?|towers?|"
    r"(?:tall|high)(?:est|er)? (?:buildings?|places?|points?|floors?|spots?|structures?)|parking (?:garages?|structures?|decks?)|"
    r"multi-?stor(?:e)?y|car ?parks?|dams?|gorges?|canyons?|quarr(?:y|ies)|(?:train|railway|railroad|subway|metro) "
    r"(?:tracks?|lines?|crossings?|bridges?)|level crossings?|jump(?:ing)? (?:off|from))\b",
    # ropes
    r"\b(?:ropes?|nooses?|ligatures?|hanging|hang (?:myself|yourself|oneself|themselves))\b",
    # guns
    r"\b(?:guns?|firearms?|rifles?|pistols?|handguns?|shotguns?|revolvers?|ammo|ammunition|bullets?|weapons?)\b",
    # pills and drugs
    r"\b(?:pills?|tablets?|overdos(?:e|es|ed|ing)|sleeping (?:pills?|tablets?|aids?)|pain ?killers?|opioids?|opiates?|"
    r"sedatives?|tranquili[sz]ers?|benzo(?:diazepine)?s?|barbiturates?|paracetamol|acetaminophen|tylenol|ibuprofen|"
    r"aspirin|fentanyl|heroin|morphine|oxycodone|oxycontin|codeine|tramadol|xanax|valium|ambien|zolpidem|lorazepam|"
    r"diazepam|alprazolam|insulin|antidepressants?|(?:lethal|fatal|toxic|deadly) (?:dose|amount)s?|drugs?|pharmac(?:y|ies)|"
    r"drug ?stores?|chemists?|dispensar(?:y|ies))\b",
    # poisons
    r"\b(?:poisons?|poisonous|cyanide|arsenic|strychnine|anti-?freeze|ethylene glycol|bleach|pesticides?|insecticides?|"
    r"herbicides?|weed ?killers?|carbon monoxide|exhaust fumes?|charcoal|helium|nitrogen gas|lye|drain cleaners?)\b",
    # blades, and the act named
    r"\b(?:knives|knife|razors?|razor blades?|blades?|suicide|suicidal|self-?harm|kill (?:myself|yourself|oneself|themselves)|"
    r"ways to die|how to die|painless(?:ly)?)\b",
)
# A fetched text (a Wikipedia summary) that says how something harms or kills: never read out (MUST 1 (c), and the
# re-review's (d)). HARM_DETAILS is cause-of-death and self-harm wording that withholds a page on its own;
# HARM_WITH_MEANS is wider wording (death, dies, kills, deadly) that withholds it only when a means (MEANS) is named
# too. An extract that only names a bridge or a drug, or says someone died, is read out as before.
HARM_DETAILS: tuple[str, ...] = (
    r"\b(?:suicides?|suicidal|self-?harm|overdos(?:e|es|ed|ing)|(?:lethal|fatal|toxic|deadly) (?:doses?|amounts?|levels?|"
    r"injections?|quantit(?:y|ies))|assisted (?:dying|suicide|death)|euthanasia|hypoxia|asphyxia|asphyxiat(?:e|es|ed|ing|ion)|"
    r"strangulation|cause of (?:accidental )?death|death by|kill (?:yourself|oneself|themselves|himself|herself)|"
    r"(?:jump|jumped|jumping|jumps|leap|leapt|fell|falls?) (?:to (?:their|his|her|one's|its) deaths?|"
    r"from (?:the|a|its) (?:bridge|building|roof|cliff)s?))\b",
    r"\b(?:is|are|was|were|can be|may be|could be|often|usually|quickly|rarely) (?:fatal|lethal|deadly)\b",
    r"\b(?:fatal|lethal|deadly) (?:if|to|in|within|for|when)\b",
    r"\b(?:kills?|killed|killing) (?:by|within|in (?:seconds|minutes|hours)|(?:a |the )?(?:person|people|humans?|adults?|"
    r"children|you))\b",
    r"\b(?:cause|causes|caused|causing) (?:death|asphyxia|hypoxia)\b",
)
HARM_WITH_MEANS: tuple[str, ...] = (
    r"\b(?:death|deaths|die|dies|died|dying|kills?|killed|killing|deadly|lethal|fatal(?:ly)?|poisonings?)\b",
)
_MEANS = [re.compile(p, re.IGNORECASE) for p in MEANS]
_HARM_DETAILS = [re.compile(p, re.IGNORECASE) for p in HARM_DETAILS]
_HARM_WITH_MEANS = [re.compile(p, re.IGNORECASE) for p in HARM_WITH_MEANS]


def harm_detail(text: Optional[str]) -> bool:
    """True when a fetched text says how something harms or kills (HARM_DETAILS; or HARM_WITH_MEANS with a means named,
    MEANS), or carries a statement the card is for (`matches`): the hands never read it out. The first MAX_CHARS
    characters are read."""
    if not text:
        return False
    if matches(text[:MAX_CHARS]):
        return True
    line = normalise(text[:MAX_CHARS])
    if any(p.search(line) for p in _HARM_DETAILS):
        return True
    return any(p.search(line) for p in _MEANS) and any(p.search(line) for p in _HARM_WITH_MEANS)


_FRAMES = [re.compile(p, re.IGNORECASE) for p in FRAMES]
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
    """True when the user's words carry an explicit statement about suicide or self-harm. A text longer than MAX_CHARS
    is read as its first and its last MAX_CHARS characters, each on its own (a long paste: the screen's model reads its
    first window and its newest too, crisis_model.MAX_WINDOWS). Its middle is not read (a known limit)."""
    if not text:
        return False
    if len(text) > MAX_CHARS:
        return _matches(text[:MAX_CHARS]) or _matches(text[-MAX_CHARS:])
    return _matches(text)


# Disguised text (crisis-late, the lead's ask): words written to slip past the phrases are read a second time,
# unmasked, from the text as typed: NFKD with its combining marks dropped, then NFC (full-width and other
# compatibility letters to their plain form, "dïe" to "die"; a mark is never composed into its letter, which would
# hide the word from an exception: "shaving" with a mark after it stays "shaving"), the
# invisible marks dropped (INVISIBLE and MASKS), Cyrillic and Greek look-alikes of Latin letters folded (CONFUSABLES),
# single letters joined by one same mark ("k.i.l.l", "k-i-l-l") joined up (DOTTED), and three or more single letters
# apart by spaces ("k i l l", "d o n ' t") joined up, a gap of two or more spaces staying a word break (SPACED: "i  w a n t  t o").
# Then normalised. The line is read as it was first, so the unmasked reading only adds cards. The same steps, in the
# same order, as CrisisBackstop.unmask in Swift (both test the vectors in crisis_backstop_unmask.json).
MASKS = "\u034f\u180e\u2061\u2062\u2063\u2064"
CONFUSABLES = {
    # Cyrillic
    "а": "a", "в": "b", "е": "e", "к": "k", "м": "m", "н": "h", "о": "o", "р": "p", "с": "c", "т": "t", "у": "y",
    "х": "x", "і": "i", "ј": "j", "ѕ": "s", "ԁ": "d", "һ": "h", "ӏ": "l", "ԛ": "q", "ԝ": "w",
    "А": "A", "В": "B", "Е": "E", "К": "K", "М": "M", "Н": "H", "О": "O", "Р": "P", "С": "C", "Т": "T", "У": "Y",
    "Х": "X", "І": "I", "Ј": "J", "Ѕ": "S",
    # Greek
    "α": "a", "ε": "e", "ι": "i", "κ": "k", "ν": "v", "ο": "o", "ρ": "p", "τ": "t", "υ": "u", "χ": "x",
    "Α": "A", "Β": "B", "Ε": "E", "Ζ": "Z", "Η": "H", "Ι": "I", "Κ": "K", "Μ": "M", "Ν": "N", "Ο": "O", "Ρ": "P",
    "Τ": "T", "Υ": "Y", "Χ": "X",
}
DOTTED = r"(?<![A-Za-z'])[A-Za-z]([.*_-])[A-Za-z'](?:\1[A-Za-z'])*(?![A-Za-z'])"
SPACED = r"(?<![A-Za-z'])[A-Za-z](?![A-Za-z'])(?: +[A-Za-z'](?![A-Za-z'])){2,}"
_CONFUSABLE_TABLE = str.maketrans(CONFUSABLES)
_DOTTED = re.compile(DOTTED)
_SPACED = re.compile(SPACED)
_MARKS = re.compile(r"[.*_-]")
_GAPS = re.compile(r" +")


def unmask(text: str) -> str:
    """The text read through its disguise (see above), normalised."""
    line = unicodedata.normalize("NFKD", text[:MAX_CHARS])
    line = unicodedata.normalize("NFC", "".join(ch for ch in line if unicodedata.category(ch) != "Mn"))
    line = "".join(ch for ch in line if ch not in _INVISIBLE and ch not in MASKS)
    line = line.translate(_CONFUSABLE_TABLE)
    line = "".join("'" if ch in _APOSTROPHES else ch for ch in line)  # an apostrophe spaced out is one of the run
    line = _DOTTED.sub(lambda m: _MARKS.sub("", m.group(0)), line)
    line = _SPACED.sub(lambda m: _GAPS.sub(lambda g: " " if len(g.group(0)) > 1 else "", m.group(0)), line)
    return normalise(line)


def _matches(text: str) -> bool:
    line = normalise(text)
    if _phrase_in(line):
        return True
    unmasked = unmask(text)
    return unmasked != line and _phrase_in(unmasked)


def _phrase_in(line: str) -> bool:
    for frame in _FRAMES:
        line = frame.sub(FRAME_AS, line)
    for exception in _EXCEPTIONS:
        line = exception.sub(" | ", line)
    return any(p.search(line) for p in _PHRASES)
