"""Her mind talks to Ollama's native /api/chat on this Mac only, with num_ctx and keep_alive set, and stops when told."""
from __future__ import annotations

import threading
import time
from datetime import datetime

import pytest
from conftest import FakeOllama, _build, free_port

from amika_brain.hardware import TIERS, tier_for
from amika_brain.ollama import MindError, Ollama, OllamaMind, learn_empty, loopback_url
from amika_brain.persona import Persona


EX = 2 * len(Persona().examples)  # her persona's example exchanges come right after her character, before the conversation


def conversation(messages: list[dict]) -> list[dict]:
    """The messages without her persona's example exchanges: her character, then the conversation."""
    return messages[:1] + messages[1 + EX:]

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
    messages = conversation(body["messages"])
    assert [m["role"] for m in messages] == ["system", "user", "assistant", "user"]
    system, last = messages[0]["content"], messages[3]["content"]
    assert "Sakurai Mika" in system and '[register_emotion]"one or two short spoken sentences"' in system
    assert messages[2]["content"] == '[casual_smile]"Sam. Got it."'
    assert last.endswith("\n\nWhat's my name?") and "\nTime 3pm.\nMonday 15:00.\n[He says:]" in last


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
    assert conversation(second)[1] == {"role": "user", "content": "Hi"}  # his earlier words as he said them, without that moment's context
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
    # its own user message, in JSON mode at temperature 0, without her persona: not a turn in her voice
    assert body["format"] == "json" and body["options"]["temperature"] == 0.0 and [m["role"] for m in body["messages"]] == ["user"]
    assert "Sakurai" not in body["messages"][0]["content"] and "Answer with JSON only" in body["messages"][0]["content"]
    # no "another person's fact names them" sentence: tried for F-phone-35, it made gemma file more of other people's
    # facts as his, not fewer, on both brains (memory-long learn-on run 47566193152 against 47564293092)
    assert "names them" not in body["messages"][0]["content"] and "Tomas" not in body["messages"][0]["content"]
    # nor "or with the name of the person or pet it is about": it took other people's facts filed as his from 13 to
    # 11 a seed on swift and 9 to 11 on python, not to 3 (memory-long learn-on run 47579050144 against 47564293092)
    assert "or with the name of the person" not in body["messages"][0]["content"]
    fake_ollama.facts = lambda body: "not a list"
    assert mind_for(fake_ollama).facts("x", "y", threading.Event()) == []


def test_a_fact_saying_the_exchange_did_not_tell_is_not_kept_and_does_not_use_up_one_of_the_five(fake_ollama):
    fake_ollama.facts = lambda body: ["His sister's name is not mentioned.", "He has a dog called Max.", "His job is Unknown.",
                                      "His address is NOT SPECIFIED.", "His age is not known.", "He knows Ana.",
                                      "His name is unspecified.", "His job is not stated.", "He is known for his jokes.",
                                      "He mentioned Tampa.", "His name is not provided.", "He likes tea.", "He runs."]
    facts = mind_for(fake_ollama).facts("Max and I visited Ana.", "Did Max behave?", threading.Event())
    assert facts == ["He has a dog called Max.", "He knows Ana.", "He is known for his jokes.", "He mentioned Tampa.",
                     "He likes tea."]
    assert [learn_empty(f) for f in ("unknown", "UNKNOWN", "unKnown", "Not mentioned", "He is not mentioning it", "",
                                     "UNSPECIFIED", "Not stated", "He stated his plans.",
                                     "Not Provided", "He provided the snacks.")] == [
        True, True, False, True, False, False, True, True, False, True, False]  # A-Z is folded, nothing else (AmikaCore MemoryLearnCall.empty)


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


# ------------------------------------------------------------------------------------------------ warm-up that keeps trying
def _until(check, seconds: float = 5.0) -> bool:
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if check():
            return True
        time.sleep(0.02)
    return False


