---
title: Ci
type: findings
---
# Ci

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["984b05f9:L610 tool","984b05f9:L614 agent","984b05f9:L626 tool","984b05f9:L913 tool"],"by":["agent"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["61181598:L1384 tool","61181598:L1399 agent"],"missed":["2026-12-02 known_failure"],"by":["agent","person"]} -->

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

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["61181598:L709 tool","61181598:L713 agent","61181598:L722 tool","61181598:L726 agent","61181598:L727 tool","61181598:L755 tool"],"by":["claude-code","person"]} -->

## F-ci-13 Apple UI test failures change from run to run on claude/v15-motion
Run 47039646540 (625821b, claude/v15-motion): the apple job failed AmikaPhoneUITests.CrisisUITests testCrisisCardShowsBesideHerReplyAndPassesTheAudit and OnboardingUITests testAFailedBridgeTestSaysWhyAndHowToFix, which passed on lead run 47031428070; that lead run failed LiteChatUITests testSettingsOffersHerVoiceAndBargeIn instead. The apple-watch job failed FirstRunUITests testFirstRunThenDemoMode and DesignUITests testEveryWatchScreen. Failed UI lines: 22 on 47039646540, 21 on 47031428070. The cause is not diagnosed. The wc-pair job also failed on 47039646540 (iPhone received 0 pings, Watch got 0 replies).

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L1756 tool","61181598:L1759 tool"],"by":["claude-code"]} -->
