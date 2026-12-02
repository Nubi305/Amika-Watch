"""Her mind talks to Ollama's native /api/chat on this Mac only, with num_ctx and keep_alive set, and stops when told."""
from __future__ import annotations

import threading
import time
from datetime import datetime

import pytest

from amika_brain.hardware import TIERS, tier_for
from amika_brain.ollama import MindError, Ollama, OllamaMind, loopback_url
from amika_brain.persona import Persona

NOW = datetime(2026, 11, 30, 15, 0)


def mind_for(fake, model="qwen3:8b", **kw) -> OllamaMind:
    return OllamaMind(Ollama(fake.url), model, Persona(user_name="Sam", city="Larkhaven"), clock=lambda: NOW, **kw)


@pytest.mark.parametrize("url", ["https://openrouter.ai/api/v1", "http://openrouter.ai", "https://127.0.0.1:11434",
                                 "http://192.168.1.20:11434", "http://127.0.0.1:11434/v1", "http://api.openai.com:11434",
                                 "http://127.0.0.1.evil.example:11434", "ftp://localhost"])
def test_only_a_loopback_ollama_is_accepted(url):
    with pytest.raises(ValueError, match="must be this Mac"):
        loopback_url(url)
    with pytest.raises(ValueError):
        Ollama(url)


def test_loopback_addresses():
    assert loopback_url("") == "http://127.0.0.1:11434"
    assert loopback_url("http://localhost:11434/") == "http://localhost:11434"
    assert loopback_url("http://[::1]:11435") == "http://[::1]:11435"


def test_there_is_no_paid_transport_in_the_package():
    from pathlib import Path

    source = "\n".join(p.read_text(encoding="utf-8") for p in (Path(__file__).resolve().parents[1] / "amika_brain").glob("*.py"))
    for word in ("api_key", "Authorization", "Bearer", "/v1/chat/completions", "api.openai", "anthropic"):
        assert word not in source, word
    assert "openrouter" not in source.lower().replace("no openrouter client", "")


def test_the_request_is_native_chat_with_context_window_and_keep_alive(fake_ollama):
    mind = mind_for(fake_ollama, num_ctx=8192)
    reply = mind.reply([("My name is Sam.", '[casual_smile]"Sam. Got it."')], "What's my name?", "[Context: Time 3pm]",
                       threading.Event())
    assert reply == '[casual_happy]"Hi there."'
    body = fake_ollama.chats[-1]
    assert body["model"] == "qwen3:8b" and body["stream"] is True and body["keep_alive"] == "30m"
    assert body["options"]["num_ctx"] == 8192 and body["options"]["num_predict"] == 220
    assert "think" not in body and "format" not in body  # this model cannot think: the switch is not sent
    roles = [m["role"] for m in body["messages"]]
    assert roles == ["system", "user", "assistant", "user"]
    system, last = body["messages"][0]["content"], body["messages"][3]["content"]
    assert "Sakurai Mika" in system and '[register_emotion]"one or two short spoken sentences"' in system
    assert body["messages"][2]["content"] == '[casual_smile]"Sam. Got it."'
    assert last.endswith("\n\nWhat's my name?") and "[Context: Time 3pm]" in last and "It is Monday, 15:00." in last


def test_what_never_changes_comes_first_so_a_cpu_reads_it_once(fake_ollama):
    """Ollama keeps what it has read while the beginning of the prompt is unchanged: nothing that changes from turn
    to turn (the time, the context, her memory) may come before the conversation."""
    clock = [datetime(2026, 11, 30, 15, 0)]
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(user_name="Sam", city="Larkhaven"), clock=lambda: clock[0])
    mind.reply([], "Hi", "[Context: Time 3pm]\n\nWhat you remember about him:\n- His name is Sam.", threading.Event())
    clock[0] = datetime(2026, 12, 1, 23, 30)  # another day, another scene, another context
    mind.reply([("Hi", '[casual_happy]"Hi there."')], "Still up?", "[Context: Time 11pm, heart rate 58]", threading.Event())
    first, second = (body["messages"] for body in fake_ollama.chats)
    assert first[0] == second[0] and first[0]["role"] == "system"
    for volatile in ("15:00", "Monday", "Time 3pm", "His name is Sam"):
        assert volatile not in first[0]["content"]
    assert second[1] == {"role": "user", "content": "Hi"}  # his earlier words as he said them, without that moment's context
    assert "Time 11pm" in second[-1]["content"] and "23:30" in second[-1]["content"] and "Time 3pm" not in str(second)


