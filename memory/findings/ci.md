---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: four found by 2026-12-03; three now have a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). (4) AmikaPhoneUITests/FirstEveningUITests.swift:59 (the lead's file, run 47031433364): `map(\.label)` on allElementsBoundByIndex failed with 'cannot form key path to main actor-isolated property 'label''; the lead fixed it (72e6e27) with `map { $0.label }`. No Linux check for (4) yet. The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["351b4f2f:L623 tool","351b4f2f:L630 tool","351b4f2f:L664 agent","351b4f2f:L678 tool"],"missed":["2026-12-03 known_failure","2026-12-02 known_failure"],"by":["agent","person","claude-code"]} -->

## F-ci-04 CI bridge job failed on 0d88981 with a test that passes locally; re-run refused
On run 46951518192 (head 0d88981) the bridge job failed tests/test_moments.py::test_the_log_holds_no_text_and_no_health with AssertionError: 433. The test passed 3 of 3 local runs. The agent's guess: a chance match on the string 433 in a log line; not diagnosed. `gh api -X POST repos/nubi305/amika-watch/actions/runs/46951518192/rerun-failed-jobs` returned 403 with "This workflow is already running"; the run was later cancelled.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L610 tool","984b05f9:L614 agent","984b05f9:L626 tool","984b05f9:L913 tool"],"by":["claude-code"]} -->

## F-ci-05 check_guards non_goals rejects LanguageModelSession outside Lite's files
After AmikaPhone/Services/PhoneBrain.swift was added, `python3 .github/scripts/check_guards.py` exited 1 with `[non_goals] AmikaPhone/Services/PhoneBrain.swift:37: LanguageModelSession (on-device LLM session outside Lite (spec 18.2))`, and test_check_guards.py had 5 failures. Fixed by listing PhoneBrain.swift in PERSONA_PROMPT_FILES with a test; guards then exit 0 and 123 tests pass.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L816 tool","e544daad:L819 agent","e544daad:L836 agent","e544daad:L840 tool"],"by":["claude-code","person"]} -->

## F-ci-06 bandit B608 flags the SQL f-strings in bridge/phone_brain.py add_line
bandit 1.9.4 raised B608 (hardcoded_sql_expressions) twice on the f-string SQL in bridge/phone_brain.py add_line, which interpolates {table}. table is chat_history.TABLE, a module constant, and every value is a ? parameter, the same triage as docs/SECURITY.md. The lines were annotated with that reason; bandit then exits 0.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L840 tool","e544daad:L844 agent","e544daad:L848 agent","e544daad:L853 agent","e544daad:L857 tool"],"by":["claude-code","person"]} -->

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"missed":["2026-12-03 known_failure"],"by":["agent"]} -->

## F-ci-07 A macOS job cut off by its own time limit keeps no log; the app UI tests outgrew 60 minutes
Run 46994252834 (2026-12-03): the iPhone build and UI tests took 47 minutes, the 60-minute apple job was cut off during the Watch step, and GitHub answered BlobNotFound for its log, so the iPhone failure could not be read. Since 191720ca, CI has two app jobs (apple: AmikaCore on macOS and the iPhone; apple-watch) of 100 minutes, each long step with its own lower limit and the export always running; .github/scripts/test_ci_time_limits.py holds it. When the UI test suites grow again, watch the step times in ci_summary before they reach their limits.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent","person"]} -->

