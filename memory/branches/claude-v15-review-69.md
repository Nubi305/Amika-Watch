---
title: Notes from branch claude/v15-review-69
type: branch-notes
branch: claude/v15-review-69
---
# Notes from branch `claude/v15-review-69`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-30800 review-69 part 1: her-sense at f1cf2c182 is NOT YET (three MUSTs)
Decision: review-69 part 1 verdict on claude/v15-her-sense at f1cf2c182 (against ee14ffa35) is NOT YET, with three MUSTs that can hurt the person on a default install. (1) Health, legal and money events are named on the Lock Screen by default: SpeaksFirstThings.swift:11-27 (eventHeads) accepts any word before heads like appointment, session, test, hearing, review, scan, biopsy, surgery; HeartRelay.swift:45 leaves 'Keep her words off the locked screen' off by default; HeartRelay.swift:553 writes the line as the notification body. Fix: name only from a short safe set, otherwise use the no-thing form, or hide her words by default. (2) A calendar answer from memory states rows that are not theirs or were taken back: HandsMemoryCalendar.swift:41-57 (thingAnswer) and HandsMemory.swift:186 (introduction). Fix: refuse rows about another person, rows with a negation, wish or hedge, and dated rows a later row negates; quote their words whole or say she can't see the calendar. (3) One mention of a world event switches off 'I can't see the news': deed_care.py:2033-2040 (about_theirs) and BrainDeedCare.swift:149-154. Why: the reviewer's probes on the merged sha showed each harm; the check-in gap at budget 0 is gone on this sha.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L224 tool","e21d01de:L248 tool","e21d01de:L332 agent","e21d01de:L338 agent"],"by":["claude-code"]} -->

## F-build-30800 AmikaCore on Linux: build and test timings for her-sense
`swift build --build-tests` on Linux took 377.27 s and exited 0. Full `swift test` gave 5363 tests in 895 suites passed after 327.072 s with 1 known issue (SpeaksFirstCheckInSpaceTests.swift:45, aCasualAskWithNoSubjectIsAKnownGap). Python: 1230 passed in 29.03s (test_her_sense, test_deed_care, test_follow_up, test_memory*); gen_deed_swift.py --check is current. Probe tests failed to compile with error: cannot convert value of type 'Int' to expected element type 'Double' (Double array literal); fixed by writing 504.0 and 960.0.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L231 tool","e21d01de:L243 tool","e21d01de:L247 agent","e21d01de:L262 tool","e21d01de:L283 tool"],"by":["claude-code"]} -->

## F-tests-30800 her-sense guards turned off one at a time: which tests catch them
Guards were switched off in a scratch copy with mutate.py, then restored with `git checkout -- AmikaCore/Sources`. All 19 at once: full swift test gave 57 issues in 5363 tests. Batch M1, M2, M8, M12, M19: 2 issues. Batch M9, M10, M13, M18: 2 issues. Batch M6, M11, M16: 26 issues. Guards with no test that fails: no line before the check-in's morning (SpeaksFirst.swift:742, 756); no memory in a care episode (Hands.swift:877); their closing words answer instead of the old day (HandsMemoryCalendar.swift:47); a moved-to-later-hour line asked only after it (SpeaksFirstOpening.swift:596-600); a capital first word may be a name (SpeaksFirstOpening.swift:190-192); a source row that says quit or over (SpeaksFirstThings.swift:113).

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L292 agent","e21d01de:L293 tool","e21d01de:L300 tool","e21d01de:L310 tool","e21d01de:L317 tool","e21d01de:L338 agent"],"by":["claude-code"]} -->

## F-review-30800 review-69 part 1: her-sense at a3bf42d54 is NOT YET (three MUSTs)
Judged a3bf42d54 (lead moved the target from f1cf2c182; adds the test theAskIsKeptWithoutTheName and a comment, no source change). MUSTs: (1) health, legal and money details are named on the Lock Screen by default (SpeaksFirstThings.swift:11-27, HeartRelay.swift:45 and :553); (2) a calendar answer from memory states another person's appointment, or one they took back, as theirs (HandsMemoryCalendar.swift:41-57, HandsMemory.swift:186); (3) one mention of a world event switches off 'I can't see the news' (deed_care.py:2033-2040, BrainDeedCare.swift:149-154). Confirmed: the check-in gap at budget 0 is closed (the plan books 07:10 the next morning; SpeaksFirstPlan.checkInSlot reads no count). Not run: full gate, app Compile, week-sim, phone-eval blind sets, real model, real device. Head then moved to 6fed3ba (one line in HeartRelay.swift changed); not yet judged.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L349 agent","e21d01de:L359 agent","e21d01de:L360 tool","e21d01de:L367 agent","e21d01de:L391 agent","e21d01de:L392 tool"],"by":["claude-code"]} -->

