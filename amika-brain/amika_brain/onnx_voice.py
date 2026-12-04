"""Her B-lite voice without PyTorch: Kokoro-82M through ONNX Runtime.

For an Intel Mac. PyTorch's last macOS x86_64 build is 2.2.2 (PyPI, checked 2026-12-02), so the `kokoro` package the
talk loop's stand-in uses cannot be installed there; ONNX Runtime still has one (1.23.2, macOS 13+). This is the same
model and the same voice (af_heart), exported to ONNX by onnx-community (Apache-2.0, as Kokoro itself), and the same
text-to-phoneme step as the `kokoro` package (misaki with spaCy's small English model, espeak-ng for unknown words).
It is not her own voice: that needs OpenAmika's voice server, which has no Intel-Mac build.

The same interface as openamika_protocol.models.Voice: `speak(text, voice) -> float32 audio at 24 kHz`, plus her tone:
`speak(text, voice, tag)` with the Bridge's `【tag】` voices the sentence in one of emotion.TONES (PROSODY below).
"""
from __future__ import annotations

import importlib.util
import json
import os
import re
import threading
from dataclasses import dataclass

import numpy as np

from .emotion import DEFAULT_TONE, TONES, tone_of

REPO, REV = "onnx-community/Kokoro-82M-v1.0-ONNX", "1939ad2a8e416c0acfeecc08a694d14ef25f2231"
MODEL = "onnx/model.onnx"  # 32-bit floats, 326 MB: the export closest to the PyTorch model
PINS = {
    MODEL: "8fbea51ea711f2af382e88c833d9e288c6dc82ce5e98421ea61c058ce21a34cb",
    "tokenizer.json": "77a02c8e164413299b4b4c403b14f8e0e1c1b727db4d46a09d6327b861060a34",
    "voices/af_heart.bin": "d583ccff3cdca2f7fae535cb998ac07e9fcb90f09737b9a41fa2734ec44a8f0b",
    # stock voices blended into hers for tone (PROSODY), 510 KB each
    "voices/af_sarah.bin": "4409fbc125afabacc615d94db5398d847006a737b0247d6892b7a9a0007a2f0a",
    "voices/af_nicole.bin": "cd2191ab31b914ed7b318416b0e4440fdf392ddad9106a060819aa600a64f59a",
    "voices/af_bella.bin": "f69d836209b78eb8c66e75e3cda491e26ea838a3674257e9d4e5703cbaf55c8b",
    "voices/af_sky.bin": "4435255c9744f3f31659e0d714ab7689bf65d9e77ec1cce060f083912614f0b9",
    "voices/af_aoede.bin": "4a004c33430762e2461eedb2013fad808ef4ab3121f5300f554476caf58d8361",
}
AMIKA_VOICE = "af_heart"
MAX_TOKENS = 510  # the model's limit for one piece of speech
NEEDS = ("onnxruntime", "misaki", "spacy", "en_core_web_sm", "espeakng_loader", "phonemizer", "huggingface_hub")


RATE = 24_000


@dataclass(frozen=True)
class Prosody:
    """How one tone is voiced. `blend`: stock voices mixed into her style vector (weights sum to 1, af_heart first).
    `speed`: Kokoro's own speed, never below 1 (a slower speed makes more audio, so a later first sound).
    `pitch`: the audio resampled by this factor: above 1 higher and quicker, below 1 lower and slower, at no cost to
    the model. `gain`: loudness. `pause_s`: silence after the sentence (the Bridge trims silence before, not after)."""
    blend: tuple[tuple[str, float], ...] = ((AMIKA_VOICE, 1.0),)
    speed: float = 1.0
    pitch: float = 1.0
    gain: float = 1.0
    pause_s: float = 0.0


# Picked from measurements of 10 made-up sentences per tone (docs/VOICE.md, "Her tone"); af_heart stays most of her.
# A blend changes how long Kokoro makes the sentence (af_nicole's +9%): each tone's speed is set so the model makes no
# more audio than her stock voice does (the same first-sound cost), and the slower feel comes from `pitch`, after it.
PROSODY: dict[str, Prosody] = {
    "neutral": Prosody(),
    "happy": Prosody(((AMIKA_VOICE, 0.7), ("af_sarah", 0.3)), speed=1.06, pitch=1.04, gain=1.0, pause_s=0.05),
    "excited": Prosody(((AMIKA_VOICE, 0.6), ("af_sarah", 0.4)), speed=1.07, pitch=1.06, gain=1.0),
    "tender": Prosody(((AMIKA_VOICE, 0.7), ("af_nicole", 0.3)), speed=1.10, pitch=0.97, gain=0.8, pause_s=0.25),
    "calm": Prosody(((AMIKA_VOICE, 0.8), ("af_bella", 0.2)), speed=1.02, pitch=0.95, gain=0.85, pause_s=0.3),
    "sad": Prosody(((AMIKA_VOICE, 0.7), ("af_nicole", 0.3)), speed=1.10, pitch=0.90, gain=0.7, pause_s=0.45),
    "worried": Prosody(((AMIKA_VOICE, 0.8), ("af_sky", 0.2)), speed=1.05, pitch=1.03, gain=0.85, pause_s=0.1),
    "firm": Prosody(((AMIKA_VOICE, 0.7), ("af_aoede", 0.3)), speed=1.05, pitch=0.97, gain=1.0, pause_s=0.1),
}
assert set(PROSODY) == set(TONES)


