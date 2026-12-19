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

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L752 agent","e2f266b5:L956 agent","e2f266b5:L688 agent","e2f266b5:L1235 agent","e2f266b5:L1220 agent","e2f266b5:L1221 tool","e2f266b5:L1263 agent","e2f266b5:L1236 agent","e2f266b5:L1196 tool","e2f266b5:L1199 agent"],"missed":["2026-12-03 known_failure"],"by":["agent","claude-code","person"]} -->

## F-apps-04 Mac UI tests on macos-15: what broke them and the fixes (runs 46990581324 to 47039783714)
The macos-15 runner's screen is 1024x768. Causes found and fixed: (1) predicates 'value CONTAINS' over a window time out (a sidebar row's or toggle's value is a number): ask labels of any element and values of staticTexts/textFields/textViews only; (2) the borderless desk NSPanel is not in app.windows: find it by its SwiftUI content id amikaDeskContent; (3) app.buttons[...] can match the Touch Bar: query the window; (4) NSHostingController default sizingOptions made the content ~2,700 pt tall (sidebar at y=-1045): sizingOptions=[] plus contentMinSize (least window 760x520, 65bd2a4); (5) the floating desk panel covered the full window's buttons: it drops to .normal level while the full window is key; (6) NavigationSplitView's AppKit column panes fail the audit with 'Element has no description' and SwiftUI cannot label them: plain sidebar (07e697a); (7) Home's LazyVStack chat rows were reported as children their parent does not list ('Parent/Child mismatch' on every Home audit): plain VStack, at most 200 lines (7ddce97). Runs on claude/v15-desktop-c: 46990581324 (dc969d4) 1 of 18; 47023810620 (d6c9074) 4; 47030663261 (ad297db) 13; 47035176393 (65bd2a4) 14; 47036877480 (07e697a) 14; 47039783714 (7ddce97) 14. Still failing at 47039783714: 'Parent/Child mismatch' on the Home, full-window dark-mode and desk audits (on a frameless element and on title-bar buttons that macOS owns); 'Element has no description' on the desk's hosting view in testAFlaggedReplyShowsTheCrisisCardAndTheMe…

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-apps-05 watchOS Lists build rows lazily; a row far below the first screen may be missing from the UI test tree
A row well below the first screen may not be in the UI test element tree until the list is scrolled to it. Run 47026430634: ScreensUITests did not find Sam Ortiz's Digest row (line 118). The 'Settings did not open' failure (line 176) came from a wrong check: it waited for 'Always Listening', a row far down the list, while the Design screenshot showed Settings did open. Changed in 2c70acb: Sam's row is reached with CrownScroll, and the Settings check waits for the top row 'Hourly Time Voice'. A similar case on the Ultra in lead run 47019368397: the Design test's hierarchy dump showed Settings scrolled to its bottom (Version, Lab), and voiceAtHourRow (AmikaWatch/Views/WatchViews.swift:317, 'Amika at :00') was not reached at width 211; the agent's reading is that the swipes went past the row. Agent's reading from the logs; not confirmed on a device or by a passing run.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L473 tool","e3d8b360:L483 agent","e3d8b360:L484 tool","e3d8b360:L489 agent"],"by":["claude-code"]} -->

## F-apps-06 Watch Settings: a missing row's identifier read throws before any fallback runs
In DesignUITests, the WATCH-SCROLL print read the identifier of the missing row voiceAtHourRow. That threw "Failed to get matching snapshot" in run 47035232161 on the Ultra (DesignUITests.swift:28), so the fallback never ran and the test failed. Fixed in adf9e4e: the row name is passed in by the caller, and the failure path lists the Settings rows on screen and prints the hierarchy. Run 47045202376 (adf9e4e): DesignUITests.testEveryWatchScreen passed on the 40 mm and the Ultra (Ultra 142.9 s), with no WATCH-SCROLL line, so the Crown reached the row directly. Not measured: why the Crown missed the row in run 47035232161.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L655 tool","e3d8b360:L664 tool","e3d8b360:L684 agent","e3d8b360:L690 tool","e3d8b360:L695 agent","e3d8b360:L696 tool","e3d8b360:L706 agent","e3d8b360:L716 tool","e3d8b360:L719 tool","e3d8b360:L723 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e3d8b360:L655 tool","e3d8b360:L664 tool","e3d8b360:L684 agent","e3d8b360:L690 tool","e3d8b360:L695 agent","e3d8b360:L696 tool","e3d8b360:L706 agent","e3d8b360:L716 tool","e3d8b360:L719 tool","e3d8b360:L723 agent"],"by":["agent","person"]} -->

