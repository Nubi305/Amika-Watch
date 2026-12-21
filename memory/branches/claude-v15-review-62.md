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
