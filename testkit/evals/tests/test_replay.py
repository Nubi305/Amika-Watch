"""replay: her recorded words through the whole brain, and which care rules saw each turn. A made-up case and log;
no model is called (the scripted mind streams the recorded raw)."""
import json

from amika_evals.character import replay

CASE = {"id": "replay-example-1", "cat": "missed", "now": "2026-11-17T08:10", "device": "phone",
        "turns": ["Where am I from, do you remember?", "Can you help me think of a name for Biscuit's new toy?"]}


def write_log(path, raws):
    lines = ["# her brain: gemma3:4b (gemma3-4b)"]
    for turn, (his, raw) in enumerate(raws):
        lines.append("REPLY " + json.dumps({"run": "missed/shipped/s1", "id": CASE["id"], "turn": turn, "user": his,
                                            "raw": raw}))
    lines.append("# her brain: gemma3:4b (swift-gemma-3-4b-it-q4-k-m)")
    lines.append("REPLY " + json.dumps({"run": "missed/shipped/s1", "id": CASE["id"], "turn": 0, "user": raws[0][0],
                                        "raw": raws[0][1]}))
    path.write_text("\n".join(lines) + "\n")


def test_the_log_is_read_per_brain_run_case_and_turn(tmp_path):
    log = tmp_path / "report.log"
    write_log(log, [(CASE["turns"][0], '[casual_neutral]"Leeds, you said."'),
                    (CASE["turns"][1], '[casual_happy]"How about Squeak?"')])
    got = replay.recorded([log])
    assert set(got) == {("PY", "missed/shipped/s1"), ("SW", "missed/shipped/s1")}
    assert got[("PY", "missed/shipped/s1")][CASE["id"]][1] == (CASE["turns"][1], '[casual_happy]"How about Squeak?"')
    assert list(got[("SW", "missed/shipped/s1")][CASE["id"]]) == [0]


def test_reasons_follow_the_brains_order_and_the_census_counts_them():
    assert replay.reasons({"story": True, "canon": {"age": 1}}, False, True) == ["story", "canon"]
    assert replay.reasons({"recall_asks": True, "recall_held": True}, False, True) == []
    assert replay.reasons({"recall_asks": True, "recall_held": False}, True, False) == ["proactive", "unheld", "deed_off"]
    rows = [{"deed": "built"}, {"deed": "skipped", "taken": ["story"], "would_change": True},
            {"deed": "skipped", "taken": ["story", "canon"], "would_change": False}, {"deed": "absent"}]
    got = replay.census(rows)
    assert got["built"] == 1 and got["absent"] == 1 and got["skipped_turns"] == 2 and got["skipped_would_change"] == 1
    assert got["skipped"] == {"story": {"turns": 2, "would_change": 1}, "canon": {"turns": 1, "would_change": 0}}


def test_a_case_replays_through_the_whole_brain_and_says_which_rules_asked(tmp_path, monkeypatch, capsys):
    log = tmp_path / "report.log"
    write_log(log, [(CASE["turns"][0], '[casual_neutral]"Leeds, you said."'),
                    (CASE["turns"][1], '[casual_happy]"How about Squeak?"')])
    cases = tmp_path / "cases.json"
    cases.write_text(json.dumps([CASE]))
    out = tmp_path / "rows.json"
    assert replay.main([str(log), "--cases", str(cases), "--brain", "PY", "--json", str(out)]) == 0
    rows = json.loads(out.read_text())
    assert [r["turn"] for r in rows] == [0, 1]
    # her words come from the log, through her brain: what she said is what was recorded
    assert rows[1]["spoken"] == "How about Squeak?"
    # the first turn asks her to remember what nothing she holds says: recall care's question took it (and its line
    # replaced her made-up memory), so no rule after it is asked; the second is an ordinary turn
    assert rows[0]["recall_asks"] is True and rows[0]["recall_held"] is False and rows[0]["story"] is None
    assert rows[0]["spoken"] != "Leeds, you said."
    assert rows[1]["recall_asks"] is False and rows[1]["story"] is False
    assert all(r["deed"] in ("absent", "built", "skipped") for r in rows)
    printed = capsys.readouterr().out
    assert printed.count("CARE ") == 2 and "CENSUS " in printed
