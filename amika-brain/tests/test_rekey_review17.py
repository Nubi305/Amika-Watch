"""fable-review-core round 17 on the re-key (4c1116ac): the Python twin of AmikaCoreTests/MemoryRekeyReviewTests.swift
(from docs/reviews/tests-on-parity-guard/FableRound17RekeyTests.swift). Each store is the rows memory.py at 17df1ce7
filed for the made-up lines named in the test, written out as SQL. Made-up text only."""
from __future__ import annotations

import sqlite3
import time

import pytest

from amika_brain import memory as M

START = 1796032800.0
DAY = 86400.0
LONG_LINE = 'I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive me home in the morning after.'

CORRECTED = [
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Monday.', 1796032860.0, '2026-11-30', NULL)",
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:1e8470364ecde98a', 'said', 'Actually my driving test is on Monday now.', 1796032860.0, '2026-11-30', NULL)",
    "INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Friday.', 1796032800.0, 1796032860.0)",
    "INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:a3637609926128d4', 'I’ve got my driving test on Monday.', 1796032800.0, '2026-11-30', 'open', NULL, NULL)",
]

LONG = [
    'INSERT INTO facts (key, kind, text, at, event_on, person) VALUES (\'diet:9b5ef1a0e58415e1\', \'said\', \'They said: "I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole night and my sister had to drive m\', 1796032800.0, NULL, NULL)',
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:ce2ba443f57f7197', 'said', 'I’m allergic to peanuts and also to shellfish and my doctor said that I shouldn’t eat anything with sesame in it because the last time that happened I ended up in the emergency room for the whole nigh', 1796032800.0, NULL, NULL)",
]

APART = [
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:2ed89a34eb9125e7', 'said', 'I can t wait for my exam on Friday.', 1796032860.0, '2026-12-04', NULL)",
    "INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:2ed89a34eb9125e7', 'said', 'I can’t wait for my exam on Friday.', 1796032800.0, 1796032860.0)",
    "INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:2ed89a34eb9125e7', 'I can’t wait for my exam on Friday.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)",
]

CHAIN = [
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:bdaa6a4e7b397b9d', 'said', 'We can’t go to the D Angelo show in Corvane.', 1796032800.0, NULL, NULL)",
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:3c75d33a03415113', 'said', 'We can''t go to the D’Angelo show in Corvane.', 1796032860.0, NULL, NULL)",
]

TWOREADINGS = [
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:c5a902a987b94ddd', 'said', 'We can’t see the dog s vet on Friday, I won t go.', 1796032860.0, '2026-12-04', NULL)",
    "INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('life:c5a902a987b94ddd', 'said', 'We can t see the dog s vet on Friday, I won’t go.', 1796032800.0, 1796032860.0)",
    "INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:c5a902a987b94ddd', 'We can t see the dog s vet on Friday, I won’t go.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)",
]

TWICE = [
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:d0c011ce4f46006c', 'said', 'I''ve got my driving test on Friday.', 1796032800.0, '2026-12-04', NULL)",
    "INSERT INTO facts (key, kind, text, at, event_on, person) VALUES ('life:a3637609926128d4', 'said', 'I’ve got my driving test on Friday.', 1796032860.0, '2026-12-04', NULL)",
    "INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:d0c011ce4f46006c', 'I''ve got my driving test on Friday.', 1796032800.0, '2026-12-04', 'open', NULL, NULL)",
    "INSERT INTO threads (key, text, said_at, event_on, state, asked_at, settled_at) VALUES ('life:a3637609926128d4', 'I’ve got my driving test on Friday.', 1796032860.0, '2026-12-04', 'open', NULL, NULL)",
]


def old(tmp_path, rows, then=()):
    """A store as an old build left it: today's schema, `rows`, and no straight_keys flag."""
    path = tmp_path / "memory.sqlite3"
    M.MemoryStore(path, clock=lambda: START).close()
    db = sqlite3.connect(path)
    for sql in [*rows, "DELETE FROM meta WHERE name = 'straight_keys'", *then]:
        db.execute(sql)
    db.commit()
    db.close()
    return path


def opened(path, at=START + DAY):
    return M.MemoryStore(path, clock=lambda: at)


def holding(store, word):
    return [t for t in [f.text for f in store.facts()] + [h.text for h in store.history()] + [t.text for t in store.threads()]
            if word in t]


def test_17_1_a_corrected_thread_said_again_then_forgotten_is_as_it_was(tmp_path):
    store, line = opened(old(tmp_path, CORRECTED)), "I’ve got my driving test on Friday."
    before = holding(store, "driving")
    store.add_turn("again", line, "Mm.", "Mm.")
    store.learn_from(line, at=START + DAY + 60, turn_id="again")
    assert store.forget_thread(at=START + DAY + 120)
    assert holding(store, "driving") == before


