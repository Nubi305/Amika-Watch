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



def test_a_test_that_passed_on_retry_is_reported_with_its_first_failure():
    """D-170: xcodebuild -retry-tests-on-failure runs a failed test again; one that then passes is 'passed on retry'."""
    log = "\n".join([
        "2026-12-04T02:00:00.1Z Test Case '-[AmikaPhoneUITests.AliveBlinkUITests testSheBlinks]' started.",
        "2026-12-04T02:00:01.1Z /Users/runner/work/A/AmikaPhoneUITests/AliveBlinkUITests.swift:39: error: "
        "-[AmikaPhoneUITests.AliveBlinkUITests testSheBlinks] : Failed to get background assertion for target app",
        "2026-12-04T02:00:01.2Z /Users/runner/work/A/AmikaPhoneUITests/AliveBlinkUITests.swift:40: error: "
        "-[AmikaPhoneUITests.AliveBlinkUITests testSheBlinks] : a later message",
        "2026-12-04T02:00:02.1Z Test Case '-[AmikaPhoneUITests.AliveBlinkUITests testSheBlinks]' failed (12.000 seconds).",
        "2026-12-04T02:00:03.1Z Test Case '-[AmikaPhoneUITests.AliveBlinkUITests testSheBlinks]' passed (9.000 seconds).",
        "2026-12-04T02:00:04.1Z Test Case '-[AmikaPhoneUITests.DeleteAllUITests testWrongWord]' failed (5.000 seconds).",
        "2026-12-04T02:00:05.1Z Test Case '-[AmikaPhoneUITests.DeleteAllUITests testWrongWord]' failed (5.000 seconds).",
    ])
    found = ci_summary.summarize(log)
    assert found["passed on retry"] == [
        "AmikaPhoneUITests.AliveBlinkUITests testSheBlinks (first failure: Failed to get background assertion for target app)"
    ]
    # Failed on both tries: still a failed test. Passed on retry: not listed as failed.
    assert found["failed test"] == ["AmikaPhoneUITests.DeleteAllUITests testWrongWord (5.000 s)"]


def test_no_retry_section_without_a_retry():
    assert "passed on retry" not in ci_summary.summarize(LOG)


def test_a_pass_in_a_later_step_is_not_a_retry():
    """Run 47259536886: DesignUITests failed in the Watch step and passed in the Ultra step; that is a failure."""
    log = "\n".join([
        "2026-12-04T03:30:42.1Z ##[group]Run set -o pipefail",
        "2026-12-04T03:40:00.1Z /Users/runner/work/A/AmikaWatchUITests/DesignUITests.swift:128: error: "
        "-[AmikaWatchUITests.DesignUITests testEveryWatchScreen] : Failed to tap Button (First Match)",
        "2026-12-04T03:40:01.1Z Test Case '-[AmikaWatchUITests.DesignUITests testEveryWatchScreen]' failed (41.736 seconds).",
        "2026-12-04T03:49:28.1Z ##[group]Run mkdir -p build",
        "2026-12-04T03:55:00.1Z Test Case '-[AmikaWatchUITests.DesignUITests testEveryWatchScreen]' passed (300.000 seconds).",
    ])
    found = ci_summary.summarize(log)
    assert "passed on retry" not in found
    assert found["failed test"] == ["AmikaWatchUITests.DesignUITests testEveryWatchScreen (41.736 s)"]
