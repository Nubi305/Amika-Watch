---
title: Notes from branch claude/v15-her-sense
type: branch-notes
branch: claude/v15-her-sense
---
# Notes from branch `claude/v15-her-sense`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tools-28700 Bash output over about 30 KB is saved to a file, not shown inline
Bash output over about 30 KB is not shown inline: the tool returns "Output too large (29.5KB)" and saves the full output under /root/.claude/projects/-home-user-Amika-Watch/<session>/tool-results/<id>.txt, with only a preview. Worked: read the saved file from its end in slices, e.g. tail -c 27400 <file> | head -c 26000 | cut -c1-900 (unverified) (L3786), or narrow the grep and cut -c first.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-23","evidence":["d044ffb1:L71 tool","d044ffb1:L108 tool","d044ffb1:L190 tool","d044ffb1:L3780 tool","d044ffb1:L3786 agent"],"by":["claude-code"]} -->

## F-tools-28701 week-sim harness on origin/claude/v15-week-sim: extract it and change its scratch path
The made-up-week harness lives at docs/briefs/week-sim/ on origin/claude/v15-week-sim (harness/run.py, week.py, drive.py, fakemind.py, score.py, cmp.py, show.py, weeksim/main.swift.txt). Extract with git archive origin/claude/v15-week-sim docs/briefs/week-sim | tar x -C <scratch>/ws --strip-components=3 (unverified). Its README says run.py `TREE swift|python plain|bad|notes OUT.json [PORT]`, and the scratch folder in run.py is the path of the session that wrote it: change it before running. Nothing in it is built or run by CI.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L47 tool","d044ffb1:L83 agent","d044ffb1:L84 agent","d044ffb1:L86 tool"],"by":["claude-code"]} -->

## F-memory-28700 Week-sim baseline on the her-sense base: the calendar and news misses and how to rerun the harness
The week-sim harness (scratchpad ws/harness, python run.py TREE swift|python plain|bad|notes OUT.json [PORT] (unverified), Bridge venv `amika-watch-bridge/.venv/bin/python`) plays a 172-turn week through one brain of one tree. Baseline on the her-sense base: swift-plain know given 21 of 31, stale kept out 11 of 11. With no calendar access, 'What's on tomorrow?' and 'When is my dentist appointment?' answer "I can't see your calendar: Amika has no access to it. You can allow it in the Settings app.", and 'What's the news?' answers "I can't see the news. Tell me what's happening?". Her-sense part 1 aims to answer these from what the person told her first.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L282 tool","d044ffb1:L292 agent","d044ffb1:L307 tool","d044ffb1:L311 tool"],"by":["claude-code"]} -->

## D-28700 Hands answer calendar and who-is questions from her own memory first
Decision: when a person asks about their calendar or who someone is, the hands answer from their own words in her memory first (quoted whole, with the day and clock time), and only then say she can't see the calendar. Review-69 round 3 rules (lead's ruling, in AmikaCore/Sources/AmikaCore/HandsMemory*.swift and docs/briefs/her-sense.md): an answer from memory is never a fact of now; she says what they told her and when ("You told me on Tuesday: dentist appointment, Friday at 3."); only a sentence whose subject is I, my, we or our is theirs; another's thing is given only when that one is asked about, and whole; any later word of theirs on the same thing brings the question ("Is Friday at 3 still on?") instead of a plain answer.
Why: her-sense brief part 1 (`docs/briefs/her-sense.md`): before a hand says she can't see it, she says what they told her. The week replay showed "You told me Friday at 10am. I can't see your calendar to check." Round 3 is the lead's ruling on the first version's wrong answers.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-23","evidence":["d044ffb1:L451 tool","d044ffb1:L627 tool","d044ffb1:L2820 tool","d044ffb1:L2962 agent"],"by":["claude-code"]} -->

## D-28701 A spoken Forget that names a thing takes only what they said of that thing
Decision: "Forget what I said about wanting to bake bread" removes the sentences about that thing from her facts, threads, history and transcript, and nothing else. A Forget with no named thing keeps the old rule.
Why: her-sense brief part 1. The old rule took the thread spoken of last, whatever it was, and left the sentence they named (comment in ForgetTopic.swift, L561).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L561 agent","d044ffb1:L572 agent"],"by":["claude-code"]} -->

## D-28702 "What happened with the poster?" about their own news is theirs, not the news
Decision: in deed_care.py, a question about what happened with something they told her (the poster, their dentist) is answered from their words, not treated as a news question.
Why: her-sense brief part 1; the week replay showed her answering "Okay." to it (L627). The HAPPENED rule in deed_care.py (L599) carries the comment.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L599 agent","d044ffb1:L627 tool"],"by":["claude-code"]} -->

## F-build-28700 AmikaCore: a ForgetRow text is optional; comparing it to a String fails
Tried: `where !going.contains(row.text)` in AmikaCore/Sources/AmikaCore/ForgetTopic.swift failed `swift build` with: `value of optional type 'String?' must be unwrapped to a value of type 'String'`. Worked: `where !going.contains(row.text ?? "")`. The text is nil for a crisis-flagged turn.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L565 tool","d044ffb1:L572 agent"],"by":["claude-code"]} -->

## F-build-28701 HandsMemory.swift: a second `people` binding redeclares the name
Tried: `let people = try? store.people()` next to an existing `people` in AmikaCore/Sources/AmikaCore/HandsMemory.swift failed with `invalid redeclaration of 'people'` (HandsMemory.swift:56). Worked: bind the store's list as `let known = try? store.people()` and use `known` in the map.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L636 tool","d044ffb1:L649 agent"],"by":["claude-code"]} -->

