---
title: Notes from branch claude/v15-awake-2
type: branch-notes
branch: claude/v15-awake-2
---
# Notes from branch `claude/v15-awake-2`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-84900 awake-2 step 1: leave-time nudges planned with the app closed, from the last place seen
Decision: leave-time nudges are planned again at each background wake from the last place the iPhone saw the person at (LeaveAway). A nudge says when that place is old. Nothing is withdrawn for a missing fix.
Why: not stated beyond the brief docs/briefs/awake-2.md step 1.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L141 agent","a3106984:L152 agent","a3106984:L224 agent"],"by":["claude-code"]} -->

## D-84901 awake-2 step 2: wakes when they move use significant-change and visits only, off by default
Decision: the wakes-when-they-move switch uses iOS significant-change and visits only, and is off by default. The app starts no continuous location updates and holds no background location session; a test pins this by source. PlaceReminders.whyAlways now reads MoveWakes.whyAlways, one sentence for both uses.
Why: not stated beyond the awake-2 brief's rule against continuous location.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L266 agent","a3106984:L283 agent","a3106984:L295 agent"],"by":["claude-code"]} -->

## D-84902 awake-2 step 3: home and work learned from visits, kept on the device
Decision: home is the place slept at on 3 of the last 14 nights; work is a place spent 3 of the last 14 weekdays at. Kept on the device only in PrivateFiles.whereabouts, for at most a fixed number of places; Settings shows the learned places with use, not, and forget choices, and never shows a coordinate.
Why: the thresholds are from the awake-2 step 3 code comment; the privacy reason is not stated.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L309 agent","a3106984:L322 agent","a3106984:L333 agent","a3106984:L337 tool"],"by":["claude-code"]} -->

## F-build-84900 Editing a Swift test file during a Linux build fails the build
Editing AmikaCore/Tests/AmikaCoreTests/AwakeWiringTests.swift while `swift build --build-tests` ran failed it with: error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/AwakeWiringTests.swift' was modified during the build. Fix: do not edit test files while a build runs; rebuild and run `swift test` again after the edit.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L209 tool","a3106984:L216 agent"],"by":["claude-code"]} -->

## F-build-84901 The awake-2 200-day simulation was too slow until events were precomputed
The AwakeSim test (AmikaCore, `swift test --filter "AwakeSim"`) first rebuilt every made-up event at every wake; the foreground run was moved to the background after running for 600s. Precomputing each event once and finding a person's position by binary search brought the 200-day test to about 6 s.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L407 tool","a3106984:L419 agent","a3106984:L434 agent","a3106984:L435 tool"],"by":["claude-code"]} -->

## F-tools-84900 Apple's developer documentation can be read over curl on this PC
curl to https://developer.apple.com/tutorials/data/documentation/ plus a path ending .json returned 200 for corelocation/cllocationmanager/requestlocation() and corelocation/handling-location-updates-in-the-background, and 404 for corelocation/using-the-significant-change-location-service and corelocation/using-the-visits-location-service. Parse the JSON with a script in its own directory, not run from the download folder.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L183 tool","a3106984:L197 tool","a3106984:L201 tool"],"by":["claude-code"]} -->

## D-84903 awake-2 step 4: her leave lines are written ahead and posted at a wake only while their facts hold
Decision: the app in front and the nightly task (PhoneLeaveTime.writeAhead via MemoryNightTask) write her leave lines ahead for events with an address starting within 36 hours; a background wake only reads one and posts it if its facts still hold. Nothing is written or posted in a care episode. Lines are kept in PrivateFiles.keptLines (out of backups), and Delete All removes the file.
Why: docs/briefs/awake-2.md step 4, so a wake with the app closed has a line to post (L548). Not built on a Mac; focused tests pass on Linux.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L530 agent","a3106984:L536 agent","a3106984:L548 agent","a3106984:L600 agent"],"by":["claude-code"]} -->

## D-84904 awake-2 step 5: On my way and 10 more minutes answer the leave nudge without opening the app
Decision: the leave nudge gets two answers, On my way and 10 more minutes, on the Lock Screen and the Watch's mirror, routed through NotificationRouter the same way habits' Done is. On my way withdraws what is pending for that event. An answer tapped while a re-plan pass runs stands: a nudge that pass books for that event after On my way is withdrawn.
Why: the answer tapped during the pass would otherwise be undone by it (L651 to L652).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L641 agent","a3106984:L651 agent","a3106984:L652 agent","a3106984:L661 agent"],"by":["claude-code"]} -->

