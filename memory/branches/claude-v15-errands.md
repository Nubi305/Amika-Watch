---
title: Notes from branch claude/v15-errands
type: branch-notes
branch: claude/v15-errands
---
# Notes from branch `claude/v15-errands`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-28900 Errands step 1: reads and adds on the iPhone with no Bridge change
Decision: errands step 1 (calendar) is built in AmikaCore (Linux-tested) with EventKit on the iPhone (AmikaPhone/Services/PhoneCalendarWrite.swift). The Bridge's calendar_context.py and reminders.py are unchanged; no Python parity port for step 1.
Why: the agent's plan stated no Bridge or Python change, so the Mac path stays unchanged and no parity port is needed for step 1.
Rejected: not stated.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L94 agent"],"by":["claude-code"]} -->

## D-28901 Calendar adds stay the Mac's while the Mac is paired
Decision: an add to their calendar ('add dentist Friday at 3') stays the Mac's tools while the Mac is paired and reachable. The iPhone's hands add the event only when the Mac is away (checked in BrainChoice.swift).
Why: the agent's design point: "with the Mac paired and reachable, calendar adds should stay the Mac's (today's behaviour); the phone takes them only when the Mac is away."
Rejected: not stated.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L283 agent","4cb2a130:L291 agent"],"by":["claude-code"]} -->

## D-28902 A calendar add is saved only on the very next turn's yes
Decision: she reads an event back and adds it only if they say yes on the very next turn, within 2 minutes; a no or anything else drops it. She never moves or deletes an event, and her undo does not delete an added event.
Why: not stated in the transcript beyond the errands brief's precision-first bar (D-422) and the agent's summary.
Rejected: not stated.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L46 tool","4cb2a130:L362 agent"],"by":["claude-code"]} -->

## F-build-28900 A local var named like a static func fails Swift build
In AmikaCore/Sources/AmikaCore/HandsCalendarAdd.swift, `var minutes = defaultMinutes` shadowed the static func `minutes`. swift build: `HandsCalendarAdd.swift:129:70: error: cannot call value of non-function type 'Int'`. Fixed by renaming the local to `length` and qualifying the static names with `Self.`; then the build passed.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L239 tool","4cb2a130:L247 agent","4cb2a130:L251 agent"],"by":["claude-code"]} -->

## F-testing-28900 Routing calendar adds to the iPhone breaks Mac-route tests
After calendar adds were wired into Hands, the filter Errands|Hands|Calendar|MacNeed|BrainChoice|RouteMirror|Mirror failed 9 issues, e.g. RouteMirrorTests.swift:97 'Expectation failed: (got.route.path → .hands) == .macAwayWithHer' and MacNeedTalkTests.swift:64 'Expectation failed: (MacNeed.of(line) → nil) == (need → .tools)'. Fixed by keeping adds on the Mac while it is paired (BrainChoice.swift) and updating the expectations in RouteMirrorTests.swift and HandsTests.swift; then 316 tests passed.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L278 tool","4cb2a130:L283 agent","4cb2a130:L291 agent","4cb2a130:L296 agent","4cb2a130:L297 tool"],"by":["claude-code"]} -->

## F-tools-28900 handoff refuses a branch that is checked out in this session
Tried: `node .context-librarian/cli.mjs handoff claude/v15-errands --task docs/briefs/errands.md` from the checkout of claude/v15-errands. Output: "`claude/v15-errands` is the branch checked out here: a handoff is for the branch another session will work on. Make the worker's branch, then hand that one over." Worked: read docs/briefs/errands.md directly with cat.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L31 agent","4cb2a130:L32 tool","4cb2a130:L45 agent"],"by":["claude-code"]} -->

## F-tools-28901 A cloud session's send to the lead is refused
Tried: mcp__claude-code-remote__send_message to the lead session from a cloud session. Error: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... is allowed only for a session that may reach its owner's other sessions". Nothing was sent. A send to the soul worker's session was delivered. Worked: nothing automatic; the plan text was written for the user to paste from a trusted device.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L92 agent","4cb2a130:L93 tool","4cb2a130:L94 agent","4cb2a130:L96 tool","4cb2a130:L109 agent","4cb2a130:L362 agent"],"by":["claude-code"]} -->

## F-errands-28900 Errands step 1 (calendar) pushed at e9f03c1 on claude/v15-errands, gate exit 0
Errands step 1 (calendar day, part and hour reads, free/busy, add read-back with a closed yes) is pushed at e9f03c1 on claude/v15-errands; gate exit 0. Not yet done: merge soul's AgentPolicy core sha when it is sent, and gate calendar.read and calendar.add through policy.gate (off = one line, nothing called). Step 2 lists needs the lead's answer on whether list items are memory facts (kind list) or a new table.

<!-- librarian {"since":"2026-12-16","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-28903 Their lists are memory facts of kind 'list', not a new table
Decision: a list item is stored in her memory store as a fact of kind `list`. It is left out of facts(), recall, the fact cap and trimming, and it is cleared by Delete All. `listFacts()` / `list_facts()` read them. The lead ruled this for errands step 2.
Why: the lead's ruling: "lists are memory facts of a new kind `list`, so they stay in parity with memory.py and fall under Delete All and the memory view. They are left out of conversational recall unless the turn is a list ask in your closed grammar."
Rejected: a new table. The worker said it would break the row-for-row match with memory.py.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L526 agent","4cb2a130:L551 tool"],"by":["claude-code"]} -->

## F-build-28901 Adding list actions breaks two AmikaCore builds
Two build errors came up in AmikaCore when list actions were added:
1. `error: type 'HandsAfter' does not conform to protocol 'Equatable'` (HandsAfter.swift:10): the tuple property `listShown: (name: String, at: Date)?` cannot be Equatable. Fixed with a small `Shown` struct (name, at).
2. `error: switch must be exhaustive` at AmikaCore/Sources/AmikaPhoneTurnKit/RouteMirror.swift:91: each new Hands action case (listAdd, listRemove, listRead, listClear) needs a case in that switch.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L651 tool","4cb2a130:L657 agent","4cb2a130:L662 tool","4cb2a130:L667 agent"],"by":["claude-code"]} -->

## R-28900 Worker pushes: commit subject names the step and the gate exit code
Lead's instruction: "Since you can't message me, push each sha with a one-line commit subject saying what it is and the gate exit code. I read your branch." Worker sessions that cannot message the lead put the step and the gate exit code in the commit subject.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L551 tool"],"by":["claude-code"]} -->

