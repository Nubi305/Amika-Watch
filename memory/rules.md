---
title: Rules
type: rules
---
# Rules

Standing instructions and preferences from the user. Follow them unless the user says otherwise. Retired rules move to ARCHIVE.md.

## R-001 Model choice: Opus (changed from free-only)
Originally: "No paid models, only free models." Changed by the user later: "Use opus" [L802]. Opus is now the model to use for this work, so the free-only restriction no longer applies.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["3fb22bc2:L802 person"],"by":["agent","claude-code"]} -->

## R-002 Claim only what was checked
"Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-003 Every change gets passing tests before push
"Every change gets tests, and they pass before you push."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-004 Branch work; fast-forward main after tests; never force-push
"Work on your branch. Fast-forward main only once the tests pass. Never force-push."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-005 Don't change context-librarian; flag its mistakes
"One project at a time: don't change context-librarian from here. When the tool gets something wrong or misses something, record it with node .context-librarian/cli.mjs flag <what happened> and keep going."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->

## R-006 Ask only for the user's decisions; otherwise decide and report
"Ask me only when a decision is mine to make. Otherwise decide, and tell me what you chose and why."

<!-- librarian {"since":"2026-12-02","evidence":[],"by":["agent"]} -->