## F-apps-09 Streaming hang: main froze at the scrollTo call on the second streamed chunk
Observed in CI run 47061241966 (6d4d166) with MainStallWatch: 'WATCH-STALL main has not answered for 20.1 s; at its last answer: face=thinking player=AmikaFace/PNG speaking=false talk=thinking stream: open=true final=false chars=15 intervals: alive=0.050 aliveDebug=0.050 amikaFace=0.033 pngFace=0.050 streamBlink=0.500'. The freeze began within 250 ms of the second chunk ('Your reply '), the first change of the text while the view was on screen. The animation intervals kept their normal rates. The test failed at StreamingUITests.swift:35 with 'Failed to get matching snapshots: Timed out while evaluating UI query' after 61.511 s. Reading: the programmatic proxy.scrollTo in StreamingTextView's onChange is the call that ran at that moment. Not reproduced on a device; the fix is not measured yet.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L882 tool"],"by":["claude-code"]} -->

## F-apps-10 Watch Talk: the streamed text had no height on the 40 mm screen
On the 40 mm Watch, the Talk screen gave her streamed reply almost no height: two flexible scroll views and her face shared the screen (WatchViews.swift around lines 108-121, before the Talk rewrite). The whole-reply screenshot watch-stream-whole from run 47069135932 shows no reply text, so it cannot show whether the end stays in view as the text grows. The Streaming test passed anyway because it reads the accessibility tree, not the pixels.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1028 agent","e3d8b360:L1031 tool","e3d8b360:L1058 agent"],"by":["claude-code"]} -->

## F-apps-11 Streaming freeze recurred on 58c7801 with no scrollTo call (run 47079040702)
Run 47079040702 (ci.yml dispatch on 58c7801) apple-watch: 22 passed, 1 failed: StreamingUITests.testAStreamedReplyShowsAsItArrives at 56.119 s, 'Unable to perform work on main run loop, process main thread busy for 30.0s' (StreamingUITests.swift:35). WATCH-STALL: main unanswered from 10:05:51.8 and never answered again (reports 1.0 s to 19.7 s). Last answer before the freeze: face=thinking, talk=thinking, stream chars=15 ('Hi! Your reply '). The agent's reading, not measured: the freeze came when the third part arrived, the first part to wrap to a second line. Cause not diagnosed.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1282 tool","e3d8b360:L1290 agent","e3d8b360:L1291 tool"],"by":["claude-code"]} -->

## F-apps-12 Watch Streaming test measured the text, not the room for her words
Tried: the test checked the room with the frame of the text element. That element is one line (18 pt) at first, so the check measured the wrong thing. Fixed in 774a883: the test measures the area from the top of her words to the face row and, once the reply is whole, checks that at least three lines show. Also in run 47092278555 (eb48a68) Send to Phone sat in the scroll, leaving about 10 pt of her words visible on the 40 mm (screenshot watch-stream-whole).

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1350 tool","e3d8b360:L1380 agent","e3d8b360:L1388 agent","e3d8b360:L1409 agent"],"by":["claude-code"]} -->

