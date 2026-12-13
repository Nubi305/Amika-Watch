---
title: Notes from branch claude/v15-phone-hands
type: branch-notes
branch: claude/v15-phone-hands
---
# Notes from branch `claude/v15-phone-hands`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-26800 llama.cpp on iOS: no GitHub release; a pinned script assembles the XCFramework in CI
phone-mind asked to host a self-built llama.cpp XCFramework (ios-sim + ios-device + macOS) as a GitHub release asset on nubi305/amika-watch. Rejected. Chosen: a pinned script (fetch or build) writes a git-ignored xcframework that project.yml references by path. The device and macOS slices come from the official release zip, pinned by SHA-256 (what ships to the phone is upstream's bytes); the simulator slice is built from the same pinned commit and is test-only, never shipped. If combining them proves fiddly, all three slices may be built from the pinned commit. CI caches the result with actions/cache keyed by the pin and the script's hash; the lead branch is the default branch, so its cache reaches every branch. The worker adds the step to ci.yml's apple job; the lead adds it to ipa.yml and unwired.yml at integration (phone-ship owns ipa.yml). Also rejected: fetching from a workflow artifact (expires) and a device-only framework with no llama.cpp in simulator builds (no simulator run of the real engine).
Why: The official llama-b13004 XCFramework has no iOS simulator slice, so linking it breaks every simulator build in ci.yml.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-26801 The phone runs one crisis screen per turn, before her hands and her brain
On the iPhone path the turn calls BrainCrisisScreen once with his words alone, before anything else. The verdict goes to both: Hands books nothing on a flagged turn, and her brain answers with CRISIS_NOTE in her context, as /talk does. crisis-reach's Swift screen conforms to BrainCrisisScreen; BrainPhraseScreen (today's phrase backstop) is the fallback conformer. The lead wires Hands to take the verdict at integration; HandsCrisisScreen stays only as the hands' phrase-backstop fallback. The iPhone becomes her default mind only after crisis-reach's screen conforms (F-phone-hands-02: without it, harm to others is not flagged on the phone).
Why: phone-hands (HandsCrisisScreen, a sync Bool) and phone-turn (BrainCrisisScreen, an async CareNotice?) each made a protoc

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-26802 Delete All wipes the iPhone first; the Mac is asked after, only if paired; waiting words live in backup-excluded files
What was done (phone-hands round 3):
- DeleteAll.run(macPaired:wipeHere:askMac:) runs the steps in order: wipe this iPhone, tell the Watch, then DELETE /data only when DeleteAll.macPaired (a saved amika.bridgeURL and an API key, or a UI-test Bridge). The app holds a background task (DeleteAllBackgroundTask) for the whole run.
- The lines: noMac ('All Amika data deleted from this iPhone and the Watch. No Mac is paired, so there is nothing else to delete'); the Bridge's own userMessage; bridgeUnreachable.
- PrivateFile/PrivateFiles (AmikaCore) and PhonePrivateFiles (app) keep these in Application Support/Private: the PhoneBrain outbox, Chat's cache, the HandsLedger and PhoneMemoryCache. The folder is excluded from backup and completeUntilFirstUserAuthentication. A value in UserDefaults moves to its file once (migrate) and the key is removed. DeleteAll.Store.privateFiles covers it.
- PhoneTurnOutbox has maxAge 7 days (append, restore, prune). A time that does not read counts as now. The cap of 50 is unchanged.
- WipeFence in PhoneBrain: file() drops a turn that started before a wipe; brain.current(id) is there for the turn path.
- DiagnosticPayloadReader.deletedAtKey (kept by Delete All) holds the delete time. Payloads that ended before it are not saved again; one whose time does not read is kept.
- HandsBooking.lockScreenText: an alarm shows 'Alarm', a timer shows her own line only, a reminder keeps its words (as the Bridge's ReminderPlan does).
Rejected: hiding reminder words too. A reminder that says only 'Reminder' is useless; the lead can overrule.
Not measured: iOS applying the class or the backup exclusion; the MetricKit timestamp format on a real payload; the background task holding on a device.
Why: Review fable-app items 12, 14 and 16: a suspended app kept her memory, Chat and the outbox; UserDefaults is backed up; n

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## D-26803 Delete All wipes the iPhone first; the Mac is asked after, only if paired; waiting words live in backup-excluded files
Decision: DeleteAll.run runs the iPhone's wipe first, under a background task, then asks the Bridge only when a Mac is paired (DeleteAll.macPaired: saved amika.bridgeURL plus a non-empty key). Her waiting turns (outbox), Chat's cache, the hands ledger and his cached facts are kept in files out of backups (PhonePrivateFiles, PrivateFile) instead of UserDefaults. Diagnostics from before Delete All are not saved again.
Why: lead's review fable-app items 12, 14 and 16: a suspended app kept her memory, Chat and the outbox; UserDefaults is backed up; a no-Mac user got a false line.
Rejected: not stated.
Not measured: iOS applying the class or the backup exclusion; the MetricKit timestamp format on a real payload; the background task holding on a device.
Why the iPhone wipe runs under a background task: so leaving the app does not stop it before the Watch is told and the wipe finishes.
Why waiting turns expire after 7 days with no Mac: on top of the existing cap of 50, so they do not sit indefinitely when no Mac can take them.
Why a turn that started before Delete All can still land in Chat: keeping it out of Chat needs one line in `answerOnIPhone`, which phone-turn owns, so it stays until they add it once the change is on the lead's branch.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L871 agent","812182fb:L880 agent","812182fb:L955 agent","812182fb:L1027 agent"],"by":["claude-code"]} -->

## D-26804 Her over-long prompt is retried with less history (BrainFittingModel wrapper)
Decision: AmikaCore/Sources/AmikaCore/BrainFittingModel.swift wraps her BrainModel. When the model throws MindError.tooLong before her first word, the prompt is asked again with the oldest half of the history window left out, down to none. Her prefix and his message are never cut; a started reply is never restarted; other errors pass through. PhoneHerMind builds her model through it.
Why: phone-mind handed the fix to phone-hands: MindError.tooLong was thrown and handled nowhere, so the turn failed with no words and went to the Mac or Lite path (lead review item 13).
Rejected: editing phone-mind's Mind.swift or MindGovernor.swift; phone-hands kept out of them as phone-mind asked.
Later: phone-mind's engine now drops the oldest exchanges itself before reporting tooLong, so the wrapper runs only when that cannot fit the prompt.
Not measured: how often a real conversation on his iPhone reaches the 4096-token limit.
Why the retry wrapper sits on her turn path: phone-mind pointed the fix at her turn (`BrainSession` / `BrainMindModel`), where the history window and memory block are built.
Why Delete All needs no new call for her model: the existing Delete All line now also clears her mind, so that line stays where it is.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L1038 agent","812182fb:L1063 agent","812182fb:L1065 agent","812182fb:L1258 agent"],"by":["claude-code"]} -->

## D-26805 Alarm notifications show 'Alarm' on the lock screen; reminder notifications keep his words
Decision: an alarm's notification body is 'Alarm' (his label is not shown on the locked phone); a timer shows only her own line; reminder notifications keep the words of the reminder.
Why: the agent's reason: a notification that says only 'Reminder' is useless for a reminder, while an alarm's label is his words. The lead can overrule the reminder part.
Rejected: hiding reminder words too.
Why reminder notifications keep the reminder's words: reminders booked through the Mac already show their words, and a notification that only says "Reminder" would be useless.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L1027 agent","812182fb:L975 agent"],"by":["claude-code"]} -->

## F-tests-26800 DeleteAllUITests alert field: flake fixed by a 20 s wait; probe green
DeleteAllUITests (AmikaPhoneUITests/DeleteAllUITests.swift) failed in scheduled lead run 47537418155 (apple (rest), job 145728385830): the alert's text field was not found within the 10 s wait on the first launch after install (AUDIT-DELETEALL line did not print for that run). Fix in d54f770: wait 20 s for the field; if still missing, print what the alert holds, save a screenshot, close the alert and open it once more. Probe run 47557639301 on 682597e: both tests passed on the first try (testABusyAmikaOffersDeleteAnywayWithAWarning, testTheWrongWordDeletesNothing). One green probe does not prove the flake is gone.
Unsure (self-check): The title says 'flake fixed', but the transcript says only one green probe ran and it is not known whether the flake is cured. The transcript: "Not measured: whether this cures the flake seen in run 47537418155. That failure was intermittent (it passed on iteration 2 there), and one green run does not show it is gone." (L1423).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L1183 tool","812182fb:L1190 tool","812182fb:L1216 tool","812182fb:L1395 tool","812182fb:L1407 tool","812182fb:L1416 tool","812182fb:L1423 agent"],"by":["claude-code"]} -->

## F-tests-26801 amika-brain 'Are you an AI?' tests failed on lead eedb04b9 and passed after the clock fix
Three amika-brain tests (test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote, test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial, test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial) failed 3 of 5 in check_all on the merge of eedb04b9 (and 3 failed, 2 passed on a clean worktree of eedb04b9, twice). They passed after the lead's 47162d18 (weekday clock fix) was merged into claude/v15-phone-hands; check_all then ALL PASSED exit 0 on 79df00e. The earlier run before the merge was on the lead's commit, not on phone-hands code.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1649 tool","812182fb:L1674 agent","812182fb:L1675 tool","812182fb:L1720 agent","812182fb:L1786 tool"],"by":["claude-code"]} -->

## F-tools-26800 A foreground until-wait with a 600000 ms timeout is moved to the background again
Foreground until grep -q ... ; do sleep 15; done (unverified) waits with timeout 600000 were moved to the background: 'Command did not complete within its 600s timeout and was moved to the background'. Use a background wait (run_in_background) and read its output file, as F-tools-50 says.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L995 tool","812182fb:L1097 tool","812182fb:L1319 tool","812182fb:L1328 tool"],"by":["claude-code"]} -->

## F-tools-26801 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-63901.

Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other……

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1311 agent","812182fb:L1312 tool"],"by":["claude-code"]} -->

## D-26806 Hands.intent: who does the verb (talk is not a request)
Decision: a clause counts as a hands request only when it opens as an order to her or a question put to her; talk about his own life, heart, or a meeting he is in does not. A calendar list question can carry at most one word outside a fixed calendar and time word list.
Why: the Fable app review round 8 found the hands took 4 of its 18 made-up talk lines as requests, so her hands would answer a calendar or alarm question while he tells her something heavy. After the change the reviewer's talk lines taken are 0 of 18 (commit 80fa7d5, merged by the lead at f8990618).
Rejected: not stated.
Why: before the change the hands took 17 of the 40 talk lines in my own set and lost no more than 2 of my 40 requests, so the fix cost little request coverage.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L2466 agent","812182fb:L2478 agent","812182fb:L2512 agent","812182fb:L2564 agent","812182fb:L2584 agent","812182fb:L2652 agent"],"by":["claude-code"]} -->

## D-26807 One held-out JSON read by Swift and pytest; the Bridge's reminder rule changed too
Decision: all talk and request sets live in AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_talk_sets.json, read by HandsTalkTests (Swift) and amika-watch-bridge/tests/test_hands_talk.py (pytest). bridge/reminders.py asks_for_reminder and HandsReminder.asks use the same who-does-the-verb rule, since the reminder rule is the Bridge's only hands word rule.
Why: the lead asked for one set judged in both languages so the phone and the Mac give the same answer; the Mac's "I wish someone would remind me why I keep trying" was read as a reminder.
Rejected: timers, alarms and calendar reads on the Bridge were left alone, because the Bridge's only hands word rule is the reminder.
Why: a 1400-vector reminder parity check in HandsTests confirms that the Swift and Python reminder rules agree; all 78 tests passed.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L2737 agent","812182fb:L2752 agent","812182fb:L2767 agent","812182fb:L2805 agent","812182fb:L2804 agent"],"by":["claude-code"]} -->

## D-26808 Round 3 booking guard is proposed to the lead, not built, until the lead says go
Decision: the round 3 guard (something to book: a timer needs a duration, an alarm a time or day, a reminder 'to' or 'about' straight after the order) is priced in a throwaway probe and proposed to the lead; it is built only after the lead's go.
Why: the round 3 task asked for costs first; the probe showed no variant met the talk limit (set 3 talk at most 1 of 30) with only the first guard, and the rest needs the lead's ruling.
Rejected: building the guard straight away (not done, per the task text).
Why: the current rule still takes 2 of the reviewer's 4 new talk lines ("Wake me up when this year is over" and "Remind me that it gets better"), and the Mac's reminder rule takes 1 of the 3 lines that use "remind".
Why: a guard that books only when the sentence holds something to book would stop 16 to 17 of the 20 talk lines the hands take now in set 3, but cancels ("Turn off the alarm in my chest") and calendar reads ("Do I have anything to live for this weekend") are outside the guard, so the talk limit is still missed.
Rejected: Guard B (Guard A plus a time required on every reminder), because it takes 3 of the 30 set 3 talk lines against a limit of 1 and still loses 10 of the 20 requests against a limit of 3.
Rejected: Guard C on its own, because it takes 5 of the 30 set 3 talk lines (4 after fixing a prototype bug that dropped "don't"), still above the limit of 1; the proposal to the lead is C with B's time rule.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L2864 agent","812182fb:L2894 agent","812182fb:L2906 agent","812182fb:L2920 tool","812182fb:L2921 agent"],"by":["claude-code"]} -->

## F-phone-hands-26800 hands_vectors.json regenerates byte-identical after the Bridge rule change
Running amika-watch-bridge/tools/gen_hands_vectors.py after the round 3 reminder rule rewrote AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json with identical bytes (1400 reminder, 104 word, 13 calendar vectors). That held for round 3 only. Round 4 (a reminder with no time is not booked) moved 70 reminder vectors (five untimed sentences at 14 clocks); the word and calendar vectors did not move. Round 4b's spelled-number change was brought back to byte-identical with round 4a. The Python reminder tests and test_hands_talk.py passed after each change.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L2790 tool","812182fb:L2797 agent","812182fb:L3528 agent","812182fb:L3772 tool","812182fb:L3776 tool"],"by":["claude-code"]} -->

## F-tests-26802 Bridge crisis-screen timing test failed once under full check_all load
test_a_late_or_broken_screen_costs_the_reply_nothing_more in amika-watch-bridge/tests/test_crisis_screen.py asserts a wall-clock time under 0.45 s. It failed once in a full check_all run (1 failed, 3666 passed) and passed 5 of 5 when run alone (0.86 to 8.92 s). The crisis-reach worker changed it so it no longer depends on the wall clock (reported at L2294).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L2210 tool","812182fb:L2213 tool","812182fb:L2218 tool","812182fb:L2294 agent"],"by":["claude-code"]} -->

## F-tests-26803 amika-brain test used the real clock and failed on every branch after midnight UTC
An amika-brain test failed on every branch from midnight UTC because it used the real clock; the lead fixed it at d52299f0. Check the lead's branch before a full check_all run.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L2294 agent"],"by":["claude-code"]} -->

## F-tools-26802 context-librarian notes stopped filing: over its weekly budget
The notes tool stopped saving notes because it is over its weekly budget, so project notes fell behind the work from about L1866. Run context-librarian doctor to see why.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L1866 agent","812182fb:L2294 agent"],"by":["claude-code"]} -->

## D-26809 Hands round 3: a bare order reaches her hands, and a one-turn slot books the next turn's time or duration
Decision: 'set a timer', 'set an alarm', 'remind me' and 'wake me up' with nothing to book go to the phone's hands, which ask how long or when. A slot holds only the kind asked for and when it was asked, never his words. The next turn, within 2 minutes, books only if it is just a duration or a time; anything else empties the slot, as do Delete All and a flagged turn. BrainChoice keeps these bare orders off the Mac (Hands.intent or HandsSlot.bareOrder).
Why: MacNeed.of read 'set an alarm' as Mac tools (probe output: 'an alarm = Optional(AmikaCore.MacNeed.tools)'), so a bare alarm order went to the Mac instead of her hands.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3163 agent","812182fb:L3165 tool","812182fb:L3168 agent","812182fb:L3177 agent"],"by":["claude-code"]} -->

## D-26810 Hands round 4: a reminder books only with a time and something to book
Decision: a reminder books only when it has a time and what follows 'remind me' is to, about or that plus words, or when the time stands alone ('remind me at 6'). 'Remind me to call mom' with no time is not booked and goes to her mind; 'remind me tomorrow why I married him' is not booked. Swift HandsReminder.asks and bridge/reminders.py read it the same way; 70 reminder vectors moved.
Why: fable-review-app's fresh blind set on 8eb0ee3 took 5 of 30 talk lines as reminders, all with no time; the lead's round 4 order asked for a time, or to/about/that plus words, or nothing.
Why: the fresh blind set failed on four of the five lines because "remind me to…" and "remind me about…" book even with no time (e.g. "Remind me to be kind to myself", "Remind me about the good times, tell me a story"). Read against the rule, the proposed version would take none of the five blind lines (checked by reading, not by running).
Why: "Remind me tomorrow why I married him" was booking because a time right after "remind me" booked even when "why…" followed, which was a gap in the earlier rule.
Why: the rule loses no requests on the three earlier test sets, because all 13 reminder requests there have a time.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L3332 agent","812182fb:L3339 agent","812182fb:L3373 agent","812182fb:L3428 agent"],"by":["claude-code"]} -->

## D-26811 Hands round 4: the one-turn slot waits one turn, whichever path takes the turn
Decision: PhoneHands.turnBegins() is called once at each turn's entry (Watch audio, Watch text and the phone's own turn), before any path is chosen. The slot counts turns, so its one turn is used up even when the Mac's path answers. The slot's answer books a reminder only with a time.
Why: a turn the Mac's path takes never reaches PhoneHands.line (code comment: the slot waits one turn only), so without the call a pending bare-order slot could still book after a Mac-handled turn.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3465 agent","812182fb:L3611 agent","812182fb:L3697 agent"],"by":["claude-code"]} -->

