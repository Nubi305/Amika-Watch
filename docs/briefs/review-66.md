# review-66 (Fable): routines: she learns their routines, knows what's next, sets the alarms herself

Read-only review (R-013). Commit nothing, push nothing, save no notes. Your final message is the report, at most 40
lines: send_message to the lead's session is refused from worker sessions. Trial-merge with the current lead
`claude/epic-brown-wgr4lg` in a scratch worktree and run the full gate there
(`PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`; if `live3d springcheck` fails on a stale build,
remove `tools/live3d/springcheck/.build` and rerun that step), plus `python3 .github/scripts/lint_crash.py`. Check the
Compile run for `1b05f37c8` with `gh api` (workflow "Compile"). For each guard the branch adds, turn it off and say
which test fails (show a table). Verdict: MERGE or NOT YET, with MUSTs and SHOULDs at file:line. Say what you ran and
what you did not (R-002).

## Branch
`claude/v15-routines` at `1b05f37c8`, steps 1-7 over the lead. Brief: docs/briefs/routines.md. The user's rule:
R-27804 (`node .context-librarian/cli.mjs show R-27804`). The memory sweep's do-not list:
docs/research/MEMORY_SWEEP_2026-12-21.md on claude/v15-memory-sweep.

## Checks
1. **Held-out told-routine parse is reported at P 1.00 / R 1.00.** Is the held-out set real held-out (written before
   tuning, never tuned on, varied enough: "used to", "should", negations, other people's routines, times without days,
   days without times, 12/24 h, "every other day")? Write 20 fresh made-up hard cases and score them. Report the
   numbers.
2. **Alarms:** nothing is booked without the person's yes for that routine; "stop the … alarms" removes exactly those;
   skip-once works; the AlarmKit cap (maximumLimitReached) falls back to a notification; a learned (suggested) routine
   never gets an alarm until confirmed. AlarmKit authorization denied: she says so and books nothing.
3. **Crisis (R-022):** no routine kept from a flagged turn; a late flag undoes a routine and alarms kept from that turn
   (LateFlag); no nudge, offer or "what's next" line during a care episode or the check-in window; no inference about
   how they're doing from skips or sleep; no guilt and no streak counts.
4. **Proactive budget (D-27809) and quiet hours** hold for every routine nudge (test a made-up day).
5. **Delete All and Keep her memory** cover the routine file, and alarms she booked are removed on Delete All.
6. **Privacy:** no real routine in the repo; HealthKit or motion data, if read, are not stored raw.