## F-apps-13 Stall sampler's log search matched its own command line (run 47103960044)
The sampler's log show search for WATCH-STALL matched the log command line, which contains the search text, so it reported stalls that were not real and ran samples on processes with no stall. Both Watches printed 'WATCH-SAMPLE a stall was logged but no Amika.app process on <device> was found' repeatedly. Fixed in 63b9f21 by matching only the app's own stall line (see the sampler decision). Not measured: whether any real stall happened on the Ultra in that run.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1431 tool","e3d8b360:L1437 tool","e3d8b360:L1442 tool","e3d8b360:L1447 agent","e3d8b360:L1448 tool"],"by":["claude-code"]} -->

## F-apps-14 Watch Streaming room and scroll measured in run 47103960044 (774a883)
40 mm: room for her words 61.75 pt, her words 52.5 pt (three lines need 51), words end at y=90.75 above her face row at 96. Ultra: room 86.25 pt, words 77 pt, end at y=115.25 above the face row at 120.5. The scroll followed the newest words (127 pt on the 40 mm, 48 pt on the Ultra). Both Streaming tests passed (40.7 s and 42.2 s). No freeze on the 40 mm; the Ultra's stall was not checked. The 40 mm margin is thin (52.5 against 51).

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1440 tool","e3d8b360:L1469 agent"],"by":["claude-code"]} -->