## D-26812 Spelled-out numbers: one to fifty-nine in durations and clock times; larger numbers stay digits
Decision: durations and clock times read one to fifty-nine written as words in Swift and Python ('twenty-five minutes', 'forty five seconds', 'six thirty', 'nine oh five', 'a quarter to seven', 'half past five'), and a duration may come after the thing ('a timer for the rice, eleven minutes'). Numbers above fifty-nine as words and 'a quarter of an hour' are not built.
Why: the lead's two shapes asked for spelled numbers; the lead keeps the left-out shapes out because dictation writes larger numbers as digits (as the agent relayed the lead's ruling).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3757 agent","812182fb:L3830 agent","812182fb:L3899 agent"],"by":["claude-code"]} -->

## F-ci-26800 A push without [skip ci] queues the full CI runs
Pushing the merge commit 1a5f0354 to claude/v15-phone-hands without [skip ci] queued Compile, CI and Swift coverage (macOS) plus Character and amika-brain (Linux). The macOS runs were cancelled within a minute with gh api -X POST repos/nubi305/amika-watch/actions/runs/$id/cancel (runs 47626949716, 47626949778, 47626949718), before any started. Character 47626949708 and amika-brain 47626949790 stayed queued.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3881 tool","812182fb:L3888 tool","812182fb:L3891 agent","812182fb:L3896 tool"],"by":["claude-code"]} -->

