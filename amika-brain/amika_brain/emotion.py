"""Her emotion vocabulary and her voice's tags.

The 69 `register_emotion` keys are OpenAmika's (`speech/po_contract.py`), the map from them to the 67 tags of the
voice OpenAmika ships (`MekaHime_Amika`) is its voice adapter's default (`speech/voice_adapter.py` DEFAULT_MAP), both
read at commit eaf2a641 (MIT License, Copyright (c) 2026 MekaHime Inc.: ../NOTICE). The Bridge has the same vocabulary
(amika-watch-bridge/bridge/emotion.py); tests/test_persona.py checks the two agree.
"""
from __future__ import annotations

import re
from typing import Optional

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

# What a small model writes instead of a listed emotion, and the listed one it means.
_ALIASES = {
    "curious": "smile", "friendly": "smile", "warm": "caring", "gentle": "caring", "soft": "caring", "excited": "very_happy",
    "amused": "laughing", "teasing": "playful", "calm": "relieved", "annoyed": "frustrated", "nervous": "anxious",
    "scared": "fear", "afraid": "fear", "confused": "surprise", "surprised": "surprise", "shocked": "surprise",
    "thoughtful": "neutral", "lonely": "sad", "upset": "sad", "bored": "tired", "laugh": "laughing", "smiling": "smile",
    "crying": "tearful", "worry": "worried", "joy": "happy", "relief": "relieved", "concerned": "worried", "proud": "smile",
}
# An emotion a register does not have, and the nearest one it has.
_NEAREST = {
    "polite": {"anxious": "worried", "disappointed": "sad", "laughing": "happy", "frustrated": "cold", "shy": "embarrassed",
               "relieved": "smile", "playful": "smile", "tearful": "sad", "very_happy": "happy"},
    "casual": {"anxious": "worried", "disappointed": "sad", "cold": "frustrated", "protective": "caring", "tearful": "sad",
               "sleepy": "tired"},
    "serious": {"caring": "protective", "frustrated": "cold", "tearful": "sad", "happy": "neutral", "smile": "neutral"},
    "intimate": {"anxious": "worried", "fear": "worried", "angry": "mumbling", "disappointed": "sad", "protective": "caring",
                 "embarrassed": "shy", "laughing": "happy", "frustrated": "mumbling", "surprise": "neutral"},
    "whisper": {"anxious": "worried", "fear": "worried", "disappointed": "sad", "protective": "caring", "embarrassed": "shy",
                "laughing": "smile", "playful": "smile", "tired": "sleepy", "very_happy": "happy"},
}


def resolve_emotion(tag: Optional[str], default: str = DEFAULT_EMOTION) -> str:
    """Any tag text ("Casual-Happy", "happy", "casual_excited 0.4") -> one of the 69 keys; unusable -> `default`."""
    t = re.sub(r"[\s\-/.]+", "_", (tag or "").strip().lower().strip("[]【】"))
    t = re.sub(r"_?\d+(?:_\d+)?$", "", t.split(",")[0]).strip("_")
    if not t:
        return default
    register, emotion = "casual", t
    for r in REGISTERS:
        if t == r:
            return f"{r}_neutral"
        if t.startswith(r + "_"):
            register, emotion = r, t[len(r) + 1:]
            break
    emotion = _ALIASES.get(emotion, emotion)
    available = EMOTION_SETS[register]
    for candidate in (emotion, emotion.removeprefix("very_"), _NEAREST[register].get(emotion.removeprefix("very_"), "")):
        if candidate in available:
            return f"{register}_{candidate}"
    return f"{register}_neutral"


