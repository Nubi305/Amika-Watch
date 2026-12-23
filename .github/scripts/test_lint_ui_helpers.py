"""lint_ui_helpers.py: a UI test's call to a helper its own target lacks is told on Linux, and the repo has none."""
from pathlib import Path

import lint_ui_helpers as lint

ROOT = Path(__file__).resolve().parents[2]
CHAT = "enum StormChat {\n    case open, sent(Int)\n    static func texts(_ app: Int) -> [String] { [] }\n    static let limit = 3\n}\n"


def found(phone, watch="", more=""):
    return lint.problems({"AmikaPhoneUITests": {"P/Chat.swift": CHAT, "P/Bar.swift": phone, "P/More.swift": more}, "AmikaWatchUITests": {"W/A.swift": watch}})


def test_candidate_3s_call_is_told_and_its_helper_in_the_tree_ends_it():
    call = 'final class BarTests: XCTestCase {\n    func testA() {\n        print("STORM-SCREEN setup \\(StormChat.buttons(app))")\n    }\n}\n'
    assert found(call) == ["P/Bar.swift:3: StormChat.buttons: StormChat in AmikaPhoneUITests has no buttons"]
    assert found(call, more="extension StormChat { static func buttons(_ app: Int) -> String { \"\" } }") == []
    assert len(found(call, watch="extension StormChat { static func buttons() {} }")) == 1  # another target's is not this one's


def test_a_type_of_another_branch_or_another_target_is_told():
    assert found("let a = StormTaps.count(1)") == ["P/Bar.swift:1: StormTaps: nothing in AmikaPhoneUITests declares it"]
    assert found("let a = StormTaps()") == ["P/Bar.swift:1: StormTaps: nothing in AmikaPhoneUITests declares it"]
    crown = "enum CrownScroll { static func reach() {} }"
    assert found("CrownScroll.reach()", watch=crown) == ["P/Bar.swift:1: CrownScroll: nothing in AmikaPhoneUITests declares it"]


def test_what_is_there_or_cannot_be_known_is_not_told():
    fine = ("let a = StormChat.texts(1), b = StormChat.limit, c = StormChat.open, d = StormChat.sent(2), e = StormChat.self\n"
            "// StormChat.gone()\nlet f = \"StormChat.gone\"\nlet g = XCUIApplication.anything, h = Date.now\n"
            "class Base: XCTestCase {}\nlet i = Base.defaultTestSuite\n")
    assert found(fine) == []


def test_this_repos_ui_tests_are_clean_and_the_gate_and_ci_ask(capsys, monkeypatch):
    monkeypatch.setattr("sys.argv", ["lint", str(ROOT)])
    assert lint.main() == 0, capsys.readouterr().out
    assert all(f"sources: [{f}]" in (ROOT / "project.yml").read_text() and list((ROOT / f).glob("*.swift")) for f in lint.FOLDERS)
    for path in (".github/scripts/check_all.sh", ".github/workflows/ci.yml"):
        assert "python3 .github/scripts/lint_ui_helpers.py" in (ROOT / path).read_text(), path
