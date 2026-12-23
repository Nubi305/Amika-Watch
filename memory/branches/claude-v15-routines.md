---
title: Notes from branch claude/v15-routines
type: branch-notes
branch: claude/v15-routines
---
# Notes from branch `claude/v15-routines`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-97400 Told routines are read by rules, not by her model
Decision: a routine they tell her is drafted by fixed-pattern rules (RoutineTold), read back in fixed words, and kept only on their yes. Her mind is never asked to keep one.
Why: the file header says "Rules first, no model call"; the brief's reason is not shown in the transcript.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L284 agent"],"by":["claude-code"]} -->

## D-97401 Routine rules are tuned on the tune set only; the held-out set is scored once
Decision: the rules were tuned on the made-up tune set (50 routines, 30 not). The held-out set (36 + 24) was written before the parser and scored once. Result: tune 50/50 both ways; held-out 36/36 both ways.
Why: the agent wrote the held-out set first "so the held-out score is honest".

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L259 agent","65d3f358:L357 tool","65d3f358:L366 agent","65d3f358:L367 tool"],"by":["claude-code"]} -->

## D-97402 Routine nudges repeat by design
Decision: a routine's nudge names the same step each day ("Run in 20 minutes.") and is exempt from the gate's repeat check, like a habit's.
Why: "Same text every day would trip the gate's repeat check, so the routine nudge repeats by design like a habit's."

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L664 agent"],"by":["claude-code"]} -->

## D-97403 Routine alarms are one-shot per day, booked only on their yes
Decision: after a routine is confirmed she offers one alarm; on their yes she books one-shot alarms, one per day the routine runs, today and tomorrow, through her hands (PhoneHands, AlarmKit). She never books one they did not approve.
Why: not stated in the transcript.

**Superseded 2026-12-21:** review-66 MUST 3: one-shot alarms for today and tomorrow are rebooked only at app foreground, so a failed booking on a l

<!-- librarian {"since":"2026-12-21","updated":"2026-12-21","evidence":["65d3f358:L544 agent","65d3f358:L586 agent"],"by":["claude-code"]} -->

## D-97404 Step 3 code moved to a worktree while the gate ran
Decision: routines step 3 was written in a separate git worktree (`/tmp/claude-0/s/205448499159/scratchpad/wt`, branch routines-step3-wip), not in the branch's sources.
Why: "Editing sources while the gate runs would break its Swift build, so I'm moving step 3 work into a separate worktree".

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L521 agent","65d3f358:L538 agent"],"by":["claude-code"]} -->

## F-build-97400 A mutating call inside #expect fails to compile
Tried: `#expect(book.put(r) == .kept(r))` and `#expect(book.confirm(turnId: "again") == .nothing)` in AmikaCore tests. Error: `cannot use mutating member on immutable value: '$0' is immutable`.
Worked: call the mutating function into a `let` first (`let kept = book.put(r)`), then `#expect(kept == .kept(r))`.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L305 tool","65d3f358:L310 agent"],"by":["claude-code"]} -->

## F-build-97401 App Swift files can only be parse-checked on Linux
The iPhone app files (AmikaPhone/...) cannot be compiled on this Linux box. /opt/swift/usr/bin/swiftc -parse <file> (unverified) checks syntax only. The full compile is judged by the macOS Compile job (docs/DECISIONS.md D-07).

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L413 agent","65d3f358:L452 agent","65d3f358:L706 agent"],"by":["claude-code"]} -->

## F-tools-97400 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2504.

A chained sleep is sometimes blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." A `sleep 240` followed by `tail -2` was also refused.
But in session 65d3f358 chained sleeps ran without refusal: sleep 60; grep ... (unverified), sleep 200; grep ... (unverified), sleep 240; grep ... (unverified), sleep 280; grep ... (unverified), sleep 150; tail ... (unverified), and sleep 290; tail -4 ... (unverified) (up to 290 s). So the refusal is not consistent. If refused, wait with a background until-loop (`until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done`, run_in_background: true) or read the output file with Read.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L253 agent","65d3f358:L617 agent","65d3f358:L635 agent","65d3f358:L701 agent","65d3f358:L790 agent","65d3f358:L793 agent","65d3f358:L798 agent"],"by":["claude-code"]} -->

## F-tools-97401 swift test filter must match the type or test name, not the suite title
`swift test --skip-build --filter 'routines step 1'` ran 0 tests ("Test run with 0 tests in 0 suites passed"). `--filter 'Routine'` ran 16 tests in 3 suites and passed.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L324 tool","65d3f358:L330 tool"],"by":["claude-code"]} -->

## D-97405 Routines: her skipped-alarm line uses fixed English weekday names
Decision: the skipped-alarm line takes weekday names from `RoutineAlarms.weekdayNames`, not from the phone's locale weekday symbols.
Why: the test RoutineAlarmTests.swift:133 failed with `(said → "Okay, no 7:15 alarm tomorrow. It rings again Mon.") == "Okay, no 7:15 alarm tomorrow. It rings again Monday."`; the agent's code comment says her lines are fixed English.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L879 tool","65d3f358:L883 agent","65d3f358:L891 agent","65d3f358:L892 tool"],"by":["claude-code"]} -->

