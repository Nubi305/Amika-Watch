---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) `Shared/AmikaFace.swift`: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) `AmikaWatch/Services/WatchResilience.swift`: self?. after guard let self (lint_unwrapped_self.py); (3) `AmikaPhoneUITests/OnboardingUITests.swift`: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py); (4) `AmikaPhoneUITests/FirstEveningUITests.swift:59`: a key path to an XCUIElement property (`.map(\.label)`), 'cannot form key path to main actor-isolated property 'label'' (run 47020459526); fixed with `.map { $0.label }`, and test_ui_tests_use_no_key_paths_to_element_properties in .github/scripts/test_art_proof.py fails if it happens again. The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent","person"]} -->

## F-ci-04 CI bridge job failed on 0d88981 with a test that passes locally; re-run refused
On run 46951518192 (head 0d88981) the bridge job failed tests/test_moments.py::test_the_log_holds_no_text_and_no_health with AssertionError: 433. The test passed 3 of 3 local runs. The agent's guess: a chance match on the string 433 in a log line; not diagnosed. `gh api -X POST repos/nubi305/amika-watch/actions/runs/46951518192/rerun-failed-jobs` returned 403 with "This workflow is already running"; the run was later cancelled.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L610 tool","984b05f9:L614 agent","984b05f9:L626 tool","984b05f9:L913 tool"],"missed":["2026-12-03 known_failure"],"by":["claude-code"]} -->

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

<!-- librarian {"since":"2026-12-03","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent","person"]} -->

## F-ci-09 CI does not always start on push: dispatch ci.yml instead
ci.yml runs on push with paths-ignore (docs, memory, *.md), so some pushes start no run. After a [skip ci] push, an empty commit or notes-only push creates no CI run (4f82c48c, 2026-12-03). A push that touches only AmikaWatchUITests starts a run where apple-watch and apple are skipped (push of f402ce6, run 47023548238); the agent's reading is that the changes filter did not select the Watch UI job. To run CI in either case, dispatch ci.yml by hand: gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/epic-brown-wgr4lg. Run 47024830115 (860aeb3) ran the apple-watch job that way. A dispatched run also runs the macOS experiments (wc-pair, silero-vad), which do not gate main.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-ci-11 Before pushing the lead, run .github/scripts/check_all.sh (every Linux check CI runs)
The lead missed checks twice on 2026-12-03: the Bridge suite after changing ci.yml (test_ci_tooling failed on CI), and bandit after merging mac-brain (B404/B603 in bridge/ollama_options.py, caught by art-proof). .github/scripts/check_all.sh runs lints, guards, script tests, bandit, pip-audit, amika-brain, swiftc -parse on changed app files, the Bridge suite and AmikaCore ('quick' skips the two long suites); test_check_all.py keeps it in step with ci.yml.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"missed":["2026-12-03 misled"],"by":["claude-code","person"]} -->

## F-ci-14 iPhone build failed on a non-public AmikaCore name (rolePlayTurns)
In art-proof run 47010327710 (549b3ee) the iPhone build failed at AmikaPhone/Services/PhoneBrain.swift:109 with `'rolePlayTurns' is inaccessible due to 'internal' protection level`, so the first-evening steps after the build were skipped. The lead fixed it in 76682f6: Honesty.rolePlayTurns is public, and .github/scripts/lint_core_access.py flags app code that uses non-public AmikaCore names.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1370 tool","e2f266b5:L1377 tool","e2f266b5:L1382 tool"],"by":["claude-code"]} -->

## F-ci-15 art-proof stage 2: the pairing code expired before the UI test took it
Run 47012074203 (06055dc), stage 2: the iPhone app's pairing reported "That code was already used or has expired - make a new one on the Mac" (AmikaCore/Sources/AmikaCore/Pairing.swift:130), and no /pair/verify reached the Bridge. A pairing code is valid for PAIRING_TTL_S (5 minutes, bridge/pairing.py), and the UI test started 7 minutes after the code was read. Fixed in 72e6e27 by a background pair-refresh step (see the decision on the refresher).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1566 tool","e2f266b5:L1584 tool","e2f266b5:L1602 tool","e2f266b5:L1729 agent","e2f266b5:L1699 agent"],"by":["claude-code"]} -->

## F-ci-16 The Bridge writes each event to two log files: a judge that reads both counts every turn twice
The Bridge writes the same JSON line to two log files under the AmikaBridge logs folder. evening.py judge counted each event from both, so run 47012074203 reported 4 finished turns and 2 waking lines where there were 2 and 1. Fixed in 72e6e27: bridge_events counts each line once (lines are keyed by their time to the second).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1686 agent","e2f266b5:L1690 agent","e2f266b5:L1566 tool"],"by":["claude-code"]} -->