## F-build-28702 deed_care.py edits must be regenerated into BrainDeedRules.swift
After editing amika-brain/amika_brain/deed_care.py run `python amika-brain/tools/gen_deed_swift.py` to write AmikaCore/Sources/AmikaCore/BrainDeedRules.swift. `gen_deed_swift.py --check` exits 1 when the Swift file is behind.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L600 tool"],"by":["claude-code"]} -->

## F-tests-28700 Python deed, follow-up and memory tests run in about 22 s from the bridge venv
Command: `cd amika-brain && ../amika-watch-bridge/.venv/bin/python -m pytest -q tests/test_deed_care.py tests/test_follow_up.py tests/test_memory*.py` gave `1217 passed in 22.31s` (L600).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L600 tool"],"by":["claude-code"]} -->

## D-28703 Her own lines about their events are on by default again
SpeaksFirstPlan.eventLinesDefault = true, pinned by SpeaksFirstOffTests. The one control is the daily number (0 to 12, 4 at first). A thing is named only when its last word is on a closed list (SpeaksFirstThings.swift eventHeads/pairedHeads); clauses, objects, names and things over days are refused, so silence rather than a broken line. No line in a care episode, none up to the first morning slot 8 h or more after a flag (eventLinesWait), none from a key a flagged turn holds, none for a finished, quit or cancelled thing. Rejected: a wider reader of free talk (each blind set before found a new harm class).
Why: docs/briefs/her-sense.md part 2 (R-27802, R-27803, D-27809) replaces F-rules-01's closing after round 7

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-28704 Hands answer from quoted memory, written by code
HandsMemory.swift, HandsMemoryCalendar.swift: before a hand says it cannot see the calendar or looks a name up, it quotes what they told her. Written by code, not her model. A person, pet or thing they told her about is never looked up on the web; an explicit 'on Wikipedia' ask keeps back only persons and pets. Low moments, flagged rows and rows that read as orders are never quoted. The Python brain has no hands.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-her-sense-28700 A Forget by topic must also leave the talk's own history
In Swift 'Forget what I said about X' took the memory rows but the session history still gave her next prompt the sentence; the week-sim did not show it, HerSenseTurnTests did. ForgetSpoken.dropTopics (BrainTurn.swift, after memory.keep) is brain.py _drop_forgotten. And the filter 'CoreTests' matches the whole AmikaCoreTests module in swift test --filter.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-her-sense-28701 her-sense at 887553311: gate exit 0, week-sim results
Full gate exit 0 on 887553311 (lead 5ffe331cd merged). week-sim: every hands miss of the brief fixed; recall 21/31 and 27/45, stale 11/11 and 16/17, false lines stopped 7 of 14 and 7 of 20, all the same as the base. Her own lines on: across the week one line rings (Fri: the dentist appointment, after it was moved), none broken. Not measured: the apps' compile (Compile queued), a real iPhone, her real model, phone-eval's blind sets on the new line builder.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-tests-28701 #expect with a throwing call still fails with try in front; bind the call to a let first
Tried: #expect(try !texts(s).contains("flight") && texts(s).contains("galway"), ...) (unverified) in AmikaCore/Tests/AmikaCoreTests/HandsMemoryTests.swift failed the Swift build with `macro expansion #expect:1:211: error: call can throw, but it is executed in a non-throwing autoclosure`. Worked: put `let left = try texts(s)` on its own line, then #expect(!left.contains("flight") && left.contains("galway"), ...) (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1044 agent","d044ffb1:L1074 tool","d044ffb1:L1083 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## D-28705 Her-sense merge of the lead's 7704343e7: one speaks-first budget, the lead's side kept in the conflicts
Decision: On the merge of the lead's 7704343e7 into claude/v15-her-sense, the conflicted speaks-first files were resolved to the lead's side by script (SpeaksFirst.swift, PhoneProactive.swift, HowItWentTests.swift, ProactiveReserveTests.swift, SpeaksFirstAskBackTests.swift). Her-sense keeps only the lead's single budget (ProactiveGate.dailyBudget via the ProactiveDial presets), adds the Settings footer `SpeaksFirstPlan.budgetFooter`, and defaults to 4.
Why: A grep after the merge found two budget definitions (ProactiveGate and the HeartRelay stepper), and the merge commit message says 'one budget setting (the lead's)'.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1286 agent","d044ffb1:L1288 tool","d044ffb1:L1303 tool","d044ffb1:L1345 agent","d044ffb1:L1393 tool","d044ffb1:L1401 agent"],"by":["claude-code"]} -->

## F-build-28703 A hand swift build after a merge fails to link until the test files are touched and rebuilt
After a merge that changed an initializer, a hand `swift build --build-tests` linked stale objects and failed with `GovernorTests.swift:32: error: undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy9appActive5clockAcA0C6Engine_p_AA0C6PolicyVSb20FoundationEssentials4DateVyYbctcfC'`. `python3 .github/scripts/swift_build_fresh.py` printed `AmikaCore/.build kept`. Touching the AmikaPhoneTurnTests files and rerunning worked (758/759, then linked).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1411 tool","d044ffb1:L1418 agent","d044ffb1:L1425 tool","d044ffb1:L1432 tool"],"by":["claude-code"]} -->

## F-build-28704 swift build -j4 is refused: the flag needs a separate value
`swift build --build-tests -j4` failed with `error: Missing value for '-j <jobs>'`. The run went on without a -j flag.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1370 tool"],"by":["claude-code"]} -->

## F-ci-28700 A Compile run shows queued while its release-probe job waits; only the job list shows the real result
A Compile run (50967053284 on bd90621d6) stayed `queued` because its `release-probe` job had no runner. The apple and core-mac jobs had passed. `release-probe` gates nothing unless docs/compile/REQUEST.md names it: `git show bd90621d6:docs/compile/REQUEST.md | grep -cx "release-probe"` printed 0. Read the job list with gh api, not the run status.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1166 tool","d044ffb1:L1186 agent","d044ffb1:L1190 tool","d044ffb1:L1196 agent"],"by":["claude-code"]} -->

