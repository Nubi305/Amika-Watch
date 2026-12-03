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

## F-apps-01 Watch Home: UI tests scroll with the Digital Crown; mid-screen swipes and drags land on her face
Swipes and drags from mid-screen on Watch Home land on her face, where hold-to-talk (HoldToTalkArea) takes the touch, so they do not scroll (agent's reading of CI run 47008121945). Lead run 47019368397 still failed ScreensUITests.testWatchScreens with 'Tap to Talk cannot be tapped'; the hold-area audit read 'scrolled after 130 ms: no input'. FirstRunUITests turns the Digital Crown 6 times with `XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)` before its swipes, to find 'Sarah Lee' (f402ce6). DesignUITests used the Crown only from 3c16b02, which adds AmikaWatchUITests/CrownScroll.swift; ScreensUITests.reach and DesignUITests.scrollUntilHittable try it first, then the swipes. Run 47026430634 (5ea388f): DesignUITests and FirstRunUITests passed; ScreensUITests still failed. Not measured on a device.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L291 tool","e3d8b360:L293 agent","e3d8b360:L312 tool","e3d8b360:L346 tool","e3d8b360:L364 agent","e3d8b360:L381 agent","e3d8b360:L438 tool","e3d8b360:L445 agent","e3d8b360:L450 agent","e3d8b360:L518 agent"],"missed":["2026-12-03 known_failure"],"by":["person","claude-code"]} -->

## F-apps-02 Watch face measurements: CI run 47008121945 and the lead's art-proof check
Run 47008121945 (af0b2bb0), DesignUITests.testEveryWatchScreen passed. WATCH-FACE on 40 mm: screen (0, 0, 162, 197), face (10, 88.5, 142, 84), inside. On Ultra: screen (0, 0, 211, 257), face (10, 87.5, 191, 84), inside. The agent's commit says her face hit a 72 pt floor on both sizes before the sizing change. The lead's art-proof (run 47004745570, 13a7205) measured on 41 mm her face maxY about 225 pt in a 197 pt window. Run 47026430634 (5ea388f), Ultra 211 x 257: face (10, 87.5, 191, 84), sizing 'face 72 visible 82 time 32 hint 19', so her face is at its 72 pt floor again. The agent's reading: the visible height from the scroll view (WatchViews.swift:87-89) is the input that is wrong, not WatchHomeLayout's math.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2483 agent","a6386375:L2471 tool","a6386375:L2524 agent","a6386375:L2438 agent","e3d8b360:L435 tool","e3d8b360:L473 tool"],"by":["claude-code"]} -->

## F-apps-03 Streaming UI test: the whole-reply wait can exceed 20 s on the simulator
Run 47005188688 (191720ca): StreamingUITests.testAStreamedReplyShowsAsItArrives failed with 'the whole reply once its end came' (XCTWaiterResult 2 where 1 was expected) after 108.094 seconds, and passed on the next run. The seeded reply's end comes about 10 s after its first part, so a 20 s wait for the end has little margin. Run 47045202376 (adf9e4e), attempt 1: the same test failed on the 40 mm Watch after 56.183 s at StreamingUITests.swift:33 with 'Unable to perform work on main run loop, process main thread busy for 30.0s'; the first-words check had passed just before. Attempt 2 (rerun of the same commit): the same test failed at the same line with the same message after 55.905 s; Design passed on both sizes. So the hang repeats on the 40 mm. Runs 47019368397, 47026430634, 47031428070 and 47035232161 did not show it. Cause not measured; the agent's earlier guess was her face's 30 fps TimelineView running alongside the cursor's TimelineView in StreamingTextView. A main-thread watchdog for UI-test builds (commit 6d4d166, MainStallWatch, WATCH-STALL lines) is in place to find the loop; its first run is 47061241966. Not fixed in the app.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L719 tool","e3d8b360:L723 agent","e3d8b360:L735 agent","e3d8b360:L736 tool","e3d8b360:L753 agent","e3d8b360:L781 agent","e3d8b360:L782 tool","e3d8b360:L847 tool","e3d8b360:L852 tool","e3d8b360:L862 agent"],"by":["claude-code"]} -->

## F-ci-08 a swipe up at the end of Watch Home opens Settings
Finding: on the Watch, a swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom). A UI test that swipes past Home's end can therefore land in Settings and fail to find the Settings row. Seen by reading the code during the run 46986745974 analysis; not reproduced on a device or in CI.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2036 agent","a6386375:L2037 agent"],"by":["claude-code"]} -->

## F-apps-05 watchOS Lists build rows lazily; a row far below the first screen may be missing from the UI test tree
A row well below the first screen may not be in the UI test element tree until the list is scrolled to it. Run 47026430634: ScreensUITests did not find Sam Ortiz's Digest row (line 118). The 'Settings did not open' failure (line 176) came from a wrong check: it waited for 'Always Listening', a row far down the list, while the Design screenshot showed Settings did open. Changed in 2c70acb: Sam's row is reached with CrownScroll, and the Settings check waits for the top row 'Hourly Time Voice'. A similar case on the Ultra in lead run 47019368397: the Design test's hierarchy dump showed Settings scrolled to its bottom (Version, Lab), and voiceAtHourRow (AmikaWatch/Views/WatchViews.swift:317, 'Amika at :00') was not reached at width 211; the agent's reading is that the swipes went past the row. Agent's reading from the logs; not confirmed on a device or by a passing run.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L473 tool","e3d8b360:L483 agent","e3d8b360:L484 tool","e3d8b360:L489 agent"],"by":["claude-code"]} -->

## F-apps-06 Watch Settings: a missing row's identifier read throws before any fallback runs
In DesignUITests, the WATCH-SCROLL print read the identifier of the missing row voiceAtHourRow. That threw "Failed to get matching snapshot" in run 47035232161 on the Ultra (DesignUITests.swift:28), so the fallback never ran and the test failed. Fixed in adf9e4e: the row name is passed in by the caller, and the failure path lists the Settings rows on screen and prints the hierarchy. Run 47045202376 (adf9e4e): DesignUITests.testEveryWatchScreen passed on the 40 mm and the Ultra (Ultra 142.9 s), with no WATCH-SCROLL line, so the Crown reached the row directly. Not measured: why the Crown missed the row in run 47035232161.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L655 tool","e3d8b360:L664 tool","e3d8b360:L684 agent","e3d8b360:L690 tool","e3d8b360:L695 agent","e3d8b360:L696 tool","e3d8b360:L706 agent","e3d8b360:L716 tool","e3d8b360:L719 tool","e3d8b360:L723 agent"],"by":["claude-code"]} -->
