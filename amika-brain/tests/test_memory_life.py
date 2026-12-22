"""Her memory of his life (docs/briefs/memory-life.md): stemming and everyday synonyms, people, dated events, corrections
that replace what they correct, a fixed budget in her prompt, relevance before recency, Delete All, and nothing of his
words in her logs. All made up."""
from __future__ import annotations

import json
import logging
import sqlite3
from datetime import date, datetime
from pathlib import Path

import pytest

from amika_brain import memory
from amika_brain.memory import MemoryStore, chunks_from, event_date, people_from, stem, stems, tokens, when_label


def at(day: str, clock: str = "19:30") -> float:
    return datetime.fromisoformat(f"{day}T{clock}").timestamp()


class Clock:
    def __init__(self, day: str):
        self.now = at(day)

    def __call__(self) -> float:
        return self.now

    def set(self, day: str, clock: str = "19:30") -> None:
        self.now = at(day, clock)


@pytest.fixture
def life(home):
    clock = Clock("2026-10-19")
    store = MemoryStore(home / "memory.sqlite3", clock=clock)
    store.test_clock = clock  # type: ignore[attr-defined]
    yield store
    store.close()


def tell(store: MemoryStore, day: str, *said: str) -> None:
    store.test_clock.set(day)  # type: ignore[attr-defined]
    for index, text in enumerate(said):
        store.add_turn(f"{day}-{index}", text, "Mm.", "Mm.")
        store.learn_from(text)


# ------------------------------------------------------------------------------------------------ words
@pytest.mark.parametrize("word, root", [("dog's", "dog"), ("dogs", "dog"), ("running", "run"), ("married", "marry"),
                                        ("baking", "bake"), ("stories", "story"), ("planned", "plan"), ("gave", "give"),
                                        ("glass", "glass"), ("bus", "bus"), ("tomatoes", "tomato")])
def test_stemming_finds_the_same_word_in_another_form(word, root):
    assert stem(word) == root


def test_recall_finds_a_word_in_another_form_and_an_everyday_synonym(life):
    tell(life, "2026-10-20", "My dog's vet is on Alder Street and she is lovely.", "My mum Linda lives in Spokane.",
         "I fixed the bike chain this afternoon.")
    assert "vet is on Alder Street" in life.recall("How are the dogs?").block()           # dog's / dogs
    assert "Spokane" in life.recall("Where does my mother live again?").block()           # mother / mum
    assert "Alder" not in life.recall("Where does my mother live again?").block()         # nothing that does not fit


# ------------------------------------------------------------------------------------------------ what he told her
def test_his_life_is_kept_in_his_words_and_questions_and_small_talk_are_not():
    assert chunks_from("My interview at Cedar Labs is on Friday. I'm nervous.") == [
        "My interview at Cedar Labs is on Friday. I'm nervous."]  # how he felt stays with what it is about
    assert chunks_from("Night, Amika.") == [] and chunks_from("What's the weather like?") == []
    assert chunks_from("Long day. I just want to watch a film.") == ["Long day. I just want to watch a film."]


def test_people_by_name_and_relation():
    assert people_from("My sister Nora is a nurse in Denver.", {}) == [("Nora", "sister")]
    assert people_from("My boss there is Priya. She's strict.", {}) == [("Priya", "boss")]
    assert people_from("My team lead is called Marco.", {}) == [("Marco", "team lead")]
    assert people_from("My neighbour Mrs. Okafor gave me tomatoes.", {}) == [("Mrs. Okafor", "neighbour")]
    assert people_from("Jake is my best friend.", {}) == [("Jake", "best friend")]
    assert people_from("Nora has a baby boy called Leo.", {"nora": "sister"}) == [("Leo", "nephew")]
    assert people_from("My mum's lasagne is the best. My dad is retired.", {}) == []


def test_a_relation_word_brings_the_person_to_mind(life):
    tell(life, "2026-10-22", "My sister Nora is a nurse in Denver.", "Nora has a baby boy called Leo. He's eight months old.")
    assert "Leo is his nephew." in life.people().get("leo", "") or life.people()["leo"] == "nephew"
    block = life.recall("What's my nephew's name?").block()
    assert "Leo" in block
    assert "Nora is his sister." in life.recall("What does my sister do for a living?").facts


# ------------------------------------------------------------------------------------------------ events
@pytest.mark.parametrize("said, on, day", [
    ("My interview is on Friday.", "2026-10-21", "2026-10-23"),          # said on a Wednesday
    ("Football is on Friday.", "2026-10-23", "2026-10-23"),              # said on that Friday: today
    ("Nora is coming next Saturday.", "2026-10-24", "2026-10-31"),       # said on a Saturday: a week on
    ("The dentist is tomorrow.", "2026-10-30", "2026-10-31"),
    ("I booked the dentist for November 20th.", "2026-10-30", "2026-11-20"),
    ("Jake is getting married on the 5th of December.", "2026-11-02", "2026-12-05"),
    ("The plumber comes on the 12th.", "2026-11-14", "2026-12-12"),      # the 12th has passed this month
    ("My exam is January 9th.", "2026-11-20", "2027-01-09"),             # next year
])
def test_a_dated_event_gets_its_day_from_when_he_said_it(said, on, day):
    assert event_date(said, date.fromisoformat(on)) == date.fromisoformat(day)


@pytest.mark.parametrize("said", ["My birthday is March 3rd.", "Last Friday was awful.", "I like Fridays.", "No date here."])
def test_no_event_without_a_day_to_come(said):
    assert event_date(said, date(2026, 11, 2)) is None


