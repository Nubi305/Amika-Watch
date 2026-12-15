"""Round 39: a bare clock with a day (no am/pm, no part of the day): 1-5 pm, 6-7 she asks morning or evening and
books nothing, 8-11 am, 12 noon. With no day, unchanged. Read on the made-up set HandsRound39Tests.swift reads too."""
import json
from pathlib import Path

import pytest

from bridge import reminders

SET = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                  / "hands_day_rule_set.json").read_text(encoding="utf-8"))
NOW, ZONE = SET["now"], SET["zone"]


@pytest.mark.parametrize("row", SET["reminders"], ids=lambda r: r["said"])
def test_reminder_reads_the_day_rule(row):
    got = reminders.answer(row["said"], NOW, ZONE)
    assert got is not None and got.kind == "reminder"
    if row["want"] == "ask":
        assert got.text == reminders.MORNING_OR_EVENING and got.reminder is None
    else:
        assert got.reminder is not None, got.text
        assert f"{got.reminder.day} {got.reminder.at}" == row["want"]


@pytest.mark.parametrize("row", SET["ask_backs"], ids=lambda r: r["said"])
def test_ask_back_reads_the_day_rule(row):
    got = reminders.ask_back(row["said"], NOW, ZONE)
    assert got is not None and got.kind == "ask_back"
    if row["want"] == "ask":
        assert got.text == reminders.MORNING_OR_EVENING and got.ask_back is None
    else:
        assert got.ask_back is not None, got.text
        assert f"{got.ask_back.day} {got.ask_back.at}" == row["want"]


def test_every_class_is_in_the_set():
    classes = {r["class"] for r in SET["reminders"]} | {r["class"] for r in SET["ask_backs"]}
    assert {"1-5 pm", "6-7 ask", "8-11 am", "12 noon", "part of day wins", "am/pm wins", "no day unchanged"} <= classes