## F-build-84902 Swift Testing #require fails on a mutating call on $0 inside a closure
Tried: try #require(V.leaveBody(...)) (unverified) style calls in KeptLinesTests.swift, where the call is a mutating member on the closure argument $0. swift test failed with: macro expansion #require:2:6: error: cannot use mutating member on immutable value: '$0' is immutable (rc=1, L570). Worked: assign the mutating call to a let first, then #require that let (L577); the focused suites then passed (117 tests in 17 suites, L594).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L570 tool","a3106984:L577 agent","a3106984:L594 tool"],"by":["claude-code"]} -->

## F-tests-84900 ProactiveGate duplicate check does not hold a same leave nudge a week apart
A weekly leave nudge with the same fingerprint, 7 days after last week's, passes the gate (decision .pass). The test expecting .skip(.duplicate) failed: Expectation failed at ProactiveGateTests.swift:129 (L578). The duplicate rule only applies inside Self.repeatWindow. Worked: the test uses this week's nudge a few minutes earlier (17:15 instead of 17:20), which is the real repeat case (L590, L594).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L578 tool","a3106984:L583 tool","a3106984:L589 agent","a3106984:L590 agent"],"by":["claude-code"]} -->

## F-ci-84900 awake-2 gate 2 failed once on a her-messages wait under load
In awake-2 (claude/v15-awake-2) gate 2 exited 1 on her-messages test `aQuestionNoOneAnswersNeverKeepsTheNextTextUnread`, which waits 300 s under load. Not yet confirmed as load-flaky; gate 4 was running. If it fails again, record the cause before calling it flaky.

<!-- librarian {"since":"2026-12-23","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-84905 Awake-2 day's room: what they asked for takes room; her own lines still to ring give way
Decision: what they asked for (a habit check-in, a leave nudge, a note she was asked to keep) is never held by the daily budget, and it takes room in its day. Her own lines still to ring that give way to it are withdrawn from the ledger and removed from pending notifications (ProactiveGate.check; PhoneProactive). A line that has already rung keeps its count.
Why: the lead, 2026-12-23: a made-up day carried 8 of her lines, 4 counted and 4 not; "8 on one day is over it: find why and hold it" (D-27809, default 4).
Rejected: counting every kind in the planner's day total via `takesRoom`; it failed a pinned habits test (see the tests finding), so the planner count was reverted to `counted`.
Result, 200 made-up days (three seeds printed): counted lines never over 4 a day; all her lines that rang: most in one day 7, days over the budget up to 39 of 200 on the last seed printed, of which asked-for lines alone were over on 2.
Why the gate rule is kept: it breaks no pinned test; only the planner's count change (takesRoom (unverified)) failed one, so only that part was reverted.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["a3106984:L887 agent","a3106984:L905 agent","a3106984:L914 agent","a3106984:L915 tool","a3106984:L946 tool","a3106984:L904 agent"],"by":["claude-code"]} -->

## F-ci-84901 HerMessagesSlowScreenTests fails under a full gate run but passes alone
Gate 2 failed `HerMessagesSlowScreenTests.swift:46` `aQuestionNoOneAnswersNeverKeepsTheNextTextUnread()` with `Expectation failed: (state?.settings.contacts.first { $0.id == "c-sam" }?.flagged → nil) == true`. Run alone three times (`swift test --filter "HerMessagesSlowScreen"`) it passed 3 of 3. Treated as load flakiness on a 300 s wait, not reproduced alone.
Unsure (self-check): The note states as the treatment that the failure is load flakiness on a 300 s wait, but the transcript only shows this as a conditional guess in the checkpoint ("if it fails ... again, that test is load-flaky"); the test's own comment at L757 attributes the wait to iOS's unanswered notification que The transcript: "that test is load-flaky (300 s wait), not awake-2's" (L974).

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["a3106984:L752 tool","a3106984:L758 tool","a3106984:L974 agent"],"by":["claude-code"]} -->

## F-speaks-first-84900 Fresh install: her first-word plan writes 0 of her own lines a day on the app's defaults
On the app's defaults the first-word plan (`SpeaksFirstPlan.eventLinesDefault = false`, round-7 ruling F-rules-01) wrote 0 of her own lines in a made-up week: [0, 0, 0, 0, 0, 0, 0]. With the event-lines switch on it wrote 1 a day: [1, 1, 1, 1, 1, 1, 1]. Budget 4. Measured in the awake-2 harness (AwakeSimTests); the agent's draft report puts this at the top.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L929 tool","a3106984:L946 tool"],"by":["claude-code"]} -->