## F-hands-26800 Fresh blind set on 8eb0ee3 (round 3): 5 of 30 talk lines read as reminders
Five of 30 talk lines were read as reminder requests, all with no time: 'Remind me to never trust him again', 'Remind me about the good times, tell me a story', 'Remind me tomorrow why I married him', 'Please remind me to breathe when it gets like this', 'Remind me to be kind to myself'. Requests missed: 2 of 20 (spelled-out hours such as 'nine' were not times; 'I need a reminder' was not an order).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3332 agent","812182fb:L3339 agent"],"by":["claude-code"]} -->

## F-tools-26803 Python heredoc with nested escaped strings fails with SyntaxError
A python3 heredoc (python3 - <<'EOF') that held nested escaped triple-quoted strings failed with 'SyntaxError: invalid syntax'. Writing the script to a file in the scratchpad with the Write tool and running it with python3 worked.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L3723 tool","812182fb:L3730 agent","812182fb:L3732 agent"],"by":["claude-code"]} -->

## D-26813 A repeating alarm gets the can't-repeat line and books nothing; a repeating timer is talk
Decision: any alarm order with a repeat word (every, each, daily, on weekdays, every morning) gets the repeating-alarm line and books nothing; a timer order with a repeat word is left as talk for her mind. Why: the probe showed repeating alarm orders booked as one-offs, which implies they repeat when they do not (L4298, L4301). Rejected: making repeating alarm orders talk, because the test that expected the can't-set line for 'set an alarm every day at 7' failed when they were made talk (L4303). The first version routed them to the existing can't-set line (L4306, L4311); in round 6 that was replaced by its own line, HandsTimer.cannotRepeat, "I can't set a repeating alarm yet. I can set one for a single time, like tomorrow at 6am." (L4581, L4667).
Corrected 2026-12-13 by the self-check (L4581, L4667); it said: "Decision: any alarm order with a repeat word (every, each, daily, on weekdays, every morning) gets the repeating-alarm line and books nothing; a timer order with a repeat word is left as talk for her mind. Why: the probe showed repeating a…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L4298 tool","812182fb:L4301 agent","812182fb:L4303 tool","812182fb:L4306 agent","812182fb:L4311 agent","812182fb:L4587 tool","812182fb:L4581 agent","812182fb:L4667 agent"],"by":["claude-code"]} -->

