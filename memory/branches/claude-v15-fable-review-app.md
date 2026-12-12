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