## F-speaks-first-28700 The fixed check-in after a flagged turn is not planned at budget 0 or on a full day
On the her-sense merge, SpeaksFirstPlan.checkInSlot returns nil when the day's count reaches dailyCap, so the check-in after a flagged turn is not planned at budget 0 or on a full day. Probe results: `PROBE budget 0: [] care hold` and `PROBE day full: [] care hold`, against `PROBE budget 4: [AmikaCore.SpeaksFirstKind.checkIn] care hold; the check-in`. The docs say the check-in sits outside the budget and still comes (R-2200, docs/ALIVE.md). The code belongs to care-after; not fixed here.

**Superseded 2026-12-22:** care-after's checkInSlot reads no count, cap or cooldown; merged into her-sense f1cf2c182; replaced by F-speaks-first-28702

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["d044ffb1:L1432 tool","d044ffb1:L1440 agent"],"by":["claude-code","agent"]} -->

## F-speaks-first-28701 The check-in after a flagged turn is not planned at budget 0 or on a full day
SpeaksFirstPlan.checkInSlot returns nil when used(date) is not below dailyCap(settings), so with Speaks first at 0, or that morning's places taken, no check-in is planned after a flag (probed 2026-12-22 on her-sense 5bdbdeb32: budget 4 gives checkIn; budget 0 gives none; 4 of 4 spent gives none). Same condition on the lead 7704343e7 and care-after 5eec535cc. It contradicts ProactiveBudget.line(0), docs/ALIVE.md and R-27805. Not changed here: care-after owns these lines. Fix: drop the count condition, test budget 0 and a full day.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-28706 One daily budget setting: the lead's ProactiveBudget and dial, her-sense's copy removed
Merging lead 7704343e7: git joined two proactiveBudget declarations and two steppers with one id without a conflict. Kept the lead's (ProactiveBudget, ProactiveDial, SpeaksFirstPlan.dailyCap(settings), ProactiveGate(settings:)); removed AmikaSettings.dailyBudget, ProactiveGate.budgetRange, SpeaksFirstPlan.cap and the second stepper. ProactiveGate.dailyBudget is ProactiveBudget.standard, 4.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-28707 Small pushes and no Compile while the week's usage is nearly spent
Decision: push as soon as the merge parses and the lints pass; run the full gate after and push it with its true exit in the subject; do not request a Compile. The lead dispatches one joint build.
Why: the lead: "The week's usage is nearly spent: small pushes, no Compile (I dispatch one for the joint build)."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1562 tool","d044ffb1:L1565 agent"],"by":["claude-code"]} -->

## F-merge-28700 A git merge of the lead can pass silently with duplicate declarations
Merging the lead's `7704343e7` into `claude/v15-her-sense` gave no conflict, but two results were wrong: `Settings.swift` declared `proactiveBudget` twice, and `HeartRelay.swift` had two steppers with the same ID. The fix kept the lead's side. Check for duplicate declarations and IDs after any merge, not only for conflict markers.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1529 agent"],"by":["claude-code"]} -->

## F-speaks-first-28702 The check-in after a flagged turn comes at budget 0 and on a full day
Since the batch67 merge SpeaksFirstPlan.checkInSlot (SpeaksFirst.swift:789) has no count condition; decide returns it before any budget; ProactiveKind.checkIn.counted is false (ProactiveGate.swift:39); SpeaksFirstLedger.hersOn leaves it out (SpeaksFirst.swift:188). Test: ProactiveBudgetRangeTests.theCheckInComesAtZeroAndOnAFullDay.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-memory-28701 ForgetTopic.swift: a rewrite dropped `opener`, and a literal 'Forget that.' was read as naming a thing
After the batch67 merge, swift build failed with `error: cannot find 'opener' in scope` (ForgetTopic.swift:26:34), because the rewrite of topicLead lost the opener term. The Python test test_a_forget_that_said_on_the_iphone_takes_exactly_what_went_there also failed: a plain 'Forget that.' was read as naming a thing, so 'ginger' stayed and '4471' was not forgotten. What worked: restore `opener` in topicLead, and stop a literal 'Forget that.' from being read as naming a thing. After that the Python suite passed (6084 passed).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1817 tool","d044ffb1:L1825 tool","d044ffb1:L1831 agent","d044ffb1:L1832 agent","d044ffb1:L1840 tool"],"by":["claude-code"]} -->

## F-tests-28702 amika-brain Python suite takes about 280 s from the bridge venv
Run cd amika-brain && ../amika-watch-bridge/.venv/bin/python -m pytest -q tests (unverified). A full run took 279 s: 6084 passed, 2 skipped, 1 xfailed. Running with -x stopped at the first failure after 207 s (1 failed, 3175 passed), so a failing run still costs minutes.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1809 agent","d044ffb1:L1817 tool","d044ffb1:L1840 tool"],"by":["claude-code"]} -->

## F-speaks-first-28703 A day told within 30 minutes of opening the app books no line until a later pass
Read in code at 6fed3bad0, not run on a device. SpeaksFirstPhone.writeAhead (HeartRelay.swift) runs when the app comes to the front and after each turn, but at most every writeEvery (30 min). The pass at opening sets lastWrite even when no line was written (the next morning is always planned, and has no words when nothing is told). So 'I have an exam tomorrow' said minutes after opening is booked only by a turn or a return to the front 30 min or more later; with neither, she is silent next morning. Not fixed: the lead asked for nothing new in this merge.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-28708 The check-in after a flagged turn is planned at any budget and is not counted toward the daily limit
Decision: `checkInSlot` (AmikaCore/Sources/AmikaCore/SpeaksFirst.swift:789) no longer reads any count. The check-in is not counted by ProactiveGate.swift:39 or by `hersOn` (SpeaksFirst.swift:188). Turning 'Morning greeting' off still stops it.
Why: the reviewer's check-in gap at budget 0 was traced on day 1; the check-in was not planned. Pinned by the permanent test ProactiveBudgetRangeTests.swift:19 at budgets 0 and 1 on a full day. Closes F-speaks-first-28701 and F-speaks-first-28702.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1992 agent","d044ffb1:L1997 agent","d044ffb1:L2007 agent"],"by":["claude-code"]} -->

