"""Review 67 A: "Forget that." is the last thing they told her, in every store of the Mac's that holds it; she asks when
she can't tell, says so when it fails, and says "forgotten" only after a read finds nothing. The iPhone's twin is
AmikaCore ForgetSaidTests.swift. Made-up text only."""
from __future__ import annotations

import json
import sqlite3
from pathlib import Path

import pytest

from amika_brain import memory as M
from test_brain_protocol import StubMind, start  # noqa: F401  (the fixture)

T0 = 1796032800.0  # Monday 30 November 2026, 10:00 UTC
CTX = "[Context: time 21:00]"


class Clock:
    def __init__(self):
        self.now = T0

    def __call__(self):
        return self.now


@pytest.fixture
def store(tmp_path):
    clock = Clock()
    out = M.MemoryStore(tmp_path / "memory.sqlite3", clock=clock)
    out.test_clock = clock
    yield out
    out.close()


def tell(store, said, turn_id, reply="Mm.", gap=60):
    store.test_clock.now += gap
    store.add_turn(turn_id, said, reply, reply)
    store.learn_from(said, turn_id=turn_id)


def ask(store, said="Forget that.", turn_id=None, gap=20, **more):
    store.test_clock.now += gap
    return store.forget_spoken(said, turn_id=turn_id, **more)


def holding(store, word):
    """Every table and column of her memory file, read raw."""
    out = []
    for (table,) in store.db.execute("SELECT name FROM sqlite_master WHERE type = 'table'").fetchall():
        for row in store.db.execute(f"SELECT * FROM {table}").fetchall():  # nosec B608
            if any(isinstance(v, str) and word.lower() in v.lower() for v in row):
                out.append((table, row))
    return out


PLAN = "I've got my driving test on Friday."


def test_an_undated_remark_goes_and_the_earlier_plan_stays(store):
    tell(store, PLAN, "t1")
    tell(store, "My padlock number is 4471.", "t2")
    said = ask(store)
    assert said.state == "gone" and said.line == "Okay, I've forgotten what you said about your padlock number."
    assert not holding(store, "4471") and not holding(store, "padlock")
    assert [t.text for t in store.threads()] == [PLAN]
    assert [f.text for f in store.facts()] == [PLAN]


def test_a_thread_goes(store):
    tell(store, "My padlock number is 4471.", "t1")
    tell(store, PLAN, "t2")
    assert ask(store).state == "gone"
    assert not store.threads() and not holding(store, "driving") and holding(store, "4471")


def test_a_kept_event_it_moved_goes(store):
    tell(store, PLAN, "t1")
    tell(store, "Actually my driving test is on Monday now.", "t2")
    assert ask(store).state == "gone"
    assert not holding(store, "driving")


def test_a_fact_it_replaced_comes_back(store):
    tell(store, "I live in York.", "t1")
    was = [f.text for f in store.facts()]
    tell(store, "I moved to Leeds.", "t2")
    assert ask(store).state == "gone"
    assert [f.text for f in store.facts()] == was and not holding(store, "Leeds")


def test_what_her_mind_drew_from_it_and_its_vector_go(store):
    tell(store, "My padlock number is 4471.", "t1")
    store.learn_inferred(["The padlock number is 4471."], said="My padlock number is 4471.", turn_id="t1")
    store.db.execute("UPDATE facts SET vec = ?", (b"\0" * 16,))
    assert ask(store).state == "gone"
    assert store.db.execute("SELECT COUNT(*) FROM facts WHERE vec IS NOT NULL").fetchone()[0] == 0
    assert not holding(store, "4471")


def test_her_reply_that_said_it_back_goes_too(store):
    tell(store, "My padlock number is 4471.", "t1", reply="Got it.")
    tell(store, "Thanks!", "t2", reply="4471, safe with me.")
    said = ask(store)
    assert said.state == "gone" and "t2" in said.turns and not holding(store, "4471")


