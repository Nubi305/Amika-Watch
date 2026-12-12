---
title: Notes from branch claude/v15-fable-review-app
type: branch-notes
branch: claude/v15-fable-review-app
---
# Notes from branch `claude/v15-fable-review-app`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1200 Failing review tests for open items are kept on the review's own branch, under docs/reviews/tests-on-lead/
Decision: when a review finds an open item, its failing test goes in docs/reviews/tests-on-lead/ on claude/v15-fable-review-app, and the lead is told to copy it into AmikaCore/Tests/AmikaCoreTests/ to run.
Why: the brief allows pushes only to the review's own branch (no pushes to the lead's branch), as the agent said when sending the lead round 5.
Rejected: pushing the test to the lead's branch (not allowed by the brief).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L909 agent","dc57bcd2:L30 tool"],"by":["claude-code"]} -->

## F-tools-1200 A rm -rf with a shell variable in the path is denied by the safety check
`rm -rf $W` with a shell variable was refused: 'Permission for this command was denied by a built-in Claude Code safety check, not by the user.' The check stops rm when the variable is unset or empty. Use a literal absolute path, or run git worktree remove --force on a worktree instead.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L720 tool","dc57bcd2:L722 agent"],"by":["claude-code"]} -->

## R-1200 Fable review sessions push only to their own branch and dispatch no CI
From the review brief (docs/briefs/fable-review-app.md): 'No pushes to any branch but yours. No CI dispatches.' Review fixes that belong to a worker are reported to the lead, not pushed to the lead's or a worker's branch.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L30 tool"],"by":["claude-code"]} -->

## F-fable-app-review-1200 The Fable app review (review sessions, R-1200) keeps its rounds in docs/reviews/fable-app.md
The Fable app review (review sessions, R-1200) keeps its rounds in docs/reviews/fable-app.md. Rounds 7, 8 and 14 were pushed there with [skip ci] (65a2e1c, 9149a26, 6de916a). The rounds test whether a request is for the Mac (MacNeed.of) or for her hands (Hands.intent), which phone-turn's rule decides. Round 8: 10 of 18 new talk sentences still misread; round 14 (6de916a): of 30 talk lines the hands took 0 and the Mac rule 1; of 20 requests the hands left 8 to her mind and the Mac rule claimed 1. Tests for rounds 5 to 7 pass on Linux on phone-turn's tree. Nothing ran on a device; app and Watch code were read only. Not checked: a row's action inside 'Show all' swapping sheets, and the UI tests. Easy-setup's 'Add my Mac' UI test is local at 8d5aaf1 and will be pushed after their current CI run, with the result sent back.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L1153 agent","dc57bcd2:L1193 agent","dc57bcd2:L1994 agent","dc57bcd2:L2066 agent","dc57bcd2:L2076 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1201 Easy-setup 'Add my Mac' UI test: in their head 77b6d1f, not run here
Easy-setup added a UI test for the 'Show all' sheet that taps 'Add my Mac' and expects the Mac sheet to replace it. It is in their pushed head 77b6d1f (the Show-all sheet swap in the UI test), so it is no longer local at 8d5aaf1. It was not run here, since UI tests are not run on Linux; the lead's probe run 47632254030 decides it.
Corrected 2026-12-12 by the self-check (L2091, L2102, L2106); it said: "Easy-setup added a UI test for the 'Show all' sheet that taps 'Add my Mac' and expects the Mac sheet to replace it. It is local at 8d5aaf1 (2026-12-06) and not yet pushed. Nothing is owed by the reviewer until that result or a new head arr…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["dc57bcd2:L2076 agent","dc57bcd2:L2091 agent","dc57bcd2:L2102 agent","dc57bcd2:L2106 agent"],"by":["claude-code"]} -->

## D-1201 Review blind sets are committed before the frozen head is read; each set is run once
Decision: each review set is committed, with [skip ci], before its branch is fetched. The frozen sha is then checked out in a worktree and the set is run once through the Python and Swift ports, and the result is written up in docs/reviews/fable-app.md.
Why: the set is held out, and its own note says "Held out: never for training or for tuning a rule against."
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2240 agent","dc57bcd2:L2241 tool","dc57bcd2:L2244 agent","dc57bcd2:L2166 tool"],"by":["claude-code"]} -->

## D-1202 Round 25 and 26 blind sets are written by a subagent that reads nothing in the repository
Decision: the fifth his-life set (round 25) and the hands set (round 26) are written by a subagent given only a brief, told to read nothing in the repository. The reviewer runs the sets afterwards.
Why: the reviewer had already read the code the sets test, so a writer that had not seen it was used (the agent's words: "A subagent that has not seen the rule is writing the fifth blind set").
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2993 agent","dc57bcd2:L2997 agent","dc57bcd2:L3088 agent","dc57bcd2:L3098 agent"],"by":["claude-code"]} -->

## F-build-1200 Probe helper names clash across AmikaCoreTests
AmikaCore/Tests/AmikaCoreTests is one module, so a top-level probe helper can clash with another test file. A helper named `at(` clashed with HourlyReviewTests.swift:32:64, which failed with `cannot convert value of type 'HandsClock' to expected argument type 'Date'`. Renaming the helpers to unique names (r18At, R18Rig, r18S) fixed the build.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2320 tool","dc57bcd2:L2322 agent","dc57bcd2:L2323 agent"],"by":["claude-code"]} -->

## F-tools-1201 Frozen heads are read in a git worktree, not by switching the working tree
To read a review head without touching the working tree: `git worktree add -f` into the scratchpad at the sha (after git fetch -q origin <branch>), run the probes there, then `git worktree remove --force` on that path. Used for every round from 16 to 25.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L2196 agent","dc57bcd2:L2244 agent","dc57bcd2:L2861 agent","dc57bcd2:L3100 tool"],"by":["claude-code"]} -->
