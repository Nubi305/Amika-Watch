"""tools/first_sound.py: when her first sentence is handed to her voice, three ways, and one whole run (fakes)."""
from __future__ import annotations

import io
import json
import sys
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import first_sound  # noqa: E402

REPLY = '[casual_smile]"Welcome home. Long day? " [casual_shy]"I made tea."'


def handed(how: str, reply: str = REPLY, step: int = 3) -> tuple[int, str]:
    """(characters written when the first sentence was handed over, that sentence)."""
    release = first_sound.Release(how)
    for end in range(step, len(reply) + step, step):
        got = release.feed(reply[end - step:end])
        if got:
            return min(end, len(reply)), got
    return len(reply), release.finish() or ""


def test_each_way_hands_over_the_same_first_sentence_and_the_sooner_ones_sooner():
    seg, quote, sentence = handed("segment"), handed("quote"), handed("sentence")
    assert seg[1] == quote[1] == sentence[1] == "Welcome home."
    assert sentence[0] < quote[0] < seg[0]
    assert REPLY[:sentence[0]].endswith("home. ") or REPLY[:sentence[0]].endswith("home. L")
    assert seg[0] >= REPLY.index("[casual_shy]") + 3  # as shipped: only once the next tag has started


def test_a_one_segment_reply_waits_for_the_end_as_shipped_but_not_the_other_ways():
    one = '[casual_happy]"Hi there. Good to see you."'
    assert handed("segment", one) == (len(one), "Hi there.")
    assert handed("quote", one)[0] == len(one) and handed("sentence", one)[0] < len(one) - 10


def test_no_sentence_end_inside_the_quotes_means_the_whole_quote_and_an_untagged_reply_waits_for_the_end():
    assert handed("sentence", '[casual_happy]"Hey you" [casual_shy]"More."')[1] == "Hey you"
    assert handed("sentence", "Just plain words. No tags.") == (len("Just plain words. No tags."), "Just plain words.")
    try:
        first_sound.Release("whole")
    except ValueError:
        pass
    else:
        raise AssertionError("an unknown way is refused")


class FakeEar:
    def transcribe(self, wav: bytes) -> str:
        return "Hey, I'm home."


class FakeVoice:
    def speak(self, text: str) -> np.ndarray:
        return np.zeros(2_400 * max(1, len(text) // 5), dtype=np.float32)


def wav(seconds: float) -> bytes:
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(24_000)
        w.writeframes(b"\0\0" * int(24_000 * seconds))
    return out.getvalue()


def test_a_run_has_every_way_in_turn_and_times_each_stage(fake_ollama, tmp_path):
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=2, clip_of=lambda text: wav(1.5))
    assert len(rows) == 12 and [r["release"] for r in rows[:4]] == ["segment", "quote", "sentence", "segment"]
    assert rows[6]["release"] == "quote"  # the next round starts one way on
    for r in rows:
        assert r["heard"] == "Hey, I'm home." and r["clip_s"] == 1.5 and r["first_sentence"] == "Welcome home."
        assert r["first_token_s"] <= r["handed_s"] <= r["first_sound_s"] and r["handed_s"] <= r["written_s"]
        assert r["tts_s"] is not None and r["audio_s"] > 0
    text = first_sound.report({"model": "gemma3:4b", "ear": "base.en", "voice": "fake", "rows": rows})
    assert "| segment | 4 |" in text and "| sentence | 4 |" in text and "first sound" in text
    json.dumps(rows)