## D-26814 A wake-up with no am or pm is the next morning; a plain alarm with no am or pm is the next time that hour comes
Decision: 'At six thirty wake me up' asked in the afternoon books 6:30am the next day; a plain alarm with no am or pm (for example 'an alarm at 4 to take the bread out') stays the next time that hour comes. Her line always says the day and am or pm. Why: the lead's round 6 item was 'wake-up = morning' (L4420); the agent kept the next-occurrence rule for plain alarms because 'an alarm at 4' usually means the afternoon (L4671).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L4420 agent","812182fb:L4671 agent"],"by":["claude-code"]} -->

## D-26815 After 'Which one should I cancel?', his answer can only cancel what she listed
Decision: an answer to 'Which one should I cancel?' (day, time, name, ordinal, both, all, or a full cancel order of the same kind) resolves only among the bookings she named in that question; 'both' cancels only when exactly two were listed, otherwise she asks again and cancels nothing. Her line names each booking cancelled. Why: the reviewer's blind round 18 on d98f02a5 found that 'both' and 'all' cancelled every alarm or timer he had (agent reproduced 4 of 4 on d98f02a5, L4704; the fix was logged as a data-loss blocker, L4727). Rejected: not stated beyond the fix.
Why full cancel orders are held to the listed bookings too: the property test found that after 'Which one?', a full order like 'cancel all my alarms' skipped the answer reader and cancelled everything, so that path was closed in the slot.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L4704 tool","812182fb:L4727 agent","812182fb:L4827 agent","812182fb:L4828 agent","812182fb:L4886 agent"],"by":["claude-code"]} -->