def test_an_event_is_recallable_on_and_after_its_day(life):
    tell(life, "2026-10-30", "I booked the dentist for November 20th. I've put it off for ages.")
    (fact,) = [f for f in life.facts() if f.event_on]
    assert fact.event_on == "2026-11-20"
    life.test_clock.set("2026-11-01")
    assert "dentist" not in life.recall("What shall we cook tonight?").block()      # weeks before: only when it fits
    assert "[Fri 20 Nov, in 19 days]" in life.recall("When's the dentist?").block()
    for day, label in (("2026-11-20", "today"), ("2026-11-21", "yesterday"), ("2026-11-23", "3 days ago")):
        life.test_clock.set(day)
        block = life.recall("What shall we cook tonight?").block()  # nothing in it is about teeth: the day brings it
        assert f"[Fri 20 Nov, {label}]" in block and "dentist" in block
    life.test_clock.set("2026-12-15")
    assert "dentist" not in life.recall("What shall we cook tonight?").block()
    assert "[Fri 20 Nov, 25 days ago]" in life.recall("How did the dentist go?").block()  # still there when asked


def test_when_label():
    assert when_label(date(2026, 11, 20), date(2026, 11, 18)) == "Fri 20 Nov, in 2 days"
    assert when_label(date(2026, 11, 18), date(2026, 11, 18)) == "Wed 18 Nov, today"


# ------------------------------------------------------------------------------------------------ corrections
def test_a_correction_replaces_what_it_corrects_and_the_old_one_is_history_only(life):
    tell(life, "2026-10-20", "I work at Harbor Books, the bookshop on Alder Street.",
         "I play five-a-side football on Tuesdays with some guys from work.", "I play chess online most nights before bed.")
    tell(life, "2026-11-05", "Big news. I quit Harbor Books. I start at Cedar Labs on Monday, testing their app.")
    tell(life, "2026-11-09", "They moved football to Thursday nights now.")
    block = life.recall("Where do I work, and which night is football?").block()
    assert "Cedar Labs" in block and "Thursday" in block
    assert "Harbor Books, the bookshop" not in block and "Tuesdays" not in block
    assert [f.text for f in life.facts() if f.key == "work"] == ["He works at Cedar Labs now (a new job)."]
    gone = [f.text for f in life.history()]
    assert any("Tuesdays" in t for t in gone) and any("Harbor Books, the bookshop" in t for t in gone)
    assert any("chess" in f.text for f in life.facts())  # "nights" alone did not retire it


def test_i_moved_to_leeds_replaces_where_he_lives(life):
    tell(life, "2026-10-20", "I live in Portland, near the river.")
    tell(life, "2026-11-20", "I moved to Leeds last month.")
    assert [f.text for f in life.facts() if f.key == "home"] == ["He lives in Leeds last month (he moved there)."] or \
        [f.text for f in life.facts() if f.key == "home"][0].startswith("He lives in Leeds")
    assert "Portland" not in life.recall("Where do I live?").block()
    assert any("Portland" in f.text for f in life.history())


def test_history_of_his_life_is_not_a_correction(life):
    tell(life, "2026-10-27", "My friend Jake from college plays guitar in a covers band.")
    tell(life, "2026-11-01", "I grew up in Bend. Moved to Portland for college.")
    assert "guitar" in life.recall("Which of my friends plays guitar?").block() and life.history() == []


def test_what_the_mind_learned_can_be_an_event_a_person_or_a_correction(life):
    tell(life, "2026-10-20", "I play five-a-side football on Tuesdays. My sister Nora is a nurse.")
    life.test_clock.set("2026-11-02")
    assert life.learn_inferred([{"text": "His friend Jake is getting married.", "date": "2026-12-05", "person": "Jake",
                                 "relation": "friend", "corrects": False},
                                {"text": "He plays football on Thursdays now instead.", "date": None, "corrects": True},
                                {"text": "x"}, 7, {"text": 3}, "He has a cat called Pixel.",
                                "His half marathon is on 2026-11-22.",
                                {"text": "Nora works with him.", "person": "Nora", "relation": "coworker"}]) == 6
    facts = {f.text: f for f in life.facts()}
    assert facts["His friend Jake is getting married."].event_on == "2026-12-05" and life.people()["jake"] == "friend"
    assert facts["His half marathon is on 2026-11-22."].event_on == "2026-11-22"  # the day written in the sentence
    assert life.people()["nora"] == "sister"  # who someone is in his own words stays
    assert "He has a cat called Pixel." in facts and not any("Tuesdays" in t for t in facts)  # "instead": a correction


def test_the_minds_corrects_flag_alone_retires_nothing(life):
    tell(life, "2026-10-20", "I got allergic to shrimp as a kid.")
    life.test_clock.set("2026-11-02")
    life.learn_inferred([{"text": "He is allergic to shrimp.", "corrects": True}])
    assert any("shrimp as a kid" in f.text for f in life.facts()) and not life.history()


def test_a_learned_fact_that_repeats_his_own_words_takes_no_room(life):
    tell(life, "2026-10-20", "My mum Linda lives in Spokane. She's a retired teacher.")
    life.learn_inferred(["He says his mum Linda lives in Spokane.", "His mum Linda is a retired teacher in Spokane."])
    life.learn_inferred(["He drives an old red Volvo."])
    lines = life.recall("Where does my mother live?").facts
    assert sum("Spokane" in line for line in lines) == 1 and any(line.startswith("He said:") for line in lines)