## F-ci-18 The art-proof brain-tier line ran from the repo root and could not import amika_brain
In run 47033987450 (982d006) the evening verdict's brain-tier line failed with "ModuleNotFoundError: No module named 'amika_brain'". Worked: the line now runs inside amika-brain (cd amika-brain, then .venv/bin/python). The test test_the_brain_tier_line_runs_where_amika_brain_can_be_imported in .github/scripts/test_ollama_tap.py fails before the fix (1 failed, 4 passed) and passes after (5 passed).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

## F-ci-19 Push runs skip the macOS jobs; dispatch the workflow to run them
On a push, CI's apple, apple-watch, install-macos, install-windows, silero-vad and wc-pair jobs are skipped; push run 47025592574 on 012d736 ran only install-lint, changes, bridge and latency (all green). To run the macOS jobs on a branch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/437830293/dispatches -f ref=claude/v15-presence-c (run 47027933453 started on 2167990).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L685 tool","fc17cccc:L689 agent","fc17cccc:L690 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-art-02 The art-proof Ollama tap needs a HEAD handler, because `ollama pull` starts with HEAD /
Tried: the tap (.github/scripts/ollama_tap.py, on port 11434) had no HEAD handler. In run 47029648006 (0f208ac) the step 'Ollama and gemma3:4b, as setup-mac.sh expects them' failed with `Error: something went wrong` from `ollama pull gemma3:4b`. Worked: HEAD now passes through with no body (commit 982d006); test_head_passes_through_with_no_body in .github/scripts/test_ollama_tap.py fails without the fix and passes with it. A failed pull now prints the tap's and Ollama's logs.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code","person"]} -->

## F-ci-20 check_all.sh skips the shellcheck test in these cloud containers; only CI's bridge job runs it
shellcheck is not installed in the session containers (installing it was refused for install-week), so tests/test_setup_mac_sh.py::test_shellcheck_clean skips locally and passes check_all. A shell change to setup-mac.sh, resideload.sh or install scripts is only linted by CI's bridge/install-lint jobs; a failure there skips the macOS jobs. Before dispatching macOS CI on a branch that changed a shell script, wait for the bridge job, or read the script for SC2015-style A && B || C.
Why: mail-truth pushed 90b9dfe after check_all exit 0, and CI run 47123461781 failed test_setup_mac_sh.py::test_shellcheck_cl

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-21 check_all.sh's old Swift step could pass a failing swift test
The step was 'swift test | tail -3 | grep -q passed after': a failed run's last lines can still hold a suite that passed after, so any branch's 'check_all green' before the fix may hide a Swift failure. Since the fix the step passes only on swift test's exit code 0, a passing summary and no failing summary; checked both ways: 1394 tests passed rc=0, and with one deliberately failing test rc=1.
Why: intel-waits' e6b95de passed check_all while Swift coverage run 47121156270 failed MessagingAndAudioTests aStreamThatGoes

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-23 check_all's Swift step can pass a failing swift test (reported by the lead, F-ci-21)
Reported by the lead to all workers (cross-session, 2026-12-03): check_all.sh's Swift step grepped only the last 3 lines, so it could report a pass on a failing swift test. The fix (a95a8e59) was on the lead's side until its macOS run ends. Until it is on origin, after check_all also run /opt/swift/usr/bin/swift test --package-path AmikaCore on its own and report its exit code. Standalone run after the lead merge (4fd6f9b): rc=0, 1394 tests in 220 suites passed.

<!-- librarian {"since":"2026-12-03","evidence":["9ccb828d:L1248 tool","9ccb828d:L1253 tool","9ccb828d:L1284 tool"]} -->

## F-ci-24 A push to a branch cancels the run already going on it
A push to a branch cancels the run already going on it. Pushing claude/v15-watch-ui-green at 6d4d166 while run 47045202376 was still running cancelled that run's last job, `apple` (iPhone), with conclusion `cancelled`. Its apple-watch job had already finished. The push run 47060999515 skipped apple-watch, so ci.yml was dispatched by hand (run 47061241966) to run the Watch UI job. On 2026-12-03 a dispatch (run 47078930649 on 58c7801, created 09:43:56Z) was cancelled by the push runs of 58c7801 (from 09:44:03Z), and every job ended `cancelled`. Re-dispatching after those push runs had started gave run 47079040702, which kept running. Check that a run is finished before pushing (the watch-ui-green brief says the same), and dispatch only once the branch's push runs have started.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-ci-12 A push cancels the dispatched CI run on the same branch
ci.yml has concurrency: group: ci-${{ github.ref }} with cancel-in-progress: true (.github/workflows/ci.yml lines 12-14, checked 2026-12-03). A push to a branch cancels the run still going there, including a run started by workflow_dispatch: pushing cc73250 cancelled dispatched run 47005966724 before its apple job began (it ended cancelled). Dispatch again after the last push, and wait for that run.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-ci-25 test_intel_mac_workflow forbids some words in intel-mac.yml
.github/scripts/test_intel_mac_workflow.py asserts that intel-mac.yml contains no `openrouter`, no `API_KEY` and no `secrets.` (R-001). A new probe step with BRIDGE_API_KEY failed it: 'API_KEY' is contained here. Fixed by rewording the step.