def test_thinking_is_switched_off_for_a_model_that_can_think(fake_ollama):
    fake_ollama.thinking.add("qwen3:8b")
    mind = mind_for(fake_ollama)
    mind.reply([], "Hi", "", threading.Event())
    mind.reply([], "Hi again", "", threading.Event())
    assert [body["think"] for body in fake_ollama.chats] == [False, False]


def test_a_plain_reply_comes_back_in_her_format(fake_ollama):
    fake_ollama.script = lambda body: "Sure, I can hear you. *waves*"
    assert mind_for(fake_ollama).reply([], "Can you hear me?", "", threading.Event()) == '[casual_neutral]"Sure, I can hear you."'


def test_the_reply_streams_and_stop_hangs_up(fake_ollama):
    fake_ollama.script = lambda body: '[casual_neutral]"' + "word " * 400 + '"'
    fake_ollama.delay_s = 0.01
    stop = threading.Event()
    got: list[str] = []
    started = time.monotonic()
    for delta in mind_for(fake_ollama).stream([], "Tell me a long story.", "", stop):
        got.append(delta)
        if len(got) == 3:
            stop.set()
    assert 3 <= len(got) < 20 and time.monotonic() - started < 2.0  # not the 3 seconds the whole reply would take
    deadline = time.monotonic() + 3
    while not fake_ollama.aborted and time.monotonic() < deadline:
        time.sleep(0.02)
    assert fake_ollama.aborted == 1  # Ollama saw the connection close: it stops generating


def test_a_missing_model_says_what_ollama_said(fake_ollama):
    with pytest.raises(MindError, match="HTTP 404: model 'gemma3:4b' not found"):
        mind_for(fake_ollama, model="gemma3:4b").reply([], "Hi", "", threading.Event())


def test_errors_are_mind_errors(fake_ollama, host):
    fake_ollama.status, fake_ollama.error = 500, "model requires more system memory"
    with pytest.raises(MindError, match="more system memory"):
        mind_for(fake_ollama).reply([], "Hi", "", threading.Event())
    fake_ollama.status, fake_ollama.cut_short = 200, True
    with pytest.raises(MindError, match="stopped before the reply was finished"):
        mind_for(fake_ollama).reply([], "Hi", "", threading.Event())
    host.stop(fake_ollama.url)
    with pytest.raises(MindError, match="not answering"):
        Ollama(fake_ollama.url).version()
    with pytest.raises(MindError, match="not answering"):
        mind_for(fake_ollama).reply([], "Hi", "", threading.Event())


def test_version_models_and_load(fake_ollama):
    ollama = Ollama(fake_ollama.url)
    assert ollama.version() == "0.99.0-fake" and ollama.models() == ["qwen3:8b"]
    assert ollama.has_model("qwen3:8b") and not ollama.has_model("gemma3:4b")
    fake_ollama.models.append("llama3.1:latest")
    assert ollama.has_model("llama3.1")
    ollama.load("qwen3:8b")
    assert fake_ollama.loads == [{"model": "qwen3:8b", "messages": [], "keep_alive": "30m"}]