@pytest.mark.parametrize("private", ["My biopsy is on Thursday.", "We're trying for a baby.", "Leopold is my ex.", "I owe my cousin money."])
def test_a_private_thing_is_not_said_back(store, private):
    tell(store, private, "t1")
    assert ask(store).line == "Okay, I've forgotten what you just told me."


@pytest.mark.parametrize("answer, state", [("Yes.", "gone"), ("No, leave it.", "kept")])
def test_something_else_said_since_she_asks_and_deletes_nothing(store, answer, state):
    tell(store, "My padlock number is 4471.", "t1")
    tell(store, "What's a good film for a rainy evening?", "t2")
    before = list(store.db.iterdump())
    said = ask(store)
    assert said.state == "ask" and "padlock number" in said.line
    assert [x for x in store.db.iterdump() if "forget_ask" not in x] == before
    assert ask(store, answer).state == state
    assert bool(holding(store, "4471")) is (state == "kept")


def test_a_message_heard_elsewhere_just_before_it_she_asks(store):
    tell(store, "My padlock number is 4471.", "t1")
    assert ask(store, before="look-1").state == "ask" and holding(store, "4471")


def test_forget_that_twice_asks_before_the_next_thing_goes(store):
    tell(store, PLAN, "t1")
    tell(store, "My padlock number is 4471.", "t2")
    assert ask(store).state == "gone"
    assert ask(store).state == "ask" and holding(store, "driving")


def test_nothing_told_is_never_called_forgotten(store):
    said = ask(store)
    assert said.state == "none" and "forgotten" not in said.line


def test_a_delete_that_fails_says_so_and_keeps_everything(store, monkeypatch):
    tell(store, "My padlock number is 4471.", "t1")
    before = list(store.db.iterdump())

    def full(*_a, **_k):
        raise sqlite3.OperationalError("database or disk is full")
    monkeypatch.setattr(store, "_forget_copies", full)
    said = ask(store)
    assert said.state == "failed" and "couldn't forget" in said.line
    assert list(store.db.iterdump()) == before


def test_a_read_that_still_finds_it_is_a_failure(store, monkeypatch):
    tell(store, "My padlock number is 4471.", "t1")
    monkeypatch.setattr(store, "_forget_told", lambda told, at: ([told.text], set()))
    monkeypatch.setattr(store, "_forget_copies", lambda *a: set())
    assert ask(store).state == "failed" and holding(store, "4471")


def test_a_held_yes_from_before_her_question_never_answers_it(store):
    tell(store, "My padlock number is 4471.", "t1")
    store.test_clock.now += 10
    store.add_turn("t2", "Sure.", "Mm.", "Mm.")
    assert ask(store, before="look-1").state == "ask"
    store.test_clock.now += 10
    store.learn_from("Sure.", turn_id="t2")  # learned from only now (learn_hold.py)
    assert holding(store, "4471")


def test_an_earlier_forget_that_learned_from_later_takes_nothing_more(store):
    tell(store, PLAN, "t1")
    tell(store, "My padlock number is 4471.", "t2")
    tell(store, "The spare key is under the blue pot.", "t3")
    for turn_id in ("f1", "f2"):
        store.test_clock.now += 10
        store.add_turn(turn_id, "Forget that.", "Mm.", "Mm.")
        ask(store, turn_id=turn_id)
    assert not holding(store, "blue pot") and holding(store, "4471")
    before = list(store.db.iterdump())
    store.learn_from("Forget that.", turn_id="f1")  # the iPhone learns from a turn minutes after it ends
    assert list(store.db.iterdump()) == before


def test_what_went_on_the_iphone_goes_by_its_id_and_nothing_else(store):
    tell(store, PLAN, "t1")
    tell(store, "My padlock number is 4471.", "t2")
    tell(store, "I love ginger tea.", "t3")
    assert store.forget_turns(["t2", "never-here"], "f1").turns == ("t2",)
    assert not holding(store, "4471") and holding(store, "ginger") and holding(store, "driving")
    assert store.forget_turns(["never-here"], "f2").state == "none"
    store.learn_from("Forget that.", turn_id="f2")
    assert holding(store, "ginger")


