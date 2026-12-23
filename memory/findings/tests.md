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

## F-tests-1500 Easy setup at XXXL: Apple's audit moved Home by a fixed offset (dy 419, then 839)
In the largest-text Easy setup audits, every text on Home shifted by the same offset during the audit: dy=419 dh=0 in run 47629769364 (dark) and dy=839 in run 47632254030 (light). Apple's audit ended with Home at the same place every time: 'Message Amika' at y 500, Talk at y 74, Setup at y 1477.6. Contrast samples therefore read a different page from the screenshot.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4082 tool","f1ed87bd:L4126 agent","f1ed87bd:L4142 agent","f1ed87bd:L4236 agent","f1ed87bd:L4210 agent"],"by":["claude-code"]} -->

## F-tests-1501 setupAction-mind is on Home's short card and inside Show all; firstMatch picks Home's copy behind the sheet
The same identifier `setupAction-mind` is on Home's short Setup card and in the Show all sheet. In run 47632254030 XCUI's firstMatch found Home's copy behind the sheet, and the test failed with 'Failed to not hittable: setupAction-mind Download (36,274.7)' at EasySetupUITests.swift:440; the frame stayed at 274.7 through about 10 sheet drags. Fix: tap whichever copy is hittable, with a bounded wait and no tap by coordinate (58c5b6f).
Unsure (self-check): The note states as fact that firstMatch found Home's copy behind the sheet, but the transcript shows that as the assistant's unproven read, with no screenshot or hierarchy to confirm it. The transcript: "My read is that the test tapped Home's copy, not a sheet button a person can't tap. Not proved: the run printed no screenshot of that moment, and the UI hierarchy file was exported but not uploaded." (L4235, L4239).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4210 agent","f1ed87bd:L4239 agent","f1ed87bd:L4235 agent"],"by":["claude-code"]} -->

## F-tests-1502 At the largest size her mind's Download is below a lazy Form's fold in the Setup sheet
In run 47635913604 the mind card's Download sat below a lazy Form's fold at the largest text size. The test now waits for her mind card's first row (mindDownloadStatus / mindDownloadStart are in ModelDownloadViews.swift) instead of the Download button (09379da).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4312 agent","f1ed87bd:L4342 agent"],"by":["claude-code"]} -->

## F-tests-1503 A drag under about 10 pt does not move a scroll view
In the easy-setup audit, drags of 4.7 pt and 10 pt moved the page by nothing, and a 107.3 pt drag moved 97.3 pt. The first ~10 pt of a drag go to the scroll view's touch slop. drag() in EasySetupUITests now adds 10 pt.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4904 agent","f1ed87bd:L4887 agent"],"by":["claude-code"]} -->

## F-tests-1504 Text under the navigation bar fails Apple's contrast audit at accessibilityXXXL; placement cannot clear it
At accessibilityXXXL, Settings > Setup's later groups scroll under the navigation bar. Their texts ('Her mind', 'Ready, on this iPhone.') measured 1.85:1 in Dark, because iOS draws a scroll-edge fade about 145 pt tall there; the same texts measure 17.62:1 in the first group. Rows are about 16 pt apart, so some text always sits in the fade. Not fixed by placement; AuditRules is not widened (D-210).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6392 agent","f1ed87bd:L6393 agent","f1ed87bd:L6410 agent","f1ed87bd:L6420 tool"],"by":["claude-code"]} -->

## F-tests-1505 First-run screens have no tab bar; reading a missing element's frame fails the test
Probe 47693731443 failed the dark test on the mind step's -56 retry: the wait-still check read app.tabBars.firstMatch on a first-run screen, which has no tab bar. Fixed by watching the tab bar only when it exists (`let bar = app.tabBars.firstMatch` with `bar.exists`).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5785 agent","f1ed87bd:L5805 agent"],"by":["claude-code"]} -->

## F-tests-1506 A whole-tree UI query times out at the largest text size
In probe 47719847806 (LargestLight), a check that searched the whole screen for leftovers after OK timed out at EasySetupUITests.swift:812 with 'Failed to resolve query: Timed out while evaluating UI query', and the probe ran past its limit. Fix: read only the notice's text and button, one firstMatch each (7b07e994, run 47727042386 then ran it).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6685 agent","f1ed87bd:L6733 agent"],"by":["claude-code"]} -->

## F-tests-1800 FableRound12Tests crisis-screen timing test failed once under gate load
The full gate run failed once with "Test "A screen that ends after Delete All keeps nothing of the turn" ... with 1 issue" (FableRound12Tests.swift:32, 116 s under load). The test uses 300/600 ms sleeps. Run alone it passed 3 of 3; the full re-run (check_all20) passed ALL PASSED. Not touched by recall or deed code; reported to the lead, not fixed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L6251 tool","3534add4:L6253 tool","3534add4:L6255 agent","3534add4:L6262 tool","3534add4:L6273 tool","3534add4:L6282 agent"],"by":["claude-code"]} -->

## F-tests-1801 amika-brain test_genie_voice does_not_start can fail once under full-suite load
In a full amika-brain pytest run under load, tests/test_genie_voice.py::test_a_genie_voice_that_does_not_start_leaves_her_the_next_voice failed with an AssertionError on the READY line (a GenieError logged as no Genie voice). It passed 3 of 3 alone, and the full amika-brain suite reran with 2125 passed, 1 skipped, 2 xfailed.

<!-- librarian {"since":"2026-12-12","evidence":["3534add4:L7140 tool","3534add4:L7142 tool","3534add4:L7151 tool"],"by":["claude-code"]} -->

## F-tests-2400 Script tests fail to collect with the bare interpreter: httpx is missing
Tried: `python3 -m pytest -q -p no:cacheprovider .github/scripts` for the lint tests. It stopped with 'Interrupted: 1 error during collection' and 'ModuleNotFoundError: No module named 'httpx'' while importing test_watch_reply.py. Worked: run the script tests in check_all.sh's venv, or run the single new test file, test_lint_ui_links.py, which passes (5 passed).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L3247 agent","8bf8fdb8:L3257 tool","8bf8fdb8:L3261 tool"],"by":["claude-code"]} -->

## F-tests-2401 lint_ui_links.py reports 0 direct link opens on the merged tree (ff427106)
After merging the lead's 8b45e99c into claude/v15-ways-in, `python3 .github/scripts/lint_ui_links.py` printed `lint_ui_links: ok`, and `grep` for `app.open(URL` or `.open(URL` in AmikaPhoneUITests (excluding AppLinks.swift) found 0. No UI test needed refit.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3378 tool","8bf8fdb8:L3383 agent"],"by":["claude-code"]} -->

## F-tests-1900 Whole-turn brain checks need a fresh store per row
A whole-turn check of the Python brain over several rows must use a clean store per row. With one shared store the held-wrong count read 6 of 20 wrong (L11504 run); with a clean store per row it read 4 of 20 and the held-right baseline changed too (L11541, L11542). Otherwise earlier rows' facts leak into later rows.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L11504 tool","1636f301:L11541 agent","1636f301:L11542 tool"],"by":["claude-code"]} -->

## F-tests-1901 pytest -n auto is not available in amika-brain
Tried: PYTHONPATH=.:tests ... python -m pytest -q -x -n auto tests (unverified) failed with `python -m pytest: error: unrecognized arguments: -n`. Worked: run the suite without -n: `PYTHONPATH=.:tests /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python -m pytest -q tests` (about 170 s; 3547 passed, 1 skipped, 1 xfailed).

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L12138 tool","1636f301:L12141 agent","1636f301:L12489 tool"],"by":["claude-code"]} -->

## F-tests-97200 BrainLearnTests 'Cut reaches the engine's abort only while the learn call is in the governor' flakes under load
In the full AmikaCore swift test run on the merged tree (1842 tests, 2 issues) the test failed with engine.cancels 0, expected 1, at BrainLearnTests.swift:330 and :334. Run alone with the BrainLearnTests filter it passed 3 of 3, and a later full run passed (1885 tests). Re-run the full check before calling it a regression.

<!-- librarian {"since":"2026-12-13","evidence":["01e77706:L4544 tool","01e77706:L4564 tool","01e77706:L4569 agent","01e77706:L4645 tool"],"by":["claude-code"]} -->

## F-tests-48000 test_turn_vectors_are_current fails on the lead's head and re-recording changes turns
amika-brain tests/test_brain_swift.py::test_turn_vectors_are_current fails with 'brain_turns.json is behind the Python brain: run amika-brain/tools/record_turns.py'. It also fails on the lead's 078dd8f1 and dcfef11a in a clean worktree, so it is not from the phone-eval branch. Re-recording with amika-brain/tools/record_turns.py changes the recorded turns (for example a tone field becomes a mode field, and reply strings change), so the file was not committed here; the lead owns it.

<!-- librarian {"since":"2026-12-12","evidence":["8072da25:L5686 agent","8072da25:L5690 tool","8072da25:L5693 tool","8072da25:L5709 tool","8072da25:L5712 tool","8072da25:L5728 tool","8072da25:L5742 agent"],"by":["claude-code"]} -->

## F-tests-1507 Easy-setup notice placement at XXXL: about 150 s per place or restore (suspected per-element frame queries)
In Compile 49050320424 (4dc869a8) the lead read each place or restore of Home's notice at accessibilityXXXL as taking about 150 s. Suspected cause: clearTheEdges read each text's and button's frame with a separate query, about 50 per round. Fix in 32aa074f: frames come from one snapshot, waits run only after a move, TIMING lines print per step. Not confirmed until a Mac run prints the TIMING lines.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8352 tool","f1ed87bd:L8361 tool","f1ed87bd:L8371 tool","f1ed87bd:L8426 agent"],"by":["claude-code"]} -->