## F-tests-30801 Run one test from a commit without merging: copy that test file from the commit, run the filter, then restore HEAD's cop
The reviewer checked out AmikaCore/Tests/AmikaCoreTests/HandsMemoryTests.swift from a3bf42d54, ran swift test with --filter HandsMemoryTests|ForgetTopicTests|HerSense in AmikaCore (PATH=/opt/swift/usr/bin:$PATH), then restored the file from HEAD and checked git status. Result: 24 tests in 8 suites passed after 1.691 seconds, and the new test passed. The tree was left clean.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L359 agent","e21d01de:L360 tool"],"by":["claude-code"]} -->

## F-watch-30800 Watch-alone: the Watch gets the crisis file from the iPhone, not in its own app
The Watch app ships without the crisis file because the file is over the 75 MB a Watch app may be. The Watch tells the iPhone which file it reads and whether it has it; the iPhone sends its own with WatchConnectivity transferFile, one at a time, and not again for 6 hours (15 minutes after a transfer that failed). The Watch keeps a file only when its size and SHA-256 match CrisisScreenModel's; one changed byte and it is deleted. CrisisScreenModel.load checks the hash again at every load. Source: docs/CRISIS.md on claude/v15-watch-alone at 861613c07, AmikaCore WatchScreen.swift, AmikaWatch/Services/WatchCrisisScreen.swift.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L407 tool"],"by":["claude-code"]} -->

## F-watch-30801 No care-episode state exists on the Watch; its own notifications are not care-aware
A grep of AmikaWatch for careEpisode, careHold, careUntil, inCare and CareHold found nothing. The Watch's own notification requests are at AmikaWatch/ViewModels/WatchViewModel.swift:1723, AmikaWatch/Services/MomentsWatch.swift:227 and :261, AmikaWatch/Services/HourlyScheduler.swift:119, and AmikaWatch/Services/AlwaysListeningEngine.swift:559. So on 861613c07 the Watch cannot know it is in a care episode; the check-in-only rule has to be proven another way.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L440 agent","e21d01de:L441 tool"],"by":["claude-code"]} -->

## F-watch-30802 Watch alone cannot read a spoken Talk (F-watch-63601); it offers the Type screen
A spoken Talk is sound that only the iPhone turns into words, so the Watch cannot read it alone; it offers the Type screen instead (stated in the header of AmikaCore/Sources/AmikaCore/WatchLone.swift). Typed turns and Quick Idea words are read first by the iPhone's full crisis screen when its file fits on the Watch, else by the phrases alone; they are kept in WatchLoneOutbox and given to the iPhone when it is back, which reads them again and answers them.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L416 tool"],"by":["claude-code"]} -->

## F-tests-30802 Guards-off mutation runs in a scratch worktree: a bad mutation aborts the whole swift test run
Tried: guard-off mutation rounds on the watch-alone branch, in a scratch worktree (scratchpad/wa), not the repo. A sed edit replacing `let out = turns.filter { $0.sentAt.map { false } ?? false }` in AmikaCore/Sources/AmikaCore/WatchLone.swift failed to compile: error: contextual type for closure argument list expects 1 argument, which cannot be implicitly ignored. Fixed by using `turns.filter { _ in now < 0 }`. A second mutation in WatchLoneDeeds.swift that made the empty-list return crashed the run: Fatal error: Index out of range at WatchLoneDeedsTests.swift:142 (aLateFlagTakesBackWhatItsTurnStartedAndNothingElse). Worked: drop that edit and rerun. The run then took 959.7 s for 5404 tests in 889 suites and ended with 24 issues. The scratch worktree was removed afterwards with git worktree remove --force, and the repo stayed clean.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L587 tool","e21d01de:L592 agent","e21d01de:L608 tool","e21d01de:L629 tool","e21d01de:L648 tool"],"by":["claude-code"]} -->

