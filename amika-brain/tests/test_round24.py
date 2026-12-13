"""Round 24 (lead, item F): a thread settles when he tells how its thing went in a closed past form (memory.py
`told_outcome`), and stays open when he only mentions it. The cases are in tools/round24_sets.py, recorded into
AmikaCore/Tests/AmikaCoreTests/Fixtures/round24.json; MemoryRound24Tests.swift gives the same states in Swift. Bars
(lead): settled when not told at most 1 of 30; settled when told at least 24 of 30. Made-up text only."""
from __future__ import annotations

import importlib.util
import json
from datetime import date
from pathlib import Path

import pytest

from amika_brain import memory as M

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("round24_sets", ROOT / "tools/round24_sets.py")
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
SETS = json.loads(R.FIXTURE.read_text())


def test_the_fixture_is_current():
    fresh = R.record()
    assert {s: {c: [{k: v for k, v in i.items() if k != "got"} for i in items] for c, items in cl.items()} for s, cl in fresh.items()} == \
        {s: {c: [{k: v for k, v in i.items() if k != "got"} for i in items] for c, items in cl.items()} for s, cl in SETS.items()}


def test_each_case_gives_what_was_recorded():
    for side, classes in SETS.items():
        for cls, items in classes.items():
            for item in items:
                assert R.got(item) == item["got"], (side, cls, item["said"])


def test_the_bars():
    told = [i["got"] for items in SETS["told"].values() for i in items]
    not_told = [i["got"] for items in SETS["not_told"].values() for i in items]
    assert len(told) == len(not_told) == 30
    assert "no-thread" not in told + not_told  # every opening line opens its thread
    assert told.count("settled") >= 24  # 30 when recorded (2 before the rule)
    assert not_told.count("settled") <= 1  # 0 when recorded (3 before round 24; 1 before F-3, "moved to January" retired it)


@pytest.mark.parametrize("text, topic, named, told", [
    ("The interview was fine.", {"interview", "bakery"}, False, True),
    ("It went great, I got it!", {"interview"}, True, True),
    ("It went great, I got it!", {"interview"}, False, False),  # a pronoun only right after the thing was named
    ("Still nervous about the interview.", {"interview"}, False, False),  # no outcome form
    ("The interview got moved to next Tuesday.", {"interview"}, False, False),  # moved: not how it went
    ("Was the interview okay, do you think?", {"interview"}, False, False),  # a question
    ("I've got the interview at ten.", {"interview"}, False, False),  # "'ve got" is not a past form
])
def test_told_outcome(text, topic, named, told):
    assert M.told_outcome(text, frozenset(M.stems(" ".join(topic))), named) is told


# F-1 (lead, MUST): the told sentence's owner. Another person's possessive before the thing never settles his thread; a
# first-person word in the clause keeps it his. MemoryRound24Tests.swift holds the same cases.
F1 = [
    ("Dev's interview went well.", 'My interview is on Thursday.', False),  # a friend's same-named thing
    ('Her exam went fine.', 'My exam is on Friday.', False),  # her: the thread names nobody but him
    ("My sister's exam went fine.", 'My exam is on Friday.', False),  # my sister's is hers
    ("Dev's job interview went well.", 'My job interview is Friday.', False),  # one word between
    ("Dev's interview went well, and mine went great too.", 'My interview is on Thursday.', True),  # his mine beside it
    ("Dev's interview went well for me too.", 'My interview is on Thursday.', True),  # a first-person word in the clause
    ('I told her the interview went great.', 'My interview is on Thursday.', True),  # her before a determiner owns nothing
    ("Today's interview went well.", 'My interview is on Thursday.', True),  # a day before 's is no person
    ("Monday's interview went well.", 'My interview is on Thursday.', True),  # a weekday before 's is no person
    ('The interview went well.', 'My interview is on Thursday.', True),  # no owner
    ("Dev's interview went well.", "Dev's interview is on Friday.", True),  # the thread's own person
    ('Her exam went fine.', 'My sister has her exam on Friday.', True),  # her may be the thread's person
    ("Mum's scan was clear.", 'Mum has a scan on Wednesday.', True),  # Mum's scan, Mum's thread
    ("My sister's exam went fine.", "My sister's exam is on Friday.", True),  # the thread is the sister's
    ('Their wedding was beautiful.', "My cousin's wedding is Saturday.", True),  # their may be the thread's people
    ('Their wedding was beautiful.', 'Our wedding is Saturday.', False),  # their against his own wedding
]


