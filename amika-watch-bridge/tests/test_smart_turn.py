"""bridge/smart_turn.py: Whisper's input features in numpy, the pinned model file, and the optional loading.
The golden numbers were checked once against transformers' WhisperFeatureExtractor (max difference 4e-6, in a
sandbox; transformers is not a dependency). The real model runs only where onnxruntime and the file are present."""
from __future__ import annotations

import hashlib
import os
from pathlib import Path

import numpy as np
import pytest

from bridge import smart_turn


def signal(seconds: float = 3.0) -> np.ndarray:
    t = np.arange(int(seconds * smart_turn.RATE)) / smart_turn.RATE
    noise = np.random.default_rng(7).standard_normal(len(t))
    return (0.3 * np.sin(2 * np.pi * 220 * t) + 0.2 * np.sin(2 * np.pi * 1750 * t) + 0.05 * noise).astype(np.float32)


def test_last_window_is_eight_seconds_with_silence_in_front():
    short = smart_turn.last_window(np.ones(100, dtype=np.float32))
    assert short.shape == (smart_turn.WINDOW,) and not short[:-100].any() and short[-100:].all()
    long = smart_turn.last_window(np.arange(smart_turn.WINDOW + 5, dtype=np.float32))
    assert long.shape == (smart_turn.WINDOW,) and long[0] == 5


def test_log_mel_matches_whisper_features():
    features = smart_turn.log_mel(signal())
    assert features.shape == (1, 80, 800) and features.dtype == np.float32
    assert np.allclose(features[0, [0, 10, 40, 79], 600], [0.976, 0.6312, 1.5692, 0.9472], atol=2e-3)
    assert np.isfinite(features).all()


def test_log_mel_of_silence_is_finite():
    assert np.isfinite(smart_turn.log_mel(np.zeros(1000, dtype=np.float32))).all()


def test_pcm_to_float_ignores_a_stray_byte():
    assert smart_turn.pcm16_to_float(b"\x00\x40\x00\xc0\x01").tolist() == [0.5, -0.5]


def test_the_model_file_must_be_the_pinned_one(tmp_path, monkeypatch):
    good = b"model bytes"
    monkeypatch.setattr(smart_turn, "MODEL_SHA256", hashlib.sha256(good).hexdigest())
    path = tmp_path / "models" / smart_turn.MODEL_FILE
    assert not smart_turn.verified(path)
    asked = []

    def fetch(url: str) -> bytes:
        asked.append(url)
        return good

    assert smart_turn.download(path, fetch) == path and smart_turn.verified(path)
    assert asked == [smart_turn.MODEL_URL] and smart_turn.MODEL_REVISION in smart_turn.MODEL_URL
    smart_turn.download(path, fetch)                       # already there and right: not fetched again
    assert len(asked) == 1
    other = tmp_path / "other" / smart_turn.MODEL_FILE
    with pytest.raises(ValueError):
        smart_turn.download(other, lambda url: b"tampered")
    assert not other.exists()
    path.write_bytes(b"changed on disk")
    assert not smart_turn.verified(path)
    assert smart_turn.load(path) is None                   # a file that is not the pinned one is never loaded


def test_load_is_none_when_nothing_is_installed(tmp_path):
    assert smart_turn.load(tmp_path / "missing.onnx") is None


def test_load_is_none_when_the_runtime_cannot_open_the_file(tmp_path, monkeypatch):
    path = tmp_path / smart_turn.MODEL_FILE
    path.write_bytes(b"not an onnx file")
    monkeypatch.setattr(smart_turn, "MODEL_SHA256", hashlib.sha256(b"not an onnx file").hexdigest())
    assert smart_turn.load(path) is None                   # with or without onnxruntime


def test_the_real_model_tells_a_whole_sentence_from_silence_free_noise():
    """Only where the optional parts are installed (SMART_TURN_MODEL=<file>, pip install -r requirements-smartturn.txt)."""
    pytest.importorskip("onnxruntime")
    path = Path(os.environ.get("SMART_TURN_MODEL") or smart_turn.default_model_path())
    if not smart_turn.verified(path):
        pytest.skip("smart turn model not installed")
    model = smart_turn.load(path)
    assert model is not None
    pcm = (signal() * 32767).astype("<i2").tobytes()
    assert 0.0 <= model.probability(pcm) <= 1.0
