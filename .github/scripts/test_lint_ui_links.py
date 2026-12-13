"""lint_ui_links.py: a UI test opens a link through AppLinks only, with a process check after it.

One row per shape reviewer round 57-1 found passing the first version (all must be flagged), the shapes that version
did flag, and the allowed forms (none flagged)."""
from __future__ import annotations

import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lint_ui_links import ROOT, main, problems  # noqa: E402

URL = 'URL(string: "amika://crisis")!'

FLAGGED = {
    # The first version's own shapes.
    "a local value": f"app.open({URL})",
    "a member": f"self.app.open({URL})",
    "a fresh instance": f"XCUIApplication().open({URL})",
    "a url variable": "app.open(url)",
    "a long name": f"application.open({URL})",
    "spaced dots": f"app . open ({URL})",
    # Round 57-1's passing classes.
    "a constructor with arguments": f'XCUIApplication(bundleIdentifier: "x").open({URL})',
    "a line break before .open": f"app\n    .open({URL})",
    "an upper-case variable": f"App.open({URL})",
    "optional chaining": f"app?.open({URL})",
    "a forced unwrap": f"app!.open({URL})",
    "a parenthesised receiver": f"(app).open({URL})",
    "a cast": f"(thing as! XCUIApplication).open({URL})",
    "a subscript": f"apps[0].open({URL})",
    "a call's result": f"makeApp().open({URL})",
    "a function reference": "let go = app.open",
    "a function reference with its label": "let go = XCUIApplication.open(_:)",
    "a variable named system": f"system.open({URL})",
    "a member named system": f"self.system.open({URL})",
    "backticks": f"app.`open`({URL})",
    "inside string interpolation": f'print("\\(app.open({URL}))")',
    "a typealias": f"typealias A = XCUIApplication\nA().open({URL})",
    "a block comment before .open": f"app /* the app */ .open({URL})",
    "a closure argument": f"[app].forEach {{ $0.open({URL}) }}",
}

BARE_IN_EXTENSION = {
    "bare open( in an XCUIApplication extension": f"extension XCUIApplication {{\n    func go() {{ open({URL}) }}\n}}",
    "a bare reference in an extension of a typealias":
        f"typealias A = XCUIApplication\nextension A {{\n    func go() {{ let f = open; f({URL}) }}\n}}",
}

ALLOWED = '''
    func testSomething() {
        // app.open(URL(string: "amika://crisis")!) starts a new process, so not this
        /* app.open(url)
           app.open(url) */
        let started = AppLinks.pid(app)
        AppLinks.open("amika://crisis")
        AppLinks.sameProcess(app, started, "a")
        AppLinks
            .open("amika://home")
        AppLinks.sameProcess(app, started, "b")
        XCUIDevice.shared.system.open(URL(string: "amika://home")!)
        XCUIDevice . shared . system . open(URL(string: "amika://home")!)
        SettingsNav.open(.privacy, in: app)
        Tabs.open(.chat, in: app)
        open(app, button, until: field)
        let link = "https://example.com/open"
    }

    func testStartingIt() {
        AppLinks.openStartingANewProcess(app, "amika://crisis")
        AppLinks.newProcess(app, started, "c")
    }

    private func open(_ app: XCUIApplication, _ button: XCUIElement, until field: XCUIElement) -> Bool { true }
'''


def wrap(body: str) -> str:
    return "final class T: XCTestCase {\n    func testX() {\n" + body + "\n    }\n}\n"


@pytest.mark.parametrize("name", list(FLAGGED))
def test_every_shape_of_an_open_outside_applinks_is_flagged(name):
    found = problems(Path("Fixture.swift"), wrap(FLAGGED[name]))
    assert found, f"{name} passed the lint"
    assert all(".open on something other than AppLinks" in line for line in found)


@pytest.mark.parametrize("name", list(BARE_IN_EXTENSION))
def test_a_bare_open_in_an_xcuiapplication_extension_is_flagged(name):
    found = problems(Path("Fixture.swift"), BARE_IN_EXTENSION[name])
    assert any("inside an XCUIApplication extension" in line for line in found), name


def test_the_allowed_forms_pass():
    assert problems(Path("Fixture.swift"), ALLOWED) == []


def test_an_applinks_open_needs_a_process_check_in_the_same_function():
    no_check = wrap('AppLinks.open("amika://crisis")') + "func later() { AppLinks.sameProcess(app, s, \"x\") }\n"
    found = problems(Path("Fixture.swift"), no_check)
    assert len(found) == 1 and "AppLinks.open( with no AppLinks.sameProcess(" in found[0]
    wrong_check = wrap('AppLinks.openStartingANewProcess(app, "amika://crisis")\nAppLinks.sameProcess(app, s, "x")')
    found = problems(Path("Fixture.swift"), wrong_check)
    assert len(found) == 1 and "with no AppLinks.newProcess(" in found[0]


def test_the_line_is_the_open_s_own():
    found = problems(Path("Fixture.swift"), "let a = 1\nlet b = 2\napp.open(url)\n")
    assert found[0].split(":")[1] == "3"


def test_the_support_file_may_call_it():
    assert problems(Path("AmikaPhoneUITests/AppLinks.swift"), wrap(FLAGGED["a local value"])) == []


def test_the_fixtures_fail_and_pass_from_the_command_line(tmp_path, capsys):
    (tmp_path / "Bad.swift").write_text(wrap(FLAGGED["a local value"]))
    (tmp_path / "Good.swift").write_text(ALLOWED)
    assert main([str(tmp_path / "Bad.swift")]) == 1
    assert main([str(tmp_path / "Good.swift")]) == 0
    assert "lint_ui_links: ok" in capsys.readouterr().out


def test_the_ui_tests_pass_today():
    assert main([str(ROOT / "AmikaPhoneUITests"), str(ROOT / "AmikaWatchUITests")]) == 0
