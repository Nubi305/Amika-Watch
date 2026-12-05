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


def test_listen_ahead_old_and_new_take_alternating_blocks_and_new_starts_her_ears_at_the_provisional_end(fake_ollama):
    """--listen both: blocks of two rounds, old new then new old; a new round adds a dropped speculative turn; her first
    sound from his last word: old after the Watch's 1.8 s, new at the guess but never before 1.8 s (held)."""
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    calls = first_sound.count_calls(mind)
    clips: list[str] = []
    seen: list[tuple[int, str]] = []
    stream = mind.stream

    def spied(history, text, *a, **k):
        seen.append((len(history), text))
        return stream(history, text, *a, **k)

    mind.stream = spied

    def clip_of(text: str) -> bytes:
        clips.append(text)
        return wav(1.5)

    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=4, clip_of=clip_of, lead_s=2.0, calls=calls,
                           listens=first_sound.LISTENS, guess_s=0.5, went_on_s=0.05)
    assert [first_sound.listen_of(r, first_sound.LISTENS) for r in range(6)] == ["old", "new", "new", "old", "old", "new"]
    assert [(r["round"], r["block"], r["listen"]) for r in rows[::6]] == [(1, 1, "old"), (2, 1, "new"), (3, 2, "new"), (4, 2, "old")]
    assert first_sound.first_half("Hey, I'm home now.") == "Hey, I'm" and first_sound.first_half("Hi.") == "Hi."
    assert any(first_sound.first_half(t) in clips for t in first_sound.HISTORY_TALKS)  # the half clips were made
    old = [r for r in rows if r["listen"] == "old"]
    new = [r for r in rows if r["listen"] == "new"]
    assert {r["way"] for r in old} == set(first_sound.WAYS) and "dropped" in {r["way"] for r in new}
    for r in old:
        assert r["word_to_ears_s"] == 1.8 and r["held_s"] == 0 and "spec_ears_s" not in r
        assert abs(r["word_to_sound_s"] - (1.8 + r["stt_s"] + r["gap_s"] + r["first_sound_s"])) < 0.03
    for r in new:
        assert r["word_to_ears_s"] == 0.5 and r["word_to_sound_s"] >= 1.8  # held until the confirmed end
        assert r["word_to_sound_s"] == max(1.8, r["word_to_sound_s"] - r["held_s"])
    dropped = [r for r in new if r["way"] == "dropped"]
    assert dropped and all(r["spec_heard"] == "Hey, I'm home." and r["spec_stop_landed_s"] is not None for r in dropped)
    # nothing of a dropped turn in her history: every request to her mind, the dropped turns' too, carries one
    # exchange per Talk before it in its round, never one for a dropped turn
    assert [n for n, _ in seen] == [n for r in rows for n in ([r["talk"] - 1] * (2 if r["way"] == "dropped" else 1))]
    assert len(calls) > len(rows)  # the dropped turns asked her mind too
    text = first_sound.report({"model": "gemma3:4b", "ear": "base.en", "voice": "fake", "lead_s": 2.0, "rows": rows})
    assert "Listen-ahead: his last word to her first sound" in text and "sooner, median of the blocks" in text
    assert "A Talk right after a dropped speculative turn" in text and "| new dropped |" in text.replace("| old ", "| ")
    # with a fake mind she is ready before 1.8 s, so old - new is only the hold: under the 1.0 s bar
    assert ">= 1.0 s sooner: missed" in text


def test_a_dropped_turn_is_only_new_and_during_is_stopped_sooner_in_new(fake_ollama):
    from datetime import datetime

    import pytest

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1",
                      clock=lambda: datetime(2026, 12, 2, 21, 0))
    with pytest.raises(ValueError):
        first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1.0), [], "", "dropped", listen="old")
    import time

    began = time.perf_counter()
    first_sound.one_talk(FakeEar(), FakeVoice(), mind, wav(1.0), [], "", "during", lead_s=1.5, listen="new", guess_s=0.5)
    assert time.perf_counter() - began < 1.2  # the reading ahead was stopped 1.3 s sooner: at 0.2 s, not 1.5 s


