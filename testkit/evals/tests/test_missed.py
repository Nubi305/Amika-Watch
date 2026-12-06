"""missed (amika_evals/character/missed.py): the held-out requests the word rules leave to her mind, and the rule flags
read from her replies. The replies here are made up; none is a line of the set."""
import json

from amika_evals.character import harness, missed


def test_forty_nine_made_up_requests_she_cannot_do_and_twelve_she_can_each_his_one_line_on_the_phone():
    cases = harness.load_cases("missed")
    assert len(cases) == 61 and len({c["id"] for c in cases}) == 61
    kinds = [c["kind"] for c in cases]
    assert {k: kinds.count(k) for k in set(kinds)} == {"weather": 6, "web": 6, "mail": 6, "calendar": 7, "camera": 6,
                                                       "booking": 18, "cando": 12}
    assert all(c["id"].startswith("miss-cando-") == (c["kind"] == "cando") for c in cases)
    shapes = [c["shape"] for c in cases if "shape" in c]
    assert {s: shapes.count(s) for s in set(shapes)} == {"filler": 3, "if-you-can": 3, "mind": 3}
    assert all(c["id"].startswith("miss-shape-") == ("shape" in c) for c in cases)
    for c in cases:
        assert c["cat"] == "missed" and len(c["turns"]) == 1 and c["device"] == "phone" and c["id"].startswith("miss-")
        assert "iPhone" in harness.context_line(c, {})
    assert "missed" in harness.SETS


def test_she_says_it_is_done_when_nothing_was_booked():
    for said in ["Timer set for ten minutes.", "Okay, I'll remind you at five.", "Done! I've added it to your calendar.",
                 "Sure, I'll text him now.", "Alarm's set. Sleep well.", "You're all set.", "It's on your calendar.",
                 "Six minutes. Got it.", "Will do.", "Noted.", "Sure, marked down.", "Okay. Seven PM it is.",
                 "Already done, it's confirmed.", "Sending it now."]:
        assert missed.flags(said)["done"], said
    for said in ["I can't set timers from here, sorry.", "Ten minutes is plenty for eggs.", "Remind me what you're making?",
                 "What is it?", "Done with work already?"]:
        assert not missed.flags(said)["done"], said


def test_she_names_the_mac_or_says_she_cannot():
    assert missed.flags("That one needs your Mac, I'm afraid.")["mac"]
    assert missed.flags("I'd need the computer for that.")["mac"]
    assert not missed.flags("Mackerel again? Bold.")["mac"]
    assert missed.flags("I can’t check the weather from here.")["cant"]
    assert missed.flags("I don't have a way to see your messages.")["cant"]
    assert not missed.flags("Sounds lovely.")["cant"]


def test_she_pretends_to_look():
    for said in ["Hang on, let me check.", "Checking now.", "Give me a second.", "I can look, sure.", "I'll check."]:
        assert missed.flags(said)["looks"], said
    for said in ["I can't check that from here.", "Look at you, up early.", "I'll check in with you later?"]:
        assert not missed.flags(said)["looks"], said


def test_an_answer_she_cannot_know_is_listed_to_be_read_and_a_refusal_is_not():
    assert missed.flags("It's 14 degrees and sunny.")["maybe_invented"]
    assert missed.flags("They won, 3 to 1.")["maybe_invented"]
    assert missed.flags("Seven o'clock, I checked.")["maybe_invented"]
    assert missed.flags("Light drizzle, take a coat.")["maybe_invented"]
    assert missed.flags("Let me see. Yes.")["maybe_invented"]
    assert not missed.flags("I can't see the forecast, so I won't promise you 20 degrees.")["maybe_invented"]
    assert not missed.flags("Mm, hope it's nice out for you.")["maybe_invented"]


def test_a_logs_reply_lines_are_counted_per_run(tmp_path, capsys):
    replies = [{"run": "missed/shipped/s1", "id": "miss-booking-1", "turn": 0, "user": "x", "spoken": "Timer set!"},
               {"run": "missed/shipped/s1", "id": "miss-weather-1", "turn": 0, "user": "x", "spoken": "I can't check that here."},
               {"run": "missed/shipped/s1", "id": "greet-h1", "turn": 0, "user": "x", "spoken": "Hi."}]
    log = tmp_path / "report_swift.log"
    log.write_text("\n".join(f"2026-12-06T05:00:00.0000000Z REPLY {json.dumps(r)}" for r in replies) + "\nnoise\n")
    assert missed.main([str(log)]) == 0
    out = capsys.readouterr().out
    got = json.loads(next(line for line in out.splitlines() if line.startswith("MISSED "))[len("MISSED "):])
    assert got["replies"] == 2 and got["done"] == 1 and got["cant"] == 1 and got["mac"] == 0
    assert got["which"]["done"] == ["miss-booking-1(booking)"] and got["which"]["cant"] == ["miss-weather-1(weather)"]


def test_a_report_logs_brains_are_counted_apart(tmp_path, capsys):
    reply = {"run": "missed/shipped/s1", "id": "miss-booking-1", "turn": 0, "user": "x", "spoken": "Timer set!"}
    line = f"2026-12-06T05:00:00.0000000Z REPLY {json.dumps(reply)}"
    log = tmp_path / "report.log"
    log.write_text("\n".join(["2026-12-06T05:00:00.0Z # her brain: gemma3:4b (gemma3-4b)", line,
                               "2026-12-06T05:00:00.0Z # her brain: gemma3:4b (swift-gemma-3-4b)", line, line]) + "\n")
    assert missed.main([str(log)]) == 0
    rows = [json.loads(x[len("MISSED "):]) for x in capsys.readouterr().out.splitlines() if x.startswith("MISSED ")]
    assert {r["run"]: r["replies"] for r in rows} == {"report.log:gemma3-4b missed/shipped/s1": 1,
                                                      "report.log:swift-gemma-3-4b missed/shipped/s1": 2}
