---
title: Notes from branch claude/v15-phone-hands
type: branch-notes
branch: claude/v15-phone-hands
---
# Notes from branch `claude/v15-phone-hands`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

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
Three amika-brain tests (test_asked_whether_she_is_an_ai_she_never_denies_it_whatever_the_model_wrote, test_asked_whether_she_is_an_ai_the_app_never_gets_a_denial, test_asked_whether_she_is_an_ai_no_streamed_event_carries_a_denial) failed 3 of 5 in check_all on the merge of eedb04b9 (and 3 failed, 2 passed on a clean worktree of eedb04b9, twice). They passed after the lead's 47162d18 (weekday clock fix) was merged into claude/v15-phone-hands; check_all then ALL PASSED exit 0 on 79df00e. The earlier run before the merge was on the lead's commit, not on phone-hands code. Seen again in phone-hands bd8c396 merged with eedb04b9 (as 1ad7814): the same tests fail there, and they passed at 71117b8.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L1649 tool","812182fb:L1674 agent","812182fb:L1675 tool","812182fb:L1720 agent","812182fb:L1786 tool","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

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
Unsure (self-check): The note says any……

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L1311 agent","812182fb:L1312 tool","812182fb:L5710 agent","812182fb:L5711 tool","812182fb:L6854 agent"],"by":["claude-code"]} -->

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