## F-tests-84901 Delete All's store-list test fails on any new `center.add(` in AmikaPhone sources
Gate 1 failed AmikaCore's DeleteAllTests `everyStoringCallInTheAppsIsAListedStore()` with `Expectation failed: (found.subtracting(known).sorted() → ["AmikaPhone/Services/PhoneLeaveTime.swift .add(UNNotificationRequest", "AmikaPhone/Services/PhoneLeaveTime.swift center.add("]) == []`. The leave follow-up called `center.add` directly. Fix: book it through the listed path in PhoneProactive. Focused `swift test --filter "DeleteAll|LeaveAnswers"`: 88 tests passed.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L701 tool","a3106984:L706 agent","a3106984:L716 tool","a3106984:L731 agent"],"by":["claude-code"]} -->

## F-tests-84902 Counting every line kind in the planner's day total breaks a pinned habits test
Changing the planner's `spent` count to `takesRoom` kinds failed `aCheckInIsAskedForAndPassesTheGateEveryDay` at HabitsTests.swift:148 with `(ledger.spent(on: at(2027, 3, 1, 12), calendar: cal, now: at(2027, 3, 1, 8)) → 1) == 0`. Reverted (L905). The gate rule change alone broke none of 350 related tests (L853).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L853 tool","a3106984:L897 tool","a3106984:L905 agent"],"by":["claude-code"]} -->

## D-84906 Awake-2 step 6: a reminder says its own words (D-27852)
Decision: a reminder the person asked for shows its own words in the banner by default. When it comes due with the app open, she says it in Chat as a line of hers, spoken when her voice is on and kept in Chat. With the app closed, the banner's tap opens her on that line. A reminder whose words the crisis screen flags keeps today's care.
Why: on the person's iPhone (build 51) a reminder set for 11:20 came due with Amika open and only the banner 'Amika has a reminder for you.' showed. The lead's ruling was relayed by message.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L1038 tool","a3106984:L1114 agent","a3106984:L1145 agent"],"by":["claude-code"]} -->

## D-84907 Awake-2: a line the person asked for takes room in its day
Decision: ProactiveGate.check counts only her own lines against the budget of 4. A line the person asked for now takes room in its day, and her own counted lines still to ring that day give way, latest first. What the person asked for is never held.
Why: over 200 made-up days per seed, days over 4 (counting every line that rang) were 66, 62 and 70 before the change and 36, 35 and 39 after; the most in one day was 7 both times. Cost: about 15% fewer of her own lines ring.
Rejected: holding the remaining over-4 days, which would drop something the person asked for; left to the user.
Why: the day reached 8 because the budget of 4 in ProactiveGate.check counts only her own lines. Habit check-ins, leave nudges, recaps, asked-for notes and the wind-down are not counted, by D-66001 and review-53.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["a3106984:L1013 agent"],"by":["claude-code"]} -->

## F-phone-84900 Awake-2 timing bar not met on 200 made-up days
On 200 made-up days, a kept line rang within 2 minutes when a wake came in the hour before on 135 of 184, 155 of 206 and 153 of 204 (seeds 27, 3, 1009). Every miss has a named cause (care episode, quiet hours, calendar not answering or changing, no wake seeing where they were, person already moving). A kept line already booked rang after a change no wake saw 3, 2 and 5 times: a booked notification rings whether or not the app runs again. Not measured on a real iPhone in the background.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L1013 agent"],"by":["claude-code"]} -->

## F-phone-84901 Reminder banner text when iOS hides the body
When iOS's Show Previews hides a reminder's body, the banner shows the placeholder 'Amika has a reminder for you.' (HerReminder.hiddenPreviewsPlaceholder in AmikaCore/Sources/AmikaCore/RemindMe.swift). Lock Screen words follow the switch HerReminder.wordsKey; with them shown, iOS's own Show Previews still applies.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L1048 tool"],"by":["claude-code"]} -->

## D-84908 Awake-2 step 6 reminder ruling is D-27853
Decision: a reminder says its own words in the banner by default; she says it in Chat when due with the app open. The ruling is D-27853.
Why: the lead's correction at 18:46 UTC: the number was D-27852, but D-27852 is the design ruling for app-pro; the reminder ruling is D-27853. The agent renamed it in code, tests and reports (commit 2540dee).

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L1164 tool","a3106984:L1168 agent","a3106984:L1170 tool"],"by":["claude-code"]} -->

## F-build-84903 check_all's amika-phone-turn build step hides its output
check_all.sh runs `swift build --product amika-phone-turn >/dev/null` in AmikaCore/ (line 50), so a failed build leaves no message. On 2026-12-23 the evals test test_the_swift_brain_answers_the_harness_on_every_flow failed with the binary built at 18:36:28 while AmikaCore/Sources/AmikaCore/RemindMe.swift was edited at 18:42:31. The cause was not confirmed in the session.

<!-- librarian {"since":"2026-12-23","evidence":["a3106984:L1197 tool","a3106984:L1211 tool"],"by":["claude-code"]} -->