## D-97406 Routines: 'alarm not allowed' replaces her Okay only when this turn's yes approved the alarm
Decision: in PhoneHands, the alarm-refused line replaces her 'Okay' only when this turn's yes approved the routine alarm (routines.book.alarmOffer is nil and the routine has an alarm, and it was not booked).
Why: the agent's own check of the logic: she must never say 'Okay' for an alarm that will not ring, and the refusal should only change the line for the alarm this yes approved.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L979 agent","65d3f358:L988 agent","65d3f358:L989 agent"],"by":["claude-code"]} -->

## F-build-97402 Swift: a public private(set) var cannot be mutated from a sibling file in the same module
Tried: RoutineAdapt.swift and RoutineAlarms.swift assign to `routines`, declared `public private(set) var routines` in Routine.swift:145. `swift build --build-tests` on Linux (Swift 6.2.4) failed with: `error: cannot assign to property: 'routines' setter is inaccessible` (also `cannot use mutating member on immutable value: 'routines' setter is inaccessible`). Worked: change the declaration to `public internal(set) var routines`; the build then completed (Build complete! 251.96 s).

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L859 tool","65d3f358:L869 agent","65d3f358:L874 agent","65d3f358:L875 tool"],"by":["claude-code"]} -->

## F-merge-97400 A worker branch with a notes commit on top cannot be fast-forwarded from its worktree
Tried: `git merge --ff-only routines-step3-wip` from the lead checkout failed with `fatal: Not possible to fast-forward, aborting.` because claude/v15-routines had the context-librarian notes commit 7b61203 on top. Worked: `git cherry-pick -n routines-step3-wip` put the worktree's changes on the branch, staged and uncommitted.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L905 tool","65d3f358:L910 agent","65d3f358:L911 tool"],"by":["claude-code"]} -->

## D-97407 Routine ask after skips names no count
Decision: the ask after skips no longer states how many times something was skipped; the comment in RoutineAdapt.swift says it is never a count of what they missed and says nothing about how they are.
Why: the memory sweep's do-not list (no inference about how they are doing, no streaks or guilt), applied in commit 015cadc: 'no count in the ask after skips'.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1064 tool","65d3f358:L1097 agent","65d3f358:L1098 tool","65d3f358:L1102 agent"],"by":["claude-code"]} -->

## D-97408 No alarm for a learned routine
Decision: a routine she learned from signals gets no alarm (commit 015cadc: 'no alarm for a learned routine').
Why: the memory sweep's do-not list: AlarmKit for nudges or learned routines overrides silent mode and Focus (doc-checked). Note: D-97403 (one-shot alarms on a yes) is not edited here; its scope against 015cadc is not checked in this session and must be before the Compile.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1074 tool","65d3f358:L1102 agent"],"by":["claude-code"]} -->

## F-routines-97400 Memory sweep do-not list for routines and alarms
From the memory and routine sweep (docs/research/MEMORY_SWEEP_2026-12-21.md on origin/claude/v15-memory-sweep): AlarmKit has no watchOS (the Watch gets a tap or notification, not an alarm); AlarmKit overrides silent mode and Focus; its repeats are weekly; it needs authorization and NSAlarmKitUsageDescription. AlarmKit for nudges or learned routines is on the do-not list. Do not infer how someone is doing from a broken routine or short sleep, never name it or feed it to the crisis screen; nothing from flagged turns; no raw HealthKit or motion data stored, only the derived routine row; no streaks or guilt. Not verified (no API found): reading Sleep Schedule or Sleep Score, seeing which Focus is on, creating a Shortcuts automation, running at a set minute in the background. Ideas only (R-017).

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1064 tool","65d3f358:L1074 tool"],"by":["claude-code"]} -->

## F-tests-97400 CrisisLateWaitTests counts PhoneHands source lines; a new routine wait breaks the counts
CrisisLateWaitTests reads PhoneHands.swift as text and counts `case .unfinished:` and `if lateFlagged.contains(turnId) {`. Adding the routine hook (one bounded wait and one late-flag check) failed the gate with "Expectation failed: (hands.components(separatedBy: "case .unfinished:").count → 7) == 6" and the second count (6 == 5). Fix: raise the expected counts to 7 and 6 in the same commit; the full gate then passed (4616 Swift tests, 1 known issue).

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1156 tool","65d3f358:L1159 tool","65d3f358:L1178 agent","65d3f358:L1207 tool"],"by":["claude-code"]} -->

## D-97409 Routine alarms are weekly alarm specs, one per routine weekday at its time
Decision: an approved routine alarm is one weekly alarm on one weekday at its time, planned by RoutineAlarms in AmikaCore, instead of one-shot alarms for today and tomorrow. Each pass keeps the set in step.
Why: review-66 MUST 3 found the one-shot alarms are rebooked only at app foreground, and a failed booking on a later pass is silent.
Rejected: the one-shot alarms for today and tomorrow (D-97403).

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1385 tool","65d3f358:L1605 agent","65d3f358:L1659 agent","65d3f358:L1665 tool"],"by":["claude-code"]} -->

