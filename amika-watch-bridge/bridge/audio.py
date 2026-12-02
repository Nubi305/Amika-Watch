"""Audio helpers (spec 18.8).

Format everywhere on the Watch side: 24 kHz, mono, signed 16-bit little-endian PCM.

Library for decoding and resampling her voice: numpy + scipy (`scipy.io.wavfile`, `scipy.signal.resample_poly`,
a polyphase filter), both free and pinned in requirements.txt.
"""
from __future__ import annotations

import io
import math
import struct
from math import gcd

SAMPLE_RATE = 24_000
SILENCE_MAX_LEAD_S = 1.0  # spec 18.8: no more than 1 s of silence before she speaks
SILENCE_KEEP_S = 0.1  # what is left of a longer lead-in, so her first sound is not clipped


def tone_pcm16(freq_hz: float = 440.0, seconds: float = 0.4, rate: int = SAMPLE_RATE, volume: float = 0.3) -> bytes:
    """A short sine tone with 10 ms fades: the mock Bridge's "voice", so playback on the Watch can be tested."""
    count = int(rate * seconds)
    fade = max(1, int(rate * 0.01))
    samples = []
    for i in range(count):
        gain = min(1.0, i / fade, (count - 1 - i) / fade)
        samples.append(int(32767 * volume * gain * math.sin(2 * math.pi * freq_hz * i / rate)))
    return struct.pack(f"<{count}h", *samples)


def wav_wrap(pcm: bytes | bytearray, rate: int = SAMPLE_RATE, channels: int = 1) -> bytearray:
    """A 44-byte RIFF/WAVE header in front of 16-bit PCM (for OpenAmika's speech-to-text, which reads files).
    Returns a bytearray so the caller can wipe it after use."""
    data_len = len(pcm)
    header = struct.pack("<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + data_len, b"WAVE", b"fmt ", 16, 1, channels, rate,
                         rate * channels * 2, channels * 2, 16, b"data", data_len)
    out = bytearray(header)
    out += pcm
    return out


class AudioError(ValueError):
    """Audio that is not a readable WAV file."""


def load_dsp() -> None:
    """Imports numpy and scipy now. Live mode calls this at startup: imported on first use, scipy held up the event
    loop for the first reply (about 0.9 s in a smoke run on this build container)."""
    import numpy  # noqa: F401
    import scipy.io.wavfile  # noqa: F401
    import scipy.signal  # noqa: F401


def decode_wav(data: bytes):
    """(samples as float32 in [-1, 1], shape (frames, channels), sample rate). Integer and float WAVs."""
    import numpy as np
    from scipy.io import wavfile

    try:
        rate, samples = wavfile.read(io.BytesIO(data))
    except Exception as exc:  # scipy raises ValueError / struct.error / EOFError on bad input
        raise AudioError("not a readable WAV file") from exc
    samples = np.asarray(samples)
    if samples.ndim == 1:
        samples = samples[:, None]
    if samples.dtype == np.uint8:
        floats = (samples.astype(np.float32) - 128.0) / 128.0
    elif np.issubdtype(samples.dtype, np.integer):
        floats = samples.astype(np.float32) / float(-np.iinfo(samples.dtype).min)
    else:
        floats = samples.astype(np.float32)
    if rate <= 0 or floats.shape[0] == 0:
        raise AudioError("empty WAV file")
    return floats, int(rate)


def wav_to_pcm16_24k_mono(data: bytes) -> bytes:
    """Any WAV (rate, channels, sample width) -> 24 kHz mono 16-bit PCM. Spec 18.8: her voice server may answer
    44.1 kHz stereo; the Watch plays 24 kHz mono, and anything else would play at the wrong speed."""
    import numpy as np
    from scipy.signal import resample_poly

    floats, rate = decode_wav(data)
    mono = floats.mean(axis=1, dtype=np.float64)
    if rate != SAMPLE_RATE:
        divisor = gcd(rate, SAMPLE_RATE)
        mono = resample_poly(mono, SAMPLE_RATE // divisor, rate // divisor)
    return (np.clip(mono, -1.0, 1.0) * 32767.0).round().astype("<i2").tobytes()


def leading_silence_s(pcm: bytes, rate: int = SAMPLE_RATE, frame_ms: int = 10, floor_dbfs: float = -60.0,
                      below_peak_db: float = 40.0) -> float:
    """Seconds of silence before the first sound. A 10 ms frame is silent when its RMS is under -60 dBFS or more
    than 40 dB under the loudest frame. All-silent audio counts as all lead-in."""
    import numpy as np

    samples = np.frombuffer(bytes(pcm), dtype="<i2").astype(np.float64) / 32768.0
    frame = max(1, rate * frame_ms // 1000)
    usable = len(samples) // frame * frame
    if usable == 0:
        return len(samples) / rate
    rms = np.sqrt(np.mean(samples[:usable].reshape(-1, frame) ** 2, axis=1))
    peak = float(rms.max())
    threshold = max(10 ** (floor_dbfs / 20), peak * 10 ** (-below_peak_db / 20))
    loud = np.nonzero(rms >= threshold)[0] if peak > 0 else []
    if len(loud) == 0:
        return len(samples) / rate
    return int(loud[0]) * frame / rate


def trim_leading_silence(pcm: bytes, rate: int = SAMPLE_RATE, max_lead_s: float = SILENCE_MAX_LEAD_S,
                         keep_s: float = SILENCE_KEEP_S) -> bytes:
    """Spec 18.8: a lead-in of silence longer than `max_lead_s` is cut down to `keep_s`; a shorter one stays."""
    lead = leading_silence_s(pcm, rate)
    if lead <= max_lead_s:
        return bytes(pcm)
    cut = int(round((lead - keep_s) * rate)) * 2
    return bytes(pcm[cut:])