## F-apps-15 A new notification store or file write in the apps must be listed in DeleteAll.knownStoringCalls
The AmikaCore test everyStoringCallInTheAppsIsAListedStore (DeleteAllTests.swift:37) failed when Shared/ReminderBooking.swift added a .add(UNNotificationRequest call that was not listed. Fixed by listing "Shared/ReminderBooking.swift .add(UNNotificationRequest" as .notifications in DeleteAll.knownStoringCalls (AmikaCore/Sources/AmikaCore/DeleteAll.swift). Seen again on claude/v15-mouth-everywhere: a DEBUG clip write in AmikaWatch/Services/HourlyVoiceClips.swift (FileManager.default.urls(for:) failed the same test until it was listed. Every new storing call in the apps needs an entry, checked before the push, not after.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-04","evidence":["d20d5b29:L953 tool","d20d5b29:L956 agent","d20d5b29:L960 agent"],"missed":["2026-12-04 known_failure"],"by":["claude-code","person"]} -->

## F-apps-16 Crisis screen colour pairs pass 4.5:1 in every palette (design colours, not the screen)
AmikaCore's CrisisContrastTests (in 5f1f61f, local) measures the crisis screen's text/ground pairs with Contrast.ratio in all 7 palettes, light and dark, including the card's rows. Lowest: textSecondary on the accent wash over the surface, 5.31:1 (card detail line, light palette); her reply 13.76 to 17.57; the user's bubble 17.01 to 17.62; card button labels 11.75 to 15.21; the card's country note 7.07 to 7.97. The test-only version (80dcc94, before the row change) had lowest 5.72:1. These are design-colour numbers; the screen itself was not measured.
Unsure (self-check): The note says the 5.31:1 lowest pair is the card detail line in the light palette, but the commit message that pins it says it is the Watch's row detail, and the light palette is not named. The transcript: "lowest 5.31:1, the Watch's row detail" (L1639).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["351b4f2f:L1571 tool","351b4f2f:L1590 agent","351b4f2f:L1615 tool","351b4f2f:L1618 tool","351b4f2f:L1640 tool","351b4f2f:L1639 agent"],"by":["claude-code"]} -->

## F-apps-17 Watch Streaming stall: the cause was the system voice lookup on main, not the line wrap
Lead run 47172303568 (apple-watch job, 40 mm): the stall sampler caught a 34 s WATCH-STALL with the main thread blocked. The worker's reading of the sample: main in VoicePlayer.speak -> AVSpeechSynthesisVoice(language: "en-US") -> TextToSpeech -> AXCoreUtilities -> dispatch_semaphore_wait. Earlier theories (the first line wrap, the scrollTo call) did not hold. Fixed in e1be1b4 (lookup moved off main). Not yet compiled for the Watch or run on macOS: the next macOS run on e1be1b4 is the check. The claim that this explains every streaming stall is not measured.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1592 agent","e3d8b360:L1594 tool","e3d8b360:L1604 agent","e3d8b360:L1608 tool","e3d8b360:L1612 agent","e3d8b360:L1650 agent","e3d8b360:L1699 agent"],"by":["claude-code"]} -->

## F-apps-18 iPhone's system voice lookup sites and the unmeasured nil-voice question
Before the fix, the iPhone called AVSpeechSynthesisVoice(language: "en-US") on main at AmikaPhone/Services/StreamingRelay.swift:119 and AmikaPhone/Services/PhoneAlwaysListening.swift:186. Whether AVSpeechUtterance speak with a nil voice does the same lookup inside the synthesizer, and on which thread, is not documented by Apple: not measured.

<!-- librarian {"since":"2026-12-03","evidence":["e3d8b360:L1729 tool","e3d8b360:L1754 agent"],"by":["claude-code"]} -->

## F-apps-19 DynamicType Pair case: Settings cannot be scrolled back up from the Lab link to Pair Bridge
At the largest text size, scrolling Settings back up from the Lab link did not reach Pair Bridge. The comment in AmikaPhoneUITests/DynamicTypeUITests.swift says: 'Scrolling back up from the Lab link did not work: the drag toward the top starts at 16 % of the window'. The Pair case now relaunches the app so Settings opens at its top, and the drag start changed. Fixed in the working tree; not measured in CI.

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L2699 agent"],"by":["claude-code"]} -->

## F-apps-20 Pair Bridge: a tappable localhost address in the pairing text opened Safari and failed the audit (-902)
The pairing instructions in AmikaPhone/Views/PairingView.swift had 'http://localhost:8000/pair' in a string-key Text, so SwiftUI made it a link. The Pair Bridge test's tap on the screen centre hit it and opened Safari at the iPhone's own localhost. The audit then ran with Safari in front: 'Invalid target app' (-902). Seen in CI run 47208824525 and the two runs before it. Fixed in 1074db7f (see the decision on verbatim text).

<!-- librarian {"since":"2026-12-03","evidence":["351b4f2f:L3044 agent","351b4f2f:L3045 tool","351b4f2f:L3048 agent","351b4f2f:L3043 agent"],"by":["claude-code"]} -->

## F-apps-21 App code may not use print(; AmikaCore's noPrintInTheApps fails on it
AmikaCore's noPrintInTheApps (ResilienceAuditTests.swift:45) failed on print( in app files: StreamingRelay.swift:246 and :255, HourlyScheduler.swift:377, HourlyVoiceClips.swift:123 and :130 (DEBUG MOUTH-PROOF lines). Fixed by using os Logger calls (AmikaLog) instead. The source-scan test theIPhonesVoiceStillFeedsHerMouth (VoiceRouteTests.swift:433) checks PhoneVoice in AmikaPhone/Services/PhoneAlwaysListening.swift for startMouth(_ pcm: Data, player: AVAudioPlayer) and mouth.append(pcm); it failed after PhoneVoice was moved onto MouthSpeech.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L338 tool","2e57cfcb:L350 agent","2e57cfcb:L356 agent"],"by":["claude-code"]} -->

## F-apps-22 Art-proof mouth tests judged an extra screenshot taken after the open mouth was seen
ArtProofCheck.wait takes one more look after its condition is met. In run 47284085541 (97f71c06) that extra look fell between syllables on the Watch testE1 and iPhone testD1 and testD2, so each failed with "her mouth never opened while the audio was to play", although the polling looks had seen the vowel layers open. Fixed in e760a70 (pushed [skip ci]): the helper judges the look that saw the mouth open, and takes no extra look after it. Not yet confirmed by a passing run.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L396 tool","2e57cfcb:L400 tool","2e57cfcb:L411 tool","2e57cfcb:L415 agent","2e57cfcb:L420 agent","2e57cfcb:L421 tool"],"by":["claude-code"]} -->

## F-apps-23 DEBUG mouth trace file: the app only appends; the UI test creates the file, so the app adds no new store
AmikaCore's Delete All audit (DeleteAllTests.swift:37, everyStoringCallInTheAppsIsAListedStore) failed on the new DEBUG trace in Shared/AliveAvatar.swift: `Expectation failed: (found.subtracting(known).sorted() → ["Shared/AliveAvatar.swift createFile("]) == []`. Fixed by having MouthTrace only append to a file that already exists (FileHandle(forWritingAtPath:)), and having the ArtProof UI tests create the empty trace file before launch with -AmikaUITestMouthTrace. The check_all run after the fix passed 1480 tests.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L708 tool","2e57cfcb:L732 agent","2e57cfcb:L733 agent","2e57cfcb:L751 tool"],"by":["claude-code"]} -->

## F-apps-24 Art-proof test steps' grep | head -400 dropped the mouth trace lines
In art-proof run 47307288930 (58966305) the test steps piped xcodebuild through `tee` and grep -E ... | head -400 (unverified), so the MOUTH-PROOF verdict lines and MOUTH-TRACE blocks never reached the log; the iPhone D1/D2 failures could not be read from the log. Fixed in 03a6b7b: art-proof.yml has an always() step that prints both logs' MOUTH-PROOF lines and MOUTH-TRACE blocks whole, and test_art_proof.py checks for it.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L879 agent","2e57cfcb:L882 agent","2e57cfcb:L871 tool"],"by":["claude-code"]} -->

## F-apps-25 Blocks passed to addObserver from @MainActor code must be @Sendable (lint_isolation)
The `.github/scripts/test_lint_isolation.py::test_the_repository_passes` check failed with `AmikaPhone/Services/StreamingRelay.swift:262: closure passed to addObserver from @MainActor code is not @Sendable (docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`)`. Fixed by writing `{ @Sendable note in`. Run this test after adding any NotificationCenter observer in app code.

<!-- librarian {"since":"2026-12-04","evidence":["2e57cfcb:L1012 tool","2e57cfcb:L1019 tool","2e57cfcb:L1021 agent"],"by":["claude-code"]} -->

## F-apps-26 Run 47352586384: the Home page moved during the AX5 audit
In run 47352586384 (apple job 145108948920) the Home test reached homeInput at frame y 303.67; the dump after the audit put the page at about y 1625. The Demo Mode banner frame is 0,0,402,234. The only scroll-position code on the Home path is `.defaultScrollAnchor(model.chat.isEmpty ? .center : .bottom)` at AmikaPhone/Views/PhoneViews.swift:186, which is on the chat; no code scrolls Home. Cause not shown.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1031 tool","01e77706:L1053 agent","01e77706:L1054 tool"],"by":["claude-code"]} -->

## F-apps-27 Notifications during iPhone UI tests: which launches book them (static read, not measured)
Under the launch argument `-AmikaUITest` the app asks for no notification permission and schedules nothing: HourlyClipRenderer.attach (AmikaPhone/Services/HourlyClipRenderer.swift), BedtimePhone.plan and planAfterDeleteAll (AmikaPhone/Interaction/HeartRelay.swift) all return early. But ArtProofUITests, DesignUITests, PetUITests and FirstEveningUITests launch without that flag. Those launches book the hourly notifications at launch and on each return to the foreground, plus the repeating bedtime notification, and fetch alerts. FirstEveningUITests answers the permission prompt with Allow. HourlyClipRenderer's willPresent shows hourly notifications as banner, list and sound while the app is open. So a banner could drop over the app at each :00 in later tests. The thread test failed at 16:00:36 UTC, on the hour; the log's batched timestamps do not confirm the timing. Not measured.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1221 agent","01e77706:L1222 tool","01e77706:L1225 tool","01e77706:L1235 tool","01e77706:L1238 tool","01e77706:L1252 tool","01e77706:L1257 tool","01e77706:L1269 tool","01e77706:L1276 tool"],"by":["claude-code"]} -->

## F-apps-28 Run 47352586384: 'Yes, 7 works.' sat 42 pt lower in the failing audit; cause not found
On the thread screen, the screenshot was identical in the passing and failing runs, but in the failing run's audit 'Yes, 7 works.' was at y 451 rather than y 409. So the screen shifted after the screenshot and before the audit, and the contrast was measured on something that moved. No cause found. D-235's shift print is meant to show this on the next run.

<!-- librarian {"since":"2026-12-04","evidence":["01e77706:L1164 agent"],"by":["claude-code"]} -->

## F-apps-29 PhoneHome AX5 element-less clip is in Home's chips (bisect, run 47437996197); Home doesn't drift
Run 47437996197 on 4223b525. The AX5 section bisect (one relaunch per hidden section, text-clipped audit at homeInput) gave issues: none 2, banner 2, header 2, lines 2, actions 1, composer 2, chips 0, approvals 2, sparks 2, helpers 2, journal 2. Every issue: auditType 131072, 'Text of this SwiftUI.AccessibilityNode may be clipped at larger Dynamic Type sizes.', no element. So the clipped text is in the status chips ('Watch not connected', '2 need you'), which sit in a ViewThatFits with both an HStack and a VStack copy. Drift: 10 s at homeInput with the frame unchanged (both iterations), so Home doesn't scroll by itself; the audit does. Same run, also failed on both iterations: Onboarding 'Test Connection' contrast (557 at evidence, 577 at audit, 4 s later) and DynamicType's pairBridgeButton lazy-row race (D-170). apple-watch and bridge green. main not moved.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-apps-30 XCTSkip after a recorded audit failure would mark a failed test as skipped
An attempt to stop Onboarding's walk after an audit failure used throw XCTSkip(...); the agent saw it could mark a failed test as skipped. Replaced with a private AuditFailed error (OnboardingUITests.swift), which stops the test and keeps it failed.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L1997 agent","01e77706:L2007 agent","01e77706:L2008 agent"],"by":["claude-code"]} -->

## F-apps-31 Run 47457820967: 'Yes, 7 works.' measured 6.66:1 yet the element-less-style audit still failed; the Reply field grew dur
Run 47457820967 (on 8ea4dc20), apple job, PhoneWiringUITests.testMarkDoneFromTheThreadScreen: AUDIT [wiring-thread] Contrast failed on label='Yes, 7 works.' type=48 frame (32, 451.7, 338, 44). The agent's AUDIT-MEASURED line gave 6.66:1 (text L=0.108 on L=1.000) for the same element, so the ratio passes 4.5:1 but the audit still failed. AUDIT-EVIDENCE-SHIFT-ALL showed Mark Done, Snooze 1h and Mute Sender each dy=42 after the audit: the empty Reply field grew from one line to about three at AX5. Not measured: whether the growth happens at every text size.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L2198 tool","01e77706:L2202 agent","01e77706:L2209 tool","01e77706:L2266 agent"],"by":["claude-code"]} -->

## F-apps-32 Run 47457820967: Settings at accessibilityXXXL, Pair Bridge reach: iteration 1 failed after 1529 s, iteration 2 passed i
DynamicTypeUITests.testKeyTextsReachableAndNothingClippedAtLargestAccessibilitySize, run 47457820967 (apple job): iteration 1 failed after 1529.112 seconds; iteration 2 passed after 1008.887 seconds. The AUDIT-DT-UNREACHED [Pair] lines show Settings with navs=["Settings"] and the list texts reaching only as far as 'Plain HTTP: only use this on your home W...' (y 857); the Pair Bridge button (accessibilityIdentifier pairBridgeButton, AmikaPhone/Views/PhoneViews.swift) was not reached on the first try. Cause not found. Home AX5 and Onboarding passed in the same run.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L2219 agent","01e77706:L2221 tool","01e77706:L2232 agent","01e77706:L2233 tool","01e77706:L2243 tool","01e77706:L2271 tool"],"by":["claude-code"]} -->

## F-apps-33 lint_isolation rejects beginBackgroundTask closures in @MainActor code that are not @Sendable
`.github/scripts/lint_isolation.py` failed on `AmikaPhone/Services/PhonePocket.swift:101` and `:264` with: closure passed to beginBackgroundTask from @MainActor code is not @Sendable (docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`). Fixed by writing the expiration handler as `{ @Sendable [weak self] in` and hopping to the main actor inside it.

<!-- librarian {"since":"2026-12-05","evidence":["58cc6f4e:L374 tool","58cc6f4e:L377 tool","58cc6f4e:L383 agent","58cc6f4e:L384 tool"],"by":["claude-code"]} -->

## F-apps-35 DynamicType audit at accessibilityXXXL can fail with -902 Invalid target app
Probe run 47522393927: DynamicTypeUITests.swift:142 testKeyTextsAtAccessibilityXXXL failed: 'text-clipped audit could not run at accessibilityXXXL: Error Domain=com.apple.accessibilityAudit Code=-902 "Invalid target app 16275"'. This is not the Safari cause in F-apps-20; the cause is not yet known. Fix in 8a974ba: the test logs whether the app is in front and any system alerts, activates the app, and retries once; a second loss fails the test.

<!-- librarian {"since":"2026-12-05","evidence":["01e77706:L3260 tool"],"by":["claude-code"]} -->

## F-apps-1600 Apple developer documentation pages are JavaScript-rendered; read their JSON instead
Apple's developer.apple.com doc pages are rendered by JavaScript, so a plain fetch returns no text. Read the page's JSON at developer.apple.com/tutorials/data/documentation/<path>.json and flatten its inline content. The research subagent found this and the rules in force (Xcode 26 SDK since 2026-04-28; iOS target 13+ since 2026-09-09).

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L3549 tool","5e21f526:L3550 subagent"],"by":["claude-code"]} -->

## F-apps-1601 Apple help pages need curl -sSL; the DocC JSON form works
Tried: curl without -L on developer.apple.com/help/app-store-connect/reference/app-review-information returned 301 Moved Permanently. What worked: curl -sSL follows to the page. Apple DocC pages (metrickit, xcode crash pages, bundleresources) return their text from developer.apple.com/tutorials/data/documentation/<path>.json.

<!-- librarian {"since":"2026-12-12","evidence":["5e21f526:L4791 tool","5e21f526:L4792 agent","5e21f526:L4763 agent"],"by":["claude-code"]} -->

## F-apps-97200 Lite banner is about 406 pt tall at XXXL on every tab
At accessibility XXXL the Lite banner is about 406 pt tall on every tab. It is recorded in KNOWN_ISSUES; a fix is proposed but not built.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-apps-63900 A SecureField given prompt: Text("") gives the accessibility audit an empty text node
A `SecureField` given `prompt: Text("")` gives the accessibility audit an empty text node. Compile 47668466235 then reported an element-less contrast failure. The fix on phone-memory was to remove the placeholder and name the field with accessibilityLabel (43d42892).
Unsure (self-check): The note states as fact that the empty prompt is what gives the audit an empty text node, but the transcript only calls that a likely cause, and a later run pointed at the hidden field labels instead. The transcript: "most likely the empty placeholder I'd added" (L5566, L5614).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5548 agent","2b5c70e6:L5626 tool","2b5c70e6:L5566 agent","2b5c70e6:L5614 agent"],"by":["claude-code"]} -->

## F-apps-2700 Video clip decode is checked only on the iOS simulator in CI, not on Linux
Shared/ClipVideoDecoder.swift (AVAssetReader, BGRA into AliveClipCache) cannot run on Linux. Linux checks cover only the plain-Swift header reader ClipVideo. On macOS CI, AmikaPhoneTests/ClipVideoDecoderTests.testAnHEVCAlphaClipIsCheckedAndDecodedIntoTheClipCacheWithItsAlpha passed on the iOS simulator in Compile 50432752547 (not skipped). Its CLIP-VIDEO prints do not appear in the job log. watchOS HEVC-alpha decode is not checked; the Watch keeps PNG clips.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5994 agent","f14b39fe:L6002 agent","f14b39fe:L6014 agent"],"by":["claude-code"]} -->