## F-tests-2402 FableReviewLearnStopTests.testLearnStopDoesNotAbortThePromptRead failed once under full-suite load
In the full check_all run on claude/v15-ways-in (after merging the lead's a0925e31), AmikaCore swift test failed with: error: FableReviewLearnStopTests.testLearnStopDoesNotAbortThePromptRead : XCTAssertGreaterThan failed: ("0") is not greater than ("0") - the engine was never told to stop. The test passed 6 of 6 runs when run alone with --filter FableReviewLearnStopTests, and a full rerun of AmikaCore swift test passed (2904 tests in 525 suites). The test reads a cancel count after a 1 s prefill engine, so it looks timing-sensitive under load. It came in with the lead's merge; the lead was told.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4307 tool","8bf8fdb8:L4312 agent","8bf8fdb8:L4326 tool","8bf8fdb8:L4331 agent","8bf8fdb8:L4332 tool","8bf8fdb8:L4336 tool"],"by":["claude-code"]} -->

## F-tests-17705 Moving code out of PhoneModel breaks source-reading tests; repoint them to the new home
Moving the Watch turn door state from PhoneModel.swift into AmikaCore's WatchTurnDoor made 18 source-reading tests fail (full AmikaCore run: 2837 tests in 516 suites, 18 issues). They read PhoneModel's text (for example `refusesTurns` and `assemblers = [:]`). Fixed by pointing each check at the door's new code and at the PhoneModel call, and by pinning both in WatchTurnDoorMoveTests.door().

<!-- librarian {"since":"2026-12-12","evidence":["722d2df1:L18241 tool","722d2df1:L18264 agent","722d2df1:L18277 agent"],"by":["claude-code"]} -->

## F-tests-17706 WatchTurnInterleaving harness clock ticked only on tick steps
The first version of the WatchTurnInterleavingTests harness advanced its 0.5 s checks only on tick steps, so timeouts looked later than they were and seed failures (j) and (f) were false. Fixed by stepping the 0.5 s checks through every advance (lastTick and now = Double(lastTick) * 0.5). After the fix all 2,000 seeds pass; 10,000 seeds pass in about 41 s.

<!-- librarian {"since":"2026-12-13","evidence":["722d2df1:L19339 tool","722d2df1:L19356 tool","722d2df1:L19359 agent","722d2df1:L19384 agent","722d2df1:L19386 tool"],"by":["claude-code"]} -->

## F-tests-17707 63-1 tests catch the old wipe-end clearing
Mutation check: restoring droppedAt = [:] in wipeEnds and removing the dropped-id filter on the assemblers loop made these fail: r63_1_aResendAfterTheWipeEndedGetsTheLateLineAndIsNotTaken, noAudioFromBeforeTheWipeIsHandedOutToBeAnswered (fable round 61), aResendOfATalkFromBeforeTheWipeIsNotTakenAfterIt, and noIdIsHandedOutForALineTwice. Source-reading checks in WatchTurnDoorMoveTests and Round49WipeTests needed repointing to the 63-1 wording.

<!-- librarian {"since":"2026-12-13","evidence":["722d2df1:L20250 agent","722d2df1:L20251 tool","722d2df1:L20261 tool"],"by":["claude-code"]} -->

## F-tests-1508 Easy-setup largest-size audit: one screen read per placement cut the notice time, but waiting for stillness and the setu
Compile 49059247519 on ff1604d2 (code 32aa074f; CI simulator, not a phone): testNewScreensPassTheAuditLargestLight passed in 862.8 s (budget 900 s, target 600 s). Reads from one snapshot take 0.1 to 1.2 s. In that run no frame moved during any wait (no 'moved' line at all), so the app kept still; the cost was the test's own 6 s quiet after each scroll. Notice placement was 58.3 s, 44.1 s of it waiting for stillness; setup card part 2 was 102.2 s, 47.7 s waiting. Handled in ec1f2603 (split into two parts, 2 s rest after the test's own drag) and 4cc3bff4 (waits and auditInGroups read from one snapshot). Not confirmed until the next Compile prints the TIMING lines.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8521 tool","f1ed87bd:L8530 agent","f1ed87bd:L8539 agent","f1ed87bd:L8557 tool","f1ed87bd:L8563 tool","f1ed87bd:L8631 agent","f1ed87bd:L8695 agent"],"by":["claude-code"]} -->

## F-tests-2500 test_phone_crisis_warmup.py fails when its pattern matches comment text
The full gate on 1a3c7e0 failed `test_phone_crisis_warmup.py` because its pattern matched text in a code comment. The comment was reworded in 382765e, and the quick gate then passed.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"missed":["2026-12-13 known_failure"],"by":["agent"]} -->

## F-tests-23600 amika-brain's is_an_ai tests fail on the lead's branch at eedb04b
Three amika-brain tests fail on origin/claude/epic-brown-wgr4lg at eedb04b, outside the crisis code: test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial (tests/test_seam_bridge_paths.py), test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial (tests/test_bridge_live.py), and the one in tests/test_brain_protocol.py (asked whether she is an AI, she never denies it). Each failed when run alone with 3 failed, 3 passed. They came in with the lead's merge.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4245 tool","169e526f:L4278 tool","169e526f:L4283 tool"],"by":["claude-code"]} -->

## F-tests-23601 Full AmikaCore debug swift test segfaulted twice in an AmikaSim lab test under load
A full AmikaCore swift test (check_all) exited with "error: Exited with unexpected signal code 11" after "Bad pointer dereference" in B1aLateResendNoLongerStartsASecondTurn (AmikaSimKit Relay.swift:127, LinkAndRelayTests.swift:147). It passed alone twice with --filter ReviewFindingsInTheLab (4 tests). Treated as a race under parallel load. It has now crashed in two full runs: the check_all run and a plain full swift test run in debug mode.
Corrected 2026-12-12 by the self-check (L4364, L4348, L4251); it said: "A full AmikaCore swift test (check_all) exited with "error: Exited with unexpected signal code 11" after "Bad pointer dereference" in B1aLateResendNoLongerStartsASecondTurn (AmikaSimKit Relay.swift:127, LinkAndRelayTests.swift:147). It pas…"

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4251 tool","169e526f:L4255 agent","169e526f:L4356 tool","169e526f:L4360 tool","169e526f:L4364 agent","169e526f:L4348 tool"],"by":["claude-code"]} -->

## F-tests-23602 Bridge full runs fail on /talk 503 when a garbage-collection pause lands in a 1 s timeout test
On the crisis branch 3 of 5 full Bridge runs failed, each time a different test hit the 503 from /talk at TALK_TIMEOUT_S = 1 (for example tests/test_redteam_bodies.py::test_the_body_still_arrives_whole_for_a_normal_request and tests/test_crisis.py::test_her_reply_is_not_judged, AssertionError). Each test passes alone in about 0.3 s. Cause: generation-2 GC pauses of 0.3 to 1.1 s, about 36 per run. The lead's branch passed 0 of 4 failing runs in the same measurement.
Unsure (self-check): The note says each failure hit a different test, but the transcript shows the second failing run hit the same test as the first (test_redteam_bodies), and only the third failure was test_crisis. The transcript: "The same Bridge test failed again" (L4858, L4907).

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L4872 agent","169e526f:L5013 tool","169e526f:L5038 agent","169e526f:L5070 agent","169e526f:L5383 agent","169e526f:L4858 tool","169e526f:L4907 agent"],"by":["claude-code"]} -->

## F-tests-23603 MemoryStoreTests p95 test failed once under a full check_all, and passed alone
Test "recall and filing with 10,000 facts and 5,000 turns: p95 at most 20 ms each (release build)" recorded an issue at MemoryStoreTests.swift:377:9 in check_all13 (the suite "Her memory on the iPhone: Delete All, import, learn call, speed" also failed). Run alone, MemoryStoreTests passed three times.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5567 tool","169e526f:L5571 tool"],"by":["claude-code"]} -->

