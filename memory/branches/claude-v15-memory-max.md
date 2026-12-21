---
title: Notes from branch claude/v15-memory-max
type: branch-notes
branch: claude/v15-memory-max
---
# Notes from branch `claude/v15-memory-max`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-54300 Memory-max eval scores what her memory hands her mind, with no model or judge
Decision: the memory-max eval (`testkit/evals/amika_evals/character/memory_max.py`) scores what memory returns for each question (the recall block and newest turns), with no model and no judge. The dev case is tuned against; the held-out case is scored once per step, by hand, and written before any tuning.
Why: the code's docstring says a run is the same on every machine and every day (R-024).
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L210 agent","87e2473a:L220 agent","87e2473a:L232 agent","87e2473a:L239 agent"],"by":["claude-code"]} -->

## F-memory-54300 Memory-max baseline on the lead be10843 (step 1)
Dev (100 messages, 60 questions): capture 66/67, false notes 19/29, correct recall 0.792 (bar 0.85), false recall 0.067 (bar 0.05), "don't know" right 1.0. Held-out: capture 65/67, false notes 20/29, correct recall 0.755, false recall 0.050.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L256 agent","87e2473a:L812 tool","87e2473a:L862 agent"],"by":["claude-code"]} -->

## F-memory-54301 Memory-max after steps 2 to 4 on the branch
Dev: capture 67/67, correct recall 0.938, false recall 0.0, "don't know" right 1.0; false notes 17/29 after the small-talk change. Held-out: capture 66/67 (missed "Hi, I'm Callum."), false notes 19/29, correct recall 0.898, false recall 0.033, "don't know" right 0.909. Recall p95 about 2 ms on Linux.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L521 tool","87e2473a:L802 tool","87e2473a:L818 agent"],"by":["claude-code"]} -->

## F-memory-54302 Rule names that clash in memory.py
memory.py already has `_ONGOING` and `_NOT_DAY`. The new rules were renamed to `_IN_THE_MIDDLE` and `_TAKEN_BACK_DAY` (Swift: `inTheMiddle` is not used; `takenBackDay`). Before adding a rule, check its name with grep for `^NAME = `.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L449 agent","87e2473a:L450 agent","87e2473a:L616 agent","87e2473a:L617 agent","87e2473a:L623 agent"],"by":["claude-code"]} -->

## F-memory-54303 Swift recall speed bound at 10,000 facts
The MemoryStoreTests speed test (10,000 facts, 5,000 turns) has an 80 ms debug bound. A check that read every fact for every sentence pushed recall to 95 ms and failed. Gating each sentence behind its three regexes first fixed it in both ports.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L878 agent","87e2473a:L885 agent","87e2473a:L886 agent"],"by":["claude-code"]} -->

## F-tests-54300 amika-brain pytest: no xdist, slow full run, stale background runs
python -m pytest -n 8 (unverified) fails in amika-watch-bridge/.venv with `No module named 'xdist'`. A full run of amika-brain's tests passed the 120 s tool limit and went to the background. A background run started before the edits kept the old code, so it was stopped and rerun. Targeted memory test files run in about 3 s (331 tests passed).

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L670 tool","87e2473a:L679 tool","87e2473a:L638 agent","87e2473a:L754 agent"],"by":["claude-code"]} -->

## F-tools-54300 Bash calls move to background at 120 s even with a longer timeout in the command
A timeout 900 ... (unverified) inside a Bash call did not stop the tool moving the call to background at about 120 s: "Command did not complete within its 120s timeout and was moved to the background". This conflicts with the 600 s figure in F-tools-26804. Read the output file instead of starting a second copy.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L532 tool","87e2473a:L639 tool"],"by":["claude-code"]} -->