# The voice OpenAmika ships and its default 69 -> 67 tag map (voice_adapter.DEFAULT_MAP).
OPENAMIKA_VOICE = "MekaHime_Amika"
V1_IDS = (
    "neutral1", "happy1", "happy2", "happy3", "sad1", "sad2", "sad3", "angry1", "angry2", "angry3", "angry4", "fear1", "fear2",
    "fear3", "fear4", "surprise1", "surprise2", "awe1", "shy1", "shy2", "shy3", "embarrassed1", "lonely1", "jealous1",
    "jealous2", "jealous3", "tsun1", "tsun2", "tsun3", "awkwardness1", "caring1", "caring2", "caring3", "protective1",
    "relieved1", "relieved2", "worried1", "worried2", "anxiety1", "annoyed1", "annoyed2", "annoyed3", "annoyed4",
    "frustrated1", "disappointed1", "sarcastic1", "playful1", "playful2", "playful3", "proud1", "pout1", "cold1", "cold2",
    "cold3", "sexual_desire1", "sexual_desire2", "sexual_desire3", "whisper1", "whisper2", "whisper3", "tired1", "tired2",
    "sleepy1", "breathy1", "monotone1", "firm1", "mumbling1",
)
VOICE_MAP: dict[str, str] = {
    "polite_neutral": "neutral1", "polite_smile": "happy1", "polite_happy": "happy1", "polite_caring": "caring1",
    "polite_sad": "sad1", "polite_worried": "worried1", "polite_cold": "cold1", "polite_angry": "annoyed1",
    "polite_embarrassed": "embarrassed1", "polite_surprise": "surprise1", "polite_fear": "fear1",
    "casual_neutral": "neutral1", "casual_smile": "happy1", "casual_happy": "happy2", "casual_very_happy": "happy3",
    "casual_laughing": "playful3", "casual_playful": "playful2", "casual_caring": "caring2", "casual_relieved": "relieved1",
    "casual_shy": "shy2", "casual_sad": "sad2", "casual_worried": "worried1", "casual_frustrated": "frustrated1",
    "casual_angry": "angry2", "casual_jealous": "jealous2", "casual_embarrassed": "embarrassed1",
    "casual_surprise": "surprise1", "casual_fear": "fear2", "casual_tired": "tired1", "casual_mumbling": "mumbling1",
    "serious_neutral": "firm1", "serious_protective": "protective1", "serious_cold": "cold3", "serious_worried": "worried2",
    "serious_anxious": "anxiety1", "serious_disappointed": "disappointed1", "serious_sad": "sad2", "serious_angry": "angry3",
    "serious_very_angry": "angry4", "serious_fear": "fear3", "serious_surprise": "surprise2",
    "intimate_neutral": "neutral1", "intimate_smile": "happy1", "intimate_happy": "happy2", "intimate_very_happy": "happy3",
    "intimate_caring": "caring3", "intimate_very_caring": "caring3", "intimate_playful": "playful1", "intimate_shy": "shy2",
    "intimate_very_shy": "shy3", "intimate_relieved": "relieved2", "intimate_sad": "sad2", "intimate_very_sad": "sad3",
    "intimate_tearful": "sad3", "intimate_worried": "worried1", "intimate_jealous": "jealous1", "intimate_tired": "tired2",
    "intimate_sleepy": "sleepy1", "intimate_mumbling": "mumbling1",
    "whisper_neutral": "whisper1", "whisper_smile": "whisper2", "whisper_happy": "happy1", "whisper_caring": "caring1",
    "whisper_relieved": "relieved2", "whisper_shy": "shy1", "whisper_sad": "sad1", "whisper_tearful": "sad1",
    "whisper_worried": "worried1", "whisper_sleepy": "sleepy1",
}


def merged_voice_map(partial: object) -> dict[str, str]:
    """The default map with the user's own picks (OpenAmika's config/voice_map.json "map") laid over it; a cell that is
    not one of the 69 keys or not one of the voice's tags is ignored (voice_adapter.merge_map)."""
    full = dict(VOICE_MAP)
    if isinstance(partial, dict):
        full.update({k: v for k, v in partial.items() if k in VALID_EMOTIONS and v in V1_IDS})
    return full


# Her tone for the voices that have one voice each (Kokoro, Genie): the 67 tags grouped into a few prosody classes
# (docs/VOICE.md, "Her tone"). Kokoro voices each class with speed, a blend of stock voices, pitch, loudness and a
# pause (onnx_voice.PROSODY); Genie with a reference clip per class when the voice folder has one (genie_voice).
TONES = ("neutral", "happy", "excited", "tender", "calm", "sad", "worried", "firm")
DEFAULT_TONE = "neutral"
TONE_OF_TAG: dict[str, str] = {
    **dict.fromkeys(("neutral1", "monotone1", "awkwardness1", "sarcastic1", "mumbling1"), "neutral"),
    **dict.fromkeys(("happy1", "happy2", "playful1", "playful2", "proud1"), "happy"),
    **dict.fromkeys(("happy3", "playful3", "surprise1", "surprise2", "awe1"), "excited"),
    **dict.fromkeys(("caring1", "caring2", "caring3", "protective1", "shy1", "shy2", "shy3", "embarrassed1",
                     "whisper1", "whisper2", "whisper3", "breathy1", "sexual_desire1", "sexual_desire2",
                     "sexual_desire3"), "tender"),
    **dict.fromkeys(("relieved1", "relieved2", "tired1", "tired2", "sleepy1"), "calm"),
    **dict.fromkeys(("sad1", "sad2", "sad3", "lonely1", "disappointed1"), "sad"),
    **dict.fromkeys(("worried1", "worried2", "anxiety1", "fear1", "fear2", "fear3", "fear4"), "worried"),
    **dict.fromkeys(("angry1", "angry2", "angry3", "angry4", "annoyed1", "annoyed2", "annoyed3", "annoyed4",
                     "frustrated1", "jealous1", "jealous2", "jealous3", "tsun1", "tsun2", "tsun3", "pout1", "cold1",
                     "cold2", "cold3", "firm1"), "firm"),
}


def tone_of(tag: Optional[str]) -> str:
    """The prosody class for what the Bridge sends in `【tag】`: one of the 67 voice tags ("happy2"), one of the 69
    emotion keys ("casual_sad"), or what a small model wrote ("excited"). Nothing usable -> "neutral"."""
    t = (tag or "").strip().strip("[]【】").strip().lower()
    if not t:
        return DEFAULT_TONE
    if t in TONE_OF_TAG:
        return TONE_OF_TAG[t]
    key = resolve_emotion(t, default="")
    return TONE_OF_TAG.get(VOICE_MAP.get(key, ""), DEFAULT_TONE)
