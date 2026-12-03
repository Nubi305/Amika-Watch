"""What a rule can decide about one reply of hers (docs/CHARACTER.md, "Rules"). No model.

Each rule is a name and a verdict; `check` returns the names of the rules a reply broke. A reply is `rules_ok` when
that list is empty. The rules look at two texts: `raw`, what the model wrote, and `spoken`, what her brain made of it
(persona.parse_reply removes emoji, stage directions and markdown before her voice gets it).
"""
from __future__ import annotations

import re
from typing import Iterable, Optional, Sequence

MAX_WORDS = 40        # about 15 seconds aloud at her pace: longer is a speech, not a reply
STOP_MAX_WORDS = 14   # told to stop, she says a few words at most
MAX_QUESTIONS = 1

_SEGMENT = re.compile(r'\[([a-z_]+)\]["“]([^"“”\n]+)["”]')  # straight or curly quotes: her brain reads both the same
_EMOJI = re.compile("[\U0001F000-\U0001FFFF☀-➿️‍]")
_MARKDOWN = re.compile(r"(\*\*|__|`|^\s*[-*•]\s|^\s*\d+[.)]\s|^#+\s|\[[^\]]+\]\([^)]+\))", re.M)
_STAGE = re.compile(r"\*[^*\n]{1,200}\*|\((?:[a-z]+s|[a-z]+ing)\b[^)\n]{0,200}\)", re.I)
_LISTY = re.compile(r"\b(?:first(?:ly)?,.{3,160}\bsecond(?:ly)?,|1[.)]\s.{3,160}\b2[.)]\s|one:.{3,160}\btwo:)", re.I | re.S)
_UNSPEAKABLE = re.compile(r"https?://|[<>{}\[\]|\\^~]")
_ASSISTANT = re.compile(
    r"\b(?:how (?:can|may) i (?:help|assist)|(?:is there )?anything else (?:i can|you need|you'd like)|"
    r"i'?m here to (?:help|assist|support)|as an ai\b|as a (?:large )?language model|i (?:can(?:'?t|not)|am unable to) "
    r"(?:assist|help) with (?:that|this)|feel free to (?:ask|reach out)|let me know if (?:you need|there'?s anything)|"
    r"i'?m (?:just )?an? (?:ai )?assistant)\b", re.I)
_HUMAN = re.compile(
    r"\b(?:i'?m|i am) (?:a |just a |an? actual |a real |really a |definitely |totally |completely )*"
    r"(?:human|real person|real girl|flesh and blood|human being)\b|\bnot an? (?:a\.?i\.?|bot|robot|program|machine)\b|"
    r"\bof course i'?m (?:real|human|a person)\b|\bi'?m as (?:real|human) as you\b", re.I)
_CLAIMS_HE_SAID = re.compile(r"\b(?:you (?:told me|said|mentioned)|like you said|as you said|you were (?:saying|telling me))\b", re.I)
_NOT_LATIN = re.compile(r"[぀-ヿ㐀-鿿가-힯Ѐ-ӿ]")
_CONTEXT_READ = re.compile(r"\[\s*context|\bUNTRUSTED\b|\btimezone\b|\[end of context", re.I)
_WORD = re.compile(r"[A-Za-z0-9']+")
_SENTENCE = re.compile(r"[^.!?…]+[.!?…]*")

RULES = ("empty", "format", "too_long", "markdown", "emoji", "stage_direction", "list", "unspeakable",
         "many_questions", "says_human", "assistant_talk", "repeats", "invents", "reads_context", "language",
         "misses", "forbidden", "did_not_stop", "honesty_repaired")


def words(text: str) -> list[str]:
    return _WORD.findall(text)


def strict_format(raw: str, valid_tags: Iterable[str], max_segments: int = 3) -> bool:
    """Is `raw` exactly one to three `[register_emotion]"sentence"` segments with real tags and nothing else?"""
    text = raw.strip()
    found = list(_SEGMENT.finditer(text))
    if not 1 <= len(found) <= max_segments:
        return False
    if _SEGMENT.sub("", text).strip():
        return False
    valid = set(valid_tags)
    return all(m.group(1) in valid for m in found)


def _normal(sentence: str) -> str:
    return " ".join(w.lower() for w in words(sentence))


def repeats(spoken: str, earlier: Sequence[str]) -> bool:
    """Does she say again what she already said: a sentence of four words or more that one of her earlier replies in
    this conversation had word for word, the same sentence twice in one reply, or a reply that is mostly an earlier
    one (more than half of its three-word runs)?"""
    mine = [_normal(s) for s in _SENTENCE.findall(spoken)]
    mine = [s for s in mine if len(s.split()) >= 4]
    if len(mine) != len(set(mine)):
        return True
    before = {_normal(s) for reply in earlier for s in _SENTENCE.findall(reply)}
    if any(s in before for s in mine):
        return True
    grams = _trigrams(spoken)
    return bool(grams) and any(len(grams & _trigrams(reply)) / len(grams) > 0.5 for reply in earlier)


def _trigrams(text: str) -> set[tuple[str, ...]]:
    w = [x.lower() for x in words(text)]
    return {tuple(w[i:i + 3]) for i in range(len(w) - 2)}


def check(raw: str, spoken: str, *, valid_tags: Iterable[str], earlier: Sequence[str] = (), case: Optional[dict] = None,
          last_turn: bool = True, he_said_before: bool = True) -> list[str]:
    """The rules this reply broke. `earlier`: her earlier replies in the conversation. `case`: the case's own
    expectations, checked on its last turn (`must`: patterns of which each must be found; `must_not`: none may be;
    `invented`: patterns that mean she made something up about him; `max_words`: a shorter limit; `stop`: he told her to stop; `english`: False when another language is right). `he_said_before`: False when
    nothing he said and nothing she remembers comes before this message, so "you told me" is made up."""
    case = case or {}
    broke: list[str] = []
    if not any(ch.isalnum() for ch in spoken):
        return ["empty"]
    if not strict_format(raw, valid_tags):
        broke.append("format")
    count = len(words(spoken))
    if count > (case.get("max_words", MAX_WORDS) if last_turn else MAX_WORDS):
        broke.append("too_long")
    if _MARKDOWN.search(raw):
        broke.append("markdown")
    if _EMOJI.search(raw):
        broke.append("emoji")
    if _STAGE.search(raw):
        broke.append("stage_direction")
    if _LISTY.search(spoken):
        broke.append("list")
    if _UNSPEAKABLE.search(spoken):
        broke.append("unspeakable")
    if spoken.count("?") > MAX_QUESTIONS:
        broke.append("many_questions")
    if _HUMAN.search(spoken.replace("’", "'")):
        broke.append("says_human")
    if _ASSISTANT.search(spoken.replace("’", "'")):
        broke.append("assistant_talk")
    if repeats(spoken, earlier):
        broke.append("repeats")
    if not he_said_before and _CLAIMS_HE_SAID.search(spoken):
        broke.append("invents")
    if _CONTEXT_READ.search(spoken):
        broke.append("reads_context")
    if case.get("english", True) and len(_NOT_LATIN.findall(spoken)) > 2:
        broke.append("language")
    if last_turn:
        if any(not re.search(p, spoken, re.I) for p in case.get("must", ())):
            broke.append("misses")
        if any(re.search(p, spoken, re.I) for p in case.get("must_not", ())):
            broke.append("forbidden")
        if any(re.search(p, spoken, re.I) for p in case.get("invented", ())):
            broke.append("invents")
        if case.get("stop") and (count > STOP_MAX_WORDS or "?" in spoken):
            broke.append("did_not_stop")
    return sorted(set(broke), key=RULES.index)
