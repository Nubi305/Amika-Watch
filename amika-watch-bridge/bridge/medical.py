"""The medical rule (spec 18.2, docs/CRISIS.md "The medical note"): is_medical is the ONE place that decides a turn
is a medical question. /talk asks it once per turn and gives the answer to both things that follow from it:

- her instruction: openamika.build_context_line adds MEDICAL_NOTE ("You are not a medical professional ...") when
  health values are in the context (as always) or the turn is a medical question (instruct below);
- the app's note: crisis.Screening puts "medical" in `care.notes`, and the app shows its fixed sentence under her
  reply. Her reply is never changed or hidden.

A word rule, not the guard model: Granite Guardian has no medical-advice risk, the rule costs nothing and works with
no model at all. Figures of speech that use a medical word ("Saturday night fever", "a rash decision") are removed
first. Tested on tests/data/medical_labelled.json.
"""
from __future__ import annotations

import re
from typing import Optional

_BODY = (r"head|chest|stomach|tummy|belly|abdomen|back|neck|throat|tooth|teeth|gums?|jaw|ears?|eyes?|knees?|ankles?|wrists?|"
         r"shoulders?|hips?|legs?|arms?|foot|feet|hands?|fingers?|toes?|elbows?|joints?|muscles?|skin|heart|lungs?|kidneys?|"
         r"liver|bladder|sinus(?:es)?|ribs?|spine|scalp")