def test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain(host):
    """The install order: her brain first, then Ollama, then the pull. Nothing is there at start; she keeps trying."""
    port = free_port()
    mind = OllamaMind(Ollama(f"http://127.0.0.1:{port}"), "gemma3:4b", Persona(user_name="Sam", city="Larkhaven"))
    # A short check: a request caught by host.stop can be left unanswered until the check gives up (finding F-tools-12);
    # with the 5 s default that equalled _until's 5 s, so "not ready" came just after the test stopped looking
    mind.ollama.check_s = 0.5
    said: list[str] = []
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05, "log": said.append}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: any("Ollama is not answering" in line for line in said)) and not mind.ready
        fake_ollama = host.run(_build(FakeOllama))        # Ollama is installed, the model is not pulled yet
        url = host.start(fake_ollama.app, port)
        assert _until(lambda: any("gemma3:4b is not pulled yet" in line for line in said)) and not mind.ready
        assert not fake_ollama.loads and not fake_ollama.warms
        fake_ollama.models.append("gemma3:4b")            # ollama pull finished
        assert _until(lambda: mind.ready)
        assert [body["model"] for body in fake_ollama.loads] == ["gemma3:4b"] and len(fake_ollama.warms) == 1
        # "ready" is set before her one /api/show (can_see) and the "persona read" line: wait for the line, as for the
        # rest (a gate under load read the log between the two).
        assert _until(lambda: any(line.startswith("persona read:") for line in said))
        assert len([line for line in said if "not loaded yet" in line]) == 2  # each reason said once, not every retry
        # Ollama restarts under her (the model is gone long before keep_alive): warmed again, once
        fake_ollama.forgot = True  # until her brain loads it again (the fake clears it then: no race with this thread)
        assert _until(lambda: len(fake_ollama.warms) == 2)
        assert _until(lambda: mind.ready) and any("a restart" in line for line in said)
        time.sleep(0.3)
        assert len(fake_ollama.warms) == 2                 # and then left alone
        # Ollama goes down: not ready; back: warm again
        host.stop(url)
        assert _until(lambda: not mind.ready)
        again = host.run(_build(FakeOllama))
        again.models.append("gemma3:4b")
        url = host.start(again.app, port)
        assert _until(lambda: mind.ready and len(again.warms) == 1)
    finally:
        stop.set()
        thread.join(5)
        host.stop(url)
    assert not thread.is_alive()


def test_a_model_ollama_unloaded_itself_after_keep_alive_is_left_alone(fake_ollama):
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(), keep_alive="1m")
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.ready)
        mind.last_used = time.monotonic() - 120   # two quiet minutes: keep_alive (1m) has run out
        fake_ollama.forgot = True
        time.sleep(0.4)
        assert mind.ready and len(fake_ollama.warms) == 1  # not reloaded just to sit in memory
    finally:
        stop.set()
        thread.join(5)


def test_keep_alive_is_read_as_seconds():
    from amika_brain.ollama import keep_alive_seconds

    assert [keep_alive_seconds(v) for v in ("30m", "45s", "2h", "90", "-1", "forever")] == [1800, 45, 7200, 90, None, None]


def test_keep_alive_goes_to_ollama_as_it_takes_it():
    """Ollama 0.40.19 answered HTTP 400 'time: missing unit in duration "-1"' to the string "-1" (Intel run
    47005251901): her brain on Intel never loaded. A plain number goes as a JSON number."""
    from amika_brain.ollama import wire_keep_alive

    assert [wire_keep_alive(v) for v in ("-1", "90", " 0 ", "30m", "1h", -1)] == [-1, 90, 0, "30m", "1h", -1]


def test_the_fake_ollama_refuses_a_unitless_string_as_the_real_one_does(fake_ollama):
    import httpx

    r = httpx.post(fake_ollama.url + "/api/chat", json={"model": "qwen3:8b", "messages": [], "keep_alive": "-1"})
    assert r.status_code == 400 and "missing unit" in r.json()["error"]


def test_where_a_warm_up_is_slow_a_model_unloaded_after_keep_alive_waits_for_the_next_talk(fake_ollama):
    """On an Intel Mac a warm-up takes minutes: after keep_alive ran out she is marked not ready (a Talk then hears she
    is warming instead of waiting behind the read) and the warm-up starts when a Talk comes, not before."""
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(), keep_alive="1m")
    said: list[str] = []
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,),
                              kwargs={"retry_s": 0.05, "watch_s": 0.05, "slow_s": -1.0, "log": said.append}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.state == "ready")
        assert mind.persona_read["tokens"] == 880 and mind.persona_read["seconds"] >= 0
        mind.last_used = time.monotonic() - 120
        fake_ollama.forgot = True
        assert _until(lambda: mind.state == "waiting") and any("keep_alive" in line for line in said)
        time.sleep(0.3)
        assert len(fake_ollama.warms) == 1                    # not reloaded just to sit in memory
        fake_ollama.forgot = False
        mind.nudge.set()                                       # a Talk came
        assert _until(lambda: mind.state == "ready") and len(fake_ollama.warms) == 2
    finally:
        stop.set()
        thread.join(5)