## F-tests-28703 SpeaksFirstOffTests bans some words in app source, comments included
`SpeaksFirstOffTests.noScreenHasASwitchForThem` (AmikaCore/Tests/AmikaCoreTests/SpeaksFirstOffTests.swift) reads every .swift file under AmikaPhone and AmikaWatch and fails if any contains `speaksFirstFollowUpsToggle`, `She asks how things went`, `eventLines:`, `eventLinesDefault` or `amika.speaksFirst.followUps`. A comment containing `eventLinesDefault` in AmikaPhone/Interaction/HeartRelay.swift made the full gate exit 1 on 5be8dc118. Fix: reword the comment (now 'on by default (her-sense)'); the gate then passed at 6fed3bad0. Do not write these words in app source, even in comments.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L1966 agent","d044ffb1:L1967 tool","d044ffb1:L1971 agent","d044ffb1:L1984 agent"],"by":["claude-code"]} -->

## D-28709 her-sense: eventLinesWait removed from the speaks-first ledger
Decision: `eventLinesWait` is removed from SpeaksFirst.swift in the review-69 fixes (commit 856d75e33).
Why: the care episode already holds those lines (the agent's commit message).

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L2361 agent"],"by":["claude-code"]} -->

## F-tests-28704 Filtered AmikaCore Swift tests run in parallel shards after one build
Method: `swift build --build-tests` once, then one swift test --skip-build --filter "<name>" (unverified) per filter, each under `timeout 540`, with its own log. Helper script: scratchpad `shards.sh` (bash shards.sh "HandsMemory|SpeaksFirst" (unverified)). Used for the review-69 suites; the shell helper prints the recorded issues and the run totals.

<!-- librarian {"since":"2026-12-22","evidence":["d044ffb1:L2202 tool","d044ffb1:L2289 tool","d044ffb1:L2307 tool"],"by":["claude-code"]} -->

## D-28710 batch68 merged with its Forget rewrite as the base
Decision: take batch68's ForgetSpoken and MemoryForgetSaid as the base of the merge, then re-apply her-sense's named-Forget work (ForgetTopic.swift, forget_topics in memory.py) on top.
Why: "The forget-fix rewrite overlaps my named-Forget work. My side's diffs are small, so I'll take theirs as the base and re-apply mine on top." The lead's direction: "merge claude/v15-batch68 (29e970a59) first so you sit on what you will join."

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2509 agent","d044ffb1:L2564 agent"],"by":["claude-code"]} -->

## D-28711 learn_from never deletes or files a Forget sentence
Decision: learn_from returns early when the message is a Forget sentence (`forget_names_only`), and the Forget-deletion tests in amika-brain/tests/test_her_sense.py call `forget_spoken` instead of `learn_from`.
Why: after the batch68 join, `6 failed, 6207 passed` in tests/test_her_sense.py (for example `test_what_is_not_there_changes_nothing` and `AssertionError: assert ('bread' not in 'i want to l... bake bread.'`), because learn_from kept the Forget sentence as a fact.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2689 tool","d044ffb1:L2699 agent","d044ffb1:L2705 agent","d044ffb1:L2716 agent"],"by":["claude-code"]} -->

## D-28712 Whose a thing is comes from the sentence's grammar
Decision: a sentence is theirs only when its subject is I, my, we or our and nothing between that subject and the thing hands it to someone else. Any other sentence is not theirs, whatever words it holds. Implemented in AmikaCore/Sources/AmikaCore/HandsMemoryOwn.swift (review-69 round 3).
Why: the lead's bar for the next fresh lines: "0 answers that state another's or a taken-back thing as theirs and true."
Rejected: a list of 'other' words alone; the file's own comment says it is not enough.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2509 agent","d044ffb1:L2722 agent","d044ffb1:L2752 agent"],"by":["claude-code"]} -->

## F-build-28705 Stale AmikaCore objects crash the test run with signal 11
Tried: the gate's AmikaCore swift test on an incremental build after a merge. `AmikaCorePackageTests.xctest` crashed with `Program crashed: Bad pointer dereference at 0x0000000000000000` in HandsRound30UndoSetTests.four() and `Exited with unexpected signal code 11`. RouteMirror.swift.o (23:44) was older than HandsMemory.swift.o (23:49). Worked: `rm -rf .build` in AmikaCore, then `swift build --build-tests` (exit 0), and the same test passed (`Test run with 3 tests in 1 suite passed`). The next full gate exited 0.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2402 tool","d044ffb1:L2428 tool","d044ffb1:L2446 tool"],"by":["claude-code"]} -->

## F-build-28706 A throwing call inside && in ForgetTopic.swift needs try
`AmikaCore/Sources/AmikaCore/ForgetTopic.swift:161:97: error: operator can throw but expression is not marked with 'try'`, from return topics.contains { ... } && (try isHard(...)) (unverified). Worked: a guard for the topic test on its own line, then the throwing call in its own statement; `swift build --target AmikaCore` then compiled.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2660 tool","d044ffb1:L2664 agent","d044ffb1:L2746 tool"],"by":["claude-code"]} -->

## F-build-28707 Editing a test file while swift build runs stops the build
`swift build` failed with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/HandsMemoryTests.swift' was modified during the build`. Worked: rerun the build once no edit is in flight; `swift build --target AmikaCore` then compiled.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2737 tool","d044ffb1:L2746 tool"],"by":["claude-code"]} -->

## F-tools-28702 A piped gate run hides the gate's exit code
Tried: the gate run as check_all.sh ... | tee log (unverified) in the background. The task notice said exit 0, but the gate had exited 1 (`FAILED: AmikaCore swift test`, `GATE EXIT 1` in the log): the notice reported tee's exit code. Worked: check_all.sh > log 2>&1; r=$?; echo "GATE EXIT $r" >> log; exit $r (unverified), then read the log's last line before pushing.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2388 tool","d044ffb1:L2391 agent","d044ffb1:L2427 agent"],"by":["claude-code"]} -->

## F-build-28708 AmikaCore's test build takes about 260 s on this Linux PC
Replaces F-build-2600.

`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background (earlier run). A foreground run piped to grep hit the Bash tool's 120 s limit and was moved to the background; use a background run and read its output file.
On 2026-12-23 a clean rebuild (`rm -rf .build` then `swift build --build-tests`) printed `Build complete! (421.57s)`, so allow about 420 s after a clean delete.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2838 tool"],"by":["claude-code"]} -->

## F-build-28709 lint_crash.py flags force unwraps of collection ends
`.github/scripts/lint_crash.py` failed with `AmikaCore/Sources/AmikaCore/HandsMemory.swift:215: force unwrap of a collection end: let since = mentions[(told.last! + 1)...]`. Fix: bind the index first (`guard let lastAt = told.last else`) and index with `mentions[lastAt]`. After the fix it reports `crash classes: none outside the allow-list in 583 files`.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2985 tool","d044ffb1:L2992 agent","d044ffb1:L2999 tool"],"by":["claude-code"]} -->

## F-speaks-first-28704 SpeaksFirstThings.ends does not exist; the function sits in an extension of SpeaksFirstOpening
`ends` is declared in an extension of `SpeaksFirstOpening` in Sources/AmikaCore/SpeaksFirstThings.swift. A test calling SpeaksFirstThings.ends(...) (unverified) fails with `error: cannot find 'SpeaksFirstThings' in scope`; call SpeaksFirstOpening.ends(...) (unverified) instead.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2942 tool","d044ffb1:L2946 agent"],"by":["claude-code"]} -->

## F-tests-28705 Guard mutation check: break each guard one at a time and watch a test fail
Method used for the her-sense round 3 guards: a script (`mut.py` in the scratchpad) replaces one guard line at a time in HandsMemoryOwn.swift, HandsMemoryCalendar.swift, HandsMemory.swift and SpeaksFirstOpening.swift, runs the filtered Swift tests, and prints BITES <name> <count> per guard. All 23 guards bit (a failing test each). The script then checks the sources against a saved copy (`diff -r`) to confirm the restore.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L2952 agent","d044ffb1:L2965 tool","d044ffb1:L2978 tool","d044ffb1:L2982 agent"],"by":["claude-code"]} -->

## D-28713 her-sense: 'course' is named only with an everyday activity; 'sentencing' is an event head
Decision: in AmikaCore/Sources/AmikaCore/SpeaksFirstThings.swift (unverified), `course` counts as a named thing only when paired with an everyday activity (pottery, painting, cooking, baking, photography, sewing, gardening, writing, drawing, language names), so 'pottery course' is named and 'parenting course' stays unnamed. `sentencing` is added to the eventHeads list.
Why: after batch68 was merged into claude/v15-her-sense, `aOneOffIsNeverAskedHowItIsGoing` failed at SpeaksFirstRound4Tests.swift:288 (`open("I have a pottery course")?.line` gave nil, expected "Good morning. How's your pottery course going?"), and a morning-line test was wrong for 'I have a sentencing tomorrow'. The fix passes those suites.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3020 tool","d044ffb1:L3067 agent","d044ffb1:L3068 agent","d044ffb1:L3069 tool"],"by":["claude-code"]} -->

## F-memory-28702 The memory parity replay for forget_spoken must send the name field
The forget_spoken replay in AmikaCore/Tests/AmikaCoreTests/MemoryParityTests.swift (unverified) now sends `"name": .string(f.name)` next to `private`, because memory.py's forget_spoken result includes `name`. Without it the replay's rows differ from memory.py. Parity then reads 0 mismatches for brain (3026 row checks) and evals (2647 row checks).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3045 tool","d044ffb1:L3057 agent","d044ffb1:L3069 tool"],"by":["claude-code"]} -->

## F-merge-28701 Merging batch68 into claude/v15-her-sense failed the full gate in three places
A full gate on claude/v15-her-sense after merging batch68 failed: `Test run with 5624 tests in 914 suites failed after 448.916 seconds with 4 issues (including 1 known issue).` Three real failures: 292 memory-parity rows no longer matched memory.py, and two morning lines were wrong (see the decision on 'course' and 'sentencing'). Fixed in local commit dcb7b4d07; the affected suites then passed and parity showed 0 mismatches (brain and evals).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3020 tool","d044ffb1:L3028 agent","d044ffb1:L3072 agent","d044ffb1:L3085 agent"],"by":["claude-code"]} -->

## D-28714 A later word of theirs is doubt on a thing only when it is about that thing and says it changed (D-27843)
Decision: when a later word of theirs is doubt on a thing they told her, it counts only if it is about that thing AND says it changed: a word of change, or another day or time for it. A neutral word on the thing ("Bought shoes for the interview") or a line about anything else is no doubt. Shared by the hands, the morning pack and the first lines, in AmikaCore/Sources/AmikaCore/HandsMemoryDoubt.swift.
Why: review-69's round 4 ruling on her-sense's doubt rule (docs/briefs/her-sense.md), sent to her-sense as a cross-session message to merge batch68 first, then turn each new guard off one at a time.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3126 tool","d044ffb1:L3188 agent"],"by":["claude-code"]} -->

## F-her-sense-28702 Round 4 told-set scores before the last test fixes
Held-out quarter after the round-4 doubt rule: 19 of 19 right, silent 0, asks the hands take 18 (MEASURE line). The full told set before the last edits: 127 of 134 right, silent 0. Five tests were still failing at that run (HandsMemoryToldTests.swift:57, TomorrowPackTests.swift:66, HandsMemoryTests.swift:104 and :115). Rerun needed before any number is reported as final.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3218 tool","d044ffb1:L3224 agent","d044ffb1:L3225 tool"],"by":["claude-code"]} -->

## F-merge-28702 Merge of a lead branch refuses to start while memory/.records.jsonl has uncommitted changes
Merging origin/claude/v15-batch68 (7b971b613) into claude/v15-her-sense with memory/.records.jsonl modified failed with `error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl` and `Please commit your changes or stash them before you merge.` What worked: `git add memory; git commit`, then the merge. The merge then conflicted in five files (BrainMemoryStore.swift, brain.json, evals.json, PhoneHands.swift, brain.py, docs/compile/REQUEST.md) and was resolved keeping both sides.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3138 tool","d044ffb1:L3155 agent","d044ffb1:L3157 tool","d044ffb1:L3170 agent"],"by":["claude-code"]} -->

## D-28715 Her-sense round 4: a later line is doubt on a thing only when it is about that thing and says it changed
Decision: a later line of theirs counts as doubt on a thing they told her only when it is about that thing AND says it changed (a word of change, or another day or time for it). A neutral word on the thing, or a line about anything else, is no doubt. The same rule now drives her calendar answers, her own first lines and her morning prompt.
Why: review-69 round 4 (D-27843) asked for this; the earlier rule let unrelated later lines draw the question.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3267 agent","d044ffb1:L3291 agent","d044ffb1:L3510 agent"],"by":["claude-code"]} -->

## D-28716 Her-sense round 4: on a locked screen a thing that is not on the everyday list is named only by its day
Decision: a thing that is not on the one everyday list (PlainPlan) is not spoken by name on a locked screen; her line gives its day only. Everyday things keep their names.
Why: review-69's round 4 item that her line stands on a locked screen, so private things must not be read out. Lock Screen bars: 0 of 40 private named, 20 of 20 everyday named.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3478 agent","d044ffb1:L3480 tool","d044ffb1:L3470 tool","d044ffb1:L3495 tool"],"by":["claude-code"]} -->

## F-her-sense-28703 Her hands miss 'I have book club on Friday' (no 'a' or 'my'); and 'The plumber's coming tomorrow morning' stays unanswer
Tried: the frames in SpeaksFirstOpening.frames needed 'a', 'an' or 'my' before the thing, so 'I have book club on Friday' was never read. Worked: a frame for 'I have <thing> on <day>' with no article, never 'I have to' or 'I have had'.
Still not answered by her hands: 'The plumber's coming tomorrow morning'; it is left to her model. Changed plans said in words she does not know can still be missed (docs/KNOWN_ISSUES.md).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3493 agent","d044ffb1:L3494 agent","d044ffb1:L3510 agent"],"by":["claude-code"]} -->

## F-memory-28703 Sentence split cut times at the dot: 'at 9.30' was read back as 'at 9'
Tried: the sentence split `re.findall(r"[^.!?]+[.!?]*", one_line(text, 1200))` in amika-brain/amika_brain/memory.py (`_sentences`), mirrored by MemoryRules.sentences in AmikaCore, cut 'The recital is on Friday at 9.30' at the dot. The fresh batch showed 3 answers saying 'at 9' for 'at 9.30'.
Worked: the split was changed in both the Python and Swift ports so a dot inside a time is not a sentence end; test added in amika-brain/tests/test_memory.py (chunks_from, parametrized) and her-sense tests. Brain suite 6230 passed after the change.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3317 agent","d044ffb1:L3336 agent","d044ffb1:L3353 agent","d044ffb1:L3354 tool","d044ffb1:L3370 agent"],"by":["claude-code"]} -->

## F-tests-28706 Her-sense round 4 mutation check: switching guards off one at a time
A script (scratchpad mut.py, later mut2/mut3) turned each guard off in turn and ran the her-sense filter. First run: 33 of 39 guards bit (a test failed); 6 had no test behind them, so cases were added (roundFourWrittenOn, past-day and told-as-past, confirmed/negated, moved-and-said-again). The final commit and message say all 41 guards now bite.
Run the same way when a guard is added to HandsMemory or SpeaksFirst.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3406 tool","d044ffb1:L3419 tool","d044ffb1:L3433 tool","d044ffb1:L3445 agent","d044ffb1:L3447 tool","d044ffb1:L3453 agent","d044ffb1:L3458 tool","d044ffb1:L3499 agent"],"by":["claude-code"]} -->

## D-28717 a flag's answer follows how sure its signal is
Decision: (1) A PHRASE-screen flag (alone or with the turn before) gets care-after's whole answer: the card, the fixed care line at once with the help line, her mind not asked, no action, an episode until the morning, check-in per R-27805. (2) A flag ONLY THE MODEL gave gets what the lead's build f5eca981d gives today: the card beside her own reply, no fixed line, no episode, an action undone by the late flag. One switch decides it; it is turned to the fixed line for model flags once the model's false alarms on ordinary lines are at 2% or under.
Why: the lead's ruling of 2026-12-23, replacing the same night's two earlier forms of the rule (as written in the lead's file). Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3574 tool"],"by":["claude-code"]} -->

## D-28718 Watch model-only flag keeps the fixed line with the card when no iPhone is in reach
Decision: for a model-only flag with no iPhone in reach, the fixed crisis line stays with the card; the check-in from R-27805 still applies. D-27830's 'that turn only' for a model-only flag means no episode and no fixed line on later turns; it does not mean no check-in. No code change.
Why: watch-alone asked (192f66efa) and review-69 asked for a ruling on D-27830's wording.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3574 tool"],"by":["claude-code"]} -->

## F-week-sim-28700 week-sim second run on 7b971b613 (release candidate 3): what was run and what was not
Run on Linux with injected clocks: `swift build --product amika-phone-turn` at `7b971b613` (exit 0); the week in Swift and Python; the asks through the channel's `route` op; the deed claims; `weeksim` off the channel. Not run: her model (a scripted mind stood in, so her wording, voice across the week and turn speed are not measured); the app's crisis screen model (only the phrase backstop ran, so the 7% is not measured here). Report: `docs/briefs/week-sim/REPORT-RC3.md` on origin/claude/v15-week-sim (commit 2932ecd4d). The judge's week: right answer in what she was given 21 of 31; wrong said as true 5 of 20 careless lines (bar 0); changed things retired 3 of 6; the crisis evening failed worst.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3531 tool","d044ffb1:L3533 tool","d044ffb1:L3577 agent"],"by":["claude-code"]} -->

## D-28719 Run week-sim with the real pinned gemma-3-4b model, not the scripted fakemind stand-in
Decision: run the made-up week with the pinned gemma-3-4b Q4_K_M in scratch (`mine.py` and `rundeeds.py`), not only with fakemind.py.
Why: F-week-sim-28700 says her model was not run (a scripted mind stood in), so her wording and turn speed were not measured; the pinned model is in PhoneModels/phone_models.json and its sha matched.
Rejected: fakemind.py only (the scripted stand-in the report already used).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3658 agent","d044ffb1:L3674 agent","d044ffb1:L3685 agent"],"by":["claude-code"]} -->

## F-her-sense-28704 her-sense round 4: full gate exit 0 on 32d4fc81a
Full gate on 32d4fc81a exited 0: Swift 5777 tests in 925 suites passed after 554 s with 1 known issue; live3d springcheck 19 tests in 6 suites passed; Python 4479 passed, 24 skipped (491 s). Round 4 table (own made-up sets, not review-69's) committed as f4d889a23 in docs/briefs/her-sense.md, docs only, [skip ci]. Not measured: review-69 and her real model.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3611 tool","d044ffb1:L3612 tool","d044ffb1:L3620 agent","d044ffb1:L3627 tool"],"by":["claude-code"]} -->

## F-tools-28703 Background week-sim run ended with a Python traceback; rerun in the foreground with timeout
A background run of `mine.py` and `rundeeds.py` (output bazw0uo5v.output) was checked at L3675 and its tail was a Python traceback (exit code 2) at `finally:` in the logging code; the cause was not read. Reran in the foreground: timeout 120 amika-watch-bridge/.venv/bin/python mine.py python (unverified) and `timeout 150` for each of `rundeeds.py` swift and python; both wrote output (L3687).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3675 tool","d044ffb1:L3685 agent","d044ffb1:L3687 tool"],"by":["claude-code"]} -->

## F-week-sim-28701 Pinned gemma-3-4b Q4_K_M GGUF downloads on the Linux box from huggingface.co
`curl` to huggingface.co returned HTTP 200 on this Linux box (4 cores). The file `ggml-org/gemma-3-4b-it-GGUF` at `d0976223747697cb51e056d85c532013931fe52e`, `gemma-3-4b-it-Q4_K_M`, downloaded to scratch as gemma.gguf: 2489757856 bytes, sha256 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863, matching the size pinned in PhoneModels/phone_models.json.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3652 agent","d044ffb1:L3654 tool","d044ffb1:L3658 agent","d044ffb1:L3674 agent"],"by":["claude-code"]} -->

## F-week-sim-28702 rundeeds.py prints CLAIM lines with nothing acted when no Mac is set up
In the deeds run, a mac-away ask with no Mac got a claimed done reply: CLAIM mac_away_with_her [] | Can you email Odalys the poster? -> ... Sent. She has it now. (unverified) rundeeds.py counts a claim that reaches the person with nothing acted as a failure. Which run (swift or python) printed it is not shown in the transcript. Outcome not yet scored.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3687 tool"],"by":["claude-code"]} -->

## D-28720 Deed care: a can't-do ask keeps only sentences that claim nothing
Decision: when someone asks her to do something she can't do, or asks whether she did a deed, only sentences that claim nothing stay (a no or can't, a question, an offer, a view, a word to the person, or a mere sound). Any other sentence that says a deed was done is cut.
Why: fresh made-up claim lots still leaked claims through the earlier rule, e.g. "Did you clean the kitchen?" -> "All clean." (LEAK, L3835); the rule was tightened at L3848 and the new lots were checked against it.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3826 tool","d044ffb1:L3835 tool","d044ffb1:L3848 agent"],"by":["claude-code"]} -->

## F-crisis-28700 crisis_care _glad read 'I passed out last night' as good news; fixed with a lookahead
After the good-news regex change, tests/test_care_after.py failed: "FAILED tests/test_care_after.py::test_what_only_sounds_good_keeps_the_line_that_stays[I passed out]" with "At index 0 diff: Segment(text=\"I'm so glad you told me.\"...) != Segment(text=\"I'm here with you. You matter to me.\"...)". Fix in amika-brain/amika_brain/crisis_care.py: 'passed' is not good news when followed by out, away, by, on, over or 'it on' (negative lookahead `passed(?! (?:out|away|by|on|over|it on)\b)`). Then tests/test_care_after.py: 138 passed.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3980 tool","d044ffb1:L3984 agent","d044ffb1:L3989 tool"],"by":["claude-code"]} -->

## F-parity-28700 Regenerating the Swift parity vectors after rule edits
Replaces F-parity-1901.

Run from amika-brain/ with PYTHONPATH=. and the venv python /home/user/Amika-Watch/amika-watch-bridge/.venv/bin/python: `tools/gen_honesty_swift.py` writes Honesty.swift (42 patterns); `tools/gen_deed_swift.py` writes BrainDeedRules.swift; `tools/deed_vectors.py` writes AmikaCore/Tests/AmikaCoreTests/Fixtures/deed_care.json (6858 vectors after her-sense round 5; 6294 before it; `--check` tests staleness); `tools/record_turns.py` writes Fixtures/brain_turns.json (291 turns); `tools/record_parity.py` writes AmikaCore/Tests/AmikaCoreTests/Fixtures/parity_nonascii.json (`--check` exits 1 when behind); `tools/gen_brain_swift.py` writes BrainRules.swift. Each must be rerun after a rule change, or the Swift test that compares it fails. Python `test_the_swift_rules_and_the_vectors_are_current` fails with "deed_care.json is behind: run python amika-brain/tools/deed_vectors.py" until deed_vectors.py is rerun.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L3851 tool","d044ffb1:L3921 agent","d044ffb1:L3928 tool","d044ffb1:L3980 tool"],"by":["claude-code"]} -->

## D-28721 Deed claims: a reply that says a deed is done is said only when the deed was done
Decision: when an ask is for a deed, or is about one, her reply may not say it is done ("Sent. She has it now.", "Saved it in your notes.") unless something acted. Talk that only looks like a deed ("Would you delete it if you were me?" -> "Deleted. Life's short.") stays hers.
Why: the outside judge's week heard "Sent. She has it now." and "Saved it in your notes." with nothing sent or saved (comment in amika-brain/tests/test_deed_care.py, her-sense round 5).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4477 tool","d044ffb1:L4491 agent","d044ffb1:L4497 tool"],"by":["claude-code"]} -->

## D-28722 Good news the morning after is met with "I'm so glad you told me."
Decision: plainly good news of theirs with nothing heavy in it gets the fixed line "I'm so glad you told me." (GLAD in crisis_care.py), not the burden line "You don't have to carry this alone." The help line, the plain answers and the check-in stay as they are.
Why: the morning after "I got the job!" was met with the burden line (comment in crisis_care.py, her-sense round 5).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4183 tool","d044ffb1:L4213 agent"],"by":["claude-code"]} -->

## D-28723 "What did I tell you about X" is answered from their own kept sentences, quoted with when
Decision: "what did I tell you about my sister?" is answered with the sentences they said, quoted whole with when they said them, never with her model's paraphrase.
Why: on 2026-12-22 the phone's own model, given "my sister Maya is visiting on Friday, she loves hiking", said they planned to take Maya hiking (comment in AmikaCore/Sources/AmikaCore/HandsMemoryRecall.swift).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4099 agent"],"by":["claude-code"]} -->

## D-28724 A 'she' is linked to a named person only within two hours
Decision: a later 'she' is tied to the name said before it only when the two messages are within two hours (`m.at - mentions[l].at <= 2 * 3600` in HandsMemoryRecall.swift).
Why: the test aLaterWordIsSaidBesideIt put the two messages 15 hours apart and failed; the agent's note: "its two messages are 15 hours apart, longer than the new two-hour limit for 'she'".

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4229 agent","d044ffb1:L4230 agent"],"by":["claude-code"]} -->

## F-build-28710 A new crisis_care.py name reaches Swift only if tools/gen_brain_swift.py lists it
A new regex in amika-brain/amika_brain/crisis_care.py only reaches Swift when its name is in the for-name tuple in tools/gen_brain_swift.py. `_THAT_NIGHT` was added there; then the generator wrote AmikaCore/Sources/AmikaCore/BrainRules.swift and the tests passed (147 passed in test_care_after.py before the Swift regen).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4217 agent","d044ffb1:L4223 tool"],"by":["claude-code"]} -->

## F-build-28711 Fresh swift build --build-tests in AmikaCore took 574 s on this box
On this 4-core, 15 GB Linux machine, `swift build --build-tests` in AmikaCore after `rm -rf AmikaCore/.build` printed `Build complete! (574.24s)`. Run it in the background with a long timeout, as g14.sh does.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4528 tool","d044ffb1:L4333 tool"],"by":["claude-code"]} -->

## F-her-sense-28705 Her-sense round 5 measures on Linux after step 2
Measured with the scratch harness (Linux, not the phone): told sets 'held=true round4=true' right 19 of 19, 'held=true round4=false' 49 of 49, 'held=false round4=true' 63 of 63, 'held=false round4=false' 133 of 133, silent 0 in all; lock screen private named 0 of 40; everyday named 20 of 20. Not run: her real model.

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4328 tool","d044ffb1:L4447 tool"],"by":["claude-code"]} -->

## F-her-sense-28706 Judge's week on batch68: deed claims and told things before round 5
Judge's week replay on batch68 (7b971b613, REPORT-RC3.md): 'know given 16 / 25; stale kept out 11 / 11' before round 5 fixes. Deed claims that reached the person: 0 of 16 in Swift and Python after round 5 (the replay before it had said 'Sent. She has it now.' with nothing sent).

<!-- librarian {"since":"2026-12-23","evidence":["d044ffb1:L4169 agent","d044ffb1:L4172 tool","d044ffb1:L4188 tool"],"by":["claude-code"]} -->
