---
title: Rules
type: rules
---
# Rules

Standing instructions and preferences from the user. Follow them unless the user says otherwise. Retired rules move to ARCHIVE.md.

## R-001 Free models only (model choice overridden by opus)
Original: "No paid models, only free models." Later the user said "Use opus" [L404], so for model choice the opus request takes precedence over this free-only rule until the user changes it again.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code"]} -->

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

## R-007 Use the opus model
User said: "Use opus" [L404]. Run the work on the opus model.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person","L404"],"by":["claude-code"]} -->

## R-009 Use the Opus model
Use the Opus model

<!-- librarian {"since":"2026-12-02","evidence":["e2f266b5:L474 person","e2f266b5:L482 person"]} -->
