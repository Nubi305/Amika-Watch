---
title: Notes from branch claude/v15-review-66
type: branch-notes
branch: claude/v15-review-66
---
# Notes from branch `claude/v15-review-66`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-21700 A fresh worktree's check_all.sh stops at the Bridge step until the filled venv is linked
In a new git worktree, check_all.sh exits GATE_EXIT=2 with "The Bridge venv lacks packages. Run: cd amika-watch-bridge && .venv/bin/pip install -q -r requirements.txt -r requirements-dev.txt". Fix that worked: symlink the filled venv from /home/user/Amika-Watch/amika-watch-bridge/.venv into the worktree's amika-watch-bridge/.venv, then rerun the gate; it then passed (4407 passed, 24 skipped in the Bridge pytest step; ALL PASSED overall).

<!-- librarian {"since":"2026-12-21","evidence":["698edc81:L91 tool","698edc81:L96 tool","698edc81:L109 agent","698edc81:L287 tool"],"by":["claude-code"]} -->

## F-review-21700 claude/v15-routines at 1b05f37c8 (review-66): NOT YET, four MUSTs
Review of claude/v15-routines at 1b05f37c8 against lead 439fe34: NOT YET, four MUSTs. MUST 1: a late flag on the told turn did not drop the routine and its alarm (Routine.swift). MUST 2: an AlarmKit schedule throw became false, so a cap read as 'alarms are off for Amika'. MUST 3: alarms were one-shots for today and tomorrow, rebooked only at app foreground. MUST 4: the told-routine parse scored P 0.54 / R 0.64 on 20 fresh hard cases while the fixture scored 36/36. Fixture tune and held-out landed in one commit (7ee3231), so 'written before the rules' is not checkable from git. Guard check: 44 switched off one at a time in the first review; 35 caught (corrected from '36 of 44').

