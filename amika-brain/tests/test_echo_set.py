"""tools/echo_set.py: the echo set's made-up room, its cases and its judge. No model runs: Kokoro is a fake."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

import echo_set  # noqa: E402


def test_the_set_has_her_voice_alone_and_with_an_interruption_at_every_level_and_delay():
    cases = echo_set.cases()
    alone = [c for c in cases if c["them"] is None]
    them = [c for c in cases if c["them"] is not None]
    n = len(echo_set.REPLIES) * len(echo_set.ECHO_PEAKS) * len(echo_set.DELAYS_S)
    assert len(alone) == n and len(them) == n
    assert {c["voice"] for c in them} == set(echo_set.THEM) and echo_set.HER not in echo_set.THEM


def test_the_room_delays_her_voice_and_sets_its_peak():
    her = np.zeros(16_000, np.float32)
    her[100] = 1.0
    wet = echo_set.room(her, 0.25, 5_000, seed=1)
    assert abs(float(np.max(np.abs(wet))) * 32_767 - 5_000) < 1
    assert not wet[: int(0.25 * 16_000)].any()  # nothing reaches the mic before the delay
    assert int(np.argmax(np.abs(wet))) >= int(0.25 * 16_000)


def test_make_writes_each_mic_with_the_sent_reply_and_the_truth(tmp_path):
    def speak(text, name):
        t = np.arange(int(1.2 * 24_000)) / 24_000
        return (0.4 * np.sin(2 * np.pi * (180 if name == echo_set.HER else 260) * t)).astype(np.float32)

    manifest = echo_set.make(tmp_path, speak)
    case = next(c for c in manifest["cases"] if c["them"] is not None)
    mic = echo_set.wav_read(tmp_path / f"{case['name']}.wav")
    ref = echo_set.wav_read(tmp_path / f"{case['name']}-ref.wav")
    assert len(mic) == len(ref) and case["they_start_s"] == echo_set.LEAD_S + echo_set.THEY_START_S
    assert not ref[: int(echo_set.LEAD_S * 16_000)].any() and ref.any()
    assert case["her_end_s"] > case["her_start_s"] == echo_set.LEAD_S


def test_the_judge_counts_false_stops_caught_interruptions_and_stops_before_them():
    manifest = {"cases": [
        {"name": "e1", "them": None, "echo_peak": 1_500}, {"name": "e2", "them": None, "echo_peak": 12_000},
        {"name": "t1", "them": 0, "echo_peak": 1_500, "they_start_s": 1.8},
        {"name": "t2", "them": 1, "echo_peak": 12_000, "they_start_s": 1.8},
        {"name": "t3", "them": 2, "echo_peak": 5_000, "they_start_s": 1.8},
    ]}
    replay = {"versions": ["raw"], "cases": {"e1": {"raw": []}, "e2": {"raw": [1.5]}, "t1": {"raw": [3.2]},
                                             "t2": {"raw": [1.2]}, "t3": {"raw": []}}}
    got = echo_set.judge(manifest, replay)["raw"]
    assert got["false_on_echo"] == 1 and got["false_by_level"] == {"1500": 0, "5000": 0, "12000": 1}
    assert got["caught"] == 1 and got["stopped_before_them"] == 1 and got["caught_after_median_s"] == 1.4
    assert "1 of 2" in echo_set.report({"raw": got})
    json.dumps(got)
