"""amika_brain/smart_turn.py: Smart Turn v3.2's input, as Whisper's extractor makes it, and the pinned file. No model
is downloaded: a fake ONNX session stands in."""
from __future__ import annotations

import numpy as np

from amika_brain import smart_turn


def test_the_window_keeps_the_last_8_s_with_zeros_in_front():
    short = np.ones(16_000, np.float32)
    w = smart_turn.window(short)
    assert len(w) == 128_000 and not w[:-16_000].any() and w[-16_000:].all()
    long = np.arange(200_000, dtype=np.float32)
    assert (smart_turn.window(long) == long[-128_000:]).all()


def test_features_are_80_by_800_and_floored_8_below_the_peak():
    t = np.arange(3 * 16_000) / 16_000
    f = smart_turn.features((0.3 * np.sin(2 * np.pi * 220 * t)).astype(np.float32))
    assert f.shape == (1, 80, 800) and f.dtype == np.float32
    assert abs(f.max() - f.min() - 2.0) < 1e-5  # (x + 4) / 4 of an 8-wide range
    # the zeros in front are flat; the tone's frames are not
    assert np.ptp(f[0, :, 10:300]) < 1e-6 and np.ptp(f[0, :, 600:]) > 0.5


def test_the_mel_filters_cover_0_to_8_khz_with_slaney_area():
    filters = smart_turn.mel_filters()
    assert filters.shape == (201, 80) and (filters >= 0).all()
    assert (filters.sum(axis=0) > 0).all()  # every band has bins
    # Slaney: equal area, so each band's weights times the bin width (40 Hz) sum to about 1 for the wide bands
    assert abs(float(filters[:, 79].sum()) * 40 - 1.0) < 0.1


def test_smartturn_reads_the_sessions_probability_and_times_it():
    class Session:
        def run(self, _outputs, feeds):
            assert feeds["input_features"].shape == (1, 80, 800)
            return [np.array([[0.93]], np.float32)]

    model = smart_turn.SmartTurn(session=Session())
    assert abs(model.probability(np.zeros(8_000, np.float32)) - 0.93) < 1e-6 and model.last_s >= 0
    assert model.done(np.zeros(8_000, np.float32)) is True


def test_the_pin_is_bsd_2_and_names_one_revision_and_hash():
    assert smart_turn.LICENCE == "BSD-2-Clause" and len(smart_turn.REV) == 40 and len(smart_turn.SHA256) == 64
    assert smart_turn.FILE.startswith("smart-turn-v3.2") and smart_turn.SIZE == 8_679_182


def test_silero_reads_whole_windows_with_64_samples_of_context_and_carries_its_state():
    from amika_brain import silero

    class Session:
        def __init__(self):
            self.feeds = []

        def run(self, _outputs, feeds):
            self.feeds.append({k: np.array(v, copy=True) for k, v in feeds.items()})
            return [np.array([[0.7]], np.float32), feeds["state"] + 1]

    session = Session()
    pcm = (np.arange(512 * 2 + 100) % 1000).astype(np.int16)
    got = silero.Silero(session=session).probabilities(pcm)
    assert got == [0.699999988079071, 0.699999988079071]  # the part window at the end is left out
    first, second = session.feeds
    assert first["input"].shape == (1, 576) and not first["input"][0, :64].any()
    assert np.allclose(second["input"][0, :64], pcm[448:512] / 32_768)
    assert (second["state"] == 1).all() and int(first["sr"]) == 16_000
    assert silero.LICENCE == "MIT" and len(silero.SHA256) == 64