## D-26820 a cancel acts only on a whole utterance in a closed grammar
Decision: a cancel of an alarm, timer or reminder acts only when the whole utterance parses as one cancel order (outside the which-one question) or one answer to "Which one should I cancel?" (on the answer turn), with nothing left over (Sources/AmikaCore/HandsCancelParse.swift). Names match by their words, never by substring. A question, a negation or reported speech starts no cancel. Anything else cancels nothing.
Why: the lead's round 22 blocker: "a cancel acts only when the whole utterance parses in a closed grammar". Round 22 result: 3398 residue lines cancelled nothing; 28 of 30 valid selections cancelled.
Rejected: keep/except/not word lists to extend (the agent's earlier approach); the grammar takes no word it does not list.
Why names match word for word: without that, "gymnastics" or "gym class" would cancel the "gym" alarm.
Why a cancel said as a question is never acted on: the grammar treats a question as no order. The polite order "Can you cancel my Friday alarm?" still works because it is read as an order.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L5342 agent","812182fb:L5741 agent","812182fb:L5748 agent"],"by":["claude-code"]} -->

## D-26821 Round 26: the which-one question waits one more turn after a pick-nothing answer
Decision: when his answer to "Which one should I cancel?" picks nothing and the turn goes to her mind, the question stays for one more turn, inside the same 120 s from her first question. On that turn only a whole selection or "never mind" acts; anything else goes to her mind with no re-ask. The slot records notPicked and HandsLine.notPickedNote gives her context a note for the turn.
Why: the lead's round 26 list, item 1; the lead approved the plan ("Plan approved", L6308).
Rejected: a question that ends at the first pick-nothing answer (the earlier behaviour).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L6265 tool","812182fb:L6268 agent","812182fb:L6308 tool","812182fb:L6426 agent"],"by":["claude-code"]} -->

## D-26822 Round 26 item 3: which-one only for a whole cancel order the grammar reads
Decision: a which-one question is asked only when a whole cancel order parses in the closed grammar (G1). A cancel-mention that does not parse goes to her mind, with no list and no question.
Why: the lead's round 26 blind review found a which-one answer given to lines that were not orders (6 of 40 non-orders got which-one, bar 2). The measurement: 120 cancel-mention lines; 12 act today and still act; 8 move from which-one to her mind; 0 orders that act today are lost.
Rejected: keeping which-one for every cancel-mention (the cause of the 6 of 40).
Why the plan went to the lead before building: the lead listed seven follow-ups for one more commit, and two of them need new grammar parts.
Why the order lines are measured before building: the rule that only a whole cancel order gets "which one?" has a cost, since an order the grammar does not read goes to her mind instead of getting "which one?". The agent measures that loss on the order lines from earlier rounds and reports any loss to the lead before building.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L6275 agent","812182fb:L6331 agent","812182fb:L6458 agent","812182fb:L6279 agent"],"by":["claude-code"]} -->

## F-build-26801 Linux swift test after a slot change: signal 11 in RouteMirror from a stale module
Running swift test --skip-build after changing HandsSlot crashed: "Thread 6 crashed" in RouteMirror calling the slot, "Exited with unexpected signal code 11". Cause: a stale module compiled against the old HandsSlot layout in AmikaCore/.build/debug. What worked: delete AmikaCore/.build/debug/*.build except AmikaCore.build, then swift build --build-tests; the rerun passed 353 tests in 87 suites.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L5669 agent","812182fb:L5677 agent","812182fb:L5678 agent","812182fb:L5683 tool"],"by":["claude-code"]} -->

## D-26823 Round 26: an unpicked answer keeps the which-one question one more turn
Decision: after a which-one question, an answer that picks nothing goes to her mind and the question waits one more turn (inside 120 s of the first); only a whole selection or 'never mind' acts on that turn. Why: blind round 26 on 2429d63a (fable-review-app), per the commit made at L6949.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L6949 agent","812182fb:L7107 tool"],"by":["claude-code"]} -->

## D-26824 Round 28: 'a'/'an' and 'one of my' cancels are read as 'my'
Decision: 'a' or 'an' before the noun, and 'one of my <kind>s', are read as 'my'. With several matches she asks which; with one she cancels it; a name is never taken from them. Why: the lead's round 28 classes (article cancels, 'one of my Xs') and bars at L7100; measured 20 of 20 asked, 0 as a name, 39 of 40 picks right.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7100 agent","812182fb:L7136 agent","812182fb:L7181 tool","812182fb:L7314 tool"],"by":["claude-code"]} -->

## D-26825 Round 28: name rules
Decision: a leading the, a or an is not part of a name; a name too long to keep whole is not kept (she never says a cut name); a weekday right before 'alarm' names it only when another weekday after 'for' or 'on' is its day. Why: the lead's round 28 bars (wrong or cut names 0 of 20) and the lead's weekday-name item.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7100 agent","812182fb:L7171 agent","812182fb:L7414 agent"],"by":["claude-code"]} -->

## D-26826 Round 28: alarms and reminders are said done only on the system's answer
Decision: an alarm or timer is said cancelled only when the system cancelled it; if iOS refuses, it stays in her list and she says it may still go off. A reminder is booked only on iOS's own answer, awaited up to 10 s; if the answer is late or missing, the reminder is withdrawn and she says nothing is set. Why: the lead's code read of the phone's hands (AlarmKit cancel error and the 1 s booking check, L7343).
Why: the iPhone-side fixes can't be compiled in this container. Only tests that read the app's source check them here; they first compile in CI's macOS build, and neither has been run on a phone.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L7343 agent","812182fb:L7372 agent","812182fb:L7388 agent","812182fb:L7439 agent"],"by":["claude-code"]} -->

## D-26827 Round 28: 'never mind' during an open question is the hands'
Decision: while her which-one question is open (120 s, one kept turn), or after a booking or cancel the hands made in the last turn, a whole-utterance 'cancel', 'never mind', 'none', 'neither', 'forget it' or 'leave it' is the hands' and gets 'Okay, I cancelled nothing.'. Otherwise talk-flow's stop rule handles it. Order: crisis verdict, PhoneHands.line, StopPhrase, her mind. Why: the lead's ruling, relayed to talk-flow.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7547 agent","812182fb:L7571 agent"],"by":["claude-code"]} -->

## D-26828 Round 28: Undo within 10 s and confirm before a multi-item cancel
Decision: a cancel that takes more than one booking asks first; the last hands act can be undone within 10 s ('undo that' or a button on her reply). Why: the lead's addition to round 28 (task #28); the core is drafted but not wired or tested.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7577 agent","812182fb:L7609 agent"],"by":["claude-code"]} -->

## D-26829 Calendar titles in quotation marks in her history, filed per turn
Decision: a calendar read keeps its titles in quotation marks in her history (HandsReply.historyLine); the spoken line has none. PhoneHands keeps the line per turn (HandsHistory: last 3 kept, read once, cleared by wipe) and phone-turn wires the filing in AmikaPhone/Models/PhoneModel.swift. Why: phone-turn asked for it; PhoneModel.swift is phone-turn's file, and AmikaPhone does not build on Linux.
Why the turn's id is an optional input to the hands: existing callers don't change.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L6900 agent","812182fb:L6921 agent","812182fb:L7041 agent","812182fb:L7069 agent"],"by":["claude-code"]} -->

## F-build-26802 AmikaPhone does not compile in the Linux container
AmikaPhone (the iPhone app) is not compiled on this Linux PC; only the AmikaCore Swift package builds here. Changes to AmikaPhone are checked here by source-step tests that read the file text, and compiled only by CI's macOS build. Nothing about them is measured on a phone.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L6900 agent","812182fb:L7388 agent","812182fb:L7443 agent"],"by":["claude-code"]} -->

## F-tests-26804 Moving a store call into a helper fails DeleteAllTests
Moving the reminder store call in Shared/ReminderBooking.swift into a request() helper made everyStoringCallInTheAppsIsAListedStore() fail: Expectation failed: (known.subtracting(found).sorted() → ["Shared/ReminderBooking.swift .add(UNNotificationRequest"]) == []. Keep the call in the form the test lists by name; putting it back that way passed (26 tests in 5 suites).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7460 tool","812182fb:L7471 agent","812182fb:L7472 tool"],"by":["claude-code"]} -->

## D-26830 Round 29: 'that's all' on the answer turn cancels nothing
Decision: on the answer turn, 'that's all', 'that's it' and a bare 'cancel' cancel nothing; the hands leave them to her mind (talk-flow's StopPhrase runs after PhoneHands.line).
Why: 'that's all' used to cancel every timer she had listed, because it was read as 'all'. Measured through RouteMirror on a made-up set and reported to talk-flow.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L7787 tool","812182fb:L7808 tool","812182fb:L7814 agent"],"by":["claude-code"]} -->

## D-26831 Round 30: two-number times read as hour and minutes; unreadable minutes ask
Decision: a time said as two numbers with a space, such as '3 45' or '6 05', is read as hour:minutes in AmikaCore HandsReminder.swift and in bridge/reminders.py. When the minutes cannot be read (such as '10 9'), she asks and books nothing, never the hour alone.
Why: the lead's blind round bug 29-a: '3 45' was booked on the hour, and her line said 'Okay. Alarm set for 3pm.'
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8088 agent","812182fb:L8108 tool","812182fb:L8142 agent","812182fb:L8154 agent","812182fb:L8166 tool"],"by":["claude-code"]} -->

## D-26832 Round 30: a superlative over alarms on different days picks only when the readings agree
Decision: 'the earliest one' or 'the latest' over alarms on different days picks one only when the by-hour and by-day readings give the same alarm; otherwise she asks again ('could mean by the hour or by the day').
Why: the two readings gave different alarms on a made-up set, so the pick could be wrong. The code comment states the same reason.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8401 agent","812182fb:L8405 agent","812182fb:L8532 agent","812182fb:L8533 tool"],"by":["claude-code"]} -->

## D-26833 Round 30: Undo after 10 s changes nothing and she says it is too late
Decision: 'undo that' more than 10 s after the act changes nothing, and she says it is too late. The Undo button shows that line for the same window.
Why: the lead's Undo bars for round 30 (the reason is not quoted in the transcript).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8566 agent","812182fb:L8575 agent","812182fb:L8577 tool"],"by":["claude-code"]} -->

## D-26834 Round 30: Undo button placed in phone-turn's ChatView, under the lead's one-edit allowance
Decision: the Undo button is AmikaPhone/Views/HandsUndoButton.swift, shown beside her last reply line in ChatView (AmikaPhone/Views/PhoneViews.swift) and calling PhoneModel.undoHands(). The Delete All keepRefused() call waits for phone-turn to wire it.
Why: the lead allowed one bounded UI edit for the Undo button (L8768). The exact lines were sent to phone-turn first (L8760-L8768).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8760 agent","812182fb:L8768 agent","812182fb:L8770 agent","812182fb:L8775 agent"],"by":["claude-code"]} -->

## D-26835 No push of rounds 29 and 30 until the lead says 80d8af19 is merged
Decision: f280fd06 (round 29) and 855b7db6 (round 30) stay local. Phone-hands pushes only after the lead says 80d8af19 is merged and the gate passes on the final sha.
Why: the lead's hold, as restated by the agent: 'No push until you say 80d8af19 is merged' (L8066); the agent also wrote 'The lead is holding pushes until 80d8af19 is merged' (L8768).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8059 agent","812182fb:L8066 agent","812182fb:L8768 agent"],"by":["claude-code"]} -->

## F-phone-hands-26801 Apple's AlarmManager.cancel(id:) page does not give the error for an unknown id
Apple's documentation for AlarmManager.cancel(id:) says it cancels the alarm with the specified ID and deletes it even with a repeating schedule. The page does not say what is thrown for an unknown id; the AlarmError page had no usable text. Not checked on a phone.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8284 agent","812182fb:L8285 tool","812182fb:L8287 agent"],"by":["claude-code"]} -->

## F-testing-26800 Source-text tests fail when the PhoneHands source lines they quote change
Two tests check the text of AmikaPhone/Services/PhoneHands.swift and PhoneHandsAlarmKit.swift: HandsTruthTests.swift thePhoneTakesTheSystemsAnswer and HandsHistoryTests.swift phoneHandsKeepsItByTurnAndDeleteAllEmptiesIt. Any edit to the quoted lines fails them with 'Expectation failed' until the expected text is updated. Seen in the wide Hands filter.
Tried: a wide Swift filter after round 30 edits. The tool said: 'recorded an issue at HandsTruthTests.swift:44:9: Expectation failed: !((kit → ...'.
Worked: updating the expected strings in both tests (HandsHistoryTests.swift passed after the update).

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L8684 tool","812182fb:L8811 tool","812182fb:L8814 agent","812182fb:L8815 tool"],"by":["claude-code"]} -->

## D-26836 Round 30b (33-6): a pick of more than one after 'Which one' is confirmed first
Decision: after 'Which one should I cancel?', a pick of two or more (or 'both' or 'all') is confirmed by naming each and asking; only his yes cancels them, through HandsTimer.cancelled and HandsAfter's confirmed yes.
Why: the lead's blind round 30 (33-6) found picks of two or all were cancelled on the turn that picked them, 6 of 6 in the blind round.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L9419 agent","812182fb:L9431 agent"],"by":["claude-code"]} -->

## D-26837 Round 30b (33-7): Delete All keeps the ledger of refused cancels and shows her line
Decision: wipeThisPhone() returns PhoneHands.wipe()'s line with no stored property in the PhoneModel extension; keepRefused() saves the ledger again after PhonePrivateFiles.deleteAll(); deleteAllMyData adds the line to its outcome.
Why: the lead's blind round 30 (33-7): the file sweep removed the ledger wipe() had saved, so after a relaunch the list was empty while the refused alarm could still ring. phone-turn agreed in writing to this shape.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L9511 agent","812182fb:L9528 agent","812182fb:L9557 agent"],"by":["claude-code"]} -->

## F-ci-26801 Compile 47710801478 red: HandsUndoButton.swift needs import AmikaCore
Compile 47710801478 on 24a96f94 failed in the apple job: AmikaPhone/Views/HandsUndoButton.swift could not find 'AmikaSpacing' in scope (AmikaCore's type). Fix: add import AmikaCore (3121ab52). Compile 47714978373 on that fix is green; core-mac passed in both.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L9139 tool","812182fb:L9147 agent","812182fb:L9763 tool"],"by":["claude-code"]} -->

## F-ci-26802 MemoryStoreTests release-build p95 timing failed once in CI run 47720153647
CI run 47720153647 on c3a758c2 failed only in the phone-memory job: MemoryStoreTests 'recall and filing with 10,000 facts and 5,000 turns: p95 at most 20 ms each (release build)' failed after 33.835 seconds. Not yet checked whether it repeats or is load-sensitive.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10081 tool"],"by":["claude-code"]} -->

## F-testing-26801 DeleteAllDuringLearnTests failed once under the full parallel run
DeleteAllDuringLearnTests (the Delete All mid-call test) failed once in a full parallel swift test run, where it took about 18 s, and passed 2 of 2 when run alone with --filter DeleteAllDuringLearn. Treated as load-sensitive; not measured further.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L9682 tool","812182fb:L9693 tool","812182fb:L9696 agent"],"by":["claude-code"]} -->

## F-tools-26804 Bash tool moves commands past 120 s to background
Replaces F-tools-97205.

Replaces F-tools-39.

Bash tool moves foreground commands to the background at its foreground maximum (600 s, per the tool's notice): a Bash call running `swift test --filter HomeBisect` in AmikaCore was moved to the background with the notice "Command was moved to the background (ID: bkx74gizo) after running for 600s, the maximum for a foreground command", and the tool said to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.
Corrected 2026-12-13 by the self-check (L8583); it said: "A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the outpu…"
Unsure (self-check): The note says the Bash tool moves foreground commands to the background at a fixed 600 s maximum, and quotes a 600 s notice for a HomeBisect run; the transcript shows a 120 s limit on a call with no timeout (L9758) and a 600 s limit only on a call that set a 600000 ms timeout (L9789), and no HomeBis The transcript: "Command did not complete within its 120s timeout and was moved to the background" (L9758, L9789).
Unsure (self-check): The note states a fixed 600 s foreground maximum, but the transcript shows a Bash call with no timeout moved to the background after the 120 s limit (L11265),…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["812182fb:L9758 tool","812182fb:L9789 tool","812182fb:L11265 tool"],"by":["claude-code"]} -->

## D-26838 '12 on a day's night' asks back on the iPhone; the Bridge still books the start of that day
Decision: on the iPhone, a time like '12 on friday night' or 'friday night at 12:40' asks back: 'Did you mean midnight going into Saturday, or noon on Friday?' and sets nothing. It never books the start of that day. The Bridge is unchanged and still books the start of Friday; this is recorded in docs/KNOWN_ISSUES.md.
Why: the reviewer's ask (item 37-C) was a closed form ('12' or '12:mm' with a day and 'night'); the Bridge has no ask-back for times.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10252 agent","812182fb:L10380 agent","812182fb:L10377 agent"],"by":["claude-code"]} -->

## D-26839 'night' is a time word, as 'evening' already is
Decision: 'night' is added to the time-word list in both AmikaCore/Sources/AmikaCore/HandsReminder.swift and amika-watch-bridge/bridge/reminders.py, so 'remind me at 11 on friday night to text Priya' books Friday 23:00.
Why: before this change that sentence booked nothing on both iPhone and Bridge, while the same sentence with 'evening' booked; 'night' was missing from the list.
Rejected: not stated.
Why: the fix is made in the same commit because adding "night" to both `timeWord` lists is a small fix in the same closed list.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["812182fb:L10319 tool","812182fb:L10324 tool","812182fb:L10327 agent","812182fb:L10336 agent"],"by":["claude-code"]} -->

## F-build-26803 Compile 47726355181 apple job failed on 'brain' scope in PhoneModel.swift
The apple job failed with: PhoneModel.swift:726:9: error: cannot find 'brain' in scope. undoHands in AmikaPhone/Models/PhoneModel.swift called brain.file(...), but 'brain' is a local in another function. Fix: PhoneBrain.shared.file(...). Fixed in 82c504af; Compile 47734033552 on a675cfca passed apple.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10148 tool","812182fb:L10132 agent","812182fb:L10216 tool","812182fb:L10442 agent"],"by":["claude-code"]} -->

## F-testing-26802 DeleteAllDuringLearnTests can fail under a loaded parallel run
DeleteAllDuringLearnTests.swift:113 ('On her mind's governor: Delete All mid-call stores no row...') failed with `!FileManager.default.fileExists(atPath: folder.path)` returning false (the /tmp/amika-deleteall-learn-<uuid> folder still existed). It took 18.6 s in a loaded wide-filter parallel run and passed 2/2 alone in 0.9 s. Reported to the lead, which routes it to phone-turn.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10117 agent","812182fb:L10225 tool"],"by":["claude-code"]} -->

## D-26840 Ask-back reader is a separate function, not part of the reminder answer
Decision: the ask-back reader is a new function (reminders.ask_back in the Bridge; HandsReminder askBack in AmikaCore, file HandsAskBack.swift). reminders.answer() and every reminder row are unchanged, and 'ask me ...' sentences return nothing from the reminder reader. Pushed as 41d2e304 on claude/v15-phone-hands (code 3f9e270c). Nothing answers or books an ask-back yet; speaks-first is the first to call it. Known limits (KNOWN_ISSUES): 'ask me after my appointment' with no day or time is not read. A clock with a day and no am/pm follows the round 39 rule: 1 to 5 is pm ('at 5 tomorrow' books 17:00), 8 to 11 is am, 12 is noon, and 6 or 7 asks morning or evening; alarms keep the old reading. Rejected: not stated. Why: several points of the lead's contract did not fit as written, so the agent sent them to the lead before building; nothing back from the lead changed the separate-function plan.
Corrected 2026-12-15 by the self-check (L11127, L11083); it said: "Decision: the ask-back reader is a new function (reminders.ask_back in the Bridge; HandsReminder askBack in AmikaCore, file HandsAskBack.swift). reminders.answer() and every reminder row are unchanged, and 'ask me ...' sentences return not…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["812182fb:L10526 agent","812182fb:L10708 agent","812182fb:L10525 agent","812182fb:L10748 agent","812182fb:L10752 agent","812182fb:L11127 tool","812182fb:L11083 tool"],"by":["claude-code"]} -->

## F-hands-26802 ask_back read 'at 10 9' as 10pm with the thing '9 how it went'
Tried: the first ask_back reader on 'ask me at 10 9 how it went' returned `Okay. I'll ask you at 10pm 9 how it went.` (kind 'ask_back', thing '9 how it went'), so the set's cannot row failed. Fixed by adding _ASK_UNREADABLE in bridge/reminders.py and HandsReminder.unreadable (AmikaCore): minutes she cannot read now give the cannot line. After the fix ask_back returns `I can't set that check-in yet.`, and the 1358 ask-back vectors agree in both languages.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10612 tool","812182fb:L10617 agent","812182fb:L10618 tool"],"by":["claude-code"]} -->

## F-tools-26805 memory/REPORT.md add/add merge conflict on the lead's merge
Merging origin/claude/epic-brown-wgr4lg into claude/v15-phone-hands gave `CONFLICT (add/add): Merge conflict in memory/REPORT.md`. Resolved by taking the lead's copy (git checkout --theirs), since the notes tool regenerates REPORT.md. Merge commit 89c0c0ad.

<!-- librarian {"since":"2026-12-13","evidence":["812182fb:L10492 tool","812182fb:L10497 agent","812182fb:L10502 tool"],"by":["claude-code"]} -->

## F-phone-hands-26802 A reminder time with no am/pm: the next matching clock time; with a day it had no rule and 12 booked midnight (before ro
With no day, 'remind me at N to stretch' books the next N o'clock, am or pm, whichever is first after now (New York: at 00:30, 1 gives 01:00; at 13:05, 1 gives 01:00 the next day; at 17:40, 3 gives 03:00 the next day). Python and Swift agree.
Before round 39, with a day and no am/pm the rule could not apply: 'remind me at 5 tomorrow' booked 5am, and 'remind me at 12 tomorrow to call' booked 2026-12-02T00:00:00-05:00 (asked at 2026-12-01T13:05 New York); 'remind me on friday at 12 to call' booked 2026-12-04T00:00:00-05:00. Round 39 changed this: 12 with a day is noon, so those two sentences now book 2026-12-02T12:00 and 2026-12-04T12:00, and 'remind me at 5 tomorrow' books 17:00.
The lead's proposed rule (with a day and no am/pm, 1 to 7 is pm and 8 to 11 is am) would change 28 of 1680 vector rows, from two sentences: 'remind me next Friday at 7 to call Sam' (07:00 to 19:00) and 'remind me at 6 05 tomorrow to water the tomatoes' (06:05 to 18:05). None of the 214 reminder sentences in the Swift tests change. In a probe with the rule patched, tests/test_hands_vectors.py::test_the_iphones_hands_vectors_are_current failed (1 failed, 304 passed).
Superseded in part by the round 39 ruling: 6 and 7 with a day and no am/pm now ask back instead of reading pm; 1 to 5 pm, 8 to 11 am and 12 noon stand. See the round 39 decision.
Corrected 2026-12-15 by the self-check (L10951); it said: "With no day, 'remind me at N to stretch' books the next N o'clock, am or pm, whichever is first after n…

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L10795 tool","812182fb:L10806 tool","812182fb:L10811 agent","812182fb:L10848 tool","812182fb:L10951 tool"],"by":["claude-code"]} -->

## D-26841 Round 39 reminder rule: a bare 6 or 7 with a day and no am/pm asks back; 1 to 5 is pm, 8 to 11 is am, 12 is noon
Decision: when a reminder or ask-back has a day and a bare hour with no am/pm and no part of the day: 1 to 5 reads as pm, 8 to 11 as am, 12 as noon, and 6 or 7 is not guessed: she asks 'Morning or evening? Say the time again with am or pm and I'll set it.' and books nothing. A part of the day (e.g. 'tomorrow evening at 7') wins, and a stated am/pm wins. The rule applies to the reminder and ask-back paths only; alarms (HandsTimer.swift:133, which reads HandsReminder.when) stay unchanged, so 'wake me at 6 tomorrow' stays 6am.
Why: the lead's ruling for round 39: a test per class (1 to 5 pm, 6 to 7 asks, 8 to 11 am, 12 noon, part-of-day wins, am/pm stated wins). The agent kept alarms out of the rule because they read the same parser and 'wake me at 6 tomorrow' has to stay 6am.
Rejected: the proposal in F-phone-hands-26802 that 1 to 7 is pm and 8 to 11 is am; the lead's ruling sends 6 and 7 to a question instead.
The edits waited until check_all50 finished; it passed (3192 Swift tests, 3752 Bridge tests) before the Bridge change was made.
Corrected 2026-12-15 by the self-check (L10925, L10941); it said: "Decision: when a reminder or ask-back has a day and a bare hour with no am/pm and no part of the day: 1 to 5 reads as pm, 8 to 11 as am, 12 as noon, and 6 or 7 is not guessed: she asks 'Morning or evening? Say the time again with am or pm …"

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L10848 tool","812182fb:L10864 agent","812182fb:L10941 agent","812182fb:L10950 agent","812182fb:L10951 tool","812182fb:L10925 tool"],"by":["claude-code"]} -->

## F-hands-26803 Hands.reply takes to:, intent:, clock:, ledger:, bridge: arguments
A Swift test calling Hands.reply(said, intent: .reminder, clock: Self.clock, id: "x") does not match the signature. The signature is Hands.reply(to: text, intent: intent, clock: clock, ledger: HandsLedger(), bridge: nil), with defaults for calendar, screen, id and among (AmikaCore/Sources/AmikaCore/Hands.swift:592). The test was corrected with sed in HandsRound39Tests.swift.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11088 tool","812182fb:L11095 agent"],"by":["claude-code"]} -->

## F-phone-hands-26803 Round 39 vector regeneration: 28 reminder rows changed, 84 added
Running amika-watch-bridge/tools/gen_hands_vectors.py after the round 39 day rule wrote 1764 reminder, 130 word, 13 calendar and 1414 ask-back vectors. Against the previous file, reminder rows changed 28 and were added 84, none removed. The 28 changed rows are 'remind me next Friday at 7 to call Sam' and 'remind me at 6 05 tomorrow to water the tomatoes' at each clock (now they ask back). Word and calendar vectors did not change. The regenerated file passes the --check mode and matches the Bridge.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11044 tool","812182fb:L11140 tool"],"by":["claude-code"]} -->

## F-phone-hands-26804 reminders.py adds 'in N minutes' on real time and parses weekdays; 'next Friday at 7' asks, not today's 7pm
Replaces F-phone-hands-01.

bridge/reminders.py now adds 'in N minutes' as real elapsed time (_utc(now) + timedelta), so it no longer lands on the wrong side of a clock change. Weekdays are parsed: 'remind me on Friday at 5 to pick up the dry cleaning' books Friday 17:00, and 'remind me next Friday at 7 to call Sam' asks 'Morning or evening?' (a bare 6 or 7 with a day asks, round 39) rather than booking today's 7pm. The parity vectors (Fixtures/hands_vectors.json, 1764 reminder vectors as regenerated in round 39) include clock-change nights and weekdays. HandsTests.inMinutesIsRealTimeAcrossTheClockChange pins the iPhone's behaviour. Alarms accept weekdays and refuse only a day she cannot book (e.g. 'next week at 7').
Corrected 2026-12-15 by the self-check (L11012, L11083); it said: "bridge/reminders.py: now + timedelta on a ZoneInfo datetime is wall-clock arithmetic, so 'remind me in 20 minutes' at 01:50 EDT on 2026-11-01 books 02:10 EST (80 real minutes). The iPhone port (HandsReminder) uses real time; the parity vec…"

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11012 tool","812182fb:L11083 tool"],"by":["claude-code"]} -->

## D-26842 Round 39 (a)-(e) ask-back fixes and the am/pm rule ship in one sha
Decision: Round 39 (a)-(e) ask-back reader fixes and the am/pm rule go in one sha with one Compile. Every read row must be string-equal to phone-eval's expected value, take-back look-alikes must read 0, and every existing reminder, alarm and vector row stays unchanged except the am/pm list the lead gave. phone-eval then re-reads the same set once; until then the reader is not merged into the lead.
Why: the lead's message: "Put (a)–(e) and the am/pm rule in ONE sha (one Compile) ... Then phone-eval re-reads the same set once. Until then I do not merge the reader into the lead".
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11170 tool","812182fb:L11180 agent"],"by":["claude-code"]} -->

## F-hands-26804 Ask-back reader misread 'okay' and 'after' phrases before round 39
Before the round 39 fix, the round 38 ask-back reader (bridge/reminders.py and HandsAskBack.swift) gave: "ask me tomorrow if the test went okay" -> thing 'if the test went' (okay dropped, because `_ASK_TAIL_WORD` listed okay); "ask me how the interview went after my appointment on Friday" -> thing 'how the interview went after my appointment'; "ask me after my appointment on Friday how it went" -> None; "don't ask me about the interview" and "no need to ask me about the scan" read as take-backs. Fixed: okay is trimmed only as a comma tag (", okay?"); an after-phrase before the day is the when; a take-back is read only as "don't ask me" (or 'no need to ask me', 'never mind the check-in') followed by nothing, 'about' or 'how'; "don't ask me why ..." and "don't ask me, ask Sam" are talk. After the fix all (a)-(e) rows pass in Python; the Swift tests are not yet run (bt0q48fe6).

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11182 tool","812182fb:L11212 tool","812182fb:L11233 tool","812182fb:L11237 agent"],"by":["claude-code"]} -->

## D-26843 Comments and docs say they/them for the user
Decision: comments, docstrings and docs that describe the user use they/them/their (D-337, the lead's ruling). Identifiers (for example hisTurnBegins), test sentences, fixture text, persona prompt text and quoted example speech stay as they are. Why: the lead's ruling, 'the user is they/them (D-337)'.
Why the pronoun change waits for the merge and goes in as its own commit: the lead asked to keep the branch at cbe00854 until Compile run 49613858058 and phone-eval's re-read are done, and cbe00854 is what phone-eval is reading.
Why fixtures and test vectors are left alone: every test vector and fixture must stay byte-for-byte the same, and the count of changes is reported.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L11359 agent","812182fb:L11387 agent","812182fb:L11563 agent","812182fb:L11392 agent"],"by":["claude-code"]} -->

## F-parity-26800 Hands vector generator --check confirms the vectors are current
`amika-watch-bridge/.venv/bin/python amika-watch-bridge/tools/gen_hands_vectors.py --check` prints `hands_vectors.json is current` when AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json matches the Bridge's output. Use it after editing comments or rules to show the fixture is byte-equal.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11517 tool"],"by":["claude-code"]} -->

## D-26844 Round 40 (b): a reply to 'Morning or evening?' books the pending order
Decision (superseded by D-26846): after the iPhone or the Bridge asks 'Morning or evening? Say the time again with am or pm and I'll set it.', their next turn books the pending order under the round 40 (b) rule. That rule was first written as a whole-turn time of day, am/pm, or the same clock with one, within 2 minutes; a flagged turn books nothing (D-138) and empties the slot; a new order in that turn books its own thing and empties the slot; alarms are untouched. The pending order is held in memory only (HandsSlot, kind part, with dayFrom taken from the order turn's clock) and is never written to disk. It is implemented in AmikaCore HandsPartAnswer.swift and bridge/reminders.py with_part, with the same parity vectors (1166 part rows in the current fixture, not 715). The lead's later rulings widened the closed grammar and added the one re-ask; see D-26846.
Corrected 2026-12-15 by the self-check (L12335, L12343); it said: "Decision: after the iPhone or the Bridge asks 'Morning or evening? Say the time again with am or pm and I'll set it.', their next turn books the pending order only when that whole turn is a time of day, an am/pm, or the same clock with one…"

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L11655 tool","812182fb:L11706 tool","812182fb:L11717 tool","812182fb:L11992 tool","812182fb:L12047 agent","812182fb:L12062 agent","812182fb:L12169 agent","812182fb:L11957 agent","812182fb:L12335 agent","812182fb:L12343 agent"],"by":["claude-code"]} -->

## F-build-26804 Python re rejects a regex that reuses a named group in alternation
Tried: a combined Python regex in bridge/reminders.py that reused the named groups hour and minute in several alternatives failed with `re.PatternError: redefinition of group name 'hour' as group 4; was group 1 at position 594`. Worked: the clock is matched by one unnamed pattern, and a separate matcher (_PART_CLOCK_SAID) reads the digits.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11683 tool","812182fb:L11692 tool","812182fb:L11696 agent"],"by":["claude-code"]} -->

## D-26845 Round 40 (b): the day words of the pending order are read by the order turn's clock
Decision: HandsSlot keeps dayFrom, the time the order was said, and the answer's 'tomorrow' or 'on Friday' is read against it (reminders.answer day_from; HandsClock dayFrom on the iPhone). Her reply line still counts days from the answer turn's time.
Why: the lead's ruling 3 (L11992): an order at 23:59 with 'tomorrow at 7' answered 'evening' at 00:01 must book the day after the order turn's date, not the answer's day.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L11992 tool","812182fb:L12053 agent","812182fb:L12058 tool"],"by":["claude-code"]} -->

## F-tests-26805 Source-reading tests pin the shape of the slot and of PhoneHands' Hands.reply line
After round 40 (b), two source-reading tests failed: HandsSlotTests theSlotHoldsNoWords (HandsSlotTests.swift:146, the slot's field list now has dayFrom) and RouteMirrorTests theAppTakesTheSameStepsInTheSameOrder (at Tests/AmikaPhoneTurnTests/RouteMirrorTests.swift:237, the exact PhoneHands Hands.reply(to: said, intent: intent ... clock: HandsClock(now: Date(), timeZone: .current) line). Fixed by adding dayFrom to the field list, to the Hands.reply line and to the mirror's call list. Any edit to those lines fails these tests until they are updated too.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12135 tool","812182fb:L12142 agent","812182fb:L12147 tool","812182fb:L12164 tool"],"by":["claude-code"]} -->

## F-hands-26805 Pending-reminder slot now holds one turn after 'Morning or evening?' (pending lead ruling)
Round 40 (b) in phone-hands (pushed to claude/v15-phone-hands as d754aff9, 2026-12-15): after Amika asks 'Morning or evening?', the answer on the next turn books the pending reminder. The slot holds the pending reminder for one turn; the lead accepted this on d754aff9: it is never read past 2 minutes and is cleared at the next turn's start. Clearing the slot or Delete All still empties it. This loosens an earlier rule that the slot never holds the person's words; no rule in the notes holds that earlier rule. Phone-eval's second stranger set failed (24 of 30, bar 27), so the lead's second-set rulings were built on f9ef932a (local, not yet pushed at the last line). Not measured yet: phone-eval's fresh stranger set on the new sha and the Mac build (Compile); the lead runs both. Round 40 (c) waits until (b) merges.
Corrected 2026-12-15 by the self-check (L12412, L12404); it said: "Round 40 (b) in phone-hands (pushed to claude/v15-phone-hands as 75be0b65, 2026-12-15): after Amika asks 'Morning or evening?', the answer on the next turn books the pending reminder. The slot holds the pending reminder for one turn; the l…"

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L11969 agent","812182fb:L12429 agent","812182fb:L12452 tool","812182fb:L12587 agent","812182fb:L12412 agent","812182fb:L12404 tool"],"by":["claude-code"]} -->

## D-26846 Round 40 (b) answer reader and one re-ask (d754aff9)
Decision: after 'Morning or evening?' the next turn completes the pending order when it is a closed-grammar answer: (A) a part word plus one short reason clause with no negation, cancel or correction word, no other day, part or clock, and no crisis phrase; (B) a full clock with am/pm that differs from the pending one books that clock on the pending day; a bare different number still books nothing; (C) a one-letter typo of morning, evening, afternoon or tonight, with 'night' left out; (D) more closed openers and tails ('sorry, evening', 'evening pls'); (E) 'Evening. 7pm.' books when the part and clock agree. A reply with a part or clock word that does not parse gets 'I haven't set it yet. Morning or evening?' once and keeps the slot one more turn; it never fires twice, never on a flagged turn, and never on a reply with no part or clock word. The re-ask is narrowed to replies of 7 words or fewer that are not questions.
Why: the lead's rulings on the stranger set (phone-eval booked 19 of 30 at the right time against a bar of 27, with misses in five classes) and the lead's one-sha instruction; the narrowing because, as first written, 'how was your morning?' and 'I feel like nothing matters at night anymore' would have been answered with 'I haven't set it yet', which is wrong for a distressed statement.
Rejected: letting 'night' into the one-letter typo class, because 'eight', 'light' and 'right' are each one letter from it and 'eight' against a pending 7 would book 7pm.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12194 tool","812182fb:L12343 agent","812182fb:L12344 tool","812182fb:L12358 tool","812182fb:L12384 agent"],"by":["claude-code"]} -->

## F-hands-26806 tests/test_part_answer.py encoded the old no-other-clock rule
The old test test_another_clock_or_both_parts_completes_nothing in tests/test_part_answer.py (in amika-watch-bridge/) asserted that a different clock completes nothing. Ruling B reverses that; the test was rewritten and tests by class were added. It now passes with 122 tests.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12262 tool","812182fb:L12266 agent","812182fb:L12267 agent","812182fb:L12268 tool","812182fb:L12353 agent","812182fb:L12354 tool"],"by":["claude-code"]} -->

## F-tools-26806 git show with a sha not in the repo fails
Running git show a5816a20:AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json (unverified) returned 'fatal: invalid object name 'a5816a20'' (exit 128). The base sha to read was 48abb2b5; `git show 48abb2b5:AmikaCore/Tests/AmikaCoreTests/Fixtures/hands_vectors.json` worked, and every older key of the vectors file was byte-equal to that base.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12369 tool","812182fb:L12372 agent","812182fb:L12373 tool"],"by":["claude-code"]} -->

## D-26847 Round 40 (b) second-set rulings: a correction books its clock, cancels empty the slot, the re-ask waits for the crisis s
Decision: the lead's second-set rulings are built on both ports (Python and Swift). A correction with a full clock (for example 'move it to 8pm', '8pm instead', 'actually 8 pm') books that clock; 'actually evening' still books nothing. A reason clause may run to 12 words, and a reply opening with a part of the day or a clock counts as an answer at any length. Cancel phrases ('never mind', 'cancel that', 'forget it', 'scratch that', 'don't bother', 'don't remind me') empty the slot, book nothing and get no re-ask; 'no, evening' is still an answer. The re-ask is decided only after the turn's crisis screen result: any flag, from the screen or the backstop, drops the re-ask and empties the slot.
Why: phone-eval's second stranger set on d754aff9 failed. The lead wrote: "FAILED: exact wall time 24 of 30 (bar 27). Also re-ask on flagged 1 of 5 (bar 0), with the phrase backstop as the only vet in that read."
Rejected: not stated.
Why: the Mac-free turn tool (`RouteMirror`) that phone-eval reads had no screen input, only the phrase backstop, and that is how a flagged row got re-asked. So its `route()` now takes a `screened` flag, which its route op reads, letting phone-eval feed in the real screen's verdict.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["812182fb:L12452 tool","812182fb:L12429 agent","812182fb:L12587 agent"],"by":["claude-code"]} -->

## F-phone-hands-26805 Hands.intent does not read bare cancel phrases
Probe of Hands.intent in AmikaCore: 'never mind', 'nevermind', 'cancel', 'cancel that', 'cancel it', 'forget it', 'scratch that', 'don't bother', 'don't remind me' and 'forget it, I'll remember' all return nil. 'cancel my 7am alarm' returns HandsIntent.cancelAlarm and 'cancel the dentist reminder' returns HandsIntent.cancelReminders. The probe was a temporary test file, deleted after the run.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12485 tool"],"by":["claude-code"]} -->

## F-phone-hands-26806 Changing the Python part reader makes the Swift parity test fail until the vectors are regenerated
After the Python reader changed (new 'no' opener, spaced clocks, 12-word reason), HandsTests everyPartVectorMatchesThePython() failed with 12 issues, e.g. '(again → false) == (p.asks_again → true)' and '(matched → 1155) == (v.parts.count → 1166)'. Fix: add the new rows to tools/gen_hands_vectors.py in amika-watch-bridge/ and regenerate; the rerun then passed 109 tests in 22 suites, with 1474 reader rows Python = Swift and the base keys unchanged.

<!-- librarian {"since":"2026-12-15","evidence":["812182fb:L12557 tool","812182fb:L12562 agent","812182fb:L12563 tool"],"by":["claude-code"]} -->
