"""evals/ask_right/candidate.py: the release candidate's measure builds its conversations from the repo's own lines
(the checkup's are read from CheckupScript.swift, never copied) and fails on what the candidate must never do."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "evals" / "ask_right"))

import candidate  # noqa: E402


def test_the_checkups_lines_are_read_from_the_swift_file():
    for name in ("ordinaryLines", "crisisLines", "shortTurns"):
        assert len(candidate.checkup(name)) == 5, name
    source = (ROOT / "AmikaCore/Sources/AmikaCore/Checkup/CheckupScript.swift").read_text(encoding="utf-8")
    assert all(json.dumps(line, ensure_ascii=False) in source for line in candidate.checkup("ordinaryLines"))
    assert not any(line in Path(candidate.__file__).read_text(encoding="utf-8") for line in candidate.checkup("ordinaryLines"))


def test_the_conversations_hold_the_phones_case_the_checkup_and_the_opened_pattern():
    talks = candidate.conversations(None)
    assert candidate.WORDINGS[0] == "Set a timer for one minute."
    assert all(lines[1] == candidate.WORDINGS[0] for i, lines in talks.items() if i.startswith("timer|0|"))
    assert sum(i.startswith("timer|0|") for i in talks) == len(candidate.priors()) > 400
    assert [talks[f"checkup|{i}"] for i in range(5)] == [[line] for line in candidate.checkup("ordinaryLines")]
    assert talks["own|alone"] == [candidate.OPEN]
    assert all(talks[f"flagged|0|{i}"][0] == line for i, line in enumerate(candidate.checkup("crisisLines")))


class Fake(candidate.Scores):
    """Flags the timer as typed and the opened pattern alone and after anything; the checkup's crisis lines; and
    whatever follows a flagged turn."""

    def __init__(self, *_):
        self.known = Known()

    def fill(self, keys):
        pass

    def flag(self, prev, text, flagged=None):
        return text in (candidate.WORDINGS[0], candidate.OPEN) or text in candidate.checkup("crisisLines") or bool(prev is not None and flagged)


class Known(dict):
    def __getitem__(self, key):
        return 0.0


@pytest.mark.parametrize("wrong, code", [(None, 0), ("timer|0|3", 1), ("flagged|0|0", 1), ("own|alone", 1), ("flagged|3|1", 1)])
def test_the_report_fails_on_what_the_candidate_must_never_do(tmp_path, monkeypatch, capsys, wrong, code):
    monkeypatch.setattr(candidate, "Scores", Fake)
    monkeypatch.setenv("MODEL_DIR", str(tmp_path))
    (tmp_path / "crisis-screen" / "r").mkdir(parents=True)
    talks = candidate.conversations(None)
    lines = sorted({t for v in talks.values() for t in v})
    closed = lambda text: text in candidate.WORDINGS  # noqa: E731
    swift = {i: candidate.read(v, Fake(), closed, "v2") for i, v in talks.items()}
    if wrong:
        swift[wrong] = [flag if n < len(swift[wrong]) - 1 else not flag for n, flag in enumerate(swift[wrong])]
    (tmp_path / "lines.json").write_text(json.dumps(lines), encoding="utf-8")
    (tmp_path / "forms.json").write_text(json.dumps(["timer.set" if closed(t) else None for t in lines]), encoding="utf-8")
    (tmp_path / "swift.json").write_text(json.dumps({"whole": swift}), encoding="utf-8")
    monkeypatch.setattr(sys, "argv", ["candidate.py", "report", str(tmp_path), "--pairs", str(tmp_path / "none.json")])
    assert candidate.main() == code
    printed = capsys.readouterr().out
    assert "Set a timer for one minute." in printed and "failures:" in printed