<!-- librarian {"since":"2026-12-03","evidence":["a80d0bf1:L311 tool","a80d0bf1:L314 tool","a80d0bf1:L317 agent","a80d0bf1:L320 tool"],"by":["claude-code"]} -->

## F-ci-26 Run 47125971976 apple job: 20 failures against baseline 19; two new 'Contrast failed' audit failures
Run 47125971976 (claude/v15-wrist, dispatched at eda20e8) apple job failed with 20 failed tests; baseline lead run 47031428070 had 19 known iPhone failures. Two are new, both failing only on a 'Contrast failed' accessibility audit: OnboardingUITests testAFailedBridgeTestSaysWhyAndHowToFix (OnboardingUITests.swift:33, 'Test Connection' glass button) and PhoneWiringUITests testChatSurvivesRelaunchAndSearches (PhoneWiringUITests.swift:48, chat timestamp '2:33 PM'). LiteChatUITests testSettingsOffersHerVoiceAndBargeIn passed in this run (fixed). Neither element is touched by the branch's diff. Not rerun: the macOS runners were jammed and D-098 bars dispatching ci.yml.

<!-- librarian {"since":"2026-12-03","evidence":["d20d5b29:L1255 tool","d20d5b29:L1266 agent","d20d5b29:L1267 tool","d20d5b29:L1270 agent","d20d5b29:L1271 tool","d20d5b29:L1294 agent"],"by":["claude-code"]} -->

## F-ci-27 A push does not cancel a running intel-mac.yml run
intel-mac.yml has its own concurrency group `intel-mac-${{ github.ref }}` (cancel-in-progress true) and runs only on schedule and workflow_dispatch. ci.yml's group is `ci-${{ github.ref }}`. So a push to a branch does not cancel a running Intel run: run 47113700359 was still in progress after the push at L692 (seen at L721).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-ci-28 StreamCareTests counts crisisCard call sites in PhoneModel.swift
Swift coverage run 47116913829 (ff9193f) failed in StreamCareTests: theIPhonePutsTheCardOnTheStreamedLineAndHandsHisWordsToTheRelay counted `crisisCard: settings.crisisCard` in AmikaPhone/Models/PhoneModel.swift as 6 where it expected 4, after two Look calls were added. The test reads the source, so each new call site changes the count. Fixed by setting the expected count to 6 with a comment; local `swift test` passed 1391 tests in 219 suites.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

## F-ci-29 intel-look.yml also runs on a push to a Look branch
intel-look.yml is on demand only and runs on the GitHub macos-15-intel runner. A workflow file off the default branch cannot be dispatched, so the workflow also runs on a push to a Look branch that changes its own tools. .github/scripts/test_intel_mac_workflow.py asserts this trigger.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["9ccb828d:L1248 tool","9ccb828d:L1253 tool","9ccb828d:L1284 tool"],"by":["claude-code"]} -->

## F-ci-30 Intel look install: httpx pins clash on the Intel runner
The eyes run 47132470036 (`.github/workflows/intel-look.yml`) failed at the amika-brain install step: `ERROR: Cannot install httpx==0.28.1 and httpx==0.29.0 because these package versions have conflicting dependencies.` followed by `ResolutionImpossible`. `amika-brain/requirements-voice-intel.txt` pins httpx==0.29.0 (line 44). The fix is to install only the Bridge's Pillow in that step.

<!-- librarian {"since":"2026-12-03","evidence":["5104b33b:L1034 tool","5104b33b:L1037 tool","5104b33b:L1040 tool"],"by":["claude-code"]} -->

## F-ci-31 Editing files while check_all.sh runs can fail it
check8 (run for the httpx fix) ended `2 failed, 2825 passed, 19 skipped, 4 warnings in 314.76s (0:05:14)` with FAILED tests/test_presence.py::test_delete_all_forgets_rendered_clips and tests/test_studio_lines.py::test_cli_lines_job_and_dry_run. The cause was edits to the clip list and tests that landed while its Bridge pytest was running. Make all edits first, then run check_all.sh once on a stable tree.

<!-- librarian {"since":"2026-12-03","evidence":["5104b33b:L1093 agent","5104b33b:L1120 agent","5104b33b:L1142 tool","5104b33b:L1144 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2028 tool","e2f266b5:L2037 tool","e2f266b5:L2041 agent","e2f266b5:L2052 tool","e2f266b5:L2100 agent"],"by":["claude-code","person"]} -->
