---
title: Apple platform
type: findings
---
# Apple platform

## F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
Watch: WKBackgroundModes audio + AVAudioSession record/playAndRecord keeps recording in the background, but it must be started by a user tap in the foreground and cannot resume by itself after a call/Siri interruption (Apple engineer, developer.apple.com/forums/thread/750432, 751866). No documented time cap. Speech framework (SFSpeechRecognizer, SpeechAnalyzer) is NOT on watchOS (docs + WWDC25 session 277). SoundAnalysis with a custom Core ML model exists on watchOS 6+; background use undocumented. HKWorkoutSession keeps the app alive but mic use under it is undocumented; costs a logged workout + HR sensors. iPhone: audio background mode + active session = indefinite recording if activated in the foreground (DTS, forums/thread/826462); orange mic indicator; no GPU in background; on-device speech limits do not apply (WWDC19 256), background speech recognition undocumented. Free Apple ID: Background Modes and HealthKit allowed, Siri capability NOT (Apple's supported-capabilities tables). Porcupine/ONNX Runtime/sherpa-onnx: no watchOS. Battery cost: no published measurement (not measured).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
Spike 2026-12-02 (docs/HOURLY.md, sources there). UNNotificationSound(named:) is not available on watchOS (Frameworks Engineer: 'not currently'), so a Watch notification at :00 gives only the system tap+chime and text; Amika speaks on the Watch when the user taps it (pre-rendered clip). iPhone notifications mirrored to the Watch play the default sound there. Time Sensitive Notifications capability: paid programs only. No public real-time wrist detection; WKInterfaceDevice.batteryState (charging/full) is the proxy, needs isBatteryMonitoringEnabled. Background refresh: a few seconds, ~4/hour only with a complication on the active face, no speaker audio. Smart-alarm extended runtime session: foreground-armed, one at a time, alarm UI: rejected for hourly. Watch-scheduled local notifications are Watch-only (not routed to an unlocked iPhone).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-apple-docs-01 performAccessibilityAudit and Glass availability from Apple's docs JSON
Finding: Apple's docs JSON gives XCUIApplication performAccessibilityAudit as watchOS 10.0, macOS 14.0, Xcode 16.3; Glass and scrollEdgeEffectStyle as iOS 26.0 and watchOS 26.0. Fetching the performAccessibilityAudit(for:_:) JSON path failed with 'json.decoder.JSONDecodeError: Expecting value: line 1 column 1 (char 0)'; the xcuiautomation path worked.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["a6386375:L113 tool","a6386375:L293 tool","a6386375:L294 agent","a6386375:L518 tool"],"by":["claude-code","person"]} -->

## F-apps-01 HoldTouch's exact 0.15 s boundary failed on float rounding; 1 ms slack fixed it
The AmikaCore test b1_aCancelledGestureEndsTheTouchLikeARelease() failed at TalkModesTests.swift:348 with `Expectation failed: (touch.tick(at: 1.15) → nil) == .pressDown` when the press came exactly at the delay. Fixed by allowing 1 ms of slack in the guard (`now - downAt >= Self.pressDelay - 0.001`) and moving one check to 10.14 s. After that, AmikaCore passed 1248 tests in 194 suites.

<!-- librarian {"since":"2026-12-03","evidence":["3fb22bc2:L1107 tool","3fb22bc2:L1111 agent","3fb22bc2:L1114 agent","3fb22bc2:L1115 tool"],"by":["claude-code"]} -->

## F-apps-02 The ScreensUITests 'Listening...' failure: the fake mic denial was used up before the Talk tap
Agent's diagnosis, not yet confirmed on macOS: the UI test's fake mic denial lasted for one check and was spent before the Talk tap, so Talk showed Listening... instead of Mic not allowed - type instead. The fix (78b8fd5) keeps the denial for the whole test run. AmikaCore test aDeniedMicNeverListens covers the logic. Confirm with the apple-watch job of the next macOS run (T-035).

<!-- librarian {"since":"2026-12-03","evidence":["3fb22bc2:L1036 agent"],"by":["claude-code"]} -->