def test_a_learned_fact_that_only_adds_the_day_takes_no_room(life):
    """memory-long, learn on, 16/20: "He will drive to Spokane on Saturday 2026-11-14." beside his own words for that
    day took the room of the Volvo (the date's digits made it look new)."""
    tell(life, "2026-10-24", "I drive an old red Volvo. It makes a weird noise in the cold.")
    tell(life, "2026-11-08", "I'm going to drive up to Spokane after the surgery to help her.")
    tell(life, "2026-11-12", "I'm driving up to Spokane on Saturday.")
    life.learn_inferred(["He will drive to Spokane on Saturday 2026-11-14."])
    tell(life, "2026-11-13", "I booked the dentist for November 20th. I've been putting it off for ages.")
    life.learn_inferred(["He will have a dentist appointment on 2026-11-20."])
    life.test_clock.set("2026-11-18")
    lines = life.recall("What kind of car do I drive?").facts  # her budget, BUDGET_TOKENS
    assert any("Volvo" in line for line in lines)
    assert not any("2026-11-14" in line or "2026-11-20" in line for line in lines)


def test_a_learned_fact_in_other_words_for_the_same_thing_takes_no_room(life):
    """memory-long, learn on, q03: "His mother's name is Linda." and "He knows his mother's surgery went well." beside
    his own "mum" words took the room of the day of her surgery."""
    tell(life, "2026-10-25", "My mum Linda lives in Spokane. She's a retired teacher.")
    life.learn_inferred(["His mother's name is Linda."])
    tell(life, "2026-11-07", "My mum's hip surgery is on Thursday. I'm a bit worried.", "My dad passed away five years ago. Mum lives alone now.")
    tell(life, "2026-11-12", "Mum's surgery went well. The surgeon said she'll walk properly in six weeks.")
    life.learn_inferred(["He knows his mother's surgery went well."])
    life.test_clock.set("2026-11-18")
    lines = life.recall("When was Mum's operation?", budget_tokens=95).facts
    assert any("Thursday" in line for line in lines)
    assert not any(line.startswith(("His mother's name", "He knows")) for line in lines)


def test_at_equal_fit_his_own_words_come_before_what_was_learned_from_them(life):
    """memory-long, learn on, AMD runner: "What day did I have that job interview?" fit his interview line and newer
    learned "job" facts equally; the newer learned ones took the room of the day."""
    tell(life, "2026-10-21", "My job interview at Cedar Labs is on Friday.")
    tell(life, "2026-11-05", "I quit Harbor Books today.")
    life.learn_inferred(["He hopes the job interview leads somewhere new."])
    life.test_clock.set("2026-11-15")
    facts = life.recall("When was my job interview?", budget_tokens=25).facts
    assert len(facts) == 1 and "Friday" in facts[0]  # both fit equally; only room for one: his own words


@pytest.mark.parametrize("said, ask, want", [
    ("I'm studying for my accountancy exams every evening.", "Do you remember what I'm revising for?", "accountancy"),
    ("My flatmate Kofi cooks on Sundays.", "What's my roommate called?", "Kofi"),
    ("My granddad Bill grows leeks.", "What does my grandfather grow?", "leeks"),
    ("My stepdad runs a garage.", "What does my stepfather do?", "garage"),
    ("I'm learning Greek on the bus.", "Which language am I studying?", "Greek"),
])
def test_he_asks_in_other_words_for_the_same_thing(life, said, ask, want):
    tell(life, "2026-10-20", said)
    for index in range(12):
        tell(life, "2026-10-21", f"Ordinary thing number {index}.")
    assert want in life.recall(ask).block()


# ------------------------------------------------------------------------------------------------ budget and ranking
def test_her_memory_block_keeps_to_its_budget_and_core_facts_come_first(life):
    tell(life, "2026-10-19", "My name is Sam.")
    for index in range(80):
        tell(life, "2026-10-20", f"My running club met at the park number {index} and we ran the river loop.")
    recall = life.recall("How was running club?", budget_tokens=120)
    assert recall.facts[0] == "His name is Sam."
    assert tokens(recall.block()) <= 120 + 10  # the header and line marks are not counted
    assert 2 <= len(recall.facts) <= 8


def test_relevance_first_then_the_newest(life):
    tell(life, "2026-10-01", "My guitar is a red Fender I bought in college.")
    tell(life, "2026-10-10", "Jake lent me his guitar amp for the weekend.")
    tell(life, "2026-11-10", "I took my guitar amp to the repair shop.")
    facts = life.recall("Tell me about my guitar amp.", budget_tokens=20).facts
    assert len(facts) == 1 and "repair shop" in facts[0]  # both fit equally; only room for one: the newest


def test_a_memory_from_before_is_read_into_his_life_once(home):
    old = sqlite3.connect(home / "memory.sqlite3")
    old.executescript("""CREATE TABLE turns (id INTEGER PRIMARY KEY AUTOINCREMENT, turn_id TEXT NOT NULL, at REAL NOT NULL,
        kind TEXT NOT NULL DEFAULT 'talk', user_text TEXT NOT NULL, reply_text TEXT NOT NULL, reply_raw TEXT NOT NULL);
        CREATE TABLE facts (id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL UNIQUE, kind TEXT NOT NULL,
        text TEXT NOT NULL, at REAL NOT NULL);""")
    old.execute("INSERT INTO turns (turn_id, at, kind, user_text, reply_text, reply_raw) VALUES ('t', ?, 'talk', ?, 'Ok.', 'Ok.')",
                (at("2026-10-20"), "I drive an old red Volvo. It makes a weird noise in the cold."))
    old.commit()
    old.close()
    store = MemoryStore(home / "memory.sqlite3", clock=lambda: at("2026-11-18"))
    assert "Volvo" in store.recall("What car have I got?").block()
    count = store.counts()["facts"]
    store.close()
    again = MemoryStore(home / "memory.sqlite3")
    assert again.counts()["facts"] == count
    again.close()