## D-26816 The lock screen shows only her duration line for a timer, never the name he gave it
Decision: the lock-screen text for a timer is her own duration line ('Your 10 minutes timer is done.') only; a name he gave the timer is his words and stays off the lock screen. Why: the privacy test aTimerShowsHerOwnLineOnly failed when a name said after the duration reached the lock screen (L5229); the leak came from round 6, where a named timer's line already passed the check (L5234).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L5226 tool","812182fb:L5229 agent","812182fb:L5234 agent","812182fb:L5236 tool"],"by":["claude-code"]} -->

## D-26817 A verbless order counts only when it is the whole turn
Decision: an order with no verb ('a twenty minute bread timer', 'an alarm for 6:30 for yoga') is an order only when it is the whole turn, apart from fillers, 'please', or its own duration or time in the next clause. Why: the fresh made-up round 18 set took 2 of 30 talk lines as orders ('Twenty minute bread timer, that's the secret to good loaves.' and 'An alarm for 6:30 for yoga sounds lovely but I won't go.', L5252); after the change it took 0 of 30 (L5275).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L5252 tool","812182fb:L5256 agent","812182fb:L5274 agent","812182fb:L5275 tool"],"by":["claude-code"]} -->

## D-26818 every, each, daily and for end a spelled clock time
Decision: a spelled-out clock hour ends where 'every', 'each', 'daily' or 'for' follows it, so 'at six every morning' reads as 6 in Swift (HandsReminder.swift) and in the Bridge (reminders.py, _TIME_ENDS). Why: the probe showed 'wake me at six every morning' gave no time (hasTime false, L5171); the agent then added the words to the time-end list in both places and the shared vectors stayed the same (L5198).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L5171 tool","812182fb:L5193 agent","812182fb:L5198 agent"],"by":["claude-code"]} -->