def test_facts_are_asked_in_json_mode(fake_ollama):
    fake_ollama.facts = lambda body: ["He has a dog called Max.", 7, "His sister Ana lives in Tampa."]
    facts = mind_for(fake_ollama).facts("Max and I visited my sister Ana in Tampa.", "Did Max behave?", threading.Event())
    assert facts == ["He has a dog called Max.", "His sister Ana lives in Tampa."]
    body = fake_ollama.chats[-1]
    assert body["format"] == "json" and body["options"]["temperature"] == 0.0 and len(body["messages"]) == 1
    assert "Sakurai" not in body["messages"][0]["content"]  # the extraction is not asked in her voice
    fake_ollama.facts = lambda body: "not a list"
    assert mind_for(fake_ollama).facts("x", "y", threading.Event()) == []


@pytest.mark.parametrize("gb, machine, tier, route", [
    (8, "arm64", "8 GB", "B-lite"), (16, "arm64", "16 GB", "B-hybrid"), (18, "arm64", "16 GB", "B-hybrid"),
    (24, "arm64", "24 GB", "B-hybrid"), (32, "arm64", "32 GB+", "B-hybrid"), (64, "arm64", "32 GB+", "B-hybrid"),
    (None, "arm64", "8 GB", "B-lite"), (16, "x86_64", "Intel", "B-lite"), (36, "arm64", "32 GB+", "B-hybrid"),
    (32, "x86_64", "Intel", "B-lite"), (None, "x86_64", "Intel", "B-lite"),
])
def test_the_model_is_picked_from_the_macs_memory(gb, machine, tier, route):
    picked = tier_for(gb, machine)
    assert (picked.name, picked.route) == (tier, route)


def test_tiers_follow_the_study():
    sizes = {t.name: t.model for t in TIERS}
    assert sizes == {"8 GB": "gemma3:4b", "16 GB": "qwen3:8b", "24 GB": "gemma3:12b", "32 GB+": "gemma3:12b"}
    assert "real OpenAmika" in TIERS[3].note and "Option A" in TIERS[3].note
    assert TIERS[0].num_ctx == 4096 and all(t.num_ctx == 8192 for t in TIERS[1:])
    intel = tier_for(16, "x86_64")
    assert (intel.model, intel.num_ctx, intel.learn, intel.ear) == ("gemma3:4b", 4096, False, "base.en") and "CPU only" in intel.note
    assert all(t.learn and t.ear == "small.en" for t in TIERS)


def test_her_personas_examples_and_sampling_go_into_her_replies_only(fake_ollama, tmp_path):
    import shutil

    from amika_brain.persona import PERSONA_DIR, Persona

    folder = tmp_path / "persona"
    shutil.copytree(PERSONA_DIR, folder)
    (folder / "examples.json").write_text('[["I\'m home.", "[casual_happy]\\"Welcome back.\\""]]', encoding="utf-8")
    (folder / "sampling.json").write_text('{"temperature": 0.6, "top_p": 0.9, "num_predict": 120}', encoding="utf-8")
    mind = mind_for(fake_ollama)
    mind.persona = Persona(folder)
    mind.reply([("Hi.", '[casual_smile]"Hi."')], "How are you?", "", threading.Event())
    body = fake_ollama.chats[-1]
    assert [m["role"] for m in body["messages"]] == ["system", "user", "assistant", "user", "assistant", "user"]
    assert body["messages"][1]["content"] == "I'm home." and body["messages"][3]["content"] == "Hi."  # examples, then history
    assert (body["options"]["temperature"], body["options"]["top_p"], body["options"]["num_predict"]) == (0.6, 0.9, 120)
    warm = mind.body(mind._stable() + [{"role": "user", "content": "..."}], num_predict=1)  # what warm() sends
    assert warm["options"]["num_predict"] == 1 and "top_p" not in warm["options"]
    assert [m["content"] for m in warm["messages"][:3]] == [m["content"] for m in body["messages"][:3]]  # the same beginning: read once
    facts = mind.body([{"role": "user", "content": "x"}], num_predict=200, json_format=True)  # what facts() sends
    assert facts["options"]["temperature"] == 0.0 and facts["options"]["num_predict"] == 200 and "top_p" not in facts["options"]
