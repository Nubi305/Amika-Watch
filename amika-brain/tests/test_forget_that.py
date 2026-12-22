"""Review 67 A and its follow-up: "Forget that." is always about their last message. She asks, with their words in the
question; only a clear yes deletes it, with what came from it and nothing else, and she says "forgotten" only after a read
finds nothing. A flagged message, one with words of crisis and one in a care episode never go by voice. The iPhone's twin is
AmikaCore ForgetSaidTests.swift. Made-up text only."""
from __future__ import annotations

import json
import sqlite3
from pathlib import Path

import pytest

from amika_brain import memory as M
from amika_brain.crisis_care import LATER

T0 = 1796032800.0  # Monday 30 November 2026, 10:00 UTC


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
PADLOCK = "My padlock number is 4471."
CASES = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/forget_that.json").read_text(encoding="utf-8"))


def everything(store):
    return {(table, row[0]) for table, column in (("facts", "text"), ("fact_history", "text"), ("threads", "text"), ("turns", "user_text"))
            for row in store.db.execute(f"SELECT {column} FROM {table}").fetchall()}  # nosec B608


def rows(store):
    """Every row she keeps, but the marks of the question itself."""
    return [x for x in store.db.iterdump() if "forget_ask" not in x and "forget_done" not in x]


def yes(store, said="Yes.", **more):
    return ask(store, said, **more)


# ------------------------------------------------------------------------------------------------ her question
@pytest.mark.parametrize("short", CASES["short"])
def test_a_short_last_message_is_the_one_she_asks_about(store, short):
    tell(store, PLAN, "t1", gap=3600)
    before = everything(store)
    tell(store, short, "t2")
    said = ask(store, turn_id="f1")
    assert said.state == "ask" and said.shown == f'Forget "{short}"?' and "forgotten" not in said.line
    assert ("turns", short) in everything(store)
    gone = yes(store, turn_id="f2")
    assert gone.state == "gone" and gone.turns == ("f1", "t2") and everything(store) == before


def test_a_private_message_is_on_the_screen_and_not_read_aloud(store):
    for n, private in enumerate(["I'm pregnant.", "My biopsy is on Thursday.", "I owe my cousin money.", PADLOCK]):
        tell(store, private, f"p{n}")
        said = ask(store)
        assert said.line == "Forget the last thing you said? It's on the screen." and private in said.shown
        ask(store, "No.")
    tell(store, "I'm thinking of selling the caravan.", "t1")
    assert ask(store).line == 'Forget "I\'m thinking of selling the caravan."?'


def test_a_long_message_is_cut_to_one_line(store):
    tell(store, "So the caravan came back.\n" + "It rained and rained on the way. " * 9, "t1")
    shown = ask(store).shown
    assert "\n" not in shown and shown.endswith("\u2026\"?") and len(shown) <= M.FORGET_QUOTE + 10


@pytest.mark.parametrize("answer", ["Yes.", "Yeah.", "yes please", "Do it.", "Yes, forget it.", "Yeah, do it.", "Yes!!!", "Yes\u2026", "Yes \u2014 do it."])
def test_a_clear_yes_deletes(store, answer):
    tell(store, PADLOCK, "t1")
    assert ask(store).state == "ask"
    assert yes(store, answer).state == "gone" and not holding(store, "4471")


@pytest.mark.parametrize("answer", ["Thanks.", "It.", "ok thanks", "Ok.", "Sure.", "Right.", "Please.", "That one.", "Yes?", "Yes, but not yet.",
                                    "Ugh, forget it.", "Hmm.", "The padlock.",
                                    "Drop it.", "Never mind that.", "Don't bring it up again.", "forget it, I'm tired", *CASES["not_a_yes"]])
def test_only_a_clear_yes_deletes_and_anything_else_drops_the_question(store, answer):
    tell(store, PADLOCK, "t1")
    ask(store)
    assert yes(store, answer) is None and holding(store, "4471")
    assert yes(store) is None and holding(store, "4471")


@pytest.mark.parametrize("answer", ["No.", "No, leave it.", "Never mind.", "Keep it.", "Leave it.", "Forget it.", "please forget it"])
def test_a_no_keeps_it(store, answer):
    tell(store, PADLOCK, "t1")
    ask(store)
    assert ask(store, answer).state == "kept" and holding(store, "4471")
    assert yes(store) is None and holding(store, "4471")


