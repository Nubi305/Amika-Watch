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

## D-82401 Crash-hunt ec4d60be3 review verdict: NOT YET, one MUST on queued speech
Decision: NOT YET for claude/v15-crash-hunt at ec4d60be3 (code 8b475a13f) against lead 7704343e7. MUST 1: stop and pause check isSpeaking, which stays false while a sentence is queued (speak returns before the synthesizer starts), so Stop can miss a queued sentence (PhoneAlwaysListening.swift:232, CompanionMode.swift:221/233/244, AudioManager.swift:673/678). Fix: stop and pause unconditionally, or track what was asked.
Why: found by reading, not run; no test covers it. Before release, a macOS Compile on the tip is still needed (the last run 50960220952 failed at ReleaseProbeUITests.swift:102).

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L931 agent"],"by":["claude-code"]} -->

## F-build-82400 Linux swift test and a gate on one machine slow each other down
A `swift test --filter` baseline run was stopped at its time limit while still compiling, because the full gate was on the same machine; it was restarted with a longer limit. The trial-merge test build of the new tip took about 25 minutes while the gate ran. Run the gate and test builds one at a time, or give them long timeouts.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L670 agent","67315fa1:L900 agent"],"by":["claude-code"]} -->

## F-merge-82401 Compare two branches for conflicts without touching the working tree
git merge-tree --write-tree --name-only <A> <B> (unverified) lists the files that conflict between two branches (for example `AmikaCore/Sources/AmikaCore/BrainTurn.swift`, `AmikaPhone/Views/PhoneViews.swift`, `docs/compile/REQUEST.md` for crash-hunt ec4d60be3 vs origin/claude/v15-care-after) and needs no checkout. It works for a branch tip against the lead without a trial merge.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L867 agent","67315fa1:L868 tool","67315fa1:L878 agent"],"by":["claude-code"]} -->

## F-tests-82401 Crash-hunt guard-off runs: three guards with no failing test
Turning off these guards on the crash-hunt tests fails nothing: `resume`'s turn guard (readTurn == turn), the session-identity `letGo` (late failure drops only its own session), and the Lite cut reply saying the Mac is away (LiteError.stalled). Every other guard tried failed a named test, for example `aWipeDropsTheJobWaitingAndWaitsForTheOneRunning`, `everyReplyFromApplesModelIsBounded`, `liteTextAndOnPhoneRecordIt` (Lite's screen wait has a limit).

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L843 tool","67315fa1:L850 tool","67315fa1:L907 tool","67315fa1:L914 tool","67315fa1:L931 agent"],"by":["claude-code"]} -->

## F-tools-82403 Guard-off check: one guard off per run in a scratch worktree
Method: make a scratch git worktree of the branch, run a python script that replaces one guard line with a no-op, then `swift test --filter` on the named suites; read the failing test names from the log. Run it in the background and poll the log file. Worktrees are removed after (`git worktree remove --force`).

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L700 agent","67315fa1:L826 agent","67315fa1:L862 agent","67315fa1:L913 agent"],"by":["claude-code"]} -->

## F-tools-82404 A poll loop with sleep 5 ran, unlike the chained-sleep block
for i in $(seq 1 110); do [ ... ] && break; sleep 5; done; cat <log> (unverified) with a 590000 ms timeout ran without refusal and returned the log. This is a poll loop in one Bash call, not a bare sleep N; other command (unverified). The chained-sleep notes (F-tools-2504) refused `sleep 400; tail` and sleep 240 followed by tail (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L842 agent","67315fa1:L901 agent","67315fa1:L906 agent","67315fa1:L913 agent"],"by":["claude-code"]} -->

## D-82402 Review verdict on claude/v15-crash-hunt at 3b63dca3a: MERGE, SHOULDs apart
Decision: MERGE `claude/v15-crash-hunt` at `3b63dca3a` onto lead `f5eca981d`. No MUST remains; the SHOULDs (music timeout line, Watch speech-state without VoiceBound, main-gap bar E failing the real log) are listed for the worker.
Why: the MUST from the last round (`9f1b2b7` AmikaCore swift test failures) is fixed, and the full gate exited 0 on the trial merge (AmikaCore 4946 tests with 1 known issue; Bridge 4412 passed; springcheck 19). The only textual conflict was `docs/compile/REQUEST.md`. Swift 6 isolation in the app files is not checked (no Mac build), a condition for release, not merge.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L1144 tool","67315fa1:L1160 agent","67315fa1:L1137 tool"],"by":["claude-code"]} -->

## F-crash-82404 main_gap_bar.py fails the real stage log but CI only warns
`.github/scripts/main_gap_bar.py` (crash-hunt review-62) on Compile 50960220952's stage log: the mind-running case fails at max 8.212 s (FAIL 3 of 6 on the idle bar). compile.yml:324 (unverified) runs it as a warning (|| echo ::warning (unverified)), so CI stays green. Its second worked example (2.9 s gaps in every window) still passes when the idle runner is 3.5 s, by its own rule. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L1080 tool","67315fa1:L1068 agent","67315fa1:L1160 agent"],"by":["claude-code"]} -->

## F-crash-82405 Calendar, Contacts and music calls run on the main thread; not measured
Main-thread calls found: DayContextRelay.swift:28-29 (unverified) (EventKit events for a date range, on return to foreground), `PhoneBirthdays.swift:170` (full `enumerateContacts`), `PhoneMusic.swift:17` (`MPMusicPlayerController.systemMusicPlayer` play and queue). Expected cost by reading: milliseconds for a normal calendar, tens to hundreds of ms for birthdays, a second or more at times for music. None measured. The music read's 10 s `Deadline` timeout returns "I couldn't find any music in your library" (`PhoneMusic.swift`, about lines 21-24), which is false when the read was only slow; should return `.failed`.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L1058 tool","67315fa1:L1064 agent","67315fa1:L1013 tool","67315fa1:L1160 agent"],"by":["claude-code"]} -->

## F-merge-82402 care-after 7a4c2c2 conflicts with crash-hunt 3b63dca3a in four files
`git merge-tree` of `origin/claude/v15-care-after` (7a4c2c2) with `3b63dca3a` conflicts in `AmikaCore/Sources/AmikaCore/BrainTurn.swift`, `AmikaPhone/Services/StreamingRelay.swift`, `AmikaPhone/Views/PhoneViews.swift` (keep `draftIsEmpty` and add care-after's `earlyCard` line) and `docs/compile/REQUEST.md`. `AmikaPhone/Models/PhoneModel.swift` merges without a textual conflict, but both branches rewrote `flaggedLate`; read that function by hand. Care-after is not yet in the lead.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L1107 tool","67315fa1:L1160 agent"],"by":["claude-code"]} -->

## F-tests-82402 aBareReplyThatNeverAnswersIsCut hangs when its guard is off
With the guard off, `aBareReplyThatNeverAnswersIsCut` reads the stream with no limit of its own and waits forever (the two guard-off rows that 'never finish, stopped at 60 s'). Fix: race the read against a bounded poll (R-97200, 600 s) and `#expect` that the cut came, so it fails with a reason.

<!-- librarian {"since":"2026-12-22","evidence":["67315fa1:L1160 agent"],"by":["claude-code"]} -->
