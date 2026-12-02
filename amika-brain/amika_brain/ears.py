"""Her ears on the Mac: faster-whisper small.en (MIT; Systran/faster-whisper-small.en), CPU, int8. The stand-in's
smaller base.en is the other choice (`ear: base.en`). Pinned like every model here: a Hugging Face commit and every
file by SHA-256, checked before loading (openamika_protocol/models.py).

Not SenseVoice (OpenAmika's own ears): it needs funasr and its model's own licence, and the Bridge asks for English in
v1; with real OpenAmika (Option A) you get it. faster-whisper on Apple Silicon runs on the CPU (CTranslate2 has no
Metal backend): speed on a Mac is not measured.
"""
from __future__ import annotations

import os
import threading

from openamika_protocol import models

SMALL_REPO, SMALL_REV = "Systran/faster-whisper-small.en", "d1d751a5f8271d482d14ca55d9e2deeebbae577f"
# model.bin: Hugging Face's own LFS record at this revision, and the downloaded file (checked 2026-12-02).
models.PINS.setdefault(SMALL_REPO, {
    "config.json": "666a9605530ac1f61fa8177f3702b4dacec9966749e42610839fcc32661d5fae",
    "model.bin": "62b2a45b05ee59acb4a5341b33ee35e041395d378d418a18acfe4c9e768ee37a",
    "tokenizer.json": "929c5252409436dce1b38a75d1abbcb5e132d170d8e324e4e04ed915fa2d22df",
    "vocabulary.txt": "ff77588746d3a2595d32ab5b69ffd7b95ce2441ac57533cb66fc3eb575a115cf",
})
EARS = {"small.en": (SMALL_REPO, SMALL_REV), "base.en": (models.EAR_REPO, models.EAR_REV)}


class Ear:
    """Speech to text (the gateway's EarLike)."""

    def __init__(self, which: str = "small.en") -> None:
        from faster_whisper import WhisperModel

        repo, revision = EARS[which]
        self.model = WhisperModel(models.snapshot(repo, revision), device="cpu", compute_type="int8",
                                  cpu_threads=int(os.environ.get("AMIKA_BRAIN_THREADS", "0")) or 0)
        self.lock = threading.Lock()
        self.name = repo

    def transcribe(self, wav: bytes) -> str:
        audio = models.wav_to_float(wav, 16_000)
        with self.lock:
            segments, _info = self.model.transcribe(audio, language="en", beam_size=1, vad_filter=False,
                                                    condition_on_previous_text=False)
            return " ".join(segment.text.strip() for segment in segments).strip()


class NoEar:
    """No speech to text installed: /api/v1/asr answers 500, so the Bridge says it could not hear (typed Talk works)."""
    name = "none"

    def transcribe(self, wav: bytes) -> str:
        raise RuntimeError("no speech to text installed")