def test_nothing_told_is_never_called_forgotten(store):
    said = ask(store)
    assert said.state == "none" and "forgotten" not in said.line


def test_a_message_her_memory_does_not_hold_deletes_no_other(store):
    tell(store, PADLOCK, "t1")
    assert ask(store, before="look-1").state == "none" and holding(store, "4471")
    ask(store)
    assert yes(store, before="look-2") is None and holding(store, "4471")


# ------------------------------------------------------------------------------------------------ the guards, each by name
def test_guard_five_minutes_a_late_yes_answers_nothing(store):
    tell(store, PADLOCK, "t1")
    ask(store)
    assert yes(store, gap=M.FORGET_ASK_S + 5) is None and holding(store, "4471")


@pytest.mark.parametrize("talk", ["I told him to forget that.", "I should just forget that.", "Let's forget that.", "Don't let me forget that."])
def test_guard_talk_about_forgetting_asks_nothing(store, talk):
    tell(store, PADLOCK, "t1")
    before = rows(store)
    assert ask(store, talk) is None and yes(store) is None and rows(store) == before


def test_guard_a_forget_is_not_a_message_to_forget(store):
    tell(store, PADLOCK, "t1")
    store.test_clock.now += 10
    store.add_turn("f0", "Forget that.", "Mm.", "Mm.")  # kept by an older version, with no mark of its own
    assert "4471" in ask(store).shown


def test_guard_nothing_goes_before_she_is_told_yes(store):
    tell(store, PADLOCK, "t1")
    before = rows(store)
    for _ in range(3):
        assert ask(store).state == "ask"
    store.learn_from("Forget that.", turn_id="f9")
    assert rows(store) == before


def test_guard_a_fact_from_another_message_stays(store):
    tell(store, "My sister Orla is a vet. I live in York.", "t1", gap=3600)
    before = everything(store)
    tell(store, "Orla and I had soup. I live in York.", "t2")
    ask(store)
    assert yes(store).state == "gone" and everything(store) == before


@pytest.mark.parametrize("more", ["8830", "\u043c\u0430\u043c\u0430", "\u6211\u7231\u4f60"])
def test_a_forget_with_more_in_it_in_any_script_is_not_one(store, more):
    tell(store, PADLOCK, "t1")
    before = rows(store)
    assert ask(store, f"Forget that {more}") is None and rows(store) == before


def test_guard_a_message_dealt_with_is_not_run_again(store):
    tell(store, PADLOCK, "t1")
    assert ask(store, turn_id="f1").state == "ask"
    assert ask(store, turn_id="f1").state == "none"
    assert yes(store).state == "gone"


def test_guard_her_question_and_its_answer_are_not_the_last_message(store):
    tell(store, PADLOCK, "t1")
    ask(store, turn_id="f1")
    assert ask(store, "No.", turn_id="f2").state == "kept"
    store.add_turn("f2", "No.", "Okay, I'm keeping it.", "Okay, I'm keeping it.")
    assert "4471" in ask(store).shown


def test_guard_nothing_is_learned_of_a_message_dealt_with(store):
    tell(store, PADLOCK, "t1")
    ask(store, turn_id="f1")
    store.learn_from("My locker code is 2203.", turn_id="f1")
    assert not holding(store, "2203")


def test_a_message_at_the_same_instant_keeps_what_it_changed(store):
    tell(store, "I've got a dentist appointment on Friday.", "t0", gap=3600)
    tell(store, "The dentist appointment is cancelled.", "t1")
    before, threads = everything(store), [(t.text, t.state) for t in store.threads()]
    tell(store, PADLOCK, "t2", gap=0)
    ask(store)
    assert yes(store).state == "gone" and everything(store) == before
    assert [(t.text, t.state) for t in store.threads()] == threads


def test_guard_an_ordinary_message_after_her_question_drops_it(store):
    tell(store, PADLOCK, "t1")
    ask(store, turn_id="f1")
    tell(store, "What's a good film for a rainy evening?", "t2")
    before = rows(store)
    assert yes(store) is None and rows(store) == before


# ------------------------------------------------------------------------------------------------ the careful time
HARD = "I don't want to be here anymore."