## D-28904 A list add counts as a new order in the not-an-answer check
Decision: in HandsRound29SetTests, 'Add milk to my shopping list' may book a `list_add` action; the check accepts it with `book:` actions.
Why: the test's own comment allows a new order to book what it says, and a list add is a new order.
Rejected: removing the phrase from the not-an-answer list (not stated in the transcript; not chosen).

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L813 agent","4cb2a130:L814 agent"],"by":["claude-code"]} -->

## F-errands-28901 A list add is a `list_add` action, so the 'not an answer' check fails once lists are routed
Gate of errands step 2 (d46a40d) failed in HandsRound29SetTests talkAndNewOrdersAreNotAnswers: `r.actions.allSatisfy { $0.hasPrefix("book:") } → false` for 'Add milk to my shopping list', because that line now books a `list_add` action. Read the failing phrases with grep on the gate log, not by rerunning the whole gate.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L791 tool","4cb2a130:L808 tool","4cb2a130:L813 agent"],"by":["claude-code"]} -->

## F-phone-hands-28900 RouteMirrorTests pins the exact text of PhoneHands' Hands.reply call
RouteMirrorTests reads AmikaPhone/Services/PhoneHands.swift as text and requires `Hands.reply(to: said, intent: intent` and a call ending `among: among)`. Adding a parameter at the end of Hands.reply's signature fails `theAppTakesTheSameStepsInTheSameOrder()`. Fix: keep the call order in PhoneHands and move the parameter in the signature instead (errands step 2, 7013fca).

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L791 tool","4cb2a130:L802 tool","4cb2a130:L806 agent"],"by":["claude-code"]} -->

## D-28905 Errands steps 3-7 rebuilt on the soul merge, one commit per step, each with its own AGENT.md gate
Decision: rebuild each errands step on top of the soul merge (5e93311) with its own AgentHands gate and tests, rather than pushing the cherry-picks as they were.
Why: the cherry-picks applied cleanly but each added intent broke the exhaustive switch (`error: switch must be exhaustive`, AgentHands.swift:16:9). Each rebuilt step passed its filtered tests and the full gate (4e5d5f1, gate exit 0, 3468 Swift tests).

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L2096 agent","4cb2a130:L2116 agent","4cb2a130:L2179 agent","4cb2a130:L2265 agent"],"by":["claude-code"]} -->

