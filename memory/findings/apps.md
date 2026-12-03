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

## F-apps-01 Watch Home: UI tests scroll with the Digital Crown; mid-screen swipes land on her face, and a swipe up at Home's end ope
UI tests scroll Watch Home with the Digital Crown: a mid-screen swipe lands on her face, where HoldToTalkArea takes the touch, so it never scrolls. FirstRunUITests and DesignUITests now call `XCUIDevice.shared.rotateDigitalCrown(delta: 0.5)` first, with swipes only as a fallback. A swipe up while Home is already at its bottom opens Settings (HomeRoutes; WatchSwipe.homeRoute .up with atBottom), so a UI test that swipes past Home's end can land in Settings and fail to find the Settings row. Seen by reading the code (CI run 47008121945; run 46986745974 analysis); not reproduced in CI or on a device.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["a6386375:L2498 agent","a6386375:L2499 tool","a6386375:L2511 tool","a6386375:L2514 agent","a6386375:L2537 agent"],"missed":["2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-apps-02 Watch face measurements: CI run 47008121945 and the lead's art-proof check
Run 47008121945 (af0b2bb0), DesignUITests.testEveryWatchScreen passed. WATCH-FACE on 40 mm: screen (0, 0, 162, 197), face (10, 88.5, 142, 84), inside. On Ultra: screen (0, 0, 211, 257), face (10, 87.5, 191, 84), inside. The agent's commit says her face hit a 72 pt floor on both sizes before the sizing change. The lead's art-proof (run 47004745570, 13a7205) measured on 41 mm her face maxY about 225 pt in a 197 pt window.

<!-- librarian {"since":"2026-12-03","evidence":["a6386375:L2483 agent","a6386375:L2471 tool","a6386375:L2524 agent","a6386375:L2438 agent"],"by":["claude-code"]} -->

## F-art-proof-01 Art-pack proof on simulators: what run 46999081091 showed, and two test traps
art-proof.yml (workflow_dispatch only; branch claude/v15-art-proof) runs the real Bridge (mock brain, made-up key) with a made-up pack from art/proofpack.py. Run 46999081091 (4f6db07): on the iPhone simulator Home showed the pack's art from the Bridge, Settings said From your Mac, she blinked on it, her mouth flapped while talking (14 open / 10 closed of 24 looks); with no pack the same check failed with Home does not show the pack's art (the check can fail). On the Watch simulator the files the Bridge served, handed over by -AmikaUITestArtPack (no WatchConnectivity), were drawn, survived a relaunch, blinked, and a delete brought the drawn face back. Run 47004745570 (13a7205): 9 passed; the Watch mouth test and the iPhone Delete All test failed for test reasons, fixed in 549b3ee. Traps: (1) a workflow_dispatch-only workflow not on the default branch is 404 to dispatch until it has run once: register it with one push-triggered run, then remove the trigger. (2) On the 41 mm Watch the Home shows the time first and her mouth is below the first screen: scroll by dragging from the time text above her, not from her face, because the hold-to-talk area takes a drag that starts on her as a hold (run 47004745570 saw 0 of 24 looks with the mouth open). A full swipe at Home's end opens Settings. (3) After a scroll down in Settings the iOS 26 tab bar minimizes (AmikaPhone/Views/PhoneViews.swift:26 tabBarMinimizeBehavior(.onScrollDown)), so app.tabBars.buttons["Amika"] is not found; Tabs.o…

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"by":["agent","claude-code","person"]} -->

## F-apps-04 Mac UI tests on macos-15: what broke them and the fixes (runs 46990581324 to 47039783714)
The macos-15 runner's screen is 1024x768. Causes found and fixed: (1) predicates 'value CONTAINS' over a window time out (a sidebar row's or toggle's value is a number): ask labels of any element and values of staticTexts/textFields/textViews only; (2) the borderless desk NSPanel is not in app.windows: find it by its SwiftUI content id amikaDeskContent; (3) app.buttons[...] can match the Touch Bar: query the window; (4) NSHostingController default sizingOptions made the content ~2,700 pt tall (sidebar at y=-1045): sizingOptions=[] plus contentMinSize (least window 760x520, 65bd2a4); (5) the floating desk panel covered the full window's buttons: it drops to .normal level while the full window is key; (6) NavigationSplitView's AppKit column panes fail the audit with 'Element has no description' and SwiftUI cannot label them: plain sidebar (07e697a); (7) Home's LazyVStack chat rows were reported as children their parent does not list ('Parent/Child mismatch' on every Home audit): plain VStack, at most 200 lines (7ddce97). Runs on claude/v15-desktop-c: 46990581324 (dc969d4) 1 of 18; 47023810620 (d6c9074) 4; 47030663261 (ad297db) 13; 47035176393 (65bd2a4) 14; 47036877480 (07e697a) 14; 47039783714 (7ddce97) 14. Still failing at 47039783714: 'Parent/Child mismatch' on the Home, full-window dark-mode and desk audits (on a frameless element and on title-bar buttons that macOS owns); 'Element has no description' on the desk's hosting view in testAFlaggedReplyShowsTheCrisisCardAndTheMe…

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-apps-05 A new notification store must be listed in DeleteAll.knownStoringCalls
The AmikaCore test everyStoringCallInTheAppsIsAListedStore (DeleteAllTests.swift:37) failed when Shared/ReminderBooking.swift added a .add(UNNotificationRequest call that was not listed. Fixed by listing "Shared/ReminderBooking.swift .add(UNNotificationRequest" as .notifications in DeleteAll.knownStoringCalls (AmikaCore/Sources/AmikaCore/DeleteAll.swift). Every new storing call in the apps needs an entry.

<!-- librarian {"since":"2026-12-03","evidence":["d20d5b29:L953 tool","d20d5b29:L956 agent","d20d5b29:L960 agent"],"by":["claude-code"]} -->
