---
title: Testing
type: findings
---
# Testing

## F-testing-48000 Deed-rule replays skip the brain's order of checks, so they miss life-question skips
Seen on 2026-12-06. The offline replays of the deed rule call the rule directly and never go through the brain's order of checks, so they missed the life-question skip described in the deed-care finding. The assistant's view: true-word's 450-case blind review likely has the same blind spot. Not yet changed; the fix choice is open with the lead.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L11816 agent"],"by":["claude-code"]} -->

## F-testing-01 Moments log test read the clock and timing fields and failed on a chance match
test_the_log_holds_no_text_and_no_health (amika-watch-bridge/tests/test_moments.py) failed in CI run 46951518192 on the needle '433': a timing or timestamp field matched by chance while the claim wrote nothing. Fix: the test uses read_log_content from tests/conftest.py, which drops the clock, salt and timing fields before searching. Commit ed28884.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L7722 agent","ca86516d:L7756 agent","ca86516d:L7780 agent"],"by":["claude-code"]} -->

## F-testing-02 Art tests run in their own venv with pinned packages
The art suite runs in CI with: pip install pillow==13.0.0 numpy==2.5.5 pytest==9.1.1 && python -m pytest art -q. Locally it ran in a scratch venv; the result was 180 passed (art) and 32 passed for the art merge check.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L7240 tool","ca86516d:L7242 agent","ca86516d:L7250 tool","ca86516d:L7261 tool"],"by":["claude-code"]} -->

## F-testing-2200 AmikaCore swift test: one check_all run crashed in MindGovernorLoadTests
In the check_all run botcsavak, the AmikaCore swift test step printed 'Exited with unexpected signal code 4' and 'Fatal error: Index out of range', with a thread in SlowLoadMindEngine.load (MindGovernorLoadTests.swift:41), and the step read FAILED. A standalone `swift test` in AmikaCore/ rerun passed: 3215 tests in 593 suites passed after 150.466 s with 1 known issue. The one speaks-first failure in that run was the plan test that assumed default event lines.
Unsure (self-check): The note says the one speaks-first failure was the plan test that assumed default event lines, but the visible output shows the failing speaks-first tests were speaksFirstWritesHerMorningThroughTheAppsWriter (CoreTests.swift:157 and 159), a morning-line test; the plan-op test is not shown failing. The transcript: "✘ Test speaksFirstWritesHerMorningThroughTheAppsWriter() recorded an issue at CoreTests.swift:157:9" (L6875).

<!-- librarian {"since":"2026-12-13","evidence":["e16b16d4:L6868 tool","e16b16d4:L6875 tool","e16b16d4:L6896 tool"],"by":["claude-code"]} -->
