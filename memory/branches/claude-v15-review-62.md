---
title: Notes from branch claude/v15-review-62
type: branch-notes
branch: claude/v15-review-62
---
# Notes from branch `claude/v15-review-62`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-82400 Review-62 verdict on claude/v15-crash-hunt 3519da08d: MERGE after dropping the bare release-probe line
Decision: MERGE claude/v15-crash-hunt at 3519da08d once the bare release-probe line at docs/compile/REQUEST.md:179 is dropped; the main-thread freeze is not yet fixed and is reported as open. Why: the trial merge gate exited 0 and Compile 50835857965 was green on core-mac, apple and release-probe; the probe still shows main-thread gaps of up to 29.2 s, so the freeze claim is not achieved. Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L357 agent"],"by":["claude-code"]} -->

## F-ci-82400 Release probe runs on every Compile when docs/compile/REQUEST.md has a bare release-probe line
compile.yml's release-probe job runs only if `grep -qx "release-probe" docs/compile/REQUEST.md` matches. Merging a branch that leaves the bare line at REQUEST.md:179 makes every Compile run the probe. Drop it at merge.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L354 tool"],"by":["claude-code"]} -->

## F-crash-82400 Release probe main-thread gaps on claude/v15-crash-hunt 3519da08d: the 1 s bar is not checked anywhere
Compile 50835857965 release-probe stage log: in `mind` 22 of 28 windows had a main-thread gap of 1 s or more, longest 29.2 s (turn 2, between first token and done); in `mind-fullbody` 24 of 26 windows, longest 12.9 s. With no mind the runner still shows 3.3 to 8.7 s. The gap log prints the numbers, but no PASS/FAIL line is printed. The cause was not determined. Not measured on a real iPhone.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L315 tool","67315fa1:L324 tool","67315fa1:L357 agent"],"by":["claude-code"]} -->

## F-mind-82400 A cut that lands while her reply waits for the engine stops the wrong reply
MindGovernor.stop() (MindGovernor.swift:296) stops only the reply holding the engine. A reply cut while waiting for the engine later takes the engine and reads its whole prompt with nobody listening (MindGovernor.swift:146). Scratch test: holder ended stopped, and the engine ran 2 replies where 1 was expected. After a real hang, later turns would wait the full 180 s.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L252 agent","67315fa1:L339 tool","67315fa1:L357 agent"],"by":["claude-code"]} -->

## F-tests-82400 Guard-off runs on claude/v15-crash-hunt 3519da08d: which guards a test catches
Turning off each guard in the crash-hunt bound, cut, thread cap and still-thinking code: 13 guards in batch A each failed a named test. Not caught by any test: the reader.cancel() at MindBound.swift:81 (onTermination does the same), the progress.took() guard at MindBound.swift:59, and the `!words.came, !gone(id)` check at PhoneModel.swift:2463. Turning off the quiet limit made `anEngineThatStallsMidReply` never end (killed at 150 s), so a regression hangs rather than fails.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L329 tool","67315fa1:L337 agent","67315fa1:L343 agent","67315fa1:L347 tool"],"by":["claude-code"]} -->

## F-tools-82400 check_all app-parse step is vacuous in a clone without origin/claude/epic-brown-wgr4lg
In a scratch worktree `git rev-parse --verify -q origin/claude/epic-brown-wgr4lg` printed REF MISSING, so the gate's app-files-parse step checked nothing. Worked: run `/opt/swift/usr/bin/swiftc -parse` on each changed .swift file (git diff --name-only against the base) by hand.

<!-- librarian {"since":"2026-12-21","evidence":["67315fa1:L272 agent","67315fa1:L278 agent"],"by":["claude-code"]} -->

## F-crash-82401 Release-probe main-gap bar failed on Compile 50960220952 (crash-hunt head d02719901)
Compile 50960220952 on claude/v15-crash-hunt head d02719901 ran release-probe red: `-[AmikaPhoneUITests.ReleaseProbeUITests test3TextWithHerMind]` failed at 57.956 s (ReleaseProbeUITests.swift:102). `main_gap_bar.py` (3 s bar while running) failed the running windows: mind-nopoll max 8.212 s, mind-novoice max 17.221 s, mind-nopet max 3.069 s. Apple job success; core-mac cancelled.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L514 tool","67315fa1:L520 tool"],"by":["claude-code"]} -->

## F-crash-82402 Release-probe bar script: each rule has a test that fails when the rule is switched off
Turning off, in a scratch copy, the 3 s bar while running, the worse-than-idle rule, the window-carry rule (a window belongs to the reply it fell in), the learner-not-idle-reference rule, or the mind-cut/error-ends-reply rule makes a test in `.github/scripts/test_main_gap_bar.py` fail. Baseline: 6 passed.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L525 agent","67315fa1:L530 tool"],"by":["claude-code"]} -->

## F-merge-82400 care-after on top of crash-hunt conflicts in six files; BrainTurn.swift keep call clashes
Trial merge of crash-hunt `0fb67f869` into lead `7704343e7` (after removing conflict markers in docs/compile/REQUEST.md) and then origin/claude/v15-care-after gives content conflicts in AmikaCore/Sources/AmikaCore/BodyClip.swift, AmikaCore/Sources/AmikaCore/BrainTurn.swift, AmikaCore/Tests/AmikaCoreTests/BodyClipTests.swift, AmikaPhone/AmikaPhoneApp.swift, AmikaPhone/Interaction/HeartRelay.swift and CHANGELOG.md. In BrainTurn.swift the lead side has `memory.keep(kept, flagged: crisis)` and care-after has `memory.keep(kept, flagged: crisis, care: care)`. Care-after against the lead alone conflicts in five of those files (not the docs).

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L437 tool","67315fa1:L446 tool"],"by":["claude-code"]} -->

## F-tools-82401 The built-in removal check refuses rm on a shell variable path
`rm -rf $S/wt $S/*.log` was refused: "Dangerous rm operation detected ... The target '$S/*.log' is a shell variable expansion". The check says a form like `"${S:?}"/*.log` is accepted; a literal absolute path also works. The agent used a new worktree path instead of running the removal.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L404 tool"],"by":["claude-code"]} -->

## F-tools-82402 A failed git worktree add leaves the next cd and gate in the main checkout
`git worktree add -f --detach $S/wt2 7704343e7` failed (`fatal: invalid reference: 7704343e7`), so the `cd $S/wt2` did not run. The chained `ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv amika-watch-bridge/.venv` then made `amika-watch-bridge/.venv/.venv` inside the existing venv in the main checkout, and check_all.sh started in the main checkout (killed with pkill, the link removed). Check that `git worktree add` succeeded before cd and before starting the gate.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L409 agent","67315fa1:L410 tool","67315fa1:L415 agent","67315fa1:L420 tool","67315fa1:L425 agent"],"by":["claude-code"]} -->

## F-crash-82403 crash-hunt freeze-fix tests live in 11 AmikaCore test files
claude/v15-crash-hunt's freeze fixes are covered by new AmikaCore tests: LatestWinsTests.swift (chat file written off main; a wipe drops the waiting job and waits for the running one), FreezeCausesTests.swift, MindCutQueueTests.swift, VoiceBoundTests.swift, MindBoundTests.swift, ScaffoldGateTests.swift, TurnStagesTests.swift and others (11 files, 614 insertions, 14 deletions against 7704343e7). Guard-off baseline: `swift test --filter 'LatestWins|FreezeCauses'` run at e220595 in a scratch worktree.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L588 tool","67315fa1:L591 tool","67315fa1:L620 agent"],"by":["claude-code"]} -->
