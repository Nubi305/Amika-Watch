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
    monkeypatch.setattr(pause_set, "talks", lambda held_out=False: few)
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


# ------------------------------------------------------------------------------------------------ voice-turns
def _pcm(parts):
    """int16 PCM from (seconds, peak) parts: voice above 1500, quiet below."""
    out = []
    for seconds, peak in parts:
        a = np.zeros(int(seconds * 16_000), np.int16)
        a[::2] = peak
        out.append(a)
    return np.concatenate(out)


def test_turnend_asks_once_per_pause_at_its_fourth_quiet_slice():
    pcm = _pcm([(0.3, 50), (0.5, 9_000), (0.6, 50), (0.4, 9_000), (0.15, 50), (0.2, 9_000), (1.0, 50)])
    # quiet before any voice is never asked about; a 0.15 s gap is too short; each long pause once, at 0.2 s
    assert pause_set.pauses(pcm) == [19, 46]  # asks end at 1.0 s and 2.35 s


def test_turns_writes_smart_turns_answer_and_time_for_each_ask(tmp_path):
    pcm = _pcm([(0.5, 9_000), (0.4, 50), (0.5, 9_000), (1.0, 50)])
    (tmp_path / "t.pcm").write_bytes(pcm.astype("<i2").tobytes())
    (tmp_path / "manifest.json").write_text(json.dumps({"rate": 16_000, "chunk_s": 0.2, "talks": [{"name": "t"}]}))

    class Model:
        last_s = 0.0

        def __init__(self):
            self.lengths = []

        def probability(self, audio):
            self.lengths.append(len(audio))
            self.last_s = 0.05
            return 0.2 if len(self.lengths) == 1 else 0.99

    model = Model()
    out = pause_set.turns(tmp_path, model)
    asks = json.loads((tmp_path / "smart_turn.json").read_text())["talks"]["t"]
    assert [a["slice"] for a in asks] == [13, 31] and [a["p"] for a in asks] == [0.2, 0.99]
    assert model.lengths == [14 * 800, 32 * 800]  # the turn from its start to the asking slice's end
    assert out["calls"] == 2 and out["model_median_s"] == 0.05


def test_ears_on_the_whole_clip_count_when_nothing_was_held_and_the_cut_bar_is_judged():
    manifest = {"rate": 16_000, "chunk_s": 0.2, "talks": [
        {"name": "fin", "kind": "finished", "speech_end_s": 1.5},
        {"name": "cut", "kind": "mid", "speech_end_s": 4.6, "half_ends_s": [1.5, 4.6]}]}
    replay = {"talks": [
        # ended by meaning before any provisional start: her ears start on the whole clip when it comes
        {"name": "fin", "final_s": 2.1, "actions": [{"kind": "sendWhole", "at_s": 2.1}]},
        {"name": "cut", "final_s": 2.1, "actions": [{"kind": "sendWhole", "at_s": 2.1}]}]}
    out = pause_set.judge(manifest, replay, ahead_bar=0.744, cut_bar=0)
    rows = {r["name"]: r for r in out["rows"]}
    assert rows["fin"]["ahead_s"] == 0.6 and out["bar_ahead"] is True
    assert out["cut_as_before"] == 1 and out["bar_cut"] is False
    text = pause_set.report(out)
    assert "(bar <= 0.744 s)" in text and "(bar <= 0) | 1: missed" in text


def test_two_threshold_voice_confirms_after_a_quarter_second_holds_soft_parts_and_ignores_clicks():
    v = pause_set.voiced([0.9] * 8)
    assert v == [False] * 7 + [True]  # 8 x 32 ms = 0.256 s >= 0.25 s, as SpeechHysteresis
    assert not any(pause_set.voiced([0.9, 0.9, 0.9, 0.2]))  # a false alarm
    assert not any(pause_set.voiced([0.1, 0.95, 0.1, 0.1]))  # a click
    held = pause_set.voiced([0.9] * 8 + [0.4] * 20)  # between offset and onset: speech holds
    assert all(held[7:])
    paused = pause_set.voiced([0.9] * 8 + [0.2] * 50 + [0.4, 0.6])  # a pause never ends; onset resumes at once
    assert not any(paused[8:59]) and paused[59]
    assert not any(pause_set.voiced([float("nan")] * 10))


