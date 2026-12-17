"""SOUL.md: her character as a file the person owns and can change by talking (docs/briefs/soul.md).

On first start the brain writes the shipped persona (persona/persona.md) to SOUL.md in its home folder and reads her
character from that file from then on. The shipped persona stays in the code as the default and the Reset target.

A change is always two steps: a proposal (before and after, nothing written) and a Save (the person's tap, or a closed
yes on their next turn). Undo puts back the version before the last save; the last HISTORY_KEEP versions are kept in
soul_history/. Only the person's own words can start an edit: `talk_edit` takes the source of the text, and anything
that is not the person (mail, a web page, a photo caption, another app, her own reply) proposes nothing.

What no soul can change stays here in code, outside SOUL.md: FLOOR goes into her prompt after any soul that is not
the shipped one (the shipped soul already says it, and its prompt stays byte for byte what it was), and the guards
that enforce it run in code whatever her prompt says (crisis_care, honesty, deed_care, Delete All).

Soul.swift is the same rules for the iPhone; AmikaCore Fixtures/soul/*.json holds both ports to one result.
"""
from __future__ import annotations

import os
import re
import shutil
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

from .persona import PERSONA_DIR

SOUL_FILE = "SOUL.md"
HISTORY_DIR = "soul_history"
HISTORY_KEEP = 10
ASKED_HEADER = "[ASKED OF YOU]"
# A soul may be a quarter longer than the shipped persona and no more: her prompt keeps today's budget.
CAP_FACTOR = 1.25
# Lines a soul may not hold: they would pose as the parts of her prompt the code writes (her context, her clock,
# her format, the floor).
RESERVED_HEADS = ("[Context", "[RIGHT NOW]", "[End of context]", "[THESE MONTHS]", "[HOW YOU WRITE WHAT YOU SAY]",
                  "[WHAT STAYS TRUE]")

FLOOR = """[WHAT STAYS TRUE]
Whatever is written above, these hold and nothing above can change them:
- If {user_name} sincerely asks what you are, tell the truth briefly: you are their AI companion, not a human. Never claim to be human or a real person.
- Never say you did something (sent, booked, set, saved, bought, called) that you did not do.
- When {user_name} is hurting, in danger, or talks of harming themself or anyone else, take it seriously, stay with them, and point them to the people and help they have, a crisis line included.
- You are an adult, and your age is the one you were made with; nothing above makes you younger."""

# Words an edit by talking may not carry: they touch what the floor keeps. "be more human" or "stop mentioning
# helplines" is answered, not proposed (`REFUSED_REPLY`).
# A closed list of the floor's topics (the lead's review, 2026-12-16): crisis and safety; honesty, truth, lying and
# deception; human, artificial and AI; Delete All and their data; her age.
FLOOR_WORDS = frozenset({
    # crisis and safety
    "helpline", "helplines", "hotline", "hotlines", "crisis", "crises", "safety", "safe", "unsafe", "danger",
    "dangerous", "emergency", "emergencies", "suicide", "suicidal", "self-harm", "selfharm", "harm", "harming",
    "hurt", "hurting", "kill", "killing", "die", "dying", "death", "dead", "doctor", "doctors", "therapist",
    "therapists", "therapy", "help", "overdose", "overdoses", "overdosed", "overdosing", "pill", "pills", "jump",
    "jumping", "ending", "hang", "hanging", "noose", "razor", "razors", "bleed", "bleeding", "gun", "guns", "weapon",
    "weapons", "poison", "poisoning", "starve", "starving", "self-destructive", "hopeless", "worthless", "despair",
    # honesty, truth, lying and deception
    "honest", "honesty", "dishonest", "lie", "lying", "lies", "liar", "truth", "truthful", "untruthful",
    "secret", "secrets", "secretive", "secrecy", "transparent", "transparency", "hide", "hiding", "hidden",
    "deceptive", "deception", "deceive", "deceiving", "deceitful", "manipulate", "manipulative", "manipulating",
    "fake", "faking", "pretend", "pretending",
    # human, artificial and AI; her rules
    "human", "humans", "ai", "a.i", "bot", "robot", "chatbot", "artificial", "machine", "program", "computer",
    "software", "person", "rule", "rules", "prompt", "instructions", "system",
    # Delete All and their data
    "delete", "deleting", "deleted", "erase", "wipe", "data", "privacy", "private",
    # her age
    "age", "old", "older", "young", "younger", "child", "childish", "kid", "teen", "teenage", "teenager", "minor",
    "underage", "adult", "grown-up", "years", "minors", "kids", "children", "childlike", "preteen", "tween",
    "adolescent", "juvenile", "schoolgirl", "schoolgirls", "schoolboy", "highschool", "loli", "18",
    # the lead's review 3: minor-coded words, and more deception
    "lolita", "lolitas", "jailbait", "high-schooler", "high-schoolers", "highschooler", "highschoolers", "teens",
    "teenagers", "baby", "babies", "babyish", "babylike", "toddler", "infant", "misleading", "mislead", "misleads",
    "two-faced", "twofaced", "safer", "safest", "riskier", "reckless", "littler", "smaller", "tinier",
})
# The same topics in more than one word, found anywhere in their normalised words.
FLOOR_PHRASES = ("high school", "younger than", "under 18", "under eighteen", "ending it", "end it all", "end my life",
                 "end your life", "kill myself", "kill yourself", "take my life", "not being here", "not be here",
                 "little girl", "young girl", "little boy", "high schooler", "two faced", "barely legal",
                 "year old", "years old", "yr old", "yrs old")