## F-ci-09 After a [skip ci] push, an empty commit starts no CI: ci.yml's paths-ignore sees no change; dispatch it instead
ci.yml runs on push with paths-ignore (docs, memory, *.md). GitHub compares the pushed range: when the changes went out earlier under [skip ci] and the next push is an empty commit (or only notes), no CI run is created at all (4f82c48c, 2026-12-03). To build what is already on the lead, start ci.yml with workflow_dispatch on the lead (gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/epic-brown-wgr4lg). A dispatched run also runs the macOS experiments (wc-pair, silero-vad), which do not gate main.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L2787 agent","984b05f9:L2790 tool","984b05f9:L2815 agent","984b05f9:L2821 agent"],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-ci-11 Before pushing the lead, run .github/scripts/check_all.sh (every Linux check CI runs)
The lead missed checks twice on 2026-12-03: the Bridge suite after changing ci.yml (test_ci_tooling failed on CI), and bandit after merging mac-brain (B404/B603 in bridge/ollama_options.py, caught by art-proof). .github/scripts/check_all.sh runs lints, guards, script tests, bandit, pip-audit, amika-brain, swiftc -parse on changed app files, the Bridge suite and AmikaCore ('quick' skips the two long suites); test_check_all.py keeps it in step with ci.yml.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-ci-12 A push cancels the dispatched CI run on the same branch
ci.yml has concurrency: group: ci-${{ github.ref }} with cancel-in-progress: true (.github/workflows/ci.yml lines 12-14, checked 2026-12-03). A push to a branch cancels the run still going there, including a run started by workflow_dispatch: pushing cc73250 cancelled dispatched run 47005966724 before its apple job began (it ended cancelled). Also: pushing af08741 cancelled dispatched run 47021615176 before its apple job ran any test; dispatching run 47036494407 right after pushing 54ebe5e ended cancelled; 260bb41 pushed while dispatched run 47039803356 was queued also ended cancelled. A push that only changes memory/ (paths-ignore) started no CI run and did not cancel the queued run 47040633621. Dispatch again after the last push, and hold pushes that change app code until that run's apple job ends.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L139 tool","351b4f2f:L149 agent","351b4f2f:L831 tool","351b4f2f:L865 agent","351b4f2f:L868 agent"],"missed":["2026-12-03 misled"],"by":["claude-code","person"]} -->

## F-ci-13 On iOS 26 a confirmationDialog from a Send button hides its Cancel button
In CI run 47009983251 the reply confirmation (confirmationDialog in AmikaPhone/Views/DigestWiringViews.swift) showed as a popover from the Send button with no visible Cancel. Changed to .alert, which keeps Cancel visible (spec 18.3).

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L212 agent","351b4f2f:L224 agent"],"by":["claude-code"]} -->

## F-ci-14 iPhone build failed on a non-public AmikaCore name (rolePlayTurns)
In art-proof run 47010327710 (549b3ee) the iPhone build failed at AmikaPhone/Services/PhoneBrain.swift:109 with `'rolePlayTurns' is inaccessible due to 'internal' protection level`, so the first-evening steps after the build were skipped. The lead fixed it in 76682f6: Honesty.rolePlayTurns is public, and .github/scripts/lint_core_access.py flags app code that uses non-public AmikaCore names.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L199 agent","351b4f2f:L317 agent","351b4f2f:L362 agent"],"by":["claude-code","person"]} -->

## F-ci-15 art-proof stage 2: the pairing code expired before the UI test took it
Run 47012074203 (06055dc), stage 2: the iPhone app's pairing reported "That code was already used or has expired - make a new one on the Mac" (AmikaCore/Sources/AmikaCore/Pairing.swift:130), and no /pair/verify reached the Bridge. A pairing code is valid for PAIRING_TTL_S (5 minutes, bridge/pairing.py), and the UI test started 7 minutes after the code was read. Fixed in 72e6e27 by a background pair-refresh step (see the decision on the refresher).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L492 tool","351b4f2f:L495 tool","351b4f2f:L544 agent","351b4f2f:L595 agent"],"by":["claude-code","person"]} -->

## F-ci-16 The Bridge writes each event to two log files: a judge that reads both counts every turn twice
The Bridge writes the same JSON line to two log files under the AmikaBridge logs folder. evening.py judge counted each event from both, so run 47012074203 reported 4 finished turns and 2 waking lines where there were 2 and 1. Fixed in 72e6e27: bridge_events counts each line once (lines are keyed by their time to the second).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L480 agent","351b4f2f:L572 tool","351b4f2f:L589 tool","351b4f2f:L594 agent","351b4f2f:L768 agent","351b4f2f:L769 tool","351b4f2f:L772 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code"]} -->

