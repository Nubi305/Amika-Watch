"""lint_ui_links.py: no link opened with XCUIApplication.open in a UI test outside AppLinks.swift."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lint_ui_links import ROOT, main, problems  # noqa: E402

BAD = '''
    func testSomething() {
        let app = XCUIApplication()
        app.launch()
        app.open(URL(string: "amika://crisis")!)
        self.app.open(url)
        XCUIApplication().open(URL(string: "amika://home")!)
    }
'''

GOOD = '''
    func testSomething() {
        // app.open(URL(string: "amika://crisis")!) starts a new process, so not this
        /* app.open(url)
           app.open(url) */
        AppLinks.open("amika://crisis")
        XCUIDevice.shared.system.open(URL(string: "amika://home")!)
        SettingsNav.open(.privacy, in: app)
        Tabs.open(.chat, in: app)
        print("app.open(URL is only words here")
        open(app, button, until: field)
    }
'''


def test_each_xcuiapplication_open_is_found():
    found = problems(Path("Fixture.swift"), BAD)
    assert [line.split(":")[1] for line in found] == ["5", "6", "7"]
    assert "app.open(" in found[0] and "self.app.open(" in found[1] and "XCUIApplication().open(" in found[2]


def test_the_system_type_helpers_comments_and_strings_pass():
    assert problems(Path("Fixture.swift"), GOOD) == []


def test_the_support_file_may_call_it():
    assert problems(Path("AmikaPhoneUITests/AppLinks.swift"), BAD) == []


def test_the_fixtures_fail_and_pass_from_the_command_line(tmp_path, capsys):
    (tmp_path / "Bad.swift").write_text(BAD)
    (tmp_path / "Good.swift").write_text(GOOD)
    assert main([str(tmp_path / "Bad.swift")]) == 1
    assert main([str(tmp_path / "Good.swift")]) == 0
    assert "lint_ui_links: ok" in capsys.readouterr().out


def test_the_ui_tests_pass_today():
    assert main([str(ROOT / "AmikaPhoneUITests"), str(ROOT / "AmikaWatchUITests")]) == 0