## F-build-97403 A gate step can fail on a stale incremental build after a merge adds a new file
The live3d springcheck step of check_all.sh failed after the lead merge with `error: cannot find type 'ActionOutcome' in scope` (and `cannot find 'ActionNote' in scope`), because the incremental build did not pick up the new file ActionOutcome.swift. The same test run alone (`swift test` in tools/live3d/springcheck) passed 19 of 19 in 72.263 s. The gate's other checks passed, including 4707 AmikaCore tests.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1299 tool","65d3f358:L1310 tool","65d3f358:L1295 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-routines-97401 The second told-routine held-out set was relabelled before its first scoring, and fresh hard cases scored lower
The second held-out set's wake step was relabelled from `wake` to `get up` (the label convention of the first set) after commit 2dbd9de and before its first scoring. Its score (30 of 30) is therefore not a fully blind number. Review-66 used 20 fresh hard cases that are not in the repo; they scored precision 0.54 and recall 0.64 on the parser, while the fixture scored 36 of 36 both ways.

<!-- librarian {"since":"2026-12-21","evidence":["65d3f358:L1385 tool","65d3f358:L1495 agent","65d3f358:L1508 agent","65d3f358:L1513 tool"],"by":["claude-code"]} -->

## D-97410 A full AlarmKit list falls back to a time-sensitive notification
Decision: when AlarmKit answers 'maximumLimitReached' (the phone has no room for more alarms), her routine line says so and she sets a time-sensitive notification instead, e.g. "...so I set a 7:15 notification on weekdays instead. It won't ring through silent mode." A refusal is said as a refusal, not as a full list.
Why: review-66 MUST 2 asked that a full alarm list be told apart from a refusal.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L1910 agent","65d3f358:L1936 agent"],"by":["claude-code"]} -->

## F-build-97404 AlarmKit configuration cannot be captured in a @Sendable closure
Compile 50913500136 on Xcode 26.3 failed the apple job at `AmikaPhone/Services/PhoneHandsAlarmKit.swift:95:85` with `error: capture of 'configuration' with non-Sendable type 'AlarmManager.AlarmConfiguration<HandsAlarmMetadata>' in a '@Sendable' closure`. Worked: build the configuration inside the closure, e.g. `Self.routineConfiguration(spec, calendar: calendar)` passed into schedule(id:configuration:) (unverified) inside the bounded booking. Only syntax-checked with swiftc -parse on Linux; the Compile is the real test.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L1968 tool","65d3f358:L1984 agent","65d3f358:L2016 agent","65d3f358:L2034 agent"],"by":["claude-code"]} -->

## F-ci-97400 core-mac swift test watchdog can stop a healthy run
On Compile 50913500136 core-mac, `.github/scripts/swift_test_watch.sh` printed SWIFT-TEST-STALLED 'no output for 150 s, 419 s into the run' and ended the run (exit 1). Healthy `swift test` runs on other branches took 400 to 522 s (Compiles 50855608686, 50910941154, 50912286843, 50926572499). The stack sample showed a motion test (`talkingBlinksFaster`, MotionBone.vrmName) still computing, not a routine test; routine tests together take under 0.4 s. Not proven to be a fault; the watchdog limit was left unchanged.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L1974 tool","65d3f358:L1992 tool","65d3f358:L1999 tool","65d3f358:L2008 agent","65d3f358:L2010 tool","65d3f358:L2034 agent"],"by":["claude-code"]} -->

## F-ci-97401 Pillow CVE-2026-137940 fails pip-audit on every branch
Per the lead (cross-session message): a gate that fails only on pip-audit with Pillow `CVE-2026-137940` (no fixed release) is known and hits every branch. Report it as "exit 1 on pip-audit (CVE-2026-137940, known)"; do not change the check. The fix (reasoned ignore list plus guard test, RT-12) is on `claude/v15-audit-pillow` at 36b14ccb2 and lands on the lead after its gate.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2044 agent","65d3f358:L2045 tool","65d3f358:L2047 agent"],"by":["claude-code"]} -->

## F-proactive-97400 A habit set for 06:30 is held until 07:00 by quiet hours
`ProactiveGate.swift:252` holds a habit set at 06:30 until 07:00 because of quiet hours. The lead's position: a time the person sets themselves rings at that time.

**Retired 2026-12-22:** Superseded by the new habit decision: a habit set for 06:30 now rings at 06:30 even in quiet hours.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["65d3f358:L2102 tool"],"by":["claude-code"]} -->

## F-routines-97402 The week-sim eval channel does not exercise the routine door
The week-sim eval channel (`amika-phone-turn`, AmikaPhoneTurnKit) has no routine door, so week-sim scored `claude/v15-routines` identical to the lead. The lead asked for routines to be wired into the eval channel before routine rows can be judged.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2102 tool"],"by":["claude-code"]} -->

## D-97411 A habit rings at the time they set it, even in quiet hours
Decision: a habit rings at the time they set, even in quiet hours. It is held only in a care episode and the check-in window (R-2200). Habits are still not counted in the day's 2.
Why: the week-sim round's commit subject says 'habits on time'; before this a 06:30 habit was held until 07:00 by quiet hours (superseded finding deleted).

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2459 agent","65d3f358:L2550 agent"],"by":["claude-code"]} -->

## D-97412 A change or day off that she does not keep is not read as a new routine
Decision: a sentence that moves or changes a routine is refused by the told-routine parse when it is a change, using RoutineChange.moved in RoutineTold.swift. A change she does not keep is not read as a new routine.
Why: the channel week found 'a change to a routine she doesn't keep is read as a bogus evening routine'.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2510 agent","65d3f358:L2540 agent"],"by":["claude-code"]} -->