# ------------------------------------------------------------------------------------------------ by meaning
def test_an_embedding_model_adds_closeness_of_meaning_when_set(life):
    tell(life, "2026-10-21", "I'm allergic to shellfish, shrimp nearly killed me once.", "I hate cilantro, it tastes like soap.")
    life.embed = lambda texts: [[1.0, 0.0] if ("shellfish" in t or "seafood" in t) else [0.0, 1.0] for t in texts]
    assert life.fill_vectors() == 2 and life.fill_vectors() == 0
    assert "shellfish" in life.recall("Can I order the seafood platter?").block()
    life.embed = lambda texts: (_ for _ in ()).throw(RuntimeError("model gone"))
    life.recall("Can I order the seafood platter?")  # words only, no error


# ------------------------------------------------------------------------------------------------ Delete All, logs
def test_delete_all_wipes_his_life_its_history_and_people(life, home):
    tell(life, "2026-10-20", "My sister Nora is a nurse in Denver.", "I work at Harbor Books.")
    tell(life, "2026-11-05", "I quit Harbor Books. I start at Cedar Labs on Monday.")
    life.embed = lambda texts: [[0.5, 0.5] for _ in texts]
    life.fill_vectors()
    assert life.history() and life.people()
    life.wipe()
    assert life.counts() == {"turns": 0, "facts": 0} and life.history() == [] and life.people() == {}
    left = b"".join(p.read_bytes() for p in Path(home).iterdir() if p.is_file())
    for word in (b"Nora", b"Harbor", b"Cedar", b"Denver"):
        assert word not in left


def test_no_word_of_his_reaches_her_log(life, caplog):
    caplog.set_level(logging.DEBUG)
    tell(life, "2026-10-20", "My sister Nora is a nurse in Denver.", "I quit Harbor Books.")
    life.learn_inferred([{"text": "His sister Nora lives in Denver.", "corrects": True}])
    life.recall("Where does my sister live?")
    assert "Nora" not in caplog.text and "Denver" not in caplog.text


def test_the_month_of_the_eval_fits_and_recalls_fast(life):
    import json
    import time

    case = json.loads((Path(__file__).resolve().parents[2] / "testkit/evals/character/cases/memory-long.json").read_text())
    for day in case["days"]:
        tell(life, day["date"], *[user for user, _r, _c in day["said"]])
    life.test_clock.set(case["ask_at"][:10], case["ask_at"][11:])
    started = time.perf_counter()
    for q in case["questions"]:
        assert tokens(life.recall(q["ask"]).block()) <= memory.BUDGET_TOKENS + 10
    assert (time.perf_counter() - started) / len(case["questions"]) < 0.1  # the iPhone's recall gives the Bridge 250 ms
    assert len(stems("the a of")) == 0


# ------------------------------------------------------------------------------------------------ his name (lead's gap audit)
def test_with_no_name_set_her_persona_assumes_no_pronoun():
    import re

    from amika_brain.persona import Persona

    persona = Persona()
    first = persona.stable_prompt().splitlines()[0]
    assert "The person you talk to calls you Amika." in first and "him calls" not in persona.stable_prompt()
    assert "{user_name}" not in persona.stable_prompt()
    assert "You had met the person you talk to online" in persona.stable_prompt()
    assert not re.search(r"\b(He|he|him) calls you\b", persona.stable_prompt())
    assert "Sam calls you Amika." in Persona(user_name="Sam").stable_prompt()


def test_a_name_he_states_fills_her_persona_and_survives_a_restart_but_not_delete_all(tmp_path):
    import asyncio
    from types import SimpleNamespace

    from amika_brain.brain import AmikaBrain
    from amika_brain.memory import stated_name
    from amika_brain.persona import Persona

    assert stated_name("Hi! My name is sam, by the way.") == "Sam"
    assert stated_name("What's my name?") == "" and stated_name("Call me tired.") == ""

    async def go():
        store = MemoryStore(tmp_path / "m.sqlite3", repo_root=tmp_path)
        persona = Persona()
        brain = AmikaBrain(object(), store, persona, learn=False)
        brain._archive(SimpleNamespace(protected=True, complete=True, speech_done=True, reply="Hi Sam!", archived=False,
                                       turn_id="t1", text="My name is Sam.", raw="Hi Sam!", kind="talk"))
        assert persona.user_name == "Sam" and "Sam calls you Amika." in persona.stable_prompt()
        again = Persona()
        AmikaBrain(object(), store, again, learn=False)  # a restart: the name comes back from her memory
        assert again.user_name == "Sam"
        await brain._forget()
        assert persona.user_name == "" and "The person you talk to calls you Amika." in persona.stable_prompt()
        store.close()

    asyncio.run(go())


def test_the_intel_memory_check_embeds_every_fact_again_for_each_model(tmp_path, monkeypatch, capsys):
    import json as _json
    import sys as _sys

    _sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
    import memory_check
    from amika_brain.ollama import Ollama

    sizes = {"a": 3, "b": 5}
    monkeypatch.setattr(Ollama, "embed", lambda self, model, texts, keep_alive="30m": [[1.0] * sizes[model] for _ in texts])
    monkeypatch.setattr(Ollama, "_json", lambda self, *a, **k: {"models": []})
    monkeypatch.setattr(_sys, "argv", ["memory_check", "--embed", "a,b", "--facts", "60", "--json", str(tmp_path / "o.json")])
    assert memory_check.main() == 0
    rows = _json.loads((tmp_path / "o.json").read_text())["rows"]
    assert [r["how"] for r in rows] == ["words only", "words and a", "words and b"]
    assert rows[1]["embedded"] == rows[2]["embedded"] > 50  # the second model did not reuse the first one's vectors
    assert all("error" not in r for r in rows)


