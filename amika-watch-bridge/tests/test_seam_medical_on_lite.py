"""Seam (docs/SEAMS.md): the medical rule (spec 18.2, bridge/medical.py) and Amika Lite. A Lite reply is made on the
iPhone and never passes the Bridge, so the iPhone carries a copy of the rule (AmikaCore MedicalRule.swift, written by
tools/gen_medical_swift.py). This keeps the copy current; AmikaCore's SeamLitePathTests runs it on the same labelled
file as tests/test_medical.py (tests/data/medical_labelled.json)."""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def test_the_iphones_copy_of_the_medical_rule_is_current():
    spec = importlib.util.spec_from_file_location("gen_medical_swift", ROOT / "tools" / "gen_medical_swift.py")
    tool = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(tool)
    assert tool.current() == tool.block(), "bridge/medical.py changed: run python tools/gen_medical_swift.py"


def test_the_iphone_reads_the_same_labelled_file():
    swift = (ROOT.parent / "AmikaCore" / "Tests" / "AmikaCoreTests" / "SeamLitePathTests.swift").read_text(encoding="utf-8")
    assert "amika-watch-bridge/tests/data/medical_labelled.json" in swift
    assert (ROOT / "tests" / "data" / "medical_labelled.json").exists()
