---
title: Ci
type: findings
---
# Ci

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-ci-02 Xcode 26.3 refuses shapes no Linux compiler sees: three found on 2026-12-02, each now a Linux check
Finding: Xcode 26.3 refuses shapes no Linux compiler sees. Each one that reaches a macOS run is fixed, then a Linux check is added for its shape. (1) Shared/AmikaFace.swift: CGFloat and Double mixed in one CGRect, 'ambiguous use of operator -' (fixed by moving the geometry to AmikaCore DrawnMouth). The same error came back on 2026-12-02 at Shared/AmikaFace.swift:279 (run 46966673790): mouth openness as Double in `75 - 4 * open`; fixed as CGFloat in 06d979d, then the lead's version was taken. (2) AmikaWatch/Services/WatchResilience.swift: self?. after guard let self (lint_unwrapped_self.py). The same shape reached run 46980141769 at line 42 and was still on the lead's branch; fixed in 871005d (self.linkChanged()). (3) AmikaPhoneUITests/OnboardingUITests.swift: a predicate held in a local and used inside XCTAssertTrue's autoclosure, 'sending predicate risks causing data races' (test_ui_test_shapes.py). The iPhone app embeds the Watch app, so a Watch compile error fails the iPhone build step too. When a new Xcode-only error appears: fix it, then add a Linux check for its shape.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L1703 agent","a6386375:L1721 agent","a6386375:L1804 agent","a6386375:L1811 agent","a6386375:L1832 agent","a6386375:L1849 agent"],"by":["agent","claude-code"]} -->

## F-ci-03 macOS swiftc gives up type-checking a greeting #expect
Finding: an #expect over (0..<24).map { HomeGreeting.text(hour: $0) }.filter(...).count == 7 in ScreenStatesTests.swift failed on the macOS runner with 'error: the compiler is unable to type-check this expression in reasonable time'. Linux swift test passed. Fixed by splitting into typed lets. Linux checks do not catch this shape.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L797 tool","a6386375:L809 agent"],"by":["claude-code"]} -->

## F-ci-04 Bisect test: captured counter fails Swift 6 sendability on macOS
Finding: AuditBisectUITests captured a counter inside the audit closure; the macOS build failed with "sending value of non-Sendable type '(XCUIAccessibilityAuditIssue)". Run 46848626715 (commit 1e771c4) failed the apple job. Fix: remove the counter.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L1029 tool","a6386375:L1031 agent"],"by":["claude-code"]} -->

## F-ci-05 macOS apple job sits queued and is cancelled with no steps
Finding: on this branch the apple job waited for a macOS runner 73 to 85 minutes, then was cancelled with 0 steps and no log: runs 46887408894, 46914506234, 46950545503 and 46964826975. A new push to the same branch also cancels a queued run. Re-running the failed jobs (attempt 2) was the workaround, and it had to be repeated.
Unsure (self-check): The note says all four runs waited 73 to 85 minutes and were then cancelled with 0 steps, but run 46964826975 was cancelled within seconds when an automatic run started for the same commit, not after a queue wait. The transcript: "The manual CI run I started on `075cca9` was cancelled within seconds" (L1676, L1683).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L1146 agent","a6386375:L1324 agent","a6386375:L1643 tool","a6386375:L1683 agent","a6386375:L1676 tool"],"by":["claude-code"]} -->

## F-ci-06 macOS jobs run on push only for the lead and main
Finding: since lead commit 8084369 ('CI: macOS jobs run on a push only for the lead and main (any branch by hand)'), macOS jobs do not run automatically on other branches. Start a run by hand with `gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-design`. A manual run on a commit that also has an automatic run can be cancelled within seconds.

<!-- librarian {"since":"2026-12-02","evidence":["a6386375:L1648 agent","a6386375:L1658 agent","a6386375:L1683 agent"],"by":["claude-code"]} -->