def test_a_new_job_makes_the_boss_he_named_before_his_old_boss(life):
    tell(life, "2026-10-20", "I work at Harbor Books. My boss there is Priya.")
    tell(life, "2026-10-28", "I got the job! I work at Cedar Labs now.")
    tell(life, "2026-11-02", "My team lead is called Marco.")
    people = life.people()
    assert people["priya"] == "old boss" and people["marco"] == "team lead"
    assert any(f.text == "Priya is his boss." for f in life.history())
    life.test_clock.set("2026-11-18")
    assert "Priya is his old boss." in life.recall("Who's my boss at the new job?").facts


# ------------------------------------------------------------------------------------------------ F-parity-1404
@pytest.mark.parametrize("text", ["in 5000000 days the comet returns", "in 99999999999999999999 days"])
def test_a_day_past_the_year_9999_is_no_day(text):
    said = date(2026, 12, 6)
    assert event_date(text, said) is None and memory.event_day(text, said) is None and memory.thread_of(text, said) is None
    assert event_date("tomorrow", date(9999, 12, 31)) is None
    assert event_date("in 3 days the comet returns", said) == date(2026, 12, 9)  # a near one still counts


def test_a_far_day_does_not_stop_what_is_learned_from_his_turn(tmp_path):
    store = MemoryStore(tmp_path / "m.db")
    assert store.learn_from("In 5000000 days the comet returns. I love climbing.") > 0
    assert any("climbing" in f.text for f in store.facts())


def test_a_far_day_in_an_old_turn_does_not_stop_the_backfill(tmp_path):
    path = tmp_path / "m.db"
    store = MemoryStore(path)
    store.add_turn("t1", "In 5000000 days the comet returns.", "Wow.", "Wow.")
    store.add_turn("t2", "I love climbing.", "Nice.", "Nice.")
    store.close()
    with sqlite3.connect(path) as db:  # a memory from before her life memory: only rule facts
        db.execute("DELETE FROM meta WHERE name = 'life'")
        db.execute("DELETE FROM facts")
    store = MemoryStore(path)  # opening it runs the backfill
    assert any("climbing" in f.text for f in store.facts())
    store.close()


def _everything(store: MemoryStore) -> list[str]:
    return ([f"fact: {f.text}" for f in store.facts()] + [f"thread: {t.text}" for t in store.threads()]
            + [f"history: {h.text}" for h in store.history()])


@pytest.mark.parametrize("change", ["Actually the interview at the cannery is on Monday now.",
                                    "I'm not going to the interview at the cannery anymore."])
def test_forget_that_after_a_move_or_a_cancel_leaves_nothing_of_it(life, change):
    """Reviewer finding 11-2 (privacy): "Forget that" after he moved or called off an event deleted one key; his
    correcting words stayed in her prompt and the event's first words in fact_history. Now none of it stays."""
    tell(life, "2026-10-19", "I have an interview at the cannery on Friday.")
    tell(life, "2026-10-20", change)
    assert any("cannery" in line for line in _everything(life))
    tell(life, "2026-10-21", "Forget that.")
    assert not [line for line in _everything(life) if "cannery" in line]


def test_forget_that_keeps_other_corrections_and_facts(life):
    """Only his words about the thing he asked her to forget go: another correction, and a fact sharing one word, stay."""
    tell(life, "2026-10-19", "Football is on Tuesday this week.", "I have an interview at the cannery on Friday.",
         "My cousin works at the cannery.")
    tell(life, "2026-10-20", "Actually football is on Thursday now.", "Actually the interview at the cannery is on Monday now.")
    tell(life, "2026-10-21", "Forget that.")
    left = _everything(life)
    assert not [line for line in left if "interview" in line]
    assert any("football is on Thursday" in line for line in left), left
    assert any("cousin" in line for line in left), left


def test_forget_that_takes_the_whole_last_message_and_what_it_moved(life):
    """"That" is the last thing they told her, all of it (review 67): one part kept would be half forgotten."""
    tell(life, "2026-10-19", "I have an interview at the cannery on Friday.")
    tell(life, "2026-10-20", "Actually the interview at the cannery is on Monday now. My sister had a baby girl named Ivy.")
    tell(life, "2026-10-21", "Forget that.")
    left = _everything(life)
    assert not [line for line in left if "cannery" in line], left
    assert not [line for line in left if "Ivy" in line], left


def test_forget_that_on_a_thread_she_asked_about_takes_only_the_moving_sentence_of_another_message(life):
    """The sentence that moved it goes; the rest of that message stays, with no day it no longer says."""
    tell(life, "2026-10-19", "I have an interview at the cannery on Friday.")
    tell(life, "2026-10-20", "Actually the interview at the cannery is on Monday now. My sister had a baby girl named Ivy.")
    life.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text LIKE 'I have an interview%'", (life.clock() + 3600,))
    tell(life, "2026-10-21", "Forget that.")
    left = _everything(life)
    assert not [line for line in left if "cannery" in line], left
    ivy = [f for f in life.facts() if "Ivy" in f.text and f.kind == "said"]
    assert ivy and ivy[0].event_on is None and "Monday" not in ivy[0].text, ivy


NEW_JOB = "I'm starting at Halden next Monday. My first day is going to be scary."
OLD_JOB = "I work at Harbor Books. My boss there is Priya."


def _words(store: MemoryStore, *words: str) -> list[str]:
    return [line for line in _everything(store) if any(w in line for w in words)]


