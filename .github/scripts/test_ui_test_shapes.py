"""Shapes in the UI test targets that Xcode 26.3 (Swift 6.2) refuses and that no Linux compiler sees.

A predicate held in a local and passed to `matching(...)` inside an XCTAssert autoclosure failed the iPhone UI test
build on every branch ("sending 'predicate' risks causing data races", AmikaPhoneUITests/OnboardingUITests.swift:69,
CI run 46986745974). The compiled shape: the query made outside the assertion, the NSPredicate built inline.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UI_DIRS = ("AmikaPhoneUITests", "AmikaWatchUITests", "AmikaMacUITests")
HELD_PREDICATE_IN_ASSERT = re.compile(r"\bXCT\w+\((?:(?!\)\s*$).)*\.matching\(\s*[a-z_][A-Za-z0-9_]*\s*\)")


def offenders(text: str) -> list[int]:
    return [n for n, line in enumerate(text.split("\n"), 1)
            if HELD_PREDICATE_IN_ASSERT.search(line.split("//", 1)[0])]


def test_the_shape_that_broke_the_build_is_caught():
    old = ('        let predicate = NSPredicate(format: "label == %@", title)\n'
           '        XCTAssertTrue(app.staticTexts.matching(predicate).firstMatch.waitForExistence(timeout: 10),\n')
    assert offenders(old) == [2]


def test_the_compiled_shapes_pass():
    ok = ('        let step = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch\n'
          '        XCTAssertTrue(step.waitForExistence(timeout: 10))\n'
          '        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH \'Sam\'")).firstMatch.exists)\n'
          '        XCTAssertTrue(app.descendants(matching: .any)["amikaFace"].exists)\n')
    assert offenders(ok) == []


def test_no_ui_test_holds_a_predicate_inside_an_assertion():
    found = [f"{path.relative_to(ROOT)}:{n}" for d in UI_DIRS if (ROOT / d).is_dir()
             for path in sorted((ROOT / d).rglob("*.swift")) for n in offenders(path.read_text(encoding="utf-8"))]
    assert found == []