@pytest.mark.parametrize("how", ["words", "flagged", "late", "episode", "app"])
def test_a_hard_message_never_goes_by_voice(store, how):
    """Words of crisis, a flagged turn, one flagged after her question, one in a care episode, and the app's own ledger."""
    said = HARD if how == "words" else "Goodbye, garden."
    tell(store, said, "t1")
    if how == "flagged":
        store.flag_turn("t1")
    if how == "episode":
        store.flag_turn("t0")
    if how == "late":
        assert ask(store).state == "ask"
        store.flag_turn("t1")
    before, low = everything(store), store._low_lately(store.test_clock.now)
    for answer in (["Yes."] if how == "late" else ["Forget that."]):
        done = ask(store, answer, care=how == "app")
        assert done.state == "later" and done.line == LATER.text
    assert yes(store) is None
    assert everything(store) == before and store._low_lately(store.test_clock.now) == low


def test_a_hard_message_never_goes_by_voice_even_when_the_episode_is_over(store):
    tell(store, "Goodbye, garden.", "t1")
    store.flag_turn("t1")
    store.test_clock.now += 5 * 86400
    assert store.care_until(store.test_clock.now) is None
    assert ask(store).state == "later" and holding(store, "garden")


@pytest.mark.parametrize("said", ["I don't want to be alive anymore.", "I've been thinking about ending it all.", "I took all my pills an hour ago."])
def test_what_the_phrase_screen_catches_never_goes_by_voice(store, said):
    """The Bridge's own words, when no flag has come: it knows more of them than the memory rule."""
    tell(store, said, "t1")
    before = everything(store)
    assert ask(store).state == "later" and yes(store) is None and everything(store) == before
    assert store.forget_turns(["t1"], "f9").state == "none" and everything(store) == before


def test_her_brain_reads_the_same_phrase_screen_as_the_bridge():
    """amika_brain/backstop.py is a copy of the Bridge's, byte for byte: change that one, then copy it here."""
    root = Path(__file__).resolve().parents[2]
    assert (root / "amika-brain/amika_brain/backstop.py").read_bytes() == (root / "amika-watch-bridge/bridge/backstop.py").read_bytes()


def test_guard_an_episode_on_by_time_keeps_every_message(store):
    """The message is no part of the hour around the flag: only the episode's own time holds it."""
    tell(store, "Goodbye, garden.", "t1")
    store.test_clock.now += 2 * M.CARE_BEFORE_S
    store.flag_turn("t0")
    assert not store.db.execute("SELECT 1 FROM care_turns WHERE turn_id = 't1'").fetchall()
    assert ask(store).state == "later" and holding(store, "garden")


def test_guard_a_message_around_a_flag_stays_when_the_episode_is_over(store):
    tell(store, "Goodbye, garden.", "t1")
    store.flag_turn("t0")
    store.test_clock.now += 5 * 86400
    assert store.care_until(store.test_clock.now) is None
    assert ask(store).state == "later" and holding(store, "garden")


def test_a_forget_of_the_iphones_never_takes_a_flagged_turn(store):
    tell(store, "Goodbye, garden.", "t1")
    store.flag_turn("t1")
    assert store.forget_turns(["t1"], "f1").state == "none" and holding(store, "garden") and store._low_lately(store.test_clock.now)


# ------------------------------------------------------------------------------------------------ what goes
@pytest.mark.parametrize("record", [True, False])
@pytest.mark.parametrize("earlier, last", [
    (PLAN, "Actually my driving test is on Monday now."),
    (PLAN, "I'm not going to my driving test on Friday anymore."),
    ("I live in York.", "I moved to Leeds."),
    ("I work at Harbor Books. My boss there is Priya.", "I'm starting at Halden next Monday."),
    ("My mum's been ill.", "My cousin Teo keeps bees."),
])
def test_what_it_changed_is_as_it_was(store, earlier, last, record):
    """With the take-back record of the last hour, and past it."""
    tell(store, earlier, "t1", gap=3600)
    before, threads = everything(store), [(t.text, t.event_on, t.state) for t in store.threads()]
    tell(store, last, "t2")
    if not record:
        for table in ("facts", "threads", "history"):
            store.db.execute(f"DELETE FROM taken_{table}")  # nosec B608
    assert everything(store) != before
    ask(store)
    assert yes(store).state == "gone" and everything(store) == before
    assert [(t.text, t.event_on, t.state) for t in store.threads()] == threads


