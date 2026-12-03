---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent"]} -->

## F-ci-04 CI bridge job failed on 0d88981 with a test that passes locally; re-run refused
On run 46951518192 (head 0d88981) the bridge job failed tests/test_moments.py::test_the_log_holds_no_text_and_no_health with AssertionError: 433. The test passed 3 of 3 local runs. The agent's guess: a chance match on the string 433 in a log line; not diagnosed. `gh api -X POST repos/nubi305/amika-watch/actions/runs/46951518192/rerun-failed-jobs` returned 403 with "This workflow is already running"; the run was later cancelled.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent"],"by":["claude-code","person"]} -->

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

<!-- librarian {"since":"2026-12-02","evidence":[],"missed":["2026-12-02 known_failure"],"by":["agent"]} -->

## F-ci-03 GitHub: a dispatch-only workflow on a branch is not listed and dispatch returns 404 until it has run once
Dispatching art-proof.yml on claude/v15-art-proof with gh api returned `gh: Not Found (HTTP 404)`, and the workflow list did not show it. What worked: a one-time push trigger on that branch (the workflow's own path) started run 46989966222, which was cancelled later. The trigger was removed in 680409f. After the workflow had run once, dispatch queued run 46992292482 at ab229a1 and run 46999081091 at 4f6db07 (2026-12-02).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e2f266b5:L374 agent","e2f266b5:L380 agent","e2f266b5:L397 tool","e2f266b5:L414 tool","e2f266b5:L453 agent","e2f266b5:L591 tool"],"by":["claude-code"]} -->

## F-logging-01 AmikaCore's noPrintInTheApps test fails on any print call in app sources
AmikaCore test noPrintInTheApps (ResilienceAuditTests.swift:45) failed: the check lists `AmikaWatch/Services/ArtPackReceiver.swift:86` and `AmikaWatch/Services/ArtPackReceiver.swift:89` as print calls, expected none. Fixed by logging through AmikaLog.app (notice and error). App code logs through AmikaLog, not print.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e2f266b5:L297 agent","e2f266b5:L298 tool","e2f266b5:L333 agent","e2f266b5:L346 agent"],"by":["claude-code"]} -->

## F-ci-09 After a [skip ci] push, an empty commit starts no CI: ci.yml's paths-ignore sees no change; dispatch it instead
ci.yml runs on push with paths-ignore (docs, memory, *.md). GitHub compares the pushed range: when the changes went out earlier under [skip ci] and the next push is an empty commit (or only notes), no CI run is created at all (4f82c48c, 2026-12-03). To build what is already on the lead, start ci.yml with workflow_dispatch on the lead (gh api -X POST repos/nubi305/amika-watch/actions/workflows/<ci.yml id>/dispatches -f ref=claude/epic-brown-wgr4lg). A dispatched run also runs the macOS experiments (wc-pair, silero-vad), which do not gate main.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-10 Before pushing the lead, run .github/scripts/check_all.sh (every Linux check CI runs)
The lead missed checks twice on 2026-12-03: the Bridge suite after changing ci.yml (test_ci_tooling failed on CI), and bandit after merging mac-brain (B404/B603 in bridge/ollama_options.py, caught by art-proof). .github/scripts/check_all.sh runs lints, guards, script tests, bandit, pip-audit, amika-brain, swiftc -parse on changed app files, the Bridge suite and AmikaCore ('quick' skips the two long suites); test_check_all.py keeps it in step with ci.yml.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1095 tool","e2f266b5:L1098 tool","e2f266b5:L1137 tool","e2f266b5:L1139 agent","e2f266b5:L1143 agent"],"by":["agent","person"]} -->

## F-ci-11 a swipe up at the end of Watch Home opens Settings
Finding: on the Watch, a swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom). A UI test that swipes past Home's end can therefore land in Settings and fail to find the Settings row. Seen by reading the code during the run 46986745974 analysis; not reproduced on a device or in CI.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-ci-12 a failed iPhone build step skips the later Bridge steps; the Watch tests then run with no pack
In art-proof run 46992292482 (ab229a1) the iPhone build step failed, so the Bridge steps after it were skipped. The Watch UI tests still ran with no pack files, and the five pack tests (testB to testF) failed for that reason; the no-pack test passed. The Watch half now runs first on its own Bridge (decision in the workflow commit 4f6db07).

<!-- librarian {"since":"2026-12-02","evidence":["e2f266b5:L496 tool","e2f266b5:L574 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-13 test_no_unpinned_xcodegen_install counts install_xcodegen.sh in ci.yml; the lead's ci.yml now has it 3 times
`tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` counted install_xcodegen.sh in ci.yml against a fixed 2; ci.yml at 191720c has three copies (apple and apple-watch split), so it failed with `assert 3...`. The lead has since fixed the test to check per job, and the Bridge suite passes.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L1095 tool","e2f266b5:L1098 tool","e2f266b5:L1137 tool","e2f266b5:L1139 agent","e2f266b5:L1143 agent","e2f266b5:L1276 tool","e2f266b5:L1303 tool"],"by":["claude-code"]} -->

## F-ci-14 iPhone build failed on a non-public AmikaCore name (rolePlayTurns)
In art-proof run 47010327710 (549b3ee) the iPhone build failed at AmikaPhone/Services/PhoneBrain.swift:109 with `'rolePlayTurns' is inaccessible due to 'internal' protection level`, so the first-evening steps after the build were skipped. The lead fixed it in 76682f6: Honesty.rolePlayTurns is public, and .github/scripts/lint_core_access.py flags app code that uses non-public AmikaCore names.

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1370 tool","e2f266b5:L1377 tool","e2f266b5:L1382 tool"],"by":["claude-code"]} -->

## F-ci-15 art-proof stage 2: the pairing code expired before the UI test took it
Run 47012074203 (06055dc), stage 2: the iPhone app's pairing reported "That code was already used or has expired - make a new one on the Mac" (AmikaCore/Sources/AmikaCore/Pairing.swift:130), and no /pair/verify reached the Bridge. A pairing code is valid for PAIRING_TTL_S (5 minutes, bridge/pairing.py), and the UI test started 7 minutes after the code was read. Fixed in 72e6e27 by a background pair-refresh step (see the decision on the refresher).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1566 tool","e2f266b5:L1584 tool","e2f266b5:L1602 tool","e2f266b5:L1729 agent","e2f266b5:L1699 agent"],"by":["claude-code"]} -->

## F-ci-16 The Bridge writes each event to two log files: a judge that reads both counts every turn twice
The Bridge writes the same JSON line to two log files under the AmikaBridge logs folder. evening.py judge counted each event from both, so run 47012074203 reported 4 finished turns and 2 waking lines where there were 2 and 1. Fixed in 72e6e27: bridge_events counts each line once (lines are keyed by their time to the second).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1686 agent","e2f266b5:L1690 agent","e2f266b5:L1566 tool"],"by":["claude-code"]} -->
