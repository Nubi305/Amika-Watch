"""tools/pause_set.py: the pause set's Talks, the truth it records, and the judge's bars. No models: a tone stands in
for Kokoro and the replay is written by hand."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))

import pause_set  # noqa: E402


def tone(text: str, _voice: str) -> np.ndarray:
    seconds = 0.08 * len(text.split()) + 0.3
    t = np.arange(int(seconds * 24_000)) / 24_000
    return np.concatenate([0.4 * np.sin(2 * np.pi * 220 * t), np.zeros(4_800)]).astype(np.float32)  # a quiet tail


def test_the_set_has_at_least_100_finished_and_100_mid_thought_talks_with_pauses_of_04_to_14_s():
    talks = pause_set.talks()
    finished = [t for t in talks if t["kind"] == "finished"]
    mid = [t for t in talks if t["kind"] == "mid"]
    assert len(finished) >= 100 and len(mid) >= 100
    assert {t["pause_s"] for t in mid} == set(pause_set.MID_PAUSES) and min(pause_set.MID_PAUSES) == 0.4
    assert max(pause_set.MID_PAUSES) == 1.4 and len({t["voice"] for t in talks}) >= 4
    assert len({t["name"] for t in talks}) == len(talks)


def test_a_talk_is_noise_speech_pause_speech_noise_and_its_truth_is_where_he_stops(tmp_path):
    halves = [pause_set.to_16k(tone("I was thinking", "")), pause_set.to_16k(tone("maybe we could", ""))]
    pcm, end, ends = pause_set.build(halves, 0.8, 700, seed=1)
    assert len(ends) == 2 and abs((ends[1] - ends[0]) - (0.8 + pause_set.speech_end(halves[1]))) < 0.05
    assert end == ends[1]
    rate = pause_set.RATE
    after = pcm[int((end + 0.05) * rate):]
    assert 0 < int(np.max(np.abs(after.astype(np.int32)))) <= 1_000  # room noise only, under VoiceActivity's 1500
    assert int(np.max(np.abs(pcm[int((end - 0.2) * rate):int(end * rate)].astype(np.int32)))) > 1_500
    assert abs(len(pcm) / rate - (pause_set.LEAD_S + end - pause_set.LEAD_S + pause_set.TAIL_S)) < 0.1


def test_make_writes_every_clip_and_the_manifest(tmp_path, monkeypatch):
    every = pause_set.talks()
    few = every[:2] + [t for t in every if t["kind"] == "mid"][:2]
    monkeypatch.setattr(pause_set, "talks", lambda: few)
    got = pause_set.make(tmp_path, speak=tone)
    manifest = json.loads((tmp_path / "manifest.json").read_text())
    assert manifest == got and len(manifest["talks"]) == 4 and manifest["rate"] == 16_000
    for talk in manifest["talks"]:
        assert (tmp_path / f"{talk['name']}.pcm").stat().st_size == int(round(talk["seconds"] * 16_000)) * 2
        assert talk["speech_end_s"] > pause_set.LEAD_S


MANIFEST = {"rate": 16_000, "chunk_s": 0.2, "talks": [
    {"name": "fin", "kind": "finished", "speech_end_s": 1.5},
    {"name": "mid", "kind": "mid", "speech_end_s": 3.0},
    {"name": "bad", "kind": "mid", "speech_end_s": 3.0},
    {"name": "cut", "kind": "mid", "speech_end_s": 4.6, "half_ends_s": [1.5, 4.6]}]}
REPLAY = {"talks": [
    {"name": "fin", "final_s": 3.3, "actions": [{"kind": "start", "attempt": 1, "chunks": 11, "at_s": 2.2},
                                               {"kind": "confirm", "attempt": 1, "at_s": 3.3}]},
    {"name": "mid", "final_s": 4.8, "actions": [{"kind": "start", "attempt": 1, "chunks": 8, "at_s": 1.6},
                                               {"kind": "drop", "attempt": 1, "at_s": 2.0},
                                               {"kind": "start", "attempt": 2, "chunks": 18, "at_s": 3.6},
                                               {"kind": "confirm", "attempt": 2, "at_s": 4.8}]},
    # a broken logic: it confirmed the first half while he had more to say
    {"name": "bad", "final_s": 4.8, "actions": [{"kind": "start", "attempt": 1, "chunks": 8, "at_s": 1.6},
                                               {"kind": "confirm", "attempt": 1, "at_s": 4.8}]},
    # the Watch's own 1.5 s end came inside his 1.5 s pause: today's rule cut him off, and listen-ahead held all of it
    {"name": "cut", "final_s": 3.3, "actions": [{"kind": "start", "attempt": 1, "chunks": 10, "at_s": 2.0},
                                               {"kind": "confirm", "attempt": 1, "at_s": 3.3}]}]}


def test_the_judge_measures_from_his_last_word_and_counts_a_voice_that_would_start_over_him():
    out = pause_set.judge(MANIFEST, REPLAY)
    rows = {r["name"]: r for r in out["rows"]}
    assert rows["fin"]["ahead_s"] == 0.7 and rows["fin"]["before_s"] == 1.8
    assert rows["mid"]["drops"] == 1 and rows["mid"]["starts"] == 2 and not rows["mid"]["early"]
    assert rows["bad"]["early"] and not rows["bad"]["cut_as_before"]
    assert rows["cut"]["cut_as_before"] and not rows["cut"]["early"]
    assert out["early"] == 1 and out["cut_as_before"] == 1 and out["bar_early"] is False and out["bar_ahead"] is True
    assert out["drops_per_100"] == 25.0
    assert "not measured" in pause_set.report(out)


def test_with_her_ears_the_provisional_clip_is_heard_like_the_whole_one_and_dropped_clips_are_timed():
    class Ear:
        def __init__(self):
            self.lengths = []

        def transcribe(self, wav: bytes) -> str:
            self.lengths.append(len(wav))
            return "What time is it?" if len(wav) > 20_000 else "What"

    ear = Ear()
    out = pause_set.judge(MANIFEST, REPLAY, ear, lambda name: b"\x00\x00" * 16_000 * 5)
    rows = {r["name"]: r for r in out["rows"]}
    assert rows["fin"]["same_words"] is True and rows["mid"]["wasted_ears_s"] >= 0
    assert out["compared"] == 4 and out["same_words"] == 4
