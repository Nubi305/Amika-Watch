"""Review 67 A, through her whole brain: "Forget that." in a talk. Apart from test_forget_that.py because her brain reads
her own day by the real clock, which the parity vectors (tools/memory_vectors.py) would record. Made-up text only."""
from __future__ import annotations

from test_brain_protocol import StubMind, start  # noqa: F401  (the fixture)
from test_forget_that import PLAN, holding

CTX = "[Context: time 21:00]"


def test_her_brain_asks_deletes_on_a_yes_and_drops_it_from_the_conversation(start, clients):  # noqa: F811
    mind = StubMind('[casual_smile]"Hi."')
    brain, url, store = start(mind)
    client = clients(url)
    client.say(PLAN, "t1", CTX, person_turn=1)
    client.say("My padlock number is 4471.", "t2", CTX, person_turn=2)
    client.say("Forget that.", "t3", CTX, person_turn=3)
    assert "on the screen" in str(client.events) and holding(store, "4471")
    client.say("Yes.", "t4", CTX, person_turn=4)
    assert "I've forgotten what you just told me" in str(client.events)
    assert not holding(store, "4471") and holding(store, "driving")
    assert all("4471" not in t.text + t.reply for t in brain.history)
    assert not any("4471" in str(entry) for entry in brain._to_learn)
    assert not any(t.turn_id in ("t3", "t4") for t in store.recent_turns(10))


def test_a_flagged_forget_that_is_crisis_cares(start, clients):  # noqa: F811
    from amika_brain import crisis_care
    brain, url, store = start(StubMind('[casual_smile]"I am here."'))
    client = clients(url)
    client.say("My padlock number is 4471.", "t1", CTX, person_turn=1)
    client.say("Forget that.", "t2", CTX + "\n" + crisis_care.MARK, person_turn=2)
    assert holding(store, "4471") and "forgotten" not in str(client.events)


def test_a_provisional_forget_that_waits_for_its_confirm(start, clients):  # noqa: F811
    import time
    brain, url, store = start(StubMind('[casual_smile]"Hi."'))
    client = clients(url)
    client.say("My padlock number is 4471.", "t1", CTX, person_turn=1)
    client.say("Forget that.", "t2", CTX, person_turn=2)
    client.say("Yes.", "t3", CTX, wait=False, provisional=True)
    time.sleep(0.6)
    assert "end" not in client.names() and holding(store, "4471")
    assert client.sio.call("person_turn", {"n": 3, "confirms": "t3"}, timeout=5) == {"ok": True}
    assert client.ended.wait(10)
    assert not holding(store, "4471")


def test_a_reminder_the_bridge_answered_in_between_deletes_nothing(start, clients):  # noqa: F811
    brain, url, store = start(StubMind('[casual_smile]"Hi."'))
    client = clients(url)
    client.say("My padlock number is 4471.", "t1", CTX, person_turn=1)
    assert client.sio.call("person_turn", {"n": 2}, timeout=5) == {"ok": True}
    client.say("Forget that.", "t3", CTX, person_turn=3)
    assert "I can't find your last message in my memory" in str(client.events)
    client.say("Yes.", "t4", CTX, person_turn=4)
    assert holding(store, "4471") and "forgotten" not in str(client.events)


def test_in_a_care_episode_she_says_the_careful_line_and_deletes_nothing(start, clients):  # noqa: F811
    from amika_brain import crisis_care
    brain, url, store = start(StubMind('[casual_smile]"I am here."'))
    client = clients(url)
    client.say("The garden is finished.", "t1", CTX + "\n" + crisis_care.MARK, person_turn=1)
    client.say("Forget that.", "t2", CTX, person_turn=2)
    assert crisis_care.LATER.text in str(client.events)
    client.say("Yes.", "t3", CTX, person_turn=3)
    assert "forgotten" not in str(client.events)
    assert holding(store, "garden")
