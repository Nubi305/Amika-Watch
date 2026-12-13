"""crisis-reach (d): a turn whose crisis verdict follows is kept at once and learned from only when the Bridge settles it
clear (amika_brain/brain.py `_archive`, `settle`; crisis_care.take_verdict). A card from any source the Bridge reads
after her reply (the screen's model, a guard, the pair with his turn before) teaches her nothing, nor does a verdict
that never comes. Without the token her brain learns at once, as before. All lines made up; the fake Ollama, no models."""
from __future__ import annotations

import time

import pytest
from conftest import _build

from amika_brain import crisis_care
from amika_brain.brain import AmikaBrain
from amika_brain.memory import MemoryStore
from amika_brain.ollama import Ollama, OllamaMind
from amika_brain.persona import Persona
from datetime import datetime

NOW = datetime(2026, 11, 30, 15, 0)
TOLD = "My name is Theo. I love climbing on Sundays."  # made up: a name and a fact the rules learn


@pytest.fixture
def start(host, home):
    urls, stores = [], []

    def go(mind, **kw):
        store = MemoryStore(home / "memory.sqlite3")
        persona = Persona(city="Larkhaven")
        brain = host.run(_build(lambda: AmikaBrain(mind, store, persona, **kw)))
        urls.append(host.start(brain.app)); stores.append(store)
        return brain, urls[-1], store, persona

    yield go
    for url in urls:
        host.stop(url)
    for store in stores:
        store.close()


def mind(fake) -> OllamaMind:
    return OllamaMind(Ollama(fake.url), "qwen3:8b", Persona(city="Larkhaven"), clock=lambda: NOW)


def token(verdict: str) -> str:
    return f"[Context: time 3pm] [crisis verdict follows: {verdict}]"


def learn_calls(fake) -> int:
    return sum(1 for body in fake.chats if body.get("format") == "json")


def wait_for(check, ceiling: float = 600.0) -> bool:
    end = time.monotonic() + ceiling
    while time.monotonic() < end:
        if check():
            return True
        time.sleep(0.02)
    return False


def nothing_learned(brain, store, persona, fake) -> None:
    time.sleep(0.3)  # longer than learn_idle_s: a learn call queued now would have gone out
    assert store.counts()["facts"] == 0 and persona.user_name == "" and learn_calls(fake) == 0
    assert store.counts()["turns"] == 1  # the turn itself is kept, as a flagged turn is


# ------------------------------------------------------------------------------------------------ the token
def test_the_token_is_taken_off_the_context_and_never_reaches_her_model(start, clients, fake_ollama):
    assert crisis_care.take_verdict("[Context: time 3pm] [crisis verdict follows: t-1]") == ("[Context: time 3pm]", "t-1")
    assert crisis_care.take_verdict("[Context: time 3pm]") == ("[Context: time 3pm]", "")
    assert crisis_care.take_verdict("") == ("", "")
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say("Hello there.", "t1", context=token("t1"))
    assert not any("verdict follows" in str(body) for body in fake_ollama.chats)


# ------------------------------------------------------------------------------------------------ a card after her reply
@pytest.mark.parametrize("source", ["model", "guard", "pair"])  # the Bridge's card from each source settles flagged
def test_a_card_the_bridge_reads_after_her_reply_teaches_her_nothing(start, clients, fake_ollama, source):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    assert client.sio.call("settle", {"verdict_id": "t1", "flagged": True, "source": source}, timeout=5) == {"ok": True}
    nothing_learned(brain, store, persona, fake_ollama)
    assert brain.verdicts == {"clear": 0, "flagged": 1, "expired": 0}


