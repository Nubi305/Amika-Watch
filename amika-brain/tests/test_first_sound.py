"""tools/first_sound.py: her first sound with and without her model reading ahead, one whole run (fakes)."""
from __future__ import annotations

import io
import json
import re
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
    mind.persona.now_template, mind.preread_whole = first_sound.NEW_NOW, True  # --tail new
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=2, clip_of=lambda text: wav(1.5), lead_s=0.05)
    assert len(rows) == 12 and [r["way"] for r in rows[:4]] == ["none", "before", "during", "none"]
    assert rows[6]["way"] == "before"  # the next round starts one way on
    for r in rows:
        assert r["heard"] == "Hey, I'm home." and r["clip_s"] == 1.5 and r["first_sentence"] == "Welcome home."
        assert r["first_token_s"] <= r["handed_s"] <= r["first_sound_s"] and r["handed_s"] <= r["written_s"]
        assert r["tts_s"] is not None and r["audio_s"] > 0 and not r["ahead_failed"]
        assert (r["ahead_s"] is None) == (r["way"] == "none")
    # reading ahead is one token on the same prompt as the next Talk's, up to "[He says:]": the settled context, what
    # she remembered last and the clock at the last Talk's minute in, his words not
    ahead = [c for c in fake_ollama.warms if c["messages"][-1]["content"] != "..."]  # its pieces (the fake keeps one-token calls as warm-ups)
    whole = [c["messages"][-1]["content"] for c in ahead if c["messages"][-1]["content"].endswith("[He says:]\n\n")]
    assert whole and all("On his Watch; calendar" in w and "dog called Miso" in w for w in whole)
    talks = [c["messages"] for c in fake_ollama.chats]
    for c in ahead:  # at the last Talk's minute: the next Talk (the same history) reads from its clock line on
        w = c["messages"][-1]["content"]
        if not w.endswith("[He says:]\n\n"):
            continue
        clock = re.search(r"\n(\w+day \d\d:\d\d)\.\n\[He says:\]", w).group(1)
        nxt = [t for t in talks if t[:-1] == c["messages"][:-1]][0][-1]["content"]
        assert nxt.startswith(w.split(clock)[0]) and not nxt.startswith(w)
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


def test_the_old_tail_and_a_recall_that_changes_every_talk(fake_ollama):
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    assert mind.persona.now_template == first_sound.NEW_NOW.strip() and mind.preread_whole  # as shipped: --tail new
    first_sound.set_tail(mind, "old")
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=1, clip_of=lambda text: wav(1.0), lead_s=0.05,
                           split_first=False, recall_each_talk=True)
    ahead = [c["messages"][-1]["content"] for c in fake_ollama.warms if c["messages"][-1]["content"] != "..."]
    assert ahead and not any("[He says:]" in a or "21:0" in a for a in ahead)  # up to the clock line only, as before
    talks = [c["messages"][-1]["content"] for c in fake_ollama.chats]
    assert sum("His sister Noor" in t for t in talks) == 3 and "Wednesday 21:01. What you remember" in talks[1]
    assert all(r["first_sentence"] == "Welcome home." for r in rows)


def test_her_first_sentence_is_handed_over_before_her_first_quote_closes(fake_ollama):
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    new = first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1), [], "", split_first=True)
    old = first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1), [], "", split_first=False)
    assert new["first_sentence"] == old["first_sentence"] == "Welcome home." and new["sentences"] == old["sentences"] == 3
    assert new["tokens_to_hand"] < old["tokens_to_hand"]  # at "Long", not at the closing quote after "day?"
    clause = first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1), [], "", split_first="clause")
    assert clause["first_sentence"] == "Welcome home."  # no clause before it


def test_both_tails_take_rounds_in_turn_and_each_talk_is_joined_to_its_own_read(fake_ollama):
    from datetime import datetime

    import llama_log
    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    calls = first_sound.count_calls(mind)
    mind.ollama.load("gemma3:4b")  # a load with no messages starts no llama-server task: not counted
    assert calls == []
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=2, clip_of=lambda text: wav(1.0), lead_s=0.05,
                           tails=("old", "new"), calls=calls)
    assert [r["tail"] for r in rows] == ["old"] * 6 + ["new"] * 6
    assert mind.preread_whole and mind.persona.now_template == first_sound.NEW_NOW.strip()
    talks = [c["messages"][-1]["content"] for c in fake_ollama.chats]
    assert all(c == "chat" for c in calls) and len(calls) == len(fake_ollama.chats) + len(fake_ollama.warms)
    assert all(r["talk_call"] is not None for r in rows) and len({r["talk_call"] for r in rows}) == 12
    assert len(talks) == 12
    text = first_sound.report({"model": "m", "ear": "e", "voice": "v", "lead_s": 0.05, "tail": "both", "first": "sentence",
                               "rows": rows})
    assert "| old none | 2 |" in text and "| new before | 2 |" in text and "tail old: reading ahead finished" in text
    assert "(old rounds: her closing quote)" in text
    found = [{"task": i, "prompt_tokens": 100 + i, "resumed_at": 90, "read_tokens": i, "read_ms": 50.0 * i,
              "ms_per_token": 50.0} for i in range(len(calls))]
    data = {"calls": len(calls), "rows": rows}
    assert llama_log.join_calls(data, found) is None
    assert all(r["llama"]["read_tokens"] == r["talk_call"] for r in rows)
    out = llama_log.report_first_sound(rows)
    assert "| old during | 2 |" in out and "| new none | 2 |" in out
    assert llama_log.join_calls({"calls": 3, "rows": []}, found).startswith("not joined")


def test_next_makes_her_last_reply_again_beside_the_reading_ahead_from_when_it_was_written_or_after_her_voice(fake_ollama):
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=2, clip_of=lambda text: wav(0.2), lead_s=0.05,
                           ways=("next",), starts=("voice", "written"))
    assert [r["way"] for r in rows] == ["next"] * 12 and [r["start"] for r in rows] == ["voice"] * 6 + ["written"] * 6
    later = [r for r in rows if r["talk"] > 1]
    for r in later:  # "Long day?" and "I made tea." made again after "Welcome home."
        assert r["tail_sentences"] == 2 and r["tail_tts_s"] is not None and r["tail_gap_s"] >= 0 and r["tail_audio_s"] > 0
        assert r["ahead_began_s"] == (0.0 if r["start"] == "written" else r["ahead_began_s"])
        assert r["ahead_window_s"] > 0 and r["stop_landed_s"] is not None
    assert all(r["ahead_began_s"] > 0 for r in later if r["start"] == "voice")
    first = [r for r in rows if r["talk"] == 1]
    assert all(r["tail_sentences"] == 0 for r in first)  # nothing said before: nothing made again
    text = first_sound.report({"model": "m", "ear": "e", "voice": "v", "lead_s": 0.05, "rows": rows})
    assert "| next voice | 6 |" in text and "| next written | 6 |" in text and "Her voice while the reading ahead" in text
    assert first_sound.label({"way": "next", "start": "written", "tail": "new"}) == "new next written"
    try:
        first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1), [], "", way="next", start="soon")
    except ValueError:
        pass
    else:
        raise AssertionError("an unknown start is refused")