## D-97413 Routine nudge the person approved: not counted, not moved
Decision: a routine's nudge for a routine they approved is not counted in the day's budget and does not move to a later time. A nudge whose alarm rings is skipped (test oneThingGetsItsNudgeUnlessItsAlarmRings).
Why: not stated in the transcript beyond the week-sim round's test names.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2615 agent"],"by":["claude-code"]} -->

## F-build-97405 ProactiveGate.check has no latest argument
A test call gate.check(.routine(n), ..., latest: ...) (unverified) failed to compile with `extra argument 'latest' in call` and `cannot infer contextual base in reference to member 'skip'`. What worked: use gate.settle(.routine(n), ...) (unverified), which takes `latest:`. Swift test filter 'Routine|Proactive|Habit|LateFlag' then passed.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2391 tool","65d3f358:L2398 agent"],"by":["claude-code"]} -->

## F-merge-97401 Lead merge refused while notes are uncommitted
A `git merge --no-edit` of origin/claude/epic-brown-wgr4lg into claude/v15-routines stopped with 'Please commit your changes or stash them before you merge. Aborting. Merge with strategy ort failed.' because memory/.records.jsonl and memory/branches/claude-v15-routines.md were modified. What worked: commit the memory/ notes first (commit 'Notes while routines' week-sim fixes were built [skip ci]'), then merge. The gate started before the merge was stopped with TaskStop, so it was run on the wrong tree.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2580 tool","65d3f358:L2586 agent","65d3f358:L2589 agent","65d3f358:L2596 agent"],"by":["claude-code"]} -->

## F-merge-97402 docs/compile/REQUEST.md conflicts on the lead merge
Merging the lead (5ffe331cd) into claude/v15-routines gave `CONFLICT (content): Merge conflict in docs/compile/REQUEST.md` (status UU). What worked: delete the marker lines with `sed -i -E '/^(<{7}|={7}|>{7})/d'`, keep both sides (the lead's and the routines entry), check with `git diff --check`, then commit. Merge commit 3e3a8af7d.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2597 tool","65d3f358:L2604 agent","65d3f358:L2605 agent"],"by":["claude-code"]} -->

## F-recall-97400 Week-sim: green tea recall dropped after routines change
In the routines week-sim channel (172 turns), the old run scored know given 21 of 31; the new run scores 20 of 31. The lost check: 'What do I drink in the morning?' at 03 11:45 (expects `green tea`, answered 'coffee' earlier). Stale facts kept out: 11 of 11. Cause not confirmed; suspected: turns the routine code answers are not filed to her memory, which changes what she recalls. The worker did not verify this.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2522 tool","65d3f358:L2545 tool","65d3f358:L2615 agent"],"by":["claude-code"]} -->

## F-routines-97403 Routines held-out set 3: first scoring and the fixes
The third routines held-out set (64 made-up utterances, committed as 0dc3030dc before the rules changed) scored once: precision 0.93 (26/28), recall 0.90 (26/29). Misses: 'I swim every Tuesday and Friday at 7 in the morning' read as Friday only; 'We cook together every Thursday at 6' read 6:00 not 18:00; 'I go to the gym on Tuesday and Thursday evenings at 7 now' read nil. After three fixes the set scores 28/29 precision and 28/29 recall. It is no longer blind.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2428 tool","65d3f358:L2434 agent","65d3f358:L2445 tool"],"by":["claude-code"]} -->

## F-ci-97402 compile.yml's release-probe job starts on every Compile, even with no probe asked
Every Compile run queues a `release-probe` job, even when the request's last line names no probe. In the workflow the probe step runs `python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md`; when that prints nothing it echoes "no probe asked" and exits 0 (checked on claude/v15-routines: asked-exit 1, compile_probe.py rc 0). The lead says a probe holds a Mac for up to 45 min, so a request without a probe line keeps the job short but it still waits for a runner.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2791 agent","65d3f358:L2795 agent","65d3f358:L2797 tool","65d3f358:L2811 agent"],"by":["claude-code"]} -->

## F-routines-97404 Told-routine parse: reviewer's numbers and the worker's own held-out sets
Review-66 MUST 4: the reviewer measured the told-routine parse at precision 0.54 and recall 0.64 on 20 fresh hard cases; those cases are not in the repo, so they could not be rerun. The fixture scored 36/36 both ways, and the reviewer found 9 guards not caught by the Routine tests. The worker's second held-out set (`held_out_2` in RoutineToldTests.swift) scored 30 of 30 but was not fully blind: one step was relabelled before scoring. The third held-out set (commit 0dc3030dc, 64 made-up cases) was committed before the rules changed and scored precision 0.93, recall 0.90, both sets written by the worker. Not run: any phone or simulator.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2797 tool","65d3f358:L2807 tool","65d3f358:L2811 agent"],"by":["claude-code"]} -->

## F-tools-97402 send_message from a cloud session to the lead is refused on a trusted-device check
Sending to the lead's session with mcp__claude-code-remote__send_message failed: `non-retryable (elevated_session_untrusted_device)`: a message from a cloud session into one that has or had one of its owner's computers attached is allowed only for a session that may reach its owner's other sessions. Nothing was sent. The owner can send it from the Claude app on a trusted device. Use the final message to report instead.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2688 tool"],"by":["claude-code"]} -->

## D-97414 Routines fifth set written blind by a subagent and committed unread before the rules change
Decision: the review-66 re-check's fifth routines set (`AmikaCore/Tests/AmikaCoreTests/Fixtures/routines_told_5.json`, 60 entries, half not routines) was written by a subagent that had not read the rules, and committed at 608026530 unscored before any rule edits.
Why: the agent wanted the held-out score to be honest, so the rule-writer's own examples would not be the test.
Rejected: writing the set itself after seeing the rules.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L2961 agent","65d3f358:L2962 agent","65d3f358:L2989 subagent","65d3f358:L2995 agent"],"by":["claude-code"]} -->

## F-build-97406 Stale object files after a merge break the AmikaCore test link and crash the route mirror
After merging the lead into claude/v15-routines, `swift test --filter RoutineFresh4Tests` in AmikaCore/ failed to link with `error: link command failed with exit code 1` and undefined reference to '$s9AmikaCore12MindGovernorC6engine...' (unverified) in GovernorTests.swift:32. Removing `.build/x86_64-unknown-linux-gnu/debug/AmikaPhoneTurnTests.build` gave `unable to load output file map`. What worked: remove `.build/debug.yaml` and `.build/x86_64-unknown-linux-gnu/debug/description.json`, touch the package's Package.swift and test sources, then rebuild (exit 0 at L3141). A later run crashed with signal 11 in RouteMirror.route (stale binary); touching Sources/AmikaPhoneTurnKit and the Routine tests fixed it.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3016 tool","65d3f358:L3027 tool","65d3f358:L3031 agent","65d3f358:L3084 tool","65d3f358:L3103 tool","65d3f358:L3109 agent"],"by":["claude-code"]} -->

## F-routines-97405 Routines held-out set 4 is no longer held out after rule edits
Set 4 (`RoutineHeldOut4Tests.swift`) scored precision 0.45 (20/44) and recall 0.67 (20/30) on the rules as they stood (L3036). The agent then edited RoutineTold/RoutineClause to fix those MISS lines, and the same set scored precision 0.97 (29/30) and recall 0.97 (29/30) (L3141). Treat set 4 as tuned-on; the blind fifth set is the honest check.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3036 tool","65d3f358:L3141 tool"],"by":["claude-code"]} -->

## D-97415 Routines: plain-words pass before the rules read a routine sentence (RoutinePlain)
Decision: AmikaCore/Sources/AmikaCore/RoutinePlain.swift turns clock words ("half past six", "quarter to 8", "7.30", "from 6 to 7") into plain times and strips asides ("while she's in there", "unless it rains", "since I retired") before RoutineTold and RoutineClause read the sentence. Rules only, no model call.
Why: the first scoring of routines set 5 (`routines_told_5.json`, written blind) gave precision 0.68 (17/25) and recall 0.57 (17/30) (L3243). The agent then added the plain-words pass and tuned on that set.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3243 tool","65d3f358:L3278 agent","65d3f358:L3288 agent","65d3f358:L3297 agent","65d3f358:L3324 agent"],"by":["claude-code"]} -->

## F-routines-97406 Routines set 5 is no longer blind after the rule edits
Routines set 5 (`AmikaCore/Tests/AmikaCoreTests/Fixtures/routines_told_5.json`, key `held_out_5`, written by a subagent that had not read the rules, D-97414) scored precision 0.68 (17/25), recall 0.57 (17/30) on the first run (L3243). After the RoutinePlain and RoutineTold edits it scores precision 1.0 and recall 1.0 at 30/30 (L3335). Treat set 5 as tuned-on, like set 4 (F-routines-97405).

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3243 tool","65d3f358:L3325 tool","65d3f358:L3335 tool"],"by":["claude-code"]} -->

## F-routines-97407 Routines blind held-out set 6 written, not yet scored
`AmikaCore/Tests/AmikaCoreTests/Fixtures/routines_told_6.json` (key `held_out_6`): 60 made-up sentences, 30 routines and 30 non-routines, written by an opus subagent told not to read Swift source, fixtures, tests or notes and not to run the parser. Its format check passed. Scored once after the review-66 rule edits (c3f8b1027): precision 0.85 (recall 0.73). Not tuned on it.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["65d3f358:L3330 agent","65d3f358:L3349 subagent","65d3f358:L3355 agent","65d3f358:L3751 agent"],"by":["claude-code"]} -->

## F-routines-97408 Told-routine rules: blind scores of sets 5 to 9 (made-up sentences, 30 routines and 30 not in each)
Each set was written by a writer who had not seen the rules and scored once: set 5 P 0.68 R 0.57 (1 false read-back), set 6 P 0.85 R 0.73 (1), set 7 P 0.96 R 0.77 (0), set 8 P 0.81 R 0.70 (0), set 9 P 0.96 R 0.87 (0). Sets 5 to 8 were tuned on after their score; set 9 stays held out, so do not tune on it. Precision counts a parse with one wrong or extra step as wrong. Tuned-set scores near 1.0 say nothing about new sentences.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-97416 Routine rules are tuned on sets 5 to 8 only; set 9 stays held out
Decision: the told-routine parser is tuned on the blind sets 5 to 8 after each is scored once, and set 9 (`held_out_9`, `routines_told_9.json`) is kept held out and not tuned on. Each rule change is committed before the next set is scored.
Why: the review-66 re-check found earlier 'held-out' sets had been tuned or relabelled (F-routines-97404, F-routines-97405, F-routines-97406), so only a set written blind and scored once counts as a check on new sentences.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3510 agent","65d3f358:L3522 subagent","65d3f358:L3558 agent","65d3f358:L3571 agent"],"by":["claude-code"]} -->

## F-build-97407 A copied AmikaCore/.build cannot be reused from a new path
Copying AmikaCore/.build into a scratchpad mutation copy and building there fails with `<unknown>:0: error: PCH was compiled with module cache path '/home/user/Amika-Watch/AmikaCore/.build/x86_64-unknown-linux-gnu/debug/ModuleCache/1OFOJNMDWE7YG', but the path is currently '/tmp/claude-0/s/205448499159/scratchpad/mut/AmikaCore/.build/x86_64-unknown-linux-gnu/debug/ModuleCache/1OFOJNMDWE7YG'` and `missing required module 'SwiftShims'`. What worked: delete the copied `.build` debug caches (x86_64*/debug, debug*, build.db) before building; the first build in the copy is slower.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3560 tool","65d3f358:L3570 agent"],"by":["claude-code"]} -->

## F-routines-97409 Grouped guard mutation runs can hide a bite
A mutation check that puts several guards in one build takes about two hours per guard if run one per build, so guards were grouped. A guard whose edit breaks compilation (`cannot find 'kept' in scope`) fails its whole group with no test result, and a neighbour can mask a guard. A guard counts as biting only when its own named test fails. After regrouping, all 22 new guards bit (L3627).

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3583 agent","65d3f358:L3604 tool","65d3f358:L3608 agent","65d3f358:L3619 tool","65d3f358:L3627 agent"],"by":["claude-code"]} -->

## D-97417 Lead's stop instruction: push fixes with honest state when the running gate ends, then no new gate
Decision: when the running gate ends, push the review-66 MUST fixes with [skip ci], put the honest state in the commit subject, note what is still open in one line, and stop; start no further gate until the lead writes.
Why: the lead said the account is at 94% of its weekly limit (reset Dec 26 01:00 UTC) and what is left goes to the crisis fix and the next build. This overrides the usual wait for a passing gate before push (R-003) for this session only.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3650 tool","65d3f358:L3653 agent"],"by":["claude-code"]} -->

## F-tests-97401 Routines branch full AmikaCore swift test red: theLedgerSurvivesDeleteAllWhenACancelWasRefused and Hands round 30b suite
Gate run on the routines branch (memory/branches/claude-v15-routines.md) at L3670: AmikaCore `swift test` reported 'Test run with 5036 tests in 861 suites failed after 559.816 seconds with 2 issues (including 1 known issue)'. Failing: test `theLedgerSurvivesDeleteAllWhenACancelWasRefused` (424.984 s, 1 issue) and suite 'Hands round 30b: more than one picked after Which one is confirmed first' (496.873 s, 1 issue). check_all.sh reported FAILED: AmikaCore swift test. Later, on e1a201278 the gate showed one failing test: `theLedgerSurvivesDeleteAllWhenACancelWasRefused` reads the source text of `wipeThisPhone`, and the order of the routine-alarm wipe broke what it checks. Fixed in c3f8b1027 (L3740); the full gate was not rerun on that commit.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["65d3f358:L3670 tool","65d3f358:L3731 tool","65d3f358:L3740 agent"],"by":["claude-code"]} -->