def test_a_verdict_that_comes_before_the_turn_is_kept_still_holds(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"), keep=False)
    client.sio.call("settle", {"verdict_id": "t1", "flagged": True}, timeout=5)  # before protect / speech_done
    client.sio.call("protect", {}, timeout=5)
    client.sio.call("speech_done", {"turn_id": "t1"}, timeout=5)
    nothing_learned(brain, store, persona, fake_ollama)


def test_a_settle_without_a_word_on_flagged_is_read_as_flagged(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    client.sio.call("settle", {"verdict_id": "t1"}, timeout=5)
    nothing_learned(brain, store, persona, fake_ollama)


# ------------------------------------------------------------------------------------------------ clear
def test_clear_learns_the_same_facts_as_no_token(start, clients, fake_ollama, tmp_path):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    seen = {}
    for name, context, settle in (("today", "", False), ("clear", token("t1"), True)):
        store = MemoryStore(tmp_path / f"{name}.sqlite3")
        persona = Persona(city="Larkhaven")
        brain = AmikaBrain(mind(fake_ollama), store, persona, learn_idle_s=0.05)
        seen[name] = (brain, store, persona)
    import asyncio
    from types import SimpleNamespace

    async def go(brain, verdict):
        turn = SimpleNamespace(protected=True, complete=True, speech_done=True, reply="Hi Theo!", archived=False,
                               turn_id="t1", text=TOLD, raw="Hi Theo!", kind="talk", verdict_id=verdict)
        brain._archive(turn)
        if verdict:
            assert brain.store.counts()["facts"] == 0 and brain.persona.user_name == ""  # held until the verdict
            brain.settle(verdict, False)

    asyncio.run(go(seen["today"][0], ""))
    asyncio.run(go(seen["clear"][0], "t1"))
    today, clear = seen["today"], seen["clear"]
    assert sorted(f.text for f in clear[1].facts()) == sorted(f.text for f in today[1].facts()) != []
    assert clear[2].user_name == today[2].user_name == "Theo"
    assert list(clear[0]._to_learn) == list(today[0]._to_learn) != []  # the same learn call queued
    assert clear[0].verdicts["clear"] == 1
    for _, store, _ in seen.values():
        store.close()


def test_clear_over_the_wire_sends_the_learn_call(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    time.sleep(0.3)
    assert learn_calls(fake_ollama) == 0 and store.counts()["facts"] == 0  # nothing before the verdict
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)
    assert wait_for(lambda: learn_calls(fake_ollama) == 1)
    assert persona.user_name == "Theo" and any("climbing" in f.text.lower() for f in store.facts())


# ------------------------------------------------------------------------------------------------ fail closed
class Clock:
    """The brain's verdict clock, moved by hand (an injected clock: no test waits out the real bound)."""

    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


def test_a_verdict_that_never_comes_teaches_nothing_and_the_next_turn_still_answers(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, verdict_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    clock.now += crisis_care.VERDICT_WAIT_S  # the bound passes with no settle (a socket drop, a Bridge restart)
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)  # too late: nothing comes of it
    nothing_learned(brain, store, persona, fake_ollama)
    events = client.say("How was your day?", "t2", context=token("t2"))
    assert "end" in [name for name, _ in events] and "error" not in [name for name, _ in events]
    assert brain.verdicts == {"clear": 0, "flagged": 0, "expired": 1, } and list(brain._unsettled) == ["t2"]


def test_just_inside_the_bound_a_clear_verdict_still_teaches(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60, verdict_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    clock.now += crisis_care.VERDICT_WAIT_S - 0.01
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)
    assert persona.user_name == "Theo" and brain.verdicts["clear"] == 1


def test_the_real_timer_expires_a_turn_with_no_verdict(start, clients, fake_ollama, monkeypatch):
    monkeypatch.setattr(crisis_care, "VERDICT_WAIT_S", 0.2)
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say(TOLD, "t1", context=token("t1"))
    assert wait_for(lambda: brain.verdicts["expired"] == 1)
    nothing_learned(brain, store, persona, fake_ollama)


def test_the_socket_dropping_before_the_verdict_learns_nothing(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, verdict_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    client.close()  # the Bridge goes away (a crash, a restart): no settle ever comes on this socket
    clock.now += crisis_care.VERDICT_WAIT_S
    again = clients(url)  # the Bridge back: a new socket, and its next turn
    again.say("Hello again.", "t2")
    nothing_learned_beyond = store.counts()
    assert persona.user_name == "" and brain.verdicts["expired"] == 1 and nothing_learned_beyond["turns"] == 2
    assert not any("climbing" in f.text.lower() for f in store.facts())


def test_a_brain_restart_forgets_what_waits_and_learns_nothing_from_it(start, clients, fake_ollama, home):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say(TOLD, "t1", context=token("t1"))
    after = AmikaBrain(mind(fake_ollama), store, Persona(city="Larkhaven"), learn_idle_s=0.05)  # her brain starts again
    after.settle("t1", False)  # the Bridge's verdict reaches the new brain: no turn waits for it there
    assert store.counts() == {"turns": 1, "facts": 0} and after.persona.user_name == ""
    assert MemoryStore(home / "memory.sqlite3").counts()["facts"] == 0  # opening her memory learns nothing from it


def test_a_settle_for_an_unknown_id_is_harmless_and_ages_out(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, verdict_clock=clock)
    client = clients(url)
    for i in range(200):  # more than are held
        assert client.sio.call("settle", {"verdict_id": f"nobody-{i}", "flagged": False}, timeout=5) == {"ok": True}
    assert len(brain._settled) <= 64
    for junk in ({}, {"verdict_id": ""}, {"verdict_id": None}, "not a dict", {"verdict_id": "x" * 500}):
        assert client.sio.call("settle", junk, timeout=5) == {"ok": True}
    clock.now += crisis_care.VERDICT_WAIT_S
    client.say("Hello there.", "t9")  # no token: today's path, and the early verdicts aged out on the next settle
    client.sio.call("settle", {"verdict_id": "late"}, timeout=5)
    assert list(brain._settled) == ["late"] and store.counts()["turns"] == 1


def test_a_second_settle_for_one_id_can_only_make_it_flagged(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"), keep=False)
    client.sio.call("settle", {"verdict_id": "t1", "flagged": True}, timeout=5)
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)  # before the turn is kept
    client.sio.call("protect", {}, timeout=5)
    client.sio.call("speech_done", {"turn_id": "t1"}, timeout=5)
    nothing_learned(brain, store, persona, fake_ollama)
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)  # after: nothing waits for it
    assert persona.user_name == "" and store.counts()["facts"] == 0


def test_no_more_turns_wait_than_the_bound_and_the_oldest_go_unlearned(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    from amika_brain import brain as brain_module
    brain_module.VERDICTS_HELD, held = 2, brain_module.VERDICTS_HELD
    try:
        for i in range(3):
            client.say(f"Turn number {i}.", f"t{i}", context=token(f"v{i}"))
        assert list(brain._unsettled) == ["v1", "v2"] and brain.verdicts["expired"] == 1
        client.sio.call("settle", {"verdict_id": "v0", "flagged": False}, timeout=5)
        assert brain.verdicts["clear"] == 0
    finally:
        brain_module.VERDICTS_HELD = held


def test_the_next_turn_can_come_before_the_last_settles_and_recall_does_not_have_its_facts(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    client.say("What do I love doing?", "t2", context=token("t2"))  # t1 has not settled yet
    assert store.counts()["facts"] == 0 and persona.user_name == ""
    asked = [body for body in fake_ollama.chats if "What do I love doing?" in str(body)]
    assert asked and "Theo" not in str(asked[-1]["messages"][0])  # her character holds no name he stated yet
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)
    assert persona.user_name == "Theo" and store.counts()["facts"] > 0  # learned once it settled clear
    client.sio.call("settle", {"verdict_id": "t2", "flagged": False}, timeout=5)


def test_delete_all_drops_a_turn_still_waiting_for_its_verdict(start, clients, fake_ollama):
    import httpx

    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    assert brain._unsettled
    response = httpx.post(url + "/api/build_f/wipe", headers={"X-Build-F-Action": "wipe-memory"},
                          json={"confirmation": "WIPE"})
    assert response.status_code == 200 and not brain._unsettled
    client.sio.call("settle", {"verdict_id": "t1", "flagged": False}, timeout=5)
    time.sleep(0.3)
    assert store.counts() == {"turns": 0, "facts": 0} and persona.user_name == ""


def test_without_the_token_her_brain_learns_at_once_as_before(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."]
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say(TOLD, "t1")
    assert persona.user_name == "Theo" and store.counts()["facts"] > 0
    assert wait_for(lambda: learn_calls(fake_ollama) == 1)
    assert brain.verdicts == {"clear": 0, "flagged": 0, "expired": 0} and not brain._unsettled


def test_health_counts_verdicts_with_no_text(start, clients, fake_ollama):
    import httpx

    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=token("t1"))
    body = httpx.get(url + "/api/evo/health").json()
    assert body["crisis_verdicts"] == {"clear": 0, "flagged": 0, "expired": 0, "waiting": 1}
    assert "Theo" not in str(body) and "climbing" not in str(body)
