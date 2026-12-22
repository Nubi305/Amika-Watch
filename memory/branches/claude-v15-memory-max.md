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

## F-memory-max-54300 memory-max eval: lead vs steps 2-4 (held-out scored once)
Memory eval testkit/evals/amika_evals/character/memory_max.py (cases memory-max-dev/heldout, 100 messages + 60 questions each, no model). Lead be10843: held-out correct 0.755, false 0.050, don't-know 0.909. claude/v15-memory-max steps 2-4: held-out correct 0.898, false 0.033, don't-know 0.909, crisis notes 0 (scored once; do not re-score for steps 2-4). Remaining held-out misses: 'pushed' not a change word, Kiln Row move gives no before-window, 'Hi, I'm Callum' not kept as name, meaning questions need embeddings. Details in docs/MEMORY_MAX.md.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-memory-max-54301 MemoryStore changedToo must be gated by its regexes (Swift speed test)
Reading all facts per sentence in _changed_too / changedToo made the Swift test 'recall and filing with 10,000 facts and 5,000 turns' fail (filing p95 95 ms > 80). Gate on _TAKEN_BACK_DAY/_MOVED_HOUSE/_DONE matching first; then it passes. Any change to memory.py's learn_from that shifts recall blocks also needs amika-brain/tools/phone_turn_vectors.sh (brain_turns.json) re-recorded, not only tools/memory_vectors.py.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-54301 ForgetThat tests assert the moved football event's words, not the old line
Decision: ForgetThatTests.swift (otherCorrectionsAndFactsStay) and amika-brain/tests/test_memory_life.py check that the moved football event's words say 'football is on thursday' from that turn, instead of the old 'football is on Thursday' line.
Why: memory-max step 4 closes the old fact and the moved event carries its words from that turn; the old assertion failed in the full gate (ForgetThatTests.swift:63, 'otherCorrectionsAndFactsStay() recorded an issue', 1 issue). Fixed and rerun: 18 tests pass.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L1105 agent","87e2473a:L1113 tool","87e2473a:L1117 tool","87e2473a:L1121 agent","87e2473a:L1122 tool"],"by":["claude-code"]} -->

## F-ci-54300 Compile 50861812500 on claude/v15-memory-max: core-mac got no macOS runner
Compile 50861812500 on ba9ed00: apple succeeded, release-probe succeeded, core-mac was cancelled at its 25-minute limit (started 17:47:48Z, ended 18:12:46Z). Its annotation said `failure: The job was not acquired by Runner of type hosted even after multiple attempts`, with a notice about longer macOS arm64 queue times. So AmikaCore's tests on a Mac did not run for that sha; a rerun is needed once macOS runners free up.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L1259 tool","87e2473a:L1280 tool","87e2473a:L1286 tool","87e2473a:L1303 tool"],"by":["claude-code"]} -->

## F-memory-max-54302 A memory.py change that moves a recall block needs phone_turn_vectors.sh re-recorded
Changing memory.py's learn_from so a recall block changes makes amika-brain/tests/test_brain_swift.py::test_turn_vectors_are_current fail with `brain_turns.json is behind the Python brain: run amika-brain/tools/record_turns.py`. Re-record with `amika-brain/tools/phone_turn_vectors.sh` (rewrites BrainRules.swift, Fixtures/brain_turns.json, context_lines.json, recall_sets.json), not only tools/memory_vectors.py. Then `phone_turn_vectors.sh --check` prints 'is current' for each file.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L955 tool","87e2473a:L1003 tool","87e2473a:L1071 agent"],"by":["claude-code"]} -->

## F-memory-max-54303 memory-max review-67: new held-out (second writer) scored once
New held-out memory-max-heldout.json (185 messages, 116 questions, 12 classes) written by a second writer who never read her rules; old held-out is tuning (memory-max-dev2.json). Scored once on the review-67 rules: correct 0.512, false 0.043, don't-know 0.967, capture 70/77, crisis notes/leaks 0. Lead f9c3549 on the same set: 0.442, 0.060, 0.967, 72/77. Branch worse than lead on capture (70 vs 72) and multi-session (2/10 vs 3/10). The correct bar 0.85 is far off on both; do not re-score or tune on it.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->
