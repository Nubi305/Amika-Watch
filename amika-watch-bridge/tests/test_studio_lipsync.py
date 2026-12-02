"""`amika-studio lipsync`: the uLipSync vowel profile (studio/lipsync.py) on the synthetic stand-in voice, WAV files
and a fake of her voice server. The MFCC is checked against AmikaCore's own Swift output (fixture)."""
from __future__ import annotations

import io
import json
from pathlib import Path

import numpy as np
import pytest

from studio import lipsync
from studio.common import Out, StudioError
from fakes import FakeVoice, ServerHost

FIXTURE = Path(__file__).parent / "fixtures" / "studio_mfcc_swift.json"


def test_mfcc_matches_amikacore_swift():
    data = json.loads(FIXTURE.read_text())
    got = np.array([lipsync.DEFAULT_PLAN.mfcc(np.array(f, dtype=np.float64)) for f in data["frames"]])
    want = np.array(data["mfcc"])
    assert got.shape == want.shape == (7, 12)
    assert np.max(np.abs(got - want)) < 1e-6


def test_round_half_away_from_zero_like_swift():
    assert [lipsync.round_half_away(v) for v in (0.5, 1.5, 2.5, -0.5, -2.5)] == [1, 2, 3, -1, -3]


def test_synthetic_run_writes_the_profile_amikacore_decodes(tmp_path):
    s = io.StringIO()
    res = lipsync.run(tmp_path, lipsync.synthetic_voice(), Out(s), name="stand-in", source="synthetic")
    prof = json.loads(res.profile_path.read_text())
    assert set(prof) == {"name", "entries", "means", "standardDeviations"}  # LipSyncProfile's Codable keys
    assert [e["phoneme"] for e in prof["entries"]] == ["A", "I", "U", "E", "O", "N"]
    assert all(len(e["mfcc"]) == 12 for e in prof["entries"]) and len(prof["means"]) == 12
    assert all(v > 0 for v in prof["standardDeviations"])
    rep = res.report
    assert rep["schema"] == "amika-lipsync-report/1" and rep["source"] == "synthetic"
    assert rep["held_out_frames"] > 300 and rep["accuracy"] >= 0.9  # the stand-in is easy; her voice: not measured here
    again = lipsync.load_profile(res.profile_path)
    assert again.match(again.entries["O"]) == "O"


def test_standardisation_is_what_tells_close_vowels_apart():
    """Two vowels that differ only in a low-variance coefficient: raw distance cannot tell them, z-scores can."""
    rng = np.random.default_rng(0)
    base = rng.normal(0, 5, 12)
    a = base + rng.normal(0, 0.05, (200, 12))
    b = base + rng.normal(0, 0.05, (200, 12))
    b[:, 11] += 0.4
    a[:, 0] += rng.normal(0, 8, 200)  # loud, irrelevant variation in coefficient 0
    b[:, 0] += rng.normal(0, 8, 200)
    frames = {"A": a, "I": b}
    z = lipsync.Profile.calibrate("z", frames, standardize=True)
    raw = lipsync.Profile.calibrate("raw", frames, standardize=False)
    acc = lambda p: np.mean([p.match(f) == "A" for f in a] + [p.match(f) == "I" for f in b])  # noqa: E731
    assert acc(z) > 0.9 and acc(z) > acc(raw)


def test_files_source_reads_held_vowel_recordings(tmp_path):
    speak = lipsync.synthetic_voice(seed=3)
    for p, lines in lipsync.VOWEL_LINES.items():
        for i, line in enumerate(lines):
            name = f"{p.lower()}.wav" if i == 0 else f"{p.lower()}_{i + 1}.wav"
            (tmp_path / "in" / name).parent.mkdir(exist_ok=True)
            (tmp_path / "in" / name).write_bytes(lipsync.wav_from_pcm(speak(line)))
    fspeak, found = lipsync.files_voice(tmp_path / "in")
    assert found["A"] == ["a.wav", "a_2.wav"]
    res = lipsync.run(tmp_path / "out", fspeak, Out(io.StringIO()), name="x", lines=found, source="files")
    assert res.report["accuracy"] >= 0.9


def test_missing_vowels_are_a_clear_error(tmp_path):
    (tmp_path / "a.wav").write_bytes(lipsync.wav_from_pcm(lipsync.synthetic_voice()("ああああああ。")))
    speak, found = lipsync.files_voice(tmp_path)
    with pytest.raises(StudioError, match="I, U, E, O"):
        lipsync.run(tmp_path / "out", speak, Out(io.StringIO()), name="x", lines=found, source="files")
    with pytest.raises(StudioError, match="No vowel recordings"):
        lipsync.files_voice(tmp_path / "empty")


def test_silent_lines_are_left_out(tmp_path):
    synth = lipsync.synthetic_voice()

    def speak(line):
        return bytes(48000) if line == "ああああああ。" else synth(line)

    s = io.StringIO()
    res = lipsync.run(tmp_path, speak, Out(s), name="x", source="synthetic")
    assert "left out" in s.getvalue() and res.report["lines_per_phoneme"]["A"] == 1


def test_voice_server_source_speaks_each_line_through_her_voice_server():
    host = ServerHost()
    voice = FakeVoice()
    try:
        url = host.start(voice.app, before_stop=voice.drop_everyone)
        speak = lipsync.voice_server_voice(url, "MekaHime_Amika", timeout_s=10)
        pcm = speak("ああああああ。")
        assert len(pcm) > 0 and len(pcm) % 2 == 0
        req = voice.requests[-1]
        assert req["text"] == "【neutral1】.ああああああ。" and req["character_id"] == "MekaHime_Amika"
        assert req["audio_format"] == "wav"
        voice.fail = True
        with pytest.raises(StudioError, match="could not say"):
            speak("いいいいいい。")
    finally:
        host.close()


def test_voice_server_down_is_a_clear_error():
    from fakes.host import free_port

    speak = lipsync.voice_server_voice(f"http://127.0.0.1:{free_port()}", "MekaHime_Amika", timeout_s=2)
    with pytest.raises(StudioError, match="not reachable"):
        speak("ああああああ。")