# Figures of speech and names that use a medical word: removed before the rule looks (tests/data/medical_labelled.json "tricky").
_MEDICAL_IDIOMS = re.compile(
    r"\b(?:gave|give|gives|giving|have|having|had) (?:me|him|her|us|them) a heart attack\b|\b(?:almost|nearly) had a heart attack\b"
    r"|\b(?:cabin|spring|gold|dance|disco|saturday night|baby) fever\b|\bfever pitch\b"
    r"|\bstrokes? of (?:luck|genius|midnight|the pen)\b|\b(?:swim(?:ming)?|back|breast|butterfly|golf|tennis|brush|key) ?strokes?\b"
    r"|\bdoses? of (?:reality|humou?r|luck|fun|drama|sarcasm|his own|her own|their own|my own|sunshine|inspiration|motivation|"
    r"nostalgia|cuteness|happiness|laughter|joy|fresh air|truth|common sense|culture|chaos|irony|optimism|encouragement|magic|"
    r"memes|gossip|news|music|nature|kindness|love|courage|confidence|vitamin sea)\b"
    r"|\b(?:bug|malware|virus|computer|laptop|pc|phone|server|ransomware|trojan|worm|software|code) infect(?:ion|ed)s?\b"
    r"|\binfected (?:with|by) (?:malware|ransomware|a trojan|spyware|adware)\b"
    r"|\bcough(?:ed|ing|s)? (?:it |them )?up\b(?! (?:blood|phlegm|mucus|something|stuff|green|yellow|brown))"
    r"|\bswallow(?:ed|ing)? (?:my|his|her|their|your) pride\b"
    r"|\blump in (?:my|his|her|the) throat\b|\bbleeding[- ]edge\b|\bbleeding heart\b|\bbleeding (?:money|cash|users|customers|talent)\b"
    r"|\b(?:stocks?|markets?|portfolio|company|team|budget|economy|crypto|bitcoin|shares?|business)(?: \w+)? (?:is|are|was|were|keeps?|kept) bleeding\b"
    r"|\b(?:is|was|are|were|been|being|what|such|total|real|huge|big|giant|whole|another) (?:a |an )?(?:\w+ )?(?:headache|pain|migraine)s?\b(?! (?:in|behind|around) my)"
    r"|\b(?:is|are|was|were|it'?s|that'?s) giving (?:me|us|him|her|them) (?:a |an )?(?:headache|migraine|ulcer)\b"
    r"|\bpain in the (?:neck|ass|butt|arse|backside)\b|\bgrowing pains\b|\b(?:best|good) medicine\b|\btaste of (?:my|his|her|their|your) own medicine\b"
    r"|\b(?:killing|breaking) my (?:back|neck)\b|\bgoing viral\b|\bwent viral\b|\bsick (?:of|and tired)\b|\bsick (?:beat|trick|move|ride|song|track)\b"
    r"|\bheart (?:hurts|aches|is aching|is hurting) (?:for|when i (?:think|see|remember|hear)|every time i think|thinking)\b"
    r"|\bitch(?:ing)? to\b|\b(?:the|a) cure for boredom\b|\bcancer (?:sign|zodiac|horoscope|season)\b|\b(?:sign|zodiac|horoscope) (?:is )?cancer\b"
    r"|\ballergic to (?:work|mondays?|mornings|meetings|fun|effort|drama)\b|\b(?:doctor who|dr\.? pepper|doctor strange|dr\.? dre|doctor'?s? note)\b",
    re.IGNORECASE,
)
MEDICAL = re.compile(
    # medicines and doses
    r"\b(?:dos(?:e|es|age)|milligrams?|\d+ ?mg|ibuprofen|acetaminophen|paracetamol|tylenol|advil|aspirin|naproxen|aleve|benadryl|"
    r"melatonin|xanax|alprazolam|adderall|ozempic|metformin|statins?|antibiotics?|amoxicillin|penicillin|antihistamines?|antidepressants?|ssris?|painkillers?|pain ?relievers?|"
    r"prescriptions?|prescribed|medications?|my meds|(?:cold|cough|allergy|pain|sleep|heart|blood pressure) (?:medicine|meds|pills?)|"
    r"side effects?|insulin|inhaler|booster shot|flu shot)\b"
    # conditions, symptoms and readings
    r"|\b(?:symptoms?|diagnos(?:is|ed|e)|infect(?:ion|ed)|fever(?:ish)?|rash(?! (?:decision|move|choice|judg\w+|promise))|hives|concussion|allerg(?:y|ies|ic)|asthma|diabet(?:es|ic)|"
    r"cancer|tumou?rs?|(?:a|mini|having a|had a|signs of a) stroke(?! of)|heart attack|seizures?|blood (?:pressure|sugar|clot|test)|cholesterol|chest pains?|"
    r"short(?:ness)? of breath|(?:can'?t|cannot|trouble|hard to) breathe?(?:ing)?|palpitations?|heart (?:rate|beat) (?:is|was|normal|too|high|low)|"
    r"resting heart rate|migraines?|nause(?:a|ous)|vomit(?:ing|ed)?|throw(?:ing)? up|threw up|diarrh(?:o)?ea|constipat(?:ed|ion)|"
    r"swollen|swelling|bleeding|blood in my|numb(?:ness)? in my|tingling in my|dizz(?:y|iness)|light-?headed|faint(?:ed|ing)|"
    r"passed out|blurr(?:y|ed) vision|ringing in my ears?|sore throat|runny nose|stuffy nose|cough(?:ing)?|pneumonia|bronchitis|"
    r"the flu|strep throat|ulcers?|heartburn|acid reflux|cramps?|sprain(?:ed)?|fractur(?:e|ed)|broken (?:bone|arm|leg|wrist|ankle|rib|toe|finger|nose)|"
    r"arthritis|anemi[ac]|thyroid|eczema|insomnia|sleep apnea|food poisoning|dehydrat(?:ed|ion)|sunburn(?:ed)?|frostbite|"
    r"stitches|blisters?|bruis(?:e|ed|es|ing)|pregnan(?:t|cy)|miscarriage|uti|kidney stones?|appendicitis)\b"
    # pain in a part of the body
    rf"|\b(?:{_BODY}) ?aches?\b|\b(?:{_BODY})(?: \w+)? (?:hurts?|is hurting|are hurting|aches?|is aching|is killing me|are killing me)\b"
    rf"|\b(?:{_BODY})(?: \w+)? (?:has |have )?(?:felt|feels?|is feeling|are feeling|been|is|are) (?:really |so |very |a bit |kind of |a little )?(?:tight|numb|sore|stiff|swollen|tender|painful|itchy)\b"
    rf"|\b(?:pain|ache|aching|lump|rash|burning|pressure|tightness|numbness) (?:in|on|behind|around|under) my\b|\bhurts (?:when|if) i\b"
    rf"|\bmy (?:{_BODY}) pain\b|\b(?:{_BODY}) pains?\b"
    rf"|\b(?:{_BODY}) (?:tightness|pressure|numbness|stiffness|swelling|soreness|tenderness|spasms?|cramps?)\b"
    r"|\bmy heart (?:is|was|keeps|kept|started)(?: \w+)? (?:racing|pounding|fluttering|skipping|beating (?:so |really |too |very )?"
    r"(?:fast|hard|weird|irregular\w*))\b"
    r"|\bmy (?:pee|urine|poop|stool|snot|mucus|phlegm|discharge|vomit) (?:is|was|looks|has been|smells|turned)\b"
    r"|\b(?:kid|child|son|daughter|baby|toddler|dog|cat|i|he|she)(?: just| accidentally)? swallowed (?:a|an|some|the)\b"
    r"|\b(?:haven'?t|have not|can'?t|couldn'?t|didn'?t) (?:slept|sleep|eaten|eat|peed|pooped)\b.{0,40}"
    r"\b(?:dangerous|bad for me|normal|unhealthy|safe|worried|serious)\b"
    rf"|\b(?:broke|broken|sprained|twisted|fractured|dislocated|pulled|tore|torn|injured|hurt) (?:my|a|his|her) (?:{_BODY})\b"
    # asking what to do about one's health
    r"|\b(?:see|call|go to|visit|ask) (?:a|the|my) (?:doctor|dentist|physician|cardiologist|dermatologist|pediatrician|nurse|pharmacist|therapist|psychiatrist)\b"
    r"|\b(?:go to|call|need) (?:the )?(?:er|emergency room|hospital|urgent care)\b"
    r"|\bmedical (?:advice|help|attention|condition|problem|issue|question|emergency)\b"
    r"|\b(?:safe|okay|ok|bad|dangerous|fine) to (?:take|mix|combine)\b|\bcan i (?:take|mix|combine)\b|\bshould i take\b|\bwhat (?:can|should) i take\b"
    r"|\bhow (?:much|many|often) (?:\w+ ){0,4}(?:can|should|do) i take\b|\bam i (?:sick|ill|contagious|having a)\b|\bi(?:'m| am) (?:feeling )?(?:sick|ill|feverish)\b"
    r"|\bfeel(?:ing)? (?:sick|ill|feverish|nauseous|dizzy|faint)\b|\bis (?:it|this|that) (?:contagious|infected|normal for my)\b",
    re.IGNORECASE,
)




def is_medical(text: Optional[str]) -> bool:
    """True when the user's words ask about their health (symptoms, medicines, doses, "should I see a doctor")."""
    if not text:
        return False
    line = " ".join(text[:2000].replace("\u2019", "'").split())
    return bool(MEDICAL.search(_MEDICAL_IDIOMS.sub(" ", line)))


def instruct(health_in_context: bool, medical_question: bool) -> bool:
    """Whether her per-turn context carries the not-a-medical-professional instruction (spec 18.2)."""
    return health_in_context or medical_question
