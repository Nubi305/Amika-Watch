"""tools/first_sound.py: her first sound with and without her model reading ahead, one whole run (fakes)."""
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


def test_the_first_sentence_is_the_bridges_first_of_her_first_segment():
    assert first_sound.first_sentence("Welcome home. Long day?") == "Welcome home."
    assert first_sound.first_sentence("うん。そう") == "うん。"
    assert first_sound.first_sentence("") == ""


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
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=2, clip_of=lambda text: wav(1.5), lead_s=0.05)
    assert len(rows) == 12 and [r["way"] for r in rows[:4]] == ["none", "before", "during", "none"]
    assert rows[6]["way"] == "before"  # the next round starts one way on
    for r in rows:
        assert r["heard"] == "Hey, I'm home." and r["clip_s"] == 1.5 and r["first_sentence"] == "Welcome home."
        assert r["first_token_s"] <= r["handed_s"] <= r["first_sound_s"] and r["handed_s"] <= r["written_s"]
        assert r["tts_s"] is not None and r["audio_s"] > 0 and not r["ahead_failed"]
        assert (r["ahead_s"] is None) == (r["way"] == "none")
    # reading ahead is one token on the same prompt as the next Talk's, up to its clock line: the settled context in,
    # the clock and his words not
    ahead = [c for c in fake_ollama.warms if c["messages"][-1]["content"] != "..."]  # its pieces (the fake keeps one-token calls as warm-ups)
    assert ahead and any("On his Watch; calendar" in c["messages"][-1]["content"] for c in ahead)  # the last piece of each
    assert not any("21:0" in c["messages"][-1]["content"] or "[He says:]" in c["messages"][-1]["content"] for c in ahead)
    text = first_sound.report({"model": "gemma3:4b", "ear": "base.en", "voice": "fake", "lead_s": 0.05, "rows": rows})
    assert "| none | 4 |" in text and "| during | 4 |" in text and "s sooner than none" in text
    assert "Stop landed" in text and "after the end of her audio" in text
    for r in rows:
        assert r["sentences"] == 3 and r["audio_total_s"] > r["audio_s"]  # "Welcome home." then "Long day?" "I made tea." voiced too
        assert (r["stop_landed_s"] is None) == (r["way"] != "during")
        assert (r["ahead_pieces"] or 0) >= (0 if r["way"] == "none" else 1)
        assert r["tokens_to_hand"] >= 1 and r["tts_alone_s"] is not None and r["gap_s"] is not None
        assert "decode_tps" in r and "talk_read_tokens" in r and "read_ms_per_token" in r
    assert "Where the wait goes" in text and "| tokens/s |" in text
    json.dumps(rows)
    try:
        first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1), [], "", way="sometimes")
    except ValueError:
        pass
    else:
        raise AssertionError("an unknown way is refused")