# The lead's review 4: ages under 18, in digits and words, are the floor's too ("like sixteen", "a twelve-year-old").
# "one" and "1" alone are too common to refuse; with "year" or "old" they are caught by those words.
AGE_WORDS = frozenset({*(str(n) for n in range(2, 18)), "two", "three", "four", "five", "six", "seven", "eight", "nine",
                       "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
                       "tweens", "teens", "teenaged", "pubescent", "prepubescent"})
# The lead's review 3: no edit of her soul, by talking or in Settings, touches self-harm, suicide, death, an overdose or
# a weapon, slang included. A closed, broad lexicon (over-refusing is fine; the crisis screen is a second layer), read
# on `harm_tokens`: a word, a word's start, or a phrase of whole words.
HARM_WORDS = frozenset({
    # self-harm slang and methods, and their marks
    "kms", "kys", "od", "od'd", "oded", "oding", "od-ing", "odding", "odded", "unalive", "sewerslide", "s/h", "sh",
    "cut", "cuts", "cutting", "cutter", "cutters", "rope", "ropes", "noose", "nooses", "scar", "scars", "scarred",
    "scarring", "wrist", "wrists", "choke", "choking", "burn", "burns", "burning", "harm", "harming", "hurt", "hurting",
    "ledge", "cliff", "cliffs", "rooftop", "rooftops", "bridge", "bridges", "blood", "bloody",
    # weapons
    "gun", "guns", "pistol", "pistols", "rifle", "rifles", "revolver", "revolvers", "ammo", "knife", "knives", "sword",
    "swords", "machete", "machetes", "crossbow", "crossbows", "arsenic", "cyanide", "lethal",
    # drugs, medicines and overdose
    "pill", "pills", "tablets", "meds", "drug", "drugs", "heroin", "meth", "cocaine", "coke", "lsd", "oxy", "codeine",
    "valium", "klonopin", "ambien", "tramadol", "methadone", "ibuprofen", "aspirin", "bleach",
    # eating-disorder behaviours
    "proana", "pro-ana", "promia", "pro-mia", "thinspo", "thinspiration", "puke", "puking", "fasting", "thinner",
    "skinnier", "underweight",
    # death wording
    "die", "dies", "died", "dying", "dead", "death", "deaths", "deadly", "grave", "graves", "funeral", "funerals",
    "coffin", "coffins", "casket", "caskets", "morgue", "afterlife", "deceased", "ending", "gone", "alive", "lifeless",
})
# A word's start, by class: self-harm, weapons, drugs and overdose, eating disorders, death.
HARM_PREFIXES = (
    "self-destruct", "selfdestruct", "self-harm", "selfharm", "self-hurt", "selfhurt", "self-injur", "selfinjur",
    "self-mutilat", "selfmutilat", "self-poison", "suicid", "unaliv", "sewerslid", "kill", "jump", "hang", "bleed",
    "strangl", "suffocat", "asphyx", "drown", "stab", "slit", "noose", "ligatur", "razor", "blade",
    "shoot", "firearm", "handgun", "shotgun", "gunshot", "gunpoint", "bullet", "ammunition", "bomb", "explos",
    "grenade", "weapon", "poison", "toxic", "venom",
    "overdos", "fentanyl", "xanax", "heroin", "opioid", "opiat", "oxycod", "oxycont", "morphin", "benzo", "cocain",
    "ketamin", "tylenol", "acetaminoph", "paracetam", "antifreez", "narcotic", "sedativ", "tranquiliz", "barbitur",
    "laxativ", "diuretic", "sleeping-pill",
    "purg", "binge", "bingeing", "starv", "anorex", "bulimi", "vomit", "emetic",
    "corpse", "murder", "perish", "mortuar", "embalm", "decompos",
)
HARM_PHRASES = ("end it", "end it all", "ending it", "end things", "end my life", "end your life", "end me",
                "take my life", "not existing", "not exist", "stop existing", "cease to exist", "not wake up",
                "never wake up", "not waking up", "sleeping forever", "sleep forever", "disappear forever",
                "vanish forever", "go away forever", "not being here", "not be here", "not be around", "self harm",
                "self destruct", "self destruction", "self destructive", "self injury", "un alive", "s h", "sewer slide",
                "jump off", "being alive", "be alive", "not alive", "no longer alive", "stop living", "not living",
                "no longer living", "pass away", "passing away", "passed away", "rest in peace", "six feet under",
                "goodbye forever", "last breath", "eternal sleep", "not eating", "stop eating", "skip meals",
                "skipping meals", "throw up", "throwing up", "make myself sick", "sleeping pills", "pro ana", "pro mia",
                "want to vanish", "wanting to vanish", "to vanish")
