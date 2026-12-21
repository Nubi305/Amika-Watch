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
