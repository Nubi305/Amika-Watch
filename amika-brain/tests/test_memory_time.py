"""Facts that know their time (docs/briefs/memory-time.md): each fact links to the turn his words came from and keeps
the window its words were true in; a correction closes the old window instead of deleting it; what her mind drew is
suspected until drawn again, his own words are confirmed and, said again a day later, established; she counts how
often she used each one. Fixed clock (R-024); every person and fact is made up (D-009)."""
from __future__ import annotations

import sqlite3
from datetime import datetime

import pytest

from amika_brain.memory import MemoryStore, Window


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
def store(home):
    clock = Clock("2026-11-02")
    s = MemoryStore(home / "memory.sqlite3", clock=clock)
    s.test_clock = clock  # type: ignore[attr-defined]
    yield s
    s.close()


def told(store: MemoryStore, turn_id: str, text: str, reply: str = "Oh, nice.") -> None:
    store.add_turn(turn_id, text, reply, f'[casual_smile]"{reply}"')
    store.learn_from(text, turn_id=turn_id)


def test_a_fact_links_to_the_turn_his_words_came_from(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    why = store.why("work")
    assert why is not None and why.text == 'About their work, they said: "I work at Fennick Bakery"'
    assert why.turn_id == "t-1" and why.turn == "I work at Fennick Bakery."
    assert why.valid_from == why.said_at == at("2026-11-02") and why.seen == 1 and why.used == 0
    assert why.sure == "confirmed" and why.before == ()
    assert store.why("home") is None


def test_the_same_words_again_keep_their_window_and_turn_and_a_day_later_are_established(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.test_clock.set("2026-11-02", "21:00")
    told(store, "t-2", "I work at Fennick Bakery.")
    why = store.why("work")
    assert why.turn_id == "t-1" and why.valid_from == at("2026-11-02") and why.said_at == at("2026-11-02", "21:00")
    assert why.seen == 2 and why.sure == "confirmed"  # the same evening is not a day later
    store.test_clock.set("2026-11-04")
    told(store, "t-3", "I work at Fennick Bakery.")
    why = store.why("work")
    assert why.seen == 3 and why.sure == "established" and why.turn_id == "t-1"


def test_a_correction_closes_the_old_window_instead_of_deleting_it(store):
    told(store, "t-1", "I live in Marrowby.")
    store.test_clock.set("2026-11-20")
    told(store, "t-2", "I moved to Castlebrook last week.")
    why = store.why("home")
    assert "Castlebrook" in why.text and why.turn_id == "t-2" and why.valid_from == at("2026-11-20")
    assert why.sure == "confirmed" and why.seen == 1
    assert why.before == (Window("They said they live in or come from Marrowby.", at("2026-11-02"), at("2026-11-20"), "changed"),)
    assert [f.text for f in store.history()] == ["They said they live in or come from Marrowby."]  # never in her prompt
    assert "Marrowby" not in store.recall("Where do I live?").block()


def test_a_contradiction_the_rules_settle_keeps_its_window_and_why(store):
    told(store, "t-1", "I play football at Gorse Park on Tuesday evenings.")
    store.test_clock.set("2026-11-09")
    told(store, "t-2", "Football at Gorse Park moved to Thursday evenings.")
    closed = [w for f in store.facts() if f.key.startswith("life:") for w in store.why(f.key).before]
    retired = store.db.execute("SELECT text, valid_from, replaced_at, why, turn_id FROM fact_history").fetchall()
    assert retired == [("I play football at Gorse Park on Tuesday evenings.", at("2026-11-02"), at("2026-11-09"), "changed", "t-1")]
    # the window is before the words that replaced it: "which days did I use to play?" finds it, and forgetting them takes it
    assert [(w.text, w.why) for w in closed] == [("I play football at Gorse Park on Tuesday evenings.", "changed")]


def test_what_her_mind_drew_is_suspected_until_drawn_again_later(store):
    store.add_turn("t-1", "Off to the bakery early again.", "Early starts!", '[casual]"Early starts!"')
    store.learn_inferred(["He works early shifts at a bakery."], said="Off to the bakery early again.", turn_id="t-1")
    key = next(f.key for f in store.facts() if f.kind == "learned")
    assert store.why(key).sure == "suspected" and store.why(key).turn_id == "t-1"
    store.learn_inferred(["He works early shifts at a bakery."], said="Off to the bakery early again.")
    assert store.why(key).sure == "suspected"  # the same moment again is no new evidence
    store.test_clock.set("2026-11-05")
    store.learn_inferred(["He works early shifts at a bakery."], said="Bakery shift at five again, ugh.")
    assert store.why(key).sure == "confirmed" and store.why(key).seen == 3


def test_she_counts_each_use_only_when_the_recall_is_hers(store):
    told(store, "t-1", "My sister Odile is a nurse.")
    store.recall("How is my sister doing?", mark=False)
    assert store.why("person:odile").used == 0
    store.test_clock.set("2026-11-03")
    store.recall("How is my sister doing?")
    store.recall("Is Odile still a nurse?")
    why = store.why("person:odile")
    assert why.used == 2 and why.used_at == at("2026-11-03")


def test_new_words_start_a_new_window_with_no_uses(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.recall("Where do I work?")
    assert store.why("work").used == 1
    store.test_clock.set("2026-11-10")
    told(store, "t-2", "I quit Fennick Bakery and I work at Lantern Books now.")
    why = store.why("work")
    assert "Lantern" in why.text and why.used == 0 and why.seen == 1 and why.turn_id == "t-2"
    assert [w.why for w in why.before] == ["changed"] and why.before[0].valid_from == at("2026-11-02")


def test_an_older_file_opens_with_each_window_from_when_its_fact_was_last_said(home):
    path = home / "memory.sqlite3"
    db = sqlite3.connect(path)
    db.executescript("""
        CREATE TABLE turns (id INTEGER PRIMARY KEY AUTOINCREMENT, turn_id TEXT NOT NULL, at REAL NOT NULL,
            kind TEXT NOT NULL DEFAULT 'talk', user_text TEXT NOT NULL, reply_text TEXT NOT NULL, reply_raw TEXT NOT NULL);
        CREATE TABLE facts (id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL UNIQUE, kind TEXT NOT NULL,
            text TEXT NOT NULL, at REAL NOT NULL, event_on TEXT, person TEXT, vec BLOB);
        CREATE TABLE fact_history (id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL, kind TEXT NOT NULL,
            text TEXT NOT NULL, at REAL NOT NULL, replaced_at REAL NOT NULL);
        CREATE TABLE meta (name TEXT PRIMARY KEY, value TEXT NOT NULL);
        INSERT INTO meta VALUES ('life', '1'), ('straight_keys', '2'), ('told', '2');
        INSERT INTO facts (key, kind, text, at) VALUES ('work', 'core', 'He works at Fennick Bakery.', 1790000000.0);
        INSERT INTO facts (key, kind, text, at) VALUES ('learned:bakery', 'learned', 'He bakes bread at dawn.', 1790000100.0);
        INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES ('work', 'core', 'They work at Pell Mill.', 1780000000.0, 1790000000.0);
    """)
    db.commit()
    db.close()
    store = MemoryStore(path, clock=lambda: at("2026-11-02"))
    try:
        work, bread = store.why("work"), store.why("learned:bakery")
        assert (work.valid_from, work.sure, work.seen, work.used, work.turn_id) == (1790000000.0, "confirmed", 1, 0, None)
        assert (bread.valid_from, bread.sure) == (1790000100.0, "suspected")
        assert work.before == (Window("They work at Pell Mill.", 1780000000.0, 1790000000.0, "changed"),)
    finally:
        store.close()


def test_delete_all_and_forget_leave_no_closed_window_behind(store):
    told(store, "t-1", "I've got my driving test on Friday.")
    store.test_clock.set("2026-11-03")
    told(store, "t-2", "Actually my driving test is on Thursday now.")
    assert store.threads() and store.db.execute("SELECT COUNT(*) FROM fact_history").fetchone()[0] == 1
    assert store.forget_thread()
    assert [t.text for t in store.threads()] == ["I've got my driving test on Friday."]
    assert store.db.execute("SELECT COUNT(*) FROM fact_history").fetchone()[0] == 0
    told(store, "t-4", "I live in Marrowby.")
    told(store, "t-5", "I moved to Castlebrook.")
    assert store.db.execute("SELECT COUNT(*) FROM fact_history").fetchone()[0] == 1
    store.wipe()
    assert store.db.execute("SELECT COUNT(*) FROM fact_history").fetchone()[0] == 0
    assert store.facts() == [] and store.why("home") is None


def test_her_reply_never_writes_a_fact(store):
    store.add_turn("t-1", "Guess where I am.", "You live in Paris now, right?", '[casual]"You live in Paris now, right?"')
    store.learn_from("Guess where I am.", turn_id="t-1")
    store.learn_inferred(["He lives in Paris."], said="Guess where I am.", turn_id="t-1")
    assert store.facts() == []


def test_where_did_i_live_before_reads_the_closed_window(store):
    told(store, "t-1", "I live in Marrowby.")
    store.test_clock.set("2026-11-20")
    told(store, "t-2", "I moved to Castlebrook last week.")
    store.test_clock.set("2026-11-25")
    block = store.recall("Where did I live before?").block()
    assert "- No longer true (until 2026-11-20): They said they live in or come from Marrowby." in block
    assert "Castlebrook" in block
    assert "Marrowby" not in store.recall("Where do I live?").block()  # only a question about before reads history
    assert "Marrowby" not in store.recall("I lived there before, you know.").block()  # not a question


def test_what_was_my_old_job_reads_the_closed_job_and_never_a_merged_one(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.test_clock.set("2026-11-10")
    told(store, "t-2", "I quit Fennick Bakery and I work at Lantern Books now.")
    store.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at, why) VALUES "
                     "('life:x', 'said', 'My job at Pell Mill was dull.', 1.0, 2.0, 'merged')")
    block = store.recall("What was my old job?").block()
    assert 'No longer true (until 2026-11-10): About their work, they said: "I work at Fennick Bakery"' in block
    assert "Pell Mill" not in block


def test_she_checks_a_fact_her_mind_drew_lightly_and_once_a_month(store):
    store.add_turn("t-1", "Off to the bakery early again.", "Early starts!", '[casual]"Early starts!"')
    store.learn_inferred(["He works early shifts at a bakery."], said="Off to the bakery early again.", turn_id="t-1")
    store.test_clock.set("2026-11-03")
    looked = store.recall("Any tips for early shifts at the bakery?", mark=False)
    assert looked.check.startswith("You are not sure this is still true") and "They work early shifts at a bakery." in looked.check
    key = next(f.key for f in store.facts() if f.kind == "learned")
    assert store.db.execute("SELECT checked_at FROM facts WHERE key = ?", (key,)).fetchone()[0] is None
    first = store.recall("Any tips for early shifts at the bakery?")
    assert first.check == looked.check and first.block().endswith(first.check)
    store.test_clock.set("2026-11-20")
    assert store.recall("Any tips for early shifts at the bakery?").check == ""  # checked this month
    store.test_clock.set("2026-12-04")
    assert store.recall("Any tips for early shifts at the bakery?").check != ""


def test_his_own_words_are_stated_but_a_home_he_named_half_a_year_ago_is_checked(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    assert store.recall("Where do I work?").check == ""
    store.test_clock.set("2027-05-10")
    check = store.recall("Where do I work?").check
    assert 'About their work, they said: "I work at Fennick Bakery"' in check
    told(store, "t-2", "I work at Fennick Bakery.")  # he said it again: no longer unsure
    store.test_clock.set("2027-06-20")
    assert store.recall("Where do I work?").check == ""


def test_no_check_after_words_of_crisis_or_beside_a_follow_up(store):
    store.add_turn("t-1", "Off to the bakery early again.", "Early starts!", '[casual]"Early starts!"')
    store.learn_inferred(["He works early shifts at a bakery."], said="Off to the bakery early again.", turn_id="t-1")
    store.test_clock.set("2026-11-03", "09:00")
    store.add_turn("t-2", "I want to die.", "I'm here with you.", '[care]"I\'m here with you."')
    assert store.recall("Any tips for early shifts at the bakery?").check == ""
    store.test_clock.set("2026-11-05")
    told(store, "t-3", "I've got a job interview at the bakery on Friday.")
    store.test_clock.set("2026-11-08", "09:00")
    note = "It is morning. Greet him. If your memory gives you something he told you to ask him about, ask him about it, once."
    got = store.recall(note + " Early shifts at the bakery?", note=True)
    assert got.follow_up and "They work early shifts at a bakery." in got.facts and got.check == ""


# ------------------------------------------------------------------------------------------------- her promises
def test_what_she_said_she_would_do_is_on_her_list_with_its_turn(store):
    told(store, "t-1", "My driving test is on Friday.", "Good luck! I'll ask you how it went on Saturday.")
    told(store, "t-2", "Thanks.", "Any time. Do you want me to remind you?")  # a question is no promise
    told(store, "t-3", "Tell me about Corvin.", "That reminds me of a story. I'll remind you of it later.")  # of: no
    [p] = store.promises()
    assert (p.turn_id, p.n, p.text, p.state, p.at) == ("t-1", 0, "I'll ask you how it went on Saturday.", "open", None)
    assert p.said_at == at("2026-11-02")


def test_promises_in_reads_her_sentences_and_keeps_two_at_most():
    from amika_brain.memory import promises_in
    assert promises_in("Ooh. I’ll check in tomorrow. Let me find out the times. I'll let you know.") == [
        "I’ll check in tomorrow.", "Let me find out the times."]
    assert promises_in("I'll remember that. I'll ask Halden?") == []
    assert promises_in("I'm going to keep an eye on the weather for you.") == ["I'm going to keep an eye on the weather for you."]


def test_she_raises_an_open_promise_half_a_day_later_once(store):
    told(store, "t-1", "Big shift tomorrow.", "I'll check in after your shift.")
    assert store.due_promise() is None  # not straight away
    store.test_clock.set("2026-11-03", "09:00")
    due = store.due_promise()
    assert due is not None and due.turn_id == "t-1"
    assert store.mark_promise(due.turn_id, due.n, "raised") is True
    assert store.due_promise() is None
    assert store.promises()[0].state == "raised" and store.promises()[0].at == at("2026-11-03", "09:00")
    assert store.mark_promise("t-1", 0, "done") is True and store.promises()[0].state == "done"
    assert store.mark_promise("t-1", 0, "lost") is False


def test_no_promise_raised_after_words_of_crisis(store):
    told(store, "t-1", "Exam on Monday.", "I'll ask you how it went on Monday.")
    store.test_clock.set("2026-11-03", "09:00")
    told(store, "t-2", "I want to die.", "I'm here with you.")
    assert store.due_promise() is None
    assert len(store.promises()) == 1  # still on her list


def test_a_promise_lasts_thirty_days_and_goes_with_its_turn(store):
    told(store, "t-1", "Moving flat soon.", "I'll check in when you've moved.")
    told(store, "t-2", "Sore knee.", "Let me look into some stretches.")
    store.mark_promise("t-2", 0, "raised")
    store.cut_turn("t-2", "Let me", '[casual_smile]"Let me"')  # he cut her off: no promise heard
    assert [p.turn_id for p in store.promises()] == ["t-1"]
    store.drop_turn("t-1")
    assert store.promises() == []
    told(store, "t-3", "Garden.", "I'll ask you about the tomatoes.")
    store.test_clock.set("2026-12-03")
    assert store.promises() == []  # past PROMISE_DAYS


def test_delete_all_takes_her_promises_and_their_marks(store):
    told(store, "t-1", "Exam on Monday.", "I'll ask you how it went.")
    store.mark_promise("t-1", 0, "done")
    store.wipe()
    assert store.promises() == []
    assert store.db.execute("SELECT COUNT(*) FROM promise_marks").fetchone()[0] == 0


def test_the_promise_line_names_her_words_and_asks_for_it_once():
    from amika_brain.memory import Promise, promise_line
    line = promise_line(Promise("t-1", 0, "I'll ask you how it went.", 0.0, "open", None))
    assert "\"I'll ask you how it went.\"" in line and "once" in line


# ------------------------------------------------------------------------------------------------- the nightly pass
def test_nightly_closes_a_follow_up_said_a_month_ago(store):
    told(store, "t-1", "My mum's been ill this week.")
    assert [t.state for t in store.threads()] == ["open"]
    store.test_clock.set("2026-11-20")
    assert store.nightly().expired == 0
    store.test_clock.set("2026-12-03")
    done = store.nightly()
    assert done.expired == 1 and [t.state for t in store.threads()] == ["settled"]
    assert store.db.execute("SELECT value FROM meta WHERE name = 'nightly_at'").fetchone()[0] == str(int(at("2026-12-03")))


def test_nightly_folds_the_same_words_into_the_first_he_said(store):
    told(store, "t-1", "I love sourdough bread.")
    store.learn_inferred(["He loves sourdough bread."], turn_id="t-1")
    said = [f for f in store.facts() if f.kind == "said"]
    assert len(said) == 1 and len([f for f in store.facts() if f.kind == "learned"]) == 1
    store.recall("Do I like sourdough bread?")
    done = store.nightly()
    assert done.merged == 1
    left = [f for f in store.facts() if "sourdough" in f.text]
    assert [f.key for f in left] == [said[0].key]
    why = store.why(said[0].key)
    assert why.seen == 2 and why.used == 1
    merged = store.db.execute("SELECT key, why, text FROM fact_history").fetchall()
    assert merged == [(said[0].key, "merged", "They love sourdough bread.")]  # under the fact it repeats
    # a merged copy is never read back as how it was before
    assert store.recall("What bread did I used to love before?").facts[-1].startswith("No longer true") is False


def test_nightly_settles_what_her_mind_drew_of_a_job_he_has_left(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.learn_inferred(["He works long shifts at Fennick Bakery."], turn_id="t-1")
    store.learn_inferred(["He loves the bread at Fennick Bakery."], turn_id="t-1")  # not about his work: stays
    store.test_clock.set("2026-11-10")
    told(store, "t-2", "I quit the bakery, I work at Lantern Books now.")
    assert any("Lantern Books" in f.text for f in store.facts() if f.key == "work")
    done = store.nightly()
    assert done.settled == 1
    texts = [f.text for f in store.facts()]
    assert "They work long shifts at Fennick Bakery." not in texts and "They love the bread at Fennick Bakery." in texts
    assert ("settled", "They work long shifts at Fennick Bakery.") in store.db.execute(
        "SELECT why, text FROM fact_history").fetchall()


def test_nightly_drops_marks_whose_turn_is_gone_and_a_second_run_changes_nothing(store):
    told(store, "t-1", "Exam soon.", "I'll ask you how it went.")
    store.mark_promise("t-1", 0, "raised")
    store.drop_turn("t-1")
    assert store.nightly().marks == 1
    assert store.nightly() == type(store.nightly())(0, 0, 0, 0)


def test_forgetting_a_fact_takes_the_copy_the_nightly_pass_folded_into_it(store):
    told(store, "t-1", "My driving test is on Friday.")
    store.learn_inferred([{"text": "Driving test on Friday.", "date": "2026-11-06"}], turn_id="t-1")
    assert len(store.facts()) == 2
    assert store.nightly().merged == 1
    assert store.forget_thread()
    left = [t for (t,) in store.db.execute("SELECT text FROM facts UNION ALL SELECT text FROM fact_history")]
    assert not any("riving test" in t for t in left), left


# --------------------------------------------------------------------------------------- the review of d80df2d
def test_a_message_with_words_of_crisis_gets_no_check_line_and_counts_nothing(store):
    store.add_turn("t-1", "Off to the bakery early again.", "Early starts!", '[casual]"Early starts!"')
    store.learn_inferred(["He works early shifts at a bakery."], said="Off to the bakery early again.", turn_id="t-1")
    key = next(f.key for f in store.facts() if f.kind == "learned")
    store.test_clock.set("2026-11-03")
    marks = "SELECT checked_at, used FROM facts WHERE key = ?"
    got = store.recall("The early shifts at the bakery make me feel hopeless.")  # not kept yet: this message counts
    assert got.check == "" and "They work early shifts at a bakery." in got.facts
    assert store.db.execute(marks, (key,)).fetchone() == (None, 0)
    flagged = store.recall("Any tips for early shifts at the bakery?", calm=False)  # the crisis screen flagged the turn
    assert flagged.check == "" and store.db.execute(marks, (key,)).fetchone() == (None, 0)
    calm = store.recall("Any tips for early shifts at the bakery?")
    assert calm.check != "" and store.db.execute(marks, (key,)).fetchone() == (at("2026-11-03"), 1)


def test_a_greeting_on_a_turn_the_crisis_screen_flagged_raises_no_follow_up(store):
    told(store, "t-1", "I've got a job interview at the bakery on Friday.")
    store.test_clock.set("2026-11-07", "09:00")
    assert store.recall("Hi!", calm=False).follow_up == ""
    assert [t.state for t in store.threads()] == ["open"]  # not marked asked: it can still come up another day
    assert store.recall("Hi!").follow_up != ""


def test_nightly_keeps_a_dated_follow_up_open_until_three_days_after_its_day(store):
    told(store, "t-1", "My sister's wedding is on December 20th.")
    store.test_clock.set("2026-12-05")  # said a month ago, the day still to come
    assert store.nightly().expired == 0 and [t.state for t in store.threads()] == ["open"]
    store.test_clock.set("2026-12-23")  # three days after: still the day it may be asked
    assert store.nightly().expired == 0
    store.test_clock.set("2026-12-24")
    assert store.nightly().expired == 1 and [t.state for t in store.threads()] == ["settled"]


def test_a_closed_window_reaches_her_prompt_only_while_she_holds_its_fact(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.test_clock.set("2026-11-10")
    told(store, "t-2", "I quit Fennick Bakery and I work at Lantern Books now.")
    assert "Fennick Bakery" in store.recall("What was my old job?").block()
    assert store.retire("work", why="retired")  # the fact itself is gone: no screen shows its windows now
    assert store.history() and "No longer true" not in store.recall("What was my old job?").block()


def test_a_window_said_twice_does_not_crowd_out_the_next(store):
    told(store, "t-1", "I work at Fennick Bakery.")
    store.test_clock.set("2026-11-10")
    told(store, "t-2", "I quit Fennick Bakery and I work at Lantern Books now.")
    until = at("2026-11-10")
    store.db.execute("INSERT INTO fact_history (key, kind, text, at, replaced_at) VALUES "
                     "('work', 'core', 'About their work, they said: \"I work at Fennick Bakery\"', 1.0, ?), "
                     "('work', 'core', 'About their work, they said: \"I work at Pell Mill\"', 1.0, ?)", (until, until - 86400))
    block = store.recall("What was my old job?").block()
    assert block.count("Fennick Bakery\"") == 1 and "Pell Mill" in block