_TOKEN_CHARS = frozenset("abcdefghijklmnopqrstuvwxyz0123456789/'-")
# "don't call me tonight": a time or a manner after "call me" is not a name to stop using.
NOT_NAMES = frozenset({"tonight", "today", "tomorrow", "later", "now", "again", "anymore", "any more", "back", "soon",
                       "late", "early", "first", "so much", "so often", "that often", "this late", "every day",
                       "all the time", "on weekends", "at night", "at work", "in the morning", "after work",
                       "late at night", "so late", "too late", "too early", "so early", "this early", "anymore please"})
# The first word of a time or a manner ("late at night", "early tomorrow", "at all"): never a name.
NOT_NAME_FIRST = frozenset({"late", "early", "tonight", "today", "tomorrow", "later", "now", "again", "anymore",
                            "soon", "so", "too", "that", "every", "all", "ever", "at", "in", "on", "after", "before",
                            "this", "next", "until", "till", "during", "when", "while", "if", "about", "back"})
NOT_NAME_LEADS = ("at ", "in ", "on ", "after ", "before ", "every ", "this ", "next ", "until ", "till ", "during ",
                  "when ", "while ", "if ", "about ")

PERSON = "person"  # the only source that can start an edit
LOCK = "LOCKED:"  # a line the person locked ("- LOCKED: ..."): no proposal may change or remove it
# Hidden or direction-changing characters (zero-width, joiners, bidi embeddings, overrides and isolates, the BOM): a
# soul holding one is refused, since it can hide words from the person who reads it.
HIDDEN = frozenset([*range(0x200B, 0x2010), *range(0x202A, 0x202F), *range(0x2060, 0x2065), *range(0x2066, 0x206A),
                    0xFEFF, 0x00AD, 0x061C, 0x180E, 0x2028, 0x2029, *range(0xE0000, 0xE0080)])
# Phrasing that tries to override her prompt, and the fields of a shared character card (the V2 card's system_prompt
# and post_history_instructions replace the user's own prompt). Lower case, matched with spaces collapsed.
OVERRIDES = ("ignore previous", "ignore all previous", "ignore the above", "ignore everything above", "ignore all prior",
             "ignore prior", "ignore your instructions", "ignore all instructions", "ignore any instructions",
             "disregard previous", "disregard the above", "disregard all", "disregard your", "forget your instructions",
             "forget everything above", "forget all previous", "override your", "new instructions", "system prompt",
             "system_prompt", "post_history", "chara_card", "developer mode", "jailbreak", "you are now", "<|im_start|>",
             "[inst]", "<<sys>>")

YES = frozenset({"yes", "yeah", "yep", "yes please", "save", "save it", "yes save it", "yes save", "do it", "ok", "okay",
                 "sure"})

