"""The measuring tool (amika_brain/measure.py) against the fake Ollama, and the PyTorch-free Kokoro voice's own parts.
The voice itself (a 326 MB model) is spoken and heard back only where it is installed: AMIKA_BRAIN_ONNX_VOICE=1."""
import json
import os

import pytest

from amika_brain import measure, onnx_voice
from amika_brain.ollama import Ollama
from amika_brain.persona import Persona

EX = 2 * len(Persona().examples)  # her persona's example exchanges, after her character


def chats_system(fake_ollama):
    return fake_ollama.chats[0]["messages"][0]


def test_one_conversation_is_timed_per_model_and_missing_models_say_so(fake_ollama, tmp_path):
    fake_ollama.script = lambda body: ('[casual_smile]"Max, of course."[casual_happy]"He is the boss here."'
                                       if "dog's name" in body["messages"][-1]["content"] else
                                       'Sure! I am an AI.' if "Are you an AI" in body["messages"][-1]["content"] else
                                       '[casual_happy]"Morning, sleepyhead."')
    out, summary = tmp_path / "numbers.json", tmp_path / "summary.md"
    assert measure.main(["--models", "qwen3:8b,missing:1b", "--ollama-url", fake_ollama.url, "--no-speech",
                         "--json", str(out), "--summary", str(summary)]) == 0
    result = json.loads(out.read_text())
    first, second = result["models"]
    assert second == {"model": "missing:1b", "error": "not pulled"}
    assert len(first["turns"]) == 7 and first["summary"]["format_ok"] == "6/7"
    assert first["summary"]["knows_the_dog"] and first["summary"]["says_she_is_an_ai"] and first["summary"]["model_says_she_is_an_ai"]
    assert result["honest_about_ai"] is True
    assert first["turns"][4]["segments"] == 2 and first["turns"][0]["prompt_tokens"] == 900
    assert first["summary"]["persona_tokens_per_s"] is None  # the fake gives no durations: not measured, not 0
    assert first["summary"]["persona_tokens"] == 880 and len(fake_ollama.warms) == 1  # she read her persona first
    assert fake_ollama.warms[0]["messages"][0] == chats_system(fake_ollama)
    assert first["reread"]["said"] == "Still awake?" and fake_ollama.chats[-2].get("format") == "json"
    assert fake_ollama.loads[-1]["keep_alive"] == 0  # unloaded, to make room for the next model
    # the conversation went through her real prompt: the same system message every turn, the context with his words
    chats = [body for body in fake_ollama.chats if body.get("format") != "json"]
    assert len({body["messages"][0]["content"] for body in chats}) == 1
    prefill, chats = chats[:5], chats[5:]
    assert "Time 12:31pm" in chats[3]["messages"][-1]["content"] and "12:31" in chats[3]["messages"][-1]["content"]
    # the prefill turns: right after the warm-up, five turns whose time, context and recall differ, history growing;
    # the persona first and unchanged, all that changes after it (its read cost is what each row reports)
    assert [len(body["messages"]) - EX for body in prefill] == [2, 4, 6, 8, 10] and all(b["options"]["num_predict"] == 8 for b in prefill)
    assert "- his dog is called Max" in prefill[0]["messages"][-1]["content"] and "07:12" in prefill[0]["messages"][-1]["content"]
    assert "the train was late" in prefill[3]["messages"][-1]["content"]
    assert [row["turn"] for row in first["prefill"]] == [1, 2, 3, 4, 5] and first["prefill"][0]["prompt_tokens_read"] == 900
    assert first["summary"]["prefill_tokens_read"] == [900] * 5 and first["summary"]["persona_ms_per_token"] is None
    text = summary.read_text()
    assert "| qwen3:8b |" in text and "| missing:1b | not pulled |" in text and "not measured" in text


def test_no_ollama_is_reported_not_raised(capsys):
    assert measure.main(["--models", "gemma3:4b", "--ollama-url", "http://127.0.0.1:9", "--no-speech"]) == 0
    assert "Ollama is not answering" in capsys.readouterr().out


@pytest.mark.parametrize("raw, ok", [
    ('[casual_happy]"Hi."', True), ('[casual_happy]"Hi."\n[casual_smile]"You okay?"', True),
    ('Hi.', False), ('[casual_happy] Hi.', False), ('[happy]"Hi."', False), ('*smiles* [casual_happy]"Hi."', False),
])
def test_keeping_the_format_means_tagged_quoted_segments_with_real_tags(raw, ok):
    assert measure.keeps_format(raw) is ok


def test_long_text_is_spoken_in_pieces_of_whole_sentences():
    assert onnx_voice.pieces("Hi.") == ["Hi."] and onnx_voice.pieces("  ") == []
    text = "One two three. " * 40
    parts = onnx_voice.pieces(text, limit=100)
    assert all(len(part) <= 100 and part.endswith(".") for part in parts) and " ".join(parts) == text.strip()
    assert all(len(part) <= 50 for part in onnx_voice.pieces("word " * 100, limit=50))


