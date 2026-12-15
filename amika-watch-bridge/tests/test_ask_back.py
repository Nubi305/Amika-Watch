"""Round 38: an order to her to ask them later (reminders.ask_back), read on the made-up set that HandsAskBackTests.swift
reads too (AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_ask_back_set.json)."""
import json
from pathlib import Path

from bridge import reminders

SET = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                  / "hands_ask_back_set.json").read_text(encoding="utf-8"))
NOW, ZONE = SET["now"], SET["zone"]
FIELDS = ("thing", "day", "at", "tonight", "after", "part")


def test_every_ask_reads_its_thing_and_time():
    for row in SET["asks"]:
        got = reminders.ask_back(row["said"], NOW, ZONE)
        assert got is not None and got.kind == "ask_back" and got.ask_back is not None, row["said"]
        assert got.ask_back.model_dump() == {k: row[k] for k in FIELDS}, row["said"]
        if row["thing"] is not None:
            assert row["thing"] in row["said"].replace("’", "'"), row["said"]  # their words as typed


def test_look_alikes_stay_talk():
    assert [s for s in SET["look_alikes"] if reminders.ask_back(s, NOW, ZONE) is not None] == []


def test_a_time_she_cannot_keep_says_so():
    for said in SET["cannot"]:
        got = reminders.ask_back(said, NOW, ZONE)
        assert got is not None and got.text == reminders.ASK_BACK_CANNOT and got.ask_back is None, said


def test_a_later_take_back_and_its_look_alikes():
    for row in SET["taken_back"]:
        got = reminders.ask_back_taken_back(row["said"])
        assert got is not None and got.thing == row["thing"], row["said"]
    assert [s for s in SET["taken_back_look_alikes"] if reminders.ask_back_taken_back(s) is not None] == []


def test_a_reminder_is_still_a_reminder_and_never_an_ask_back():
    said = "remind me at 4pm to ask my boss how the review went"
    assert reminders.answer(said, NOW, ZONE).reminder is not None
    assert reminders.ask_back(said, NOW, ZONE) is None
    assert reminders.answer("ask me tomorrow how the interview went", NOW, ZONE) is None


def test_her_line_names_the_time_and_his_thing_as_hers():
    got = reminders.ask_back("ask me tomorrow how my interview went", NOW, ZONE)
    assert got.text == "Okay. I'll ask you tomorrow how your interview went."
    assert got.ask_back.thing == "how my interview went"
    got = reminders.ask_back("please check in with me after my appointment on Friday", NOW, ZONE)
    assert got.text == "Okay. I'll check in with you after your appointment on Friday."


R39 = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                  / "hands_ask_back_round39.json").read_text(encoding="utf-8"))


def test_round39_asks_keep_okay_and_take_the_after_phrase_as_the_when():
    for row in R39["asks"]:
        got = reminders.ask_back(row["said"], NOW, ZONE)
        assert got is not None and got.ask_back is not None, row["said"]
        assert got.ask_back.model_dump() == {k: row[k] for k in FIELDS}, row["said"]


def test_round39_dont_ask_me_why_and_a_redirect_are_talk():
    for row in R39["talk"]:
        assert reminders.ask_back_taken_back(row["said"]) is None, row["said"]
        assert reminders.ask_back(row["said"], NOW, ZONE) is None, row["said"]


def test_round39_closed_take_backs_still_read():
    for row in R39["taken_back"]:
        got = reminders.ask_back_taken_back(row["said"])
        assert got is not None and got.thing == row["thing"], row["said"]
