---
title: Ci
type: findings
---
# Ci

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-02 Xcode 26.3 and Swift 6.2 refuse shapes no Linux check sees: each one found now has a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) `Shared/AmikaFace.swift`: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) `AmikaWatch/Services/WatchResilience.swift`: `self?.` after `guard let self` (`lint_unwrapped_self.py`); (3) `AmikaPhoneUITests/OnboardingUITests.swift`: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (`test_ui_test_shapes.py`). Same family, from amika-brain's honesty-swift job (Swift 6.2 on Ubuntu, run 46999558188, 1ed5f57): `macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable`, from WarmingStatusTests calling recordHealth (a mutating method) inside `#expect`; fixed by calling it outside `#expect` and asserting the result (ecf0b95); run 46999983638 passed. The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.
## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-04 CI bridge job failed on 0d88981 with a test that passes locally; re-run refused
On run 46951518192 (head 0d88981) the bridge job failed tests/test_moments.py::test_the_log_holds_no_text_and_no_health with AssertionError: 433. The test passed 3 of 3 local runs. The agent's guess: a chance match on the string 433 in a log line; not diagnosed. `gh api -X POST repos/nubi305/amika-watch/actions/runs/46951518192/rerun-failed-jobs` returned 403 with "This workflow is already running"; the run was later cancelled.

<!-- librarian {"since":"2026-12-02","evidence":["984b05f9:L610 tool","984b05f9:L614 agent","984b05f9:L626 tool","984b05f9:L913 tool"]} -->

## F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
context-b (session_01E2FzviswUtVTqFypw9471A) built these locally but its auto-mode check refused the push (2026-12-02 18:53); not retried. If the user doesn't approve it there, the lead does them at the context merge: (1) bridge/moments.py morning_brief reads day_context.brief() (lines into the template, parts into her inject context with the UNTRUSTED rule), GET /moments/morning refreshes a stale forecast for at most 2 s, a claim's brief never calls Open-Meteo; (2) wipeThisWatch calls DayStore.clear() and sweeps App Group keys with DeleteAll.keysToRemove; (3) CalendarPush.isAccepted(storedAt:wipedAt:) drops a push made before the handled wipe (DeleteAll.handledAtKey); (4) wipeThisPhone calls DayContextRelay.shared.wipe(), and the relay re-checks the switch after its awaits.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
Streaming and crisis care each passed their own tests. Merged (2026-12-02), the Bridge sent care on a streamed turn's last event and no app showed it, because each side was tested against a stand-in of the other (tests/care_fakes.py). Found by writing one test with the real CrisisScreen on /talk, /talk/stream and /live (amika-watch-bridge/tests/test_care_on_every_path.py). Fixed in AmikaCore StreamRelay.careNotice (D-68). When two pieces meet through a stand-in, the lead writes the test with both real pieces before calling the merge done.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-06 intel-mac runs on one branch cancel each other
intel-mac.yml has concurrency group intel-mac-${{ github.ref }} with cancel-in-progress: true, so a new dispatch on claude/v15-mac-brain cancels a run still measuring. The slot run therefore waits for run 46999575919 to end.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L2787 agent","984b05f9:L2790 tool","984b05f9:L2815 agent","984b05f9:L2821 agent"],"by":["claude-code"]} -->
## F-ci-05 check_guards non_goals rejects LanguageModelSession outside Lite's files
After AmikaPhone/Services/PhoneBrain.swift was added, `python3 .github/scripts/check_guards.py` exited 1 with `[non_goals] AmikaPhone/Services/PhoneBrain.swift:37: LanguageModelSession (on-device LLM session outside Lite (spec 18.2))`, and test_check_guards.py had 5 failures. Fixed by listing PhoneBrain.swift in PERSONA_PROMPT_FILES with a test; guards then exit 0 and 123 tests pass.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L816 tool","e544daad:L819 agent","e544daad:L836 agent","e544daad:L840 tool"],"by":["claude-code"]} -->

## F-ci-06 bandit B608 flags the SQL f-strings in bridge/phone_brain.py add_line
bandit 1.9.4 raised B608 (hardcoded_sql_expressions) twice on the f-string SQL in bridge/phone_brain.py add_line, which interpolates {table}. table is chat_history.TABLE, a module constant, and every value is a ? parameter, the same triage as docs/SECURITY.md. The lines were annotated with that reason; bandit then exits 0.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L840 tool","e544daad:L844 agent","e544daad:L848 agent","e544daad:L853 agent","e544daad:L857 tool"],"by":["claude-code"]} -->

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-07 A macOS job cut off by its own time limit keeps no log; the app UI tests outgrew 60 minutes
Run 46994252834 (2026-12-03): the iPhone build and UI tests took 47 minutes, the 60-minute apple job was cut off during the Watch step, and GitHub answered BlobNotFound for its log, so the iPhone failure could not be read. Since 191720ca, CI has two app jobs (apple: AmikaCore on macOS and the iPhone; apple-watch) of 100 minutes, each long step with its own lower limit and the export always running; .github/scripts/test_ci_time_limits.py holds it. When the UI test suites grow again, watch the step times in ci_summary before they reach their limits.

<!-- librarian {"since":"2026-12-03","evidence":[],"by":["agent"]} -->
