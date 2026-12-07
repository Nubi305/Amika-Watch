"""One form for a written value (amika_brain/forms.py): the table tests the Swift twin (AmikaCore MemoryForms.swift)
reads too, row for row. Made-up text."""
import json
from pathlib import Path

from amika_brain.forms import canon_number, forms, normalize, readings

_TABLE = Path(__file__).resolve().parents[2] / "AmikaCore/Tests/AmikaCoreTests/Fixtures/forms/forms.json"


def test_every_row_of_the_table():
    rows = json.loads(_TABLE.read_text(encoding="utf-8"))["rows"]
    assert len(rows) >= 150
    wrong = [(r["text"], normalize(r["text"]), forms(r["text"])) for r in rows
             if normalize(r["text"]) != r["normalize"] or forms(r["text"]) != r["forms"]]
    assert wrong == []


def test_the_forms_the_reviewer_named_meet():
    same = [("thirty-eight", "38"), ("52,000", "52k"), ("$52,000", "52 grand dollars"), ("lands at 7:30pm", "lands at 19:30"),
            ("March 12", "the 12th of March"), ("70 kilos", "70kg"), ("twenty milligrams", "20mg"),
            ("She is vegan.", "no animal products"), ("the telly", "the television")]
    for a, b in same:
        assert forms(a) == forms(b), (a, b)


def test_a_time_or_date_written_either_way_reads_both_ways():
    assert forms("at 7:30") == ["t~7:30"] and readings("t~7:30") == ["t:7:30", "t:19:30"]
    assert readings("t~12:30") == ["t:0:30", "t:12:30"]
    assert forms("3/12") == ["d~3/12"] and readings("d~3/12") == ["d:3-12", "d:12-3"]
    assert forms("25/12") == ["d:12-25"] and readings("t:19:30") == ["t:19:30"]


def test_numbers_are_written_one_way():
    assert canon_number("7.50") == "7.5" and canon_number("007") == "7" and canon_number("1.5", 3) == "1500"
    assert canon_number("0.50") == "0.5" and canon_number("2", 6) == "2000000"
