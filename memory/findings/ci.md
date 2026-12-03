---
title: Ci
type: findings
---
# Ci

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push. Later on 2026-12-02 the lead moved the apple job to macos-15 (D-61). Before that move, the ci-guards branch's apple job on macos-26 waited from 19:19:40Z to 20:33:54Z and was cancelled without starting (run 46950442792, commit a9a4ae8, labels ["macos-26"]).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["b6347fd5:L646 tool","b6347fd5:L663 tool","b6347fd5:L668 agent","b6347fd5:L669 tool"],"missed":["2026-12-03 known_failure"],"by":["agent","claude-code"]} -->

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Swift 6.2 on Linux with AmikaCore does not compile the app or UI test targets, so these reached the macOS run: (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth); (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py); (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. More on macos-15 with Xcode 26.3 (2026-12-02): AmikaFace.swift:279 'ambiguous use of operator -' again on run 46968175933 (lead's code, now DrawnMouth.openRect); WatchResilience.swift:42 'cannot use optional chaining on non-optional value' on run 46978903913 (fixed as self.linkChanged()); OnboardingUITests.swift:69 still failing on run 46986745974 (lead's file). When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["b6347fd5:L769 tool","b6347fd5:L862 tool","b6347fd5:L916 agent","b6347fd5:L924 tool","b6347fd5:L932 agent"],"by":["agent","claude-code"]} -->

## F-ci-03 The apple CI job runs on a push only for the lead and main
ci.yml (lead, commit 8084369 and later): the apple job's if-condition skips a push to other claude/** branches. Its comment says: macOS runners are the bottleneck, on a push only the lead and main use them (any branch: run it by hand). The changes job reports apple=true for such a push, and apple still skips. A branch's macOS run therefore starts by hand: POST to the ci.yml workflow dispatches endpoint with ref set to the branch (gh api -X POST repos/nubi305/amika-watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-ci-guards). A hand-started run also starts the experiment, installer and wc-pair jobs.

<!-- librarian {"since":"2026-12-03","evidence":["b6347fd5:L728 agent","b6347fd5:L737 agent","b6347fd5:L740 tool","b6347fd5:L744 agent","b6347fd5:L745 tool"],"by":["claude-code"]} -->

## F-ci-04 Watch UI tests: a swipe from mid-screen does not scroll Home; the Digital Crown does
On the Watch, a swipe from mid-screen starts on Amika's hold-to-talk area, which takes the gesture, so in the UI test Home never scrolled (run 46935951821). Scroll with the Digital Crown (XCUIDevice rotateDigitalCrown, delta 0.5) instead; this fixed testHomeAtTheLargestTextSize. The Look-without-iPhone test skips because the Watch first-run screen covers Home and no launch argument skips only that screen (SPEC_STATUS 2.18).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["b6347fd5:L506 agent","b6347fd5:L512 agent","b6347fd5:L513 tool","b6347fd5:L518 agent","b6347fd5:L938 agent","b6347fd5:L952 agent"],"by":["claude-code"]} -->

## F-merge-01 context merge needs: morning brief reads day_context.brief(); three Delete All gaps (context-b's push was refused)
context-b (session_01E2FzviswUtVTqFypw9471A) built these locally but its auto-mode check refused the push (2026-12-02 18:53); not retried. If the user doesn't approve it there, the lead does them at the context merge: (1) bridge/moments.py morning_brief reads day_context.brief() (lines into the template, parts into her inject context with the UNTRUSTED rule), GET /moments/morning refreshes a stale forecast for at most 2 s, a claim's brief never calls Open-Meteo; (2) wipeThisWatch calls DayStore.clear() and sweeps App Group keys with DeleteAll.keysToRemove; (3) CalendarPush.isAccepted(storedAt:wipedAt:) drops a push made before the handled wipe (DeleteAll.handledAtKey); (4) wipeThisPhone calls DayContextRelay.shared.wipe(), and the relay re-checks the switch after its awaits.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-merge-02 Two branches that each pass can leave a feature unshown: crisis card on streamed turns
Streaming and crisis care each passed their own tests. Merged (2026-12-02), the Bridge sent care on a streamed turn's last event and no app showed it, because each side was tested against a stand-in of the other (tests/care_fakes.py). Found by writing one test with the real CrisisScreen on /talk, /talk/stream and /live (amika-watch-bridge/tests/test_care_on_every_path.py). Fixed in AmikaCore StreamRelay.careNotice (D-68). When two pieces meet through a stand-in, the lead writes the test with both real pieces before calling the merge done.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-build-01 Local test commands on this Linux box need the /opt/swift toolchain and the bridge's dev requirements
`swift` is not on PATH here. Run AmikaCore tests with PATH=/opt/swift/usr/bin:$PATH swift test (in AmikaCore). Coverage: swift test --enable-code-coverage, then python3 .github/scripts/swift_coverage.py on the codecov JSON that swift test --show-codecov-path names. The bridge venv needs requirements-dev.txt (psutil==7.1.3, pinned in requirements.txt): without it test_bridge_ops fails with assert 'unavailable' == 'psutil'.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["b6347fd5:L547 agent","b6347fd5:L552 agent","b6347fd5:L562 agent","b6347fd5:L826 tool","b6347fd5:L830 tool"],"by":["claude-code"]} -->