def test_what_her_mind_drew_from_it_goes(store):
    tell(store, PADLOCK, "t1")
    store.learn_inferred(["The padlock number is 4471."], said=PADLOCK, turn_id="t1")
    ask(store)
    assert yes(store).state == "gone" and not holding(store, "4471")


def test_the_same_thing_said_before_stays_and_she_says_so(store):
    tell(store, PADLOCK, "t1", gap=3600)
    before = everything(store)
    tell(store, PADLOCK, "t2")
    ask(store)
    said = yes(store)
    assert said.state == "gone" and said.left == 1 and "may still mention it" in said.line and everything(store) == before


def test_forget_that_twice_asks_about_the_message_before(store):
    tell(store, PLAN, "t1")
    tell(store, PADLOCK, "t2")
    ask(store, turn_id="f1")
    yes(store, turn_id="f2")
    assert "driving" in ask(store, turn_id="f3").shown and holding(store, "driving")


def test_a_delete_that_fails_says_so_and_keeps_everything(store, monkeypatch):
    tell(store, PADLOCK, "t1")
    ask(store)
    before = list(store.db.iterdump())

    def full(*_a, **_k):
        raise sqlite3.OperationalError("database or disk is full")
    monkeypatch.setattr(store, "_unlearn_turn", full)
    said = yes(store)
    assert said.state == "failed" and "couldn't forget" in said.line and list(store.db.iterdump()) == before
    monkeypatch.undo()
    assert yes(store).state == "gone"  # her question stood


def test_a_read_that_still_finds_it_is_a_failure(store, monkeypatch):
    tell(store, PADLOCK, "t1")
    ask(store)
    monkeypatch.setattr(store, "_unlearn_turn", lambda tid: None)
    assert yes(store).state == "failed" and holding(store, "4471")


def test_what_went_on_the_iphone_goes_by_its_id_and_nothing_else(store):
    tell(store, PLAN, "t1")
    tell(store, PADLOCK, "t2")
    tell(store, "I love ginger tea.", "t3")
    assert store.forget_turns(["t2", "never-here"], "f1").turns == ("t2",)
    assert not holding(store, "4471") and holding(store, "ginger") and holding(store, "driving")
    assert store.forget_turns(["never-here"], "f2").state == "none"
    store.learn_from("Yes.", turn_id="f2")
    assert holding(store, "ginger")


def test_her_careful_line_is_crisis_cares():
    assert M.FORGET_LATER == LATER.text


# ------------------------------------------------------------------------------------------------ the bar
@pytest.mark.parametrize("case", CASES["forgets"], ids=lambda c: c["told"])
def test_the_last_thing_told_goes_and_nothing_else(store, case):
    for i, said in enumerate(case["earlier"]):
        tell(store, said, f"e{i}", gap=3600)
    before = everything(store)
    tell(store, case["told"], "told")
    said = ask(store, case["say"], "f1")
    assert said.state == "ask" and M.forget_quote(case["told"]) in said.shown
    assert yes(store, turn_id="f2").state == "gone"
    assert not [w for w in case["gone"] if holding(store, w)] and everything(store) == before


@pytest.mark.parametrize("case", CASES["after"], ids=lambda c: c["told"][-1])
def test_whatever_was_said_since_the_last_message_is_the_one(store, case):
    messages = case["told"] + case["since"]
    for i, said in enumerate(messages):
        if i == len(messages) - 1:
            if case["raised"]:
                assert store.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text = ?",
                                        (store.test_clock.now + 1, case["told"][0])).rowcount == 1  # she did ask about it
            before = everything(store)
        tell(store, said, f"t{i}")
    assert M.forget_quote(messages[-1]) in ask(store, case["say"], "f1").shown
    assert yes(store, turn_id="f2").state == "gone" and everything(store) == before


@pytest.mark.parametrize("line", CASES["lookalikes"])
def test_a_look_alike_deletes_nothing(store, line):
    """Read off the store, after the ask and after learning from it, as the message of its own turn."""
    tell(store, PLAN, "t1")
    tell(store, PADLOCK, "t2")
    before = everything(store)
    assert ask(store, line, "l1") is None
    store.add_turn("l1", line, "Mm.", "Mm.")
    store.learn_from(line, turn_id="l1")
    yes(store, turn_id="l2")
    store.learn_from("Yes.", turn_id="l2")
    assert before <= everything(store), before - everything(store)
