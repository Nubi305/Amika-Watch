"""Smart Turn v3.2 on Linux: does the speaker sound done, from the audio alone (docs/briefs/voice-turns.md item 1).

pipecat-ai's Smart Turn v3.2 (BSD-2-Clause, https://github.com/pipecat-ai/smart-turn), the pinned CPU ONNX build from
Hugging Face, through ONNX Runtime. Only the idea of its input is taken from its `inference.py` (no code copied): the
turn's last 8 s of 16 kHz audio, zeros in front when shorter, scaled to zero mean and unit variance, then Whisper's
80-bin log-mel (25 ms Hann window, 10 ms hop, Slaney mel scale, log10 floored 8 below the peak, (x + 4) / 4). The
features here are written in NumPy so no `transformers` is needed; they were checked against transformers 4.57.1's
WhisperFeatureExtractor on made-up audio (tests hold the shape and the steps). Output: P(the turn is complete).

Used by tools/pause_set.py (`turns`) to judge end of turn by meaning on the pause set. The app's own runtime is not
this file. Never the user's voice: the pause set is Kokoro's stock voices.
"""
from __future__ import annotations

import hashlib
import time
from typing import Optional

import numpy as np

REPO, REV = "pipecat-ai/smart-turn-v3", "f766f81d3cfdf7737ac64aad813d91bbfd56bf93"
FILE = "smart-turn-v3.2-cpu.onnx"  # int8, 8.7 MB: the build pipecat runs on CPU
SHA256 = "2bb026316b14a660486a75b1733cd3fbab8c2fd0314dc9af7be49f8cca967e4f"
SIZE = 8_679_182
LICENCE = "BSD-2-Clause"

RATE = 16_000
WINDOW_S = 8
N_FFT, HOP, MELS = 400, 160, 80
DONE_ABOVE = 0.5  # pipecat's own threshold: above it the turn is complete


def _hz_to_mel(f: np.ndarray) -> np.ndarray:
    """Slaney's mel scale: linear below 1 kHz, logarithmic above."""
    f = np.asarray(f, dtype=np.float64)
    mel = 3.0 * f / 200.0
    log_part = 15.0 + 27.0 * np.log(np.maximum(f, 1e-10) / 1000.0) / np.log(6.4)
    return np.where(f >= 1000.0, log_part, mel)


def _mel_to_hz(m: np.ndarray) -> np.ndarray:
    m = np.asarray(m, dtype=np.float64)
    hz = 200.0 * m / 3.0
    log_part = 1000.0 * np.exp(np.log(6.4) * (m - 15.0) / 27.0)
    return np.where(m >= 15.0, log_part, hz)


def mel_filters() -> np.ndarray:
    """(N_FFT // 2 + 1, MELS) triangular filters, Slaney-normalised (equal area), 0 to 8 kHz."""
    bins = np.linspace(0, RATE / 2, N_FFT // 2 + 1)
    edges = _mel_to_hz(np.linspace(_hz_to_mel(0.0), _hz_to_mel(RATE / 2), MELS + 2))
    widths = np.diff(edges)
    slopes = edges[None, :] - bins[:, None]
    down = -slopes[:, :-2] / widths[:-1]
    up = slopes[:, 2:] / widths[1:]
    filters = np.maximum(0.0, np.minimum(down, up))
    filters *= (2.0 / (edges[2:MELS + 2] - edges[:MELS]))[None, :]
    return filters


_FILTERS = mel_filters()
_WINDOW = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(N_FFT) / N_FFT)  # periodic Hann


def window(audio: np.ndarray) -> np.ndarray:
    """The turn's last 8 s, zeros in front when shorter (the audio at the end, as Smart Turn was trained)."""
    audio = np.asarray(audio, dtype=np.float32)
    keep = WINDOW_S * RATE
    if len(audio) >= keep:
        return audio[-keep:]
    return np.concatenate([np.zeros(keep - len(audio), np.float32), audio])


def features(audio: np.ndarray) -> np.ndarray:
    """(1, 80, 800) float32 log-mel of `window(audio)`, as Whisper's extractor with do_normalize."""
    x = window(audio).astype(np.float64)
    x = (x - x.mean()) / np.sqrt(x.var() + 1e-7)
    padded = np.pad(x, (N_FFT // 2, N_FFT // 2), mode="reflect")
    frames = 1 + (len(padded) - N_FFT) // HOP
    idx = np.arange(N_FFT)[None, :] + HOP * np.arange(frames)[:, None]
    spec = np.abs(np.fft.rfft(padded[idx] * _WINDOW, n=N_FFT)) ** 2  # (frames, 201)
    mel = np.maximum(spec @ _FILTERS, 1e-10)
    log = np.log10(mel).T[:, :-1]  # (80, 800): the last frame is dropped, as Whisper does
    log = np.maximum(log, log.max() - 8.0)
    return ((log + 4.0) / 4.0).astype(np.float32)[None]


def model_path(local_only: bool = False) -> str:
    """The pinned file from Hugging Face, refused unless its SHA-256 is `SHA256`."""
    from huggingface_hub import hf_hub_download

    path = hf_hub_download(REPO, FILE, revision=REV, local_files_only=local_only)
    with open(path, "rb") as f:
        got = hashlib.sha256(f.read()).hexdigest()
    if got != SHA256:
        raise ValueError(f"{FILE}: sha256 {got}, pinned {SHA256}")
    return path


class SmartTurn:
    """`probability(audio)`: P(complete) for 16 kHz float audio in -1...1. `last_s`: the model's time for the last call
    (features and ONNX Runtime, one thread, as pipecat runs it)."""

    def __init__(self, path: Optional[str] = None, session=None):
        if session is None:
            import onnxruntime as ort

            options = ort.SessionOptions()
            options.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
            options.inter_op_num_threads = 1
            options.intra_op_num_threads = 1
            options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
            session = ort.InferenceSession(path or model_path(), sess_options=options,
                                           providers=["CPUExecutionProvider"])
        self.session = session
        self.last_s = 0.0

    def probability(self, audio: np.ndarray) -> float:
        began = time.perf_counter()
        out = self.session.run(None, {"input_features": features(audio)})
        self.last_s = time.perf_counter() - began
        return float(np.asarray(out[0]).reshape(-1)[0])

    def done(self, audio: np.ndarray) -> bool:
        return self.probability(audio) > DONE_ABOVE
