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
