---
title: Features
type: findings
---
# Features

## F-listening-01 Always listening: what watchOS/iOS allow (researched 2026-12-02)
Watch: WKBackgroundModes audio + AVAudioSession record/playAndRecord keeps recording in the background, but it must be started by a user tap in the foreground and cannot resume by itself after a call/Siri interruption (Apple engineer, developer.apple.com/forums/thread/750432, 751866). No documented time cap. Speech framework (SFSpeechRecognizer, SpeechAnalyzer) is NOT on watchOS (docs + WWDC25 session 277). SoundAnalysis with a custom Core ML model exists on watchOS 6+; background use undocumented. HKWorkoutSession keeps the app alive but mic use under it is undocumented; costs a logged workout + HR sensors. iPhone: audio background mode + active session = indefinite recording if activated in the foreground (DTS, forums/thread/826462); orange mic indicator; no GPU in background; on-device speech limits do not apply (WWDC19 256), background speech recognition undocumented. Free Apple ID: Background Modes and HealthKit allowed, Siri capability NOT (Apple's supported-capabilities tables). Porcupine/ONNX Runtime/sherpa-onnx: no watchOS. Battery cost: no published measurement (not measured).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-hourly-01 watchOS: no custom notification sounds; Time Sensitive is paid-only; charging is the only off-wrist sign
Spike 2026-12-02 (docs/HOURLY.md, sources there). UNNotificationSound(named:) is not available on watchOS (Frameworks Engineer: 'not currently'), so a Watch notification at :00 gives only the system tap+chime and text; Amika speaks on the Watch when the user taps it (pre-rendered clip). iPhone notifications mirrored to the Watch play the default sound there. Time Sensitive Notifications capability: paid programs only. No public real-time wrist detection; WKInterfaceDevice.batteryState (charging/full) is the proxy, needs isBatteryMonitoringEnabled. Background refresh: a few seconds, ~4/hour only with a complication on the active face, no speaker audio. Smart-alarm extended runtime session: foreground-armed, one at a time, alarm UI: rejected for hourly. Watch-scheduled local notifications are Watch-only (not routed to an unlocked iPhone).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-crisis-01 Crisis backstop and guard gaps (review of 30a2801)
The phrase backstop misses curly apostrophes and many explicit statements; a slow reply judgement switched guard screening off for 30 s; Lite replies (Mac asleep) had no screening; the medical-note change dropped the spec's 'not a medical professional' instruction to her. Pinned guard 8B Q4_K_M is 5.1 GB; its memory and speed on the user's Mac are not measured. Source: docs/reviews/v15-crisis.md. Answer: D-60.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-heart-01 Heart B5 holds with a steady clock; clock set-back gaps
heart-b 86a9451 merged into the lead. Event-sequence probe (exhaustive depth 5/7 plus 60-150k random runs, 4 time zones): 0 sends with Health Context off, 0 double check-ins with a steady clock. A Watch clock set back 30-60 s inside the wait can still show two (Moments.swift:238 compares wall times; MomentsWatch.swift:172 can move the ledger backwards). Source: docs/reviews/v15-heart-r6.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-journal-01 Journal grounding still keeps recombined count facts
At story-b a632117, grounded() dropped all 15 r2 sentences but kept about 49 of 152 invented sentences built by recombining the Bridge's own count facts (negation/number moved inside the digest fact, clauses from two facts chained, a quote attributed to Amika or continued); 16 of 30 true sentences were dropped. Source: docs/reviews/v15-story-r3.md.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-mail-01 Instruction regex misses 18 of 25 rewrites
bridge/sanitize.py looks_like_instructions (regex) missed 18 of 25 rewrites of an injection mail (Cyrillic letter, leet, accents, spaced letters, French, Spanish, plain rephrasings). With an obedient model a one-Cyrillic-letter subject became NEEDS_REPLY high, was spoken in her summary, and 'YES' was offered as the reply; nothing was sent. Source: docs/reviews/v15-bridge-ops.md B2. Answer: D-59 (fold text before matching; unknown senders' subjects never read aloud, no suggested reply).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->
