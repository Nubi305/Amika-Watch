"""What they told her that is today comes up on their first greeting of the day (memory.py `today_line`,
docs/briefs/her-voice.md): "good morning" on the appointment's day said nothing of it. The day after is still
`follow_up_line`'s. One wording with AmikaCore's MemoryRules.todayLine. Made-up lines; the clock is the test's own."""
from __future__ import annotations

import re
from datetime import datetime
from pathlib import Path

from amika_brain.memory import MemoryStore

SWIFT = Path(__file__).resolve().parents[2] / "AmikaCore/Sources/AmikaCore/MemoryRules.swift"
EVENING = datetime(2031, 3, 4, 20, 0).timestamp()   # a Tuesday
DAY = 86400.0
TOLD = "I have a dentist appointment tomorrow at 3pm"


class Clock:
    def __init__(self, now: float) -> None:
        self.now = now

    def __call__(self) -> float:
        return self.now


def _store(tmp_path, told: str = TOLD) -> tuple[MemoryStore, Clock]:
    clock = Clock(EVENING)
    store = MemoryStore(tmp_path / "m.sqlite3", clock=clock)
    store.add_turn("t1", told, "Mm.", '[casual_neutral]"Mm."', at=clock.now)
    store.learn_from(told, clock.now, "t1")
    return store, clock


def test_a_greeting_on_the_day_is_given_the_line_and_nothing_is_marked(tmp_path):
    store, clock = _store(tmp_path)
    clock.now = EVENING + DAY - 12 * 3600  # 8:00 the next morning
    found = store.recall("good morning")
    assert found.follow_up == "" and found.today.startswith("Today is the day of something he told you (on Tue 4 Mar, yesterday he said: ")
    assert TOLD in found.today and found.today in found.block()
    assert [t.state for t in store.threads()] == ["open"]  # the day after is still the follow-up's
    store.close()


def test_not_before_the_day_and_the_day_after_it_is_the_follow_up(tmp_path):
    store, clock = _store(tmp_path)
    clock.now = EVENING + 3600  # the same evening
    assert store.recall("hey").today == ""
    clock.now = EVENING + 2 * DAY - 12 * 3600  # the morning after its day
    found = store.recall("good morning")
    assert found.today == "" and "how it went" in found.follow_up
    store.close()


def test_only_a_greeting_and_only_before_they_have_talked_that_day(tmp_path):
    store, clock = _store(tmp_path)
    clock.now = EVENING + DAY - 12 * 3600
    assert store.recall("what should I have for breakfast?").today == ""
    assert store.recall("good morning").today != ""
    store.add_turn("t2", "good morning", "Morning.", '[casual_smile]"Morning."', at=clock.now)
    clock.now += 3600
    assert store.recall("hey").today == ""  # said once: they have talked today
    store.close()


def test_not_on_a_flagged_turn_nor_after_low_words_nor_on_her_own_note(tmp_path):
    store, clock = _store(tmp_path)
    clock.now = EVENING + DAY - 12 * 3600
    assert store.recall("good morning", calm=False).today == ""
    assert store.recall("good morning", note=True).today == ""
    assert store.recall("good morning", mark=False).today != ""  # a look marks nothing and may see it
    store.close()


def test_something_told_today_for_today_is_not_said_back(tmp_path):
    clock = Clock(EVENING - 12 * 3600)
    store = MemoryStore(tmp_path / "m.sqlite3", clock=clock)
    assert store.today_thread() is None
    store.close()


def test_one_wording_with_the_swift():
    body = re.search(r"public static func todayLine\(.*?\n    \}", SWIFT.read_text(encoding="utf-8"), re.S).group(0)
    swift = "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', body))
    from amika_brain.memory import Thread, today_line
    from datetime import date
    line = today_line(Thread("k", "X", EVENING, "2031-03-05", "open"), date(2031, 3, 5))
    swift = swift.replace("\\(whenLabel(said, today: today))", "Tue 4 Mar, yesterday").replace("\\(thread.text)", "X")
    assert swift.replace('\\"', '"').replace("\\n", "\n") == line