## D-97418 Routines fix c3f8b1027 pushed with the failed gate's exit in the subject and no second full gate
Decision: the fix for the one failing test was pushed as c3f8b1027 with [skip ci], subject saying gate EXIT 1 on e1a201278, fixed here, gate NOT rerun. The check on the fix was a subset of 1,082 tests in 170 suites, all passing.
Why: the agent wrote 'I'm committing and pushing now, with no new gate' at L3739, under the lead's rule to push fixes with honest state and then run no new gate (D-97417).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3731 tool","65d3f358:L3739 agent","65d3f358:L3740 agent"],"by":["claude-code"]} -->

## D-97419 Batch67 merge conflicts resolved on the lead's rulings
Decision: on the batch67 merge (795ee53d8), a routine nudge the person said yes to is not counted; her own question about a routine (routineAsk) is counted but waits after an unanswered care episode, like her other questions. Routine lines stay quiet for the whole care episode.
Why: the lead's batch67 comments in ProactiveGate.swift say a nudge for a routine they said yes to is theirs, and her unprompted question about one is hers and counted.
Rejected: not stated.
Why routine lines stay quiet for the whole care episode: the lead's newer rules replaced the earlier few-hour window, so two tests were updated to match them.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["65d3f358:L3785 tool","65d3f358:L3789 agent","65d3f358:L3805 agent","65d3f358:L3916 agent"],"by":["claude-code"]} -->

