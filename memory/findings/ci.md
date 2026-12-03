---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L1703 agent","a6386375:L1721 agent","a6386375:L1804 agent","a6386375:L1811 agent","a6386375:L1832 agent","a6386375:L1849 agent"],"by":["agent"]} -->

## F-ci-04 CI bridge job failed on 0d88981 with a test that passes locally; re-run refused
On run 46951518192 (head 0d88981) the bridge job failed tests/test_moments.py::test_the_log_holds_no_text_and_no_health with AssertionError: 433. The test passed 3 of 3 local runs. The agent's guess: a chance match on the string 433 in a log line; not diagnosed. `gh api -X POST repos/nubi305/amika-watch/actions/runs/46951518192/rerun-failed-jobs` returned 403 with "This workflow is already running"; the run was later cancelled.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L1029 tool","a6386375:L1031 agent"],"by":["claude-code"]} -->

## F-ci-05 check_guards non_goals rejects LanguageModelSession outside Lite's files
After AmikaPhone/Services/PhoneBrain.swift was added, `python3 .github/scripts/check_guards.py` exited 1 with `[non_goals] AmikaPhone/Services/PhoneBrain.swift:37: LanguageModelSession (on-device LLM session outside Lite (spec 18.2))`, and test_check_guards.py had 5 failures. Fixed by listing PhoneBrain.swift in PERSONA_PROMPT_FILES with a test; guards then exit 0 and 123 tests pass.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L1146 agent","a6386375:L1324 agent","a6386375:L1643 tool","a6386375:L1683 agent","a6386375:L1676 tool"],"by":["claude-code","person"]} -->

## F-ci-06 bandit B608 flags the SQL f-strings in bridge/phone_brain.py add_line
bandit 1.9.4 raised B608 (hardcoded_sql_expressions) twice on the f-string SQL in bridge/phone_brain.py add_line, which interpolates {table}. table is chat_history.TABLE, a module constant, and every value is a ? parameter, the same triage as docs/SECURITY.md. The lines were annotated with that reason; bandit then exits 0.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L1648 agent","a6386375:L1658 agent","a6386375:L1683 agent"],"by":["claude-code","person"]} -->

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"missed":["2026-12-03 known_failure"],"by":["agent"]} -->

## F-ci-07 A macOS job cut off by its own time limit keeps no log; the app UI tests outgrew 60 minutes
Run 46994252834 (2026-12-03): the iPhone build and UI tests took 47 minutes, the 60-minute apple job was cut off during the Watch step, and GitHub answered BlobNotFound for its log, so the iPhone failure could not be read. Since 191720ca, CI has two app jobs (apple: AmikaCore on macOS and the iPhone; apple-watch) of 100 minutes, each long step with its own lower limit and the export always running; .github/scripts/test_ci_time_limits.py holds it. When the UI test suites grow again, watch the step times in ci_summary before they reach their limits.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-ci-08 a swipe up at the end of Watch Home opens Settings
Finding: on the Watch, a swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom). A UI test that swipes past Home's end can therefore land in Settings and fail to find the Settings row. Seen by reading the code during the run 46986745974 analysis; not reproduced on a device or in CI.

<!-- librarian {"since":"2026-12-03","evidence":["a6386375:L2036 agent","a6386375:L2037 agent"],"by":["claude-code"]} -->

## F-ci-09 Settings 'Amika at :00' row on the 40 mm Watch: press-then-drag scroll did not reach it
In lead run 47005188688, DesignUITests.testEveryWatchScreen failed on the 40 mm: 'missing Amika at :00 row' (DesignUITests.swift:78) and 'No matches found' for voiceAtHourRow (:79). The Ultra reached the row. The alternating press-then-drag fallback is the suspected cause (a press may land on the 'Always Listening' row above it); not confirmed. Fix committed locally, not yet run on CI: plain swipes first (they reached the row on the 40 mm before), press-then-drags only as fallback, back to Settings when a drag leaves it.

<!-- librarian {"since":"2026-12-03","evidence":["a6386375:L2341 tool","a6386375:L2364 agent","a6386375:L2368 tool","a6386375:L2376 agent"],"by":["claude-code"]} -->

## F-ci-10 lead run 47005188688 iOS build fails on PhoneBrain.swift:106 ('rolePlayTurns' inaccessible)
The lead's apple job (run 47005188688, head 191720c) failed the iOS build: `AmikaPhone/Services/PhoneBrain.swift:106:45: error: 'rolePlayTurns' is inaccessible due to 'internal' protection level`. The file came in with 9a4428e5 (the iPhone answers as her mind). The macOS job is the first place this code compiles, so it is the first check of that code.

<!-- librarian {"since":"2026-12-03","evidence":["a6386375:L2333 tool","a6386375:L2347 agent"],"by":["claude-code"]} -->