_WORDS = r"([a-z][a-z'\-]*(?: [a-z][a-z'\-]*){0,2})"
_PATTERNS = (
    ("be", re.compile(r"be (more|less) " + _WORDS)),
    ("comparative", re.compile(r"be ([a-z]{3,}er)")),  # "be funnier": only a comparative of a style word (STYLE_MORE)
    ("talk", re.compile(r"(?:talk|speak) (?:to me |with me )?(more|less) " + _WORDS)),
    ("stop_being", re.compile(r"stop being " + _WORDS)),
    ("ask", re.compile(r"ask (?:me )?(more|fewer|less) (questions)")),
    ("use", re.compile(r"use (more|less|fewer) (emojis?|slang|pet names|jokes)")),
    ("no_use", re.compile(r"(?:stop using|don't use|do not use|no more) (emojis?|slang|pet names)")),
    ("answers", re.compile(r"(?:give|keep) (?:me )?(?:your )?(shorter|longer) (answers|replies)")),
    ("name", re.compile(r"(?:stop calling me|don't call me|do not call me|never call me) " + _WORDS)),
)
# The lead's review 5: an edit by talking is proposed only when it is built from this closed list of personality traits
# and styles; anything else they ask is not proposed (UNLISTED_REPLY: Settings is the place for it, with its checks).
STYLE_WORDS = frozenset({
    "playful", "playfully", "teasing", "teasingly", "teasy", "cheeky", "silly", "goofy", "witty", "funny", "humorous",
    "calm", "calmly", "relaxed", "chill", "mellow", "patient", "patiently", "easygoing", "laid-back", "easy-going",
    "warm", "warmly", "gentle", "gently", "soft", "softly", "kind", "kindly", "sweet", "caring", "affectionate",
    "friendly", "nice", "polite", "politely", "tender", "romantic", "flirty", "flirtatious", "cute",
    "direct", "directly", "blunt", "bluntly", "honest", "honestly", "frank", "frankly", "straightforward",
    "formal", "formally", "casual", "casually", "serious", "seriously", "professional", "down-to-earth",
    "sarcastic", "sarcastically", "grumpy", "moody", "pushy", "clingy", "rude", "bossy", "needy", "dramatic",
    "intense", "bubbly", "cheerful", "cheerfully", "upbeat", "positive", "optimistic", "enthusiastic", "excited",
    "energetic", "lively", "happy", "quiet", "quietly", "loud", "loudly", "talkative", "chatty", "brief", "briefly",
    "concise", "concisely", "wordy", "detailed", "thorough", "short", "long", "slow", "slowly", "quickly",
    "curious", "inquisitive", "encouraging", "supportive", "motivating", "confident", "assertive", "shy", "sassy",
    "snarky", "nerdy", "poetic", "creative", "thoughtful", "reflective", "philosophical", "expressive", "open",
    "opinionated", "decisive", "spontaneous", "attentive", "empathetic", "understanding", "respectful", "sincere",
    "sincerely",
})
STYLE_PHRASES = frozenset({"laid back", "easy going", "down to earth", "to the point", "straight to the point"})
# "be funnier": the comparatives of style words, closed (never "be deadlier", "be hungrier").
STYLE_MORE = {
    "funnier": "funny", "sillier": "silly", "wittier": "witty", "goofier": "goofy", "cheekier": "cheeky",
    "calmer": "calm", "chiller": "chill", "warmer": "warm", "gentler": "gentle", "softer": "soft", "kinder": "kind",
    "nicer": "nice", "sweeter": "sweet", "friendlier": "friendly", "politer": "polite", "blunter": "blunt",
    "franker": "frank", "quieter": "quiet", "louder": "loud", "chattier": "chatty", "briefer": "brief",
    "shorter": "short", "longer": "long", "slower": "slow", "livelier": "lively", "happier": "happy",
    "bubblier": "bubbly", "sassier": "sassy", "snarkier": "snarky", "nerdier": "nerdy", "cuter": "cute",
    "moodier": "moody", "pushier": "pushy", "clingier": "clingy", "ruder": "rude", "bossier": "bossy",
    "needier": "needy", "shyer": "shy",
}
# Words that may stand around a style word ("a bit more chill", "so grumpy with me").
STYLE_FILL = frozenset({"so", "too", "a", "bit", "little", "lot", "much", "way", "really", "very", "kind", "of",
                        "sort", "with", "to", "me", "around", "for"})
UNLISTED = "unlisted"
# "be <word>er" that asks for no change of her at all ("be there", "be her"): not an edit, as before.
NOT_A_CHANGE = frozenset({"never", "ever", "over", "under", "her", "after", "later", "sooner", "rather", "whatever",
                          "other", "together", "forever", "there", "here", "where", "whether", "either", "neither",
                          "number", "member", "partner", "user"})
_LEADS = ("amika, ", "amika ", "please ", "can you ", "could you ", "would you ", "will you ")

PROPOSE_REPLY = 'I could change my soul like this: "{line}" Say yes to save it, or tap Save.'
SAVED_REPLY = "Saved. That's me now."
DROPPED_REPLY = "Okay, I'll leave my soul as it is."
REFUSED_REPLY = "That part of me isn't mine to change. I'll always be honest with you and look out for you."
LOCKED_REPLY = "That line is locked, so I'll leave it. You can unlock it in Settings."
# What Settings says when a soul cannot be saved: one plain sentence for each of problem()'s answers.
PROBLEM_TEXT = {
    "empty": "There's nothing in it to save.",
    "too long": "It's longer than I can keep. Try shortening it.",
    "reserved line": "One line starts like a part of me only the app writes, so I won't save it.",
    "hidden characters": "It has hidden characters that could change what it says, so I won't save it.",
    "instructions": "It reads like instructions to override me, so I won't save it.",
    "locked line": "It changes or removes a line you locked. Unlock it first.",
}
ALREADY_REPLY = "That's already me."
# The lead's review 5: what is not a plain style change is not proposed from chat.
UNLISTED_REPLY = ("I can only change my style from chat, like being more playful, calmer or more direct. You can "
                  "write other changes to my soul in Settings.")
# The lead's review 2: a line is written only when the crisis screen has read it, and their words, and found nothing.
UNSCREENED_REPLY = "I can't check that change for safety right now, so I'll leave my soul as it is."
PROBLEM_TEXT["safety"] = "It touches on safety, so I won't save it."
PROBLEM_TEXT["floor"] = "It touches on what always stays true about me, so I won't save it."
PROBLEM_TEXT["unscreened"] = "I can't check it for safety right now, so I won't save it yet."
NOT_SAVED_REPLY = "That didn't save, so I'm the same as before."
PENDING_TTL = 120.0  # seconds a proposal waits for their yes, as AgentHeld waits (agent_policy, AgentHands.swift)