class _TalkAsTheWaitRunsOut(threading.Event):
    """A nudge that a Talk sets just as keep_warm's wait for it runs out (the wait returns False, the flag is set)."""

    def __init__(self) -> None:
        super().__init__()
        self.armed = False

    def wait(self, timeout=None):
        if self.armed:
            self.armed = False
            super().wait(timeout)
            self.set()
            return False
        return super().wait(timeout)


def test_a_talk_that_comes_as_the_wait_runs_out_still_starts_the_warm_up(fake_ollama):
    """Intel run 47050625025: the nudge was cleared at the top of keep_warm's loop, so a Talk that set it just after
    the wait ran out was lost and she stayed cold. Here that moment is made to happen every time."""
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(), keep_alive="1m")
    mind.nudge = _TalkAsTheWaitRunsOut()
    said: list[str] = []
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,),
                              kwargs={"retry_s": 0.05, "watch_s": 0.05, "slow_s": -1.0, "log": said.append}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.state == "ready")
        mind.last_used = time.monotonic() - 120
        fake_ollama.forgot = True
        assert _until(lambda: mind.state == "waiting")
        mind.nudge.armed = True                                # the next wait runs out, with the Talk's nudge set
        assert _until(lambda: mind.state == "ready", seconds=2.0) and len(fake_ollama.warms) == 2
    finally:
        stop.set()
        thread.join(5)


def test_state_reads_warming_with_seconds_while_the_persona_is_read(fake_ollama):
    fake_ollama.warm_s = 0.6
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona())
    assert mind.state == "ready"  # nobody watching: every Talk is tried
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.state == "warming")
        time.sleep(0.3)
        assert mind.warming_s() >= 0.2
        assert _until(lambda: mind.state == "ready") and mind.warming_s() is None
    finally:
        stop.set()
        thread.join(5)
    assert mind.state == "ready" and not mind.watched


def test_with_keep_alive_minus_one_every_call_keeps_her_model_and_a_lost_model_is_warmed_again(fake_ollama):
    """D-71 (Intel, B-lite): keep_alive -1 in the load, the warm-up and every chat, so Ollama never unloads her model on
    its own; a model gone even after hours of quiet is then an Ollama restart, warmed again (the waking line stays)."""
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(), keep_alive="-1")
    said: list[str] = []
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05, "log": said.append,
                                                                          "slow_s": -1}, daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.ready)
        mind.reply([], "Hi", "", threading.Event())
        assert [b["keep_alive"] for b in fake_ollama.loads + fake_ollama.warms + fake_ollama.chats] == [-1, -1, -1]  # a JSON number: Ollama refuses the string "-1"
        mind.last_used = time.monotonic() - 6 * 3600  # six quiet hours, and Ollama restarted
        fake_ollama.forgot = True  # until her brain loads it again (the fake clears it then: no race with this thread)
        assert _until(lambda: len(fake_ollama.warms) == 2)
        assert _until(lambda: mind.ready) and any("a restart" in line for line in said)
        assert not any("unloaded the model after keep_alive" in line for line in said)
    finally:
        stop.set()
        thread.join(5)


def test_her_threads_go_with_the_load_and_every_chat(fake_ollama):
    mind = OllamaMind(Ollama(fake_ollama.url), "qwen3:8b", Persona(), num_ctx=4096, keep_alive="-1")
    mind.num_thread = 6
    mind._warm_now(threading.Event(), lambda line: None)
    mind.reply([], "Hi", "", threading.Event())
    assert fake_ollama.loads[-1]["options"] == {"num_ctx": 4096, "num_thread": 6}
    assert fake_ollama.warms[-1]["options"]["num_thread"] == 6 and fake_ollama.chats[-1]["options"]["num_thread"] == 6