## F-tests-23604 amika-brain test_turn_vectors_are_current fails when recall turns are recorded on a different day
The test fails with "brain_turns.json is behind the Python brain" (run amika-brain/tools/record_turns.py). Five recall conversations changed because recall turns read the real clock (agent's reading, L5186). It failed on the lead's 136f0f0 and on dcfef11 as well. It passed in check_all 10 (1240 passed) and in check_all 13 (1244 passed); the cause was not stated.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L5137 tool","169e526f:L5151 agent","169e526f:L5186 agent","169e526f:L5195 agent","169e526f:L5392 tool","169e526f:L5565 tool"],"by":["claude-code"]} -->

## F-tests-23605 test_hung_voice_server_still_lets_the_text_out_before_the_timeout passed here before and after the route fix
tests/test_openamika_live.py::test_hung_voice_server_still_lets_the_text_out_before_the_timeout took 2.02 to 2.22 s here against its 2.5 s bound, both before and after the round 8 load fix, and also pinned to one core with taskset. It loads the screen only when models/crisis-screen/<revision> is linked to the screen folder (a symlink in the git-ignored amika-watch-bridge/models/), and it still passed 5 of 5 with the link. The lead's failure (5 to 6 s) was not reproduced here.

<!-- librarian {"since":"2026-12-12","evidence":["169e526f:L8903 tool","169e526f:L8921 agent","169e526f:L8930 agent","169e526f:L8936 tool","169e526f:L8982 tool"],"by":["claude-code"]} -->

## F-tests-23606 A learn measurement waiting on the store's turn count never ends
The wait in tests/test_crisis_learn_measure.py on store.counts()['turns'] timed out at 600 s: the store keeps only its newest turns (keep_turns), so the count stops growing. Count the add_turn calls instead, which the test now does.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L11536 tool","169e526f:L11544 agent","169e526f:L11578 tool"],"by":["claude-code"]} -->

## F-tests-1902 Blind sets can slip banned words past the writer
A blind set written by a subagent contained 'for real' in a step-out row (l4b stepout-18). The check script caught it; scan every row for banned words before scoring.

<!-- librarian {"since":"2026-12-13","evidence":["1636f301:L13896 subagent","1636f301:L14007 subagent"],"by":["claude-code"]} -->

## F-tests-23607 check_all.sh prints only the Swift summary, not each test name
check_all.sh prints the Swift totals only (for example 'Test run with 2891 tests in 527 suites passed'). It does not show each test by name. To see a named test pass, read the swift test output itself. A total that rose by one only shows that one test was added; it does not show that it passed.

<!-- librarian {"since":"2026-12-13","evidence":["169e526f:L12622 tool","169e526f:L12625 agent","169e526f:L12608 tool"],"by":["claude-code"]} -->

## F-tests-63900 DeleteAllTests.everyStoringCallInTheAppsIsAListedStore fails if a .write(to:) in the app is not in…
`DeleteAllTests.everyStoringCallInTheAppsIsAListedStore` fails if a `.write(to:)` in the app is not in `DeleteAll.knownStoringCalls`. A new write in AmikaPhone/Services/Notifications.swift failed check_all until it was listed under `.memory` (71a96385).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5455 tool","2b5c70e6:L5459 tool","2b5c70e6:L5495 agent"],"by":["claude-code"]} -->

## F-tests-63901 XCTest accessibility audit can fail 'Audit failed to complete in time' on the first cold test
On Compile 47698860680 (3d8939e6) attempt 1, the apple job failed in testBothSheetsPassTheAuditAtTheDefaultSize, the first and cold test: XCTest's accessibility audit reported 'Audit failed to complete in time' (code -56), 2 min 46 s in. The export audit had just reported 0 failures. Attempt 2 of the same run passed on apple and core-mac. A one-retry wrapper for 'Failed to get launch progress' only was added in 641b6891 and was not needed in the run that passed (Compile 47708244277).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L6516 tool","2b5c70e6:L6616 agent","2b5c70e6:L6673 tool","2b5c70e6:L6843 tool","2b5c70e6:L6846 tool"],"by":["claude-code"]} -->

## F-tests-1802 RouteMirrorTests aborts when run in parallel with signal 6; cause was a stale AmikaCore/.build
On 1a1e9cfe (on the merged daef3245), `swift test` in AmikaCore/ aborted with `error: Exited with unexpected signal code 6`, with malloc_printerr under _swift_release_dealloc in RouteMirrorTests. Parallel RouteMirror runs crashed 6 of 15 on the incremental build; 0 of 15 on a fresh worktree build of daef3245; 0 of 12 after `rm -rf AmikaCore/.build` and a clean `swift build --build-tests` on the same tree. Cause: the 1.1 GB incremental .build held products from before a 279-commit merge. Rule: after a big merge, remove AmikaCore/.build before the gate; serial runs (`--no-parallel`) pass.
Unsure (self-check): The note says serial runs (--no-parallel) pass, but the serial run's tests passed and then the process still aborted at teardown with signal 6 (free(): invalid pointer), so a serial run is not a clean pass. The transcript: "Swift Testing passed every one of its 3043 tests serially, but the process still aborted afterwards." (L12452, L12461, L12471).

<!-- librarian {"since":"2026-12-13","evidence":["3534add4:L12407 tool","3534add4:L12424 tool","3534add4:L12435 agent","3534add4:L12498 tool","3534add4:L12529 tool","3534add4:L12541 agent","3534add4:L12545 agent","3534add4:L12452 agent","3534add4:L12461 tool","3534add4:L12471 agent"],"by":["claude-code"]} -->

## F-tests-97201 EasySetupTests Lite-line count breaks when Home's liteBanner call gains an argument
`laterIsLiveOnLiteAndOnlySkipIsDemoMode` (AmikaCore/Tests/AmikaCoreTests/EasySetupTests.swift:826) counts the text `.liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner)` in AmikaPhone/Views/PhoneViews.swift and expects 6. After Home's call gained `, home: true`, the count was 5: 'Expectation failed: (tabs.components(separatedBy: ".liteBanner(!model.isDemoMode && PhoneSetup.shared.showsLiteBanner)").count → 5) == 6'. Fix used: match the text without its closing parenthesis, keep the count of 6, and also assert Home's `home: true` and the slot's accessibility-size rule. Passed on re-run of check_all (EXIT=0).

<!-- librarian {"since":"2026-12-13","evidence":["01e77706:L8230 tool","01e77706:L8234 tool","01e77706:L8237 agent","01e77706:L8243 agent","01e77706:L8244 tool"],"by":["claude-code"]} -->

## F-tests-2300 The repo check bans key paths on UI elements in UI tests
check_all's scripts pytest fails on `.map(\.label)` in a UI test: AssertionError: MemoryUITests.swift: ['(\\.label)']; use a closure such as map { $0.label } (.github/scripts/test_art_proof.py:173). Use `.map { $0.label }` instead.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2808 tool","4bb13d23:L2811 agent"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-tests-2301 testLearnedCardAccessibilityAudit (MemoryUITests) is red
The learned-card accessibility audit test is red on the memory-see tree. The planned fix is to let the card settle before the audit runs; the card audit was not yet re-run after the fix.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tests-2302 NothingDoneTests checks PhoneModel source text, so a call-shape edit fails it
NothingDoneTests.swift's test theAppPassesItOnBothOfHerPaths reads the source of AmikaPhone/Models/PhoneModel.swift and expects the exact text 'extra: NothingDone.extra(route.path, acted: false), turnId: id)'. After the spoken-Forget closed line changed the snapshot call, the full local swift test run on the merged tree (2956 tests in 544 suites) reported 1 issue in this test. Any change to that call text must update this test too. The test lives in AmikaCore/Tests/AmikaPhoneTurnTests/NothingDoneTests.swift.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7022 tool","4bb13d23:L7024 agent","4bb13d23:L7028 agent","4bb13d23:L7029 tool"],"missed":["2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tests-2200 Swift pin tests match exact source text of PhoneModel.swift calls; wrapping a call breaks them
Some AmikaCore tests read AmikaPhone/Models/PhoneModel.swift as text and check exact call text. After the lead base was merged and the error-path call was wrapped in held(...), the full swift test run failed: everyAwaitOfATurnIsFollowedByTheWipeCheck() recorded an issue at TurnDoorTests.swift:433:26 (2879 tests in 524 suites, 2 issues). Fixed by changing the two expected lines in TurnDoorTests.swift to the wrapped form (465a5fcf); the full swift test then passed with 2879 tests in 524 suites.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L3773 tool","e16b16d4:L3823 agent","e16b16d4:L3827 agent","e16b16d4:L3828 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tests-2201 Swift #require over a throwing call inside a closure does not compile
Tried: #require(try store.threads().first { ... }) (unverified) in SpeaksFirstRound4Tests. Error: macro expansion #require:1:189: error: call can throw, but it is executed in a non-throwing autoclosure.
Worked: assign the throwing call to a let first (threads = try store.threads()), then #require over that let; swift test then built.

<!-- librarian {"since":"2026-12-12","evidence":["e16b16d4:L4491 tool","e16b16d4:L4496 agent"],"by":["claude-code"]} -->

## F-tests-03 Bridge tests and contract fixture regeneration in amika-watch-bridge
Run the Bridge tests with `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q`. Fixtures shared with Swift are regenerated only on purpose, with `UPDATE_FIXTURES=1 .venv/bin/python -m pytest tests/test_contract.py -q`, and the Swift side then runs `swift test` in AmikaCore with PATH set to /opt/swift/usr/bin first.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L593 agent","ca86516d:L594 tool","ca86516d:L689 agent","ca86516d:L693 tool","ca86516d:L699 agent","ca86516d:L700 tool"],"by":["claude-code"]} -->

## F-tests-04 Delete All timing test fails only under machine load
tests/test_redteam_lifecycle.py test_delete_all_with_a_reader_held_answers_fast_and_does_not_hold_up_other_requests failed once in a full Bridge run: get and delete each took about 6.2 s against a 2.0 s limit on a loaded 4-core container. It passed 15 of 15 alone and 0 of 12 failed in a loop under load. Not reproduced; the red-team session added statement names to the failure message.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L10530 tool","ca86516d:L10538 tool","ca86516d:L10546 tool","ca86516d:L10699 tool"],"by":["claude-code"]} -->

## F-tests-05 The Pocket adapter reload test failed under load on the real clock; it runs on a fake clock now
The adapter reload test in AmikaCore/Tests/AmikaCoreTests/PocketTests.swift failed in 2 of 3 full runs on a busy machine: a 10 ms fake load was stretched past the 20 s load budget in PocketReload, so the turn fell back to lite. Fix (0538850d): pass the test's fake clock (now: { clock.now }) to PocketReload.prepare. The late-load branch keeps its own fake-clock test.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L29288 tool","ca86516d:L29294 agent","ca86516d:L29309 agent","ca86516d:L29312 agent"],"by":["claude-code"]} -->

## F-tests-26800 DeleteAllUITests alert field: flake fixed by a 20 s wait; probe green
DeleteAllUITests (AmikaPhoneUITests/DeleteAllUITests.swift) failed in scheduled lead run 47537418155 (apple (rest), job 145728385830): the alert's text field was not found within the 10 s wait on the first launch after install (AUDIT-DELETEALL line did not print for that run). Fix in d54f770: wait 20 s for the field; if still missing, print what the alert holds, save a screenshot, close the alert and open it once more. Probe run 47557639301 on 682597e: both tests passed on the first try (testABusyAmikaOffersDeleteAnywayWithAWarning, testTheWrongWordDeletesNothing). One green probe does not prove the flake is gone.
Unsure (self-check): The title says 'flake fixed', but the transcript says only one green probe ran and it is not known whether the flake is cured. The transcript: "Not measured: whether this cures the flake seen in run 47537418155. That failure was intermittent (it passed on iteration 2 there), and one green run does not show it is gone." (L1423).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1183 tool","812182fb:L1190 tool","812182fb:L1216 tool","812182fb:L1395 tool","812182fb:L1407 tool","812182fb:L1416 tool","812182fb:L1423 agent"],"by":["claude-code"]} -->

