"""Tests for ci_summary.summarize (pure: no network)."""
import ci_summary

LOG = """2026-12-02T07:48:01.1Z Test Case '-[AmikaPhoneUITests.LookUITests testCameraTabShowsLookNow]' passed (10.231 seconds).
2026-12-02T07:48:02.1Z Test Case '-[AmikaPhoneUITests.LookUITests testAccessibilityAuditOnEveryScreen]' failed (54.865 seconds).
2026-12-02T07:48:02.2Z AUDIT [Settings] Text clipped | label='OpenAmika' id='' type=48 | Text may be clipped
2026-12-02T07:48:02.3Z AUDIT [Settings] Text clipped | label='OpenAmika' id='' type=48 | Text may be clipped
2026-12-02T07:48:02.4Z AUDIT-IGNORED (under the tab bar) [Settings] Contrast failed | label='Voice'
2026-12-02T07:48:02.5Z                 print("AUDIT [\\(tab)] \\(issue.compactDescription)")
2026-12-02T07:48:03.0Z /Users/runner/work/x/AmikaWatch/Views/A.swift:12:7: error: cannot find 'Foo' in scope
2026-12-02T07:48:04.0Z ** TEST FAILED **
2026-12-02T07:48:05.0Z not measured: iPhone received 0 pings, watch_app=false
2026-12-02T07:48:06.0Z ##[error]Process completed with exit code 1.
2026-12-02T07:48:07.0Z FAILED tests/test_app.py::test_health - AssertionError
2026-12-02T07:48:07.1Z 437 passed, 1 failed in 20.31s
"""


def test_summarize_keeps_what_matters_once():
    found = ci_summary.summarize(LOG)
    assert found["failed test"] == ["AmikaPhoneUITests.LookUITests testAccessibilityAuditOnEveryScreen (54.865 s)"]
    assert found["passed test"] == ["AmikaPhoneUITests.LookUITests testCameraTabShowsLookNow"]
    assert len(found["audit"]) == 2  # the duplicate AUDIT line once, the IGNORED one kept; the print() source line dropped
    assert found["audit"][1].startswith("AUDIT-IGNORED (under the tab bar) [Settings]")
    assert found["swift error"] == ["/Users/runner/work/x/AmikaWatch/Views/A.swift:12:7: error: cannot find 'Foo' in scope"]
    assert found["xcodebuild"] == ["** TEST FAILED **"]
    assert found["not measured"] == ["not measured: iPhone received 0 pings, watch_app=false"]
    assert found["gh error"] == ["Process completed with exit code 1."]
    assert "FAILED tests/test_app.py::test_health - AssertionError" in found["pytest"]
    assert "437 passed, 1 failed in 20.31s" in found["pytest"]


def test_summarize_caps_each_kind():
    many = "\n".join(f"AUDIT [Home] Contrast failed | label='{i}'" for i in range(100))
    assert len(ci_summary.summarize(many, limit=5)["audit"]) == 5


def test_empty_log():
    assert ci_summary.summarize("") == {}


def test_design_audit_formats_are_kept():
    """AuditRules (design, D-46) prints the reason, then the original line; the largest-size test prints scale lines."""
    log = "\n".join([
        "AUDIT-IGNORED (partially unsupported, D-46) AUDIT [Home] Dynamic Type font sizes are partially unsupported | x",
        "AUDIT-IGNORED (under the tab bar, D-25) AUDIT-DARK [Settings] Contrast failed | label='Quiet Hours'",
        "AUDIT-DT-SCALE [Camera] default=52.0 accessibilityXXXL=160.0",
        "AUDIT-DARK [Amika] Contrast failed | label='No digest yet'",
        "AUDIT [Lab] Text clipped | label='Export as markdown'",
    ])
    found = ci_summary.summarize(log)["audit"]
    assert len(found) == 5
    assert found[0].startswith("AUDIT-IGNORED (partially unsupported, D-46) AUDIT [Home]")
    assert found[2].startswith("AUDIT-DT-SCALE [Camera]")