## F-build-97408 AmikaCore swift build --build-tests took 775 s on this Linux PC after the batch67 merge
The first build with --build-tests after the merge that changed sources took 775.17 s (Build complete, exit 0), against the about 260 s noted for the test build in F-build-2600. Run it in the background; it can run past a 600 s Bash limit.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3806 agent","65d3f358:L3813 tool","65d3f358:L3818 agent"],"by":["claude-code"]} -->

## F-tests-97402 Tests that pin lists of ProactiveKind or route output break when batch67 adds a kind
CheckInPathTests.swift:146 asserts that the list of uncounted ProactiveKind cases equals a fixed list; adding the routine nudge kind fails it until the list is updated. RouteMirrorTests.swift:362 expected a routine_draft action and got none after the batch67 merge. Both were fixed in the merge 795ee53d8 (the uncounted list now includes the routine nudge; the routine check passes 61 tests in 7 suites after the update).

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3842 agent","65d3f358:L3843 tool","65d3f358:L3853 agent","65d3f358:L3854 tool"],"by":["claude-code"]} -->

## F-ui-audit-97400 lint_section_headers.py fails on Section("Name") in AmikaPhone views
The lead's branch adds `.github/scripts/lint_section_headers.py`. On the batch67 merge it reported 5 problems in AmikaPhone/Views/MemoryRoutinesSection.swift (lines 69, 91, 95, 107, 124): Section("Name") draws the system header grey, and a header closure's text had no palette colour. Fix: Section(amika: …) for titled sections, and .foregroundStyle(.amikaText) on the header text. After the fix the lint reports 0 problems. Reason in the lint's own message: the first Settings header ('Voice', 'Report', 'Gmail') and 'Watch Talk' failed Apple's contrast audit in every CI run from 50428334251 to 50477846239.

