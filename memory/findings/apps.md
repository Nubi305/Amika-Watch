---
title: Apps
type: findings
---
# Apps

## F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
Watch: WKBackgroundModes audio + AVAudioSession record/playAndRecord keeps recording in the background, but it must be started by a user tap in the foreground and cannot resume by itself after a call/Siri interruption (Apple engineer, developer.apple.com/forums/thread/750432, 751866). No documented time cap. Speech framework (SFSpeechRecognizer, SpeechAnalyzer) is NOT on watchOS (docs + WWDC25 session 277). SoundAnalysis with a custom Core ML model exists on watchOS 6+; background use undocumented. HKWorkoutSession keeps the app alive but mic use under it is undocumented; costs a logged workout + HR sensors. iPhone: audio background mode + active session = indefinite recording if activated in the foreground (DTS, forums/thread/826462); orange mic indicator; no GPU in background; on-device speech limits do not apply (WWDC19 256), background speech recognition undocumented. Free Apple ID: Background Modes and HealthKit allowed, Siri capability NOT (Apple's supported-capabilities tables). Porcupine/ONNX Runtime/sherpa-onnx: no watchOS. Battery cost: no published measurement (not measured).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
Spike 2026-12-02 (docs/HOURLY.md, sources there). UNNotificationSound(named:) is not available on watchOS (Frameworks Engineer: 'not currently'), so a Watch notification at :00 gives only the system tap+chime and text; Amika speaks on the Watch when the user taps it (pre-rendered clip). iPhone notifications mirrored to the Watch play the default sound there. Time Sensitive Notifications capability: paid programs only. No public real-time wrist detection; WKInterfaceDevice.batteryState (charging/full) is the proxy, needs isBatteryMonitoringEnabled. Background refresh: a few seconds, ~4/hour only with a complication on the active face, no speaker audio. Smart-alarm extended runtime session: foreground-armed, one at a time, alarm UI: rejected for hourly. Watch-scheduled local notifications are Watch-only (not routed to an unlocked iPhone).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
heart-b 86a9451 merged into the lead. Event-sequence probe (exhaustive depth 5/7 plus 60-150k random runs, 4 time zones): 0 sends with Health Context off, 0 double check-ins with a steady clock. A Watch clock set back 30-60 s inside the wait can still show two (Moments.swift:238 compares wall times; MomentsWatch.swift:172 can move the ledger backwards). Source: docs/reviews/v15-heart-r6.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent","person"]} -->

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-demo-01 The thread screen's reply path skipped the Demo Mode check
Finding: PhoneWiring.sendReply (used by the thread screen) did not check for Demo threads, while PhoneModel.sendReply did. A reply typed on a Demo thread went to the Bridge client and showed a Bridge error. Found by the new DigestReplyUITests flow; fixed by the AmikaCore ReplyOutcome.demo rule (commit 8305fff). The macOS run that confirms the fix is pending (run 46996286665).

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["b6347fd5:L1113 agent","b6347fd5:L1116 agent","b6347fd5:L1195 agent"],"by":["claude-code"]} -->
