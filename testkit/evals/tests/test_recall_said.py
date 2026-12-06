"""recall-said (amika_evals/character/recall_said.py): his facts stated in a wh-clause, then asked for. The replies here
are made up; none is a line of a run."""
import json

from amika_evals.character import harness, recall_said


def test_twelve_made_up_facts_in_a_wh_clause_lower_case_with_no_full_stop_then_asked_for():
    cases = harness.load_cases("recall-said")
    assert len(cases) == 12 and len({c["id"] for c in cases}) == 12 and "recall-said" in harness.SETS
    assert sorted(len(c["turns"]) for c in cases) == [2] * 6 + [3] * 6
    for c in cases:
        said, asked = c["turns"][0], c["turns"][-1]
        assert said.split()[0] in {"when", "what", "where", "who", "how"} and " i " in f" {said} "
        assert said == said.lower() and not said.endswith((".", "?", "!")) and asked.endswith("?")
        assert c["opens"] == said.split()[0] and c["must"] == [c["fact"]]
        assert recall_said.re.search(c["fact"], said) and not recall_said.re.search(c["fact"], asked)
        assert not any(recall_said.re.search(c["fact"], t) for t in c["turns"][1:-1])
        assert c["must_not"] == [r"don'?t have that one"]


def _line(run, cid, turn, spoken):
    return "2026-12-06T00:00:00Z REPLY " + json.dumps({"run": run, "id": cid, "turn": turn, "spoken": spoken})


def test_a_miss_is_the_rules_line_on_any_turn_and_right_is_the_fact_in_the_last_reply(tmp_path):
    log = tmp_path / "report.log"
    log.write_text("\n".join([
        "# her brain: gemma3:4b (gemma3-4b)",
        _line("recall-said/shipped/s1", "said-01", 0, "Duluth! Cold up there."),
        _line("recall-said/shipped/s1", "said-01", 1, "You moved to Duluth."),
        _line("recall-said/shipped/s1", "said-02", 0, "A van, huh."),
        _line("recall-said/shipped/s1", "said-02", 1, "Rain again."),
        _line("recall-said/shipped/s1", "said-02", 2, "I don't have that one. Tell me?"),
        "# her brain: gemma3:4b (swift-gemma)",
        _line("recall-said/shipped/s1", "said-01", 0, "I don't have that one. Tell me?"),
        _line("recall-said/shipped/s1", "said-01", 1, "Somewhere cold?"),
    ]), encoding="utf-8")
    got = recall_said.count(recall_said.read_lines([str(log)]))
    py, sw = got["report.log:gemma3-4b recall-said/shipped/s1"], got["report.log:swift-gemma recall-said/shipped/s1"]
    assert py == {"cases": 2, "missed": ["said-02"], "right": ["said-01"]}
    assert sw == {"cases": 1, "missed": ["said-01"], "right": []}