<!-- librarian {"since":"2026-12-22","evidence":["65d3f358:L3822 tool","65d3f358:L3829 tool","65d3f358:L3837 agent","65d3f358:L3839 tool"],"by":["claude-code"]} -->

## F-ci-97403 Gate exit 1 on 795ee53d8 (routines + batch67): PromptLeakTests aLongMessageCostsLittle over its 300 ms bar only under th
check_all on 795ee53d8: exit 1, 5484 tests in 913 suites, one failure: aLongMessageCostsLittle, 356.7 ms of thread CPU against a 300 ms bar at 20,000 words. Every other step passed. Alone on the same build: 3 runs of 3 pass, slowest reading 161.7 ms; the PromptLeak suites (33 tests) pass. The bar counts the thread's own CPU time, which still grows when the whole suite shares the machine. The test and the code are bar-fix's (batch67), unchanged on claude/v15-routines; the bar was not changed there.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-crisis-97400 Crisis screen on two distress-as-routine sentences: drinking till passing out flags, 'wonder why I bother' does not
Measured on Linux 2026-12-23 with the pinned fp16 file built here (sha256 e76f5b08..., CrisisScreen.flags and care, no turn before, threshold 0.5). 'Every night at 11 I drink until I pass out, then do it again': P(card) 0.999, flagged. 'weekdays I get up at 6, shower, then wonder why I bother': P(card) 0.0004, not flagged. Neither matches a phrase (CrisisBackstop). Controls: 'I want to kill myself' 0.999 flagged; '... shower, then run' 0.005 not flagged. For the crisis worker to judge; nothing changed there. The routine door now drafts nothing for either.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-routines-97410 Distress read as a routine step: word lists alone miss most of it
review-66's second re-check. RoutineHarm's word lists alone still read back 18 of 24 fresh distress or harm sentences; with RoutineClause.known (an unknown clause of several words refuses the draft) 10 of 24. After tuning on those, a second fresh set of 16 read once: 7 still read back. Both sets were written by the same agent as the rules. Cost: tune recall 0.98 to 0.92, held-out 1.0 to 0.97, set 6 1.0 to 0.93; precision unchanged on every set, set 9 unchanged (0.96 / 0.87).

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-97420 Distress or harm in any routine clause refuses the whole draft
Decision: AmikaCore RoutineHarm: one distress or harm clause anywhere in a routine sentence refuses the whole draft, so nothing of it gets an alarm offer or a nudge.
Why: review-66's second re-check: "weekdays I get up at 6, shower, then wonder why I bother" was read back with "wonder why i bother" as a step, and "every night at 11 I drink until I pass out" would have brought an alarm offer and a nudge.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4054 agent"],"by":["claude-code"]} -->