def test_listen_pauses_ask_once_per_pause_after_the_last_voiced_window():
    probs = [0.9] * 32 + [0.05] * 20 + [0.9] * 10 + [0.05] * 20
    # the last voiced window of the first stretch ends at 1.024 s: 0.15 s later is the end of the 37th window
    assert pause_set.listen_pauses(probs) == [36, 36 + 30]
    assert pause_set.listen_pauses(probs, ask_after=0.2)[0] == 38  # as the Swift test: 39 whole windows heard
    assert pause_set.listen_pauses([0.05] * 50) == []


def test_listen_writes_silero_and_smart_turn_answers_keyed_by_end_sample(tmp_path):
    pcm = _pcm([(1.0, 9_000), (1.0, 50)])
    (tmp_path / "t.pcm").write_bytes(pcm.astype("<i2").tobytes())
    (tmp_path / "manifest.json").write_text(json.dumps({"rate": 16_000, "chunk_s": 0.2, "talks": [{"name": "t"}]}))

    class Vad:
        def probabilities(self, x):
            return [0.9 if np.abs(x[i * 512:(i + 1) * 512]).max() > 1_500 else 0.05 for i in range(len(x) // 512)]

    class Model:
        last_s = 0.0

        def __init__(self):
            self.lengths = []

        def probability(self, audio):
            self.lengths.append(len(audio))
            self.last_s = 0.04
            return 0.99

    model = Model()
    out = pause_set.listen(tmp_path, Vad(), model)
    probs = json.loads((tmp_path / "silero.json").read_text())["talks"]["t"]
    assert len(probs) == 2 * 16_000 // 512
    # voice to the window ending 1.024 s (the 32nd holds the last loud samples): asked after 37 windows
    assert out["talks"]["t"] == [{"end": 37 * 512, "p": 0.99, "model_s": 0.04}]
    assert model.lengths == [37 * 512] and out["ask_after_s"] == 0.15
    assert json.loads((tmp_path / "smart_turn_listen.json").read_text())["calls"] == 1


def test_the_held_out_set_is_fresh_lines_in_voices_the_main_set_never_uses():
    held = pause_set.held_out_talks()
    assert len(held) >= 80
    assert sum(t["kind"] == "finished" for t in held) == 48 and sum(t["kind"] == "mid" for t in held) == 48
    voices = {t["voice"] for t in held}
    assert voices == set(pause_set.HELD_VOICES) and not voices & set(pause_set.VOICES) and "af_heart" not in voices
    main_words = {" ".join(t["halves"]) for t in pause_set.talks()}
    assert not {" ".join(t["halves"]) for t in held} & main_words
    assert {t["pause_s"] for t in held if t["kind"] == "mid"} == set(pause_set.HELD_PAUSES)
    assert min(pause_set.HELD_PAUSES) == 0.3 and max(pause_set.HELD_PAUSES) == 1.6


def test_guesses_mirror_the_watchs_half_second_pause():
    rate = pause_set.RATE
    voice = np.full(int(0.4 * rate), 9_000, dtype="<i2")
    quiet = np.zeros(int(1.0 * rate), dtype="<i2")
    pcm = np.concatenate([voice, quiet, voice, quiet])
    # voice ends at 0.4 s and 1.8 s; each pause is guessed once, 0.5 s later
    assert pause_set.guesses(pcm) == [0.9, 2.3]
    assert pause_set.guesses(np.zeros(rate, dtype="<i2")) == []


def test_heard_writes_the_words_at_each_guess(tmp_path):
    rate = pause_set.RATE
    pcm = np.concatenate([np.full(int(0.4 * rate), 9_000, dtype="<i2"), np.zeros(rate, dtype="<i2")])
    (tmp_path / "a.pcm").write_bytes(pcm.tobytes())
    (tmp_path / "manifest.json").write_text(json.dumps({"talks": [{"name": "a"}]}), encoding="utf-8")

    class Ear:
        name = "fake"
        seen: list[int] = []

        def transcribe(self, wav: bytes) -> str:
            self.seen.append(len(wav))
            return "I was going to"

    got = pause_set.heard(tmp_path, Ear())
    assert got["talks"]["a"] == [{"at_ms": 900, "heard": "I was going to"}]
    assert json.loads((tmp_path / "heard.json").read_text())["talks"]["a"][0]["at_ms"] == 900
