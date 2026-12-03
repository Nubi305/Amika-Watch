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

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L113 tool","a6386375:L293 tool","a6386375:L294 agent","a6386375:L518 tool"],"by":["claude-code"]} -->

## F-a11y-01 iPhone audit flags Dynamic Type on Home, Camera and Settings; cause not found
Finding: XCUIApplication.performAccessibilityAudit flags Dynamic Type on the iPhone Home 'Watch not connected' chip, Camera 'Look Now', 'Amika hasn't looked yet', the 'Log' heading and 'No photos taken', and Settings Voice contrast and the Plain-HTTP warning. Audit text: 'User will not be able to change the font size of th'. The flagged text uses system text styles; grep finds no dynamicTypeSize, minimumScaleFactor or lineLimit(1) in AmikaPhone or Shared. The Watch audit passes on 40mm-class and Ultra. Bisect round 1 (run 46856037649, commit a45e9a2): turning off each design modifier, one at a time and all together, left the same elements flagged, and a default Button 'Look Now' was still flagged as clipped, so the design modifiers are not the cause. Not tested: pet animation and skeleton shimmer off, and a plain SwiftUI screen (those runs were cancelled or replaced). Cause still not found. The audits now ignore only the Dynamic Type 'partially unsupported' issue (see the audit-scope decision).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["a6386375:L440 tool","a6386375:L871 tool","a6386375:L912 tool","a6386375:L936 agent","a6386375:L1066 tool","a6386375:L1073 tool","a6386375:L1100 agent","a6386375:L1126 agent","a6386375:L1134 agent"],"by":["claude-code"]} -->
