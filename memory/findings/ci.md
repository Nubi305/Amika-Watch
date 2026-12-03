---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L610 tool","984b05f9:L614 agent","984b05f9:L626 tool","984b05f9:L913 tool"],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent","person"]} -->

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
ci.yml has concurrency: group: ci-${{ github.ref }} with cancel-in-progress: true (.github/workflows/ci.yml lines 12-14, checked 2026-12-03). A push to a branch cancels the run still going there, including a run started by workflow_dispatch: pushing cc73250 cancelled dispatched run 47005966724 before its apple job began (it ended cancelled). Dispatch again after the last push, and wait for that run.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["fc17cccc:L685 tool","fc17cccc:L689 agent","fc17cccc:L690 tool"],"by":["claude-code"]} -->

## F-ci-13 Presence CI: two more Xcode-only errors, a Swift 6 'sending' error and a key path on a main-actor property
Run 47027933453 on 2167990 failed in the apple, wc-pair and apple-watch jobs with `Shared/PresencePlayer.swift:69:32: error: sending 'player' risks causing data races`: the AVAudioPlayer delegate passed the player into a @MainActor Task. Fixed in d8e2fc1 by comparing ObjectIdentifier(player) inside the Task. Run 47035800550 (d8e2fc1) then failed the apple job at `AmikaPhoneUITests/FirstEveningUITests.swift:59:66: error: cannot form key path to main actor-isolated property 'label'`; the lead's branch already had `map { $0.label }` at that line, and the merge 54662bc brought it in. No Linux check for these two shapes was added in this session.

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L740 tool","fc17cccc:L744 agent","fc17cccc:L761 agent","fc17cccc:L790 tool","fc17cccc:L804 tool","fc17cccc:L806 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["fc17cccc:L740 tool","fc17cccc:L744 agent","fc17cccc:L761 agent","fc17cccc:L790 tool","fc17cccc:L804 tool","fc17cccc:L806 agent"],"by":["claude-code","person"]} -->

## F-ci-14 iPhone build failed on a non-public AmikaCore name (rolePlayTurns)
In art-proof run 47010327710 (549b3ee) the iPhone build failed at AmikaPhone/Services/PhoneBrain.swift:109 with `'rolePlayTurns' is inaccessible due to 'internal' protection level`, so the first-evening steps after the build were skipped. The lead fixed it in 76682f6: Honesty.rolePlayTurns is public, and .github/scripts/lint_core_access.py flags app code that uses non-public AmikaCore names.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1370 tool","e2f266b5:L1377 tool","e2f266b5:L1382 tool"],"by":["claude-code"]} -->

## F-ci-15 art-proof stage 2: the pairing code expired before the UI test took it
Run 47012074203 (06055dc), stage 2: the iPhone app's pairing reported "That code was already used or has expired - make a new one on the Mac" (AmikaCore/Sources/AmikaCore/Pairing.swift:130), and no /pair/verify reached the Bridge. A pairing code is valid for PAIRING_TTL_S (5 minutes, bridge/pairing.py), and the UI test started 7 minutes after the code was read. Fixed in 72e6e27 by a background pair-refresh step (see the decision on the refresher).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1566 tool","e2f266b5:L1584 tool","e2f266b5:L1602 tool","e2f266b5:L1729 agent","e2f266b5:L1699 agent"],"by":["claude-code"]} -->

## F-ci-16 The Bridge writes each event to two log files: a judge that reads both counts every turn twice
The Bridge writes the same JSON line to two log files under the AmikaBridge logs folder. evening.py judge counted each event from both, so run 47012074203 reported 4 finished turns and 2 waking lines where there were 2 and 1. Fixed in 72e6e27: bridge_events counts each line once (lines are keyed by their time to the second).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1686 agent","e2f266b5:L1690 agent","e2f266b5:L1566 tool"],"by":["claude-code"]} -->

## F-ci-17 Swift 6 on macOS refuses a key path to an XCUIElement property (`.map(\.label)`); Linux swiftc -parse does not catch it
Run 47020459526 (0cbb94d, stage=evening) stopped at the iPhone build: AmikaPhoneUITests/FirstEveningUITests.swift:59:66: error: cannot form key path to main actor-isolated property 'label'. Linux `swiftc -parse` passed on that line. Fixed in 0f208ac by using a closure: `.map { $0.label }`. A test, test_ui_tests_use_no_key_paths_to_element_properties in .github/scripts/test_art_proof.py, fails if the UI tests use a key path to an element property again.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1870 tool","e2f266b5:L1880 tool","e2f266b5:L1898 tool","e2f266b5:L1963 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1870 tool","e2f266b5:L1880 tool","e2f266b5:L1898 tool","e2f266b5:L1963 agent"],"by":["claude-code","person"]} -->

## F-ci-18 The art-proof brain-tier line ran from the repo root and could not import amika_brain
In run 47033987450 (982d006) the evening verdict's brain-tier line failed with "ModuleNotFoundError: No module named 'amika_brain'". Worked: the line now runs inside amika-brain (cd amika-brain, then .venv/bin/python). The test test_the_brain_tier_line_runs_where_amika_brain_can_be_imported in .github/scripts/test_ollama_tap.py fails before the fix (1 failed, 4 passed) and passes after (5 passed).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["claude-code","person"]} -->

## F-ci-19 Push runs skip the macOS jobs; dispatch the workflow to run them
On a push, CI's apple, apple-watch, install-macos, install-windows, silero-vad and wc-pair jobs are skipped; push run 47025592574 on 012d736 ran only install-lint, changes, bridge and latency (all green). To run the macOS jobs on a branch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/437830293/dispatches -f ref=claude/v15-presence-c (run 47027933453 started on 2167990).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L685 tool","fc17cccc:L689 agent","fc17cccc:L690 tool"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L685 tool","fc17cccc:L689 agent","fc17cccc:L690 tool"]} -->

## F-ci-20 Presence run 47042554014 on 54662bc: iPhone 38 passed / 17 failed; Watch 22 passed / 2 failed
Run 47042554014 on claude/v15-presence-c at 54662bc: the apple job had 38 passed and 17 failed, the same 17 as motion run 47016930764, none of them presence or Alive tests. The apple-watch job had 22 passed and 2 failed: the first-run test and the design screenshots test, both already failing on the lead branch. The wc-pair job built both apps and failed at 'WatchConnectivity round trip': the iPhone received 0 pings and the Watch got 0 replies between the simulators, so not measured there. The ScreensUITests.testWatchScreens failure seen in an earlier run was not in this run.

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L880 tool","fc17cccc:L885 tool","fc17cccc:L887 agent"],"by":["claude-code"]} -->
