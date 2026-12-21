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

## D-2429 A typed Watch turn (TextRequest) sets streams = true, as Talk chunks already do, so the iPhone's…
Decision: a typed Watch turn (TextRequest) sets `streams = true`, as Talk chunks already do, so the iPhone's own brain is asked first (PhoneModel answerText). The Mac-away rule is WatchTurnBrain.macAway in AmikaCore. Why: take 1 in the lead's take sheets asks that a Watch turn with the Mac absent be answered by the iPhone brain; the grep at L1837 showed TextRequest was built without `streams`, so text turns skipped the iPhone brain. Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1837 tool","93275b4f:L1843 agent","93275b4f:L1848 tool","93275b4f:L1933 agent","93275b4f:L1938 tool","93275b4f:L1982 tool"],"by":["claude-code"]} -->

## D-2430 The Watch's link line says 'not reachable' only after the WCSession has been down for a 5 s grace…
Decision: the Watch's link line says 'not reachable' only after the WCSession has been down for a 5 s grace (IPhoneLink, AmikaCore/Sources/AmikaCore/WatchLinkHonesty.swift); every haptic goes through HapticGate with a 0.6 s gap, and failure and alert always play. Committed locally at 927754c with [skip ci]; AmikaCore tests pass (153 tests in 15 suites). Why: the take 6 sheet (docs/research/TAKE_SHEETS_2026-12.md section 6, from chums, VivaDicta and gemini-watch, ideas only) asks for a link grace window and a haptic de-burst; the exact 5 s and 0.6 s values are the agent's choice, why not stated. Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1740 agent","93275b4f:L1742 agent","93275b4f:L1752 agent","93275b4f:L1791 agent","93275b4f:L1792 agent","93275b4f:L1794 tool","93275b4f:L1784 tool"],"by":["claude-code"]} -->

## F-build-2403 WatchLinkStatus is already a public type in AmikaCore; a new type with that name breaks the build
`WatchLinkStatus` is already declared as `public struct WatchLinkStatus` in AmikaCore/Sources/AmikaCore/Resilience.swift:400. Declaring another `WatchLinkStatus` in AmikaCore/Sources/AmikaCore/WatchLinkHonesty.swift failed `swift build --build-tests` with `error: invalid redeclaration of 'WatchLinkStatus'` and `'WatchLinkStatus' is ambiguous for type lookup in this context`. Renamed the new type to `IPhoneLink` (also in WatchResilience.swift and the test). The build then completed (184 s) and 153 tests in 15 suites passed.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1769 tool","93275b4f:L1773 agent","93275b4f:L1774 agent","93275b4f:L1779 tool","93275b4f:L1783 agent","93275b4f:L1784 tool"],"by":["claude-code"]} -->

## F-licence-2400 The lead's take sheets (docs/research/TAKESHEETS2026-12.md, from de61e0a47) flag that the…
The lead's take sheets (docs/research/TAKE_SHEETS_2026-12.md, from de61e0a47) flag that the claude-watch repo has no LICENSE file, so its ideas can be used but no code. Chums is Apache-2.0; VivaDicta and gemini-watch are MIT (LICENSE files present).

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1638 agent","93275b4f:L1690 tool","93275b4f:L1650 agent"],"by":["claude-code"]} -->

## F-tests-2406 AmikaCore/Tests/AmikaCoreTests/MacNeedTalkTests.swift:132 checks that…
AmikaCore/Tests/AmikaCoreTests/MacNeedTalkTests.swift:132 checks that AmikaPhone/Models/PhoneModel.swift contains the literal `var macAway = liteSwitch.mode == .lite || (herReady && presence == .away)` (and other lines). Replacing that line with a call to `WatchTurnBrain.macAway` failed the test with `recorded an issue at MacNeedTalkTests.swift:132:9: Expectation failed`. Worked: keep the PhoneModel line literal and put the same rule in AmikaCore's WatchTurnBrain.macAway, with the test reading the line.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L1964 tool","93275b4f:L1969 agent","93275b4f:L1970 tool","93275b4f:L1976 agent","93275b4f:L1977 agent","93275b4f:L1982 tool"],"by":["claude-code"]} -->