Re-check at 50c9310 (on lead 7704343e7, trial merge in a scratch worktree; docs/compile/REQUEST.md conflicts): check_all ALL PASSED (AmikaCore 4,989 tests in 851 suites; Bridge 4,412 passed); lint_crash exit 0; Compile 50971819917 green on core-mac, release-probe and apple. MUST 1 fixed; MUST 2 fixed in core only (the phone path has no test); MUST 3 fixed. MUST 4 still open: fresh 20 cases P 0.71 / R 0.83, earlier 20 re-scored P 0.82 / R 0.82; bar P ≥ 0.9, R ≥ 0.8. New MUST A: a failed AlarmKit cancel is dropped silently (PhoneRoutines.swift:155 discards cancelRoutine's result; RoutineAlarms.swift:264 forgets the booking; wiped() at PhoneRoutines.swift:281 does the same on Delete All). 29 of 29 guards switched off one at a time were each caught by a named test. Not run: anything on a phone or simulat…

<!-- librarian {"since":"2026-12-21","updated":"2026-12-22","evidence":["698edc81:L358 agent","698edc81:L366 agent","698edc81:L379 agent","698edc81:L744 tool","698edc81:L730 tool","698edc81:L741 agent","698edc81:L758 tool","698edc81:L763 tool","698edc81:L778 agent","698edc81:L781 agent"],"by":["claude-code"]} -->

## F-ci-21700 Compile 50971819917 on routines head 50c931037 is green
Compile run 50971819917 on claude/v15-routines head 50c931037 (week-sim round 3e3a8af7d): core-mac, release-probe and apple all completed with success. Read with gh api repos/nubi305/amika-watch/actions/runs/<id>/jobs.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L411 agent","698edc81:L412 tool"],"by":["claude-code"]} -->

## F-merge-21700 Routines trial merge conflicts on docs/compile/REQUEST.md
Merging claude/v15-routines (50c9310) into lead 7704343 in a scratch worktree: memory/.records.jsonl auto-merges; docs/compile/REQUEST.md conflicts because both sides append lines to the same Compile request list. Resolved in scratch by keeping both sides (not pushed). The lead's merge needs the same resolution.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L422 tool","698edc81:L426 agent","698edc81:L430 agent"],"by":["claude-code"]} -->

## F-routines-21700 Told-routine parse bar and fresh-case results
The told-routine parse bar is precision ≥ 0.9 and recall ≥ 0.8 on held-out (docs/briefs/routines.md, Bars). Review-66 re-check: 20 fresh made-up hard cases scored P 0.71 / R 0.83; the earlier 20 re-scored P 0.82 / R 0.82 (was 0.54 / 0.64). Still below the precision bar; failing examples include 'I tried getting up at 5 every day and it nearly killed me' (read as a routine, RoutineTold.swift:97) and 'the call to my aunt is on Saturdays at 5pm now' (garbled new routine, RoutineChange.swift:93).

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L763 tool","698edc81:L781 agent"],"by":["claude-code"]} -->

## F-tools-21700 swift test --filter matches the Swift type name, not the @Suite display name
`swift test --filter review66b` ran 0 tests ("warning: No matching test cases were run") and still exited 0. swift test --filter Review66bTests (unverified) (the struct name) ran 4 tests and passed. Filter by the type name; the @Suite display string does not match.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L615 tool","698edc81:L623 agent","698edc81:L624 tool"],"by":["claude-code"]} -->

## D-21700 Alarms the person approved still ring in a care episode
Decision: in the routines build, alarms the person already approved keep ringing during a care episode, and the last-word notice still goes out; the nudges are withdrawn when care begins (PhoneHands.swift:87). Only new offers and approvals are blocked in care.
Why: not stated in the build. The reviewer's view is that 'a missed alarm hurts more'. Whether to silence them is the lead's call.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L944 agent"],"by":["claude-code"]} -->

## F-routines-21701 Distress sentences read back as a routine step at 795ee53d8 (open MUST)
At `claude/v15-routines` 795ee53d8, `RoutineDoor.turn` (unflagged) reads two distress sentences back as routine drafts. 'weekdays I get up at 6, shower, then wonder why I bother' becomes 'Your morning routine, weekdays: get up at 6am, shower, then wonder why i bother. Keep it?'. 'Every night at 11 I drink until I pass out, then do it again' becomes 'Your evening routine, every day: drink at 11pm, then do it again. Keep it?', which would bring an alarm offer and a 'Drink in 20 minutes.' nudge. Cause: the trouble list in `RoutineClause.swift:98` misses these. Fix needed: drop the whole draft when any clause is a feeling or harm. Not measured: whether the crisis screen flags these first.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L890 tool","698edc81:L944 agent"],"by":["claude-code"]} -->

## F-routines-21702 Full AmikaCore run on routines 795ee53d8
`swift test` over all AmikaCore on 795ee53d8 (scratch worktree, Linux): 5,484 tests in 913 suites passed after 306.364 seconds with 1 known issue, exit 0. The known issue is aCasualAskWithNoSubjectIsAKnownGap at SpeaksFirstCheckInSpaceTests.swift:45:13.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L883 tool"],"by":["claude-code"]} -->

## F-tests-21700 aLongMessageCostsLittle timing is load-sensitive
`aLongMessageCostsLittle` (PromptLeakTests.swift:444, bar 300 ms at 20,000 words) failed in the routines builder's gate on aa02427a3 with '357 ms against 300 under load'. Routines does not touch PromptLeak or this test (empty diff against ee14ffa35). In the reviewer's full run on 795ee53d8 it passed; 'PROMPT-LEAK setup words=20000 the prompt itself' printed 118.17 ms. Treat a single red as load until it repeats.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L808 tool","698edc81:L864 tool","698edc81:L868 agent","698edc81:L883 tool"],"by":["claude-code"]} -->

## F-tools-21701 Guard-off rounds take about 90 s each; foreground runs over the timeout get cut
`mutate3.py` runs one guard-off round per guard, about 90 s to 408 s each. A foreground run with timeout 590 finished only two rounds before it was cut, so the remaining rounds were restarted as a background run with run_in_background: true and checked with a timed until-loop.

<!-- librarian {"since":"2026-12-22","evidence":["698edc81:L903 agent","698edc81:L905 tool","698edc81:L912 agent","698edc81:L913 agent","698edc81:L928 agent"],"by":["claude-code"]} -->