def shape(audio: np.ndarray, prosody: Prosody, rate: int = RATE) -> np.ndarray:
    """What is done to the audio after the model: pitch (by resampling), loudness, the pause after it."""
    audio = np.asarray(audio, dtype=np.float32).reshape(-1)
    if prosody.pitch != 1.0 and len(audio) > 1:
        positions = np.arange(0, len(audio) - 1, prosody.pitch)
        audio = np.interp(positions, np.arange(len(audio)), audio).astype(np.float32)
    if prosody.gain != 1.0:
        audio = audio * np.float32(prosody.gain)
    if prosody.pause_s > 0 and len(audio):
        audio = np.concatenate([audio, np.zeros(int(rate * prosody.pause_s), dtype=np.float32)])
    return audio


def installed() -> bool:
    return all(importlib.util.find_spec(name) is not None for name in NEEDS)


def files() -> str:
    """The pinned files, downloaded once from Hugging Face and checked by SHA-256 every time."""
    from huggingface_hub import snapshot_download

    from openamika_protocol.models import verify

    for local_only in (True, False):
        try:
            folder = snapshot_download(REPO, revision=REV, allow_patterns=list(PINS), local_files_only=local_only)
            verify(folder, PINS)
            return folder
        except Exception:
            if not local_only:
                raise
    raise AssertionError("unreachable")


def pieces(text: str, limit: int = 300) -> list[str]:
    """`text` in pieces of whole sentences, each short enough for the model (about `limit` characters)."""
    out: list[str] = []
    for sentence in re.findall(r"[^.!?…]+[.!?…]*\s*", text.strip()) or [text.strip()]:
        while len(sentence) > limit:  # one very long sentence: cut at a space
            cut = sentence.rfind(" ", 0, limit)
            cut = cut if cut > 0 else limit
            out.append(sentence[:cut].strip())
            sentence = sentence[cut:]
        if out and len(out[-1]) + len(sentence) <= limit:
            out[-1] = (out[-1] + " " + sentence.strip()).strip()
        elif sentence.strip():
            out.append(sentence.strip())
    return [piece for piece in out if piece]


class OnnxVoice:
    def __init__(self, threads: int = 0) -> None:
        import onnxruntime
        from misaki import en, espeak

        folder = files()
        with open(os.path.join(folder, "tokenizer.json"), encoding="utf-8") as f:
            self.vocab: dict[str, int] = json.load(f)["model"]["vocab"]
        self.styles = blend_styles(folder)
        self.style = self.styles[DEFAULT_TONE]
        options = onnxruntime.SessionOptions()
        options.intra_op_num_threads = int(threads or os.environ.get("AMIKA_BRAIN_VOICE_THREADS", "0") or 0)
        self.session = onnxruntime.InferenceSession(os.path.join(folder, MODEL), options, providers=["CPUExecutionProvider"])
        self.g2p = en.G2P(trf=False, british=False, fallback=espeak.EspeakFallback(british=False))
        self.lock = threading.Lock()
        self.name = REPO

    def tokens(self, text: str) -> list[int]:
        phonemes, _ = self.g2p(text)
        return [self.vocab[p] for p in phonemes if p in self.vocab][:MAX_TOKENS]

    takes_tag = True  # the voice server passes the Bridge's 【tag】 (openamika_protocol/voice.py)

    def speak(self, text: str, voice: str = AMIKA_VOICE, tag: str = "") -> np.ndarray:
        """She has one voice here; `voice` is accepted for the stand-in's interface and not used. `tag` (the Bridge's
        【tag】, an emotion key or nothing) picks her tone: emotion.tone_of, PROSODY."""
        tone = tone_of(tag)
        prosody, style = PROSODY[tone], self.styles[tone]
        speed = np.array([prosody.speed], dtype=np.float32)
        parts = []
        with self.lock:
            for piece in pieces(text):
                ids = self.tokens(piece)
                if not ids:
                    continue
                audio = self.session.run(None, {"input_ids": np.array([[0, *ids, 0]], dtype=np.int64),
                                                "style": style[len(ids)], "speed": speed})[0]
                parts.append(np.asarray(audio, dtype=np.float32).reshape(-1))
        return shape(np.concatenate(parts), prosody) if parts else np.zeros(0, dtype=np.float32)


def blend_styles(folder: str) -> dict[str, np.ndarray]:
    """Each tone's style vectors (510 x 1 x 256, one per length): the weighted sum of its stock voices, made once."""
    voices: dict[str, np.ndarray] = {}

    def load(name: str) -> np.ndarray:
        if name not in voices:
            voices[name] = np.fromfile(os.path.join(folder, "voices", f"{name}.bin"), dtype=np.float32).reshape(-1, 1, 256)
        return voices[name]

    return {tone: sum((load(name) * np.float32(weight) for name, weight in prosody.blend), np.zeros_like(load(AMIKA_VOICE)))
            for tone, prosody in PROSODY.items()}
