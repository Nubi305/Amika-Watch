"""Round 16 (lead): her memory filed before every rule read the apostrophe marks straightened (cc219285) is re-keyed
once when it opens, so the next mention matches what it holds and "forget that" takes every copy. The store is
AmikaCore's Fixtures/store_before_straight.sqlite, written by memory.py at 17df1ce7 (tools/straight_keys_fixture.py);
MemoryStraightKeysTests.swift is the Swift twin. Made-up text only."""
from __future__ import annotations

import shutil
import sqlite3
from pathlib import Path

import pytest

from amika_brain import memory as M

FIXTURE = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/store_before_straight.sqlite"
START = 1796032800.0  # the fixture's first line (Monday 30 November 2026, 10:00 UTC)
DAY = 86400.0
LINES = ["You’re allergic, I remember now.", "I’ve got my driving test on Friday.", "I've got my driving test on Friday.",
         "Please remember that I´m allergic to peanuts.", "My sister’s wedding is on Saturday, I’m nervous.",
         "I’ve got a job interview at the cannery on Thursday.", "I love my nan‘s cooking.",
         "Dad’s retiring next month, it’s a big change for him."]


@pytest.fixture
def store(tmp_path):
    path = tmp_path / "memory.sqlite3"
    shutil.copy(FIXTURE, path)
    out = M.MemoryStore(path, clock=lambda: START + DAY)
    yield out
    out.close()


def rows(store, sql, *args):
    return store.db.execute(sql, args).fetchall()


def holding(store, word):
    return [r for table in ("facts", "fact_history", "threads") for r in rows(store, f"SELECT key, text FROM {table}")  # nosec B608
            if word in r[1]]


def test_the_fixture_is_the_old_reading():
    db = sqlite3.connect(FIXTURE)
    assert db.execute("SELECT COUNT(*) FROM facts").fetchone()[0] == 8
    assert db.execute("SELECT COUNT(*) FROM threads").fetchone()[0] == 4
    assert not db.execute("SELECT 1 FROM meta WHERE name = 'straight_keys'").fetchone()
    assert db.execute("SELECT key FROM facts WHERE text LIKE '%You’re allergic%'").fetchone()[0] == "diet:d2b3038e83315f09"


def test_opening_it_moves_each_key_to_its_words_now(store):
    keys = {text: key for key, text in rows(store, "SELECT key, text FROM facts")}
    assert keys['He said: "You’re allergic, I remember now."'] == M._key_for("You’re allergic, I remember now.", "diet")
    assert keys["I’ve got a job interview at the cannery on Thursday."] == M._key_for(LINES[5], "life")
    assert len(rows(store, "SELECT 1 FROM facts")) == 7  # the driving test, said twice, is one fact now
    assert len(rows(store, "SELECT 1 FROM threads")) == 3
    assert rows(store, "SELECT value FROM meta WHERE name = 'straight_keys'") == [("2",)]
    assert not rows(store, "SELECT 1 FROM fact_history")  # the same words in another mark are not history


def test_each_thing_he_said_is_one_fact_and_one_thread_when_he_says_it_again(store):
    for i, said in enumerate(LINES):
        store.learn_from(said, at=START + DAY + 60 * i)
    for word in ("allergic, I remember", "driving test", "peanuts", "wedding", "cannery", "nan", "retiring"):
        assert len([1 for key, text in rows(store, "SELECT key, text FROM facts") if word in text]) == 1, word
    assert [t.text for t in store.threads() if "driving" in t.text] == ["I’ve got my driving test on Friday."]
    assert [t.state for t in store.threads() if "cannery" in t.text] == ["settled"]  # his words after she asked: not asked again


def test_forget_that_leaves_nothing_of_the_thread_she_asked_about(store):
    store.learn_from(LINES[5], at=START + DAY)  # said again after the update
    assert store.learn_from("Forget that.", at=START + DAY + 60) == 0
    assert holding(store, "cannery") == []