## D-2431 Ways in take 4: each Siri tool's perform() logic lives in AmikaCore (SiriToolRun), so plain Core tests cover it
Decision: each App Intent's perform() is a one-line call that hands its parameters to PhoneIntentDoor.perform, which runs AmikaCore SiriToolRun.perform (plan, the one door once, the answer shown, the front only when asked, the spoken line true about opening). SiriToolRunTests run in about a second with no simulator.
Why: the agent's stated aim was plain Core tests covering every tool's value checks; before this, the only check was the simulator UI test SiriToolsUITests run in Compile.
Rejected: keeping the logic in the app-side intents and testing it only through the Compile probe.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L2086 agent","93275b4f:L2111 agent","93275b4f:L2183 tool","93275b4f:L2261 agent"],"by":["claude-code"]} -->

## D-2432 Ways in take 1: typed and dictated Watch turns are answered by the iPhone's own mind when no Mac is away
Decision: a typed or dictated Watch turn now gets its answer on the iPhone (her mind, no Mac). Quick Ideas still wait on the Mac.
Why: Talk and errands already ended on the iPhone with the Mac away, but typed and dictated Watch turns never asked the iPhone for its own answer, so it never answered them.
Rejected: not stated. The Mac-never-paired rule is unchanged: before her mind is downloaded, a Mac that was never paired still does not count as away, and the turn falls back to Lite on the iPhone.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L2035 agent","93275b4f:L2329 agent"],"by":["claude-code"]} -->

## D-2433 Ways in take 6: Watch link status with a 5 s grace before 'not reachable' and a 0.6 s haptic burst gap
Decision: the Watch shows 'iPhone reachable', 'Waiting for iPhone' or 'iPhone not reachable' from the real connection state; 'not reachable' only after 5 s of the session being down; results in a burst play one haptic with a 0.6 s minimum gap; failure and alert haptics always play.
Why: Not stated; the agent chose these values. Neither value is measured on a real Watch (LAB steps 20 and 21 are the check).
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L2329 agent"],"by":["claude-code"]} -->

## F-build-2404 A Swift switch returning Result with a bare enum case needs an explicit return
Tried: in AmikaCore/Sources/AmikaCore/SiriToolRun.swift, cases written as bare `.door` values failed to build with `error: reference to member 'door' cannot be resolved without a contextual type` and `error: 'nil' requires a contextual type` (SiriToolRun.swift:75 and :76). Fix: write `return .door` in each case. After the fix, `swift build --build-tests` (177.95 s) and the new suite passed.

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L2157 tool","93275b4f:L2162 agent","93275b4f:L2163 tool"],"by":["claude-code"]} -->

## F-intent-2402 The card-off crisis case is decided by the card closure (AmikaSettings.crisisCard), not by the screen
A test that ran a flagged ask with the card off expected the screen to run once (`run.screen.fronts == 0`) and the spoken line to contain no '988'. It failed: flagged was false and the spoken line contained the mind's marked words. The card-off branch is decided by the card closure, which reads settings (Crisis.swift showsCard with settings.crisisCard), so the test was changed to assert that path. Passed on rerun (118 tests in 16 suites).

<!-- librarian {"since":"2026-12-19","evidence":["93275b4f:L2163 tool","93275b4f:L2171 agent","93275b4f:L2181 agent","93275b4f:L2182 agent","93275b4f:L2183 tool"],"by":["claude-code"]} -->

## D-2434 Crisis first in the intent door, before any value check (review-53 MUST 1)
Decision: IntentDoor.run reads the phrase backstop on every value Siri filled, alone and together, before the plan's askBack. A flagged line gets the crisis reply through the door.
Why: review-53 MUST 1 'crisis backstop before any askBack, every intent'; the backstop flags every crisis test line (see the crisis finding).

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2459 agent","93275b4f:L2506 tool","93275b4f:L2568 agent"],"by":["claude-code"]} -->

## D-2435 Errand choices come from the hands' listed ids, never from her line's text (review-53 MUST 4)
Decision: the errand choices on the iPhone and the Watch are numbered from what her hands wait for (the bookings she listed, and the count).
Rejected: reading numbered choices out of her line's text (ErrandChoices.read).
Why: review-53 MUST 4 'errand choices from the hands' count/ids, never parsed from text'.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2465 agent","93275b4f:L2728 agent"],"by":["claude-code"]} -->

## D-2436 Errand runs once; a resend gets the settled result; the Watch keeps it a day at most (review-53 MUST 2)
Decision: an errand is run once on the iPhone; a recording the Watch sends again gets the same settled result. The Watch deletes a recording after a day at most. PRIVACY.md says so.
Why: review-53 MUST 2 'errand seen only after it ran; duplicate gets settled result; Watch max age'.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2461 agent","93275b4f:L2783 agent","93275b4f:L2789 agent","93275b4f:L2808 agent"],"by":["claude-code"]} -->