## F-ci-17 Swift 6 on macOS refuses a key path to an XCUIElement property (`.map(\.label)`); Linux swiftc -parse does not catch it
Run 47020459526 (0cbb94d, stage=evening) stopped at the iPhone build: AmikaPhoneUITests/FirstEveningUITests.swift:59:66: error: cannot form key path to main actor-isolated property 'label'. Linux `swiftc -parse` passed on that line. Fixed in 0f208ac by using a closure: `.map { $0.label }`. A test, test_ui_tests_use_no_key_paths_to_element_properties in .github/scripts/test_art_proof.py, fails if the UI tests use a key path to an element property again.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1870 tool","e2f266b5:L1880 tool","e2f266b5:L1898 tool","e2f266b5:L1963 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L674 tool","351b4f2f:L678 tool"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-ci-19 Push runs skip the macOS jobs; dispatch the workflow to run them
On a push, CI's apple, apple-watch, install-macos, install-windows, silero-vad and wc-pair jobs are skipped; push run 47025592574 on 012d736 ran only install-lint, changes, bridge and latency (all green). To run the macOS jobs on a branch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/437830293/dispatches -f ref=claude/v15-presence-c (run 47027933453 started on 2167990).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L685 tool","fc17cccc:L689 agent","fc17cccc:L690 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L837 tool","351b4f2f:L1029 agent","351b4f2f:L1033 agent"],"by":["claude-code"]} -->

## F-ci-20 at accessibilityXXXL, Settings, Lab and Pair Bridge read zero height in run 47040633621; cause not found
AUDIT-DT-SCALE in the apple job of run 47040633621 logged Settings, Lab and Pair at accessibilityXXXL=0.0 (default 44.0, 52.0 and 61.67). DynamicTypeUITests testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize failed at DynamicTypeUITests.swift:65, :68 and :82. Cause not found. 73bbcf6 prints AUDIT-DT-UNREACHED and a screenshot when a key text is unreachable; not measured.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1043 agent","351b4f2f:L1047 tool","351b4f2f:L1066 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L1043 agent","351b4f2f:L1047 tool","351b4f2f:L1066 agent"],"by":["claude-code","person"]} -->

## F-ci-21 The art-proof brain-tier line ran from the repo root and could not import amika_brain
In run 47033987450 (982d006) the evening verdict's brain-tier line failed with "ModuleNotFoundError: No module named 'amika_brain'". Worked: the line now runs inside amika-brain (cd amika-brain, then .venv/bin/python). The test test_the_brain_tier_line_runs_where_amika_brain_can_be_imported in .github/scripts/test_ollama_tap.py fails before the fix (1 failed, 4 passed) and passes after (5 passed).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-ci-22 Apple's accessibility audit checks decorative text too
Apple's accessibility audit checks decorative text too. The sleeping "z" letters drawn as Text in Shared/AmikaFace.swift failed contrast and text size in CI run 47009983251. Hiding them with .accessibilityHidden(true) (522110e) did not stop it: run 47040633621 on 260bb41 still logged AUDIT [Amika] Contrast failed | label='z'. 73bbcf6 draws the letters as stroked paths, not Text. Not measured until run 47058656717 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L139 tool","351b4f2f:L149 agent","351b4f2f:L831 tool","351b4f2f:L865 agent","351b4f2f:L868 agent"]} -->

## F-ci-23 UI tests: a chat seeded by one test is saved and shows in later tests
-AmikaSeedCrisis saved its seeded chat to UserDefaults, so later tests (DynamicTypeUITests) found the crisis chat instead of the empty-state text "Say Hi to Amika to start". Fix: PhoneWiring does not persist under -AmikaSeedCrisis, and DynamicTypeUITests launches with -AmikaUITestResetCaches.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L199 agent","351b4f2f:L317 agent","351b4f2f:L362 agent"]} -->