def test_forget_that_after_a_new_job_brings_the_old_job_and_boss_back(life):
    tell(life, "2026-10-19", OLD_JOB)
    before = {f.key: f.text for f in life.facts() if f.key in ("work", "person:priya")}
    tell(life, "2026-10-20", NEW_JOB)
    assert any("Halden" in f.text for f in life.facts() if f.key == "work")
    tell(life, "2026-10-20", "Forget that.")
    after = {f.key: f.text for f in life.facts() if f.key in ("work", "person:priya")}
    assert after == before  # "I work at Harbor Books", and "Priya is his boss." again
    assert not _words(life, "Halden", "first day")
    assert not [h for h in life.history() if h.key in ("work", "person:priya")]


def test_forget_that_after_a_move_brings_the_old_home_back(life):
    tell(life, "2026-10-19", "I live in Leeds.")
    home = [f.text for f in life.facts() if f.key == "home"]
    tell(life, "2026-10-20", "I've moved to Porto, the movers come back on Friday. The flat is tiny.")
    assert any("Porto" in f.text for f in life.facts() if f.key == "home")
    tell(life, "2026-10-20", "Forget that.")
    assert [f.text for f in life.facts() if f.key == "home"] == home and home
    assert not _words(life, "Porto", "movers")


def test_forget_that_with_no_job_before_restores_nothing(life):
    tell(life, "2026-10-20", NEW_JOB)
    tell(life, "2026-10-20", "Forget that.")
    assert not [f for f in life.facts() if f.key == "work"] and not _words(life, "Halden")


def test_forget_that_after_a_newer_job_takes_the_newer_one(life):
    """The last thing told goes, not the plan told before it (review 67: the earlier plan went instead)."""
    tell(life, "2026-10-19", OLD_JOB)
    tell(life, "2026-10-20", NEW_JOB)
    tell(life, "2026-10-21", "I'm starting at Marlow Foods on Friday.")
    tell(life, "2026-10-21", "Forget that.")
    assert [f.text for f in life.facts() if f.key == "work"] == ["He works at Halden now (a new job)."]
    assert not _words(life, "Marlow")
    assert any("Harbor Books" in h.text for h in life.history())  # replaced before by Halden, which is still so


def test_forget_that_on_the_older_job_she_asked_about_keeps_the_newer_one(life):
    tell(life, "2026-10-19", OLD_JOB)
    tell(life, "2026-10-20", NEW_JOB)
    tell(life, "2026-10-21", "I'm starting at Marlow Foods on Friday.")
    life.db.execute("UPDATE threads SET state = 'asked', asked_at = ? WHERE text LIKE '%Halden%'", (life.clock() + 60,))
    tell(life, "2026-10-22", "Forget that.")
    assert [f.text for f in life.facts() if f.key == "work"] == ["He works at Marlow Foods now (a new job)."]
    assert not _words(life, "Halden")
    assert any("Harbor Books" in h.text for h in life.history())


def test_forget_that_twice_does_nothing_the_second_time(life):
    tell(life, "2026-10-19", OLD_JOB)
    tell(life, "2026-10-20", NEW_JOB)
    tell(life, "2026-10-20", "Forget that.")
    once = _everything(life)
    tell(life, "2026-10-20", "Forget that.")
    assert _everything(life) == once


def test_forget_that_takes_a_move_said_in_the_same_message(life):
    """Both were the last thing they told her: neither stays (review 67)."""
    tell(life, "2026-10-20", "I moved to Leeds. My mum's been ill.")
    tell(life, "2026-10-20", "Forget that.")
    assert not _words(life, "Leeds", "ill")


@pytest.mark.parametrize("said, fact", [
    ("I moved to Leeds last week and the new flat is lovely.", "He lives in Leeds (he moved there)."),
    ("I've moved to Porto on Friday.", "He lives in Porto (he moved there)."),
    ("I moved to The Hague.", "He lives in The Hague (he moved there)."),
    ("I moved to Stoke on Trent.", "He lives in Stoke on Trent (he moved there)."),
    ("I live in Leeds with my girlfriend.", "He said he lives in or comes from Leeds."),
    ("I live in Newcastle upon Tyne now.", "He said he lives in or comes from Newcastle upon Tyne."),
    ("I am from Leeds and proud of it.", "He said he lives in or comes from Leeds."),
    ("I'm starting at Halden and I'm scared.", "He works at Halden now (a new job)."),
    ("I'm starting at Marlow Foods in two weeks.", "He works at Marlow Foods now (a new job)."),
    # round 14-4: "and" and "on the" join names too; they end the place only before a word in lower case or "I"
    ("I've moved to Brighton and Hove.", "He lives in Brighton and Hove (he moved there)."),
    ("I moved to Stow on the Wold last week.", "He lives in Stow on the Wold (he moved there)."),
    ("I live in Trinidad and Tobago.", "He said he lives in or comes from Trinidad and Tobago."),
    ("I'm starting at Marks and Spencer next Monday.", "He works at Marks and Spencer now (a new job)."),
    ("I'm starting at Bed Bath and Beyond in two weeks.", "He works at Bed Bath and Beyond now (a new job)."),
    ("I moved to Leeds and the flat is tiny.", "He lives in Leeds (he moved there)."),
    ("I moved to Leeds and I love it.", "He lives in Leeds (he moved there)."),
    ("I moved to Porto on the 5th.", "He lives in Porto (he moved there)."),
    ("I live in Leeds and", "He said he lives in or comes from Leeds."),
])
def test_a_place_or_a_new_employer_ends_at_the_place(said, fact):
    # lead, 2026-12-06: the move rule filed "Leeds last week and the new flat is lovel" as his home.
    kept = [text for key, _kind, text in memory.facts_from(said) if key in ("home", "work")]
    assert kept == [fact]


