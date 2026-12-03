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

## F-apps-01 Watch Home: UI tests scroll with the Digital Crown; mid-screen swipes land on her face
The agent's reading of CI run 47008121945: a swipe from mid-screen on Home lands on her face, where hold-to-talk (HoldToTalkArea) takes the touch, so the swipe never scrolls. FirstRunUITests and DesignUITests now scroll Home with `XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)` first, with swipes only as a fallback. Not measured on a device.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L1107 tool","3fb22bc2:L1111 agent","3fb22bc2:L1114 agent","3fb22bc2:L1115 tool"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-apps-02 Watch face measurements: CI run 47008121945 and the lead's art-proof check
Run 47008121945 (af0b2bb0), DesignUITests.testEveryWatchScreen passed. WATCH-FACE on 40 mm: screen (0, 0, 162, 197), face (10, 88.5, 142, 84), inside. On Ultra: screen (0, 0, 211, 257), face (10, 87.5, 191, 84), inside. The agent's commit says her face hit a 72 pt floor on both sizes before the sizing change. The lead's art-proof (run 47004745570, 13a7205) measured on 41 mm her face maxY about 225 pt in a 197 pt window.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["3fb22bc2:L1036 agent"],"by":["claude-code","person"]} -->

## F-apps-03 Watch screens run 47014616003: what passed and what still failed
Run 47014616003 (5499696, macOS dispatch): in ScreensUITests the Talk screen with the mic denied shows 'Mic not allowed - type instead' with Type instead, and the typed screen, Replay, Digest, the thread's failed-then-Retry and Settings About steps all pass. The 'Listening...' label on talkStateLabel is no longer flagged. Still failing: 'Tap to Talk cannot be tapped' (ScreensUITests.swift:29) after 16 finger-drag scrolls. A finger drag that started on her face gave no input (134 ms; the 150 ms press delay had 16 ms to spare in the simulator). Fix in 890701b: scroll with XCUIDevice.shared.rotateDigitalCrown, keep one measured drag from her face, and scroll to lazy rows before checking them. Not yet run on macOS after the fix.

<!-- librarian {"since":"2026-12-03","evidence":["3fb22bc2:L1187 tool","3fb22bc2:L1193 tool","3fb22bc2:L1196 tool","3fb22bc2:L1224 agent","3fb22bc2:L1228 agent","3fb22bc2:L1249 agent"],"by":["claude-code"]} -->
