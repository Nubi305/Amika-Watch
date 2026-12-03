---
title: Ci
type: findings
---
# Ci

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-03 claude/** pushes skip the apple job; a new run on a branch cancels the queued one
On claude/** branches a push runs CI without the apple job (the job that builds the apps and runs the UI tests). Start it by hand: gh api -X POST repos/nubi305/amika-watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-watch-screens. A new run on the same branch cancels the older one: pushes cancelled 46942192510 and 46959334025, and a push cancelled dispatched run 46998798556 within three seconds. Wait for a dispatched run to finish before pushing again. Pushes that change only memory/ start no run (the agent read this in the CI workflow).

<!-- librarian {"since":"2026-12-03","evidence":["3fb22bc2:L472 agent","3fb22bc2:L546 tool","3fb22bc2:L613 tool","3fb22bc2:L897 tool","3fb22bc2:L907 agent","3fb22bc2:L915 tool"],"by":["claude-code"]} -->

## F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
context-b (session_01E2FzviswUtVTqFypw9471A) built these locally but its auto-mode check refused the push (2026-12-02 18:53); not retried. If the user doesn't approve it there, the lead does them at the context merge: (1) bridge/moments.py morning_brief reads day_context.brief() (lines into the template, parts into her inject context with the UNTRUSTED rule), GET /moments/morning refreshes a stale forecast for at most 2 s, a claim's brief never calls Open-Meteo; (2) wipeThisWatch calls DayStore.clear() and sweeps App Group keys with DeleteAll.keysToRemove; (3) CalendarPush.isAccepted(storedAt:wipedAt:) drops a push made before the handled wipe (DeleteAll.handledAtKey); (4) wipeThisPhone calls DayContextRelay.shared.wipe(), and the relay re-checks the switch after its awaits.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
Streaming and crisis care each passed their own tests. Merged (2026-12-02), the Bridge sent care on a streamed turn's last event and no app showed it, because each side was tested against a stand-in of the other (tests/care_fakes.py). Found by writing one test with the real CrisisScreen on /talk, /talk/stream and /live (amika-watch-bridge/tests/test_care_on_every_path.py). Fixed in AmikaCore StreamRelay.careNotice (D-68). When two pieces meet through a stand-in, the lead writes the test with both real pieces before calling the merge done.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-tools-01 Bash blocks sleep chained before another command; wait with a background loop
A Bash call that runs sleep 60 followed by another command is blocked by the harness: 'Blocked: sleep 60 followed by ... To wait for a condition, use Monitor'. Wait for CI with a background until-loop (run_in_background: true) instead of chaining sleeps.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L431 tool","3fb22bc2:L443 agent"],"by":["claude-code"]} -->
