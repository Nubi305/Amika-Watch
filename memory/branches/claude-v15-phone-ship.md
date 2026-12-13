---
title: Notes from branch claude/v15-phone-ship
type: branch-notes
branch: claude/v15-phone-ship
---
# Notes from branch `claude/v15-phone-ship`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-1605 AmikaCore swift test can crash with signal 6; a clean .build rebuild fixes it
Running `swift test` in AmikaCore/ inside check_all failed with `Exited with unexpected signal code 6` and `FAILED: AmikaCore swift test`, with no failing test named. `rm -rf AmikaCore/.build` followed by `PATH=/opt/swift/usr/bin:$PATH swift test` passed: 3035 tests in 552 suites, in about 134 s. Fix: clean the build directory and re-run; do not read it as a test failure.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7260 tool","5e21f526:L7266 agent","5e21f526:L7270 tool","5e21f526:L7273 agent","5e21f526:L7285 tool"],"by":["claude-code"]} -->

## F-build-1606 The .ipa size limit is 200,000,000 bytes with nothing lower
`.github/scripts/check_ipa.py` sets `LIMIT_BYTES = 200 * 1000 * 1000` (decimal, 200,000,000 bytes). `.github/workflows/ipa.yml:114` and `.github/workflows/testflight.yml:136` and `:248` call it without `--limit-mb`, so the 200 MB default applies everywhere. The hand-over build IPA run 49056610660 was 183.6 MB.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7162 tool","5e21f526:L7166 tool","5e21f526:L7174 agent"],"by":["claude-code"]} -->

## F-needs-you-1600 Needs you quiet hour covers only couldn't-set and didn't-know items
`NeedsYou.swift` writes no couldn't-set or didn't-know item for a crisis-flagged turn or the hour after one (`lastFlagged`). A reminder that fires in that hour is still listed. The PRIVACY row must say this, not 'nothing for the hour after a crisis'.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7181 tool","5e21f526:L7200 tool","5e21f526:L7237 agent"],"by":["claude-code"]} -->

## D-1617 Install docs stay on IPA run 49056610660 until the lead sends a new IPA run
Decision: QUICKSTART and TESTFLIGHT_DAY do not change for a newer build yet; the installable build stays run 49056610660 (183.6 MB, artifact 16652401645).
Why: the lead's order, after the Watch 32-bit build failure and the his-life trap: the next IPA waits for the fix and the Mac rebuild.
Rejected: updating the install docs to a build not yet run.
Why: the failing build is the lead's latest Mac build run, which failed on the Watch device build because a number in `BrainCare.swift` is too large for the Watch's 32-bit integer type. The current IPA (run 49056610660, 183.6 MB) does not contain the code that breaks the Watch build, so it stays the hand-over build. The next IPA waits for the lead's fix, the lead's full checks, and a new Mac build run.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["5e21f526:L7327 tool","5e21f526:L7339 agent","5e21f526:L7357 agent"],"by":["claude-code"]} -->

## D-1618 Meaning-vectors PRIVACY row is reworded only after the export code is read
Decision: the Meaning-vectors row is reworded only after reading the memory export code on the lead's batch 30 commit.
Why: R-002 (claim only what was checked); the export code that leaves the vectors out (bca18f58) had not yet reached the lead branch.
Rejected: rewording the row from the lead's description alone.
Why: the lead's own preference was to wait until the lead branch holds the export change, so the agent can read the export code before describing it.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["5e21f526:L7357 agent","5e21f526:L7361 agent","5e21f526:L7372 agent"],"by":["claude-code"]} -->

## F-ci-1603 Watch device build fails on a number too large for 32-bit Int
The lead's Mac build run failed on the Watch device build: a number in BrainCare.swift is too large for the Watch's 32-bit integer type (lead's note F-ci-147). The lead is adding lint_int32_literals.py so the Linux gate catches this class. Not measured on this session's branch.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7327 tool","5e21f526:L7339 agent","5e21f526:L7390 tool"],"by":["claude-code"]} -->

## F-his-life-1600 Installable build traps on a very long number before k or grand
On the installable build a6356f0a (IPA run 49056610660), BrainCare.swift multiplies a number written before k or grand by 1000 and rounds it to Int. A 17-plus-digit number, or a 16-digit number above about 9.2 quadrillion, right before k or grand traps the app. Read in the code at a6356f0a, not run; real iPhone not measured. The lead reports the newer build also traps later turns while the text stays in the window or memory (F-his-life-18), not measured on a6356f0a. Ordinary numbers, phone numbers and card-length numbers without k are not affected on that build.

<!-- librarian {"since":"2026-12-13","evidence":["5e21f526:L7395 tool","5e21f526:L7404 tool","5e21f526:L7408 agent","5e21f526:L7414 agent","5e21f526:L7390 tool"],"by":["claude-code"]} -->