def test_17_2_a_long_allergy_line_cut_before_its_quote_stays_and_is_held_twice_written_down(tmp_path):
    """Written down, not fixed: the line was cut at 240 characters, so the words its old key was made from are gone
    and no reading of what is left gives that key. Said again, it is held twice (today's behaviour)."""
    store = opened(old(tmp_path, LONG))
    store.learn_from(LONG_LINE, at=START + DAY + 60)
    assert len([f for f in store.facts() if f.key.startswith("diet:")]) == 2


def test_17_3_two_different_sentences_both_stay_facts(tmp_path):
    store = opened(old(tmp_path, CHAIN))
    assert len([f for f in store.facts() if "Angelo" in f.text]) == 2
    assert store.history() == []


def test_17_4_a_fact_is_not_moved_off_its_own_words_key(tmp_path):
    store = opened(old(tmp_path, APART))
    store.learn_from("I can t wait for my exam on Friday.", at=START + DAY + 60)
    assert len([f for f in store.facts() if "exam" in f.text]) == 1
    assert len([t for t in store.threads() if "exam" in t.text]) == 1


def test_17_5_the_key_is_the_facts_own_words_in_both_ports(tmp_path):
    store = opened(old(tmp_path, TWOREADINGS))
    assert [f.key for f in store.facts()] == [M._key_for("We can’t see the dog s vet on Friday, I won t go.", "life")]
    assert [t.key for t in store.threads()] == [f.key for f in store.facts()]


def test_an_error_part_way_leaves_the_old_store(tmp_path):
    path = old(tmp_path, TWICE, then=["CREATE TRIGGER stop BEFORE DELETE ON threads BEGIN SELECT RAISE(ABORT, 'disk full'); END"])

    def rows():
        db = sqlite3.connect(path)
        try:
            return [r for t in ("facts", "threads", "meta") for r in db.execute(f"SELECT * FROM {t} ORDER BY 1")]
        finally:
            db.close()

    before = rows()
    with pytest.raises(sqlite3.DatabaseError):
        opened(path)
    assert rows() == before
    db = sqlite3.connect(path)
    db.execute("DROP TRIGGER stop")
    db.commit()
    db.close()
    store = opened(path)
    assert len(store.facts()) == 1 and len(store.threads()) == 1


def test_a_store_at_the_cap_with_a_long_history_opens_quickly(tmp_path):
    """Review (e): at the cap with 50,000 history rows the first open took 5.6 to 6.3 s, one history scan a move; the
    index on fact_history (key) makes it one look-up. Linux; a phone is not measured."""
    path = tmp_path / "memory.sqlite3"
    M.MemoryStore(path, clock=lambda: START).close()
    db = sqlite3.connect(path)
    facts, history = [], []
    syllables = "ba be bi bo bu da de di do du fa fe fi fo fu ga ge gi go gu ka ke ki ko ku la le li lo lu ma me mi mo mu na ne ni no nu pa pe pi po pu".split()
    for i in range(2000):
        name = syllables[i % 45] + syllables[i // 45] + "ran"  # made up: "babaran", "bebaran", ...
        words = f"I’ve got my {name} exam on Friday."
        key = M._key_for(words.replace("’", " "), "life")
        facts.append((key, "said", words, START))
        history += [(key, "said", f"I’ve got my {name} exam on Friday, take {j}.", START - j, START) for j in range(25)]
    db.executemany("INSERT INTO facts (key, kind, text, at) VALUES (?, ?, ?, ?)", facts)
    db.executemany("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES (?, ?, ?, ?, ?)", history)
    db.execute("DELETE FROM meta WHERE name = 'straight_keys'")
    db.commit()
    db.close()
    began = time.monotonic()
    store = opened(path)
    took = time.monotonic() - began
    assert len(store.facts()) == 2000 and all(f.key != M._key_for(f.text.replace("’", " "), "life") for f in store.facts())
    assert took < 2.0, took


def test_17b_1_two_spellings_of_one_letter_are_both_straightened(tmp_path):
    """Review 17b-1 (Swift held the two keys as one String): "é" as one code point and as e + combining acute are two
    keys, each straightened."""
    rows = [f"INSERT INTO facts (key, kind, text, at, person) VALUES ('{k}', 'person', '{t}', 10, 'x')"
            for k, t in (("person:josé’", "José’ is their friend."), ("person:josé’", "José’ is their mate."))]
    store = opened(old(tmp_path, rows))
    assert sorted(f.key for f in store.facts()) == sorted(["person:josé'", "person:josé'"])
