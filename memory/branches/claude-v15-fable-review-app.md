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

## F-tools-1202 A review session's send_message to a non-lead session is refused by the auto-mode classifier
A Fable review session tried to send a message to his-life's session (session_01E2Fzvk8BkyLnWCJFoiXy2B) through mcp__claude-code-remote__send_message and was refused: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Unsanctioned Communication]." Messages to the lead's session (session_01E2Fzvjg9MPV57DYBrUApSA) were delivered. What worked: send the content to the lead and let it relay.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L3548 tool","dc57bcd2:L3550 agent","dc57bcd2:L3555 tool"],"by":["claude-code"]} -->

## F-his-life-1200 His-life round 6 is worse than the lead's tree on three counts where she was shown the fact
On 2026-12-06 the agent compared his-life round 6 (pushed at b2fea79b) with the lead's tree (807c0e4f) on the same sixth set, Python only, counted as a real turn would go. Round 6 was not no worse on every count. It was worse on three counts, all on turns where she was shown the fact: two true paraphrases became a 'rather not guess' line (held, true paraphrase kept whole: 30 vs 28; fallback line given for a fact she was shown: 0 vs 2), two ordinary one-word sentences were dropped (0 vs 2), and her own honest words kept whole fell (16 vs 12). The agent told the lead the two paraphrase cases are the ones that cost him something. The merge is the lead's call. The lead's rule that 'never touches' shown-fact turns is named only in this restatement; its words are not in this transcript.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L3421 agent"],"by":["claude-code"]} -->

## D-1203 Lead accepted the scaled bars for the wide his-life set
Decision: the wide-question set is judged against the scaled bars the reviewer proposed: natural changed at most 2 of 40; made-up stays at most 1 of 15; guesses at most 1 of 5; held kept whole at least 14 of 15; denies 0; talk taken 0 of 15.
Why: The lead accepted Round 36 and my scaled bars for the wide set as written.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4947 agent","dc57bcd2:L5000 agent"],"by":["claude-code"]} -->

## F-fable-app-review-1202 A review probe copied from a worker's tree stops compiling when that tree reworks its API
At watch-real b5d31518 the round 34 link probe, copied from the earlier tree, failed to compile: error: missing argument for parameter 'at' in call (the reply-parts API was reworked). The rig was rewritten against the new API. Re-check any copied probe against the sha it runs on.

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4596 tool","dc57bcd2:L4599 agent"],"by":["claude-code"]} -->

## F-his-life-1201 his-life tier 2 runs only on indirect questions about his life; a blind set briefed for ordinary talk never opens its ga
Tier 2 of recall_care (brain.py calls it at ecb4703c) runs only on indirect questions about his life. A blind set briefed for ordinary talk opened the gate on 0 of 179 rows, so tier 2's bars were not measured by it. Fix: a fourth stranger's set of indirect life questions (docs/reviews/tests-on-lead/fable_round36_his_life_wide_set.json, 1ef5b769).

<!-- librarian {"since":"2026-12-12","evidence":["dc57bcd2:L4856 agent"],"by":["claude-code"]} -->