def test_forget_that_on_a_thread_filed_twice_takes_every_copy(store):
    # the driving test was filed under two keys by the old reading (curly and straight); she asks about it now
    store.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text LIKE '%driving%'", (START + DAY,))
    assert store.forget_thread(at=START + DAY + 60)
    assert holding(store, "driving") == []


def test_a_new_store_is_marked_and_a_second_open_moves_nothing(tmp_path):
    path = tmp_path / "memory.sqlite3"
    first = M.MemoryStore(path, clock=lambda: START)
    first.learn_from("I’ve got my driving test on Friday.", at=START)
    assert rows(first, "SELECT value FROM meta WHERE name = 'straight_keys'") == [("2",)]
    before = rows(first, "SELECT key, text FROM facts")
    first.close()
    again = M.MemoryStore(path, clock=lambda: START)
    assert rows(again, "SELECT key, text FROM facts") == before
    again.close()


def test_a_key_not_made_from_its_words_stays():
    # a correction keeps its key over new words: it is not moved
    key = M._key_for("I’ve got my driving test on Friday.".replace("’", " "), "life")
    assert M._straight_key(key, "I’ve got my driving test on Friday.") == M._key_for("I’ve got my driving test on Friday.", "life")
    assert M._straight_key(key, "I’ve got my driving test on Monday now.") is None
    assert M._straight_key("home", "He lives in King’s Lynn.") is None
    assert M._straight_key("life:" + "0" * 16, "No marks here at all.") is None


def test_two_threads_meet_at_the_further_state(tmp_path):
    path = tmp_path / "memory.sqlite3"
    shutil.copy(FIXTURE, path)
    db = sqlite3.connect(path)
    # the straight copy was asked about, the curly (older) one not: she has asked, and does not ask again
    db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text = ?", (START + 7200, LINES[2]))
    db.commit()
    db.close()
    store = M.MemoryStore(path, clock=lambda: START + DAY)
    [thread] = [t for t in store.threads() if "driving" in t.text]
    assert (thread.text, thread.state, thread.asked_at, thread.said_at) == (LINES[1], "asked", START + 7200, START + 60)
    store.close()


def test_a_person_typed_with_two_marks_is_one_person(tmp_path):
    # round 17: a person's key is the name with its marks straightened; a store from before holds both spellings
    path = tmp_path / "memory.sqlite3"
    shutil.copy(FIXTURE, path)
    db = sqlite3.connect(path)
    db.execute("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:o’neil', 'person', 'O’Neil is his boss.', ?, 'O’Neil')", (START,))
    db.execute("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:o''neil', 'person', 'O''Neil is his old boss.', ?, 'O''Neil')", (START + 60,))
    db.commit()
    db.close()
    store = M.MemoryStore(path, clock=lambda: START + DAY)
    assert rows(store, "SELECT key, text FROM facts WHERE kind = 'person'") == [("person:o'neil", "O'Neil is his old boss.")]
    assert rows(store, "SELECT key, text FROM fact_history") == [("person:o'neil", "O’Neil is his boss.")]
    assert store.people() == {"o'neil": "old boss"}
    store.learn_from("My boss O’Neil is strict.", at=START + DAY)
    assert [f.key for f in store.facts() if f.kind == "person"] == ["person:o'neil"]
    store.close()


def test_a_store_re_keyed_by_the_first_pass_gets_the_people_pass(tmp_path):
    path = tmp_path / "memory.sqlite3"
    shutil.copy(FIXTURE, path)
    db = sqlite3.connect(path)
    db.execute("INSERT INTO meta (name, value) VALUES ('straight_keys', '1')")
    db.execute("INSERT INTO facts (key, kind, text, at, person) VALUES ('person:d’angelo', 'person', 'D’Angelo is his friend.', ?, 'D’Angelo')", (START,))
    db.commit()
    db.close()
    store = M.MemoryStore(path, clock=lambda: START + DAY)
    assert rows(store, "SELECT key FROM facts WHERE kind = 'person'") == [("person:d'angelo",)]
    store.close()