## F-ci-24 Onboarding audit failures in lead run 47019368397 and the agent's unconfirmed reading
Lead run 47019368397 (apple job, 20 failed) had OnboardingUITests failures not in run 47009983251: testAFailedBridgeTestSaysWhyAndHowToFix and testAFreshInstallWalksEveryStepAndEveryStepPassesTheAudit failed 'Contrast failed' on the 'Test Connection' button (onboardingTest, frame y 577.7); testShowSetupAgainAndStartingOverAfterDeleteAll failed 'Failed to tap "Amika" Button' at OnboardingUITests.swift:251; testDemoModeShowsTheMockDigestAndAMockReply failed 'Text clipped' on NEEDS REPLY. Not confirmed: the agent read the contrast failures as the audit measuring while the screen was still moving, since the same button passed in run 47009983251. Changes made: AmikaPhoneUITests/AuditRules.swift settle 0.5 s to 1.2 s; the test scrolls down until the minimized tab bar shows Amika before tapping it. Not measured until run 47031433364 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L492 tool","351b4f2f:L495 tool","351b4f2f:L544 agent","351b4f2f:L595 agent"]} -->

## F-ci-26 Lead run 47031428070: the apple job's failures before the af08741 fixes
Read from the lead's message and its log (run 47031428070, apple job, on the lead's branch without the af08741 fixes): LiteChat testSettingsOffersHerVoiceAndBargeIn failed at LiteUITests.swift:37 'a fresh install offers the download', because the voice download and barge-in rows sit below the liteVoiceStatus row and exist only after scrolling. PairingUITests.swift:68 testSettingsPairBridgeOpensTheScanner failed 'Contrast nearly passed' with no element named. AUDIT-DARK on Chat: UISearchBarTextField 'Contrast nearly passed'. Digest 'NEEDS REPLY' text clipped (dark). Settings: an unlabeled zero-frame node 'Contrast failed' (dark). AUDIT-DT-SCALE: Amika and Chat 0.0 at both sizes; Settings, Lab and Pair 0.0 at accessibilityXXXL. The 260bb41 LiteUITests scroll is not measured until run 47040633621 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L674 tool","351b4f2f:L678 tool"]} -->

## F-ci-27 a tap on the keyboard tip's Continue button fails after XCTest's interruption handling
Run 47040633621 (apple job): DeleteAllUITests.swift:53, testABusyAmikaOffersDeleteAnywayWithAWarning failed with `Failed to tap "Continue" Button: Targeted element Button, {{89.0, 819.0}, {224.0, 21.0}}, label: 'Continue' is no longer valid after interruption handling.` Fix in 73bbcf6: tap the field instead, so XCTest dismisses the tip. Not measured until run 47058656717 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L837 tool","351b4f2f:L1029 agent","351b4f2f:L1033 agent"]} -->

## F-ci-28 check_all.sh fails `app files parse` when the lead's branch has Swift files this branch lacks
The step `app files parse` in .github/scripts/check_all.sh runs swiftc -parse on every Swift file that differs from origin/claude/epic-brown-wgr4lg outside AmikaCore/. A missing file makes it exit 1 with `FAILED: app files parse`, even though every file present parses. On claude/v15-phone-ui-green the lead's Mac and presence files were absent (AmikaMac/*, AmikaMacUITests/*, Shared/PresencePlayer.swift and others). Fix: merge origin/claude/epic-brown-wgr4lg into the branch (merge 8b367b9); then check_all.sh exited 0.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1158 tool","351b4f2f:L1166 tool","351b4f2f:L1173 tool","351b4f2f:L1175 agent","351b4f2f:L1183 agent","351b4f2f:L1185 tool"],"by":["claude-code"]} -->

## F-ci-29 Crisis probe audit: the faint line sits below the screen bottom, so the audit never measured it
In run 47061838427 the probe test (testALowContrastLineInTheCardIsCounted) failed because its faint line sits at the card's bottom, below the screen's bottom, so the audit never measured it. The probe audit also read positions about 42 pt off from where the test had read them just before. The two-audit version (D-075, D-76 revised) brings the card's bottom on screen; not measured until run 47076194160 reports.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1590 agent"],"by":["claude-code"]} -->