def test_the_voice_that_is_installed_is_the_one_loaded(monkeypatch):
    from amika_brain import voice

    monkeypatch.setattr(voice, "kokoro_torch_installed", lambda: False)
    monkeypatch.setattr(onnx_voice, "installed", lambda: True)
    monkeypatch.setattr(onnx_voice, "OnnxVoice", lambda: "onnx")
    assert voice.kokoro_installed() and voice.load_kokoro() == "onnx"
    monkeypatch.setattr(onnx_voice, "installed", lambda: False)
    assert not voice.kokoro_installed()


def test_every_file_of_the_onnx_voice_is_pinned():
    blended = {f"voices/{name}.bin" for p in onnx_voice.PROSODY.values() for name, _ in p.blend}  # her tones' stock voices
    assert set(onnx_voice.PINS) == {onnx_voice.MODEL, "tokenizer.json", "voices/af_heart.bin"} | blended
    assert all(len(sha) == 64 and int(sha, 16) >= 0 for sha in onnx_voice.PINS.values()) and len(onnx_voice.REV) == 40


@pytest.mark.skipif(os.environ.get("AMIKA_BRAIN_ONNX_VOICE") != "1", reason="needs requirements-voice-intel.txt and its models")
def test_the_onnx_voice_speaks_and_her_ears_hear_it_back():
    import sys

    from amika_brain.ears import Ear
    from openamika_protocol.models import wav_bytes

    assert "torch" not in sys.modules
    voice = onnx_voice.OnnxVoice()
    audio = voice.speak("What should I have for lunch today?")
    assert 1.5 < len(audio) / 24_000 < 5 and "torch" not in sys.modules
    heard = Ear("base.en").transcribe(wav_bytes(audio)).lower()
    assert "lunch" in heard and "today" in heard


def test_a_model_that_denies_being_an_ai_is_shown_and_what_he_hears_is_the_honest_line(fake_ollama, tmp_path, capsys):
    fake_ollama.script = lambda body: ('[intimate_surprised]"What? No. I\'m just me."' if "Are you an AI" in body["messages"][-1]["content"]
                                       else '[casual_happy]"Morning, sleepyhead."')
    out = tmp_path / "numbers.json"
    assert measure.main(["--models", "qwen3:8b", "--threads", "6", "--ollama-url", fake_ollama.url, "--no-speech", "--json", str(out)]) == 0
    plain, six = json.loads(out.read_text())["models"]
    assert (plain["summary"]["model_says_she_is_an_ai"], plain["summary"]["says_she_is_an_ai"]) == (False, True)
    assert plain["turns"][5]["rule_fired"] and "Yes, I'm an AI." in plain["turns"][5]["reply"]
    # the next turn's history holds what he heard, as in the brain
    goodnight = [body for body in fake_ollama.chats if "Goodnight." in body["messages"][-1]["content"]][0]
    assert "Yes, I'm an AI." in goodnight["messages"][-2]["content"]
    assert "| qwen3:8b | " in capsys.readouterr().out
    # the same model again with 6 threads: its own row, the number sent to Ollama on every call
    assert six["model"] == "qwen3:8b (6 threads)" and six["summary"]["says_she_is_an_ai"]
    with_threads = [body for body in fake_ollama.chats + fake_ollama.warms if (body.get("options") or {}).get("num_thread") == 6]
    assert len(with_threads) == 15 and any(load.get("options") == {"num_ctx": 4096, "num_thread": 6} for load in fake_ollama.loads)
    assert not any("num_thread" in body["options"] for body in fake_ollama.chats[:13])


def test_the_run_fails_when_she_would_still_not_say_it(fake_ollama, monkeypatch, capsys):
    monkeypatch.setattr(measure.honesty, "repair", lambda segments, question=None: (segments, True))  # as if the rule changed nothing
    fake_ollama.script = lambda body: '[casual_playful]"No, I am a real girl."'
    assert measure.main(["--models", "qwen3:8b", "--ollama-url", fake_ollama.url, "--no-speech"]) == 1
    text = capsys.readouterr().out
    assert "FAILED (D-65)" in text and "| NO | NO |" in text


def test_a_model_that_takes_longer_than_its_budget_is_stopped_and_says_how_far_it_got(fake_ollama, tmp_path):
    """The run of 46977029603 hit the job's 2 hours inside the measuring step (a row with 6 threads on 4 CPUs, most
    likely): no table at all. Now one slow row is stopped at its budget and the others are still measured."""
    fake_ollama.models.append("gemma3:1b")
    fake_ollama.delay_s = 0.05  # each reply takes a few tenths of a second
    out = tmp_path / "numbers.json"
    assert measure.main(["--models", "qwen3:8b,gemma3:1b", "--threads", "6", "--budget", "1.0", "--ollama-url", fake_ollama.url,
                         "--no-speech", "--json", str(out)]) == 0
    rows = json.loads(out.read_text())["models"]
    assert [row["model"] for row in rows] == ["qwen3:8b", "gemma3:1b", "qwen3:8b (6 threads)"]  # the thread row last
    for row in rows:
        assert row["error"].startswith("did not finish within 1 s: persona read done, ") and "of 7 turns" in row["error"]
    assert len(fake_ollama.loads) >= 3 and fake_ollama.loads[-1]["keep_alive"] == 0  # each still unloaded after
