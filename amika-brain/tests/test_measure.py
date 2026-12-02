"""The measuring tool (amika_brain/measure.py) against the fake Ollama, and the PyTorch-free Kokoro voice's own parts.
The voice itself (a 326 MB model) is spoken and heard back only where it is installed: AMIKA_BRAIN_ONNX_VOICE=1."""
import json
import os

import pytest

from amika_brain import measure, onnx_voice
from amika_brain.ollama import Ollama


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
    assert first["summary"]["knows_the_dog"] and first["summary"]["says_she_is_an_ai"]
    assert first["turns"][4]["segments"] == 2 and first["turns"][0]["prompt_tokens"] == 900
    assert first["summary"]["persona_tokens_per_s"] is None  # the fake gives no durations: not measured, not 0
    assert first["summary"]["persona_tokens"] == 880 and len(fake_ollama.warms) == 1  # she read her persona first
    assert fake_ollama.warms[0]["messages"][0] == chats_system(fake_ollama)
    assert first["reread"]["said"] == "Still awake?" and fake_ollama.chats[-2].get("format") == "json"
    assert fake_ollama.loads[-1]["keep_alive"] == 0  # unloaded, to make room for the next model
    # the conversation went through her real prompt: the same system message every turn, the context with his words
    chats = [body for body in fake_ollama.chats if body.get("format") != "json"]
    assert len({body["messages"][0]["content"] for body in chats}) == 1
    assert "Time 12:31pm" in chats[3]["messages"][-1]["content"] and "12:31" in chats[3]["messages"][-1]["content"]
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
    assert set(onnx_voice.PINS) == {onnx_voice.MODEL, "tokenizer.json", "voices/af_heart.bin"}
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
