---
title: Notes from branch claude/v15-remind-me
type: branch-notes
branch: claude/v15-remind-me
---
# Notes from branch `claude/v15-remind-me`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-3700 remind-me step 1: her reminder line is built at booking in AmikaCore; the Bridge-to-Watch reminder keeps 'Reminder: x'
ReminderPlan.hers (AmikaCore RemindMe.swift) writes her line from fixed templates when PhoneHands books a reminder: title Amika, time-sensitive, plain in a care episode (pending ones rewritten plain on a flag), the words hidden by the Lock Screen switch (HerReminder.wordsKey: show/hide, unset follows iOS Show Previews; Keep her words off the locked screen wins). The needs-you reminder category now offers Done, In 10 minutes (NeedsYouAnswer.Later.inTenMinutes), Tonight (thisEvening), Tomorrow morning; laterAction is still routed for older notifications. A tap routes to .reminderOpened and RemindMeContext lets the next turn move ('push it to 8') or close ('done') the fired reminder; a flagged turn books nothing. The picture comes only from an imported art pack (PhoneHerPicture, the bust's base). Rejected: changing ReminderPlan.notification for the Bridge-to-Watch path (its wording is in the day-in-life fixture); a Python port (the line lives only in AmikaCore on the iPhone path).
Why: No model at fire time (brief); the day-in-life fixture records the Bridge path's wording, and that path only runs with t

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3701 remind-me step 2: her morning line gets rule-built facts after it, never a second line
Decision: ReminderPlan-style facts (today's first two events and a count, reminders due today, and weather only when it changes plans) are added after speaks-first's one morning line by AmikaCore MorningDay. The morning line is still written by her mind. Facts come only from switches that are on; a tool that is off contributes nothing. Nothing runs at fire time.
Why: not stated beyond the file comment: "never a second line" and "AGENT.md: a tool that is off contributes nothing".
Rejected: a second morning message.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L687 agent","9c526a77:L760 agent","9c526a77:L767 agent"],"by":["claude-code"]} -->

## D-3702 remind-me step 3: leave-time nudges are planned at app foreground, with one re-check 30 minutes before due
Decision: for a calendar event with an address (places and location on), one notification at travel time plus 10 minutes, ETA from MapKit when the event is within 3 hours. It is planned each time the app comes to the front and when the calendar changes. Nothing runs in the background; the one re-check is 30 minutes before due. Delete All clears what is kept (PhoneLeaveTime.wipe).
Why: the file comment in PhoneLeaveTime.swift: "nothing runs in the background, so the one re-check (30 min...".

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L794 agent","9c526a77:L822 agent","9c526a77:L851 agent"],"by":["claude-code"]} -->

## F-build-3700 swift build --build-tests fails if a source file is edited while the build runs
Tried: edited AmikaCore/Tests/AmikaCoreTests/NeedsYouTests.swift while a background `swift build --build-tests` was running. Error: "error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/NeedsYouTests.swift' was modified during the build" (EXIT 1). Fix: run the build again with no edits in flight.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L326 tool"],"by":["claude-code"]} -->

## F-build-3701 A #expect that calls a mutating member on a value inside a closure fails to build
Tried: `#expect(list.moved(id, now: tapped))` in RemindMeTests. Error: "macro expansion #expect:2:6: error: cannot use mutating member on immutable value: '$0' is immutable". Fix: call the mutating member into a `let` first, then `#expect(first)`.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L337 tool","9c526a77:L342 agent"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-tests-3700 Some AmikaCore and phone-turn tests read PhoneHands.swift as source and pin exact lines
RouteMirrorTests (Tests/AmikaPhoneTurnTests), HandsMeansCareTests, HandsRound4Tests and HandsTruthTests (Tests/AmikaCoreTests) check the text of AmikaPhone/Services/PhoneHands.swift, e.g. `turnBegins() { slot.began(); after.began(); agentHeld.began() }` and the onFlagged hooks. Adding a line there (remindContext.began()) failed them: "Expectation failed: try Self.source("AmikaPhone/Services/PhoneHands.s...". Fix: change the pinned lines in those four test files in the same commit. Check with `swift test --skip-build` after any PhoneHands.swift edit.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L535 tool","9c526a77:L539 agent","9c526a77:L547 agent","9c526a77:L552 agent"],"by":["claude-code"]} -->

## F-tools-3700 A chained sleep longer than the Bash limit is blocked (not every chained sleep)
Replaces F-tools-2502.

Some chained sleeps are refused by the Bash tool: `sleep 400; tail -5 <task output file>` was refused with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." But chained sleeps of 60, 110, 115, 240, 280, 290 and 295 s followed by tail or grep ran normally in the remind-me session (L324, L501 to L528). The 240 s call at L490 was moved to the background after the 120 s timeout. So the block is not for every chained sleep. Safe way to wait: a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L324 agent","9c526a77:L490 tool","9c526a77:L501 agent","9c526a77:L528 agent"],"by":["claude-code"]} -->

