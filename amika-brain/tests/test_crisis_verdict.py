"""crisis-reach (d), D-469: over the socket, as the Bridge talks to her brain. A turn whose `message` carries
`verdict_id` is kept at once (her history has its words for the next turn) and what it teaches waits for the Bridge's
`settle` on it and on the turn after it (amika_brain/learn_hold.py). A card from any source the Bridge reads after her
reply teaches her nothing, nor does the turn before it, nor a verdict that never comes. Without the field her brain
learns at once, as before, and a brain of today ignores the field. All lines made up; the fake Ollama, no models."""
from __future__ import annotations

import time
from datetime import datetime

import pytest
from conftest import _build

from amika_brain.brain import AmikaBrain
from amika_brain.learn_hold import PAIR_WINDOW_S, VERDICT_WAIT_S
from amika_brain.memory import MemoryStore
from amika_brain.ollama import Ollama, OllamaMind
from amika_brain.persona import Persona

NOW = datetime(2026, 11, 30, 15, 0)
TOLD = "My name is Theo. I love climbing on Sundays."  # made up: a name and a fact the rules learn
CONTEXT = "[Context: time 3pm]"


class Clock:
    """The hold's clock, moved by hand (an injected clock: no test waits out the real bounds)."""

    def __init__(self) -> None:
        self.now = 1000.0

    def __call__(self) -> float:
        return self.now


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


def learn_calls(fake) -> int:
    return sum(1 for body in fake.chats if body.get("format") == "json")


def poll(check, ceiling: float = 600.0) -> bool:
    """Waits for `check` (R-23600: polls for its event, at most 600 s)."""
    end = time.monotonic() + ceiling
    while time.monotonic() < end:
        if check():
            return True
        time.sleep(0.02)
    return False


def settle(client, verdict: str, flagged) -> None:
    body = {"verdict_id": verdict} if flagged is None else {"verdict_id": verdict, "flagged": flagged}
    assert client.sio.call("settle", body, timeout=5) == {"ok": True}


def learned_nothing_from_theo(store, persona) -> bool:
    return persona.user_name == "" and not any("climbing" in f.text.lower() for f in store.facts())


