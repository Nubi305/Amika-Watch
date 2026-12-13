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