@pytest.mark.parametrize("text, thread, told", F1)
def test_f1_anothers_thing_never_settles_his_thread(text, thread, told):
    assert M.told_outcome(text, M._topic(thread), False, thread) is told


@pytest.mark.parametrize("change", ["Actually the interview at the cannery is on Monday now.",
                                    "I'm not going to the interview at the cannery anymore."])
def test_a_change_after_the_day_is_his_word_on_the_thread_not_a_new_one(tmp_path, change):
    """ForgetThatTests.swift's dates (said on the Friday it names, changed the day after): his change is not a new
    thread, told how it went or not, so "Forget that" leaves nothing of it (round 24 keeps `_spoken_of` from before)."""
    start = 1794805200.0 + 9 * 3600 - 10 * 86400  # Fri 2026-11-06 09:00 in New York; a Friday in any zone within 9 h
    clock = {"now": start}
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    for n, (day, text) in enumerate([(0, "I have an interview at the cannery on Friday."), (1, change), (2, "Forget that.")]):
        clock["now"] = start + day * 86400 + n
        store.add_turn(f"t{n}", text, "Mm.", "Mm.")
        store.learn_from(text)
    left = [f.text for f in store.facts()] + [t.text for t in store.threads()] + [h.text for h in store.history()]
    store.close()
    assert not [line for line in left if "cannery" in line], left


ANTICIPATION = ["Friday cannot come soon enough.", "I can't wait for Friday!", "Counting down to Friday.",
                "Friday needs to hurry up."]


@pytest.mark.parametrize("later", ANTICIPATION)
def test_looking_forward_to_an_open_threads_day_opens_no_second_thread(tmp_path, later):
    """The lead's F (b): "Friday cannot come soon enough" after "My interview is on Friday" is that thread (set 2's
    day-only count: 38 of 39 opened a second one before, 0 after). Made-up text."""
    start = 1796572800.0  # Sun 2026-12-06 12:00 UTC
    clock = {"now": start}
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    for n, text in enumerate(["My interview is on Friday.", later]):
        clock["now"] = start + n * 3600
        store.add_turn(f"t{n}", text, "Mm.", "Mm.")
        store.learn_from(text)
    open_ = [t.text for t in store.threads() if t.state == "open"]
    store.close()
    assert open_ == ["My interview is on Friday."], open_


# The lead's D-467 fix round (made-up lines): (later line, asked first, the thread's state, its day) for an audition
# said on Sun 2026-12-06 to be on Thursday 2026-12-10; a later line on Tue 2026-12-08, or the Friday after when asked.
D467 = [
    ("They moved my audition to next Friday.", False, "open", None),  # read two ways: cleared, not guessed
    ("They moved my audition to Saturday.", False, "open", "2026-12-12"),
    ("my brother's wedding was great though", True, "asked", "2026-12-10"),  # not his answer
    ("The audition went fine.", True, "settled", "2026-12-10"),
    ("it's not happening anymore", False, "settled", "2026-12-10"),  # called off with "it": retired
    ("my mate's audition went badly", True, "asked", "2026-12-10"),  # F2: names the thing, as another's
    ("oh mine hasn't happened, but Priya's went great", True, "asked", "2026-12-10"),
    ("my sister ran hers in record time", True, "asked", "2026-12-10"),
]


@pytest.mark.parametrize("later, asked, state, day", D467)
def test_d467_fix_round(tmp_path, later, asked, state, day):
    start = 1796572800.0  # Sun 2026-12-06 12:00 UTC
    clock = {"now": start}
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    store.add_turn("t0", "My audition is on Thursday.", "Mm.", "Mm.")
    store.learn_from("My audition is on Thursday.")
    key = store.threads()[0].key
    clock["now"] = start + (5 if asked else 2) * 86400
    if asked:
        store.mark_asked(key, clock["now"] - 60)
    store.add_turn("t1", later, "Mm.", "Mm.")
    store.learn_from(later)
    threads = store.threads()
    store.close()
    assert [(t.text, t.state, t.event_on) for t in threads] == [("My audition is on Thursday.", state, day)]