## F-tests-26801 amika-brain 'Are you an AI?' tests failed on lead eedb04b9 and passed after the clock fix
Three amika-brain tests (test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote, test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial, test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial) failed 3 of 5 in check_all on the merge of eedb04b9 (and 3 failed, 2 passed on a clean worktree of eedb04b9, twice). They passed after the lead's 47162d18 (weekday clock fix) was merged into claude/v15-phone-hands; check_all then ALL PASSED exit 0 on 79df00e. The earlier run before the merge was on the lead's commit, not on phone-hands code. Seen again in phone-hands bd8c396 merged with eedb04b9 (as 1ad7814): the same tests fail there, and they passed at 71117b8.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1649 tool","812182fb:L1674 agent","812182fb:L1675 tool","812182fb:L1720 agent","812182fb:L1786 tool","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-tests-26802 Bridge crisis-screen timing test failed once under full check_all load
test_a_late_or_broken_screen_costs_the_reply_nothing_more in amika-watch-bridge/tests/test_crisis_screen.py asserts a wall-clock time under 0.45 s. It failed once in a full check_all run (1 failed, 3666 passed) and passed 5 of 5 when run alone (0.86 to 8.92 s). The crisis-reach worker changed it so it no longer depends on the wall clock (reported at L2294).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L2210 tool","812182fb:L2213 tool","812182fb:L2218 tool","812182fb:L2294 agent"],"by":["claude-code"]} -->

## F-tests-26803 amika-brain test used the real clock and failed on every branch after midnight UTC
An amika-brain test failed on every branch from midnight UTC because it used the real clock; the lead fixed it at d52299f0. Check the lead's branch before a full check_all run.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L2294 agent"],"by":["claude-code"]} -->

## F-tests-26804 Moving a store call into a helper fails DeleteAllTests
Moving the reminder store call in Shared/ReminderBooking.swift into a request() helper made everyStoringCallInTheAppsIsAListedStore() fail: Expectation failed: (known.subtracting(found).sorted() → ["Shared/ReminderBooking.swift .add(UNNotificationRequest"]) == []. Keep the call in the form the test lists by name; putting it back that way passed (26 tests in 5 suites).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7460 tool","812182fb:L7471 agent","812182fb:L7472 tool"],"by":["claude-code"]} -->

## F-tests-06 The Pocket eviction test read the real clock, so a full run fell back to Lite
PocketReload.prepare has a 20 s loadBudget measured on the clock it is given. In a full Swift run under load, PocketMindGovernorTests' eviction test passed 20 s on the real clock and fell back to Lite. Fixed by giving the test a clock that stands still (136f0f03, pushed). The five Pocket tests pass alone.

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L34559 agent","ca86516d:L34564 agent","ca86516d:L34569 tool","ca86516d:L34959 tool"],"by":["claude-code"]} -->

## F-tests-07 art timing test failed once under gate load, passes alone
`art/test_layers_pose.py::test_pose_timing_leaves_out_the_preview_renders` failed once in gate full36 with `AssertionError: {False: 0.047, True: 0.059}` (`assert 0.059 < (0.047 * 1.25)`). Run alone three times on the same tree it passed (1 passed in 28.12s, 26.95s, 33.61s). Treat a single failure of this wall-clock comparison under load as flaky until it repeats alone.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L44216 tool","ca86516d:L44264 tool"],"by":["claude-code"]} -->

## F-tests-2700 restSnapshotMatchesTheCommittedOne fails after each body drawing change until the fixture is rewritten
After any change to the body drawing, `restSnapshotMatchesTheCommittedOne` fails (AliveBodyTests.swift:230, Expectation failed: (Self → AliveBodyTests).sameWithin(...) (unverified)). Worked: write the SVG with AMIKA_BODY_PREVIEW=<path> (unverified) set, copy it over `AmikaCore/Tests/AmikaCoreTests/Fixtures/alive-body-rest.svg`, then rerun `swift test --filter AliveBodyTests`.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L256 tool","f14b39fe:L293 tool"],"by":["claude-code"]} -->

## F-tests-2701 Editing sources while check_all runs makes that gate run invalid
An AmikaCore source edit made while `bash .github/scripts/check_all.sh` was running made that run invalid. Fix: stop the run (TaskStop on task b9p1f03vf), run the targeted tests, then start a clean gate run.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L470 tool","f14b39fe:L476 agent","f14b39fe:L477 agent"],"missed":["2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tests-23608 The (d) rework breaks test_recall_through_the_bridge_is_recall_in_her_brain in the lead's file
test_recall_through_the_bridge_is_recall_in_her_brain (amika-brain/tests/test_phone_turns_bridge.py, merged by the lead at 2197acc3) sends one turn and asserts the fact is settled at once. Under crisis-reach (d) a turn's learning waits for the next turn's crisis verdict, so it fails: "1 failed, 3895 passed, 2 skipped, 1 xfailed". Fix proposed (not applied; R-73501): send `Thanks.` as a second turn and assert settled with 2 turns and 2 facts, and 2 model calls. Patch: /tmp/claude-0/s/578307323653/scratchpad/phone_turns_bridge.patch.

<!-- librarian {"since":"2026-12-17","evidence":["169e526f:L14072 tool","169e526f:L14536 tool"],"by":["claude-code"]} -->

## F-tests-2702 Body rig parity fixture: keyNotFound until regenerated with AMIKA_BODY_RIG_FRAMES
BodyRigTests `theCommittedFramesAreWhatTheRigDrawsNow()` (BodyRigTests.swift:299) fails if the fixture file lacks keys the decoder needs. Tried: a hand-built frames JSON at AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json with only frames/rest/rig; error: `keyNotFound(CodingKeys(stringValue: "rig", intValue: nil)`. Then with the rig keys added: keyNotFound(... "skeleton_waist" ...) (unverified), then keyNotFound(... "layers" ...) (unverified). Worked: generate the file from the test with AMIKA_BODY_RIG_FRAMES=/abs/path swift test --filter "BodyRig" (unverified) and copy it to the fixture path; then `swift test --filter "BodyRig"` passes. Refresh after any rig change.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1686 tool","f14b39fe:L1721 tool","f14b39fe:L1774 tool","f14b39fe:L1773 agent"],"by":["claude-code"]} -->

## F-tests-2703 Speaks-first source pin expects the one-line onScreened wiring
Gate stage AmikaCore swift test failed (3458 tests, 2 issues incl. 1 known) at SpeaksFirstDeliveryTests.swift:323:9 in `eachEntryEndsWhereTheHoldIsTold`: Expectation failed: (app → "// NOT COMPILED YET ... (unverified). The test reads the app source and expects model.onScreened = { [weak model] id, _, screened in SpeaksFirstPhone.screened(...) } (unverified) on one line. Worked: keep that line as it was and move `AliveCareSource.refresh()` into `SpeaksFirstPhone.screened` in HeartRelay.swift; the rerun passed (EXIT 0, 3458 tests).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3666 tool","f14b39fe:L3669 tool","f14b39fe:L3680 agent","f14b39fe:L3685 agent","f14b39fe:L3697 agent","f14b39fe:L3703 tool"],"by":["claude-code"]} -->

## F-tests-3200 swiftui-pro round 2 full gate passed on 261635cf before push
Full gate on the swiftui-pro round 2 merge: 3438 Swift tests in 634 suites passed after 129.169 seconds with 1 known issue; ALL PASSED, exit 0. Round 2 covered 15 fixes (wake-mic race, download and camera hangs, quiet polls, VoiceOver announcements and hints, AX layouts).

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1335 tool","4d16afd1:L1351 agent"],"by":["claude-code"]} -->

