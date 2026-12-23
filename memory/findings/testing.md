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

## F-testing-26801 DeleteAllDuringLearnTests failed once under the full parallel run
DeleteAllDuringLearnTests (the Delete All mid-call test) failed once in a full parallel swift test run, where it took about 18 s, and passed 2 of 2 when run alone with --filter DeleteAllDuringLearn. Treated as load-sensitive; not measured further.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L9682 tool","812182fb:L9693 tool","812182fb:L9696 agent"],"by":["claude-code"]} -->

## F-testing-26802 DeleteAllDuringLearnTests can fail under a loaded parallel run
DeleteAllDuringLearnTests.swift:113 ('On her mind's governor: Delete All mid-call stores no row...') failed with `!FileManager.default.fileExists(atPath: folder.path)` returning false (the /tmp/amika-deleteall-learn-<uuid> folder still existed). It took 18.6 s in a loaded wide-filter parallel run and passed 2/2 alone in 0.9 s. Reported to the lead, which routes it to phone-turn.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10117 agent","812182fb:L10225 tool"],"by":["claude-code"]} -->

## F-testing-28900 Routing calendar adds to the iPhone breaks Mac-route tests
After calendar adds were wired into Hands, the filter Errands|Hands|Calendar|MacNeed|BrainChoice|RouteMirror|Mirror failed 9 issues, e.g. RouteMirrorTests.swift:97 'Expectation failed: (got.route.path → .hands) == .macAwayWithHer' and MacNeedTalkTests.swift:64 'Expectation failed: (MacNeed.of(line) → nil) == (need → .tools)'. Fixed by keeping adds on the Mac while it is paired (BrainChoice.swift) and updating the expectations in RouteMirrorTests.swift and HandsTests.swift; then 316 tests passed.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L278 tool","4cb2a130:L283 agent","4cb2a130:L291 agent","4cb2a130:L296 agent","4cb2a130:L297 tool"],"by":["claude-code"]} -->

## F-testing-2800 Source-text tests fail when the PhoneHands source lines they quote change
Replaces F-testing-26800.

Source-text tests fail when the PhoneHands or PhoneModel source lines they quote change. Tests that check the text of AmikaPhone/Services/PhoneHands.swift and PhoneHandsAlarmKit.swift: HandsTruthTests.swift thePhoneTakesTheSystemsAnswer, HandsHistoryTests.swift phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt, HandsOutcomeTests.swift phoneHandsRecordsTheRefusedPathToo (quotes 'if let failed = await act(reply) { outcomes.record(turnId, .refused); return failed }'), and RouteMirrorTests.swift theAppTakesTheSameStepsInTheSameOrder (quotes the PhoneModel answerOnIPhone steps). Any edit to the quoted lines fails them with 'Expectation failed' until the expected text is updated. Tried: a wide Swift filter after round 30 edits: 'recorded an issue at HandsTruthTests.swift:44:9: Expectation failed'. Worked: updating the expected strings in the tests.

<!-- librarian {"since":"2026-12-17","evidence":["5a4b1d65:L528 agent","5a4b1d65:L536 agent","5a4b1d65:L436 tool","5a4b1d65:L442 agent"],"missed":["2026-12-19 known_failure"],"by":["claude-code"]} -->
