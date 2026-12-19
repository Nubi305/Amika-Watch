---
title: Notes from branch claude/v15-ways-in
type: branch-notes
branch: claude/v15-ways-in
---
# Notes from branch `claude/v15-ways-in`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2424 Siri-filled intent values are read again by the hands' grammar before any turn
Decision: IntentDoor's plan reads every value Siri fills (add reminder, set timer, ask, list add) again with the hands' own grammar before any turn runs (perform() runs it each time).
Why: Siri fills these values from what was said, so every value is treated as a guess until it is read again.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L232 agent","93275b4f:L308 agent"],"by":["claude-code"]} -->

## D-2425 A wrist errand's recording goes to the iPhone as a file, and the Watch keeps it until the iPhone has it
Decision: the Watch records the errand as a 16 kHz mono 16-bit WAV, keeps it in ErrandOutbox on disk until the iPhone has it, and sends it with WatchConnectivity transferFile. The iPhone reads it into memory, deletes the file at once, and runs it through the one door as a Watch turn.
Why: the code comment says transferFile is queued by the system and delivered when the iPhone is back, and it wakes the iPhone app in the background, so the errand survives the iPhone being away.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L268 agent","93275b4f:L582 agent","93275b4f:L765 agent"],"by":["claude-code"]} -->

## F-build-2401 Swift 6 strict concurrency rejects a static closure property in a new test file
Tried: static let card: (CareNotice) -> CrisisCard? = { CrisisCard.forReply($0, settings: AmikaSettings(), region: "US") } (unverified) in AmikaCore/Tests/AmikaCoreTests/SiriToolsTests.swift. Error from `swift build --build-tests` on Linux: error: static property 'card' is not concurrency-safe because non-'Sendable' type '(CareNotice) -> CrisisCard?' may have shared mutable state [#MutableGlobalVariable] (unverified). Worked: static func card(_ care: CareNotice) -> CrisisCard? { ... } (unverified) (L377), and the build then completed (L638).

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L371 tool","93275b4f:L377 agent","93275b4f:L638 tool"],"by":["claude-code"]} -->

## D-2426 Wrist errands write audio to disk only behind an off-by-default Watch switch
ways-in step 2: a wrist errand is recorded to a WAV in the Watch's Caches, sent with WCSession.transferFile, moved to the iPhone's Caches in the delegate, read into memory and deleted at once; the Watch deletes its copy when the result comes; Delete All wipes both folders. Errands are off until the person taps Turn On Errands on the Watch (line: 'Errands keep your recording on this Watch until your iPhone has it, then delete it.'). PRIVACY.md now states the exception. Rejected: streaming audio by sendMessageData only (no offline wait, which the brief asks for). Needs the person's yes (reported to the lead).
Why: PRIVACY.md promised voice audio is never written to disk; transferFile needs a file, and offline waiting needs it kept

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-2427 Places are not an IndexedEntity yet: waits on place-remind
ways-in step 1 made reminders an IndexedEntity (ReminderEntity, Spotlight, appEntityIdentifier on the detail screen) but not places. When place-remind lands saved places, a PlaceEntity can follow the ReminderEntity pattern in AmikaPhone/Intents/SiriToolIntents.swift.
Why: No saved places exist; place-remind owns home and work, and storing found places would break its no-location-history pro

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-2428 The Errand control gets its own OpenIntent target, ErrandPlace
Decision: StartErrandIntent uses its own AppEnum `ErrandPlace` (case `.errand`), not AmikaPlace shared with TalkToAmikaIntent.
Why: App Intents refused two OpenIntent targets with the same AmikaPlace ("OpenIntent targets should be unique", Compile 50500198371).
Rejected: Not stated.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1164 tool","93275b4f:L1175 agent"],"by":["claude-code"]} -->

## F-build-2402 App Intents: two open-app intents cannot share one AppEnum target; a timer range must be a literal
Compile 50500198371 failed on the Watch build with "OpenIntent targets should be unique, but these all have 'AmikaPlace' as their target: StartErrandIntent, TalkToAmikaIntent", and on the iPhone build with "expect a compile-time constant literal" at AmikaPhone/Intents/SiriToolIntents.swift:56:32. Fixed by giving StartErrandIntent its own AppEnum `ErrandPlace` (case `.errand`) in AmikaWatch/Interaction/TalkIntent.swift, and writing the Set a Timer range as a literal that a test checks against the door (commit 47d67a3; Compile 50504612318 built).

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1159 tool","93275b4f:L1164 tool","93275b4f:L1179 tool","93275b4f:L1184 agent"],"by":["claude-code"]} -->

## F-ci-2411 The Compile probe runs only the iPhone UI tests; Watch UI tests run in ci.yml's apple-watch job
Compile's probe (the last line of docs/compile/REQUEST.md) runs AmikaPhoneUITests names only. The Watch's UI tests (AmikaWatchUITests/ErrandWatchUITests.swift, four tests) compile in the Compile but run only in ci.yml's apple-watch job, so they stay unrun until that job runs.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1120 agent","93275b4f:L1632 agent"],"by":["claude-code"]} -->

## F-intent-2401 Simulator Siri intents answer the unscreened line; the flagged path still works
In the iPhone simulator, Siri tool intents that are not flagged answer "I've opened Amika. Your words are in her chat." (open=amika://chat), because the model screen returns unknown and the door opens Chat. A flagged reminder gets the fixed 988 crisis reply and opens the crisis card (Compile 50504612318, 50515455437). A real iPhone is not measured.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1276 tool","93275b4f:L1599 agent"],"by":["claude-code"]} -->

## F-tests-2403 Memory is not a tab in the iPhone app; UI tests reach it from Home's memoryButton sheet or Settings
A UI test that taps tabBars.buttons["Memory"] (unverified) fails with "Failed to tap \"Memory\" Button: No matches found" (Compile 50504612318). Memory opens from Home's `memoryButton` (MemoryHomeRow, a sheet) or Settings > Privacy & Data (`memorySettingsRow`). A Section identifier replaces each row's own identifier, so the reminders Section must not carry one.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1276 tool","93275b4f:L1296 tool","93275b4f:L1305 tool","93275b4f:L1335 agent","93275b4f:L1543 agent"],"by":["claude-code"]} -->

## F-tests-2404 art pose timing test is a wall-clock ratio and fails under gate load
art/test_layers_pose.py::test_pose_timing_leaves_out_the_preview_renders failed in gate 3 with "AssertionError: {False: 0.043, True: 0.055}" and "assert 0.055 < (0.043 * 1.25)". It passed alone (1 passed in 32.73s) and the whole art step passed on rerun (291 passed in 349.11s). Load-sensitive; not caused by the change under test.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1408 agent","93275b4f:L1417 tool","93275b4f:L1424 tool"],"by":["claude-code"]} -->

## F-tests-2405 Source audits fail on a new unlisted storing call or an acquire with a trailing closure
DeleteAllTests' everyStoringCallInTheAppsIsAListedStore fails when a new file store is not in DeleteAll.knownStoringCalls ("AmikaPhone/Services/PhoneWristErrands.swift FileManager.default.urls(for:"). WatchRealSourceTests' everyAcquireNamesItsCallback fails on acquire(.talk) { ... } (unverified): a trailing closure after acquire(holder) binds to `then:`, so it must be `done:`. Both were caught by the gate (exit 1), fixed in b428431.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1057 tool","93275b4f:L1080 agent","93275b4f:L1081 agent","93275b4f:L1086 agent"],"by":["claude-code"]} -->

## F-tools-2404 A wildcard rm after cd is refused by the safety check
`rm -f ways-in-screens/*` (after a cd) was denied: "Dangerous rm operation detected: 'ways-in-screens/*'". The check cannot follow the cd, and it says only a person can approve. Working fix: copy the files into a new folder (ways-in-screens-final) and leave the old one.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1609 tool","93275b4f:L1613 agent"],"by":["claude-code"]} -->
