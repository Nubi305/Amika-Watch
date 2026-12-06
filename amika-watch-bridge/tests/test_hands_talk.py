"""Who does the verb (D-421): the Bridge's reminder rule judged on the set AmikaCore's tests read too
(AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_talk_sets.json; HandsTalkTests.reminderCountsMatchTheBridge).
Made-up sentences only."""
from __future__ import annotations

import json
from pathlib import Path

from bridge import reminders

SETS = json.loads((Path(__file__).resolve().parents[2] / "AmikaCore" / "Tests" / "AmikaCoreTests" / "Fixtures"
                   / "hands_talk_sets.json").read_text(encoding="utf-8"))


def counts() -> dict[str, int]:
    """The same numbers swift test computes: talk the reminder rule takes, and requests it reads wrong (a reminder
    not read, or another hand read as a reminder)."""
    out = {"reviewer_talk_taken": sum(reminders.asks_for_reminder(t)
                                      for t in SETS["reviewer"]["talk"] + SETS["reviewer_round_10"]["talk"]),
           "reviewer_mac_requests_as_reminders": sum(reminders.asks_for_reminder(t)
                                                     for t in SETS["reviewer"]["requests_for_the_mac"])}
    for name in ("held_out_1", "held_out_2", "held_out_3"):
        out[f"{name}_talk_taken"] = sum(reminders.asks_for_reminder(t) for t in SETS[name]["talk"])
        out[f"{name}_requests_wrong"] = sum(reminders.asks_for_reminder(r["text"]) != (r["intent"] == "reminder")
                                            for r in SETS[name]["requests"])
    return out


def test_the_sets_are_their_size():
    assert len(SETS["reviewer"]["talk"]) == 18 and len(SETS["reviewer"]["requests_for_the_mac"]) == 33
    for name in ("held_out_1", "held_out_2"):
        assert len(SETS[name]["talk"]) == 40 and len(SETS[name]["requests"]) == 40
    assert len(SETS["held_out_3"]["talk"]) == 30 and len(SETS["held_out_3"]["requests"]) == 20
    assert len(SETS["reviewer_round_10"]["talk"]) == 4


def test_talk_is_not_a_reminder_and_every_reminder_is_read():
    assert counts() == {"reviewer_talk_taken": 0, "reviewer_mac_requests_as_reminders": 0,
                        "held_out_1_talk_taken": 0, "held_out_1_requests_wrong": 0,
                        "held_out_2_talk_taken": 0, "held_out_2_requests_wrong": 0,
                        # round 4: the one known of round 3 ("Remind me to breathe, I can't") is no longer taken
                        "held_out_3_talk_taken": 0, "held_out_3_requests_wrong": 0}


def test_who_does_the_verb():
    for talk in ["I wish someone would remind me why I keep trying", "Remind me why I bother",
                 "Please don't remind me of him", "We used to remind me to eat, she and I", "Remind me that it gets better",
                 "Can you remind me why I'm still here"]:
        assert reminders.answer(talk) is None, talk
    for asked in ["Remind me at 4pm to stretch", "I'm late, so remind me at 5 to call the bank",
                  "hey amika, can you remind me in 20 minutes to check the oven", "I need you to remind me at 6 to call Jo",
                  "Remind me at 5 that the plumber comes", "Honestly just remind me in 15 minutes to flip the steak",
                  "Would you mind reminding me tomorrow at noon to pay rent", "remind me at 6"]:
        assert reminders.answer(asked) is not None, asked