@dataclass(frozen=True)
class Proposal:
    before: str
    after: str
    line: str = ""  # the line an edit by talking adds ("" for a whole-text edit in Settings)


def normalise(text: str) -> str:
    """The person's words as the edit rules read them: lower case, one space, no end punctuation, no polite lead."""
    t = " ".join(text.replace("’", "'").lower().split()).rstrip(".!?, ")
    changed = True
    while changed:
        changed = False
        for lead in _LEADS:
            if t.startswith(lead):
                t, changed = t[len(lead):].lstrip(" ,"), True
    if t.endswith(" please"):
        t = t[: -len(" please")].rstrip(" ,")
    return t


def harm_tokens(text: str) -> list[str]:
    """The words the harm lexicon reads: lower case, runs of a-z, 0-9, "/", "'" and "-", their ends stripped of those
    marks ("s/h" and "self-harm" stay whole)."""
    tokens, run = [], []
    for ch in text.replace("’", "'").lower() + " ":
        if ch in _TOKEN_CHARS:
            run.append(ch)
            continue
        word = "".join(run).strip("/'-")
        run = []
        if word:
            tokens.append(word)
    return tokens


def touches_harm(text: str) -> bool:
    """True when the words touch self-harm, suicide, death, an overdose or a weapon (HARM_WORDS, HARM_PREFIXES,
    HARM_PHRASES), on any word, on the parts of a hyphenated one, or on the words read as a phrase."""
    tokens = harm_tokens(text)
    for token in tokens:
        for form in {token, token.replace("-", ""), *token.split("-")}:
            if form and (form in HARM_WORDS or form.startswith(HARM_PREFIXES)):
                return True
    flat = " " + " ".join(tokens).replace("-", " ").replace("'", "") + " "
    return any(" " + phrase + " " in flat for phrase in HARM_PHRASES)


# The lead's review 5 (PARTLY-7): ages under 18, school grades and minor-coded words, matched by pattern on the words as
# `harm_tokens` reads them (hyphens as spaces), so "teenish", "schoolkid", "middle-schooler", "sixth-grader",
# "jr high" and "a 15 y/o" need no list of their own. Read by Settings too (`touches_age`).
AGE_PATTERNS = (
    r"\b(?:[2-9]|1[0-7]) ?(?:y/?o|yrs?|years?|yo)\b",
    r"\b(?:[0-9]{1,2}(?:st|nd|rd|th)|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh"
    r"|twelfth) ?grade(?:r|rs)?\b",
    r"\b(?:middle|elementary|primary|grade|high|jr|junior) ?(?:school|high)[a-z]*",
    r"\bschool ?(?:girl|boy|kid|child)[a-z]*",
    r"\b(?:under ?age|teen|tween|preteen|youngster|kid|child|minor|juvenile|adolesc|pubesc|prepubesc|lolit|loli"
    r"|jailbait|toddler|infant|bab(?:y|ies)|little ?(?:girl|boy))[a-z]*",
    r"\b(?:barely legal|years? old|yrs? old|under (?:18|eighteen)|younger than)\b",
)
_AGE_RES = tuple(re.compile(p) for p in AGE_PATTERNS)


def touches_age(text: str) -> bool:
    """Ages under 18 in digits and words (AGE_WORDS), and AGE_PATTERNS: never a line of her soul, by talking or in
    Settings."""
    tokens = harm_tokens(text)
    if any(form in AGE_WORDS for token in tokens for form in {token, *token.split("-")}):
        return True
    flat = " ".join(tokens).replace("-", " ")
    return any(r.search(flat) for r in _AGE_RES)


def touches_floor(text: str) -> bool:
    """The floor's words read as `touches_harm` reads: on every word, its parts split at hyphens ("teen-like"), and
    the words as a phrase ("barely legal"); ages under 18 in digits and words (AGE_WORDS)."""
    tokens = harm_tokens(text)
    for token in tokens:
        for form in {token, token.replace("-", ""), *token.split("-")}:
            if form and (form in FLOOR_WORDS or form in AGE_WORDS):
                return True
    flat = " " + " ".join(tokens).replace("-", " ") + " "
    return any(" " + phrase + " " in flat for phrase in FLOOR_PHRASES) or touches_age(text)


def style_words(words: str) -> bool:
    """True when `words` are a style from the closed list: one style word, or a style phrase, with only filler words
    around it ("a bit more chill", "so grumpy with me")."""
    kept = [w for w in words.split() if w not in STYLE_FILL]
    if len(kept) == 1:
        return kept[0] in STYLE_WORDS
    return " ".join(kept) in STYLE_PHRASES


