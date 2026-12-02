"""Her B-lite voice without PyTorch: Kokoro-82M through ONNX Runtime.

For an Intel Mac. PyTorch's last macOS x86_64 build is 2.2.2 (PyPI, checked 2026-12-02), so the `kokoro` package the
talk loop's stand-in uses cannot be installed there; ONNX Runtime still has one (1.23.2, macOS 13+). This is the same
model and the same voice (af_heart), exported to ONNX by onnx-community (Apache-2.0, as Kokoro itself), and the same
text-to-phoneme step as the `kokoro` package (misaki with spaCy's small English model, espeak-ng for unknown words).
It is not her own voice: that needs OpenAmika's voice server, which has no Intel-Mac build.

The same interface as openamika_protocol.models.Voice: `speak(text, voice) -> float32 audio at 24 kHz`.
"""
from __future__ import annotations

import importlib.util
import json
import os
import re
import threading

import numpy as np

REPO, REV = "onnx-community/Kokoro-82M-v1.0-ONNX", "1939ad2a8e416c0acfeecc08a694d14ef25f2231"
MODEL = "onnx/model.onnx"  # 32-bit floats, 326 MB: the export closest to the PyTorch model
PINS = {
    MODEL: "8fbea51ea711f2af382e88c833d9e288c6dc82ce5e98421ea61c058ce21a34cb",
    "tokenizer.json": "77a02c8e164413299b4b4c403b14f8e0e1c1b727db4d46a09d6327b861060a34",
    "voices/af_heart.bin": "d583ccff3cdca2f7fae535cb998ac07e9fcb90f09737b9a41fa2734ec44a8f0b",
}
AMIKA_VOICE = "af_heart"
MAX_TOKENS = 510  # the model's limit for one piece of speech
NEEDS = ("onnxruntime", "misaki", "spacy", "en_core_web_sm", "espeakng_loader", "phonemizer", "huggingface_hub")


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
        self.style = np.fromfile(os.path.join(folder, "voices", f"{AMIKA_VOICE}.bin"), dtype=np.float32).reshape(-1, 1, 256)
        options = onnxruntime.SessionOptions()
        options.intra_op_num_threads = int(threads or os.environ.get("AMIKA_BRAIN_VOICE_THREADS", "0") or 0)
        self.session = onnxruntime.InferenceSession(os.path.join(folder, MODEL), options, providers=["CPUExecutionProvider"])
        self.g2p = en.G2P(trf=False, british=False, fallback=espeak.EspeakFallback(british=False))
        self.lock = threading.Lock()
        self.name = REPO

    def tokens(self, text: str) -> list[int]:
        phonemes, _ = self.g2p(text)
        return [self.vocab[p] for p in phonemes if p in self.vocab][:MAX_TOKENS]

    def speak(self, text: str, voice: str = AMIKA_VOICE) -> np.ndarray:
        """She has one voice here; `voice` is accepted for the stand-in's interface and not used."""
        parts = []
        with self.lock:
            for piece in pieces(text):
                ids = self.tokens(piece)
                if not ids:
                    continue
                audio = self.session.run(None, {"input_ids": np.array([[0, *ids, 0]], dtype=np.int64),
                                                "style": self.style[len(ids)], "speed": np.ones(1, dtype=np.float32)})[0]
                parts.append(np.asarray(audio, dtype=np.float32).reshape(-1))
        return np.concatenate(parts) if parts else np.zeros(0, dtype=np.float32)