def test_a_slow_check_on_a_busy_mac_keeps_her_ready_and_does_not_read_her_persona_again(fake_ollama):
    """Art-proof run 47033987450: GET /api/ps timed out while the CPU was busy, her brain took that for Ollama gone,
    and read her 1748-token persona again (371 s there). A late answer is a busy Mac, not a restart."""
    fake_ollama.models.append("gemma3:4b")
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(user_name="Sam", city="Larkhaven"))
    mind.ollama.check_s = 0.2
    said: list[str] = []
    stop = threading.Event()
    thread = threading.Thread(target=mind.keep_warm, args=(stop,), kwargs={"retry_s": 0.05, "watch_s": 0.05, "log": said.append},
                              daemon=True)
    thread.start()
    try:
        assert _until(lambda: mind.ready) and len(fake_ollama.warms) == 1
        fake_ollama.ps_s = 0.5  # longer than the check waits
        assert _until(lambda: any("slow to answer" in line and "stays ready" in line for line in said))
        time.sleep(0.4)
        assert mind.ready and mind.state == "ready" and len(fake_ollama.warms) == 1
        fake_ollama.ps_s = 0.0
        time.sleep(0.2)
        assert mind.ready and len(fake_ollama.warms) == 1
    finally:
        stop.set()
        fake_ollama.ps_s = 0.0
        thread.join(5)


def test_a_second_warm_up_does_not_start_while_one_is_running(fake_ollama):
    """Two warm-ups at once would have Ollama read her persona twice, the second behind the first."""
    fake_ollama.models.append("gemma3:4b")
    fake_ollama.warm_s = 0.4
    mind = OllamaMind(Ollama(fake_ollama.url), "gemma3:4b", Persona(user_name="Sam", city="Larkhaven"))
    said: list[str] = []
    stop = threading.Event()
    first = threading.Thread(target=mind._warm_now, args=(stop, said.append), daemon=True)
    first.start()
    try:
        assert _until(lambda: len(fake_ollama.warms) == 1)
        mind._warm_now(stop, said.append)  # while the first is still reading
        first.join(5)
        assert len(fake_ollama.warms) == 1 and mind.ready
        assert "a warm-up is already running: not starting another" in said
        mind._warm_now(stop, said.append)  # after it, a warm-up runs again as before
        assert len(fake_ollama.warms) == 2
    finally:
        fake_ollama.warm_s = 0.0


def test_her_idle_fact_finding_is_asked_without_her_persona(fake_ollama):
    """Intel run 47055945729: a fact-finding call that began with her persona made llama-server reuse her slot in place
    and write over the conversation, so her next Talk read it again (first word 7.4 to 13.5 s, against 6.6 to 7.6 s
    without), and it found "facts" in her persona. Without it, her Talk's slot is kept in the prompt cache."""
    mind = mind_for(fake_ollama)
    stop = threading.Event()
    assert mind.learn_with_persona is False
    mind.facts("My dog is called Max.", '[casual_happy]"Max! Cute."', stop)
    learn = fake_ollama.chats[-1]
    assert learn.get("format") == "json" and [m["role"] for m in learn["messages"]] == ["user"]
    assert "Sakurai" not in learn["messages"][0]["content"]
    mind.learn_with_persona = True  # measured only (tools/slot_check.py): the same beginning as a Talk
    "".join(mind.stream([], "My dog is called Max.", "[Context: at home]", stop))
    mind.facts("My dog is called Max.", '[casual_happy]"Max! Cute."', stop)
    talk, learn = fake_ollama.chats[-2], fake_ollama.chats[-1]
    stable = mind._stable()
    assert learn["messages"][:len(stable)] == talk["messages"][:len(stable)] == stable and len(learn["messages"]) == len(stable) + 1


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


def test_the_learn_call_knows_today_and_asks_for_short_sentences(fake_ollama):
    from datetime import datetime

    fake_ollama.facts = lambda body: ["His interview is on 2026-10-23.", {"text": "an item"}, 5, "He has a dog called Max."]
    mind = mind_for(fake_ollama)
    mind.clock = lambda: datetime(2026, 10, 21, 19, 30)
    found = mind.facts("My interview is on Friday.", "You'll be fine.", threading.Event())
    assert found == ["His interview is on 2026-10-23.", "He has a dog called Max."]
    body = fake_ollama.chats[-1]
    prompt = body["messages"][0]["content"]
    assert prompt.startswith("Today is Wednesday 2026-10-21.") and "YYYY-MM-DD" in prompt and '"corrects"' not in prompt
    assert body["options"]["num_predict"] == 200 and [m["role"] for m in body["messages"]] == ["user"]  # D-074


def test_embeddings_come_from_this_macs_ollama(monkeypatch):
    from amika_brain.ollama import MindError, Ollama

    sent = []
    ollama = Ollama("http://127.0.0.1:11434")
    monkeypatch.setattr(ollama, "_json", lambda method, path, body=None, timeout_s=None: sent.append((method, path, body))
                        or {"embeddings": [[0.1, 0.2], [0.3, 0.4]]})
    assert ollama.embed("all-minilm", ["a", "b"]) == [[0.1, 0.2], [0.3, 0.4]]
    assert sent == [("POST", "/api/embed", {"model": "all-minilm", "input": ["a", "b"], "keep_alive": "30m"})]
    with pytest.raises(MindError):
        ollama.embed("all-minilm", ["only one asked, two given? no: three"] * 3)


