---
title: Gate
type: findings
---
# Gate

## F-gate-41700 check_all's springcheck fails 'cannot find X in scope' after new AmikaCore files in a reused worktree; clean its .build
In a reused gate worktree, tools/live3d/springcheck's incremental build does not pick up new AmikaCore source files (gate 3: WholeNumber; gate 7: DriveFact, DayPose). rm -rf tools/live3d/springcheck/.build and rerun: 19/19 passed both times. Not a code failure.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-gate-92700 live3d springcheck's own .build goes stale across a merge that adds AmikaCore files
After merging lead 26b92e056 (it adds AmikaCore/Sources/AmikaCore/WholeNumber.swift), check_all's live3d springcheck step failed with 'cannot find WholeNumber in scope' in Recap.swift and MorningDay.swift, while AmikaCore's own swift test passed (4415 tests). swift_build_fresh.py freshens only AmikaCore's build folder. Removing tools/live3d/springcheck/.build and running swift test there again passed (19 tests). Fix to try when it recurs: rm -rf tools/live3d/springcheck/.build before the step after a merge.

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## F-gate-31200 A git worktree gate must build its own AmikaCore/.build
Running check_all.sh in a git worktree with AmikaCore/.build copied from the main tree fails twice over: swift test stops with 'PCH was compiled with module cache path <main tree>' and 'missing required module SwiftShims', and the evals pytest says the amika-phone-turn binary is older than main.swift (the checkout made the sources newer). Give the worktree its own .build (deleted once, then incremental builds in that same worktree path).
Why: watch-link step 2's first gate failed only because of a copied .build

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-gate-31201 A background gate chain with a 7200000 ms timeout was stopped at its 2-hour limit mid-gate
Four full gates chained in one background Bash (gate_chain.sh) ran past its 2-hour limit during step 5's AmikaCore swift test and were stopped. No leftover gate process was found afterwards. Run one full gate per background call (each takes about 40 min on 4 CPUs) and read its log with grep for '^EXIT'.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L1203 agent","9e13c75c:L1407 agent","9e13c75c:L1408 agent"],"by":["claude-code"]} -->

## F-gate-31202 A worktree gate on the watch-link branch runs about 40 min in the background
bash gate_wt.sh <sha> <log> (unverified) (run in the background with a 7200000 ms timeout) ran the full gate on f339577a9: Bridge pytest `4407 passed, 24 skipped, 5 warnings in 490.92s`, then AmikaCore `swift test` `Test run with 4641 tests in 801 suites passed after 408.894 seconds with 1 known issue`, then `ALL PASSED` and `EXIT 0`. The worker polled the log with a 19-iteration loop of `sleep 30` inside a 600000 ms timeout; that poll worked.

<!-- librarian {"since":"2026-12-21","evidence":["9e13c75c:L2849 agent","9e13c75c:L2854 agent","9e13c75c:L2865 tool","9e13c75c:L2880 tool"],"by":["claude-code"]} -->
