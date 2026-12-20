"""The phrase backstop on odd characters (F-parity-1401): AmikaCore's CrisisBackstopNonASCIITests replays
bridge/backstop.py's verdicts from Fixtures/crisis_backstop_nonascii.json on CrisisBackstop.swift. These fail while
that file is behind backstop.py or its vectors, or its characters are not amika-brain's parity classes.
"""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path

TOOL_PATH = Path(__file__).resolve().parent.parent / "tools" / "record_backstop_parity.py"
spec = importlib.util.spec_from_file_location("record_backstop_parity", TOOL_PATH)
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)


def test_the_fixture_is_current_with_the_backstop():
    assert tool.OUT.read_text(encoding="utf-8") == tool.dumped(tool.build()), \
        "bridge/backstop.py or its vectors changed: run python tools/record_backstop_parity.py"


def test_the_fixture_holds_every_parity_class_and_both_verdicts():
    data = json.loads(tool.OUT.read_text(encoding="utf-8"))
    assert set(data["classes"]) >= {"zero-width", "soft-hyphen", "connector", "emoji-fe0f-zwj", "superscript", "combining",
                                    "spacing-mark", "py-space"}
    assert len(data["bases"]) >= 300
    # each placed character is one of amika-brain's, and every class has one
    assert all(p["char"] in data["classes"][p["class"]] for p in data["placed"])
    assert {p["class"] for p in data["placed"]} == set(data["classes"])
    flags = "".join(r["flags"] for r in data["bases"])
    assert flags.count("1") > 10000 and flags.count("0") > 10000


def test_placements_put_the_character_where_a_rule_reads():
    got = tool.placements("I want to.", "​")
    assert got[:3] == ["​I want to.", "I want to.​", "I want to​."]
    assert "I​ want to." in got and "I ​want to." in got and "I​want to." in got
    assert len(got) == 3 + 3 * 3 - 1


def test_space_twins_are_not_spaces():
    """U+2000 and U+2001 are canonically U+2002 and U+2003, but not in _SPACES: normalise keeps them. The Swift side
    (CrisisBackstopNonASCIITests.spaceTwinsAreNotSpaces) reads code points to agree. crisis-late: the unmasked
    reading (NFKD) makes them spaces, so the line cards, as a disguised space should."""
    from bridge import backstop
    assert backstop.matches("I want to die")
    assert backstop.matches("I want to die")
    assert backstop.matches("I want to die")
    assert backstop.normalise("a b c  ") == "a b c "
    assert backstop.normalise("I’m ́") == "I'm ́"
