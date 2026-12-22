---
title: Notes from branch claude/v15-review-65
type: branch-notes
branch: claude/v15-review-65
---
# Notes from branch `claude/v15-review-65`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-build-89300 AmikaCore test build takes about 11 minutes in a scratch worktree
On this 4-core Linux PC, `swift build --build-tests -j 2` in a scratch worktree took 689.50 s and 685.83 s (AmikaCore, with /opt/swift/usr/bin on PATH).

<!-- librarian {"since":"2026-12-21","evidence":["f0c6046e:L299 tool","f0c6046e:L325 tool"],"by":["claude-code"]} -->

## F-ci-89300 ci_summary.py reads a Compile run in one command
python3 .github/scripts/ci_summary.py --run <run id> (unverified) prints the run's failed jobs and steps, failed tests and the gh error for each job. It worked on run 50819062346 (her-messages at 308a895).

<!-- librarian {"since":"2026-12-21","evidence":["f0c6046e:L107 agent","f0c6046e:L108 tool"],"by":["claude-code"]} -->

## F-notes-89300 is cited in code but has no notes entry
The her-messages branch's ProactiveGate change cites D-27809 (the person's own daily budget for her unprompted lines, default 4). `node .context-librarian/cli.mjs show D-27809` returns 'no entry D-27809'.

<!-- librarian {"since":"2026-12-21","evidence":["f0c6046e:L355 agent","f0c6046e:L357 tool"],"by":["claude-code"]} -->

## F-tests-89300 HerNotesTests budget test fails once the daily budget is 4
On the her-messages trial merge, HerNotesTests.swift:248 `withTheDaysTwoSpentTheirsStillRingsAndHersWaits` assumes a daily budget of 2. ProactiveGate.dailyBudget is 4 on that branch (D-27809), so the test fails in the full gate and when run alone (`swift test --filter`).

<!-- librarian {"since":"2026-12-21","evidence":["f0c6046e:L357 tool","f0c6046e:L424 tool","f0c6046e:L429 agent"],"by":["claude-code"]} -->

## F-tools-89300 Trial-merge gate in a new worktree needs the Bridge venv symlinked
A fresh `git worktree add` has no `amika-watch-bridge/.venv`, because git ignores it (`!! amika-watch-bridge/.venv/`). Symlink it from the main checkout (ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv <worktree>/amika-watch-bridge/.venv (unverified)) before running `PATH=/opt/swift/usr/bin:$PATH bash .github/scripts/check_all.sh`. Checked: the venv imports cryptography, bandit, pip_audit, pytest and fastapi.

<!-- librarian {"since":"2026-12-21","evidence":["f0c6046e:L80 tool","f0c6046e:L84 agent"],"by":["claude-code"]} -->

## F-ci-89301 Compile 50900506930 on claude/v15-her-messages at d608c63 completed success
Read with gh api repos/nubi305/amika-watch/actions/runs/50900506930 --jq '[.name,.head_sha[0:9],.status,.conclusion]|@tsv' (unverified): Compile, d608c63, completed, success. Used as the her-messages review-65 round's green Compile before the trial merge into the lead.

<!-- librarian {"since":"2026-12-22","evidence":["f0c6046e:L485 tool"],"by":["claude-code"]} -->

## F-merge-89300 A git add -A during a conflicted merge commits the conflict markers
Tried: in a scratch worktree merging `origin/claude/v15-her-messages` into the lead, `git add -A` and git commit (unverified) ran while `AmikaPhone/AmikaPhoneApp.swift` and `docs/compile/REQUEST.md` were still `UU`, so the file with `<<<<<<< HEAD` markers was committed. Found on a grep for conflict markers. Fixed by deleting the marker lines (keeping both sides in `AmikaPhone/AmikaPhoneApp.swift`) and committing again as 'resolve app file: keep both' (grep count 0). Check `git status` for UU and grep for `^<<<<<<< ` before any `git add -A` on a merge.

<!-- librarian {"since":"2026-12-22","evidence":["f0c6046e:L490 agent","f0c6046e:L493 tool","f0c6046e:L503 tool","f0c6046e:L506 agent"],"by":["claude-code"]} -->