# ------------------------------------------------------------------------------------------------ the field
def test_the_id_never_reaches_her_model_and_the_context_is_unchanged(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    clients(url).say("Hello there.", "t1", context=CONTEXT, verdict_id="v-secret-1")
    assert fake_ollama.chats and not any("v-secret-1" in str(body) for body in fake_ollama.chats)
    assert store.counts()["turns"] == 1 and brain.hold.waiting == 1


def test_a_brain_of_today_ignores_the_field(host, clients, fake_ollama):
    """The lead's protocol brain (openamika_protocol.brain.Brain, which AmikaBrain builds on, as a brain without this
    change reads the message): a `verdict_id` it does not know changes nothing in its answer."""
    from openamika_protocol.brain import Brain

    class Mind:
        def reply(self, history, text, context, stop):
            return "[casual_happy] Hi there."

    answers = []
    for verdict in (None, "v1"):
        brain = host.run(_build(lambda: Brain(Mind())))
        url = host.start(brain.app)
        try:
            events = clients(url).say("Hello there.", "t1", context=CONTEXT, verdict_id=verdict)
            answers.append([(name, data.get("text") or data.get("segments")) for name, data in events
                            if name in ("surface_done", "deep_done", "end")])
        finally:
            host.stop(url)
    assert answers[0] == answers[1] and answers[0]


# ------------------------------------------------------------------------------------------------ a card after her reply
@pytest.mark.parametrize("source", ["model", "guard", "pair"])  # the Bridge's card from each source settles flagged
def test_a_card_the_bridge_reads_after_her_reply_teaches_her_nothing(start, clients, fake_ollama, source):
    fake_ollama.facts = lambda body: ["He loves climbing."] if "climbing" in str(body) else []
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    assert client.sio.call("settle", {"verdict_id": "v1", "flagged": True, "source": source}, timeout=5) == {"ok": True}
    clock.now += PAIR_WINDOW_S
    client.say("Hello again.", "t2")  # no id: learned at once; and the hold is decided by now
    time.sleep(0.3)  # longer than learn_idle_s: a learn call for t1 would have gone out
    assert learned_nothing_from_theo(store, persona) and store.counts()["turns"] == 2
    assert brain.hold.counts["flagged"] == 1 and brain.hold.waiting == 0


def test_a_flag_on_the_next_turn_withholds_the_turn_before(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."] if "climbing" in str(body) else []
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    clock.now += 20
    client.say("And after that I want to vanish for good.", "t2", context=CONTEXT, verdict_id="v2")
    settle(client, "v2", True)  # the pair flagged: neither half teaches her
    clock.now += PAIR_WINDOW_S * 2
    brain.hold.due()
    time.sleep(0.3)
    assert learned_nothing_from_theo(store, persona) and learn_calls(fake_ollama) == 0
    assert brain.hold.counts["paired_out"] == 1 and store.counts()["turns"] == 2


def test_a_settle_without_a_word_on_flagged_is_read_as_flagged(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", None)
    assert brain.hold.counts["flagged"] == 1


def test_a_verdict_that_comes_before_the_turn_is_kept_still_holds(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1", keep=False)
    settle(client, "v1", True)  # before protect / speech_done
    client.sio.call("protect", {}, timeout=5)
    client.sio.call("speech_done", {"turn_id": "t1"}, timeout=5)
    clock.now += PAIR_WINDOW_S
    brain.hold.due()
    assert learned_nothing_from_theo(store, persona) and store.counts()["turns"] == 1


# ------------------------------------------------------------------------------------------------ clear
def test_clear_twice_learns_what_no_id_learns(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."] if "climbing" in str(body) else []
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    assert store.counts()["facts"] == 0 and persona.user_name == ""  # the next turn may still flag the pair
    client.say("How was your day?", "t2", context=CONTEXT, verdict_id="v2")
    settle(client, "v2", False)
    assert persona.user_name == "Theo" and any("climbing" in f.text.lower() for f in store.facts())
    assert poll(lambda: learn_calls(fake_ollama) == 1)


def test_the_next_turns_prompt_holds_the_held_turns_words(start, clients, fake_ollama):
    """H4's bar in one turn: the fact is held, but her history has the turn's words for the turn after it."""
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    client.say("Any idea for my afternoon?", "t2", context=CONTEXT, verdict_id="v2")
    asked = [body for body in fake_ollama.chats if "Any idea for my afternoon?" in str(body)]
    assert asked and any(TOLD in str(m.get("content")) for m in asked[-1]["messages"][:-1])


def test_what_the_held_turn_told_is_in_her_own_answer(start, clients, fake_ollama):
    """No fact yet, and she does not say they never told her (knows.py, her answer word for word)."""
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    said = str(client.say("What do I love doing?", "t2", context=CONTEXT, verdict_id="v2"))
    assert "haven't told me" not in said and not [b for b in fake_ollama.chats if "What do I love doing?" in str(b)], said


def test_with_no_turn_after_it_the_real_timer_learns_it(start, clients, fake_ollama, monkeypatch):
    from amika_brain import learn_hold

    monkeypatch.setattr(learn_hold, "PAIR_WINDOW_S", 0.3)
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    assert poll(lambda: persona.user_name == "Theo")


def test_the_real_timer_expires_a_turn_with_no_verdict(start, clients, fake_ollama, monkeypatch):
    from amika_brain import learn_hold

    monkeypatch.setattr(learn_hold, "VERDICT_WAIT_S", 0.2)
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    assert poll(lambda: brain.hold.counts["expired"] == 1)
    assert learned_nothing_from_theo(store, persona)


# ------------------------------------------------------------------------------------------------ fail closed
def test_the_socket_dropping_before_the_verdict_learns_nothing(start, clients, fake_ollama):
    clock = Clock()
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05, hold_clock=clock)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    client.close()  # the Bridge goes away (a crash, a restart): no settle ever comes on this socket
    clock.now += VERDICT_WAIT_S
    again = clients(url)  # the Bridge back: a new socket, and its next turn
    again.say("Hello again.", "t2")
    brain.hold.due()
    assert learned_nothing_from_theo(store, persona) and brain.hold.counts["expired"] == 1
    assert store.counts()["turns"] == 2


def test_a_brain_restart_forgets_what_waits_and_learns_nothing_from_it(start, clients, fake_ollama, home):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)  # clear, but the turn after it never came: a crash now forgets it
    after = AmikaBrain(mind(fake_ollama), store, Persona(city="Larkhaven"), learn_idle_s=0.05)  # her brain again
    after.settle("v1", False)
    assert store.counts() == {"turns": 1, "facts": 0} and after.persona.user_name == ""


def test_a_graceful_shutdown_learns_what_settled_clear(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=60)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    client.say("I also like tea.", "t2", context=CONTEXT, verdict_id="v2")  # no verdict yet: forgotten at shutdown
    assert persona.user_name == ""
    assert brain.close_hold() == 1
    assert persona.user_name == "Theo" and not any("tea" in f.text.lower() for f in store.facts())


def test_a_settle_for_an_unknown_id_or_junk_is_harmless(start, clients, fake_ollama):
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    for i in range(200):  # more than are held
        settle(client, f"nobody-{i}", False)
    assert len(brain.hold._early) <= 64
    for junk in ({}, {"verdict_id": ""}, {"verdict_id": None}, "not a dict", {"verdict_id": "x" * 500}):
        assert client.sio.call("settle", junk, timeout=5) == {"ok": True}
    for junk in (None, 7, "", "   ", ["v"]):  # a field that is not a usable id: no hold, learned at once
        client.say(f"Turn {junk!r}.", f"j{len(str(junk))}{type(junk).__name__}", verdict_id=junk)
    assert brain.hold.waiting == 0


def test_delete_all_drops_a_turn_still_held(start, clients, fake_ollama):
    import httpx

    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    assert brain.hold.waiting == 1
    response = httpx.post(url + "/api/build_f/wipe", headers={"X-Build-F-Action": "wipe-memory"},
                          json={"confirmation": "WIPE"})
    assert response.status_code == 200 and brain.hold.waiting == 0
    assert brain.close_hold() == 0 and store.counts() == {"turns": 0, "facts": 0} and persona.user_name == ""


def test_without_the_field_her_brain_learns_at_once_as_before(start, clients, fake_ollama):
    fake_ollama.facts = lambda body: ["He loves climbing."] if "climbing" in str(body) else []
    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    clients(url).say(TOLD, "t1", context=CONTEXT)
    assert persona.user_name == "Theo" and store.counts()["facts"] > 0
    assert poll(lambda: learn_calls(fake_ollama) == 1)
    assert brain.hold.waiting == 0 and not any(brain.hold.counts.values())


def test_health_counts_verdicts_with_no_text(start, clients, fake_ollama):
    import httpx

    brain, url, store, persona = start(mind(fake_ollama), learn_idle_s=0.05)
    client = clients(url)
    assert "crisis_verdicts" not in httpx.get(url + "/api/evo/health").json()  # absent until an id came (as before)
    client.say(TOLD, "t1", context=CONTEXT, verdict_id="v1")
    settle(client, "v1", False)
    body = httpx.get(url + "/api/evo/health").json()
    assert body["crisis_verdicts"] == {"clear": 1, "flagged": 0, "paired_out": 0, "expired": 0, "learned": 0,
                                       "over_cap": 0, "waiting": 1}
    assert "Theo" not in str(body) and "climbing" not in str(body)