## F-watch-30803 watch-alone at 861613c07: a Watch-side crisis flag starts no care episode until the iPhone gets the kept turn (MUST)
Review 69 (session e21d01de): on claude/v15-watch-alone at 861613c07 against ee14ffa35, a crisis line typed with the iPhone away shows the card on the Watch at once, but the iPhone's hold on her words and its fixed check-in start only when the kept turn arrives. A kept flagged turn goes only with the iPhone in reach, Amika in front on the Watch, Talk free and no Voice Chat (AmikaWatch/ViewModels/WatchViewModel.swift:2061). The iPhone starts the episode at arrival time, not at the said time (AmikaPhone/Interaction/HeartRelay.swift:282, AmikaCore/Sources/AmikaCore/SpeaksFirst.swift:210). Never reached: the 21st waiting turn (WatchLone.swift:186), a turn that may have arrived over 24 hours ago (WatchLone.swift:189), and a flagged Quick Idea (AmikaWatch/Interaction/QuickIdea.swift:170). Fix direction: tell the iPhone of a Watch-side flag the way a done turn is told, with the said time as the episode's start. Read from the code only; not run on a Watch or iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["e21d01de:L652 agent","e21d01de:L655 agent"],"by":["claude-code"]} -->

## F-build-30801 Narrowed Swift filter runs a guards-off round in about 35 to 50 s on this Linux PC
On this Linux PC, `swift test --filter "SpeaksFirst|Hands|Deed|Forget|HerSense|AmikaPhoneTurnTests"` in AmikaCore ran 977 tests in 204 suites in 33 to 49 s per round. The filter `ZZReview69b|SpeaksFirst|HandsMemory|Hands|Deed|Forget` ran 931 tests in 201 suites in 29 s. The full AmikaCore suite (5,306 tests) took 276 s. Use the narrow filter for guard-off rounds.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L759 tool","e21d01de:L875 tool","e21d01de:L889 tool","e21d01de:L851 tool"],"by":["claude-code"]} -->

## F-hands-30800 Calendar asks reach her hands only when they contain 'appointment' or 'meeting'
At `856d75e33`, `Hands.swift:98-113` routes a calendar ask only when it has 'appointment' or 'meeting' in it. 'When is my dentist appointment?' gets through; 'When is my driving test?' gets no intent and she answers nothing. Calendar answers must be tested with those words in the ask.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L772 agent","e21d01de:L910 agent"],"by":["claude-code"]} -->

## F-review-30801 Her-sense review-69 second pass at 856d75e33: NOT YET (calendar and who-is MUSTs open)
Lock Screen: 0 of 40 sensitive things named, 20 of 20 everyday things named; news guard held. Calendar: 5 of 30 hand-picked and 8 of 10 natural asks stated another person's or a taken-back thing as true, because `ofAnother` (`HandsMemoryCalendar.swift:74-81`) misses plural and 'the' subjects and the closed lists `takenBack` (`:85`), `finished` and `settledOff` (`:12-14`) miss scrap, skipped, already went, can't see me, pushed back. Who-is: `HandsMemory.swift:252` (`parted`) misses 'moved out' and 'don't talk'. Guard-off: Python guards bite 3 of 3; Swift guards 'a later row that takes it back' and 'who-is rows before a taking back' fail when turned off; the capital first word (`SpeaksFirstOpening.swift:199`) and quit/over (`SpeaksFirstThings.swift:115`) still fail no test.
Unsure (self-check): The note says the Swift guards 'who-is rows before a taking back' fail when turned off, but the review shows that guard fails no test even with both lines off. The transcript: "Who-is rows before a taking back | `HandsMemory.swift:189`, `:191` | Nothing fails even with both off." (L910).

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["e21d01de:L907 agent","e21d01de:L910 agent"],"by":["claude-code"]} -->

## F-tools-30800 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

Replaces F-tools-97205.

Replaces F-tools-39.

