---
title: Tests
type: findings
---
# Tests

## F-tests-1401 Three honesty tests fail by the clock: day_care.repair drops 'Did you eat yet?' on a Saturday evening
On 2026-12-05 at 20:21 UTC (a Saturday), amika-brain pytest failed in tests/test_brain_protocol.py::test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote[...Did you eat yet?...], tests/test_bridge_live.py::test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial and tests/test_seam_bridge_paths.py::test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial: the reply lost 'Did you eat yet?'. honesty.repair_text keeps it; the her-day rule (day_care.repair, brain.py:647) drops it as her day given to him, since the weekend evening scene holds the word. The same three fail on a clean eedb04b and on parity-guard's 2c2fa7d, and pass with TZ=America/Los_Angeles or TZ=Asia/Tokyo (12:21 and 05:21 local). The tests do not pin the brain's clock.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-tests-2100 Full AmikaCore suite under load: a 2 s verdict bound missed
Under the full AmikaCore suite (2441 tests in 450 suites) the clean-verdict test with a 2 s bound failed: 'Suite StopPhraseVerdictTests failed after 87.083 seconds with 1 issue.' The clean and flagged cases now use a 120 s bound; the late-verdict case keeps a short bound and expects not a stop.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1074 tool","89d01067:L1079 agent"],"by":["claude-code"]} -->

## F-tests-2101 A new Watch reply needs its tally raised in WatchReplyFenceTests
Adding a reply to the Watch in PhoneModel.swift fails WatchReplyFenceTests: everyReplyToTheWatchPassesTheOneGate() failed after 50.108 seconds with 1 issue. Fix: raise the PhoneModel.swift tally from 10 to 11 and name the new sender in a comment (endTalkQuietly). Fixed in 4116c09.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L598 agent","89d01067:L610 agent"],"by":["claude-code"]} -->

## F-tests-2102 Script tests must run with the gate's interpreter
Plain `python3 -m pytest` on .github/scripts fails with `ERROR .github/scripts/test_watch_reply.py` and `Interrupted: 1 error during collection`. Run with amika-watch-bridge/.venv/bin/python (PY in check_all.sh): 562 passed, 1 skipped.

<!-- librarian {"since":"2026-12-12","evidence":["89d01067:L1497 tool","89d01067:L1499 tool","89d01067:L1511 tool"],"by":["claude-code"]} -->

## F-tests-17700 On Linux, a @MainActor test resumes on the cooperative pool after a GCD timer, so wall-clock bounds in it can overrun
Measured with an instrumented test (ZZDebugDeadline, deleted): with the pool's threads held for 2 s, a main-actor resume after a 0.05 s GCD timer took 3.95 s. The isolated Deadline returned at 0.2 s. check_all on 5c4cb63 failed: PhoneTurnRound8Tests.boundedScreen measured 13 s against a 0.2 s bound. Fix in 17133f9: the value case of aDeadlineReturnsTheValueOrNilWhenLate gets a 600 s bound; the round 8 test checks the bound, not the clock. The iPhone's main-thread behaviour is not measured.
Unsure (self-check): The claim credits the fix to 17133f9, but 17133f9 only gave the value case of aDeadlineReturnsTheValueOrNilWhenLate a 600 s bound; the GCD-timer change to Deadline and the round 8 test change were in 5c9ea0b, per its commit message. The transcript: "round 8's bounded-screen test checks the bound, not the clock" (L5043, L5233).

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L5002","722d2df1:L5008 tool","722d2df1:L5010 agent","722d2df1:L5015 tool","722d2df1:L5023 tool","722d2df1:L5032 tool","722d2df1:L5043 agent","722d2df1:L4968 tool","722d2df1:L5232 agent","722d2df1:L5233 tool"],"by":["claude-code"]} -->

## F-tests-17701 A one-off read of a 600 ms screen after 900 ms failed under the full parallel run
FableAppReviewRound6Tests' late-verdict test read the verdict once after 900 ms. Under check_all's full parallel run it failed with `Expectation failed: (late?.showsCard → nil) == true`, while run alone it passed 5 of 5 times. Fix: poll for the verdict up to 600 s and return as soon as it arrives (28bf3c3). Covered by the wait rule in F-ci-113.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L8779 tool","722d2df1:L8789 tool","722d2df1:L8792 agent"],"by":["claude-code"]} -->

## F-tests-17702 Route probe fails on held-out turns that are dicts
Running a throwaway route probe over the held-out set failed with: "Could not cast value of type 'Swift.Dictionary<Swift.String, Any>' (0x7f87a81be680) to 'Swift.String'" (ZZRouteProbe.swift:18). Held-out turns are sometimes dicts with kind note or context. Fix: keep only the turns whose text is a string before the probe runs.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L12039 tool","722d2df1:L12044 tool","722d2df1:L12047 agent"],"by":["claude-code"]} -->

## F-tests-17703 Source-pinned tests break when a guard's wording changes; a 5 s wait ceiling flaked under load
Tests that read the app's source pin exact text: WatchReplyFenceTests (connectivity.began comment), BridgePairingTests.chatFence ("guard brain.current(id) else { return true }") and DeleteAllDuringLearnTests failed on the round 36 wording change, and each was updated to the new text. FableReviewRound2ChainTests waited a fixed 5 s and was raised to 600 s, still polling every 10 ms; lint_test_waits.py passes. A DeleteAllDuringLearn test that deletes her memory folder once without checking for errors was flagged to the lead as a possible cause of a folder left behind.

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L15870 tool","722d2df1:L15876 agent","722d2df1:L15930 agent","722d2df1:L15949 agent","722d2df1:L15953 tool"],"by":["claude-code"]} -->

## F-tests-17704 BrainLearnTests races under full check_all load (blocking semaphore wait)
Two BrainLearnTests tests failed in the first round 5 check_all run on claude/v15-phone-turn under load. Cause: they used a blocking semaphore wait. Fixed in the test file; check_all was rerun. Use non-blocking waits or generous bounds in learner tests so they do not race under the full run.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->