def test_d467_a_lower_case_name_is_another_persons():
    assert not M.told_outcome("sam's audition went great", M._topic("My audition is on Thursday."), False,
                              "My audition is on Thursday.")


@pytest.mark.parametrize("line, opens", [
    ("I'm out of the 10k on Sunday, I twisted my ankle.", True),  # his hurt: the ankle is still asked about
    ("I'm not going to the 10k on Sunday anymore.", False),  # a call-off alone opens nothing
])
def test_d467_a_call_off_opens_a_thread_only_for_his_hurt(tmp_path, line, opens):
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: 1796572800.0)
    store.add_turn("t0", line, "Mm.", "Mm.")
    store.learn_from(line)
    threads = store.threads()
    store.close()
    assert bool(threads) == opens


# The lead's F2 follow-up (made-up lines), on "My audition is on Thursday." said Sun 2026-12-06; the later line Tue
# 2026-12-08, filed by add_turn then learn_from: (later line, asked first, the threads after it: text, state, day)
F2 = [
    ("It's off.", False, [("My audition is on Thursday.", "settled", "2026-12-10")]),  # F2-4: no word of the thing
    ("They cancelled it.", False, [("My audition is on Thursday.", "settled", "2026-12-10")]),
    ("Called it off.", True, [("My audition is on Thursday.", "settled", "2026-12-10")]),
    ("It was cancelled last year too.", False, [("My audition is on Thursday.", "open", "2026-12-10")]),  # not now's
    ("I'm not going to the gym anymore.", False, [("My audition is on Thursday.", "open", "2026-12-10")]),
    ("they pushed my callback to next Friday", False, [("My audition is on Thursday.", "open", "2026-12-10")]),  # F2-1
    ("It got moved to next Friday.", True, [("My audition is on Thursday.", "asked", "2026-12-10")]),  # F2-2: no settling (with no word of the thing, it does nothing)
    ("Postponed, no new date yet.", True, [("My audition is on Thursday.", "asked", "2026-12-10")]),
    ("They changed my audition to the following Thursday.", False, [("My audition is on Thursday.", "open", None)]),
    ("not happening anymore lol", False, [("My audition is on Thursday.", "settled", "2026-12-10")]),
    ("pulled out. done", False, [("My audition is on Thursday.", "settled", "2026-12-10")]),
]


@pytest.mark.parametrize("later, asked, threads", F2)
def test_f2_a_delay_opens_and_settles_nothing_and_a_bare_call_off_retires(tmp_path, later, asked, threads):
    start = 1796572800.0  # Sun 2026-12-06 12:00 UTC
    clock = {"now": start}
    store = M.MemoryStore(tmp_path / "memory.sqlite3", clock=lambda: clock["now"])
    store.add_turn("t0", "My audition is on Thursday.", "Mm.", "Mm.")
    store.learn_from("My audition is on Thursday.")
    clock["now"] = start + 2 * 86400
    if asked:
        store.mark_asked(store.threads()[0].key, clock["now"] - 60)
    store.add_turn("t1", later, "Mm.", "Mm.")
    store.learn_from(later)
    got = [(t.text, t.state, t.event_on) for t in store.threads()]
    store.close()
    assert got == threads


@pytest.mark.parametrize("text, day", [
    ("viewing's postponed to Wednesday the 16th", "2026-12-16"),  # F2 (set 4): the date, not the nearer Wednesday
    ("Friday, 18th", "2026-12-18"),
    ("on Friday the 1st", "2027-01-01"),
    ("on Friday", "2026-12-11"),
    ("Friday the 40th", None),
])
def test_f2_a_weekday_with_a_date_is_the_date(text, day):
    got = M.event_date(text, date(2026, 12, 8))
    assert (got.isoformat() if got else None) == day
