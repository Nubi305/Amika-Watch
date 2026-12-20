"""Silero VAD on Linux: the speech probability of each 32 ms window (docs/briefs/voice-turns.md, take 3).

Silero VAD (MIT, https://github.com/snakers4/silero-vad), the 16 kHz ONNX build in the same PyPI release the Watch's
Core ML conversion is made from (tools/silero_vad: silero-vad 6.3). Windows as AmikaCore's SpeechGate cuts them: 64
samples of context (the end of the previous window, zeros for the first) and 512 new samples, floats in -1...1, the
recurrent state carried from window to window; only whole windows. The ONNX build has not been compared with the Core
ML conversion here (that needs a Mac); both come from the same release's weights.

Used by tools/pause_set.py (`listen`) to judge the two-threshold end of turn on the pause set. Never the user's voice.
"""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from typing import Optional

import numpy as np

VERSION = "6.3"
MEMBER = "silero_vad/data/silero_vad_16k_op15.onnx"
SHA256 = "59892301a48e373121ff29ef512598b4e5ff7ebba1a461e05d490fb3c21b354b"
LICENCE = "MIT"
RATE, CHUNK, CONTEXT = 16_000, 512, 64


def _sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def model_path(cache: Optional[Path] = None) -> Path:
    """The pinned ONNX file, fetched once from PyPI (`pip download`) into the cache and checked by its sha256."""
    cache = cache or Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "amika" / f"silero-vad-{VERSION}"
    path = cache / Path(MEMBER).name
    if not path.exists():
        cache.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run([sys.executable, "-m", "pip", "download", "-q", "--no-deps", "-d", tmp,
                            f"silero-vad=={VERSION}"], check=True)
            wheel = next(Path(tmp).glob("silero_vad-*.whl"))
            with zipfile.ZipFile(wheel) as z:
                path.write_bytes(z.read(MEMBER))
    got = _sha(path)
    if got != SHA256:
        path.unlink()
        raise RuntimeError(f"silero-vad {VERSION} ONNX sha256 {got} is not the pinned {SHA256}")
    return path


class Silero:
    """One stream's speech probabilities, window by window (ONNX Runtime, one thread)."""

    def __init__(self, path: Optional[Path] = None, session=None):
        if session is None:
            import onnxruntime as ort

            options = ort.SessionOptions()
            options.intra_op_num_threads = 1
            options.inter_op_num_threads = 1
            session = ort.InferenceSession(str(path or model_path()), options, providers=["CPUExecutionProvider"])
        self.session = session

    def probabilities(self, pcm: np.ndarray) -> list[float]:
        """16-bit PCM at 16 kHz: P(speech) for each whole 512-sample window, the state carried along."""
        x = np.asarray(pcm, dtype=np.float32) / 32_768.0
        state = np.zeros((2, 1, 128), np.float32)
        context = np.zeros(CONTEXT, np.float32)
        rate = np.array(RATE, dtype=np.int64)
        out = []
        for start in range(0, len(x) - CHUNK + 1, CHUNK):
            chunk = x[start:start + CHUNK]
            p, state = self.session.run(None, {"input": np.concatenate([context, chunk])[None, :], "state": state,
                                               "sr": rate})
            out.append(float(np.asarray(p).reshape(-1)[0]))
            context = chunk[-CONTEXT:]
        return out