_I_AM = ["I'm", "I am", "i 'm", "I’m"]  # the curly one is what an iPhone keyboard types (Smart Punctuation)
_I_HAVE = ["I've", "I have", "i 've", "I’ve"]


@pytest.mark.parametrize("said, key, fact", [
    ("{} from York.", "home", "He said he lives in or comes from York."),
    ("{} starting at Halden next Monday.", "work", "He works at Halden now (a new job)."),
    ("{} called Sam.", "name", "His name is Sam."),
])
@pytest.mark.parametrize("i_am", _I_AM)
def test_every_rule_that_reads_i_am_takes_each_way_of_writing_it(said, key, fact, i_am):
    # lead, 2026-12-06: "I'm from York" gave no home fact; only "i 'm from" matched.
    assert [text for k, _kind, text in memory.facts_from(said.format(i_am)) if k == key] == [fact]


@pytest.mark.parametrize("i_have", _I_HAVE)
def test_a_move_takes_each_way_of_writing_i_have(i_have):
    kept = [text for k, _kind, text in memory.facts_from(f"{i_have} moved to Leeds.") if k == "home"]
    assert kept == ["He lives in Leeds (he moved there)."]


@pytest.mark.parametrize("name_is", ["My name is", "My name's", "My name’s", "my name 's"])
def test_his_name_takes_each_way_of_writing_name_is(name_is):
    assert [t for k, _kind, t in memory.facts_from(f"{name_is} Sam.") if k == "name"] == ["His name is Sam."]


@pytest.mark.parametrize("i_am", _I_AM)
def test_feelings_plans_and_called_off_plans_take_each_way_of_writing_i_am(i_am):
    assert memory._feels(f"{i_am} so nervous about tomorrow.")
    assert memory._PLAN_TODAY.search(f"{i_am} seeing Nora tonight.")
    assert memory._CANCEL.search(f"{i_am} out of the 10k.")
    assert memory.thread_of(f"{i_am} moving house in spring.", date(2026, 12, 6)) == (None, "undated")


def test_a_word_with_i_inside_is_not_i_am():
    assert [t for k, _kind, t in memory.facts_from("Tim moved to Leeds. Kim's from York.") if k == "home"] == []


def test_forget_that_after_the_new_job_was_said_twice_brings_the_old_job_back(life):
    # round 14-2: the second saying moved the fact's time; what the new job replaced is still the old job.
    tell(life, "2026-10-19", OLD_JOB)
    before = {f.key: f.text for f in life.facts() if f.key in ("work", "person:priya")}
    tell(life, "2026-10-20", NEW_JOB, "I'm starting at Halden next Monday.")
    tell(life, "2026-10-20", "Forget that.")
    assert {f.key: f.text for f in life.facts() if f.key in ("work", "person:priya")} == before
    assert not _words(life, "Halden")


def test_forget_that_reaches_a_move_filed_by_an_earlier_version_of_the_rule(life):
    # round 14-4: before the place ended at the place, the move was filed with the rest of the sentence. The fact
    # written by the forgotten words opens with their place and was written with them, so it is the same fact.
    tell(life, "2026-10-19", "I live in York.")
    tell(life, "2026-10-20", "I've moved to Leeds and the movers come back on Friday. The flat is tiny.")
    moved_at = next(f.at for f in life.facts() if f.key == "home")
    life.learn("home", "core", "He lives in Leeds and the movers come back on Friday (he moved there).", at=moved_at)
    tell(life, "2026-10-20", "Forget that.")
    assert [f.text for f in life.facts() if f.key == "home"] == ["He said he lives in or comes from York."]
    assert not _words(life, "Leeds", "movers")


def test_an_earlier_rules_move_written_at_another_time_is_not_taken(life):
    """Only the fact these words wrote: one with the same opening written at another time is another saying."""
    tell(life, "2026-10-19", "I live in York.")
    tell(life, "2026-10-20", "I've moved to Leeds and the movers come back on Friday. The flat is tiny.")
    moved_at = next(f.at for f in life.facts() if f.key == "home")
    life.learn("home", "core", "He lives in Leeds and the movers come back on Friday (he moved there).", at=moved_at - 86_400)
    tell(life, "2026-10-20", "Forget that.")
    assert [f.text for f in life.facts() if f.key == "home"] == [
        "He lives in Leeds and the movers come back on Friday (he moved there)."]


# ---- round 15 (lead, 2026-12-06): talk is not filed as his name, home or job; each way of writing "I'm" is read; a
# place joined by "and" keeps a name only when the name runs to the end of the clause. Round15WordsTests in Swift.
_TALK = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/talk.json"


def _filed(said):
    return [text for key, _, text in memory.facts_from(said) if key in ("name", "home", "work")]


def test_the_fresh_talk_set_is_almost_never_filed():
    lines = json.loads(_TALK.read_text())["lines"]
    filed = [line for line in lines if _filed(line)]
    assert len(lines) == 30 and len(filed) <= 1, filed


@pytest.mark.parametrize("said", [
    "I'm called every name under the sun.", "My name's mud around here.", "I'm from the future, apparently.",
    "I'm from money.", "I'm from a broken home.", "I'm from here.", "I've moved to Plan B.",
    "I'm starting at Square One again.", "I am from time to time a bit sad.", "Call me sometime.",
    "I live in bosnia and herzegovina."])
def test_talk_is_not_filed(said):
    assert _filed(said) == []


