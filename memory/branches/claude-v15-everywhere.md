---
title: Notes from branch claude/v15-everywhere
type: branch-notes
branch: claude/v15-everywhere
---
# Notes from branch `claude/v15-everywhere`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-34600 Everywhere step 2: the Done button is offered only once a reminder is due
Decision: the Lock Screen and StandBy Done button appears only for a reminder or habit that is due (it has rung), not for one still pending.
Why: a pending reminder has no public cancel in the iOS APIs the agent checked, so a Done button for it would act on nothing the person can undo. Rejected: offering Done on every upcoming reminder.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L673 agent","79e0347f:L674 agent"],"by":["claude-code"]} -->

## D-34601 TestFlight: Communication Notifications input off by default
Decision: the TestFlight workflow input `communication_notifications` defaults to off, so the iPhone app is signed without Communication Notifications until the person ticks it in the developer portal.
Why: the agent's stated reason in the input's design: off so signing never breaks before the person ticks it. Her messages come as plain notifications titled Amika until then.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L364 agent","79e0347f:L370 agent"],"by":["claude-code"]} -->

## D-34602 Everywhere: her words on Lock Screen and StandBy surfaces are off by default
Decision: the Settings 'Where she shows up' Show previews switch is off by default, so an event shows as 'An event at 3pm' and her words (an event's title, a reminder's text) show only when the person turns it on.
Why: the code comment states the default: "Off by default" (L720); the brief's privacy stance keeps words off the locked screen, as the existing Keep words off the Lock Screen switch does.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L720 agent","79e0347f:L728 agent"],"by":["claude-code"]} -->

## F-tests-34600 swift test --filter matches Swift type names, not @Suite titles
`swift test --skip-build --filter "everywhere"` in AmikaCore ran 0 tests ("Test run with 0 tests in 0 suites passed"), because the @Suite display titles are not matched. `swift test --skip-build --filter "SurfaceTimelineTests|HerMessageTests"` matched the struct names and ran 16 tests in 2 suites.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L536 tool","79e0347f:L544 agent","79e0347f:L545 tool"],"by":["claude-code"]} -->

## F-tools-34600 A chained sleep longer than the Bash limit is blocked, but not reliably
Replaces F-tools-2504.

A chained sleep was refused by the Bash tool: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Chained sleeps also ran normally in session 79e0347f: sleep 600; tail -3 <log> (unverified) (L459), sleep 300; tail -4 <log> (unverified) (L827) and sleep 580; tail -4 <log> (unverified) (L846) all returned output. So the block is not reliable. If a chained sleep is refused, wait with a background Bash call running an until-loop, or read the output file with Read.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L459 agent","79e0347f:L827 agent","79e0347f:L846 agent"],"by":["claude-code"]} -->
