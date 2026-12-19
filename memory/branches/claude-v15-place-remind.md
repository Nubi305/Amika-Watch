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

## D-3903 Place reminders: places.remind is ask first by default; only watched places are kept, no location history
Decision: places.remind is an AGENT.md tool, default ask first. Home and work are read back for a yes; a named place is always read back and looked up. Off looks nothing up and asks iOS for nothing. Only the places she watches (home, work and named ones) are kept, in a private file out of backups. "Always" location is asked only when the first place reminder is set.
Why: the code comment cites D-009 (no location history). The rest of the reason is not stated in the transcript beyond the brief docs/briefs/place-remind.md.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L663 tool","28e86897:L672 tool","28e86897:L681 tool","28e86897:L1272 agent"],"by":["claude-code"]} -->

## D-3904 place_remind.py: plain assert replaced by an early return (bandit B101)
Decision: _ask in bridge/place_remind.py returns None when a named place has no name, instead of `assert name is not None`.
Why: the bandit step failed with "Issue: [B101:assert_used] Use of assert detected" at bridge/place_remind.py:129:8 (Severity Low), which fails the gate. After the change bandit, the place tests and the vectors check passed.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L833 tool","28e86897:L847 tool","28e86897:L850 agent","28e86897:L852 tool"],"by":["claude-code"]} -->