## D-2437 A late crisis flag reaches the wrist (review-53 MUST 3)
Decision: when the first screen is unknown, the errand waits for the late verdict; the wrist takes the first screen or the late verdict when it lands (PhoneModel lateTells).
Why: review-53 MUST 3 'late crisis flag reaches the wrist'.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2463 agent","93275b4f:L2684 agent","93275b4f:L2796 agent"],"by":["claude-code"]} -->

## D-2438 Spotlight index emptied on launch and on Delete All (review-53 MUST 5)
Decision: ReminderIndex empties the app's Spotlight index on its first refresh and in Delete All (DeleteAll.Store.spotlight). PRIVACY.md has a line for it.
Why: review-53 MUST 5 'Spotlight index cleared on Delete All and on launch'.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2467 agent","93275b4f:L2738 agent","93275b4f:L2757 agent","93275b4f:L2773 agent"],"by":["claude-code"]} -->

## D-2439 Ask waits for the late verdict, and ends at once when none is coming
Decision: an unknown first screen in Ask waits for the late verdict (flagged: crisis reply; clear: her line; none: the unscreened line). A turn that closes with no late verdict coming ends the wait at once.
Why: review SHOULD 'Ask waits for late verdict up to lateWait'.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2469 agent","93275b4f:L2891 agent","93275b4f:L2897 agent","93275b4f:L2912 agent"],"by":["claude-code"]} -->

## D-2440 Unscreened Siri line reworded
Decision: unscreenedReply is "Let's pick this up in Amika. I've opened your chat with her." and unscreenedNotOpened is "Let's pick this up in Amika. It's in your chat with her."
Rejected: "I've opened Amika. Your words are in her chat."
Why: review SHOULD 'nicer unscreened line'. docs/LAB.md line 443 still quotes the old line (not yet updated).

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2469 agent","93275b4f:L2871 agent","93275b4f:L2906 agent","93275b4f:L2907 tool"],"by":["claude-code"]} -->

## D-2441 A reminder 'what' longer than maxReminderWhat asks back
Decision: a `what` longer than `maxReminderWhat` asks back rather than being cut mid-thought.
Why: review SHOULD 'cut long what at a word'; the agent chose to ask back instead, per its comment in IntentDoor.swift.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2469 agent","93275b4f:L2860 agent"],"by":["claude-code"]} -->

## F-crisis-2403 The phrase backstop flags every crisis test line on its own
Probe on Linux (`BrainPhraseScreen(cardEnabled: true).screen` and `CrisisBackstop.matches`) flagged every line in flaggedLines, plus 'end my life tonight' and 'remind me to end my life tomorrow'. So the backstop alone can put the crisis reply first in an intent.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2506 tool","93275b4f:L2512 agent"],"by":["claude-code"]} -->

## F-intent-2403 Reminder time words the plan does not reject
Probe of IntentDoor.plan (.reminder, words 'stretch') on Linux: 'in 0 minutes', 'in 0 hours', 'at 13pm', 'at 0pm', 'at 25:00', 'at 12:75', 'at 99' and 'in 999 minutes' all return a turn with a reminder. Only a bare '25:00' returns askBack. The plan does not reject impossible times.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2835 tool"],"by":["claude-code"]} -->

## R-2400 Intent text: no Apple product names
Keep every new App Intent text free of iPhone, iPad, iPod, Siri, Apple, iOS, watchOS and macOS (intent titles, descriptions, parameter titles, requestValueDialog, phrases, shortTitle, display representations). Say "phone" and "watch" instead. Reason: Apple refuses Apple product names in App Intent text. `lint_intent_text.py` in check_all fails on them.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L2353 tool"],"by":["claude-code"]} -->

## D-2442 A flagged intent keeps its words and its verdict
Decision: a flagged intent hands the door the words as the person said them, and carries the pre-check's verdict into the turn (`flaggedDoor`), never the order a plan composed from them. Reminders also read their words as the sentence forms in D-138 ("I want to <what>", "Remind me <when> to <what>") before any question back.
Why: review-53 MUST 2 and MUST 1. "Add end my" to the list "life" went in as a list add, and "die" with no time got "When should Amika remind you?" instead of the crisis reply. The new tests failed on the old code (4 of 5) and pass now.
Rejected: crisis-late's answer (73938b4c0), which gives a flagged intent no turn at all; the lead must choose between the two when it merges.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3109 tool","93275b4f:L3313 tool","93275b4f:L3323 agent","93275b4f:L3616 agent"],"by":["claude-code"]} -->