# ------------------------------------------------------------------------------------------------ in her brain
def test_her_brain_deletes_before_she_says_so_and_drops_it_from_the_conversation(start, clients):  # noqa: F811
    mind = StubMind('[casual_smile]"Hi."')
    brain, url, store = start(mind)
    client = clients(url)
    client.say(PLAN, "t1", CTX, person_turn=1)
    client.say("My padlock number is 4471.", "t2", CTX, person_turn=2)
    client.say("Forget that.", "t3", CTX, person_turn=3)
    assert "forgotten what you said about your padlock number" in str(client.events)
    assert not holding(store, "4471") and holding(store, "driving")
    assert all("4471" not in t.text + t.reply for t in brain.history)
    assert not any("4471" in str(entry) for entry in brain._to_learn)
    assert not any(t.turn_id == "t3" for t in store.recent_turns(10))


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
    client.say("Forget that.", "t2", CTX, wait=False, provisional=True)
    time.sleep(0.6)
    assert "end" not in client.names() and holding(store, "4471")
    assert client.sio.call("person_turn", {"n": 2, "confirms": "t2"}, timeout=5) == {"ok": True}
    assert client.ended.wait(10)
    assert not holding(store, "4471")


def test_a_reminder_the_bridge_answered_in_between_she_asks(start, clients):  # noqa: F811
    brain, url, store = start(StubMind('[casual_smile]"Hi."'))
    client = clients(url)
    client.say("My padlock number is 4471.", "t1", CTX, person_turn=1)
    assert client.sio.call("person_turn", {"n": 2}, timeout=5) == {"ok": True}
    client.say("Forget that.", "t3", CTX, person_turn=3)
    assert holding(store, "4471") and "Do you mean what you said about your padlock number?" in str(client.events)


# ------------------------------------------------------------------------------------------------ the bar (review 67 A)
CASES = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/forget_that.json").read_text(encoding="utf-8"))


def everything(store):
    return {(table, row[0]) for table, column in (("facts", "text"), ("fact_history", "text"), ("threads", "text"), ("turns", "user_text"))
            for row in store.db.execute(f"SELECT {column} FROM {table}").fetchall()}  # nosec B608


@pytest.mark.parametrize("case", CASES["forgets"], ids=lambda c: c["told"])
def test_the_last_thing_told_goes_and_nothing_else(store, case):
    for i, said in enumerate(case["earlier"]):
        tell(store, said, f"e{i}", gap=3600)
    before = everything(store)
    tell(store, case["told"], "told")
    for i, said in enumerate(case["since"]):
        tell(store, said, f"s{i}")
    said = ask(store, case["say"], "forget")
    assert said is not None and said.state == "gone" and "forgotten" in said.line
    assert not [w for w in case["gone"] if holding(store, w)]
    after = everything(store)
    assert before <= after, before - after
    assert after - before <= {("turns", s) for s in case["since"]}, after - before


@pytest.mark.parametrize("case", CASES["ambiguous"], ids=lambda c: c["told"][-1])
def test_when_she_cannot_tell_she_asks_and_deletes_nothing(store, case):
    for i, said in enumerate(case["told"]):
        tell(store, said, f"t{i}", gap=3600)
    if case["raised"]:
        assert store.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text = ?",
                                (store.test_clock.now, case["told"][0])).rowcount == 1  # she did ask about it
    for i, said in enumerate(case["since"]):
        tell(store, said, f"s{i}")
    before = everything(store)
    said = ask(store, case["say"], "forget")
    assert said is not None and said.state == "ask" and "forgotten" not in said.line
    assert everything(store) == before