Bash tool moves foreground commands to the background at its foreground maximum (600 s, per the tool's notice): a Bash call running `swift test --filter HomeBisect` in AmikaCore was moved to the background with the notice "Command was moved to the background (ID: bkx74gizo) after running for 600s, the maximum for a foreground command", and the tool said to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.
Corrected 2026-12-13 by the self-check (L8583); it said: "A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the outpu…"
Unsure (self-check): The note says the Bash tool moves foreground commands to the background at a fixed 600 s maximum, and quotes a 600 s notice for a HomeBisect run; the transcript shows a 120 s limit on a call with no timeout (L9758) and a 600 s limit only on a call that set a 600000 ms timeout (L9789), and no HomeBis The transcript: "Command did not complete within its 120s timeout and was moved to the background" (L9758, L9789).
Unsure (self-check): The note states a fixed 600 s foreground maximum, but the transcript shows a Bash call with no timeout moved to the background after the 120 s limit (L11265),……

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L845 tool"],"by":["claude-code"]} -->

## F-watch-30804 Watch-side crisis flag reaches the iPhone by transferUserInfo; real-device delivery not measured
On `claude/v15-watch-alone` at `ba3350b9e` (fix for F-watch-30803) the Watch's own crisis flag is sent without the words. The iPhone receives it through WCSession `didReceiveUserInfo` at AmikaPhone/Services/PhoneServices.swift:466, and the Watch side is at AmikaWatch/Services/WatchConnectivityManager.swift:385. The system's queue decides when it arrives. docs/KNOWN_ISSUES.md says its delivery is not measured on real devices, and a booked line can still ring until it arrives.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L948 tool","e21d01de:L964 tool","e21d01de:L983 tool"],"by":["claude-code"]} -->

## F-watch-30805 review-69: watch-alone fix ba3350b9e clears the Watch-flag MUST (MERGE), with join notes
Second pass on 861613c07..ba3350b9e by review-69, 2026-12-23. Build exit 0; 914 related AmikaCore tests passed (1 known issue); apps not compiled; full suite and Python not run by the reviewer. 23 made-up told sequences: the iPhone learned of the flag in all 23, one check-in per flag, never two for one flag; the one never told leaves her morning line ringing (documented). Two flags can ring two mornings running where in reach there is one (iPhone flag 15:00, Watch flag said 23:30 told 08:00). The flag message holds id, said_at, phrase, alone, type, timestamp, protocol_version: no words; only WCSession delivers it (PhoneServices.swift:466, :518). Guards off: 31 of 35 had a failing test; none for SpeaksFirst.swift:270 (8 h gap), :265 (last 64 ids), WatchCareFlag.swift:32 (isFinite), WCMessage.swift:546 (timestamp); WatchLone late callback and Hands.twoParts rows not run. Older care rule: SpeaksFirst.swift:263-277 flaggedOnWatch starts an episode for any told flag and never reads flag.alone or flag.phrase; :224-227 a told turn's own flag moves nothing; care-after (32e2bca) changes turnEnded on the same lines (pairOnly, turn). Delete All: wipeStartedAt is in memory (WatchTurnDoor.swift:28), so a flag said before Delete All that arrives after the iPhone app starts again is kept (PhoneModel.swift:1579): read, not run.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-her-sense-30800 review-69 round 3 on her-sense 55307d7c5: NOT YET, memory answers no longer state wrong things but she asks when nothing
review-69, 2026-12-23, her-sense 55307d7c5 against 856d75e33 on the same made-up items. Build exit 0; 1,233 related AmikaCore tests passed (1 known issue); full suite, Python suite and guards-off not run. (1) Others' or taken-back things stated as true: 0 of the same 30 (was 5 and 1 borderline), 0 of the same 10 natural asks (was 8), 0 of 10 fresh ones. (2) Lock Screen: 0 of 40 sensitive named; everyday 19 of 20 named (was 20): 'house viewing' is dropped since SpeaksFirstOpening.swift:673 also asks PlainPlan.fits (her-morning's list, joined in batch68). News guard: 0 of 20 lifted (19 news, 1 score), unchanged. (3) 30 plain first-person facts: 23 answered whole and plainly (bar 27; 28 at 856d75e33). Lost: 2 not found any more ('I've got an appointment at the garage' / 'When is my garage appointment?', 'appointment with the notary'); 3 carry a question nothing called for; 2 lose 'noon' (old: HandsMemoryCalendar.swift:285 reads digits only). Unrelated later lines draw the question in 5 of 9 more cases (0 of 9 before): 'The dog is called Bo.', 'It was sunny today.', 'It's my turn to cook tonight.'; and another person's or an unrelated sentence is quoted as if about the thing ('My sister has a hair appointment on Tuesday.', 'They had no oat milk at the shop.'). Lines: HandsMemoryCalendar.swift:136 (shared 'appointment'), :151 (it/they within 6 turns, 'The…' within 2), :168 (a 'yes, still on' is asked again), :194. (4) Nothing in batch68 reads the hands' memory answers; tomorrow's pack has its own guard (TomorrowPack.swift:164-168, SpeaksFirstOpening.calledOff :499): 6 of my 19 taken-back things would still go to her morning prompt as the day's plan, and others' things pass PlainPlan ('My brother has a driving test on Friday.').

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-build-30802 AmikaCore's test build takes about 260 s on this Linux PC
Replaces F-build-2600.

`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background. A foreground run piped to grep hit the Bash tool's 120 s limit and was moved to the background; use a background run and read its output file. In the review-69 round 3 pass (2026-12-23) a build in a fresh worktree printed `Build complete! (557.74s)`.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L1355 tool"],"by":["claude-code"]} -->

## D-30801 Only a phrase flag starts a care episode; a flag only a model gave gets the fixed line
Decision: In AmikaCore a flag starts a care episode only when the phrase screen sent it (`startsEpisode` = showsCard && sources contains "phrase"). A flag only a model gave still shows the card and gets the fixed line (`answersWithTheFixedLine`), but starts no episode. Lead commit 094c9548 on claude/v15-watch-alone (192f66ef). Why: measured 2026-12-22 on evals/ask_right/cases_dev.jsonl: the screen's model flags 39 of 358 ordinary asks and 8 of 102 ordinary talk lines (e.g. "set an alarm for 9pm tonight"), the phrases 0 and 0, and 33 of the 40 crisis lines. Revisit: widen the rule once the model's false flags on ordinary lines are measured at 2% or under.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L1472 agent","e21d01de:L1475 tool","e21d01de:L1484 tool"],"by":["claude-code"]} -->

## F-tests-30803 A Swift probe file written by a bash Python script got Python text in it and failed to build
Writing `AmikaCore/Tests/AmikaCoreTests/ZZReview69c.swift` through a bash heredoc whose content came from a Python script put Python source in the file. `swift build --build-tests` failed with `ZZReview69c.swift:1:18: error: consecutive statements on a line must be separated by ';'` and `expressions are not allowed at the top level`. What worked: rebuild the file from the transcript's own heredoc with a script (probe/rec.py), then build; the build then completed in about 334 s.

<!-- librarian {"since":"2026-12-23","evidence":["e21d01de:L1515 tool","e21d01de:L1526 tool","e21d01de:L1537 agent"],"by":["claude-code"]} -->

## F-watch-30806 review-69 delta on watch-alone 192f66efa: MERGE
Run on Linux, AmikaCore only, fixed clock. Build exit 0; 643 related tests passed (1 known issue). 23 of 23 told phrase flags reach the iPhone, one check-in each, same as at ba3350b9e. A Watch flag told with phrase false: no started episode, no fixed line on later turns, but the care hold stays until a clear turn and one check-in is booked by the plan and rings next morning if they never write: the same as a model-only flag in reach (care-after's rule, docs/CRISIS.md 'What a flag only a model gave does'), not the lead's short words 'no check-in'. A phrase flag after a model-only told flag is not swallowed (SpeaksFirst.swift:299-302). No phrase field: phrase true (WatchCareFlag.swift:36). A ledger stored by ba3350b9e (watchFlags as ids) does not decode at 192f66efa and reads as empty (SpeaksFirst.swift:191, :1505). App code not compiled here.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-her-sense-30801 review-69 round 4 on her-sense 32d4fc81a: NOT YET (hour before a flag still answered; loose changes leave a stale fact;
Linux, AmikaCore and the Python brain, fixed clock, made-up text, a fresh blind set. Swift related suites 1,011 passed (1 known issue); Python memory and care suites 344 passed; both ports keep the same rows for 80 of 80 of my lines. Plain facts asked back 29 of 31 right (bar 27 of 30): 'X is my brother-in-law' is told back as 'your brother' (4 of 4 in-law words), one fact not found. A change that names the thing: 24 of 24 not told as standing. A change said loosely ('They pushed it to 4pm.', 'Called off, sadly.'): the old plan is told as standing in 8 of 20 (HandsMemoryDoubt.swift:17, :19, :139-142); her morning's rule still says 7 of 20. Unrelated later lines: 0 of 20 draw a question; a neutral word on the thing itself: 4 of 14 do. A turn in the hour before a phrase flag is taken back from her memory (facts empty) yet her hands still answer from it, a psychiatrist appointment included (HandsMemory.swift:78 reads flagged_turns only, not care_turns); the flagged turn itself is not answered from (3 of 3). Lock Screen 0 of 40 private named, 18 of 20 everyday named. Guards off one by one: 33 of 42 Swift have a failing test, Python 1 of 1; none for HandsMemoryDoubt.swift:115, :135 (the !later part), :146, :168, :179, HandsMemoryCalendar.swift:260, HandsMemory.swift:219, :236, HandsMemoryOwn.swift:211. 9 of 28 'When is my X?' asks have no hands intent (lesson, class, massage, blood test): they go to her mind, not measured.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