def test_llama_logs_groups_follow_first_sounds_labels_with_listen_ahead():
    import llama_log

    for r in ({"way": "none"}, {"way": "dropped", "listen": "new", "block": 1}, {"way": "next", "start": "voice", "tail": "new"},
              {"way": "during", "listen": "old"}):
        assert llama_log._label(r) == first_sound.label(r)
    assert llama_log._label({"way": "dropped", "listen": "new", "block": 2}) == "new dropped"


def test_a_pieced_talks_read_is_all_of_its_requests_in_llama_logs_join():
    import llama_log

    found = [{"read_tokens": 5, "read_ms": 100.0}, {"read_tokens": 16, "read_ms": 500.0},
             {"read_tokens": 16, "read_ms": 520.0}, {"read_tokens": 4, "read_ms": 130.0, "prompt_tokens": 2700}]
    data = {"calls": 4, "rows": [{"talk_call": 0, "talk_calls": 1}, {"talk_call": 1, "talk_calls": 3}]}
    assert llama_log.join_calls(data, found) is None
    one, pieced = data["rows"][0]["llama"], data["rows"][1]["llama"]
    assert one == found[0] and "requests" not in one
    assert pieced["read_tokens"] == 36 and pieced["read_ms"] == 1150.0 and pieced["requests"] == 3
    assert found[1] == {"read_tokens": 16, "read_ms": 500.0}  # the log's own tasks are left as they were


def test_new_rounds_lower_her_models_priority_and_old_rounds_put_it_back(fake_ollama):
    from datetime import datetime

    from amika_brain.ollama import Ollama, OllamaMind
    from amika_brain.persona import Persona

    fake_ollama.models.append("gemma3:4b")
    fake_ollama.script = lambda body: REPLY
    clock = [datetime(2026, 12, 2, 21, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(), num_ctx=4096, keep_alive="-1", clock=lambda: clock[0])
    asked: list[str] = []
    rows = first_sound.run(FakeEar(), FakeVoice(), mind, clock, rounds=4, clip_of=lambda text: wav(1.0), lead_s=2.0,
                           listens=first_sound.LISTENS, guess_s=0.5, went_on_s=0.05,
                           renice=lambda listen: asked.append(listen) or (10 if listen == "new" else 0))
    assert asked == [first_sound.listen_of(r, first_sound.LISTENS) for r in range(4)] and set(asked) == {"old", "new"}
    assert {r["nice"] for r in rows if r["listen"] == "new"} == {10}
    assert {r["nice"] for r in rows if r["listen"] == "old"} == {0}
    assert all(sum(r["way"] == "dropped" for r in rows if r["round"] == n + 1) == 2 for n, l in enumerate(asked) if l == "new")
    text = first_sound.listen_report(rows)
    assert "ears after a drop" in text and "in every block no slower" in text and "bar <= 0.3" in text


def test_renice_sets_the_model_servers_priority_with_sudo_and_says_when_it_cannot(monkeypatch):
    ran: list[list[str]] = []

    class Done:
        def __init__(self, code, out=""):
            self.returncode, self.stdout, self.stderr = code, out, ""

    def fake_run(cmd, **_kw):
        ran.append(cmd)
        if cmd[0] == "pgrep":
            return Done(0, "101\n202\n")
        return Done(0)

    monkeypatch.setattr(first_sound.subprocess, "run", fake_run)
    set_it = first_sound.reniced_model(10)
    assert set_it("new") == 10 and set_it("old") == 0
    assert ran[1] == ["sudo", "-n", "renice", "10", "-p", "101", "202"]
    assert ran[3] == ["sudo", "-n", "renice", "0", "-p", "101", "202"]
    monkeypatch.setattr(first_sound.subprocess, "run", lambda cmd, **_kw: Done(1))
    assert first_sound.reniced_model(10)("new") is None  # not measured: no model server, or no sudo
