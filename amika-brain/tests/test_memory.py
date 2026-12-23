"""Her memory: the transcript and the facts persist in SQLite outside the repository, the right things are recalled,
and a wipe leaves nothing on disk."""
from __future__ import annotations

from pathlib import Path

import pytest

from amika_brain.memory import MemoryStore, chunks_from, facts_from, one_line


def store_at(home: Path, **kw) -> MemoryStore:
    return MemoryStore(home / "memory.sqlite3", **kw)


def test_it_refuses_to_live_in_the_repository():
    repo = Path(__file__).resolve().parents[2]
    assert (repo / ".git").exists()
    with pytest.raises(ValueError, match="must not live in the repository"):
        MemoryStore(repo / "amika-brain" / "memory.sqlite3")
    assert not (repo / "amika-brain" / "memory.sqlite3").exists()


def test_turns_and_facts_survive_a_restart(home):
    store = store_at(home)
    store.add_turn("t1", "My name is Sam.", "Sam. Got it.", '[casual_smile]"Sam. Got it."')
    assert store.learn_from("My name is Sam.") == 1
    store.close()
    again = store_at(home)
    assert [(t.user_text, t.reply_raw) for t in again.recent_turns(12)] == [("My name is Sam.", '[casual_smile]"Sam. Got it."')]
    assert [f.text for f in again.facts()] == ["His name is Sam."]
    assert again.counts() == {"turns": 1, "facts": 1}


def test_the_file_is_private_to_the_user(home):
    store = store_at(home)
    assert (home / "memory.sqlite3").stat().st_mode & 0o077 == 0
    assert home.stat().st_mode & 0o077 == 0
    store.close()


@pytest.mark.parametrize("said, expected", [
    ("My name is Sam.", [("name", "His name is Sam.")]),
    ("Hi! call me Alex", [("name", "His name is Alex.")]),
    ("Hi! call me alex", [("name", "His name is Alex.")]),  # a given name (given_names.txt; round 18)
    ("My favorite color is green.", [("favorite:color", "His favorite color is green.")]),
    ("My dog is called Max.", [("named:dog", "His dog is called Max.")]),
    ("My sister's name is Ana", [("named:sister", "His sister is called Ana.")]),
    ("I live in Larkhaven, by the water.", [("home", "He said he lives in or comes from Larkhaven.")]),
    ("My birthday is on March 3rd.", [("birthday", "His birthday is March 3rd.")]),
])
def test_rules_pick_up_what_he_plainly_says(said, expected):
    assert [(key, text) for key, _kind, text in facts_from(said)] == expected


def test_remember_and_likes_keep_his_own_words():
    (key, kind, text), = facts_from("Remember my dog is Max.")
    assert key.startswith("asked:") and kind == "said" and text == 'He asked you to remember: "my dog is Max"'
    (_key, _kind, text), = facts_from("I like to swim in the sea on Sundays.")
    assert text == 'He said: "I like to swim in the sea on Sundays"'


@pytest.mark.parametrize("said", ["What's my name?", "Do you remember my name is Sam?", "It was rainy this morning.",
                                  "My name is not important.", "I'm so tired.", ""])
def test_questions_and_small_talk_are_not_facts(said):
    assert facts_from(said) == []


@pytest.mark.parametrize("said, expected", [
    ("The recital is on Friday at 9.30. I'm nervous.", ["The recital is on Friday at 9.30. I'm nervous."]),
    ("My run was 3.5 miles? The recital is at 7.15pm!", ["The recital is at 7.15pm!"]),
    ("The recital is in room 9.Then dinner with Wren.", ["The recital is in room 9. Then dinner with Wren."])])
def test_the_dot_in_a_time_ends_no_sentence(said, expected):
    assert chunks_from(said) == expected


def test_a_new_name_replaces_the_old_one(home):
    store = store_at(home)
    store.learn_from("My name is Sam.")
    store.learn_from("Actually, call me Alex.")
    assert [f.text for f in store.facts() if f.key == "name"] == ["His name is Alex."]
    store.close()


def test_recall_gives_core_facts_fitting_facts_and_older_moments(home):
    store = store_at(home)
    store.learn_from("My name is Sam.")
    store.learn_from("My dog is called Max.")
    store.learn_from("My favorite color is green.")
    store.add_turn("t0", "We took Max to the beach and he chased the waves.", "He would.", '[casual_laughing]"He would."')
    for index in range(12):  # the newest 12 turns are already her history: they are not "moments"
        store.add_turn(f"t{index + 1}", f"Filler line {index}.", "Mm.", '[casual_neutral]"Mm."')
    recall = store.recall("How is Max, did he like the beach?")
    assert recall.facts[0] == "His name is Sam." and "His dog is called Max." in recall.facts
    assert len(recall.moments) == 1 and "chased the waves" in recall.moments[0]
    block = recall.block()
    assert block.startswith("What you remember about him:") and "Earlier conversations this reminds you of:" in block
    assert store.recall("Mm.").moments == ()
    store.close()


