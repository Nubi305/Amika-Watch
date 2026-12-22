"""lint_shared_names.py: a call to a type another branch deleted is caught on Linux, before a Mac run is spent on it."""
import lint_shared_names as lint


def test_a_call_to_a_deleted_type_is_caught():
    files = {"AmikaWatch/A.swift": "func stop() {\n    LipSyncClock.shared.stop()\n}\n", "Shared/B.swift": "final class VoiceMouth {}\n"}
    assert lint.problems(files) == ["AmikaWatch/A.swift:2: LipSyncClock.shared: no Swift file here declares LipSyncClock"]


def test_declared_apple_and_unread_names_pass():
    files = {"Shared/B.swift": "final class VoiceMouth {}\n",
             "AmikaPhone/A.swift": "VoiceMouth.shared.stop()\nUIApplication.shared.open(u)\n"
                                   "// Gone.shared was here\nlet s = \"Gone.shared\"\nOuter.Inner.shared.go()\n"}
    assert lint.problems(files) == []


def test_this_repository_passes(monkeypatch, capsys):
    from pathlib import Path
    monkeypatch.setattr("sys.argv", ["lint", str(Path(__file__).resolve().parents[2])])
    assert lint.main() == 0, capsys.readouterr().out