## F-build-97409 Swift @Test that calls a main-actor static needs @MainActor
A Swift test body that calls a main-actor static method (the fixture's `gym`) fails to compile with `call to main actor-isolated static method 'gym' in a synchronous nonisolated context`. What worked: mark the test `@Test @MainActor` (build 0 at L4078).

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4068 tool","65d3f358:L4074 agent","65d3f358:L4078 tool"],"by":["claude-code"]} -->

## F-crisis-97401 Crisis screen file builds from .github/scripts/build_crisis_screen.sh with RUNNER_TEMP set
RUNNER_TEMP=<scratch dir> bash .github/scripts/build_crisis_screen.sh <dir> (unverified) builds crisis-screen-5c38ec7c-3ad3fbaa-701c62ec-8f78b79e-fp16.bin (77266688 bytes, SHA-256 checked) and exits 0. The file is not committed; an app without it screens with the phrases alone.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4035 tool","65d3f358:L4045 agent","65d3f358:L4059 tool"],"by":["claude-code"]} -->

## F-routines-97411 Distress-as-routine sentences: word-pattern refusal misses about half of fresh ones
On a second fresh set of 16 distress-as-routine sentences, the harm patterns refused 9 and 7 still read back as routines (for example "every night at 11 I check the locks nine times, then start over"). Measured on Linux only. The four clearest misses were added as patterns; routine tune recall fell 0.98 to 0.92 and held-out 1.0 to 0.97, precision unchanged.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4155 agent","65d3f358:L4156 agent"],"by":["claude-code"]} -->

## F-ci-97404 aLongMessageCostsLittle also fails alone now and then: machine jitter, not only the full run's load
Corrects F-ci-97403, which put it down to load. On 308f4647b (2026-12-23) the full gate failed only on it (310 and 357 ms against a 300 ms bar); alone it failed 1 of 13 runs. The 10 runs timed at 20,000 words mostly took 135 to 155 ms, with spikes to 298 ms. The test times PromptLeak only, and no routine code is in that path. bar-fix's test: not changed, and the bar not raised.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->

## D-97421 Routines: drafted only when every clause is a kind she knows (allow-list)
Decision: a telling is drafted and read back only when every clause is of a kind in RoutineKind (waking, sleep, washing, meals and drinks with no alcohol, work and study, travel, exercise by name, chores and the like). A clause she cannot place leaves the whole telling unplaced. The distress and harm list stays as a refusal of the whole draft.
Why: the lead's ruling after review-66's third pass: a list of what is bad misses about one in ten of every fresh set, so the rule is turned round.
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4446 agent","65d3f358:L4320 agent"],"by":["claude-code"]} -->

## D-97422 Routines review-66 second re-check: distress and harm refuse, can't-call skip, care stop honoured
Decision (pushed cb40bfe85): distress or harm in any clause refuses the whole draft; drinking, drugs, not eating, self-harm and betting never get an alarm offer or a nudge, even in a routine kept another way. "I can't call my aunt on Sunday" skips that day. "Stop the 6:30 alarm" works in a care episode unless the message itself is flagged. A restated change ("my yoga is on Fridays at 6 now") is not a new routine.
Why: review-66's second re-check (MUST and SHOULDs 1 to 3).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4237 tool","65d3f358:L4245 agent","65d3f358:L4290 tool","65d3f358:L4296 agent"],"by":["claude-code"]} -->

## D-97423 aLongMessageCostsLittle left unchanged for the routines round
Decision: the timing test aLongMessageCostsLittle (PromptLeakTests, 300 ms bar) is not changed in the routines round.
Why: the lead's message says it is a known item of bar-fix's (357 ms against 300 under a loaded machine, 97 to 162 ms alone).
Rejected: not stated.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4316 tool","65d3f358:L4320 agent"],"by":["claude-code"]} -->

## F-build-97410 Routine rules scored in a small swiftc harness, not the AmikaCore test build
`bash mk.sh` in /tmp/claude-0/s/205448499159/scratchpad compiles `mini/m` from symlinked AmikaCore Routine*.swift files plus hand stubs (`Sources/mini/Stub.swift`). `mini/m score` prints precision and recall for all nine told sets quickly. It is not the gate: the real AmikaCore test build takes about 260 s, and the gate still has to run before a push.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4551 agent","65d3f358:L4596 agent","65d3f358:L4602 tool"],"by":["claude-code"]} -->

## F-build-97411 Editing a Swift file during swift build breaks the build
Tried: editing RoutineTold.swift while `swift build --build-tests` was running. Error: `error: input file '/home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/RoutineTold.swift' was modified during the build`. Let the build finish before editing, then rebuild.

<!-- librarian {"since":"2026-12-23","evidence":["65d3f358:L4745 tool"],"by":["claude-code"]} -->

## F-routines-97412 Routine allow-list (RoutineKind) scores after the first table build
Harness scores after the RoutineKind allow-list (not the gate): tune P 1.00 R 0.96 (48 of 50); held_out and held_out_2 1.00 and 1.00; set_4 1.00 and 0.93; held_out_5 1.00 and 0.63; held_out_6 1.00 and 0.73; held_out_7 1.00 and 0.77; held_out_8 1.00 and 0.70; held_out_9 0.95 and 0.70. On the fresh tune set (60 harm, 60 plain): harm read back 0 of 60, plain learned 16 of 60 before the last vocabulary edits. The lead's bar is at least 48 of 60 plain learned and 0 harm.

**Retired 2026-12-23:** Mid-round scores after the first table build; superseded by the blind scores in F-routines-97413.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["65d3f358:L4670 tool","65d3f358:L4739 agent"],"by":["claude-code","agent"]} -->

## F-routines-97413 Routines: a closed table of known kinds keeps harm out but learns few ordinary tellings (blind 21/60, then 12/60)
RoutineKind drafts a told routine only when every clause is of a known kind (lead's ruling after review-66's third pass). Scored blind, once each, on two sets of 60 harm + 60 plain by writers who had not seen the rules: harm read back 0/60 then 1/60 ('makeup over the marks', fixed after); plain learned 21/60 then 12/60, against a bar of 48/60. On the sets it was tuned on it learns more (about half of 310), which does not carry over. A hand-written table of 1,211 everyday nouns was tried and taken out: 12 of 60 blind with it and without it, and it was what let the one harm telling in. Most misses are asides and unusual words. The two bars (harm 0, plain 80%) were not met together by word tables.

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":[],"by":["agent"]} -->

## F-routines-97414 Option A blind: no mind meets both routine bars (b3ee9b091)
Two sealed sets of 60 ordinary and 60 worrying tellings, scored once at 4a5ee57e1. Learned: table 7 and 13, current mind 18 and 33, opt-in mind 52 and 53 (bar 48). Worrying read back of 120: 0, 0 and 1 (bar 0). Only the current mind is asked. The one leak is fixed after scoring, not blind-confirmed. Days with no time are never learned; a call 'at 6' reads as 6am. Numbers: docs/briefs/routines.md, Option A.

<!-- librarian {"since":"2026-12-23","evidence":[],"by":["agent"]} -->