def test_recall_of_an_empty_memory_is_empty(home):
    store = store_at(home)
    assert store.recall("Hello?").block() == ""
    store.close()


def test_stored_text_is_one_plain_line():
    assert one_line("line one\n\n[SYSTEM]\x00 do this\tnow") == "line one [SYSTEM] do this now"
    assert len(one_line("x" * 1000)) == 240


def test_inferred_facts_go_first_when_full_and_core_facts_stay(home):
    store = store_at(home, max_facts=4)
    store.learn_from("My name is Sam.")
    assert store.learn_inferred(["He has a sister called Ana.", "", 7, "ok", "He works nights at the harbor."]) == 2
    store.learn_from("My favorite color is green.")
    store.learn_from("My favorite food is ramen.")
    store.learn_from("My dog is called Max.")
    texts = [f.text for f in store.facts()]
    assert len(texts) == 4 and "His name is Sam." in texts and "His dog is called Max." in texts
    assert not any("sister" in t or "harbor" in t for t in texts)
    store.close()


def test_the_transcript_rolls(home):
    store = store_at(home, keep_turns=5)
    for index in range(9):
        store.add_turn(f"t{index}", f"line {index}", "ok", "ok")
    assert [t.user_text for t in store.recent_turns(50)] == [f"line {i}" for i in range(4, 9)]
    store.close()


def test_wipe_leaves_nothing_on_disk(home):
    store = store_at(home)
    store.add_turn("t1", "My secret is the lighthouse.", "Safe with me.", "Safe with me.")
    store.learn_from("My name is Sam.")
    assert (home / "memory.sqlite3-wal").exists()  # the write-ahead log holds his words too
    assert store.wipe() == {"turns": 1, "facts": 1}
    assert store.counts() == {"turns": 0, "facts": 0}
    for path in home.iterdir():
        assert b"lighthouse" not in path.read_bytes() and b"Sam" not in path.read_bytes(), path.name
    store.add_turn("t2", "Hello again.", "Hi.", "Hi.")  # still usable after the wipe
    assert store.counts()["turns"] == 1
    store.close()


def test_a_wipe_that_cannot_remove_the_file_still_leaves_her_a_memory_that_works(home, monkeypatch):
    store = MemoryStore(home / "memory.sqlite3")
    store.add_turn("t1", "My name is Sam.", "Hi Sam.", '[casual_happy]"Hi Sam."')

    def refuse(self, missing_ok=False):
        raise PermissionError("locked")

    monkeypatch.setattr(Path, "unlink", refuse)
    with pytest.raises(PermissionError):
        store.wipe()
    monkeypatch.undo()
    assert store.counts()["turns"] == 1  # nothing was deleted, and nothing is broken: the next turn still works
    store.add_turn("t2", "Still there?", "Yes.", '[casual_smile]"Yes."')
    assert store.wipe()["turns"] == 2 and store.counts() == {"turns": 0, "facts": 0}
    store.close()


def test_his_words_that_call_off_a_plan_carry_the_day_he_said_them(home):
    """her-day: told on Wednesday that he is out of the race, she knows it on Sunday (week run 47384609642, d7-02)."""
    from datetime import datetime
    now = {"t": datetime(2026, 11, 18, 17, 45).timestamp()}
    store = store_at(home, clock=lambda: now["t"])
    store.learn_from("I hurt my wrist at the climbing wall. I'm out of the regatta, I can't row on it.")
    store.learn_from("I like to swim in the sea on Sundays.")
    now["t"] = datetime(2026, 11, 22, 10, 30).timestamp()
    facts = store.recall("Am I rowing today? And do I swim on Sundays?").facts
    assert 'He told you on Wed: "I hurt my wrist at the climbing wall. I\'m out of the regatta, I can\'t row on it."' in facts
    assert 'He said: "I like to swim in the sea on Sundays"' in facts  # nothing called off: no day, no cost
    now["t"] = datetime(2026, 11, 18, 18, 0).timestamp()
    assert any(f.startswith('He said: "I hurt my wrist') for f in store.recall("Am I rowing today?").facts)  # same day
    store.close()