## D-3905 Place-remind steps 1 and 2 pushed together, with one Compile
Decision: steps 1 and 2 were pushed together and one Compile (50502609450 on 3448c2b) was dispatched once at most one other Compile was active.
Why: step 1 adds action types that the app handles only in step 2, so step 1 pushed alone could not compile the app (the worker's report).

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1187 agent","28e86897:L1202 tool","28e86897:L1206 agent","28e86897:L1223 tool","28e86897:L1272 agent"],"by":["claude-code"]} -->

## F-ci-3900 bandit fails the gate on any plain assert in the Bridge
The bandit step of check_all.sh fails on an assert in bridge code: "Issue: [B101:assert_used] Use of assert detected" at bridge/place_remind.py:129:8. Use an if-check that returns, as the fix did.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L818 tool","28e86897:L833 tool","28e86897:L850 agent"],"by":["claude-code"]} -->

## F-tools-3900 checkpoint takes a summary and --next; --now is refused
node .context-librarian/cli.mjs checkpoint --now ... (unverified) fails with "unknown flag --now for checkpoint; see node .context-librarian/cli.mjs checkpoint --help". Usage is checkpoint [--next STEP]... [--session ID] [--file FILE] [--json] <summary...|->: the summary is the positional words and --next adds a next step.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1244 tool","28e86897:L1250 tool","28e86897:L1253 agent"],"by":["claude-code"]} -->

## F-errands-3900 place-remind step 3 pushed at 836ac67 (take sheets 1 and 4); Compile 50509785699 green
Branch claude/v15-place-remind at 836ac67: step 3 (take sheets 1 and 4) pushed; check_all exited 0; Compile 50509785699 green on apple and core-mac. Take sheets 2 (fix confirmation) and 3 (budget past 20) were proposed but not built. Lead to review and merge claude/v15-place-remind.

<!-- librarian {"since":"2026-12-19","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-3906 Place reminders: take sheet items 1 and 4 built in step 3; items 2 and 3 not built
Decision: Step 3 (836ac67) builds take sheet items 1 (exit hold, stale watches stopped) and 4 (lost watches put back at launch, iOS problem reports said in her lines; local event log still open). Items 2 (GPS grade before speaking an arrival) and 3 (keep nearest 20 watched past the limit) are proposed, not built.
Why: The lead's take sheet (TAKE_SHEETS_2026-12.md section 2) listed six ideas. The worker's note: item 2 needs a `LocationOnce` rework that also affects weather and places; item 3 changes the brief's 'limit said when reached' behaviour, so 'the call is yours'.
Rejected: Building items 2 and 3 in this step.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1299 agent","28e86897:L1301 tool","28e86897:L1325 agent","28e86897:L1450 agent"],"by":["claude-code"]} -->

## D-3907 Leave reminders wait a 3 s exit hold before ringing
Decision: A 'when I leave' place reminder is held for `PlaceReminders.exitHold` (3 s) after she goes out. If she is back inside during the hold, it was GPS jitter at the edge and nothing rings. A held reminder that iOS delays rings at the next launch.
Why: Take sheet item 1 (OwnTracks/Home Assistant style hold-down, one event at a time). The worker set the hold in the engine and updated the leave test to match.
Rejected: Ringing at once on exit, which the earlier leave test expected.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1301 tool","28e86897:L1325 agent","28e86897:L1343 agent","28e86897:L1450 agent"],"by":["claude-code"]} -->

## F-build-3902 Full gate on place-remind step 3 exited 0 in one clean run
`bash .github/scripts/check_all.sh` on `claude/v15-place-remind` at 836ac67 exited 0: Swift 3,724 tests in 671 suites passed after 201.178 s with 1 known issue. Compile 50509785699 (apple and core-mac) green afterwards.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1403 tool","28e86897:L1414 tool","28e86897:L1426 tool","28e86897:L1432 tool"],"by":["claude-code"]} -->

## F-place-remind-3900 PlaceFire had no public initializer, so the app target could not build it
The app `AmikaPhone/Services/PhonePlaceReminders.swift` could not construct `PlaceFire` from AmikaCore because it had no public init. Fix: `public init(id: String, title: String, body: String)` added to `PlaceFire` in `AmikaCore/Sources/AmikaCore/PlaceReminders.swift`; the 100 place and Delete All tests passed after it.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1364 tool","28e86897:L1370 agent","28e86897:L1371 agent","28e86897:L1372 tool"],"by":["claude-code"]} -->

## D-3908 Place reminders: a timed ask is read and said as one reminder or the other
Decision: a place ask with a time ('at 5', 'tomorrow', 'on Friday', 'in 20 minutes') is read in both ports (with_time). The time is searched over the whole sentence and stripped from the place name, so it is not dropped. Her line says one reminder is one or the other.
Why: the lead's review-53 MUST: "remind me to call Jo at 5 when I get home" drops the time: keep both or ask.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1471 tool","28e86897:L1502 tool","28e86897:L1510 tool","28e86897:L1550 tool","28e86897:L1647 agent"],"by":["claude-code"]} -->

## D-3909 Place reminders: engine arms the book first, rolls back a refused arming, and a failed set says only the problem
Decision: PlaceReminders.set writes the book before arming the watch and rolls back if iOS refuses. fail() clears the note: nothing was set, so only the problem is said. Monitor identifiers() is used to stop leftover watches so they do not count toward the limit of 20.
Why: the failing test output "everyPermissionState() recorded an issue ... Expectation failed: (r.takeNote() → \"Precise Location is on for Amika only for now...\")" led to clearing the note in fail (L1625, L1632). The lead's review-53 MUSTs asked for the permission states, the arming race and orphan cleanup.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1574 tool","28e86897:L1585 tool","28e86897:L1625 tool","28e86897:L1632 agent","28e86897:L1638 agent"],"by":["claude-code"]} -->

## D-3910 Reduced-accuracy default kept; Precise asked only for place reminders, for now
review-53 MUST 1: NSLocationDefaultAccuracyReduced stays true app-wide. Weather and places nearby need only ~1 km (the Open-Meteo rounding in NSLocationWhenInUseUsageDescription). A place reminder asks iOS's temporary full accuracy (purpose key PlaceReminders in NSLocationTemporaryUsageDescriptionDictionary) and says once, after her okay, where to keep Precise on in Settings (PlaceProblem.preciseForNow). Always: asked at the first place reminder from notDetermined, or once as the When-In-Use upgrade (PlaceBook.alwaysAsked).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3911 "Always" is asked at the first place reminder when iOS has never asked (notDetermined); if they…
Decision: "Always" is asked at the first place reminder when iOS has never asked (notDetermined); if they gave While Using, Amika asks once ever for the upgrade (PlaceBook.alwaysAsked). The wait for the answer ends on the answer or when the app is active again after the prompt; if iOS shows no prompt, it stops after 3 s.
Why: review-53 MUST 1 on the Always and Precise Location handling.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1882 agent","28e86897:L1919 agent"],"by":["claude-code"]} -->

## D-3912 Turning places.remind off (from Settings, at launch, or on any late event) stops every watch iOS…
Decision: turning `places.remind` off (from Settings, at launch, or on any late event) stops every watch iOS holds for the app and drops the reminders; home and work are kept. While it is off the app never opens iOS's place monitor. PRIVACY.md says so, and tests check the code and the PRIVACY.md wording.
Why: review-53 MUST 4 (turning the setting off had to stop watches).
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1791 agent","28e86897:L1919 agent"],"by":["claude-code"]} -->

## F-ci-3901 python3 .github/scripts/lintisolation.py failed on…
`python3 .github/scripts/lint_isolation.py` failed on AmikaPhone/Services/PhonePlaceReminders.swift:131 and :134 with: `closure passed to addObserver from @MainActor code is not @Sendable (docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`)`. Fixed by writing the observer as { @Sendable _ in Task { @MainActor [weak self] in ... } } (unverified) instead of MainActor.assumeIsolated; the lint then printed `Framework callbacks in @MainActor code: all @Sendable or reviewed`.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1811 tool","28e86897:L1815 agent","28e86897:L1817 tool"],"by":["claude-code"]} -->

## F-phone-3900 A temporary full-accuracy request (requestTemporaryFullAccuracyAuthorization (unverified)) needs…
A temporary full-accuracy request (requestTemporaryFullAccuracyAuthorization (unverified)) needs `NSLocationTemporaryUsageDescriptionDictionary` in AmikaPhone/Info.plist with a `PlaceReminders` purpose string; AmikaPhone/Info.plist now has it (added after NSLocationDefaultAccuracyReduced). `plutil`/plistlib parse and `.github/scripts/lint_plists.py` pass. The real Precise prompt is not measured.

<!-- librarian {"since":"2026-12-19","evidence":["28e86897:L1769 agent","28e86897:L1771 tool"],"by":["claude-code"]} -->