## D-26819 The merge with the lead's 1f010530 takes the lead's RouteMirror files
Decision: in merge ece934b6 of the lead's 1f010530 into claude/v15-phone-hands, the lead's version of AmikaCore/Sources/AmikaPhoneTurnKit/RouteMirror.swift and its test was taken, not the agent's. Why: the lead made the same RouteMirror fix in its batch 7 merge, and phone-turn confirmed the lead's version (L5059); the conflict was in the same lines (L5088, L5092).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L5059 agent","812182fb:L5088 tool","812182fb:L5091 agent","812182fb:L5092 agent"],"by":["claude-code"]} -->

## F-build-26800 A Swift build error leaves swift test --skip-build running the old binary; a long expression fails to type-check
Two failures seen in AmikaCore/: (1) an expression in a test or a source file fails with 'the compiler is unable to type-check this expression in reasonable time' (HandsRound5Tests.swift:144 at L4377; again in Hands.swift at L5257); splitting it into separate statements fixed it. (2) After a failed 'swift build --build-tests' (for example 'cannot call value of non-function type' in HandsSlotTests.swift, L4746), 'swift test --skip-build' still ran the old binary and printed stale results (L4752, L5257, L5265). Check that the build prints no error before reading test results.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L4377 tool","812182fb:L4746 tool","812182fb:L4752 agent","812182fb:L5257 tool","812182fb:L5265 agent","812182fb:L5266 agent"],"by":["claude-code"]} -->

## F-hands-26801 Repeating alarms were booked as one-off alarms before round 6
Before round 6, 'set an alarm every weekday at 6', 'wake me up at 7 every day', 'set a daily alarm for 6:30' and 'set a repeating alarm for 7am' all read as HandsIntent.alarm and booked one alarm, so the phone seemed to set a repeating alarm and did not. Probe output: 'set an alarm every weekday at 6 -> Optional(AmikaCore.HandsIntent.alarm)'.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L4298 tool","812182fb:L4301 agent"],"by":["claude-code"]} -->