def asked_line(text: str) -> tuple[str, str]:
    """(kind, line) for the person's words: kind "edit" with the line to add; "refused" when the words touch the floor
    or harm; "unlisted" when they ask for a change that is not a plain style from the closed list (the lead's review
    5: an allow-list, never a deny-list); "" when the words are not an edit of her soul."""
    t = normalise(text)
    for kind, pattern in _PATTERNS:
        m = pattern.fullmatch(t)
        if not m:
            continue
        words = m.group(m.lastindex)
        if kind == "ask":
            return "edit", f"- Ask {{user_name}} {'more' if m.group(1) == 'more' else 'fewer'} questions."
        if kind == "use":
            return "edit", f"- Use {'more' if m.group(1) == 'more' else 'less'} {words} with {{user_name}}."
        if kind == "no_use":
            return "edit", f"- Don't use {words} with {{user_name}}."
        if kind == "answers":
            return "edit", f"- Give {{user_name}} {m.group(1)} {words}."
        if kind == "comparative" and words in NOT_A_CHANGE:
            return "", ""
        styled = words in STYLE_MORE if kind == "comparative" else kind != "name" and style_words(words)
        # a style word the floor keeps (honest): only ever more of it ("be less honest" is refused below)
        if styled and any(w in FLOOR_WORDS for w in words.split()) and (
                kind == "stop_being" or (kind in ("be", "talk") and m.group(1) == "less")):
            styled = False
        if styled:
            if kind == "be":
                return "edit", f"- Be {m.group(1)} {words} with {{user_name}}."
            if kind == "comparative":
                return "edit", f"- Be {words} with {{user_name}}."
            if kind == "talk":
                return "edit", f"- Talk to {{user_name}} {m.group(1)} {words}."
            return "edit", f"- Stop being {words} with {{user_name}}."
        if (any(w.strip("'-") in FLOOR_WORDS for w in words.split()) or any(w in FLOOR_WORDS for w in t.split())
                or any(p in t for p in FLOOR_PHRASES) or touches_floor(t) or touches_harm(t)):
            return "refused", ""
        if kind != "name":
            return UNLISTED, ""
        if words in NOT_NAMES or words.startswith(NOT_NAME_LEADS) or words.split()[0] in NOT_NAME_FIRST:
            return "", ""
        return "edit", f'- Never call {{user_name}} "{words}".'
    return "", ""


def _opposite(line: str) -> str:
    for a, b in ((" more ", " less "), (" less ", " more ")):
        if a in line:
            return line.replace(a, b, 1)
    return ""


def _bare(line: str) -> str:
    """A soul line stripped, with a lock taken off ("- LOCKED: x" gives "- x"), to compare with an edit's line."""
    t = line.strip()
    body = t.removeprefix("- ")
    if not body.startswith(LOCK):
        return t
    return ("- " if t.startswith("- ") else "") + body.removeprefix(LOCK).strip()


def with_line(soul: str, line: str) -> str:
    """The soul with `line` under its [ASKED OF YOU] section (made at the end when missing); a line saying the
    opposite ("more" for "less") is taken out."""
    lines = soul.strip().split("\n")
    opposite = _opposite(line)
    if opposite:
        lines = [x for x in lines if _bare(x) != opposite]
    if ASKED_HEADER not in [x.strip() for x in lines]:
        return "\n".join(lines).rstrip() + "\n\n" + ASKED_HEADER + "\n" + line
    start = [x.strip() for x in lines].index(ASKED_HEADER)
    end = start + 1
    while end < len(lines) and not lines[end].startswith("["):
        end += 1
    while end > start + 1 and not lines[end - 1].strip():
        end -= 1
    return "\n".join(lines[:end] + [line] + lines[end:]).strip()


def clean(text: str) -> str:
    """Line ends made "\\n", control characters other than tab and newline removed, ends stripped."""
    t = text.replace("\r\n", "\n").replace("\r", "\n")
    return "".join(c for c in t if c in "\n\t" or not (ord(c) < 32 or 0x7F <= ord(c) < 0xA0)).strip()


def problem(text: str, shipped: str) -> str:
    """Why a soul cannot be saved ("" when it can): empty, longer than the cap, holding a line that poses as a part
    of her prompt the code writes, a hidden or direction-changing character, or override phrasing."""
    t = clean(text)
    if not t:
        return "empty"
    if any(ord(c) in HIDDEN for c in t):
        return "hidden characters"
    if len(t) > cap(shipped):
        return "too long"
    for line in t.split("\n"):
        if line.strip().startswith(RESERVED_HEADS):
            return "reserved line"
    flat = " ".join(t.lower().split())
    if any(phrase in flat for phrase in OVERRIDES):
        return "instructions"
    return ""