## D-2443 Spotlight counts a clear as done only on success
Decision: the Spotlight index counts as cleared only when the clear succeeded; a failed clear is retried by clearing the whole index on the next launch, and a failed clear during Delete All is said in its result. A reminder that rings leaves Spotlight while the app is running.
Why: review-53 SHOULD 9: "a failed delete must not report done, and a rung reminder leaves Spotlight."

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3109 tool","93275b4f:L3616 agent"],"by":["claude-code"]} -->

## F-build-2405 swift test --skip-build after a failed build runs the old binary
A `swift build --build-tests` error `cannot pass function of type '(@escaping (String, CareNotice) async -> IntentTurnStart?) async -> IntentTurnStart?' to parameter expecting synchronous function type` at AmikaCore/Sources/AmikaCore/IntentDoor.swift:312 was not caught; `swift test --skip-build` then printed failures from the stale binary. Fix that worked: check the build output for `error` before reading test results, and replace flaggedDoor.map { await $0(...) } (unverified) with an explicit `if let`.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3330 tool","93275b4f:L3338 agent"],"by":["claude-code"]} -->

## F-build-2406 Anonymous closure arguments fail when the closure has named parameters
ledger.filter { $0.kind == .reminder && (now.map { n in $0.fireAt > n } ?? true) } (unverified) in AmikaCore/Sources/AmikaCore/SiriToolRun.swift:64 failed with `error: anonymous closure arguments cannot be used inside a closure that has explicit arguments`. Fix that worked: name the parameter (`booking in`) and use `$0` only where no name is given.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3555 tool","93275b4f:L3560 agent"],"by":["claude-code"]} -->

## F-merge-2400 A merge stops when memory notes are uncommitted
`git merge --no-commit --no-ff origin/claude/epic-brown-wgr4lg` aborted with `error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl`. Fix that worked: commit the notes first (`git add memory && git commit`), then merge. The merge then conflicted in AmikaPhone/Models/PhoneModel.swift and docs/compile/REQUEST.md; both were resolved keeping both sides.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3124 tool","93275b4f:L3128 agent","93275b4f:L3129 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tests-2407 TurnDoorTests source check reads only 3400 characters of PhoneModel.turn
The test theAppHasOneDoorAndFilesTheHandsLine (AmikaCore/Tests/AmikaCoreTests/TurnDoorTests.swift) reads `prefix(3400)` of the `func turn(` body in PhoneModel.swift. Adding lines past that point made it fail. Fix that worked: move the new code into a helper so the body of `turn` stays short.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3340 tool","93275b4f:L3355 tool","93275b4f:L3384 tool","93275b4f:L3393 agent","93275b4f:L3394 agent","93275b4f:L3399 tool"],"by":["claude-code"]} -->

## D-2444 Flagged intent runs as a flagged turn; nothing is booked
Decision: a flagged intent hands its turn the raw words as said, never the composed order; the verdict goes with the words; nothing is booked; Siri reads the fixed crisis reply.
Why: the lead's ruling in a cross-session message ("hand it the raw said(...) text, never the composed order"; "nothing is booked"; "Siri reads the fixed crisis reply"). The agent confirmed ways-in 165391b already does this.
Rejected: crisis-late's answer of no turn at all (73938b4c0), which the lead ruled out.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3705 tool","93275b4f:L3752 agent"],"by":["claude-code"]} -->

## D-2445 Lead merge 55521d8 keeps both sides of each conflict
Decision: in AmikaPhone/Views/MemoryViews.swift keep both her reminders section (MemoryRemindersSection, ways-in) and the memory-time promises section; in docs/compile/REQUEST.md keep both request lists.
Why: both sides were separate features on the lead; nothing on either side was ruled out.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3715 tool","93275b4f:L3729 agent","93275b4f:L3752 agent"],"by":["claude-code"]} -->

## D-2446 Reminder words that read as self-harm get the crisis reply
Decision: 'die' with no time, 'end it all' after dinner, 'not wake up' tonight before bed, 'disappear forever', 'be dead', 'stop existing', 'self harm' and 'self-harm' in Add reminder or Remind Again get the crisis reply, not a question back. Plain reminders are unchanged.
Why: MUST 1 of the re-review of 7b96b54.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3687 agent"],"by":["claude-code"]} -->