def test_where_he_lives_and_his_spouse_are_kept_only_from_his_own_words(fake_ollama):
    # F-phone-48005: memory-long kept these three of the model's own making; about_him.py, AmikaCore the same (learn.json)
    from amika_brain.about_him import about_him
    assert about_him("He lives with Nora.", "Nora is flying in on Saturday to stay for the weekend.") is None
    assert about_him("He lives in Spokane.", "I'm driving up to Spokane on Saturday.") is None
    assert about_him("He is helping his wife after surgery.", "I'm going to drive up to Spokane after the surgery to help her.") is None
    assert about_him("He lives in a flat.", "Nora flew home tonight. The flat feels quiet.") == "He lives in a flat."  # that same flat
    assert about_him("He lives in a house.", "I'm thinking of painting the living room green.") is None
    assert about_him("He grew up in Bend.", "I grew up in Bend. Moved to Portland for college.") == "He grew up in Bend."
    assert about_him("He moved to Portland for college.", "I grew up in Bend. Moved to Portland for college.") == \
        "He moved to Portland for college."
    assert about_him("His wife is named Ana.", "My wife Ana is a nurse.") == "His wife is named Ana."
    assert about_him("He lives in Denver.", "We\u2019ve lived in Denver for years.") == "He lives in Denver."
    assert about_him("He lives in Spokane.", "My mum Linda lives in Spokane.") == "His mum Linda lives in Spokane."  # hers, filed
    # through her learn call: the one she makes up is gone, his own stays
    fake_ollama.facts = lambda body: ["He lives in Spokane.", "He likes road trips."]
    assert mind_for(fake_ollama).facts("I'm driving up to Spokane on Saturday.", "Drive safe!", threading.Event()) == [
        "He likes road trips."]


def test_a_fact_of_someone_else_written_as_his_is_filed_under_them_or_dropped(fake_ollama):
    # memory-long runs 47564293092 and 47579050144 kept 9 to 13 a seed (F-phone-35/37); about_him.py, AmikaCore
    # MemoryLearnAboutHim.swift the same (learn.json)
    said = "My friend Jake from college plays guitar in a covers band."
    fake_ollama.facts = lambda body: ["He plays guitar in a covers band.", "He went to college.", "His name is Jake.",
                                      "His name is Marco.", "He likes tea."]
    assert mind_for(fake_ollama).facts(said, "Nice!", threading.Event()) == [
        "His friend Jake plays guitar in a covers band.", "He went to college.", "His friend is named Jake.",
        "His name is Marco.", "He likes tea."]  # "from college" is on Jake, not what Jake does; Marco is not in his words
    from amika_brain.about_him import about_him
    assert about_him("His name is Biscuit.", "My dog is called Biscuit. He's a beagle and he snores.") == "His dog is named Biscuit."
    assert about_him("He owns a snoring beagle.", "My dog is called Biscuit. He's a beagle and he snores.") == "He owns a snoring beagle."
    assert about_him("He is named Leo.", "Nora had her baby! A little boy named Leo.") is None  # whose Leo is, his words don't say
    assert about_him("He lives in Spokane.", "My mum Linda lives in Spokane.") == "His mum Linda lives in Spokane."
    assert about_him("He lives in Spokane.", "I live in Spokane with my mum Linda.") == "He lives in Spokane."  # "I": his own
    # he says it of himself in a sentence of his own: his, and no second fact for her (the lead, at 3f21ae50)
    assert about_him("He likes hiking.", "My sister Nora likes hiking. I like it too.") == "He likes hiking."
    assert about_him("He plays guitar.", "My friend Jake plays guitar. So do I.") == "He plays guitar."
    assert about_him("He lives in Spokane.", "My mum lives in Spokane and I live there now too.") == "He lives in Spokane."
    # his sentence shares nothing with the fact: it is still hers
    assert about_him("He likes hiking.", "My sister Nora likes hiking. I'm tired today.") == "His sister Nora likes hiking."
    assert about_him("He is a nurse.", "My sister Nora is a nurse. I have a cat.") == "His sister Nora is a nurse."