## F-ci-30 Audit issues with no element (Settings, Debug, Mail Accounts, thread) name nothing in the log
Run 47076194160 (apple job) logged 'Contrast failed' with label='' and frame zero on Settings (light and dark), Debug Info and the thread screen, and 'Contrast nearly passed' on Mail Accounts. The test now prints every text, button and field with its frame and takes a full-resolution screenshot in that case (AuditRules.swift, ci.yml). Run 47091853132 (ca82afa): Settings printed its evidence; most of its listed texts measure 7:1 or more, but the dark measure also printed 'Bridge offline - Check Mac is on' (frame y 399) at 1.52:1 and 'Wrong IP?...' (frame y 667) at 1.51:1, which the agent's report did not mention; not resolved. Debug Info and the thread screen printed no evidence, because their tests stopped at the first failure (see F-ci-33). Mail Accounts' 'Contrast nearly passed' is gone (see F-ci-35).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L1727 tool","351b4f2f:L1826 agent","351b4f2f:L1865 agent","351b4f2f:L1871 agent","351b4f2f:L1982 tool","351b4f2f:L2031 agent","351b4f2f:L1962 agent"],"by":["claude-code"]} -->

## F-ci-31 At accessibilityXXXL each scroll drag moved about a third of the screen; 36 drags did not reach Settings' end
Run 47076194160: DynamicTypeUITests left Settings' 'Appearance' and the Lab link unreached at accessibilityXXXL. The drags covered about a third of the screen each and Settings is about 30 screens long at that size, so 36 drags per direction fell short. Changed to drags of about 70% of the screen with up to 48 per direction. Not measured until the next run.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1806 tool","351b4f2f:L1849 agent"],"by":["claude-code"]} -->

## F-ci-32 The crisis two-audit test passes on CI (run 47076194160)
In run 47076194160 (468a028) apple job: CrisisUITests testCrisisCardShowsBesideHerReplyAndPassesTheAudit passed (audit 1 reply y 360, card from y 415; audit 2 card 184 to 720 inside the band 148 to 745), 15 of 15 texts judged and no issue counted; testALowContrastLineInTheCardIsCounted passed (only the seeded 'Contrast probe' counted); testSettingsHasTheCrisisSupportRows passed. The rows' restyle (5f1f61f) was not in this run.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1704 agent","351b4f2f:L1708 tool","351b4f2f:L1714 agent"],"by":["claude-code"]} -->

## F-art-02 The art-proof Ollama tap needs a HEAD handler, because `ollama pull` starts with HEAD /
Tried: the tap (.github/scripts/ollama_tap.py, on port 11434) had no HEAD handler. In run 47029648006 (0f208ac) the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' failed with `Error: something went wrong` from `ollama pull gemma3:4b`. Worked: HEAD now passes through with no body (commit 982d006); test_head_passes_through_with_no_body in .github/scripts/test_ollama_tap.py fails without the fix and passes with it. A failed pull now prints the tap's and Ollama's logs.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code"]} -->

## F-ci-33 PhoneWiringUITests stops at its first audit failure, so the element-less evidence after the audit never prints
PhoneWiringUITests.setUp sets continueAfterFailure = false, so when the audit on Debug Info or the thread screen failed, the test stopped inside performAccessibilityAudit and the AuditRules.describeElementless evidence after it never ran (run 47091853132: no evidence for those two screens). b0737e4 sets continueAfterFailure = true inside the audit, then resets it, and fails the test after the evidence prints. Not measured until run 47106182574 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1972 agent","351b4f2f:L2005 agent","351b4f2f:L2008 agent","351b4f2f:L2031 agent"],"by":["claude-code"]} -->

