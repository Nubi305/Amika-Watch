"""Her words and her mood, from OpenAmika's output (spec 4.5, 4.6; docs/OPENAMIKA_API.md §3).

OpenAmika's deep replies are `[register_emotion]"sentence"` segments. Its brain already parses them
(`brain/po_contract.py` `extract_deep`, sent as `deep_done.segments` = [{text, tone}]), so the Bridge normally
only reads those. `parse_tagged` is the fallback for a `deep_done` without segments: rules 1 and 2 of
`extract_deep` (a tagged quote, or a tag followed by bare text on its line), anywhere in the text, since a tagged
quote after 我心想 is still speech there (rule 4: "Quotes after the boundary are thought, unless tagged"). Untagged
quotes (rule 3) are left out, because telling them apart from her thoughts needs the rest of the contract.

The emotion vocabulary (69 keys), its aliases and the fallback rules follow `po_contract.py` at OpenAmika commit
eaf2a641 (MIT License, Copyright (c) 2026 MekaHime Inc.).
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Iterable, Optional

REGISTERS = ("polite", "casual", "serious", "intimate", "whisper")
EMOTION_SETS: dict[str, tuple[str, ...]] = {
    "polite": ("neutral", "smile", "happy", "caring", "sad", "worried", "cold", "angry", "embarrassed", "surprise", "fear"),
    "casual": ("neutral", "smile", "happy", "very_happy", "playful", "laughing", "relieved", "shy", "embarrassed", "mumbling",
               "jealous", "caring", "surprise", "angry", "frustrated", "sad", "tired", "fear", "worried"),
    "serious": ("neutral", "cold", "disappointed", "surprise", "angry", "very_angry", "protective", "worried", "anxious", "sad",
                "fear"),
    "intimate": ("neutral", "happy", "very_happy", "smile", "playful", "shy", "very_shy", "caring", "very_caring", "jealous",
                 "mumbling", "relieved", "tearful", "sad", "very_sad", "sleepy", "tired", "worried"),
    "whisper": ("neutral", "happy", "smile", "caring", "relieved", "shy", "sad", "worried", "tearful", "sleepy"),
}
VALID_EMOTIONS = frozenset(f"{r}_{e}" for r, es in EMOTION_SETS.items() for e in es)
DEFAULT_EMOTION = "casual_neutral"

_ALIASES = {
    "curious": "smile", "friendly": "smile", "warm": "caring", "gentle": "caring", "soft": "caring", "tender": "caring",
    "excited": "very_happy", "amused": "laughing", "teasing": "playful", "mischievous": "playful", "proud": "smile",
    "grateful": "smile", "thankful": "smile", "calm": "relieved", "annoyed": "frustrated", "irritated": "frustrated",
    "pout": "frustrated", "sulky": "frustrated", "grumpy": "frustrated", "nervous": "anxious", "scared": "fear",
    "afraid": "fear", "confused": "surprise", "shocked": "surprise", "surprised": "surprise", "delighted": "very_happy",
    "furious": "angry", "mad": "angry", "flustered": "embarrassed", "thoughtful": "neutral", "serious": "neutral",
    "lonely": "sad", "hurt": "sad", "upset": "sad", "bored": "tired", "sleepy": "sleepy", "sigh": "tired",
    "giggle": "laughing", "giggling": "laughing", "laugh": "laughing", "smiling": "smile", "crying": "tearful",
    "cry": "tearful", "anger": "angry", "fearful": "fear", "embarrased": "embarrassed", "embarassed": "embarrassed",
    "suprise": "surprise", "surprize": "surprise", "worry": "worried", "happiness": "happy", "joy": "happy",
    "joyful": "happy", "sadness": "sad", "relief": "relieved", "tease": "playful", "shyness": "shy",
    "jealousy": "jealous", "mumble": "mumbling", "protect": "protective", "disappoint": "disappointed",
    "disapointed": "disappointed", "anxiety": "anxious",
}
_REGISTER_ALIASES = {
    "formal": "polite", "public": "polite", "friendly": "casual", "normal": "casual", "relaxed": "casual",
    "stern": "serious", "firm": "serious", "close": "intimate", "soft": "intimate", "private": "intimate",
    "quiet": "whisper", "whispering": "whisper", "whispered": "whisper", "hushed": "whisper",
}
_REGISTER_FALLBACK = {
    "polite": {"anxious": "worried", "disappointed": "sad", "protective": "caring", "laughing": "happy", "frustrated": "cold",
               "shy": "embarrassed", "relieved": "smile", "playful": "smile", "mumbling": "embarrassed", "jealous": "cold",
               "tearful": "sad", "tired": "neutral", "sleepy": "neutral"},
    "casual": {"anxious": "worried", "disappointed": "sad", "cold": "frustrated", "protective": "caring", "tearful": "sad",
               "sleepy": "tired"},
    "serious": {"caring": "protective", "frustrated": "cold", "jealous": "cold", "tearful": "sad", "embarrassed": "neutral",
                "tired": "neutral"},
    "intimate": {"anxious": "worried", "fear": "worried", "angry": "mumbling", "disappointed": "sad", "cold": "sad",
                 "protective": "caring", "embarrassed": "shy", "laughing": "happy", "frustrated": "mumbling"},
    "whisper": {"anxious": "worried", "fear": "worried", "angry": "worried", "disappointed": "sad", "cold": "sad",
                "protective": "caring", "embarrassed": "shy", "laughing": "smile", "frustrated": "worried", "playful": "smile",
                "mumbling": "shy", "jealous": "worried", "tired": "sleepy", "very_happy": "happy"},
}


def _normalize_tag(raw: Optional[str]) -> str:
    t = (raw or "").strip().lower().strip("[]【】 \t")
    t = t.replace("-", "_").replace(" ", "_").replace("/", "_").replace(".", "_")
    t = t.split(",")[0].split("，")[0]
    t = re.sub(r"_?\d+(?:_\d+)?$", "", t)  # intensity numbers: shy 0.4 -> shy
    return re.sub(r"_+", "_", t).strip("_")


def _canon(emotion: str) -> str:
    if emotion in _ALIASES:
        return _ALIASES[emotion]
    if emotion.startswith("very_") and emotion[5:] in _ALIASES:
        return "very_" + _ALIASES[emotion[5:]]
    return emotion


def _split_register(tag: str) -> tuple[Optional[str], str]:
    for register in REGISTERS:
        if tag.startswith(register + "_"):
            return register, tag[len(register) + 1:]
        if tag == register:
            return register, "neutral"
    head, _, rest = tag.partition("_")
    if head in _REGISTER_ALIASES and rest:
        return _REGISTER_ALIASES[head], rest
    return None, tag


def resolve_emotion(tag: Optional[str], default: str = DEFAULT_EMOTION) -> str:
    """Any tag text -> one of the 69 keys (po_contract.resolve_emotion). Empty or unusable -> `default`."""
    t = _normalize_tag(tag)
    if not t:
        return default
    register, emotion = _split_register(t)
    if register is None:
        register, emotion = "casual", t
    available = EMOTION_SETS[register]
    emotion = _canon(emotion)
    if emotion in available:
        return f"{register}_{emotion}"
    if emotion.startswith("very_"):
        emotion = emotion[5:]
        if emotion in available:
            return f"{register}_{emotion}"
    substitute = _REGISTER_FALLBACK.get(register, {}).get(emotion)
    if substitute and substitute in available:
        return f"{register}_{substitute}"
    return f"{register}_neutral"


# ---------------------------------------------------------------------------------------------- avatar (spec 4.5)
AVATAR_STATES = ("idle", "listening", "thinking", "talking", "happy", "sad", "alert", "surprised")

# By the emotion part of the key (the register only changes how she says it). Neutral speech is "talking", so the
# Watch flaps her mouth; the 8 Watch states have no "angry" or "afraid" face, so those read as "alert".
_AVATAR_BY_EMOTION = {
    "neutral": "talking", "mumbling": "talking", "embarrassed": "talking",
    "smile": "happy", "happy": "happy", "very_happy": "happy", "playful": "happy", "laughing": "happy",
    "relieved": "happy", "caring": "happy", "very_caring": "happy", "shy": "happy", "very_shy": "happy",
    "sad": "sad", "very_sad": "sad", "tearful": "sad", "disappointed": "sad", "tired": "sad", "sleepy": "sad",
    "worried": "sad",
    "angry": "alert", "very_angry": "alert", "frustrated": "alert", "cold": "alert", "jealous": "alert",
    "protective": "alert", "fear": "alert", "anxious": "alert",
    "surprise": "surprised",
}


def avatar_state_for(emotion_key: Optional[str]) -> str:
    """One of AVATAR_STATES for an emotion key (any spelling; unknown -> "talking")."""
    key = resolve_emotion(emotion_key)
    return _AVATAR_BY_EMOTION.get(key.split("_", 1)[1], "talking")


# ---------------------------------------------------------------------------------------------- her words
@dataclass(frozen=True)
class Segment:
    text: str
    emotion: str  # one of VALID_EMOTIONS


_TAG = r"\[\s*([A-Za-z][A-Za-z_\- ,]*?)\s*(?:\d+(?:\.\d+)?\s*)?\]"
_TAG_RE = re.compile(_TAG)
_AHEAD = r"(?=\s*\[[A-Za-z][A-Za-z_\- ,]*?\s*(?:\d+(?:\.\d+)?\s*)?\])"
_TAGGED_QUOTE_RE = re.compile(
    _TAG + r"\s*[:：]?\s*(?:"
    r"[“\"](?P<b1>.*?)(?:[”\"]|" + _AHEAD + r"|\Z)|"
    r"「(?P<b2>.*?)(?:」|" + _AHEAD + r"|\Z)|"
    r"『(?P<b3>.*?)(?:』|" + _AHEAD + r"|\Z))", re.S)
_TAGGED_BARE_RE = re.compile(_TAG + r"[ \t]*[:：]?[ \t]*([^\n“\"「『\[【（(][^\n]*)")
_THINK_RE = re.compile(r"我(?:心想|反思|思考)[:：]")
_BRACKETED_RE = re.compile(r"【[^】\n]{0,24}】")  # sound effects (【Laugh】) and control markers (【想想】)
_LANG_LABEL_RE = re.compile(r"^\s*[（(]\s*(?:中文|日本語|日语|English|英文|英语)\s*[）)]\s*")
_MARKDOWN_RE = re.compile(r"[*＊]{2}([^*＊\n]{1,120})[*＊]{2}")  # **bold**: its words are said
_STARRED_RE = re.compile(r"[*＊]([^*＊\n]{1,200})[*＊]")


def _starred(text: str) -> str:
    """The Brain's rule (amika_brain/persona.py `_emphasis_kept`, D-238): a *starred* span after a word in the same
    sentence is her emphasis and is said ("You have *taste*." says "You have taste."); one at the start, after
    sentence punctuation or alone is a stage direction and is not ("*smiles* Hi." says "Hi.", F-voice-11)."""
    def keep(m: re.Match) -> str:
        before = text[:m.start()].rstrip()
        emphasis = (before and before[-1].isalnum()) or (before[-1:] in ",;:'’" and before[:-1].strip())
        return m.group(1) if emphasis else " "
    return _STARRED_RE.sub(keep, text)
_QUOTES_RE = re.compile(r"[“”\"「」『』]")


def clean_spoken(text: Optional[str]) -> str:
    """Text she says, as shown and spoken: no sound-effect or control markers, leaked tags, quote marks, markdown
    stars, language labels or literal backslash-n."""
    t = _LANG_LABEL_RE.sub("", text or "")
    t = _BRACKETED_RE.sub(" ", t)
    t = _starred(_MARKDOWN_RE.sub(lambda m: m.group(1), t))
    t = t.replace("\\n", " ")
    t = _TAG_RE.sub(" ", t)
    t = _QUOTES_RE.sub("", t)
    return " ".join(t.split())


def parse_tagged(raw: Optional[str]) -> list[Segment]:
    """`[tag]"sentence"` and `[tag] sentence` segments, in order (po_contract.extract_deep rules 1-2). Untagged text,
    her thoughts after 我心想： among it, is never taken; a tagged quote is speech wherever it stands."""
    raw = raw or ""
    found: list[tuple[int, Segment]] = []
    mask = list(raw)
    for m in _TAGGED_QUOTE_RE.finditer(raw):
        body = m.group("b1") or m.group("b2") or m.group("b3") or ""
        found.append((m.start(), Segment(clean_spoken(body), resolve_emotion(m.group(1)))))
        for i in range(m.start(), m.end()):  # blanked out for rule 2, keeping the line breaks (as `take` does)
            if mask[i] != "\n":
                mask[i] = " "
    for m in _TAGGED_BARE_RE.finditer("".join(mask)):
        body = m.group(2)
        if _THINK_RE.search(body) or not body.strip():
            continue
        found.append((m.start(), Segment(clean_spoken(body), resolve_emotion(m.group(1)))))
    return [seg for _, seg in sorted(found, key=lambda pair: pair[0]) if seg.text]


def segments_from_brain(items: object) -> list[Segment]:
    """`deep_done.segments` ([{text, tone}]) as Segments; anything malformed is skipped."""
    out = []
    for item in items if isinstance(items, list) else []:
        if isinstance(item, dict):
            text = clean_spoken(str(item.get("text") or ""))
            if text:
                out.append(Segment(text, resolve_emotion(str(item.get("tone") or ""))))
    return out


def drop_repeated_opening(segments: list[Segment], said: str) -> list[Segment]:
    """The deep sometimes repeats the quick line she already said (the brain removes it from `segments`; the
    `raw` fallback has to do it here)."""
    if not segments or not said:
        return segments
    first = segments[0]
    if first.text.lower().startswith(said.lower()):
        rest = first.text[len(said):].lstrip(" ,.!?…-—")
        return ([Segment(rest, first.emotion)] if rest else []) + segments[1:]
    return segments


def dominant_emotion(segments: Iterable[Segment]) -> str:
    """The emotion of most of what she says (by characters; the earlier one wins a tie)."""
    weight: dict[str, int] = {}
    order: list[str] = []
    for seg in segments:
        if seg.emotion not in weight:
            weight[seg.emotion] = 0
            order.append(seg.emotion)
        weight[seg.emotion] += len(seg.text)
    if not order:
        return DEFAULT_EMOTION
    return max(order, key=lambda e: (weight[e], -order.index(e)))


_SENTENCE_END_RE = re.compile(r"(?<=[.!?…])\s+|(?<=[。！？])")


def split_sentences(text: str) -> list[str]:
    """One TTS request per sentence, as OpenAmika's speech gateway sends them."""
    return [s.strip() for s in _SENTENCE_END_RE.split(text or "") if s and s.strip()]


def tts_language(text: str) -> Optional[str]:
    """English / Japanese / Chinese for the voice server, or None when mixed (speech/api.py `_detect_lang`)."""
    cn = sum(1 for c in text if "一" <= c <= "鿿")
    en = sum(1 for c in text if c.isalpha() and ord(c) < 128)
    jp = sum(1 for c in text if "぀" <= c <= "ヿ" or "ㇰ" <= c <= "ㇿ" or "ｦ" <= c <= "ﾟ")
    total = cn + en + jp
    if not total:
        return None
    ratios = {"Chinese": cn / total, "English": en / total, "Japanese": jp / total}
    top = max(ratios, key=lambda k: ratios[k])
    if ratios[top] < 0.6:
        return None
    if top == "Japanese" or ratios["Japanese"] > 0.3:
        return "Japanese"
    return top