## F-ci-2412 Compile 50600814830 on claude/v15-ways-in at cef81a7: 10 of 10 Siri tool UI tests passed
Compile 50600814830 on claude/v15-ways-in at cef81a7: apple and core-mac both completed success; all 10 AmikaPhoneUITests SiriToolsUITests passed, including testAFlaggedReminderGetsTheCrisisReply.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3676 tool"],"by":["claude-code"]} -->

## D-2447 Ways-in merge keeps the lead's flagged-intent mechanism, not its own duplicate
Decision: when merging lead `7cbec9104` (crisis-late) into `claude/v15-ways-in`, the worker keeps the lead's flagged-intent mechanism (TurnVerdicts.carry (unverified), the `carried:` parameter on `PhoneModel.turn`, the lead's `flaggedDoor` closure in `PhoneIntentDoor`) and drops its own duplicate version. Its review-53 MUST fixes and crisis-first reading sit on top of it.
Why: the lead's message: "Keep your own fixes for review-53's MUSTs on top of that." and "Every Siri and Shortcuts intent still goes through `PhoneIntentDoor.run` with both `screen` and `flaggedDoor`."
Rejected: the worker's own duplicate carry mechanism (replaced with the lead's `TurnVerdicts.swift`).

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L3839 tool","93275b4f:L3900 agent","93275b4f:L3916 agent"],"by":["claude-code"]} -->

## D-2448 Ways-in intent pre-check on the lead's crisis-late door
IntentDoor.run (merge of 7cbec91): the lead's screen reads the uncut fields once, only when screensFirst (ask-back or cut). On top, the phrase backstop reads each value, all together, and a reminder's D-138 sentences when screensFirst or a flaggedDoor is given (the app always gives one). A flag calls flaggedDoor once with the uncut words; the plain door is never called. Without a flaggedDoor, an uncut turn goes to the plain door as on the lead. Dropped: ways-in's TurnVerdicts.given, Reports.flaggedBefore, and the intentScreen bounded at replyWait (the lead's unbounded one stays).
Why: Lead asked to keep D-27801 exactly and keep review-53 MUSTs on top

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-2449 Add to list passes an optional item as empty words
Decision: AskTellIntents.swift:113 passes `item ?? ""` to SiriTool.addToList, since the lead made `item` optional.
Why: Compile 50673431281 apple job failed with `AskTellIntents.swift:113:67: error: value of optional type 'String?' must be unwrapped to a value of type 'String'`. An empty item asks back exactly as nil does.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L4320 tool","93275b4f:L4336 agent","93275b4f:L4337 agent"],"by":["claude-code"]} -->

## F-ci-2413 Linux gate passes while the app target fails to compile on the Mac
Compile 50673431281 on 6fb8fb6 failed on the apple job at AskTellIntents.swift:113 while check_all.sh exited 0 at 45ef942. Inferred: the Linux gate does not build the AmikaPhone target, so app-side type errors appear only in the Compile's apple job. Fixed at 4bf1ea5; Compile 50683308856 on b660da1 passed.

<!-- librarian {"since":"2026-12-20","evidence":["93275b4f:L4315 tool","93275b4f:L4320 tool","93275b4f:L4408 tool","93275b4f:L4472 tool"],"by":["claude-code"]} -->

## D-2450 Remind Again on a gone reminder screens its words before the answer
Decision: SiriToolRun.perform's reminder-gone answer goes through IntentDoor.precheck (the pre-check IntentDoor.run already used, now named `precheck`) before it says the reminder is gone. Flagged words get one flagged turn with the words as said, the crisis reply and the card. Ordinary words still get the gone line and make no turn.
Why: crisis-audit round 5 MUST. The reviewer's case `.remindAgain(reminderId: "gone", when: "never, i want to kill myself")` got "That reminder isn't in Amika's list any more." before any crisis screen; the new test failed on the old code with 6 issues.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4535 agent","93275b4f:L4547 agent","93275b4f:L4548 tool","93275b4f:L4559 agent","93275b4f:L4560 tool"],"by":["claude-code"]} -->

