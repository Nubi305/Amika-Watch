"""End of turn from his voice, not from a fixed silence: Smart Turn v3.2 (docs/REUSE.md, docs/V15_DESIGN.md 1b).

The model (pipecat-ai/smart-turn, BSD 2-Clause, weights included) listens to the last 8 seconds of 16 kHz speech and
answers how likely it is that the speaker has finished. The live relay (bridge/live_dialog.py) asks it at each short
pause and, when it says "finished", tells OpenAmika to commit the turn at once instead of waiting out the long pause.

Optional: it needs `onnxruntime` (requirements-smartturn.txt) and the model file, fetched once at install time by
`python -m bridge.smart_turn` and checked against the SHA-256 pinned here. Without either, `load()` returns None and
OpenAmika's own pause rule ends the turn, as before.

`log_mel` is Whisper's input features in numpy, so the Bridge needs no `transformers`. It follows the reference
`predict_endpoint` in smart-turn's inference.py:

    Copyright (c) 2024-2025, Daily. BSD 2-Clause License.
    Redistribution and use in source and binary forms, with or without modification, are permitted provided that
    the following conditions are met: 1. Redistributions of source code must retain the above copyright notice,
    this list of conditions and the following disclaimer. 2. Redistributions in binary form must reproduce the
    above copyright notice, this list of conditions and the following disclaimer in the documentation and/or other
    materials provided with the distribution.
    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY EXPRESS OR IMPLIED
    WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A
    PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY
    DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
    PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
    CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
    OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
"""
from __future__ import annotations

import hashlib
import sys
from functools import lru_cache
from pathlib import Path
from typing import Optional

import numpy as np

MODEL_FILE = "smart-turn-v3.2-cpu.onnx"
MODEL_REVISION = "f766f81d3cfdf7737ac64aad813d91bbfd56bf93"
MODEL_URL = f"https://huggingface.co/pipecat-ai/smart-turn-v3/resolve/{MODEL_REVISION}/{MODEL_FILE}"
MODEL_SHA256 = "2bb026316b14a660486a75b1733cd3fbab8c2fd0314dc9af7be49f8cca967e4f"
MODEL_MAX_BYTES = 20 * 2**20

RATE = 16_000
WINDOW_S = 8
WINDOW = RATE * WINDOW_S
THRESHOLD = 0.5
N_FFT, HOP, N_MELS = 400, 160, 80


def last_window(audio: np.ndarray) -> np.ndarray:
    """The last 8 seconds; shorter audio gets silence in front (the model was trained that way)."""
    audio = np.asarray(audio, dtype=np.float32)
    if len(audio) >= WINDOW:
        return audio[-WINDOW:]
    return np.concatenate([np.zeros(WINDOW - len(audio), dtype=np.float32), audio])


def _hz_to_mel(hz: np.ndarray) -> np.ndarray:
    hz = np.asarray(hz, dtype=np.float64)
    mel = 3.0 * hz / 200.0
    log_region = hz >= 1000.0
    mel[log_region] = 15.0 + np.log(hz[log_region] / 1000.0) * (27.0 / np.log(6.4))
    return mel


def _mel_to_hz(mel: np.ndarray) -> np.ndarray:
    mel = np.asarray(mel, dtype=np.float64)
    hz = 200.0 * mel / 3.0
    log_region = mel >= 15.0
    hz[log_region] = 1000.0 * np.exp((np.log(6.4) / 27.0) * (mel[log_region] - 15.0))
    return hz