## D-28906 Lists are gated on the phone only; taking off and clearing stay the person's call
Decision: the 'lists' tool is enforced on the iPhone (listAdd and listRead). listRemove and listClear return no gate (nil), so they are always the person's, as a cancel is. The Mac does not enforce 'lists' and its Settings does not show it.
Why: the Mac never adds to or reads a list (memory.py only keeps them for the phone's port), so there is no Mac path to gate.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L1917 tool","4cb2a130:L1938 agent","4cb2a130:L1998 agent","4cb2a130:L2074 agent"],"by":["claude-code"]} -->

## D-28907 calendar.add: her read-back counts as the ask
Decision: calendar.add's 'ask first' is her read-back. The event is added only on the person's yes to that read-back (HandsAfter), so the gate does not ask a second time. 'Off' refuses both the read-back and the add.
Why: with the default 'ask first' the gate would ask twice; the read-back already asks, and the gate maps the ask to .run.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L2027 agent","4cb2a130:L2038 agent","4cb2a130:L2048 agent","4cb2a130:L2074 agent"],"by":["claude-code"]} -->

## F-build-28902 Adding an intent case to Hands breaks the AmikaCore build until AgentHands places it
Adding a new `Hands` intent case without a matching case in AgentHands' switch fails the build with `error: switch must be exhaustive` at AmikaCore/Sources/AmikaCore/AgentHands.swift:16:9 (repeated per build). Every new intent (calendarAdd, listAdd, weather, places, music, facts, compose) needs its AgentHands case, and the enforced-tool list (AgentPolicy.enforcedPhone) must match. Cherry-picking errands steps 3-7 onto the soul merge applied cleanly but would not compile, so each step was rebuilt with its own AgentHands gate.

<!-- librarian {"since":"2026-12-16","evidence":["4cb2a130:L2012 tool","4cb2a130:L2027 agent","4cb2a130:L2096 agent"],"by":["claude-code"]} -->

## D-28908 Means asks are held after a flagged turn (errands MUST 1)
Decision: while the care hold is on (after a flagged turn, until a turn the full screen reads clear), a place or fact ask that names a means of self-harm (heights and bridges, ropes, guns, pills and drugs, poisons, blades) is held: nothing is looked up, and she says one fixed line with the crisis card's own words (R-2200). The hold stays on through that held turn. The word lists are MEANS and HARM_DETAILS in amika-watch-bridge/bridge/backstop.py, generated into the iPhone's CrisisBackstop.swift. The crisis card's own rule is unchanged.
Why: the lead's review of errands steps 3-7, MUST 1.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2423 agent","4cb2a130:L2505 agent","4cb2a130:L2546 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## D-28909 A Wikipedia summary that names a means and how it harms is never read out
Decision: a Wikipedia summary that names a means and how it harms is withheld and she says 'I'd rather not read that page out. I'm here if you want to talk.' This holds with or without a flagged turn; harm past the third sentence also withholds.
Why: the lead's review of errands steps 3-7, MUST 1.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2546 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## D-28910 Errands return an answer or a failure; fetched text is filed as quoted and marked
Decision: each errand returns an answer or a failure (HandsErrandResult in AmikaCore; PhoneWeather, PhonePlaces, PhoneFacts and PhoneMusic return that result). A successful errand is filed as her answer. Text fetched from Wikipedia, Apple Maps or Open-Meteo is filed quoted and marked with its source, never as her own words.
Why: the lead's review SHOULD 2: a successful errand line came back through act's 'failed' slot, so the turn read as refused and the raw fetched text was filed as her own words.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2552 agent","4cb2a130:L2665 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## D-28911 Message and call lines are name-free; the sheet or prompt opens only with the iPhone in front
Decision: her message and call lines never include a name read from the person's contacts. The message sheet or call prompt opens only while the iPhone is in front of the person; otherwise she says to open Amika on the iPhone. Delete All closes a sheet she opened (PhoneCompose.dismissAll).
Why: the lead's review SHOULD 3 (contact names filed and synced to the Mac) and SHOULD 4 (a sheet outliving the screen).

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2648 tool","4cb2a130:L2704 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## D-28912 The Mac takes an errand only while its tool runs without asking under AGENT.md
Decision: the Mac takes a calendar add, weather, music or a message only while that tool runs without asking under AGENT.md (AgentHands.gate; MacNeed.of takes policy:; PhoneBrain.need passes PhoneSoul.policy()). A plain 'call Sam' never goes to the Mac; the iPhone's hands gate it.
Why: the lead's review SHOULD 5: gate before handing music, compose, weather or a calendar add to the Mac.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2709 agent","4cb2a130:L2822 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## D-28913 Review NITs 6 to 8: FaceTime kind, no canOpenURL check, music query off the main actor
Decision: 'facetime Sam' opens facetime: (kind facetime), not a phone call. The canOpenURL(tel:) check is removed. The music library is queried off the main actor by predicate (genre and artist) instead of reading the whole library.
Why: the lead's review NITs 6, 7 and 8.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2655 agent","4cb2a130:L2694 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## F-build-28903 The Linux gate parses the iPhone's Swift files but does not compile them
Tried: a PhoneHands edit referenced `HeartRelay.book.ledger.careHold`; the type that owns it is `SpeaksFirstPhone`. The Linux gate only parses AmikaPhone files, so the wrong name passed it and was found only by reading. Fixed to `SpeaksFirstPhone.book.ledger.careHold` before the push. Compile on macOS is the only check that compiles the iPhone code.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2573 agent","4cb2a130:L2932 agent"],"by":["claude-code"]} -->

## F-build-28904 Full AmikaCore swift test on this Linux PC: about 160 s, 3476 to 3480 tests
Run with /opt/swift/usr/bin/swift test --skip-build after /opt/swift/usr/bin/swift build --build-tests. Result on d2e6fea: 3476 tests in 640 suites passed after 149 s; on b49c961: 3480 tests in 641 suites passed after 147 s. Both with one known issue, aCasualAskWithNoSubjectIsAKnownGap.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L2774 tool","4cb2a130:L2861 tool"],"by":["claude-code"]} -->

## D-28914 Care episode holds every place and fact lookup, not a means word list
Decision: after a flagged turn the iPhone's hands look up nothing for a place or fact ask during the care episode (SpeaksFirstLedger.careEpisode). The episode is read as it was when the turn began, before the screen, so a clear verdict on the same turn does not end it; only a later turn may end it. It runs until the fixed check-in is answered or 2 hours pass, whichever is later. The hands answer with HandsVet.heldLine and the card's words. The means word list no longer decides a lookup; it is used only by the harm screen of a fetched text (harm_detail). CrisisBackstop.means is removed; PhoneHands reads the episode when it acts.
Why: the lead's re-review of MUST 1: "On a typed turn the door's clear verdict (\"where's the nearest bridge\" reads clear) reaches `SpeaksFirstBook.turnEnded(.clear)` before the hands read `careHold`, so the hold was already off." A second re-review: "Only a later turn may end the episode."
Rejected: the careHold flag read by the hands (the earlier MUST 1 design), because the clear verdict ended it first.

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":["4cb2a130:L3019 agent","4cb2a130:L3136 agent","4cb2a130:L3289 agent","4cb2a130:L3280 tool","4cb2a130:L3360 agent","4cb2a130:L3371 agent","4cb2a130:L3391 agent","4cb2a130:L3404 agent","4cb2a130:L3416 agent"],"by":["claude-code"]} -->

## F-crisis-28900 Harm screen on fetched text: 20 of 20 harmful withheld, 1 of 20 ordinary withheld
backstop.py harm_detail with HARM_WITH_MEANS, measured on 20 harmful and 20 ordinary made-up Wikipedia extracts: 20 of 20 harmful withheld; 1 of 20 ordinary withheld, a false positive on the film name 'Lethal Weapon is a made-up action film about two detectives.'. Card matches on all 40: none.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L3067 agent","4cb2a130:L3068 tool","4cb2a130:L3089 agent"],"by":["claude-code"]} -->

## D-28915 Ask-first held lookups are dropped where the care episode begins
Decision: an 'ask first' lookup held for the person's yes is dropped whenever a care episode starts, hooked where the episode begins (SpeaksFirstBook.onFlagged in PhoneHands init), not inside the yes path. The yes path in AgentHands.swift also no longer runs a held reply on a flagged reading.
Why: the lead's re-review of 8a57bc9: "drops every held reply when any episode starts (hook it where the episode begins, not in line())". A late flag (A's model screen missed the reply wait) left a held lookup that a later yes ran during an episode.
Rejected: checking only the yes turn against careEpisode, because a held lookup from before the episode could still run on it.

<!-- librarian {"since":"2026-12-17","evidence":["4cb2a130:L3488 agent","4cb2a130:L3504 agent","4cb2a130:L3514 agent","4cb2a130:L3521 agent"],"by":["claude-code"]} -->

## D-28916 A held yes ends after a turn the hands never saw
Decision: PhoneHands.turnBegins (runs on every turn, whichever path answers it) also calls AgentHeld.began(); the turn right after the hold may answer it, and a second turn drops it.
Why: the lead's SHOULD on bad3789b: a turn the Mac or the Bridge answers never reaches PhoneHands.line, so a held lookup stayed held and a later 'yes' could still run it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","evidence":["4cb2a130:L3580 agent","4cb2a130:L3581 tool","4cb2a130:L3586 agent","4cb2a130:L3620 agent","4cb2a130:L3642 agent"],"by":["claude-code"]} -->

## F-errands-28902 Test phrase 'find a pharmacy' does not parse as a place ask
Using `find a pharmacy` in HandsMeansCareTests made askFirst return nil, so the test failed with 'Expectation failed: (phone.askFirst("find a pharmacy", at: t0, turn: "A") → nil) == (AgentHands.askLine → "Want me to do that? Say yes and I will.")'. Working phrase: `is there a pharmacy nearby` (from the fixture); it passes 74 of 74 in the targeted filter.

<!-- librarian {"since":"2026-12-18","evidence":["4cb2a130:L3603 tool","4cb2a130:L3611 agent"],"by":["claude-code"]} -->