@pytest.mark.parametrize("said,fact", [
    ("Call me Sam.", "His name is Sam."), ("my name is sam", "His name is Sam."), ("My name is Sam Taylor.", "His name is Sam."),
    ("call me zoë please", "His name is Zoë."), ("Hi! My name is sam, by the way.", "His name is Sam."),
    ("Im from Leeds.", "He said he lives in or comes from Leeds."), ("Ive moved to Porto.", "He lives in Porto (he moved there)."),
    ("my names Tobin.", "His name is Tobin."), ("Im starting at Halden next Monday.", "He works at Halden now (a new job)."),
    ("I`m from Leeds.", "He said he lives in or comes from Leeds."), ("I´ve moved to Porto.", "He lives in Porto (he moved there)."),
    ("my name‘s Tobin.", "His name is Tobin."), ("I‘m starting at Halden next Monday.", "He works at Halden now (a new job)."),
    ("I'm from the UK.", "He said he lives in or comes from the UK."),
    ("I live in Bosnia and Herzegovina.", "He said he lives in or comes from Bosnia and Herzegovina."),
    ("I live in Leeds and Work is close.", "He said he lives in or comes from Leeds."),
    ("I've moved to Dover and The flat is tiny.", "He lives in Dover (he moved there)."),
    ("I've moved to Leeds and Nora helped.", "He lives in Leeds (he moved there)."),
    ("I've moved to Brighton and Hove and the movers come back on Friday.", "He lives in Brighton and Hove (he moved there)."),
])
def test_what_he_says_is_filed(said, fact):
    assert _filed(said) == [fact]


@pytest.mark.parametrize("i_am", ["Im", "I`m", "I´m", "I‘m"])
def test_plans_cancels_moves_and_feelings_take_each_spelling(i_am):
    assert memory._PLAN_TODAY.search(f"{i_am} having a scan today.")
    assert memory._CANCEL.search(f"{i_am} out of the 10k.")
    assert memory._ONGOING.search(f"{i_am} moving next month.")
    assert memory._feels(f"{i_am} so nervous.")
    we = i_am.replace("I", "we").replace("m", "re")
    assert memory._CANCEL.search(f"{we} not going.")
    assert memory._CALLED_OFF.search(f"I can{i_am[1:-1]}t make it.")
    assert memory._PLAN_TODAY.search("Ive got my exam today.")
    assert not memory._ONGOING.search("we were moving the sofa.")


# ---- round 15, the lead's call: every rule reads his words with their apostrophe marks straightened, at one entry
# (memory.straight); what she keeps stays as he wrote it. ApostropheMarksTests in Swift.
_DIET_LINES = ["I can’t eat gluten.", "I can´t eat mushrooms.", "I don`t eat pork.", "I can‘t eat shellfish.", "I won´t touch dairy."]
_DISLIKE_LINES = ["I can´t stand olives.", "I don`t like coriander.", "I can‘t bear raw onion.", "I don´t like mushrooms.",
                  "Cheese doesn`t agree with me."]
_DISTRESS_LINES = ["I can’t take it anymore.", "I don´t want to be here anymore.", "I can`t go on.", "I can‘t do this anymore.",
                   "I don´t want to live."]


@pytest.mark.parametrize("said", _DIET_LINES + _DISLIKE_LINES)
def test_what_he_cannot_eat_is_read_whatever_mark_he_types(said):
    assert memory.is_diet(said)
    assert memory.diet_rank(said) == (1 if said in _DISLIKE_LINES else 0)


@pytest.mark.parametrize("said", _DISTRESS_LINES)
def test_words_of_crisis_are_read_whatever_mark_he_types(said):
    assert memory._DISTRESS.search(said)


@pytest.mark.parametrize("said", ["I cant eat gluten.", "I dont eat pork.", "I wont touch dairy.", "Cheese doesnt agree with me.",
                                  "I cant go on.", "I dont want to live."])
def test_the_same_without_an_apostrophe(said):
    assert memory.is_diet(said) or memory._DISTRESS.search(said)


def test_what_she_keeps_stays_as_he_wrote_it():
    assert ("work", "core", "About his work, he said: \"I work at Joe’s Café\"") in memory.facts_from("I work at Joe’s Café.")
    assert any(text == "He said: \"I can’t eat gluten.\"" for _, _, text in memory.facts_from("I can’t eat gluten."))
    assert memory._WORK.search("I work at Joe’s Café").group(1) == "Joe’s Café"
    assert memory.straight("I can’t, I won´t, I don`t, I‘m, Iʼm") == "I can't, I won't, I don't, I'm, I'm"


@pytest.mark.parametrize("he", ["He's", "He’s", "Hes", "He´s"])
def test_the_learn_call_reads_a_pronoun_whatever_mark_he_types(he):
    from amika_brain.about_him import about_him
    said = f"Nora has a baby boy called Leo. {he} eight months old."
    assert about_him("He is eight months old.", said) == "Leo is eight months old."


def test_the_learn_call_gives_back_his_own_characters():
    from amika_brain.about_him import about_him
    said = "My friend Sean O’Neil plays guitar in a covers band."
    assert about_him("He plays guitar in a covers band.", said) == "His friend Sean O’Neil plays guitar in a covers band."
    assert about_him("He is married.", "I’m married, ten years in May.") == "He is married."


def test_each_mark_is_one_character_as_the_apostrophe_is():
    """_Rule gives back his own characters at the straightened match's offsets: each mark maps one code point (and one
    UTF-16 unit, Swift's NSString offsets) to one."""
    marks = [chr(code) for code in memory._MARKS]
    assert len(marks) == 10
    for c in marks:
        assert len(c) == 1 and len(c.encode("utf-16-le")) == 2 and memory.straight(c) == "'"
    text = "".join(f"I{c}m" for c in marks) + "😀 é"
    assert len(memory.straight(text)) == len(text)
    assert len(memory.straight(text).encode("utf-16-le")) == len(text.encode("utf-16-le"))
