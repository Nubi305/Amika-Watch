---
title: Notes from branch claude/v15-watch-alive
type: branch-notes
branch: claude/v15-watch-alive
---
# Notes from branch `claude/v15-watch-alive`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-ci-32900 core-mac: MeaningSharesAThread's 1-minute limit timed out once on a loaded runner; re-run passed
Compile 50730161081 (claude/v15-watch-alive 6b9aa8e), attempt 1: core-mac failed only MeaningSharesAThreadTests.aTaskBesideAnEndlessFillRunsOnTheSameThread, 'Time limit was exceeded: 60.000 seconds', reported 'failed after 503.667 seconds', while 3 Compile runs shared the macOS runners. The run's summary: 4412 tests, 2 issues (1 known). The branch changed no meaning or encoder code. The same job passed on the 7 other Compile runs listed then, watch-link's 50722381963 among them, and on re-run (attempt 2, rerun-failed-jobs) it passed. The test's .timeLimit(.minutes(1)) is shorter than R-97200's 600 s bound; not changed here.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-32900 watch-alive step 2: a wrist tap on her notification opens the app listening; no link starts the mic
Decision: her first-word notification (category SpeaksFirstPlan.categoryIdentifier) is shown on the Watch by WKNotificationScene (WristTapController). A tap on it, or its Talk button, opens the app listening (HourlyScheduler's delegate, WristTap.route), and the turn goes to the iPhone like any Talk. Nothing new is booked or counted.
Why: "A tap on her own notification is the person's own act on something only she can post, so it fits D-447's reasoning (no outside link can start the mic)."
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L508 agent","065c717f:L509 agent","065c717f:L524 agent"],"by":["claude-code"]} -->

## D-32901 watch-alive step 1: the Watch redraws her at 15 fps idle and 30 fps while she speaks; still when the wrist is down, in A
Decision: WatchAlive (AmikaCore) gives the Watch's redraw budget: 15 frames a second idle, 30 while she speaks, never faster than the iPhone. Every blink still lands on a frame. She is a still frame with the wrist down, in Always On, in Low Power (only her mouth moves while her voice plays) and while asleep. Low Power is observed, so faces stop or start when it changes.
Why: not stated beyond the brief's rate the Watch can afford (code comment in WatchAlive.swift).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L178 agent","065c717f:L189 agent","065c717f:L224 agent","065c717f:L396 agent"],"by":["claude-code"]} -->

## F-ci-32901 Re-run only the failed Compile jobs with rerun-failed-jobs
`gh api -X POST repos/nubi305/amika-watch/actions/runs/50730161081/rerun-failed-jobs` returned `{}` and created attempt 2 of that run. On attempt 2 both `apple` and `core-mac` passed, so the run went green without a new push.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L664 agent","065c717f:L685 tool"],"by":["claude-code"]} -->

## F-tests-32900 WatchAlive tests fail when the Watch's idle rate is cut to 5 fps
Mutation check: with `idleInterval` set to `1.0 / 5` in Sources/AmikaCore/WatchAlive.swift, `everyBlinkLandsOnAFrame` failed with 6 issues and `budget` failed (expected 1.0 / 15). The value was restored to `1.0 / 15`.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L244 agent","065c717f:L245 tool","065c717f:L251 agent"],"by":["claude-code"]} -->

## F-tools-32900 context-librarian save refuses a number that is not in the transcript
node .context-librarian/cli.mjs save --kind finding ... (unverified) with the number 503.7 returned "Not saved: 503.7 isn't in this session's transcript or the project's files, so it may be mistyped." The tool output had 503.667. Saving with the exact value worked (F-ci-32900 in `memory/branches/claude-v15-watch-alive.md`).

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L701 agent","065c717f:L702 tool","065c717f:L708 agent","065c717f:L709 tool"],"by":["claude-code"]} -->

## F-tools-32901 A checkpoint from a worker branch stays on that branch
`node .context-librarian/cli.mjs checkpoint` on `claude/v15-watch-alive` saved the last step for this session's own brief on that branch. `memory/STATE.md`'s place and Next stay on the home branch `claude/epic-brown-wgr4lg`.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L764 agent","065c717f:L766 tool"],"by":["claude-code"]} -->

## F-build-32900 springcheck's stale build misses a new AmikaCore file after a merge; a clean build passes
After merging the lead 26b92e056 into claude/v15-watch-alive, check_all.sh's live3d springcheck step failed with 'cannot find WholeNumber in scope' (MorningDay.swift, Recap.swift), though AmikaCore's own swift test in the same run compiled it (4483 tests passed, 1 known issue). springcheck depends on AmikaCore by path. Deleting tools/live3d/springcheck/.build/x86_64-unknown-linux-gnu and rerunning swift test there: 19 tests in 6 suites passed. swift_build_fresh.py refreshes only AmikaCore/.build.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-32902 Watch-alive merged the lead's base 26b92e056 and kept both sides of the Compile log
Decision: Merge the lead's 26b92e056 (crash-shield, crash-proof, TestFlight 37) into claude/v15-watch-alive and push it as 5642cbc2f. The only conflict was docs/compile/REQUEST.md, resolved by keeping both sides' lines.
Why: The lead said to merge its new base at the next step, keeping its crash lint at 0. The Compile request log only gets lines appended, so keeping both sides lost nothing.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L805 agent","065c717f:L807 tool","065c717f:L812 tool","065c717f:L820 agent","065c717f:L827 agent","065c717f:L884 agent"],"by":["claude-code"]} -->

## R-32900 Lead's crash lint must stay at 0 after a merge
After merging the lead's base, run `python3 .github/scripts/lint_crash.py`. It must report 0 crash classes outside the allow-list. The lead requires this in its own words: "keeping its new crash lint at 0" (relayed at L795). Last run: 0 in 463 files on 5642cbc2f.

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L795 agent","065c717f:L811 agent","065c717f:L812 tool"],"by":["claude-code"]} -->

## R-32901 Lead's do-not: no wrist tap or wave during a care episode or the check-in window
Lead's rule, as relayed in a cross-session message: "Do-not: no wrist tap or wave during a care episode or the check-in window after a flagged turn." Add these after the current step, each gated (R-28900). Related: R-2200 (the fixed check-in).

<!-- librarian {"since":"2026-12-21","evidence":["065c717f:L795 agent"],"by":["claude-code"]} -->