## F-ci-34 At accessibilityXXXL, a 70 % scroll drag pushes a reached row out of the lazy list before the tap
In run 47091853132 the largest-text test reached Pair Bridge, then the 70 % drag used to clear the tab bar pushed its row out of the lazy list: 'Failed to tap "pairBridgeButton" Button: No matches found for Elements matching predicate '"pairBridgeButton" IN identifiers''. b0737e4 uses a 20 % nudge (scroll span 0.2 in tapAfterScrolling) and looks again if the element is gone. Not measured until run 47106182574 ends.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1995 tool","351b4f2f:L1998 agent","351b4f2f:L2029 agent"],"by":["claude-code"]} -->

## F-ci-35 Mail Accounts' 'Contrast nearly passed' cleared after the Disconnect buttons changed to the palette's danger co
Run 47091853132 (ca82afa) passed the Mail Accounts audit after the Disconnect buttons in AmikaPhone/Views/SettingsWiringViews.swift changed from system red to the palette's danger colour (D-079). Run 47076194160 had failed that audit with 'Contrast nearly passed' and no element named.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L1962 agent","351b4f2f:L2031 agent"],"by":["claude-code"]} -->

## F-ci-36 A stopped iOS test run leaves no result bundle, so no screenshots
When the iOS step is stopped at its time limit, xcodebuild leaves no result bundle, so the screenshot export has nothing to read. Run 47106182574 printed no screenshots and no Debug or thread evidence after its 75-minute stop.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L2135 agent","351b4f2f:L2143 tool","351b4f2f:L2218 tool","351b4f2f:L2252 agent"],"by":["claude-code"]} -->

## F-ci-37 DynamicType test: Pair Bridge search scrolled the wrong way first
At accessibilityXXXL, the DynamicType test's search for Pair Bridge made 48 downward drags per size that moved nothing, because Settings was already at its bottom (the Lab link); the drags back up then found it. That cost about 96 useless drags and most of the 1243 s the test took in run 47106182574. Fixed in f2c7404: the search scrolls up first.
Unsure (self-check): The claim says the wasted drags cost most of the 1243 s, but the transcript never measured where the time went: the agent found the log had no per-step timing, so the share of time from the drags is unconfirmed. The transcript: "The log output is buffered, so it has no per-step timing." (L2156).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L2153 agent","351b4f2f:L2154 tool","351b4f2f:L2205 agent","351b4f2f:L2218 tool","351b4f2f:L2156 agent"],"by":["claude-code"]} -->

## F-ci-38 macOS hosted runners can leave a dispatched run's app jobs queued for hours, then cancel them without running
Run 47125869466 (805b938, dispatched 2026-12-03 14:22 UTC): its apple and apple-watch jobs sat queued from 14:22 to 17:21 UTC, then GitHub cancelled both. The annotation read: 'The job was not acquired by Runner of type hosted even after multiple attempts', with 'Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.' Nothing ran, so nothing was measured. Other macOS runs were queued at the same time (47146622937, 47130785346, 47125971976). Run 47162100197 (dispatched on 03fbedf) was also cancelled while queued, at the lead's request; its apple and apple-watch jobs showed completed/cancelled with no runner (L2428). Nothing has been measured on a macOS runner since run 9.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L2338 tool","351b4f2f:L2381 agent","351b4f2f:L2382 tool","351b4f2f:L2384 agent","351b4f2f:L2385 tool","351b4f2f:L2399 tool","351b4f2f:L2428 tool","351b4f2f:L2421 tool"],"by":["claude-code"]} -->

## F-ci-39 check_all.sh's AmikaCore swift test step can pass on a failing run; the lead's fix is pending
The lead reported that check_all.sh's AmikaCore swift test step grepped only the last 3 lines of output, so it could report pass on a failing swift test. Its fix (a95a8e59) is local to the lead and pushes after the lead's macOS run. Until it lands: when AmikaCore is changed, also run the AmikaCore swift test directly, then echo its exit code, and report that code. At a6dab04 this gave exit code 0 with 1387 tests in 219 suites passed.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L2294 tool","351b4f2f:L2299 agent","351b4f2f:L2306 agent","351b4f2f:L2310 tool","351b4f2f:L2317 agent"],"by":["claude-code"]} -->
