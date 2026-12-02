"""Spec 18.8: WAV wrapping for speech-to-text, resampling her voice to 24 kHz mono, trimming lead-in silence."""
import io
import wave

import numpy as np
import pytest

from bridge.audio import (SAMPLE_RATE, AudioError, decode_wav, leading_silence_s, trim_leading_silence, wav_to_pcm16_24k_mono,
                          wav_wrap)
from fakes.voice import tone_wav


def freq_by_zero_crossings(samples: np.ndarray, rate: int) -> float:
    signs = np.signbit(samples)
    crossings = np.count_nonzero(signs[1:] != signs[:-1])
    return crossings / 2 / (len(samples) / rate)


def freq_by_fft(samples: np.ndarray, rate: int) -> float:
    spectrum = np.abs(np.fft.rfft(samples * np.hanning(len(samples))))
    return float(np.fft.rfftfreq(len(samples), 1 / rate)[np.argmax(spectrum)])


def pcm16(data: bytes) -> np.ndarray:
    return np.frombuffer(data, dtype="<i2").astype(np.float64)


def test_wav_wrap_is_a_24k_mono_16bit_wav_around_the_same_bytes():
    pcm = (np.arange(4800, dtype="<i2") * 7).tobytes()
    wrapped = wav_wrap(pcm)
    assert isinstance(wrapped, bytearray) and len(wrapped) == 44 + len(pcm)
    with wave.open(io.BytesIO(bytes(wrapped))) as wav:
        assert (wav.getframerate(), wav.getnchannels(), wav.getsampwidth(), wav.getnframes()) == (24_000, 1, 2, 4800)
        assert wav.readframes(4800) == pcm


@pytest.mark.parametrize("rate, channels", [(44_100, 2), (32_000, 1), (48_000, 2), (22_050, 1), (24_000, 1)])
def test_resampled_to_24k_mono_keeps_length_and_pitch(rate, channels):
    out = pcm16(wav_to_pcm16_24k_mono(tone_wav(1.0, rate=rate, channels=channels, freq=440.0)))
    assert abs(len(out) - SAMPLE_RATE) <= 1  # 1 s stays 1 s at 24 kHz
    middle = out[1200:-1200]  # leave out the filter's edges
    assert abs(freq_by_zero_crossings(middle, SAMPLE_RATE) - 440) / 440 < 0.02
    assert abs(freq_by_fft(middle, SAMPLE_RATE) - 440) / 440 < 0.02
    assert 0.45 < np.max(np.abs(middle)) / 32767 < 0.55  # amplitude 0.5 in, about 0.5 out


def test_stereo_is_averaged_to_mono():
    left_only = np.zeros((44_100, 2), dtype="<i2")
    left_only[:, 0] = 20_000
    out = io.BytesIO()
    with wave.open(out, "wb") as wav:
        wav.setnchannels(2)
        wav.setsampwidth(2)
        wav.setframerate(44_100)
        wav.writeframes(left_only.tobytes())
    mono = pcm16(wav_to_pcm16_24k_mono(out.getvalue()))
    assert abs(np.median(mono) - 10_000) < 2


def test_8bit_and_float_wavs_decode_to_the_same_scale():
    from scipy.io import wavfile

    for data in (np.full(100, 192, dtype=np.uint8), np.full(100, 0.5, dtype=np.float32)):
        buffer = io.BytesIO()
        wavfile.write(buffer, 16_000, data)
        floats, rate = decode_wav(buffer.getvalue())
        assert rate == 16_000 and floats.shape == (100, 1) and abs(float(floats.mean()) - 0.5) < 0.01


def test_not_a_wav_is_refused():
    with pytest.raises(AudioError):
        wav_to_pcm16_24k_mono(b"OggS not a wav")
    with pytest.raises(AudioError):
        decode_wav(bytes(wav_wrap(b"")))


def silence_then_tone(silence_s: float, tone_s: float = 0.5, noise_dbfs: float | None = None) -> bytes:
    lead = np.zeros(int(SAMPLE_RATE * silence_s))
    if noise_dbfs is not None:
        lead = np.random.default_rng(1).normal(0, 10 ** (noise_dbfs / 20), len(lead))
    t = np.arange(int(SAMPLE_RATE * tone_s)) / SAMPLE_RATE
    signal = np.concatenate([lead, 0.5 * np.sin(2 * np.pi * 440 * t)])
    return (signal * 32767).astype("<i2").tobytes()


def test_long_lead_in_silence_is_cut_to_a_tenth_of_a_second():
    pcm = silence_then_tone(1.5)
    assert abs(leading_silence_s(pcm) - 1.5) <= 0.01
    trimmed = trim_leading_silence(pcm)
    assert abs(leading_silence_s(trimmed) - 0.1) <= 0.01
    assert abs(len(trimmed) - len(pcm) + 1.4 * SAMPLE_RATE * 2) <= 2 * 2
    assert trimmed[-1000:] == pcm[-1000:]


def test_a_short_lead_in_is_left_alone():
    pcm = silence_then_tone(0.5)
    assert trim_leading_silence(pcm) == pcm


def test_a_quiet_noise_floor_counts_as_silence():
    pcm = silence_then_tone(2.0, noise_dbfs=-70)
    assert abs(leading_silence_s(trim_leading_silence(pcm)) - 0.1) <= 0.01


def test_all_silence_is_shortened_too():
    pcm = bytes(SAMPLE_RATE * 2 * 3)
    assert len(trim_leading_silence(pcm)) == int(0.1 * SAMPLE_RATE) * 2
