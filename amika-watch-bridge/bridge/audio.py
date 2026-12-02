"""Audio helpers (spec 18.8). M1 holds what the mock needs; resampling, silence trim and chunking come in M4.

Format everywhere on the Watch side: 24 kHz, mono, signed 16-bit little-endian PCM.
"""
from __future__ import annotations

import math
import struct

SAMPLE_RATE = 24_000


def tone_pcm16(freq_hz: float = 440.0, seconds: float = 0.4, rate: int = SAMPLE_RATE, volume: float = 0.3) -> bytes:
    """A short sine tone with 10 ms fades: the mock Bridge's "voice", so playback on the Watch can be tested."""
    count = int(rate * seconds)
    fade = max(1, int(rate * 0.01))
    samples = []
    for i in range(count):
        gain = min(1.0, i / fade, (count - 1 - i) / fade)
        samples.append(int(32767 * volume * gain * math.sin(2 * math.pi * freq_hz * i / rate)))
    return struct.pack(f"<{count}h", *samples)