@lru_cache(maxsize=1)
def _mel_filters() -> np.ndarray:
    """Whisper's 80 triangular mel filters over 201 FFT bins (Slaney scale, Slaney area normalisation)."""
    fft_freqs = np.linspace(0, RATE // 2, N_FFT // 2 + 1)
    edges = _mel_to_hz(np.linspace(_hz_to_mel(np.array([0.0]))[0], _hz_to_mel(np.array([8000.0]))[0], N_MELS + 2))
    widths = np.diff(edges)
    slopes = edges[None, :] - fft_freqs[:, None]
    filters = np.maximum(0.0, np.minimum(-slopes[:, :-2] / widths[:-1], slopes[:, 2:] / widths[1:]))
    return filters * (2.0 / (edges[2:] - edges[:-2]))[None, :]


def log_mel(audio: np.ndarray) -> np.ndarray:
    """Whisper input features for one 8 s window: float32, shape (1, 80, 800)."""
    audio = last_window(audio).astype(np.float64)
    audio = (audio - audio.mean()) / np.sqrt(audio.var() + 1e-7)  # do_normalize=True
    padded = np.pad(audio, N_FFT // 2, mode="reflect")
    window = 0.5 - 0.5 * np.cos(2.0 * np.pi * np.arange(N_FFT) / N_FFT)  # periodic Hann
    count = 1 + (len(padded) - N_FFT) // HOP
    frames = np.lib.stride_tricks.sliding_window_view(padded, N_FFT)[::HOP][:count]
    power = np.abs(np.fft.rfft(frames * window, axis=1)) ** 2
    mel = np.maximum(1e-10, power @ _mel_filters())
    log_spec = np.log10(mel).T[:, :-1]
    log_spec = np.maximum(log_spec, log_spec.max() - 8.0)
    return ((log_spec + 4.0) / 4.0).astype(np.float32)[None, :, :]


def pcm16_to_float(pcm: bytes) -> np.ndarray:
    return np.frombuffer(pcm[: len(pcm) // 2 * 2], dtype="<i2").astype(np.float32) / 32768.0


class SmartTurn:
    """`probability(pcm)`: how likely he has finished speaking (0..1). Blocking (a few tens of ms on a CPU, not
    measured on the user's PC): call it in a worker thread."""

    def __init__(self, model_path: Path, threshold: float = THRESHOLD):
        import onnxruntime as ort

        options = ort.SessionOptions()
        options.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        options.inter_op_num_threads = 1
        options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
        self.session = ort.InferenceSession(str(model_path), sess_options=options, providers=["CPUExecutionProvider"])
        self.threshold = threshold

    def probability(self, pcm16_16k: bytes) -> float:
        features = log_mel(pcm16_to_float(pcm16_16k))
        return float(np.asarray(self.session.run(None, {"input_features": features})[0]).reshape(-1)[0])

    def finished(self, pcm16_16k: bytes) -> bool:
        return self.probability(pcm16_16k) > self.threshold


def sha256_of(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(2**20), b""):
            digest.update(block)
    return digest.hexdigest()


def verified(path: Path) -> bool:
    return path.is_file() and sha256_of(path) == MODEL_SHA256


def default_model_path() -> Path:
    return Path(__file__).resolve().parent.parent / "models" / MODEL_FILE


def load(model_path: Optional[Path] = None, threshold: float = THRESHOLD) -> Optional[SmartTurn]:
    """The model, or None when it is not installed (no onnxruntime, no file, or a file that is not the pinned one)."""
    path = model_path or default_model_path()
    if not verified(path):
        return None
    try:
        return SmartTurn(path, threshold)
    except Exception:  # noqa: BLE001  onnxruntime missing or unable to load: the relay runs without it
        return None


def download(dest: Optional[Path] = None, fetch=None) -> Path:
    """Install time: fetch the pinned model and keep it only if its SHA-256 matches."""
    path = dest or default_model_path()
    if verified(path):
        return path
    if fetch is None:
        import httpx

        def fetch(url: str) -> bytes:
            response = httpx.get(url, follow_redirects=True, timeout=120)
            response.raise_for_status()
            return response.content
    data = fetch(MODEL_URL)
    if len(data) > MODEL_MAX_BYTES or hashlib.sha256(data).hexdigest() != MODEL_SHA256:
        raise ValueError("smart turn model: the download does not match the pinned SHA-256; nothing was kept")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return path


if __name__ == "__main__":  # python -m bridge.smart_turn [folder]
    target = Path(sys.argv[1]) / MODEL_FILE if len(sys.argv) > 1 else None
    print(f"Smart Turn model ready: {download(target)}")