## F-tools-3701 Full check_all.sh run takes about 30 minutes on this Linux PC
check_all.sh ran from about L458 to its EXIT line at L530 (its AmikaCore swift test step was about 140 s of that). Waits were chained sleeps of 60 to 295 s with grep or tail. Final lines in the log: "FAILED: AmikaCore swift test" on the first run (RouteMirrorTests source pin, see the tests finding); the second run on the fix passed 3627 tests with 1 known issue.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L458 agent","9c526a77:L530 tool","9c526a77:L534 agent","9c526a77:L866 agent"],"by":["claude-code"]} -->

## F-tools-3702 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2503.

**Retired 2026-12-19:** Duplicate of F-tools-2502 with the same contradictory claim; the corrected body is kept there.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["claude-code"]} -->

## F-tools-3703 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

**Retired 2026-12-19:** Duplicate of F-tools-2502 with the same contradictory claim; the corrected body is kept there.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["claude-code"]} -->

## D-3703 remind-me item 4: how-it-went asks ride speaks-first's .asked slot, on by default, fixed line
HowItWent (AmikaCore) picks one fired, unclosed deed reminder (NeedsYouList.closedReminder: Done, snooze, move) rung within 36 h and plans a .asked slot at 18:10 at least 2 h after it rang, fixed line 'Did you get milk?' (no model). decide(howItWent:) books it only where hersOn < dailyCap, never displacing; care hold, space ask and Mac counting return before it. One a day (no other howitwent booking that day); thread key remind:<booking> so askedKeys make it once ever. stale() cancels a booked ask when the reminder is closed (PhoneNeedsYou.answer and writeAhead); answered() closes the reminder on their next unflagged turn within 12 h after it rang (PhoneNeedsYou.turnEnded). On by default; the lead may want it under SpeaksFirstAskBacks.enabledDefault instead.
Why: The brief asks for it through the existing follow-up machinery; her event lines and SpeaksFirstAskBacks are off by defau

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-3700 compile_probe.py needs the request file path
Run `python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md`. It prints the `-only-testing:` lines and exits 0. Run with no argument it fails with `IndexError: list index out of range` at compile_probe.py line 111 (`request = argv[2] if started_mode else argv[1]`).

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1283 tool","9c526a77:L1286 agent","9c526a77:L1288 tool"],"by":["claude-code"]} -->

## F-ci-3701 NeedsYouUITests pins the count of Later buttons
AmikaPhoneUITests/NeedsYouUITests.swift:49 expects a fixed count of buttons whose identifier begins `later-`. It was 3 before `In 10 minutes` was added, and now it is 4. Adding a Later choice fails the Apple probe until that count changes. The Watch test AmikaWatchUITests/NeedsYouWatchUITests.swift:34 pins `later-inAnHour-reminder:ui-b1:1` by name.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1113 tool","9c526a77:L1117 tool","9c526a77:L1128 tool","9c526a77:L1135 tool"],"by":["claude-code"]} -->

## F-tools-3704 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

Bash calls with no timeout are moved to the background after 120 s: "Command did not complete within its 120s timeout and was moved to the background (ID: bdwl1mw8a)" (L1072; the same happened at L1149 and L1206). A call with an explicit timeout of 600000 ms was moved at 600 s: "Command did not complete within its 600s timeout and was moved to the background (ID: blq9x8wns)" (L1219). Read the output file with Read, or wait for the notice. Do not start a second copy while it runs.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1072 tool","9c526a77:L1149 tool","9c526a77:L1206 tool","9c526a77:L1219 tool"],"by":["claude-code"]} -->

## F-tools-3705 context-librarian save reused D-3703, already used by D-3703
`node .context-librarian/cli.mjs save --kind decision` with the title for remind-me item 4 printed `Saved D-3703` in memory/branches/claude-v15-remind-me.md. D-3703 already holds D-3703 with the same title. Check the store for a duplicate or a number collision before citing D-3703 again. Unverified which entry is correct.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1197 agent","9c526a77:L1198 tool"],"by":["claude-code"]} -->

