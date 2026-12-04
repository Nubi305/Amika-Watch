"""tools/voice_gaps.py: her later segments given to the Bridge once her reply is written (old) or each as soon as it
is written (new), one whole run on the fake Ollama and a stand-in voice (a set time per sentence, audio by its length);
no models."""
from __future__ import annotations

import json
import sys
import threading
import time
from datetime import datetime
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import voice_gaps  # noqa: E402

# made up: a short first sentence, a long second, and a long last one still being written while the first plays
REPLY = ('[casual_smile]"Welcome home." [casual_shy]"I made tea and it is still warm on the stove for you." '
         '[casual_happy]"' + "Sit with me a while and tell me everything about the day you had, " * 3 + 'okay?"')


class FakeVoice:
    takes_tag = True

    def __init__(self) -> None:
        self.lock, self.asked = threading.Lock(), []

    def speak(self, text, voice="af_heart", tag=""):
        with self.lock:  # one at a time, as her voice is
            time.sleep(0.03)
            self.asked.append((text, tag))
            return np.zeros(int(voice_gaps.RATE * 0.02 * len(text)), dtype=np.float32)


def test_old_leaves_a_gap_new_does_not_and_the_bars_are_judged(fake_ollama, tmp_path):
    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    fake_ollama.delay_s = 0.02
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1",
                      clock=lambda: clock[0])
    voice = FakeVoice()
    rows = voice_gaps.run(voice, mind, clock, rounds=1)
    assert [r["way"] for r in rows] == ["old", "new"] * 3
    for r in rows:
        assert r["sentences"] == 3 and r["first_token_s"] <= r["first_sound_s"] and r["dead_s"] >= r["first_sound_s"]
    old = [r for r in rows if r["way"] == "old"]
    new = [r for r in rows if r["way"] == "new"]
    assert all(r["gap_worst_s"] > 0.2 for r in old)  # the second sentence waited for her whole reply
    assert all(r["gap_worst_s"] <= 0.1 for r in new)
    assert len(voice.asked) == 18  # each sentence made once, either way
    assert ("Welcome home.", "happy1") in voice.asked  # her tone's tag, as the Bridge sends it
    judged = voice_gaps.judge(rows)
    assert judged["new"]["talks_with_gap"] == 0 and judged["old"]["talks_with_gap"] == 3
    assert judged["bars"]["gaps"] and judged["bars"]["worst_gap"] and judged["new_minus_old"]["dead_s"] < 0
    text = voice_gaps.report({"model": "gemma3:4b", "voice": "fake", "label": "", "rows": rows,
                              "judged": judged})
    assert "| old | 3 |" in text and "| new | 3 |" in text and "Not measured" in text
    json.dumps(rows)


def test_the_watch_plays_one_after_another_and_a_late_one_leaves_a_gap():
    done = [{"done_s": 1.0, "audio_s": 0.5}, {"done_s": 1.2, "audio_s": 1.0}, {"done_s": 3.0, "audio_s": 0.5}]
    heard = voice_gaps.play(done)
    assert heard["first_sound_s"] == 1.0 and heard["gaps"] == [0.0, pytest.approx(0.5)] and heard["audio_end_s"] == 3.5
    assert voice_gaps.play([]) == {"first_sound_s": None, "gaps": [], "audio_end_s": None}


def test_the_bridges_requests_are_its_own_sentences():
    assert voice_gaps.voiced('I *really* missed you! "Did you sleep?" Okay… good. ...') == [
        "I really missed you!", "Did you sleep?", "Okay…", "good."]


def test_an_unknown_way_is_refused():
    with pytest.raises(ValueError):
        voice_gaps.one_talk(None, None, [], "Hi", "", "sometimes")


def test_old_only_gives_every_talk_as_shipped_and_no_bars(fake_ollama):
    # the fast-mind bake-off (docs/briefs/fast-mind.md): each model's gaps as her brain is shipped, no new way
    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    fake_ollama.delay_s = 0.02
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1",
                      clock=lambda: clock[0])
    rows = voice_gaps.run(FakeVoice(), mind, clock, rounds=1, ways=("old",))
    assert [r["way"] for r in rows] == ["old"] * 6
    judged = voice_gaps.judge(rows)
    assert set(judged) == {"old"} and judged["old"]["talks"] == 6 and judged["old"]["talks_with_gap"] == 6
    text = voice_gaps.report({"model": "gemma3:4b", "voice": "fake", "label": "", "rows": rows, "judged": judged})
    assert "| old | 6 |" in text and "| new |" not in text and "no bars" in text and "old in turn" not in text


def test_the_ways_argument_takes_old_or_both_only():
    with pytest.raises(SystemExit):
        voice_gaps.main(["--ways", "new"])