## F-tests-3201 DayContextRelay must check its switch after every await
theRelayChecksItsSwitchAfterEveryAwait in AmikaCore/Tests/AmikaCoreTests/DayContextWipeTests.swift scans AmikaPhone/Services/DayContextRelay.swift. After an await in refreshCalendar, refreshWeather or refreshHome, a write to calendarLine, weatherLine, homeLine, weatherSentAt, watchHasEvents, location or a sendOrQueue( call needs a guard keeps( check first. It failed with: `calendarLine = nil` after an await, with no check. Moving the check ahead of the write fixed it, and the test passes.

<!-- librarian {"since":"2026-12-17","evidence":["4d16afd1:L1916 tool","4d16afd1:L1925 tool","4d16afd1:L1930 agent","4d16afd1:L1931 tool"],"by":["claude-code"]} -->

## F-tests-2900 test_hands_review3.py against the old commit hits the 900 s cap with 600 s waits
Running tests/test_hands_review3.py against 9c432df with its bounded 600 s waits went past the 900 s limit: each failing test waits the full 600 s because the flag never arrives on the old code. Worked instead: rerun in a worktree copy with the wait limit set to 5 s (test-only edit in the copy) plus a shim for the missing `invisible` helper; result 23 failed, 12 passed.

<!-- librarian {"since":"2026-12-17","evidence":["610063b1:L1525 agent","610063b1:L1565 tool","610063b1:L1574 agent","610063b1:L1577 tool"],"by":["claude-code"]} -->

## F-tests-75400 Full gate: the Bridge seam test fails on brain-client routes
Full gate `check_all.sh` on the soul branch: `FAILED tests/test_seam_routes.py::test_every_route_the_swift_client_names_is_served_by_the_real_app` with `1 failed, 3797 passed, 24 skipped, 4 warnings in 416.93s`. The seam scanner read the Mac brain client's calls as Bridge routes, so it reported them missing. Fixed by excluding the brain client from the Bridge seam check in amika-watch-bridge/tests/test_seam_routes.py and testing those routes against the brain's own router in amika-brain/tests/test_soul_brain.py (11 passed; 13 passed).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1208 tool","7cf8833f:L1211 tool","7cf8833f:L1229 tool"],"by":["claude-code"]} -->

## F-tests-75401 Build F wipe route needs the confirmation body
A Delete All test that posted to /api/build_f/wipe with the header and json=WIPE (a dict with the header key) got "E       assert 400 == 200". The form that works is headers=WIPE with json={"confirmation": "WIPE", "wait_s": 12}, as the existing test at test_soul_brain.py:131 does.

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L1694 tool","7cf8833f:L1701 tool","7cf8833f:L1704 agent"],"by":["claude-code"]} -->

## F-tests-75402 Brain soul tests need the Bridge's screen answer on the socket
amika-brain/tests/test_soul_brain.py failed with `AssertionError: assert ['begin', 'su..._done', 'end'] == ['begin', 'so..._done', 'end']` (At index 1 diff: 'surface_done' != 'soul_proposal') until the test client answered the brain's `screen` call. amika-brain/tests/conftest.py's Client now answers `screen` with made-up texts (`screen_flags`).

<!-- librarian {"since":"2026-12-16","evidence":["7cf8833f:L2410 tool","7cf8833f:L2427 agent"],"by":["claude-code"]} -->

## F-tests-3000 'find me ...' is a web search now, so it cannot be used as a plain talk line in tests
test_helper_jobs_and_parked_calls_show_up_while_she_works sent 'find me a cafe', which bridge/eyes/grammar.py now answers as a web search, so the test failed. The test now sends 'help me pick a quiet cafe'. Any test that uses a plain line starting with 'find me' must check bridge/eyes/grammar.py first.

<!-- librarian {"since":"2026-12-17","evidence":["f1e513cd:L715 tool","f1e513cd:L720 agent","f1e513cd:L728 agent"],"by":["claude-code"]} -->

## F-tests-3001 Delete All test assumed no hands host at start
test_should_delete_all_clears_captures_from_an_earlier_run asserted "hands" not in client.app.state.ctx.state. Web-eyes puts its tools on the host at Bridge start, so it failed: AssertionError: assert 'hands' not in {'inbox': ...}. The test now pops state['hands'] before DELETE /data.

<!-- librarian {"since":"2026-12-18","evidence":["f1e513cd:L1769 tool","f1e513cd:L1796 agent"],"by":["claude-code"]} -->

## F-tests-2704 JSONEncoder key order is not stable between runs
A test that built the same pack zip twice with JSONEncoder() got different pack versions (the version is a hash of the manifest bytes), so `aMadeUpPackImportsWholeAndHerBodyAndClipsLoad` failed at ArtPackImportTests.swift:159. Worked: set encoder.outputFormatting = .sortedKeys for every manifest the test encodes.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4243 tool","f14b39fe:L4254 agent","f14b39fe:L4255 agent","f14b39fe:L4256 tool"],"by":["claude-code"]} -->

## F-tests-2705 alive-body clip front layers: Linux gate and art tests pass on 525b2a88
`bash .github/scripts/check_all.sh` exit 0 on claude/v15-alive-body at 525b2a88: AmikaCore swift test 3468 tests in 637 suites passed with 1 known issue; the focused Swift run (171 tests) and art/test_bodyrig.py (24) passed. The draw-list fixture (Fixtures/body-rig-frames.json) was regenerated; the first fixture run failed against the stale copy as expected. Phone and Watch compile and device frame time are not measured.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4672 agent","f14b39fe:L4723 tool","f14b39fe:L4735 tool"],"by":["claude-code"]} -->

## F-tests-2706 ffmpeg here cannot encode HEVC with alpha; alive-body clip fixtures
ffmpeg 6.1 (/usr/bin/ffmpeg) has no HEVC-alpha encoder: ffmpeg ... -pix_fmt yuva420p -alpha_quality 0.5 -tag:v hvc1 (unverified) failed with `Unrecognized option 'alpha_quality'`. So the Linux core test uses a plain 8-frame 64x64 hvc1 test-pattern file (AmikaCore/Tests/AmikaCoreTests/Fixtures/clip-video/eight-frames.mov, not art, no alpha). The HEVC-alpha file is written with AVAssetWriter in AmikaPhoneTests/ClipVideoDecoderTests.swift and decoded only on the macOS CI simulator.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5676 tool","f14b39fe:L5680 agent","f14b39fe:L5994 agent","f14b39fe:L6002 agent"],"by":["claude-code"]} -->

## F-tests-2707 noPrintInTheApps fails on any print( line in the app sources
ResilienceAuditTests.noPrintInTheApps fails with `Expectation failed: (prints.map { "\($0.path):\($0.number)" } → ["AmikaPhone/Services/ArtPackSync.swift:316"]) == []` when an app source calls print(. Log through AmikaLog instead (for example AmikaLog.app.error(...) (unverified)). The gate run with it failed at AmikaCore swift test (3489 tests, 2 issues) and passed after the fix.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6351 tool","f14b39fe:L6355 agent","f14b39fe:L6366 agent","f14b39fe:L6374 agent","f14b39fe:L6391 tool"],"by":["claude-code"]} -->

## F-tests-2708 A refused-import check fails when an earlier import in the same store succeeded
`refused(zip, store, before)` in ArtPackImportTests asserts the kept pack equals `before`. A successful import earlier in the same test changed the kept pack, so `aPNGTooLargeToDrawIsRefused()` recorded 5 issues, including 'the kept pack changed'. Fix: each successful import uses a store of its own, so `before` still holds for the refusals. Then the filter passed.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6721 tool","f14b39fe:L6731 agent","f14b39fe:L6736 agent","f14b39fe:L6737 agent"],"by":["claude-code"]} -->

## F-tests-2709 The old clip-video box reader trapped on a truncated file
Before the fix, a made-up 140-byte .mov with an empty mdhd box at its end crashed `ClipVideo` in `swift test --filter "ClipVideoTests/aMadeUp"` with `Fatal error: Index out of range` (Signal 4). Fix: each field is read only inside its own box. A fuzz test cuts and mutates the fixtures at every length and passes without a trap.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6590 tool","f14b39fe:L6575 agent","f14b39fe:L6577 tool","f14b39fe:L6622 agent"],"by":["claude-code"]} -->

## F-tests-41700 Proactive gate release does not uncount a committed line; settings fixtures need the full key set
`release` only undoes a reservation; a line already committed stays counted, so a test that releases it expecting the budget to free up fails. A `{}` settings JSON is not a valid saved AmikaSettings; build the saved fixture from `AmikaSettings()` with the dial key removed.

<!-- librarian {"since":"2026-12-21","evidence":["81242ab8:L1965 agent","81242ab8:L1966 agent"],"by":["claude-code"]} -->

## F-tests-52700 Checkup's bounded wait ignored cancellation; a filtered swift test run hung past 600 s
Tried: `timeout 600 swift test --skip-build --filter "CheckupTests"` as one run in AmikaCore; it returned `Exit code 143` and `Terminated`. Then each test ran alone with `timeout 60`, and CheckupTests/cancelled (unverified) waited out its whole bound because CheckupWait did not act on cancellation. Fixed with a cancellation handler in CheckupRunner.swift. After that the filter ran in about 3 s (`Test run with 16 tests in 1 suite passed`). Run filtered suites one test at a time with a per-test timeout.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L419 tool","47456756:L426 agent","47456756:L438 agent","47456756:L443 tool","47456756:L449 agent","47456756:L450 tool"],"by":["claude-code"]} -->

## F-tests-52701 Sealed-learner test bites when the seal guards are removed
The new CheckupTests sealed-learner test fails when the BrainLearn.swift and MemoryStore.swift seal guards are removed (3 issues at CheckupTests.swift:127, 128, 133). The files were restored from backup afterward.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L1443 tool"],"by":["claude-code"]} -->

## F-tests-52702 A Delete All text-match test passed while its call was commented out
DeleteAllTests deleteAllRemovesHerCheckupReports checks that wipeThisPhone in AmikaPhone/Models/PhoneModel.swift contains `CheckupModel.shared.wipe()`. With that line commented out (PhoneModel.swift:1391) the test still passed. Fix: the test ignores comment lines; with the call commented it then fails, as checked.

<!-- librarian {"since":"2026-12-21","evidence":["47456756:L2179 agent","47456756:L2182 tool"],"by":["claude-code"]} -->

## F-tests-56400 Source-pinning tests check exact call text, so changing a call site breaks them
Changing `NoMacText.shown(reply, original: original, paired: macPaired)` and `NoMacText.shown(message, paired: macPaired)` broke the source-pinning tests in TalkFlowWakeTests (gate 1 on 58f7080b1: 4 issues in 771 suites). Pins must name the new call text, `why: noAnswerWhy` (fixed in 45e1e4b6b).

<!-- librarian {"since":"2026-12-20","evidence":["b6165ddf:L827","b6165ddf:L829 agent","b6165ddf:L835 agent","b6165ddf:L836 tool"],"by":["claude-code"]} -->

## F-tests-56401 Timing tests with real sleeps starve under the full suite
A test that streams 40 tokens 0.05 s apart (`aSlowEngineThatKeepsMovingIsNeverCut`, MindBoundTests.swift:83-86) failed under the full gate: tokens came back [] and the error was MindStalled(kind: noFirstToken, tokens: 0). The cause was CPU starvation on a busy runner, which let the fake engine go more than 1 s without a token. Fix that passed: the tests run on a fake clock that moves in step with the engine (18 tests passed in 2.530 s). Do not use wall-clock gaps in these tests.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3977 agent","b6165ddf:L3978 tool","b6165ddf:L3987 tool"],"by":["claude-code"]} -->

## F-tests-56402 ShareLearnTests checks exact source text of the her-turn callback
`AmikaCore/Tests/AmikaCoreTests/ShareLearnTests.swift` (test `theAppMarksBeforeTheTurnAndStepsAtTheKeep`, around line 139) asserts the literal text `{ ending.kept = $0.turn.kept; withhold(id) }`. Changing the callback breaks it, so the expected string must be updated with the callback. Step 2 changed it to `{ ending.kept = $0.turn.kept; ending.cut = MindCut.wasCut($0.turn.events); withhold(id) }`.

<!-- librarian {"since":"2026-12-21","evidence":["b6165ddf:L3937 tool","b6165ddf:L3957 agent","b6165ddf:L3977 agent"],"by":["claude-code"]} -->

## F-tests-40000 Fake issues without a user field
Tried: fake issues without a user field. Once crash-watch adopts only bot-written issues, the known-signature and close tests failed with 'AssertionError: assert 'open' == 'closed'' and 'AssertionError: assert 'closed' == 'open''. Worked: the fake sets user {login: github-actions[bot]} (sed on test_crash_watch.py). Also fake submission ids must be unique per build, since the mark is a hash of the submission id.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1011 tool","cd54363b:L1015 agent","cd54363b:L1021 agent","cd54363b:L1042 agent"],"by":["claude-code"]} -->

## F-tests-40001 Method: a script (scratchpad mutate.py) removes one guard line at a time from asccrashes.py or…
Method: a script (scratchpad mutate.py) removes one guard line at a time from asc_crashes.py or crash_watch.py, runs the four crash test files, and counts a survivor when all pass. Result on a2066e88f: 26 guards, 0 survivors (every guard bites). Files are restored with git after each run.

<!-- librarian {"since":"2026-12-21","evidence":["cd54363b:L1118 agent","cd54363b:L1124 tool","cd54363b:L1129 agent"],"by":["claude-code"]} -->

## F-tests-75100 Source-reading tests fail in an AmikaCore copy outside the repo
WatchRealSourceTests, ModelFetchTests and others read ../AmikaPhone and ../PhoneModels, so they fail in a copy of AmikaCore outside the repo. Run them inside the repo.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1748 subagent"],"by":["claude-code"]} -->

## F-tests-75101 Proving a test fails on old code
Restore the old files with git show <sha>^2:<path> (unverified), add a shim for any missing symbol, then run one test per process with `swift test --skip-build --filter`, because a trap ends the whole run. Earlier attempts with git stash were refused by the auto-mode classifier (see F-tools-2309).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1019 agent","b81a74c1:L1748 subagent"],"by":["claude-code"]} -->

## F-tests-33600 made-up secret words must not be substrings of fixed names
A made-up secret word "she" matched inside the fixed breadcrumb name "finished", so the privacy test failed: "Expectation failed: !((bytes → ..."kind":"finished"...).contains(word → "she") → true)". Use made-up words that are not substrings of any fixed event, subsystem or field name.

<!-- librarian {"since":"2026-12-20","evidence":["f944ee1c:L348 tool","f944ee1c:L354 agent"],"by":["claude-code"]} -->

## F-tests-33601 test_check_guards plant adds an empty first line
The `plant` helper in `.github/scripts/test_check_guards.py` adds an empty first line, so a planted import sits on line 3, not 2. 16 cases failed with `assert False` on any("Track.swift:2:" in p ...) (unverified). Fixed by asserting `Track.swift:3:`; 20 import and pin tests then pass.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3769 tool","f944ee1c:L3775 agent","f944ee1c:L3776 agent"],"by":["claude-code"]} -->

## F-tests-33602 NativeCrashTests name shapes: numbers after llvm hidden
`namesOfCodeAreKept` failed on `ggml_metal_graph_compute.llvm.1234567890123456789`: (NativeCrash.identifier(name, limit: 100) → "<hidden>") == (name → ...) (unverified) at NativeCrashTests.swift:152. The regex in `AmikaCore/Sources/AmikaCore/NativeCrash.swift` was changed; the filtered suite then passed 159 tests in 35 suites.

<!-- librarian {"since":"2026-12-22","evidence":["f944ee1c:L3742 tool","f944ee1c:L3749 agent","f944ee1c:L3750 tool","f944ee1c:L3754 agent"],"by":["claude-code"]} -->

## F-tests-57100 Source-pin tests break when the pinned line changes
After step 6 changed the act line in PhoneHands.swift, the gate failed `theAppPassesTheIntentTurnToTheGate()` in HandsMoreReviewTests.swift:66 with "Expectation failed". Fix: repoint the pin to `return finish(acted, reply, intent: nil, turnId: turnId)`; the filtered run then passed 14 tests in 2 suites.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2186 tool","18cd707e:L2195 agent","18cd707e:L2209 agent","18cd707e:L2210 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tests-57101 Full gate fails two crisis-late tests that pass in a filtered run; SlowModel uses a fixed 2.5 s sleep
The full `check_all.sh` run (4309 tests in 769 suites, 403.279 s) failed `realTasksListAndHoldAreTheOneWait()` (CrisisLateHomeTests.swift:93:9) and `anOrdinaryMessageStillOpensItsSheet()` (HandsFullScreenTests.swift:111:9: `Expectation failed: !(await HandsFullScreen.holds(r, heard: said, said: said, screen: SlowModel(delay: .zero).screen))`). Both passed in the filtered run of 137 tests. The default `SlowModel` delay in HandsFullScreenTests is `.milliseconds(2_500)`, a fixed sleep that R-97200 forbids. Fixed in HandsFullScreen.holds (L2865); 58 filtered tests then pass.

<!-- librarian {"since":"2026-12-20","evidence":["18cd707e:L2842 tool","18cd707e:L2849 tool","18cd707e:L2774 tool","18cd707e:L2856 agent","18cd707e:L2865 agent","18cd707e:L2867 tool"],"by":["claude-code"]} -->

## F-tests-12000 WatchReplyFenceTests pins how many reply senders PhoneModel.swift has
WatchReplyFenceTests counts the reply senders in AmikaPhone/Models/PhoneModel.swift (pinned at 13). Adding one reply sender fails the gate until the count is updated (14 for the idea-care late care line). The Watch-side tests (CrisisLateWatchTests, WatchRealSourceTests) read app source text, since the Watch and iPhone files do not compile on Linux.

<!-- librarian {"since":"2026-12-21","evidence":["53a9cc9f:L482 tool","53a9cc9f:L494 tool","53a9cc9f:L502 agent","53a9cc9f:L503 tool"],"by":["claude-code"]} -->

## F-tests-35000 Settings voice row reads as one label; exact-match check on 'On this iPhone' fails
The Lite settings row for her voice is one accessibility element with the label 'Voice (Kokoro, stock), On this iPhone'. The UI test testHerVoiceDownloadsOnItsOwnAndSpeaksWithNoBridge waited for label == 'On this iPhone' or value == 'On this iPhone' and failed after 653.899 seconds in Compile 50666108012 (apple, Probe step; the download had landed). Fixed in eb53f31: the predicate uses label CONTAINS / value CONTAINS on the element 'liteVoiceStatus'.

<!-- librarian {"since":"2026-12-20","evidence":["7e56e26e:L740 tool","7e56e26e:L749 tool","7e56e26e:L755 agent"],"by":["claude-code"]} -->

## F-tests-3400 VoiceRoute source-scan test fails when a call sits between VoiceMouth.follow and play()
Tried: inserting Live3DSpeech.shared.audioStarted(...) (unverified) between `VoiceMouth.shared.follow(pcm: audio, player: p)` and `if p.play() { return }` in PhoneAlwaysListening.swift. Error in the gate: `✘ Test theIPhonesVoiceStillFeedsHerMouth() failed after 179.058 seconds with 1 issue.` (AmikaCore/Tests/AmikaCoreTests/VoiceRouteTests.swift, a source scan that expects the `if p.play() { return }` line to follow the follow call directly).
Worked: moving the Live3DSpeech call above the play() check, so the scanned `if p.play() { return }` line stays intact; `swift test --filter "theIPhonesVoiceStillFeedsHerMouth|VoiceRoute"` then passed (68 tests in 12 suites).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2211 tool","a9a9b8c5:L2217 tool","a9a9b8c5:L2232 agent","a9a9b8c5:L2233 tool"],"by":["claude-code"]} -->

## F-tests-3401 DeleteAllTests fails on any new file write in the apps that is not a listed store
DeleteAllTests everyStoringCallInTheAppsIsAListedStore fails when an app source writes files or looks up a directory and that call is not in DeleteAll.swift knownStoringCalls (around line 272). Failure text: `Expectation failed: (found.subtracting(known).sorted() → ["AmikaPhone/Live3D/Live3DStage.swift .write(to:", "AmikaPhone/Live3D/Live3DStage.swift FileManager.default.urls(for:"]) == []`. Fix: list the call under its Store and wipe it in that store's deleteAll (Live3DImport.swift Her3DModelFiles.deleteAll).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6179 tool","a9a9b8c5:L6184 tool","a9a9b8c5:L6201 tool"],"by":["claude-code"]} -->

## F-tests-4100 FableRound20ImportTests checks the exact table set of a memory export
`AmikaCore/Tests/AmikaCoreTests/FableRound20ImportTests.swift` asserts `Set(tables) == Set(["turns", "facts", "fact_history", "threads", "meta", "sqlite_sequence"] + MemoryStore.forgetTables)`. Adding the `promise_marks` table failed the gate step `FAILED: AmikaCore swift test`. Fix: add "promise_marks" to the set; then 10 tests pass. Any new memory table needs this set updated.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1557 tool","f14121cb:L1566 agent","f14121cb:L1577 agent","f14121cb:L1578 tool"],"by":["claude-code"]} -->

## F-tests-3900 Swift Testing on Linux: no await or actor reads inside #expect, no mutating call inside #require
Tried: Swift tests in HandsPlaceRemindTests.swift with `await` inside #expect(...) (unverified), actor properties read inside `#expect`, and try #require(wait.answer(...)) (unverified)-style mutating calls. Errors: "error: 'await' in an autoclosure that does not support concurrency", "error: actor-isolated property 'calls' can not be referenced from the main actor", "error: cannot use mutating member on immutable value: '$0' is immutable". Worked: assign each value to a `let` first, then assert on the local; the 29 PlaceRemind tests then passed (swift test --filter PlaceRemind (unverified)).

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L413 tool","28e86897:L430 tool","28e86897:L437 tool","28e86897:L441 tool","28e86897:L446 agent","28e86897:L462 tool"],"by":["claude-code"]} -->

## F-tests-3901 PhoneHands.swift lines are pinned as text by four AmikaCore tests; changing them fails swift test
HandsRound4Tests, HandsRound6Tests, HandsMeansCareTests and RouteMirrorTests (theAppTakesTheSameStepsInTheSameOrder) read AmikaPhone/Services/PhoneHands.swift and expect exact lines: turnBegins(), the onFlagged hook, the end of the Hands.reply call in line(). place-remind step 2 changed all three and the gate's swift test failed on them (5 issues); the pins were updated to the new lines. HandsPlaceRemindTests.theAppIsWiredToTheEngine pins the place wiring the same way. The RouteMirror (AmikaPhoneTurnKit) does not model the place wait (PlaceRemindWait).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-tests-3600 The fixed bench clock 2026-12-01 13:05 UTC is epoch 1796130300, not 1764594300
The fixed clock for Tue 2026-12-01 13:05 UTC is epoch 1796130300 (checked with python datetime). The first draft of RealTaskBenchTests.swift used 1764594300, which is 2025-12-01 13:05 UTC; the Swift test ran on the wrong year until it was changed with sed.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L299 agent","47c2c803:L337 agent","47c2c803:L338 agent","47c2c803:L339 tool","47c2c803:L342 agent"],"by":["claude-code"]} -->

## F-tests-3601 HandsHistoryTests pins PhoneHands' filing lines as source text, so changing them fails phoneHandsKeepsItByTurnAndDeleteA
Finding: HandsHistoryTests.swift checks PhoneHands.swift with exact source strings. Changing the filing lines in PhoneHands.swift (the round 3 two-part filing) makes phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt fail at HandsHistoryTests.swift:51 until the pinned lines are updated. It passed after the pin was updated to the two-part filing.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L1661 agent","47c2c803:L1670 agent","47c2c803:L1671 agent","47c2c803:L1675 tool"],"by":["claude-code"]} -->

## F-tests-3602 #require on a mutating slot call inside a Swift test macro fails
In a Swift test, let r = try #require(slot.turn(next, now: t0.addingTimeInterval(15)), ...) (unverified) failed with `macro expansion #require:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`. Fix: bind the call first (let got = slot.turn(...) (unverified)), then let r = try #require(got, ...) (unverified).

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L2602 tool","47c2c803:L2608 agent"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tests-3603 test_ollama warm-up test read its log too early under gate load
Gate step amika-brain pytest failed once: `test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain` at tests/test_ollama.py:230 with `AssertionError`. The test checked the `persona read:` line once, right after `ready` turned true, before that line was written. It passed 5 of 5 run alone, and tests/test_ollama.py passed 50 of 50 three times after the fix. Fix: the check became `_until(lambda: any(line.startswith("persona read:") for line in said))` (tests/test_ollama.py:232), a polling wait as the rules require. Full amika-brain pytest then: 4511 passed, 2 skipped, 1 xfailed.

<!-- librarian {"since":"2026-12-19","evidence":["47c2c803:L3415 tool","47c2c803:L3424 agent","47c2c803:L3433 agent","47c2c803:L3440 agent","47c2c803:L3455 tool","47c2c803:L3465 tool"],"by":["claude-code"]} -->

## F-tests-3604 Swift test #expect autoclosure cannot read a main-actor constant
Error from `swift test` on Linux: `main actor-isolated class property 'replyWait' can not be referenced from a nonisolated autoclosure`, on an #expect that read TurnVerdicts.replyWait. Fixed in AmikaCore/Tests/AmikaCoreTests/HandsFullScreenTests.swift in the L5530 edit (read the value outside the macro).

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L5524 tool","47c2c803:L5530 agent"],"by":["claude-code"]} -->

## F-tests-3605 Swift source-shape tests break when an argument sits between `screened:` and `turnId:`
Swift source-shape tests (HandsHistoryTests.swift:49, TurnDoorTests.swift:136 and :435, HandsRound30bTests.swift:149, AppReviewRound6FixTests.swift:267) check exact source text such as `screened: screened, turnId: id)`. Adding a new `fullScreen:` argument between `screened:` and `turnId:` failed 5 tests with 'recorded an issue'. Moving `fullScreen:` ahead of `screened:` in PhoneHands.line and PhoneModel's three callers made the 83 tests pass, and the full gate then exited 0.

<!-- librarian {"since":"2026-12-20","evidence":["47c2c803:L5766 tool","47c2c803:L5796 tool","47c2c803:L5811 agent","47c2c803:L5842 tool"],"by":["claude-code"]} -->

## F-tests-3700 Some AmikaCore and phone-turn tests read PhoneHands.swift as source and pin exact lines
RouteMirrorTests (Tests/AmikaPhoneTurnTests), HandsMeansCareTests, HandsRound4Tests and HandsTruthTests (Tests/AmikaCoreTests) check the text of AmikaPhone/Services/PhoneHands.swift, e.g. `turnBegins() { slot.began(); after.began(); agentHeld.began() }` and the onFlagged hooks. Adding a line there (remindContext.began()) failed them: "Expectation failed: try Self.source("AmikaPhone/Services/PhoneHands.s...". Fix: change the pinned lines in those four test files in the same commit. Check with `swift test --skip-build` after any PhoneHands.swift edit.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L535 tool","9c526a77:L539 agent","9c526a77:L547 agent","9c526a77:L552 agent"],"by":["claude-code"]} -->

## F-tests-3701 DeleteAll's store list must name every new app file that adds a notification or writes a file
Tried: the round 2 item 3 gate on claude/v15-remind-me failed lint_core_access, the scripts pytest (`assert lint.main() == 0`, `E assert 1 == 0`) and AmikaCore swift test. The swift failure was `Test everyStoringCallInTheAppsIsAListedStore() recorded an issue at DeleteAllTests.swift:37:9: Expectation failed: (found.subtracting(known).sorted()`. Cause: the new AmikaPhone/Services/PhoneRecap.swift `center.add(` and its UNNotificationRequest add were not in DeleteAll.knownStoringCalls. Lint also needed a public init on ReminderNotification (Wrist.swift). Fix: list each new call in knownStoringCalls with its store, and give the struct a public init.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2890 tool","9c526a77:L2895 agent","9c526a77:L2901 agent","9c526a77:L2911 agent","9c526a77:L2917 agent"],"by":["claude-code"]} -->

## F-tests-3702 AlertsTests pins the list of notification category ids; a new category must be added there
AlertsTests.swift:82 lists every notification category id in `oneCatalogHoldsEveryCategoryOnce`. Adding `amika-habit` to the catalog made it fail: "Expectation failed: (ids → ["amika.hourly", "amika-digest-it...") recorded an issue at AlertsTests.swift:81:9". Add the new id to that list.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5029 tool","9c526a77:L5043 agent"],"by":["claude-code"]} -->

## F-tests-3703 MotionDirectorTests takes about 165 s on this Linux PC
`swift test --skip-build --filter "MotionDirectorTests"` in AmikaCore/ on this Linux PC: 38 tests in 2 suites passed in 164.593 s and print nothing in between. This is why the core-mac Compile's 150 s no-output watchdog can trip on them (see F-ci-3706).

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6105 tool"],"by":["claude-code"]} -->

## F-tests-3704 A named time already past makes a promise test return nil
In HerNotesTests, the promise 'I'll check in tonight.' said at 8 pm returns nil from `HerNotes.fromPromise`, because 7 pm has passed. Write test fixtures with a future named time, such as 'I'll check in tomorrow evening.'

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6278 tool","9c526a77:L6283 agent","9c526a77:L6284 agent"],"by":["claude-code"]} -->

## F-tests-3705 Changing the late-flag undo line in PhoneHands.swift breaks a source-text pin test
theIPhoneWaitsBoundedAndLeavesNothingBehind (AmikaCore/Tests/AmikaCoreTests/CrisisLateWaitTests.swift:141:9) pins the old text `histories.replace(turn, with: LateFlag.line(undone: !undo.isEmpty))` in PhoneHands.swift, so the gate failed after the undo line changed. Fixed by pinning `let undid = !undo.isEmpty || datesGone || habitsGone || notesGone` and `LateFlag.line(undone: undid)` in the same test.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6390 tool","9c526a77:L6392 agent","9c526a77:L6398 agent"],"by":["claude-code"]} -->

## F-tests-3706 Swift gate passes with one expected known issue
The AmikaCore Swift test run reports Test run with 4363 tests in 772 suites passed with 1 known issue (unverified). The known issue is aCasualAskWithNoSubjectIsAKnownGap (SpeaksFirstCheckInSpaceTests.swift:45), recorded with a known-issue marker, so it does not fail the gate.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6387 tool","9c526a77:L6390 tool","9c526a77:L6440 tool"],"by":["claude-code"]} -->

## F-tests-4200 AmikaCore source-reading tests fail when a call site's text changes
Changing the PhoneHands/PhoneModel call sites failed five AmikaCore source-reading tests ("Expectation failed" at HandsHistoryTests.swift:49, AppReviewRound6FixTests.swift:266, HandsRound30bTests.swift:149, TurnDoorTests). Keep the exact call text or repoint the test; do not expect them to survive a call-site change.

<!-- librarian {"since":"2026-12-19","evidence":["e43d8c98:L860 tool","e43d8c98:L864 agent","e43d8c98:L868 tool","e43d8c98:L874 agent"],"by":["claude-code"]} -->

## F-tests-75403 Bridge FakeBrain records person_turn apart from events
The Bridge's FakeBrain (amika-watch-bridge/tests/fakes/brain.py) had no handler for `person_turn`. A `counts` list now records those payloads separately, because tests compare the whole `events` list. Tests that wait for the count use `oa.brain.counts`.

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L3466 agent","7cf8833f:L3477 agent","7cf8833f:L3486 agent"],"by":["claude-code"]} -->

## F-tests-75404 MeaningSharesAThreadTests time limit fails under full gate load
The Swift gate's full run failed once with '✘ Test run with 3404 tests in 627 suites failed after 160.258 seconds with 2 issues (including 1 known issue)', including a 60 s time limit in MeaningSharesAThreadTests. The same test passed alone in 0.03 s, and the full gate rerun passed ('gate exit 0').

<!-- librarian {"since":"2026-12-17","evidence":["7cf8833f:L4115 tool","7cf8833f:L4120 agent","7cf8833f:L4126 tool","7cf8833f:L4132 agent","7cf8833f:L4151 tool"],"by":["claude-code"]} -->

## F-tests-75405 Bridge's own normaliser failed the first gate run after review 7
The first full gate run on the review 7 change failed in the Bridge: `FAILED tests/test_agent_gate.py::test_the_bridges_reader_gives_what_both_brains_give`. Cause: bridge/agent_gate.py kept its own normalise and did not use the canonical text. Fix: port the canonical normaliser into agent_gate.py; the rerun gave 3817 Bridge tests passed and gate exit 0.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L5153 tool","7cf8833f:L5155 agent","7cf8833f:L5160 tool","7cf8833f:L5184 tool","7cf8833f:L5282 tool"],"by":["claude-code"]} -->

## F-tests-75406 Brain stub replies are overridden by the weather rule
In tests/test_soul_brain.py, a stub reply about the weather ('Sunny and mild tomorrow') is replaced by the brain's own weather line, so the test saw 'The weather doesn't reach me. What's it like out there?'. Use a non-weather line (a joke) in a stub when the test checks the rest of the reply.

<!-- librarian {"since":"2026-12-18","evidence":["7cf8833f:L7083 tool","7cf8833f:L7088 agent","7cf8833f:L7089 agent"],"by":["claude-code"]} -->

## F-tests-75407 A new file that starts a detached task must be listed in the DeleteAllDuringLearnTests audit
The test "No stem of his words is made off her turn's task: every place that leaves the task is known" in `AmikaCore/Tests/AmikaCoreTests/DeleteAllDuringLearnTests.swift` fails when a source file starts a `Task.detached` that is not in its `known` dictionary. The first gate on fix 11 failed this way for the new `SoulTurnOrder.swift` ("Expectation failed" on `Set(known.keys)`, 3412 tests, 2 issues). Fix: add "SoulTurnOrder.swift": "<reason>" (unverified) to `known`, then rerun the gate; the rerun passed with exit 0.

<!-- librarian {"since":"2026-12-19","evidence":["7cf8833f:L8270 tool","7cf8833f:L8276 agent","7cf8833f:L8289 agent","7cf8833f:L8294 agent","7cf8833f:L8312 tool"],"by":["claude-code"]} -->

## F-tests-4000 Swift #expect cannot take a mutating call; a new enum case breaks exhaustive switches in tests
Tried: #expect(end.feed(...)) (unverified) and #expect(t.words(...)) (unverified) on mutating members. Error: 'cannot use mutating member on immutable value: '$0' is immutable'. Fix: assign to a let first, then #expect. Adding `.hear` to PhoneSpeechEnd.Step broke TurnEndTests.swift:159 with 'switch must be exhaustive'; fixed by adding a `case .hear` branch.

<!-- librarian {"since":"2026-12-19","evidence":["e1102fb4:L2670 tool","e1102fb4:L2678 agent","e1102fb4:L2686 tool","e1102fb4:L2694 agent"],"by":["claude-code"]} -->

## F-tests-32900 WatchAlive tests fail when the Watch's idle rate is cut to 5 fps
Mutation check: with `idleInterval` set to `1.0 / 5` in Sources/AmikaCore/WatchAlive.swift, `everyBlinkLandsOnAFrame` failed with 6 issues and `budget` failed (expected 1.0 / 15). The value was restored to `1.0 / 15`.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L244 agent","065c717f:L245 tool","065c717f:L251 agent"],"by":["claude-code"]} -->

## F-tests-31200 A pin test that switches off each call site fails when one line appears at two call sites
Tried: `eachPinFailsWithItsWiringOff` in AmikaCore/Tests/AmikaCoreTests/WatchLinkWiringTests.swift treated each pin as one call site. The line `guard let self, self.requests.gaveUp(ask.id, now: self.now) != nil else { return }` is in both ApprovalCard.swift and the job stop, so the switched-off copy still held it. Error: Expectation failed: !((Self → WatchLinkWiringTests).holds(... (unverified) (3 issues, 'Test run with 253 tests in 35 suites failed'). Worked: a `times` field on the pin (2 for that line) counts the call sites, and the run passed with 272 tests in 45 suites.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2502 tool","9e13c75c:L2506 agent"],"by":["claude-code"]} -->

## F-tests-31201 Watch link wiring pins hold the exact Swift line text; changing a call breaks its pin
After the seal switch got a new argument (`listRead: listRead`), the pin test failed with Expectation failed: (Self → WatchLinkWiringTests).holds((pin.line → "switch ApprovalSeal.check(seal: ask.cardSeal, current: approvals.first { $0.id == ask.approvalId }) {"), ...) (unverified) and `lines.firstIndex { $0.contains(pin.line) } → nil`. Fix: update the pin text in AmikaCore/Tests/AmikaCoreTests/WatchLinkWiringTests.swift to the new call; then 292 tests in 49 suites passed. Any edit to a pinned call must change its pin in the same commit.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2818 tool","9e13c75c:L2824 agent","9e13c75c:L2825 tool"],"by":["claude-code"]} -->

## F-tests-2403 Memory is not a tab in the iPhone app; UI tests reach it from Home's memoryButton sheet or Settings
A UI test that taps tabBars.buttons["Memory"] (unverified) fails with "Failed to tap \"Memory\" Button: No matches found" (Compile 50504612318). Memory opens from Home's `memoryButton` (MemoryHomeRow, a sheet) or Settings > Privacy & Data (`memorySettingsRow`). A Section identifier replaces each row's own identifier, so the reminders Section must not carry one.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1276 tool","93275b4f:L1296 tool","93275b4f:L1305 tool","93275b4f:L1335 agent","93275b4f:L1543 agent"],"by":["claude-code"]} -->

## F-tests-2404 art pose timing test is a wall-clock ratio and fails under gate load
art/test_layers_pose.py::test_pose_timing_leaves_out_the_preview_renders failed in gate 3 with "AssertionError: {False: 0.043, True: 0.055}" and "assert 0.055 < (0.043 * 1.25)". It passed alone (1 passed in 32.73s) and the whole art step passed on rerun (291 passed in 349.11s). Load-sensitive; not caused by the change under test.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1408 agent","93275b4f:L1417 tool","93275b4f:L1424 tool"],"by":["claude-code"]} -->

## F-tests-2405 Source audits fail on a new unlisted storing call or an acquire with a trailing closure
DeleteAllTests' everyStoringCallInTheAppsIsAListedStore fails when a new file store is not in DeleteAll.knownStoringCalls ("AmikaPhone/Services/PhoneWristErrands.swift FileManager.default.urls(for:"). WatchRealSourceTests' everyAcquireNamesItsCallback fails on acquire(.talk) { ... } (unverified): a trailing closure after acquire(holder) binds to `then:`, so it must be `done:`. Both were caught by the gate (exit 1), fixed in b428431.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1057 tool","93275b4f:L1080 agent","93275b4f:L1081 agent","93275b4f:L1086 agent"],"by":["claude-code"]} -->

## F-tests-2406 AmikaCore/Tests/AmikaCoreTests/MacNeedTalkTests.swift:132 checks that…
AmikaCore/Tests/AmikaCoreTests/MacNeedTalkTests.swift:132 checks that AmikaPhone/Models/PhoneModel.swift contains the literal `var macAway = liteSwitch.mode == .lite || (herReady && presence == .away)` (and other lines). Replacing that line with a call to `WatchTurnBrain.macAway` failed the test with `recorded an issue at MacNeedTalkTests.swift:132:9: Expectation failed`. Worked: keep the PhoneModel line literal and put the same rule in AmikaCore's WatchTurnBrain.macAway, with the test reading the line.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1964 tool","93275b4f:L1969 agent","93275b4f:L1970 tool","93275b4f:L1976 agent","93275b4f:L1977 agent","93275b4f:L1982 tool"],"by":["claude-code"]} -->

## F-tests-2407 TurnDoorTests source check reads only 3400 characters of PhoneModel.turn
The test theAppHasOneDoorAndFilesTheHandsLine (AmikaCore/Tests/AmikaCoreTests/TurnDoorTests.swift) reads `prefix(3400)` of the `func turn(` body in PhoneModel.swift. Adding lines past that point made it fail. Fix that worked: move the new code into a helper so the body of `turn` stays short.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3340 tool","93275b4f:L3355 tool","93275b4f:L3384 tool","93275b4f:L3393 agent","93275b4f:L3394 agent","93275b4f:L3399 tool"],"by":["claude-code"]} -->

## F-tests-2408 Screen tests inherit the app's 30 s verdict bound unless they pass within
A test that passes a screen to IntentDoor.run or SiriToolRun.perform inherits the default `within` = LateFlag.verdictBound (30 s). Under full gate load, `theAppsScreenIsReadBeforeAnyValueCheck` ran out and failed closed ("recorded an issue at SiriToolsTests.swift:129:9: Expectation failed: (answer.flagged → false)"; gate exit 1 at 60503f2). Fix: tests with a screen pass `within: 600`, per R-97200 (9b2bbe4); gate exit 0. Other tests in CrisisLateDoorTests also pass a screen without `within`; they passed but could fail the same way.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4827 tool","93275b4f:L4834 tool","93275b4f:L4854 agent","93275b4f:L4891 tool"],"by":["claude-code"]} -->
