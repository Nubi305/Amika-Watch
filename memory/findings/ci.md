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

## F-ci-03 GitHub: a dispatch-only workflow on a branch is not listed and dispatch returns 404 until it has run once
Dispatching art-proof.yml on claude/v15-art-proof with gh api returned `gh: Not Found (HTTP 404)`, and the workflow list did not show it. What worked: a one-time push trigger on that branch (the workflow's own path) started run 46989966222, which was cancelled later. The trigger was removed in 680409f, and a dispatch then queued run 46992292482 at ab229a1.

<!-- librarian {"since":"2026-12-02","evidence":["e2f266b5:L374 agent","e2f266b5:L380 agent","e2f266b5:L397 tool","e2f266b5:L414 tool","e2f266b5:L453 agent"],"by":["claude-code"]} -->

## F-logging-01 AmikaCore's noPrintInTheApps test fails on any print call in app sources
AmikaCore test noPrintInTheApps (ResilienceAuditTests.swift:45) failed: the check lists `AmikaWatch/Services/ArtPackReceiver.swift:86` and `AmikaWatch/Services/ArtPackReceiver.swift:89` as print calls, expected none. Fixed by logging through AmikaLog.app (notice and error). App code logs through AmikaLog, not print.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e2f266b5:L297 agent","e2f266b5:L298 tool","e2f266b5:L333 agent","e2f266b5:L346 agent"],"by":["claude-code"]} -->