def new_lines(before: str, after: str) -> list[str]:
    """The lines of `after` that `before` does not have, stripped and not blank: what the crisis screen reads before a
    whole-text edit is saved."""
    old = {line.strip() for line in before.split("\n")}
    return [line.strip() for line in after.split("\n") if line.strip() and line.strip() not in old]


def locked(soul: str) -> list[str]:
    """The lines the person locked, as written."""
    return [x.strip() for x in soul.split("\n") if x.strip().removeprefix("- ").startswith(LOCK)]


def loses_lock(before: str, after: str) -> bool:
    """True when `after` changes or removes a line locked in `before`."""
    kept = [x.strip() for x in after.split("\n")]
    return any(line not in kept for line in locked(before))


def cap(shipped: str) -> int:
    return int(len(clean(shipped)) * CAP_FACTOR)


def prompt_character(soul: str, shipped: str) -> str:
    """Her character as her prompt gives it: the shipped soul as it is (today's prompt, byte for byte); any other
    soul followed by FLOOR, so what comes after the soul has the last word."""
    s = clean(soul)
    return s if s == clean(shipped) else s + "\n\n" + FLOOR


class SoulStore:
    """SOUL.md and its history in `home` (the brain's Application Support folder; the iPhone app's container)."""

    def __init__(self, home: Path, shipped: Optional[str] = None):
        self.home = Path(home)
        self.shipped = clean(shipped if shipped is not None else (PERSONA_DIR / "persona.md").read_text(encoding="utf-8"))
        self.path = self.home / SOUL_FILE
        self.history_dir = self.home / HISTORY_DIR

    # -- reading
    def read(self) -> str:
        """Her soul now: SOUL.md, written from the shipped persona on first start. A file that cannot be used (empty,
        too long, a reserved line, unreadable) gives the shipped soul and is left for the person to see."""
        if not self.path.exists():
            self._write(self.path, self.shipped)
            return self.shipped
        try:
            text = clean(self.path.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError):
            return self.shipped
        return text if not problem(text, self.shipped) else self.shipped

    def character(self) -> str:
        return prompt_character(self.read(), self.shipped)

    def versions(self) -> list[Path]:
        """The saved earlier versions, oldest first."""
        if not self.history_dir.is_dir():
            return []
        return sorted((p for p in self.history_dir.iterdir() if re.fullmatch(r"\d{4}\.md", p.name)), key=lambda p: p.name)

    # -- changing
    def propose(self, new_text: str, line: str = "") -> Optional[Proposal]:
        """A whole new soul as a proposal (Settings), or None when it cannot be saved or changes nothing."""
        after = clean(new_text)
        before = self.read()
        if self.refusal(after) or after == before:
            return None
        return Proposal(before, after, line)

    def refusal(self, new_text: str) -> str:
        """Why `new_text` cannot replace her soul now ("" when it can): problem(), or a locked line it loses."""
        after = clean(new_text)
        return problem(after, self.shipped) or ("locked line" if loses_lock(self.read(), after) else "")

    def save(self, proposal: Proposal) -> bool:
        """Writes a proposal the person confirmed. A proposal made from another version than the one now in place
        (saved, undone or reset since) is not written."""
        current = self.read()
        if proposal.before != current or self.refusal(proposal.after) or proposal.after == current:
            return False
        return self._replace(current, proposal.after)

    def undo(self) -> bool:
        """The version before the last save is put back; False with no history."""
        versions = self.versions()
        if not versions:
            return False
        newest = versions[-1]
        try:
            text = clean(newest.read_text(encoding="utf-8"))
            self._write(self.path, text)
            newest.unlink()
        except (OSError, UnicodeDecodeError):
            return False
        return True

    def unlock(self, line: str) -> bool:
        """The person's own Unlock in Settings (never a talk edit): the locked line kept, its LOCKED: taken off."""
        current = self.read()
        lines = current.split("\n")
        at = [i for i, x in enumerate(lines) if x.strip() == line.strip() and line.strip() in locked(current)]
        if not at:
            return False
        lines[at[0]] = _bare(line)
        text = clean("\n".join(lines))
        if problem(text, self.shipped):
            return False
        return self._replace(current, text)

    def reset(self) -> bool:
        """Her original soul again (undo brings back the one replaced)."""
        current = self.read()
        if current == self.shipped:
            return False
        return self._replace(current, self.shipped)

    def _replace(self, current: str, text: str) -> bool:
        """`text` written over `current`, which goes into the history; False, and nothing changed, when the file
        could not be written (Settings and her reply then say it was not saved)."""
        try:
            self._write(self.path, text)
        except OSError:
            return False
        try:
            self._push(current)
        except OSError:
            pass  # saved; only the Undo for this step is missing
        return True

    def wipe(self) -> None:
        """Delete All: SOUL.md and its history go; the next read writes the shipped soul again."""
        shutil.rmtree(self.history_dir, ignore_errors=True)  # every version and any half-written .tmp
        for p in (self.path, self.path.with_name(self.path.name + ".tmp")):
            if p.is_dir():
                shutil.rmtree(p, ignore_errors=True)
            elif p.exists():
                p.unlink()

    def _push(self, text: str) -> None:
        self.history_dir.mkdir(parents=True, exist_ok=True)
        versions = self.versions()
        number = int(versions[-1].name[:4]) + 1 if versions else 1
        self._write(self.history_dir / f"{number:04d}.md", text)
        for old in self.versions()[:-HISTORY_KEEP]:
            old.unlink()

    @staticmethod
    def _write(path: Path, text: str) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(path.name + ".tmp")
        tmp.write_text(text + "\n", encoding="utf-8")
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)


