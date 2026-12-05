---
title: Rules
type: rules
---
# Rules

Standing instructions and preferences from the user. Follow them unless the user says otherwise. Retired rules move to ARCHIVE.md.

## R-001 Free models only
"No paid models, only free models."

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","claude-code","person"]} -->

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
Run the work on the Opus model. User said: "Use opus" [L404].

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e2f266b5:L474 person","e2f266b5:L482 person","L404","L404"],"missed":["2026-12-03 repeat"],"by":["claude-code","person"]} -->
<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L404 person"],"missed":["2026-12-03 repeat"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L404 person"],"missed":["2026-12-03 repeat"],"by":["claude-code","person"]} -->

## R-010 Do not push while a macOS run is in progress (lead's rule, as restated)
Per the lead's rule, as restated by the assistant at L456: never push during a macOS run, because a push cancels the running macOS job (the IPA archive was the case named). The lead's own words are not in this transcript; only this restatement is shown. Push after the running macOS run completes.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## R-011 macOS runner jam: limits on pushes and dispatches until the lead clears it
Until the lead says the macOS runners have cleared: put `[skip ci]` on intermediate pushes, dispatch ci.yml only for a deciding run, and use the Intel runner only for a measurement needed now. Linux workflows (character, amika-brain) are not affected. Keep the runs already queued.
Why: the lead's message: "the macOS runners are jammed. Only 2 macOS jobs are running ... Every code push to a claude/** branch adds a full ci.yml (apple + apple-watch, about 1 h each)."

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L6085 tool"],"by":["claude-code"]} -->

## R-012 Start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it p
The user, 2026-12-05: "From now on, start every worker with node .context-librarian/cli.mjs handoff <its branch> --task <its brief file> and paste what it prints into the worker's first message."

<!-- librarian {"since":"2026-12-05","evidence":["ca86516d:L29890 person"],"by":["agent"]} -->
