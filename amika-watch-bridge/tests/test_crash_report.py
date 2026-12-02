"""Resilience (docs/SPEC_STATUS.md 2.9, spec 21.1): the apps' "Send report" after a crash is one line of versions
posted to the existing /feedback (AmikaCore CrashReport.feedbackLine): no new endpoint, no schema change."""

# The line AmikaCore builds (CrashMarkerTests pins the same text on the Swift side).
LINE = "[crash report] app=watch version=1.5 build=42 os=watchOS 26.2 sent=2026-12-02T10:00:00Z"


def test_feedback_takes_the_crash_report_line(client, auth):
    r = client.post("/feedback", json={"said": LINE, "should_say": ""}, headers=auth)
    assert r.status_code == 200, r.text


def test_the_crash_report_needs_the_key_like_all_feedback(client):
    assert client.post("/feedback", json={"said": LINE, "should_say": ""}).status_code == 401