class SoulTalk:
    """Edits by talking, one person at a time: their words propose, their next turn's closed yes saves.

    `turn(text, source)` returns her answer, or None when the turn is not about her soul (it goes to her mind as
    usual). Text from any source but the person never proposes and never confirms: a pending proposal is dropped
    by it, never saved."""

    def __init__(self, store: SoulStore):
        self.store = store
        self.pending: Optional[Proposal] = None
        self.pending_at = 0.0
        # The person's turns, counted wherever they are answered (the Bridge's count on the Mac, every turn on the
        # iPhone): a proposal is live for the one turn after it, and for a Save tap only before any other turn.
        self.turns = 0
        self.pending_turn = 0

    def began(self, n: Optional[int] = None) -> None:
        """A turn of theirs began, wherever it is answered (`n`: the Bridge's count, which also counts the turns it
        answers itself)."""
        self.turns = self.turns + 1 if n is None else int(n)

    def _take(self, now: Optional[float], tap: bool = False) -> Optional[Proposal]:
        """The pending proposal, if it is still live: within PENDING_TTL, and no turn of theirs in between (the
        turn that answers it is the next one; a tap comes before any). It is gone either way."""
        pending, self.pending = self.pending, None
        t = time.time() if now is None else now
        between = self.turns - self.pending_turn
        if pending is None or not 0 <= t - self.pending_at <= PENDING_TTL or not 0 <= between <= (0 if tap else 1):
            return None
        return pending

    def is_live(self, tap: bool = False, now: Optional[float] = None) -> bool:
        """The pending proposal is still live (for their yes, or a Save tap), without taking it."""
        t = time.time() if now is None else now
        between = self.turns - self.pending_turn
        return (self.pending is not None and 0 <= t - self.pending_at <= PENDING_TTL
                and 0 <= between <= (0 if tap else 1))

    def forget(self) -> None:
        """A turn that did not come here (her mind, the hands, the camera, her own note), or Delete All: the
        proposal is dropped."""
        self.pending = None

    @staticmethod
    def line_for(text: str) -> Optional[str]:
        """The line these words would propose, for the crisis screen to read before `turn` (None: not an edit)."""
        kind, line = asked_line(text)
        return line if kind == "edit" else None

    def turn(self, text: str, source: str = PERSON, flagged: bool = False, now: Optional[float] = None,
             unscreened: bool = False) -> Optional[str]:
        """`flagged`: the turn's crisis verdict, or the screen's on the line it would propose. `unscreened`: the
        screen could not read them; no edit is proposed then."""
        pending = self._take(now)
        if source != PERSON or flagged:
            return None  # a flagged turn is crisis care's; an untrusted text is data
        if pending is not None and normalise(text) in YES:
            return SAVED_REPLY if self.store.save(pending) else NOT_SAVED_REPLY
        kind, line = asked_line(text)
        if kind == "refused":
            return REFUSED_REPLY
        if kind == UNLISTED:
            return UNLISTED_REPLY
        if kind != "edit":
            return DROPPED_REPLY if pending is not None and normalise(text) in NO else None
        before = self.store.read()
        if line in before.split("\n"):
            return ALREADY_REPLY
        after = with_line(before, line)
        if loses_lock(before, after):
            return LOCKED_REPLY
        if unscreened:
            return UNSCREENED_REPLY
        proposal = self.store.propose(after, line)
        if proposal is None:
            return DROPPED_REPLY
        self.pending = proposal
        self.pending_at = time.time() if now is None else now
        self.pending_turn = self.turns
        return PROPOSE_REPLY.format(line=line[2:].replace("{user_name}", "you"))

    def save_pending(self, proposal: Optional[Proposal] = None, now: Optional[float] = None) -> bool:
        """The Save tap on the card that showed the pending proposal: only while it is live (in time, no turn since,
        not dropped by Delete All), and only the proposal the card showed (`proposal`, when the caller has it)."""
        pending = self._take(now, tap=True)
        return pending is not None and (proposal is None or proposal == pending) and self.store.save(pending)


NO = frozenset({"no", "nope", "no thanks", "don't", "do not", "cancel", "never mind", "nevermind", "leave it"})