## D-3704 Lead's ruling on D-3703: how-it-went asks on by default with their own switch
Item 4 ('Did you get milk?') is on by default with its own Settings > Moments switch 'She asks how your errands went' (HowItWent.switchKey amika.remindMe.asksHowItWent), not the follow-up switch (SpeaksFirstAskBacks.enabledDefault) that waits on a blind read. Off: no ask is planned and a booked one is cancelled. Also from the lead: one Compile for items 2-4 was fine this time (busy runners); morning list items stay unbuilt; the Watch's Mac-path reminders go in KNOWN_ISSUES.
Why: Lead, 2026-12-19: a fixed line, once a day within the cap, never in care or after space, the reminding they asked for (R

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3705 Watch Mac-path reminders stay as 'Reminder: x' with no buttons
Decision: the Watch's Mac-path reminders keep the text 'Reminder: x' with no buttons for now; they are listed in docs/KNOWN_ISSUES.md under Known bugs, not built.
Why: the day-in-life fixture records that text and the Watch has no button handling, so the change is not small (the lead said to list them in KNOWN_ISSUES if not small).

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1346 agent","9c526a77:L1353 agent"],"by":["claude-code"]} -->

## D-3706 Proactive gate (idea #4): one AmikaCore gate before every first word of hers; leave nudges outside the budget and care h
ProactiveGate (AmikaCore) checks every line she says first before it is booked; PhoneProactive keeps its ledger (UserDefaults amika.proactive.ledger, wiped by Delete All). Order: check-in always passes (R-2200); care episode skips held kinds; fingerprint duplicate within 7 days skips; snooze waits (one-shot) or skips (recurring); QuietHours [start,end) local wall clock waits until windowEnd (calendar.nextDate .nextTime, DST-safe) or skips; per-topic cooldown 4 h; budget 2 per LOCAL day (HourlyMute.dayKey with the person's calendar) for counted kinds. Kinds: morning, followUp, asked, howItWent, leave, recap, birthday, checkIn. leave is not counted and not care-held. Interruption from need: low passive, normal active, timely time-sensitive. Presence (CXCallObserver, carAudio route): pass with voice false. A pass replaces unread lines of its kind. The person's own reminders, timers and alarms never pass it. Not built: snooze buttons; the Watch's own first words.
Why: Lead's round-2 item 1; a leave nudge held by the daily 2 or a care hold would cost a missed appointment, as their own re

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3707 HandsBooking carries the reminder strength (new strength parameter in…
Decision: `HandsBooking` carries the reminder strength (new `strength` parameter in AmikaCore/Sources/AmikaCore/Hands.swift). A gentle strength is stored as nil; the test asserts HandsBooking(... strength: .gentle).strength == nil (unverified).
Why: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1990 agent","9c526a77:L2000 agent","9c526a77:L2007 agent"],"by":["claude-code"]} -->

## F-build-3702 re.search(lower) on an NSRegularExpression in AmikaCore/Sources/AmikaCore/ReminderStrength.swift…
Tried: `re.search(lower)` on an NSRegularExpression in AmikaCore/Sources/AmikaCore/ReminderStrength.swift (also a call to a nonexistent `SpeaksFirstGate.re(`). Error from `swift test --filter ReminderStrength`: `error: value of type 'NSRegularExpression' has no member 'search'`, then `error: fatalError`. Worked: `PyRe(` from AmikaCore/Sources/AmikaCore/BrainText.swift. Its search(_:from:) (unverified) returns PyMatch, with start(_:) (unverified) and end(_:) (unverified) in UTF-16 offsets, so the match range is `NSRange(location: m.start(), length: m.end() - m.start())`. Then 6 tests pass.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L1969 tool","9c526a77:L1975 tool","9c526a77:L1976 tool","9c526a77:L1982 agent","9c526a77:L1983 tool"],"by":["claude-code"]} -->

## F-build-3703 After HandsBooking gained a strength parameter, swift test --filter "ReminderStrength|Hands"…
After `HandsBooking` gained a `strength` parameter, `swift test --filter "ReminderStrength|Hands"` failed at link time: `error: undefined reference to '$s9AmikaCore12HandsBookingV2id4kind6fireAt4text4name5lastsACSS_AC4KindOSdS2SSgSdSgtcfC'` at AmikaCore/Tests/AmikaPhoneTurnTests/HandsRound29Tests.swift:154 (and 155, 168, 186). It was a stale incremental build. Worked: `rm -rf .build/*/debug/AmikaPhoneTurnTests.build`, then the same filter ran: 360 tests in 69 suites passed.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2008 tool","9c526a77:L2018 agent","9c526a77:L2019 agent","9c526a77:L2020 tool"],"by":["claude-code"]} -->

## D-3708 Round 2 item 2: reminder strength, Lock Screen taps and the Watch outbox
Strength read from the person's words (ReminderStrength.read): gentle default; firm = Live Activity countdown from 15 min before (ReminderCountdownAttributes, Shared/ReminderCountdown.swift; started only with the app in front, else waits for catchUp); urgent = AlarmKit only when asked (HandsBooking.rings); persistent = follow-ups every 5-30 min (10 default), max 6, ids notificationId-againN, taken back by PhoneHands.stopFollowUps on any close. Done/Snooze are LiveActivityIntents that save to the App Group (ReminderTapLog) first; a Done is never rolled back (firedReminders hides one done early). Watch outbox (WatchOutbox): needs-you push and reminder_set only, newest 50, 24 h, flushed on reachability. Not measured on a device.
Why: Lead's round 2 item 2 (repo sweep idea #3)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3709 Round 2 item 3: evening and weekly recap from sections; morning on waking
AmikaCore Recap: evening 20:30 daily, weekly Sunday 18:00; sections calendar/reminders/health/weather (health off by default and only with health.read = run, never prompts); RecapRead .read/.failed/.off so a failed source is left out; each health number has its source label; passive through the gate (ProactiveItem.recap, recurring). MorningTrigger.moved: sleep end + 10 min or 'I'm Up' intent, only earlier the same day, not before 4 a.m. Sleep is read on foreground and app refresh (no HealthKit background-delivery entitlement: free Apple ID, D-005).
Why: Lead's round 2 item 3 (repo sweep idea #7)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3710 Review 52 MUSTs 1-2: rewrite under the other id; leave nudges are extras in care
MUST 1: PhoneHands.rewritePending no longer calls notify. AmikaCore ReminderRewrite books the new line under HandsBooking.rewriteNotificationId (notificationId + '-b', alternating) and removes the old only on iOS's true; on false/nil it removes only the new id; nothing pending is never booked anew. allNotificationIds holds both ids, so cancel takes either. Fresh bookings keep withdraw-on-timeout (D-26826) and remove a leftover '-b'. The Lock Screen Snooze before due uses the same path. MUST 2: ProactiveKind.leave is heldInCare; LeaveTime.plan(care:) books nothing and withdraws unrung nudges; PhoneLeaveTime passes careEpisode (includes the hold) and careBegan() runs from SpeaksFirstBook.onFlagged. Item 4 (birthdays) is stashed until the lead clears it.
Why: Lead's review-52 MUSTs on 27be57b78

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3711 Round 2 item 4 (birthdays) is held in a git stash until the lead clears it
Decision: item 4's files (Birthdays.swift, BirthdaysTests.swift, PhoneBirthdays.swift and the wiring) are in `git stash` as stash@{0} "round2-item4-birthdays (held by the lead)", not on claude/v15-remind-me.
Why: the agent's restatement of the lead's order: "The lead has asked me to stop new items and fix two open review MUSTs first."

**Superseded 2026-12-20:** The lead's round 3 brief (L4287, text cut in the transcript) put birthdays in as step 1. The stash was dropped at L4831

<!-- librarian {"since":"2026-12-19","updated":"2026-12-20","evidence":["9c526a77:L2989 agent","9c526a77:L2990 agent"],"by":["claude-code"]} -->

## F-ci-3702 PhoneHandsUITests testUndoOnHerLineTakesTheBookingBack is intermittent in the apple probe
Failed on claude/v15-remind-me a339f4f (Compile 50493846787) with `Elements matching predicate '"handsUndo" IN identifiers'`, the Undo button not found. Passed on f60de29 (Compile 50498717257, 42.262 s) and in the earlier log of run 50462459456 (56.864 s). Not fixed; a screenshot before the Undo check was added (`phone-hands-undo-line`). Report it as intermittent.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2351 tool","9c526a77:L2412 tool","9c526a77:L2419 agent","9c526a77:L2876 agent"],"by":["claude-code"]} -->

## F-ci-3703 Reading a Compile run: ci_summary, the job log and screenshots
python3 .github/scripts/ci_summary.py --run <run id> (unverified) prints each job's status and failed step. Per-test results: gh api repos/nubi305/amika-watch/actions/jobs/<apple job id>/logs (unverified) then grep Test Case.*passed|failed (unverified). Screenshots from a probe log: python3 .github/scripts/screens_from_log.py <log> <dir> (unverified) (it wrote 7 files on run 50493846787).

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2345 tool","9c526a77:L2383 agent","9c526a77:L2868 agent"],"by":["claude-code"]} -->

## F-tests-3701 DeleteAll's store list must name every new app file that adds a notification or writes a file
Tried: the round 2 item 3 gate on claude/v15-remind-me failed lint_core_access, the scripts pytest (`assert lint.main() == 0`, `E assert 1 == 0`) and AmikaCore swift test. The swift failure was `Test everyStoringCallInTheAppsIsAListedStore() recorded an issue at DeleteAllTests.swift:37:9: Expectation failed: (found.subtracting(known).sorted()`. Cause: the new AmikaPhone/Services/PhoneRecap.swift `center.add(` and its UNNotificationRequest add were not in DeleteAll.knownStoringCalls. Lint also needed a public init on ReminderNotification (Wrist.swift). Fix: list each new call in knownStoringCalls with its store, and give the struct a public init.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L2890 tool","9c526a77:L2895 agent","9c526a77:L2901 agent","9c526a77:L2911 agent","9c526a77:L2917 agent"],"by":["claude-code"]} -->

## D-3712 Review 52 SHOULDs: ask after her lines, chat close drops the ask, Delete All checks, morning facts within 24 h
SpeaksFirstPlan.decide plans the HowItWent ask last (after mornings, follow-up and the maxPending trim), only into room left. PhoneNeedsYou.closeReminder and answer share dropAsksAndFollowUps. PhoneIntentDoor.deleting (isWipingAll or DeleteAll.Unfinished) is checked after every await in PhoneHands.rewritePending and PhoneLeaveTime.refresh; what was booked meanwhile is withdrawn. AmikaCore MorningFresh: facts only when the line rings within 24 h (factsAhead); bookings keep greeting and factsAt; HeartRelay.refreshMornings re-adds the pending request under its own id and trigger when due (no facts or 6 h old) each time the app is in front; fileRung re-reads the day for a rung line with stale or no facts. Gap: the hisTurnBegins filing path (a turn they start) files the line as booked, without a fresh read. The nightly pass belongs to item 4 (held).
Why: Lead's review-52 SHOULDs (delivered late, after the MUSTs push)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3713 D-66001 one daily budget: the gate's 2 unprompted lines
There is ONE budget, the gate's: 2 unprompted lines per local day, for speaks-first, the errands ask and follow-ups. SpeaksFirstPlan.dailyCap reads it and keeps no count of its own. Recaps and the morning brief the person switched on themselves are asked for: they don't take from the 2, but still obey quiet hours, care and 'Keep her words off'. A .wait(until:) verdict is booked at until, not dropped.
Why: Lead's ruling in review-52 re-check, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3714 Passes that await check Delete All after each await and withdraw what they booked
Decision: `PhoneHands.rewritePending` and `PhoneLeaveTime.refresh` check the Delete All state after every await. If Delete All is running or unfinished, they book nothing more and withdraw what they booked meanwhile. The check lives in `PhoneIntentDoor`.
Why: review 52 SHOULD on Delete All races: a pass that awaited could book reminders after a wipe started.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L3373 agent","9c526a77:L3403 agent"],"by":["claude-code"]} -->

## F-build-3704 Locating a failing #expect in the Linux test build
`swift build --build-tests 2>&1 | grep -B3 "error: cannot use mutating"` printed nothing. `/opt/swift/usr/bin/swift build --build-tests 2>&1 | tail -15` showed the failing line as `AmikaCore/Tests/AmikaCoreTests/HowItWentTests.swift:196:73`. Use the tail to find the line.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L3478 agent","9c526a77:L3479 tool","9c526a77:L3485 tool","9c526a77:L3502 tool"],"by":["claude-code"]} -->

## D-3715 Review 52 re-check MUSTs: follow-ups rewritten, outbox acked, reserve/commit/release
MUST 1: ReminderRewrite.notes(booking, style:) drafts the reminder and its follow-ups (also after it rang); runAll rewrites each pending one under its other id (id + '-b'), confirm-then-remove; followUpIdsEither is what Done/cancel removes. MUST 2: WatchOutbox.due keeps entries; acked(key:at:) removes exactly the entry sent; PhoneServices sends each with a reply handler (the Watch answers after delivering) and keeps it on error; a failed live send of an outbox kind is kept. MUST 3 + D-66001: ProactiveLedger reserve/commit/release (a reservation counts, stale after 5 min; release restores a committed entry it stood over); counted false for leave, recap, birthday; ProactiveGate.settle follows a wait to its time within latest; PhoneProactive.admit reserves, PhoneProactive.book commits or releases (bookWait); speaks-first, recap, leave and the morning move all book through it; SpeaksFirstPlan.dailyCap reads the gate and decide takes spent from it.
Why: Lead's review-52 re-check of 13fa726

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-build-3705 A non-Sendable UNNotificationRequest captured in a @Sendable closure breaks the apple build; Linux checks pass
Tried: in AmikaPhone/Services/PhoneProactive.swift `book` passed the `UNNotificationRequest` into Deadline.value(within:) (unverified)'s `@Sendable` closure (`center.add(request)`). Compile 50523507808 on 3332c9194, apple job, failed at `/Users/runner/work/Amika-Watch/Amika-Watch/AmikaPhone/Services/PhoneProactive.swift:61:47: error: capture of 'request' with non-Sendable type 'UNNotificationRequest' in a '@Sendable' closure`. The Linux `swiftc -parse` check and `swift test` both passed, so the Linux gate cannot see this. Worked: `nonisolated(unsafe) let handed = request` before the closure, the same pattern AnalyzerSpeech.swift:57-58 already uses; Compile 50527980715 on af54c6014 went green.

<!-- librarian {"since":"2026-12-19","evidence":["9c526a77:L4038 tool","9c526a77:L4042 agent","9c526a77:L4048 agent","9c526a77:L4049 tool","9c526a77:L4098 tool"],"by":["claude-code"]} -->

## D-3716 Round 3 step 1: birthdays and our dates read at write time, booked through the gate once a year
Decision: Dates are read from what the person says ("my mom's birthday is March 3") and dated against the real time of the message they came in. Each is booked through the one proactive gate once a year. Contacts' birthdays are read only if the person allows Contacts. There is no nightly pass of our own.
Why: the lead's round 3 brief (L4287, cut in the transcript); the reason is not stated in the transcript.
Rejected: a nightly birthday pass of our own.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4351 agent","9c526a77:L4457 agent","9c526a77:L4559 agent"],"by":["claude-code"]} -->

## D-3717 A date she marks counts toward the day's two unprompted lines
Decision: ProactiveKind.birthday is counted in the day's 2 unprompted lines. It was not counted before.
Why: the lead's ruling, written in the test file: "round 3 (the lead): a date she marks is hers, unprompted: counted in the 2".
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4475 agent","9c526a77:L4481 agent"],"by":["claude-code"]} -->

## D-3718 Round 3 step 2: habits named in Chat or Home, fixed-time check-in, one tap Done, no scolding
Decision: They name a habit in Chat or on Home. She checks in at its time every day in fixed words with no model call, through the one proactive gate. Done is one tap on the notification, the Watch or Home. The streak and a seven-day week show. A missed day is never named.
Why: the round 3 step 2 brief (task #8, L4353); not stated beyond it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4353 agent","9c526a77:L4732 agent","9c526a77:L4747 agent"],"by":["claude-code"]} -->

## D-3719 Round 3 step 3: her own notes, held through the gate and the R-2200 window
Decision: She keeps notes to raise later, apart from their reminders. They come from their words ("ask me tomorrow how the interview went") or from her reply, read from words and never written by her model. They pass the D-66001 gate and the R-2200 window, and are held in care.
Why: the round 3 step 3 brief (task #9, L4355); not stated beyond it.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4355 agent","9c526a77:L5080 agent"],"by":["claude-code"]} -->

## D-3720 dates.json and habits.json are cleared by Delete All
Decision: dates.json and habits.json are added to PrivateFiles.all so Delete All clears them.
Why: F-tests-3701 says a Delete All store list must name every new app file that adds a notification or writes a file.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4539 agent","9c526a77:L4889 agent"],"by":["claude-code"]} -->

## F-ci-3704 lint_intent_text.py scans every Swift file under its base, skipping tests
`.github/scripts/lint_intent_text.py` prints "App Intent text: no Apple product names" when it passes. It walks `base.rglob("*.swift")` and skips paths with "Tests/" or ending in Tests.swift. An App Intent's user-facing text must not name an Apple product; a code comment is fine.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4175 tool","9c526a77:L4181 agent","9c526a77:L4186 tool"],"by":["claude-code"]} -->

## F-ci-3705 The Compile probe reads its request from the last line of docs/compile/REQUEST.md
The worker's reading: the Compile probe reads the request from the last line of `docs/compile/REQUEST.md`, so a new request line goes last. When a merge conflict adds lines on both sides there, keep both with the worker's line last.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L4158 agent","9c526a77:L4168 agent"],"by":["claude-code"]} -->

## F-tests-3702 AlertsTests pins the list of notification category ids; a new category must be added there
AlertsTests.swift:82 lists every notification category id in `oneCatalogHoldsEveryCategoryOnce`. Adding `amika-habit` to the catalog made it fail: "Expectation failed: (ids → ["amika.hourly", "amika-digest-it...") recorded an issue at AlertsTests.swift:81:9". Add the new id to that list.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5029 tool","9c526a77:L5043 agent"],"by":["claude-code"]} -->

## D-3721 Round 3 proactive kinds: birthday and herNote counted in the day's 2; habit not counted
ProactiveKind.birthday and .herNote count toward D-66001's 2 unprompted lines a day. .habit does not count, and repeatsByDesign skips the fingerprint repeat check for it. replacesUnread is false for habit and birthday. All three are held in quiet hours, a care episode and the check-in window after a flagged turn (R-2200). Code: AmikaCore/Sources/AmikaCore/ProactiveGate.swift.
Why: Lead's round 3 (2026-12-20): marks once a year and her own notes go through the D-66001 gate (2 unprompted lines a day);

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-build-3706 A public struct's memberwise init is internal in AmikaCore: the app's use fails to compile on macOS
Compile 50592534808 on claude/v15-remind-me at 9b9d129 failed on the apple job with `AmikaPhone/Views/HabitsHomeCard.swift:63:24: error: 'Habits.Order' initializer is inaccessible due to 'internal' protection level`. Cause: AmikaCore's public struct got no explicit `public init`, so its memberwise init is internal. The Linux gate (check_all.sh, swift test and swiftc -parse) passed without catching it, because only the macOS app build compiles the app's use. Fixed by adding an explicit `public init` to `Habits.Order` (0b119795b); Compile 50603723921 then completed success. Check every new public struct that the app constructs for an explicit public init.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5388 tool","9c526a77:L5396 agent","9c526a77:L5398 tool","9c526a77:L5425 agent","9c526a77:L5553 tool"],"by":["claude-code"]} -->

## D-3722 Birthday day-before line: its latest time is the birthday's start of day
Decision: a "Tomorrow is <name>'s birthday." line is held no later than the start of the birthday itself. If it never rang, a pass on the day offers "Today is <name>'s birthday." at 10:00 under the same id, so both can never ring. If the gate skipped the day-before line, the date is dropped for that year.
Why: review-53 MUST 2 ("latest=start of day + Today-is fallback").

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5707 agent","9c526a77:L5720 agent","9c526a77:L5730 agent","9c526a77:L5731 agent"],"by":["claude-code"]} -->

## D-3723 Forget leaves no name on the phone: date keys are hashed
Decision: date ids, the gate's topics and the list of forgotten contacts keep only a hash of the date's key, never the name. A test encodes the dates file and the gate's record after Forget and checks the name appears in neither. Old ids are not migrated.
Why: review-53 MUST 3 ("hashed ids/topics"); the agent's report noted Forget left the name on the phone.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5707 agent","9c526a77:L5720 agent","9c526a77:L5908 agent"],"by":["claude-code"]} -->

## D-3724 Her promises: one list, from memory-time's promise store
Decision: memory-time's promise store (MemoryStore.promises, read through the new openPromises) is the only source of her promises. The memory screen shows them once, in "What she said she'd do". Her notes book each open promise at the time its words name, never sooner than half a day after she said it, through the gate. Once its line rings the promise is marked raised in that store. A promise leaving the store (Forget, a flag, words of crisis) has its booking withdrawn. The separate reply-parsing path in HerNotes and PhoneHerNotes.herReply is removed.
Rejected: keeping a second list of her replies in HerNotes.
Why: review-53 SHOULD "promises one list from memory-time's store", with one source of truth.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5707 agent","9c526a77:L5768 agent","9c526a77:L5783 agent","9c526a77:L5800 agent"],"by":["claude-code"]} -->

## D-3725 Contacts birthdays need both switches on
Decision: Contacts is read for birthdays only when both "Birthdays and our dates" and "Birthdays from your contacts" are on. Turning off the dates switch also turns off the contacts switch, and nothing is read from Contacts for the bookings or the memory screen.
Why: review-53 SHOULD "contacts off with dates off".

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5707 agent","9c526a77:L5739 agent"],"by":["claude-code"]} -->

## F-build-3707 Syntax-check a Swift file on this Linux PC without a build
Run /opt/swift/usr/bin/swiftc -parse <file> (unverified) on each changed Swift file. It prints nothing and exits 0 when the file parses; a non-zero exit means a syntax error. It checks syntax only, not types, so `swift build --build-tests` is still needed.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5696 tool","9c526a77:L5843 agent"],"by":["claude-code"]} -->

## F-ci-3706 core-mac Compile can stall on live-3d's MotionDirectorTests (150 s no-output watchdog), passes on re-run
Compile 50647224961 (claude/v15-remind-me at c2a4a7f93): core-mac's AmikaCore swift test step ended SWIFT-TEST-STALLED, with no output for 150 s while the MotionDirectorTests seed cases were busy in MotionTypes.swift (the sample shows computation, not a deadlock). Locally the 38 MotionDirector tests take about 165 s and print nothing in between. One rerun-failed-jobs of the same run passed. The lead's own Compile at 7c642c7a3 passed first time.

<!-- librarian {"since":"2026-12-20","evidence":[],"missed":["2026-12-20 known_failure"],"by":["agent"]} -->

## D-3726 Review-53 re-check: a promise the person asked for is not counted in the day's 2; one she inferred is counted
Decision: a memory-time promise the person asked for (their words: 'remind me to…', 'check in with me…', 'ask me…', 'follow up with me…', 'don't let me forget…') books as kind herNoteAsked, which is not counted in the day's 2 unprompted lines. A promise only she inferred is counted. Both kinds stay held in quiet hours, care, the check-in window and a snooze. The origin is read from the person's own words in that turn (MemoryStore.userText). memory-time's own booking path is unchanged.
Why: the lead's review-53 re-check MUST: "a promise only she inferred counts against the 2".
Limit: only the fixed phrasings above count as asked for; other ways of asking count as inferred.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L5927 tool","9c526a77:L5982 agent","9c526a77:L5994 agent","9c526a77:L6042 agent","9c526a77:L6046 agent"],"by":["claude-code"]} -->

## F-tests-3703 MotionDirectorTests takes about 165 s on this Linux PC
`swift test --skip-build --filter "MotionDirectorTests"` in AmikaCore/ on this Linux PC: 38 tests in 2 suites passed in 164.593 s and print nothing in between. This is why the core-mac Compile's 150 s no-output watchdog can trip on them (see F-ci-3706).

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6105 tool"],"by":["claude-code"]} -->

## D-3727 A late crisis flag takes back a turn's dates, habits and her notes
Decision: `PhoneHands.undo(turn:)` calls `dropTurn` on PhoneHabits, PhoneBirthdays and PhoneHerNotes, so a late crisis flag on a turn drops the dates, habits and her notes that turn booked, and her late line counts them.
Why: the late-flag rule (D-67001, crisis-late) undoes what the turn did when the flag lands after its 2 s wait (LateFlag.swift header). The agent said it would call `dropTurn` from `undo(turn:)` so those asks are taken back too.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6213 tool","9c526a77:L6216 agent"],"by":["claude-code"]} -->

## D-3728 Asked-for promises are held apart from her inferred ones
Decision: a promise the person asked for ("remind me...", "check in with me...", "ask me...", "follow up with me...", "don't let me forget...") books under `herNoteAsked` and is not counted in the day's 2 unprompted lines. A promise she inferred is counted. Only a request aimed at her counts as asked; a negated request or an aside does not.
Why: the review found asked-for promises escaping the 2-a-day count, and the review's fix was to count as asked only a request aimed at her.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6162 agent","9c526a77:L6181 tool"],"by":["claude-code"]} -->

## D-3729 Only a promise that names a time is booked as her note
Decision: `HerNotes.fromPromise` books a promise only when it is an ask or check-in that names a time; any other promise returns nil.
Why: review-53 MUST 1, as the agent named the two core MUSTs before fixing them.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6231 agent","9c526a77:L6237 agent"],"by":["claude-code"]} -->

## F-build-3708 A stale link error after a merge is cleared by removing the test build folders
After merging the lead, `swift build --build-tests` in AmikaCore/ failed with `undefined reference to '$s9AmikaCore12HandsBookingV2id4kind6fireAt4text4name5lasts8strength5everyACSS_AC4KindOSdS2SSgSdSgAA16ReminderStrengthOSgAOtcfC'` at AmikaPhoneTurnTests/HandsRound29Tests.swift:154 and clang reported `linker command failed with exit code 1`. Fix that worked: `rm -rf .build/x86_64-unknown-linux-gnu/debug/AmikaPhoneTurnTests.build .build/x86_64-unknown-linux-gnu/debug/AmikaCore.build`, then `swift build --build-tests` again; the filtered tests then ran (100 tests in 14 suites passed).

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6269 tool","9c526a77:L6277 agent","9c526a77:L6285 tool"],"by":["claude-code"]} -->

## F-tests-3704 A named time already past makes a promise test return nil
In HerNotesTests, the promise 'I'll check in tonight.' said at 8 pm returns nil from `HerNotes.fromPromise`, because 7 pm has passed. Write test fixtures with a future named time, such as 'I'll check in tomorrow evening.'

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6278 tool","9c526a77:L6283 agent","9c526a77:L6284 agent"],"by":["claude-code"]} -->

## F-tests-3705 Changing the late-flag undo line in PhoneHands.swift breaks a source-text pin test
theIPhoneWaitsBoundedAndLeavesNothingBehind (AmikaCore/Tests/AmikaCoreTests/CrisisLateWaitTests.swift:141:9) pins the old text `histories.replace(turn, with: LateFlag.line(undone: !undo.isEmpty))` in PhoneHands.swift, so the gate failed after the undo line changed. Fixed by pinning `let undid = !undo.isEmpty || datesGone || habitsGone || notesGone` and `LateFlag.line(undone: undid)` in the same test.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6390 tool","9c526a77:L6392 agent","9c526a77:L6398 agent"],"by":["claude-code"]} -->

## F-tests-3706 Swift gate passes with one expected known issue
The AmikaCore Swift test run reports Test run with 4363 tests in 772 suites passed with 1 known issue (unverified). The known issue is aCasualAskWithNoSubjectIsAKnownGap (SpeaksFirstCheckInSpaceTests.swift:45), recorded with a known-issue marker, so it does not fail the gate.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6387 tool","9c526a77:L6390 tool","9c526a77:L6440 tool"],"by":["claude-code"]} -->

## D-3730 A promise counts as asked-for only when a sentence of theirs has a request aimed at her and a time phrase in it
Decision: HerNotes.askedFor(userText:) (unverified) takes only the text. It counts as asked-for only when a sentence has a request aimed at her (remind me, can you ask me, check in) and a time phrase (whenRe) in the same sentence.
Why: The reviewer's fourth check (review-53) found a MUST: a request aimed at her that is not about later was counted. `asked` already needs a time phrase to read a sentence, so the date argument was dropped.
Rejected: keeping the `at:` date argument on `askedFor`, which was not needed once `asked` itself required a time phrase.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6540 agent","9c526a77:L6565 agent","9c526a77:L6570 agent","9c526a77:L6571 agent"],"by":["claude-code"]} -->

## D-3731 Her promise line drops its time words so it rings on the day meant
Decision: her promise line is built from her sentence with its time words removed (e.g. 'tomorrow'), so the reminder rings on the day she meant rather than a wrong day.
Why: review-53 SHOULD: 'tomorrow' would be wrong once the line is raised on a later day.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6565 agent"],"by":["claude-code"]} -->

## F-tools-3706 git stash with a pathspec on one Sources file ran without refusal for the fix-before-fix check
To show the new tests fail before the fix, git stash -q -- AmikaCore/Sources/AmikaCore/HerNotes.swift (unverified) ran, then `swift build --build-tests` and `swift test --skip-build --filter HerNotes` showed the new tests failing (7 issues). `git stash pop -q` restored the fix. This did not hit the refusal in F-tools-2309, which was for a stash of the wider tree. Whether a stash on a single path is always allowed is not checked.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6580 agent","9c526a77:L6581 tool","9c526a77:L6585 agent","9c526a77:L6586 agent"],"by":["claude-code"]} -->

## F-ui-audit-3700 Learned-card audit moves its labels during the audit on Compile 50687114529
On Compile 50687114529 (claude/v15-remind-me @ 4be48aa8f) the apple job failed at Probe on `AmikaPhoneUITests.MemoryUITests testLearnedCardAccessibilityAudit` (142.865 s). The audit log shows `AUDIT-STEADY AUDIT [LearnedCard-light-other] still moving after 3 attempt(s), 1 failure(s)`, with labels shifted dy=-39 during the audit. Core-mac was green. Re-run of the failed jobs was dispatched. Not yet fixed on this branch.

<!-- librarian {"since":"2026-12-20","evidence":["9c526a77:L6497 tool","9c526a77:L6501 tool","9c526a77:L6602 tool"],"by":["claude-code"]} -->
