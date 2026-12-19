---
title: Notes from branch claude/v15-place-remind
type: branch-notes
branch: claude/v15-place-remind
---
# Notes from branch `claude/v15-place-remind`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-3900 Place reminders are watched on the iPhone; Shortcuts automation is the fallback
Decision: place reminders are watched on the iPhone only. CLMonitor watches up to 20 circles, each at least 150 m, for home, work or the one place named. When region monitoring is unreliable, a Shortcuts personal automation ("When I Arrive" or "When I Leave") at that place runs Amika's "I'm Here" action, which rings the same reminders.
Why: the brief needs the reminder to still work when region monitoring is unreliable.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L33 tool","28e86897:L342 agent","28e86897:L587 agent","28e86897:L602 agent"],"by":["claude-code"]} -->

## D-3901 places.remind is an AGENT.md tool, default ask first
Decision: `places.remind` is an AGENT.md tool with the values off, ask first and on, default ask first. Off asks iOS for nothing.
Why: not stated in the transcript beyond the brief's tool list.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L357 agent","28e86897:L388 agent"],"by":["claude-code"]} -->

## D-3902 Unknown place words are refused before the talk-word check
Decision: an unknown place word such as "her place" is refused as not-a-place before the talk-word check.
Why: the vectors read "remind me to drop the keys when I get to her place" as no answer (null) instead of refusing it, so the order was changed (L303, L307).

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L301 agent","28e86897:L303 tool","28e86897:L307 agent","28e86897:L309 tool"],"by":["claude-code"]} -->

## F-build-3900 A main-actor static constant cannot be read from nonisolated code in AmikaCore
Tried: `public static let regionLimit = 20` in AmikaCore/Sources/AmikaCore/PlaceReminders.swift, read from nonisolated code. Error: "main actor-isolated static property 'regionLimit' can not be referenced from a nonisolated context" (PlaceReminders.swift:48). Worked: `public nonisolated static let` on regionLimit, minimumRadius, whyAlways and shortcutsHelp; the build then passed.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L368 tool","28e86897:L373 agent"],"by":["claude-code"]} -->

## F-build-3901 BrainChoice has no default value
Tried: `BrainChoice.default` in HandsPlaceRemindTests.swift. The grep found only `public struct BrainChoice` (Sources/AmikaCore/BrainChoice.swift:421) and no static default. Worked: construct `BrainChoice(brain: .mac, reason: .setToMac)` explicitly, as BrainChoiceTests does.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L400 agent","28e86897:L404 tool","28e86897:L407 agent","28e86897:L412 agent"],"by":["claude-code"]} -->

## F-tests-3900 Swift Testing on Linux: no await or actor reads inside #expect, no mutating call inside #require
Tried: Swift tests in HandsPlaceRemindTests.swift with `await` inside #expect(...) (unverified), actor properties read inside `#expect`, and try #require(wait.answer(...)) (unverified)-style mutating calls. Errors: "error: 'await' in an autoclosure that does not support concurrency", "error: actor-isolated property 'calls' can not be referenced from the main actor", "error: cannot use mutating member on immutable value: '$0' is immutable". Worked: assign each value to a `let` first, then assert on the local; the 29 PlaceRemind tests then passed (swift test --filter PlaceRemind (unverified)).

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L413 tool","28e86897:L430 tool","28e86897:L437 tool","28e86897:L441 tool","28e86897:L446 agent","28e86897:L462 tool"],"by":["claude-code"]} -->

## F-tests-3901 PhoneHands.swift lines are pinned as text by four AmikaCore tests; changing them fails swift test
HandsRound4Tests, HandsRound6Tests, HandsMeansCareTests and RouteMirrorTests (theAppTakesTheSameStepsInTheSameOrder) read AmikaPhone/Services/PhoneHands.swift and expect exact lines: turnBegins(), the onFlagged hook, the end of the Hands.reply call in line(). place-remind step 2 changed all three and the gate's swift test failed on them (5 issues); the pins were updated to the new lines. HandsPlaceRemindTests.theAppIsWiredToTheEngine pins the place wiring the same way. The RouteMirror (AmikaPhoneTurnKit) does not model the place wait (PlaceRemindWait).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->