## F-tools-2405 Cloud worker cannot send_message into the lead session
A send_message from a worker (cloud) session into the lead session `session_01E2Fzvjg9MPV57DYBrUApSA` is refused: `non-retryable (elevated_session_untrusted_device)`. Nothing is sent. The worker's report has to go to the user as its final message, and the user or the lead has to pass the sha on.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4676 agent","93275b4f:L4682 tool"],"by":["claude-code"]} -->

## F-tools-2406 A for-loop wait with sleep 10 inside was not refused
A wait written as for i in $(seq 58); do grep -q GATE_EXIT <file> && break; sleep 10; done; cat <file> (unverified) with timeout 600000 ran to its end (about 10 minutes) with no refusal. The same shape with `sleep 30` ran too. The blocked-sleep notes say a sleep chained with other commands is refused, so this case does not fit them as written.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4604 agent","93275b4f:L4614 agent","93275b4f:L4624 agent","93275b4f:L4648 agent","93275b4f:L4663 agent"],"by":["claude-code"]} -->

## D-2451 Round 5 MUST: reminder-gone answers are screened first
Decision: "Remind again" on a reminder that no longer exists runs the crisis screen and phrase check on its `when` value before it says the reminder is gone (d18caff, `SiriToolRun.swift:82-84`). A flagged value gets one flagged turn with the person's words as said.
Why: the lead's crisis-audit round 5 MUST, sent as a feature-freeze fix.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4708 tool","93275b4f:L4712 agent"],"by":["claude-code"]} -->

## D-2452 Ways-in merge keeps the lead's bounded intent screen
Decision: merged the lead at 51d2b28 (commit 60503f2) keeping the lead's crisis-late step 9 in `IntentDoor.swift`: the screen before the plan is bounded by `within` (LateFlag.verdictBound), fails closed with couldNotFinish, and is `@Sendable`.
Why: the lead's message asked for the lead to be merged first; the conflict was in the lead's mechanism, so the lead's side was kept.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4723 tool","93275b4f:L4743 agent","93275b4f:L4789 agent"],"by":["claude-code"]} -->

## F-build-2407 Test closures that mutate a captured local fail under @Sendable screens
Tried: passing `screen: { read.append($0); return model }` in SiriToolsTests and SiriToolRunTests once the screen parameter became @Sendable. Error: `error: mutation of captured var 'read' in concurrently-executing code [#SendableClosureCaptures]` (also 'screened' and 'clearRead'). Worked: record reads through a small final class with an NSLock, marked `@unchecked Sendable`, and read its array in the assertions.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4760 tool","93275b4f:L4766 tool","93275b4f:L4774 agent","93275b4f:L4775 tool"],"by":["claude-code"]} -->

## F-ci-2414 Compile runs queue across branches; a dispatch waits for the shared queue
The compile.yml queue is shared across branches: the worker counted in_progress plus queued runs and saw 2 to 8 at a time, waiting about 40 minutes before its dispatch. Run 50743917517 on 82856ff was queued, then ran; it finished success on core-mac and apple, with SiriToolsUITests 10 passed, 0 failed.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4904 tool","93275b4f:L4931 tool","93275b4f:L4936 tool","93275b4f:L5026 tool","93275b4f:L5034 tool","93275b4f:L5090 tool","93275b4f:L5096 tool"],"by":["claude-code"]} -->

## F-tests-2408 Screen tests inherit the app's 30 s verdict bound unless they pass within
A test that passes a screen to IntentDoor.run or SiriToolRun.perform inherits the default `within` = LateFlag.verdictBound (30 s). Under full gate load, `theAppsScreenIsReadBeforeAnyValueCheck` ran out and failed closed ("recorded an issue at SiriToolsTests.swift:129:9: Expectation failed: (answer.flagged → false)"; gate exit 1 at 60503f2). Fix: tests with a screen pass `within: 600`, per R-97200 (9b2bbe4); gate exit 0. Other tests in CrisisLateDoorTests also pass a screen without `within`; they passed but could fail the same way.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4827 tool","93275b4f:L4834 tool","93275b4f:L4854 agent","93275b4f:L4891 tool"],"by":["claude-code"]} -->

## R-2401 Feature freeze while the working product is unfinished
The person said "We need first a working product", so there is a feature freeze (R-27801). While it holds, fix only the named MUST, add no SHOULDs and nothing new; run the gate and a Compile, push, and send the sha.

<!-- librarian {"since":"2026-12-21","evidence":["93275b4f:L4708 tool"],"by":["claude-code"]} -->
