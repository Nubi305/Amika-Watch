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

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L670 tool","87e2473a:L679 tool","87e2473a:L638 agent","87e2473a:L754 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-tools-54300 Bash calls move to background at 120 s even with a longer timeout in the command
A timeout 900 ... (unverified) inside a Bash call did not stop the tool moving the call to background at about 120 s: "Command did not complete within its 120s timeout and was moved to the background". This conflicts with the 600 s figure in F-tools-26804. Read the output file instead of starting a second copy.

<!-- librarian {"since":"2026-12-21","evidence":["87e2473a:L532 tool","87e2473a:L639 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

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

## D-54302 memory-max: new held-out set written by a separate writer; old held-out becomes the tuning set dev2
Decision: write the new held-out set with a separate writer (Fable, per R-013) that does not see her rules; the old held-out set (`memory-max-dev2.json`) becomes a tuning set, and the new one (`memory-max-heldout.json`) is scored once.
Why: the agent's stated reason: "so it can't flatter them". The lead's sweep also warned that the next held-out set should be written in different words by someone else.
Rejected: keeping one held-out set that the rules were tuned on.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1425 agent","87e2473a:L1426 agent","87e2473a:L1765 agent","87e2473a:L2053 agent"],"by":["claude-code"]} -->

## D-54303 memory-max: the 'when' questions need their topic word on the same line (strict judge)
Decision: the judge is strict: each expected match must be on one line, so a 'when' answer needs its topic and its day together. Multi-session questions are the exception, since their facts come from different days. Under this judge dev falls from 0.958 to 0.938 on the same rules.
Why: the agent found that the single-line rule alone did not make 'when' strict, "because those questions expect only a weekday" (L1462), so the expected answers were fixed to name the topic too.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1462 agent","87e2473a:L1463 agent","87e2473a:L1485 agent","87e2473a:L1851 tool","87e2473a:L1861 agent"],"by":["claude-code"]} -->

## D-54304 Compile core-mac stall: re-run only the failed job, not a new Compile
Decision: after core-mac stalled in attempt 1 (live-3d MotionDirector tests, not memory code), the agent re-ran only the failed job once, with no other Compile running, instead of pushing a new sha.
Why: the stall was in `MotionSpecTests`/`MotionDirectorTests` (avatar motion), not in the memory branch's code; the stall was no output for 150 s. Attempt 2 passed.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2245 agent","87e2473a:L2246 agent","87e2473a:L2257 agent","87e2473a:L2275 agent","87e2473a:L2289 tool"],"by":["claude-code"]} -->

## D-54305 memory-max: order of the lead's memory sweep
Decision: the lead's order for this branch is sweep #1, #2, #3, #4, #10, #11, #12, #9 (docs/research/MEMORY_SWEEP_2026-12-21.md on claude/v15-memory-sweep). The sweep's do-not-take list binds every item: nothing from a flagged turn, even flagged later; no inference about how the person is doing; no opinions about the person; no raw HealthKit or motion data in her memory file. Ideas only (R-017).
Why: the lead's message, relayed to the agent at L1318 and L1322, which asked the branch to take these items in this order.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1318 tool","87e2473a:L1322 agent","87e2473a:L1339 agent"],"by":["claude-code"]} -->

## F-ci-54301 core-mac stall in MotionSpecTests on the lead's Compile
Compile 50941299327 (claude/v15-memory-max at 284452a) failed on core-mac attempt 1 with the log line `SWIFT-TEST-STALLED no output for 150 s, 306 s into the run`. The sampled stack showed MotionBone and MotionDirector code (MotionSpecTests idleGazeShiftsEveryTwoToFiveSeconds, MotionDirectorTests). The job passed on rerun with no other Compile running.
Use: if core-mac stalls in the motion tests, re-run only the failed job before blaming the change.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2237 tool","87e2473a:L2246 agent","87e2473a:L2247 tool","87e2473a:L2253 tool"],"by":["claude-code"]} -->

## F-ci-54302 rerun-failed-jobs: the command works and the run attempt goes to 2
gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/rerun-failed-jobs (unverified) returned `{}` and then run_attempt was 2 (Compile 50941299327). Check that no other Compile is running first (R-2800).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2275 agent","87e2473a:L2276 tool","87e2473a:L2280 agent","87e2473a:L2284 tool","87e2473a:L2289 tool"],"by":["claude-code"]} -->

## F-memory-max-54304 Dev allergy 'when' miss (d10): the allergy fact is not recalled
On dev, `When did I first tell you about my allergy?` misses: the synonym index links `allergy` to food words, but the allergy fact is not recalled for that question. The miss is left in dev as reported; not fixed.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1777 tool","87e2473a:L1782 agent","87e2473a:L1783 tool","87e2473a:L1787 agent"],"by":["claude-code"]} -->

## F-tests-54301 MeaningSharesAThreadTests fails under gate starvation, passes alone
In check_all's AmikaCore swift test stage, `aTaskBesideAnEndlessFillRunsOnTheSameThread()` in `MeaningSharesAThreadTests.swift` recorded "Time limit was exceeded: 60.000 seconds" after a 728 s run. Run alone it passed in 0.09 s. The gate was re-run in full and exited 0.
Use: a timing failure in this test under a starved machine is not a code failure; re-run the full gate before counting it.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2025 tool","87e2473a:L2028 agent","87e2473a:L2040 tool","87e2473a:L2045 agent","87e2473a:L2149 tool"],"by":["claude-code"]} -->

## F-tests-54302 Guard tests checked by turning each guard off
Each of the twelve memory-max guards in `amika_brain/memory.py` was turned off one at a time with a mutation script (`mutate.py`, run from amika-brain). A test in `tests/test_memory_max.py` failed every time. Two guards were wrong and were changed (the corrected-day compare and the 'They live on' rule) after the check showed them.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1625 agent","87e2473a:L1627 tool","87e2473a:L1711 tool","87e2473a:L1717 agent"],"by":["claude-code"]} -->

## F-tools-54301 Scratch Python that imports amika_brain needs PYTHONPATH=.
A probe script run from /tmp/.../scratchpad failed with `ModuleNotFoundError: No module named 'amika_brain'`. Run from amika-brain/ with `PYTHONPATH=.` and the bridge venv (`../amika-watch-bridge/.venv/bin/python`).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L1665 tool","87e2473a:L1669 agent"],"missed":["2026-12-27 known_failure"],"by":["claude-code"]} -->

## D-54306 heldout3 committed alone before any rule change
Decision: the new held-out set heldout3 (testkit/evals/character/cases/memory-max-heldout3.json) was committed alone as 4d7ac2a, data only with [skip ci], before any memory.py rule change.
Why: as the lead's bar requires (L2587). Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2587 agent","87e2473a:L2588 agent"],"by":["claude-code"]} -->

## D-54307 A moved event keeps the person's own words
Decision: a moved event holds the person's new sentence, with what it was earlier as '(earlier: ...)' and the old day taken out. It is never the old sentence with the new day put in.
Why: week-sim S1/M5 showed the old sentence with the weekday swapped; the test expectations were changed to the new form (L2540, L2692).
Rejected: the old weekday-swap wording.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2540 agent","87e2473a:L2688 tool","87e2473a:L2692 agent"],"by":["claude-code"]} -->

## D-54308 Passing-moment filter without a names lookup
Decision: the small-talk filter `_passing` in amika_brain/memory.py drops a line only when it names no one, has no feeling, day or number. The names lookup ('names' in chunks_from) was removed.
Why: 'Dropping the exceptions list also removes the names lookup, which was the slow part of filing.' (L3488). The risk probe had dropped 'Dad died.' (L3397); after the fix it is kept (L3505).
Rejected: an exceptions list with a names lookup.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3397 tool","87e2473a:L3488 agent","87e2473a:L3505 tool"],"by":["claude-code"]} -->

## F-general-54300 The week-sim harness is on origin/claude/v15-week-sim at docs/briefs/week-sim (harness/run.py,…
The week-sim harness is on origin/claude/v15-week-sim at docs/briefs/week-sim (harness/run.py, score.py, week.py). It runs a made-up person (Sam, 7 days, 172 turns). Run it as run.py <repo> python plain <out.json> <port> (unverified), then score.py a.json b.json (unverified); lines ending NO or starting with ! are misses. Its run.py has a hard-coded scratchpad path that must be changed to the worktree before use.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L2350 tool","87e2473a:L2373 agent","87e2473a:L2383 agent"],"by":["claude-code"]} -->

## F-general-54301 The lead's heldout3 result was not stable across runs: correct 0.488, false 0.069 (L3720), then…
The lead's heldout3 result was not stable across runs: correct 0.488, false 0.069 (L3720), then correct 0.442, false 0.06 (L3730). The second run needed a forced import of the lead tree to be valid; the first had imported the worker's own memory.py. Re-measure on the same tree before comparing.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3720 agent","87e2473a:L3721 agent","87e2473a:L3729 agent","87e2473a:L3730 tool"],"by":["claude-code"]} -->

## F-general-54302 A foreground swift test --filter "Memory|Recall|Forget|Brain|ContextLine" returned 'Bash error:…
A foreground `swift test --filter "Memory|Recall|Forget|Brain|ContextLine"` returned 'Bash error: Exit code 137' when the session restarted (killed while Claude Code was shutting down). Rerun it in the background with output to a file, and check that file after a restart.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3358 tool","87e2473a:L3374 agent","87e2473a:L3381 agent"],"by":["claude-code"]} -->

## D-54309 heldout4 is the held-out set, written blind and committed alone before any score
Decision: the new memory-max held-out set is heldout4 (`testkit/evals/character/cases/memory-max-heldout4.json`). It was written by a subagent (fable model) that was told not to open the repo, and committed alone before any score. heldout3 becomes the tuning set.
Why: heldout3 was opened to fix false recall (commit message at L3924). The brief said the writer must not see the memory code 'so the set is not shaped to it' (L3870).
Rejected: scoring heldout3 again as the held-out, because it had been tuned on.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3870 agent","87e2473a:L3912 subagent","87e2473a:L3924 agent","87e2473a:L3933 tool"],"by":["claude-code"]} -->

## D-54310 A replaced fact's old window stays in fact_history and can be found
Decision: when a fact is replaced by new words, its old window stays in fact_history. 'Which days did I use to play?' finds it, and forgetting the new words takes it. tests/test_memory_time.py::test_a_contradiction_the_rule asserts this instead of an empty closed list.
Why: the test failed on `assert closed == []` with the old window found (L3879); the agent then rewrote the assertion to check `(w.text, w.why)` (L3886).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3866 tool","87e2473a:L3879 tool","87e2473a:L3886 agent"],"by":["claude-code"]} -->

## F-memory-max-54305 Mutation check: each guard is swapped and the tests must fail
Running `mutate.py` in the scratch folder swaps each guard with rep(...) (unverified) and prints BITES or SURV per mutant. The baseline prints `SURVIVES(0) BASELINE`. Mutants 'dot splits', 'no bumped/shifted', 'in the morning' and 'day part always gone' bite. 'bumped into' and 'from now on' survived at first (L3900, L3905); 'bumped into' bites after the test change (L3965).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3900 tool","87e2473a:L3905 agent","87e2473a:L3959 tool","87e2473a:L3965 tool"],"by":["claude-code"]} -->

## F-memory-max-54306 heldout4 is no longer a blind set after it was scored and tuned on
The lead's false lines on heldout4 were printed (L3976, L3991) and the next rule edits followed them (edit8 at L3980, edit9 at L4000). A held-out set that has been scored and tuned on is no longer blind. A clean score needs a new set written blind before the next rule change.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3976 tool","87e2473a:L3980 agent","87e2473a:L3991 tool","87e2473a:L4000 agent"],"by":["claude-code"]} -->

## F-memory-max-54307 heldout validator: an update question's moving message must not contain the old day or time
`python3 /tmp/claude-0/s/105403933956/scratchpad/heldout4/validate.py` checks each set. For update questions, if the moving message contains the old day or time, the wrong-hits-expect check fires. The validator reported `FINAL ERRORS 0` after the fix (L3933).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3912 subagent","87e2473a:L3933 tool"],"by":["claude-code"]} -->

## F-tests-54303 Full amika-brain pytest took 305 s in this run, not about 170 s
A full `../amika-watch-bridge/.venv/bin/python -m pytest -q` in amika-brain/ ran in 305 s (0:05:05) with 5902 passed, 2 skipped and 1 xfailed (L3933). F-tools-1906 says about 170 s; the run was in the background with other runs going.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L3933 tool"],"by":["claude-code"]} -->

## D-54311 memory-max S3: only the best-matching note goes first, ahead of the week's events
Decision: when answering a question, only the single best fitting note is placed first, ahead of the week's events (`strong = fitting[:1]` in memory.py). The earlier rule, which put every note scoring at least 0.75 of the top ahead of the events, is dropped.
Why: putting all well-matching notes first caused most of the extra false recall on heldout5 (mine 0.147 vs lead 0.086). The agent had decided beforehand to remove it if that set failed. Cost: three Python week-sim answers are lost, including "When do I go to the gym?", which the lead also misses.
Rejected: keeping the 0.75-of-top group ahead of the events; it kept the gym answer on Python but raised false recall.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4314 tool","87e2473a:L4329 agent","87e2473a:L4331 tool","87e2473a:L4408 tool","87e2473a:L4441 agent"],"by":["claude-code"]} -->

## D-54312 A move to a place or out of a house does not count as a day put right
Decision: a 'moved away', 'moved out' or 'moved to <place>' sentence (`movedAway` in Swift; the matching check in memory.py) no longer moves or closes another event's day in the same thread.
Why: the rule read "Ottoline moved to Lindenfold on the 5th" as a rescheduled event and moved the date of "My cousin Ottoline is learning the oboe at Pellow Quay" to the 9th. `test_someone_moving_away_closes_nothing_said_of_them` failed 2 of 2 on that. The lead's version kept both. Tests added; they pass now.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4199 tool","87e2473a:L4215 agent","87e2473a:L4225 tool","87e2473a:L4226 tool"],"by":["claude-code"]} -->

## F-memory-max-54308 Week-sim and held-out results for the memory-max branch against the lead fb84ea9
Week-sim (`docs/briefs/week-sim/harness`, run.py and score.py): lead fb84ea9 Python 27/45 facts given, stale kept out 16/17; Swift 21/31 and 11/11. Branch `claude/v15-memory-max` (83b6e4f) Python 31/45 and 17/17; Swift 25/31 and 11/11. The same in plain, bad and notes modes.
Held-out sets (correct recall / false recall; bars 0.85 and 0.05): lead heldout3 0.442/0.095, heldout4 0.500/0.112, heldout5 0.547/0.086. Branch final: 0.535/0.069, 0.616/0.060, 0.570/0.086. The branch's first scores of heldout3, heldout4 and heldout5 had false recall above the lead's (0.121, 0.207, 0.147), and the code was changed after each set was opened, so those sets are no longer blind. Neither brain meets 0.85 or 0.05 on the held-out sets. heldout5 was committed alone at 93a563d before its score.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4163 agent","87e2473a:L4324 tool","87e2473a:L4331 tool","87e2473a:L4408 tool","87e2473a:L4441 agent"],"by":["claude-code"]} -->

## F-merge-54300 docs/compile/REQUEST.md conflicts when both sides append request lines
Merging the lead tip `5ffe331cd` into `claude/v15-memory-max` conflicted in `docs/compile/REQUEST.md`, because both sides added lines at the end. What worked: delete the `<<<<<<<`, `=======` and `>>>>>>>` marker lines with sed and keep both sides. The memory.py record file merged cleanly.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4415 tool","87e2473a:L4420 agent"],"by":["claude-code"]} -->

## F-tests-54304 ForgetBarsTests fail after a memory change that moved a fact
`ForgetBarsTests` ("Forget: the freeze bars, 30 cases") failed after the memory change: "The bars: say ≥ 27/30 ... (saysGone → 15) >= 27" and "The confirm names what stays: ... try store.facts().first { $0.text.contains("oboe") } → nil". A fact the test expects to keep was not kept after a 'moved' line. The Swift run passed after the fix: "Test run with 451 tests in 135 suites passed".

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4182 tool","87e2473a:L4199 tool","87e2473a:L4245 agent"],"by":["claude-code"]} -->

## D-54313 Memory code patterns drop the curly apostrophe mark instead of adding a lint allowance
Decision: the five memory-max patterns that read one curly apostrophe mark have the mark removed in both Python and Swift; no lint exception is added.
Why: the first full gate exited 1 on lint_apostrophes; the agent called the lint right and its own mistake (L4555). Every eval score and week-sim result stayed unchanged after the fix.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4503 agent","87e2473a:L4527 agent","87e2473a:L4528 agent","87e2473a:L4539 tool","87e2473a:L4555 agent"],"by":["claude-code"]} -->

## D-54314 Memory-max pushed 6aa3ef6 with [skip ci] while a macOS Compile was running
Decision: the tested memory commit 6aa3ef6 is pushed to claude/v15-memory-max with [skip ci] even though a macOS Compile (50963490338) was in progress, and the rest waits for the full gate.
Why: the lead's cross-session message said to push 'right away with [skip ci]: those commits exist only in your container and containers get recycled', and to say which gate ran in the subject. R-010 normally blocks pushes during a macOS run.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4453 tool","87e2473a:L4457 agent","87e2473a:L4464 tool","87e2473a:L4472 agent","87e2473a:L4473 agent","87e2473a:L4474 tool"],"by":["claude-code"]} -->

## F-memory-max-54309 lint_apostrophes fails on any code string that reads one curly apostrophe mark
`.github/scripts/lint_apostrophes.py` flags a code pattern that reads one apostrophe mark (curly or not) with the message 'a string of code with one apostrophe mark: straighten instead'. The first full gate on memory-max's merge exited 1 on this: `FAILED .github/scripts/test_lint_apostrophes.py::test_the_repository_passes`, with findings at `amika-brain/amika_brain/memory.py` lines 803, 820, 841, 955, 1497 and five lines of `AmikaCore/Sources/AmikaCore/MemoryRules.swift`. Fixed in cae8ba0cb: the curly mark is removed from those patterns in both ports; lint then reports 0 findings in 6 files.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L4500 tool","87e2473a:L4503 agent","87e2473a:L4510 tool","87e2473a:L4515 tool","87e2473a:L4525 tool","87e2473a:L4539 tool","87e2473a:L4555 agent"],"by":["claude-code"]} -->

## D-54315 Spoken 'Forget that' with no day takes the last thing told (forget-fix step 1, Python first)
Decision: a spoken 'Forget that' said as the whole message takes the last thing she was told, found by `forget_thread` in Python's memory; the Swift twin (ForgetSpoken.swift, MemoryStoreForget.swift) is to follow on the same branch `claude/v15-forget-fix`.
Why: the review-67 found faults in the memory round, and the worker chose to start with 'A, the forget fix' (the review's first MUST).
Rejected: not stated. The lead has not ruled on this change; D-473 (spoken Forget removes only rows the store ties to the fact) is still the current ruling.

**Superseded 2026-12-22:** D-54315 took the last thing told straight away; the forget-fix (b4e56ca68) asks in their words first, and deletes only o

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["87e2473a:L4624 agent","87e2473a:L4944 agent","87e2473a:L5045 agent"],"by":["claude-code"]} -->

## F-memory-54304 thread_of misses 'I've got a big presentation on Wednesday.'
Tried: M.thread_of("I've got a big presentation on Wednesday.", date(2026,11,30)) (unverified) returned None, while "I've got a presentation on Wednesday." also returned None and "My dog's been poorly." returned (None, 'undated'). The forget_that.json fixture line was changed to "I've got a job interview at the dairy on Wednesday." so the dated thread is found. Not yet fixed in the picker.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5022 agent","87e2473a:L5023 tool","87e2473a:L5028 agent"],"by":["claude-code"]} -->

## F-tools-54302 Swift toolchain is at /opt/swift/usr/bin, not on the default PATH
What worked: `cd AmikaCore && PATH=/opt/swift/usr/bin:$PATH swift build` ran in the worker's shell. A plain `swift` call is not on the default PATH in this shell (see F-tools-55).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5110 agent"],"by":["claude-code"]} -->

## D-54316 Forget that also deletes the transcript turns holding its words, on the iPhone as well as the Mac
Decision: `turnsOnly` is removed from AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift, so the Swift forget always deletes the turns (and the sources pointing at them) that hold the thread's words, and the Mac is told which turn ids went.
Why: the bridge test's docstring cites review 67 A: "her brain is told which turns went on the iPhone, and never works out 'that' again by itself."

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5270 agent","87e2473a:L5281 agent"],"by":["claude-code"]} -->

## F-ci-54303 Gate lint: lint_core_access fails when an app file uses an AmikaCore type with no public init; check_guards flags 1 << 6
`lint_core_access` reported `AmikaPhone/Models/PhoneModel.swift:2448: AmikaCore's ForgetSaid has no public init (its implicit one is internal)`. Fix: add a public init to ForgetSaid in AmikaCore/Sources/AmikaCore/MemoryForgetSaid.swift. The same gate's check_guards reported `[no_int_that_overflows_on_the_watch] AmikaCore/Sources/AmikaCore/MemoryForgetSaid.swift:128: 1 << 62` (the Watch's Int is 32 bits; see F-build-2707).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5364 tool"],"by":["claude-code"]} -->

## F-tests-54305 Spoken-Forget line text is pinned by ForgetSpokenTests; the name must match exactly
ForgetSpokenTests.whatIsKeptIsTheLineSheSaidNotTheReplySheDidNot compares the line with ForgetSaid(state: .gone, name: ...).line (unverified). With the name `your interview` it failed: said was "Okay, I've forgotten what you said about the interview." against an expected line with "your interview". Worked: name `the interview`, which gives "Okay, I've forgotten what you said about the interview."

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5325 tool","87e2473a:L5328 agent"],"by":["claude-code"]} -->

## F-tests-54306 Full AmikaCore swift test is about 423 s per test under load; a --filter run is about 27 s
After the forget step 3 change, the full `swift test` in AmikaCore ran about 423 s per test and recorded many failures (FableRound14Tests, TakeBackAfterAForgottenJobTests and others). A filtered run `swift test --filter "Forget|FableRound|ShareLearn|MindBound|TurnDoor|MemoryExport|TakeBack|BrainChoice|HandsRound30b|MemoryStore"` ran 314 tests in 83 suites in about 27 s and showed the remaining single failure. Use the filter for the first pass, then the full run.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5299 tool","87e2473a:L5325 tool"],"by":["claude-code"]} -->

## D-54317 A called-off event keeps no old day
Decision: a called-off event keeps no old day: its `event_on` is None, not the day the plan had. `test_calling_off_a_plan_closes_that_evening_s_other_plans_with_them_and_is_of_its_day` now asserts None instead of "2026-03-04".
Why: the worker's own words at L5571: 'That failing test asserts exactly the old day the lead asked to remove, so I'll update it.' The lead's words are not in the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5571 agent","87e2473a:L5578 agent","87e2473a:L5579 agent"],"by":["claude-code"]} -->

## F-ci-54304 pip-audit fails on pillow until RT-12 is merged
The gate's pip-audit step exits 1 on pillow 13.0.0 with CVE-2026-137940, which has no fix version yet. The lead fixed it as RT-12 (commit 36b14cc; script 8d784bf: one script reads the ignore list for the gate and CI, and a test runs it). Branches without the RT-12 merge exit 1 on that one step only; every other gate step passed on the trial merge.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5413 tool"],"by":["claude-code"]} -->

## F-memory-54305 Unseen 'changes nothing' lines are not yet at zero misses
Review-67 B (amika-brain/tests/test_nothing_changed.py (unverified)). Fresh unseen sets of 60 lines that change nothing: 53, 58, 57, 55 of 60 kept nothing wrong (sets 2, 3, 4, 5), and the 'really changed' controls were 20/20, 15/15, 14/15, 14/15. After the rules were fixed by class (not by line), one set scored 60/60 nothing with one miss on the controls ('I hurt my wrist and stopped doing archery.'). The classes were tuned on the early sets, so later sets are only partly blind.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5589 agent","87e2473a:L5604 tool","87e2473a:L5630 tool","87e2473a:L5636 tool","87e2473a:L5646 tool","87e2473a:L5652 tool"],"by":["claude-code"]} -->

## F-memory-54306 Memory-max honest scores after the review-67 B change
Python `h3.py` run (correct_recall / false_recall): dev 0.938 / 0.0; dev2 0.918 / 0.017; heldout 0.581 / 0.009; heldout3 0.547 / 0.069; heldout4 0.616 / 0.06; heldout5 0.57 / 0.086. The worker reported these as the same or better, but the transcript shows no baseline run to compare against.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5619 tool","87e2473a:L5652 tool"],"by":["claude-code"]} -->

## F-tests-54307 Mutation copies of amika-brain need a repo shape
Copying amika-brain into a scratch folder and running the tests there fails `tests/test_memory.py::test_it_refuses_to_live_in_the_repository`: `(PosixPath('/tmp/claude-0/s/105403933956/scratchpad/mut') / '.git').exists` was False. Tests read `Path(__file__).resolve().parents[2]`. What worked: a `.git` directory in the copy's parent, plus symlinks to testkit, AmikaCore and tools. Then the BASE run passed (400 passed).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5669 agent","87e2473a:L5670 tool","87e2473a:L5675 agent","87e2473a:L5689 agent"],"by":["claude-code"]} -->

## D-54318 Memory rules are tested with lines from a writer that never saw the rules
Decision: the review-67 B memory rules are checked on made-up lines written by a separate general-purpose agent told not to open or search any repo file, not on lines the coding agent wrote itself.
Why: the lines must come from someone who has never seen the rules they test (the agent's own brief to the writer, L5959). The first independent set (60 nothing, 25 real) showed 10 of 60 'nothing' lines still changed or hid something, which the agent's own lines had not shown.
Rejected: scoring only the agent's own made-up lines.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5959 agent","87e2473a:L5983 tool","87e2473a:L5987 agent"],"by":["claude-code"]} -->

## D-54319 Whole-brain Forget tests moved out of test_forget_that.py
Decision: the five whole-brain 'Forget that' talk tests (they start a Brain protocol fixture) move from amika-brain/tests/test_forget_that.py to amika-brain/tests/test_forget_that_talk.py, and the shared fixture imports are changed to match.
Why: the gate's memory vectors step failed with `memory vectors: brain.json: differs, first at tests/test_forget_that.py::test_her_brain_deletes_before_she_says_so_and_drops_it_from_the_conversation op 4 (args, ret)`. The recorder picks these tests up and rewrites brain.json, so the check says the vectors are out of date.
Rejected: re-recording the vectors without moving the tests (the check would fail again on the next run).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6063 tool","87e2473a:L6070 agent","87e2473a:L6076 agent","87e2473a:L6085 agent","87e2473a:L6087 tool"],"by":["claude-code"]} -->

## F-build-54300 A copied Swift tree's .build breaks swift test until removed
Copying an AmikaCore/.build into another path (a trial merge tree) and running `swift test` there fails with `<unknown>:0: error: missing required module 'SwiftShims'` and PCH was compiled with module cache path '/home/user/Amika-Watch/AmikaCore/.build/x86_64-unknown-linux-gnu/debug/ModuleCache/...', but the path is currently '/tmp/claude-0/s/.../AmikaCore/.build/...' (unverified). What worked: `rm -rf .build` in the new tree, then a clean swift test --filter ... (unverified) (took about 2 min to build).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L5950 tool","87e2473a:L5954 agent"],"by":["claude-code"]} -->

## D-54320 Take the forget fix first, then merge memory-max into it
Decision: merge `claude/v15-forget-fix` first; merge `claude/v15-memory-max` into it afterwards and resolve the conflicts there.
Why: the conflicts in memory.py, MemoryStore.swift and memory_vectors.py (L6445), and the report's instruction to take the forget fix first (L6506).
Rejected: merging memory-max first (not stated).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6445 tool","87e2473a:L6506 agent"],"by":["claude-code"]} -->

## D-54321 Spoken 'Forget that' with no clear target asks and deletes nothing
Decision: spoken 'Forget that' deletes the last thing the person told her, with every note, plan or reminder it made, on the iPhone and in the Mac brain. It reads back what it removed. When she cannot tell what is meant, she asks and deletes nothing. There is no Undo for a spoken forget.
Why: not stated in this transcript beyond 'review 67 A' in KNOWN_ISSUES (L6503).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6464 agent","87e2473a:L6503 tool","87e2473a:L6506 agent"],"by":["claude-code"]} -->

## F-memory-max-54310 Fresh held-out writer sets on the review-67 B branch
Sets written by writers who never saw the rules, scored on the review-67 B branch. Before the fix, set 9 read 36 of 60 nothing-lines right and 15 of 20 real changes right. After the fixes, set 9 read 59 of 60 and 17 of 20. Final comparison on the last fresh set, wrongly changed or hidden of 60 / real changes right of 20: this branch 6 / 14; f5eca981d 14 / 8; c1df72603 24 / 15. The bar of 0 of 60 is not met.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6236 tool","87e2473a:L6294 tool","87e2473a:L6506 agent"],"by":["claude-code"]} -->

## F-memory-max-54311 Speed test under load: MemoryRekeyReviewTests
`MemoryRekeyReviewTests` `aStoreAtTheCapWithALongHistoryOpensQuickly` failed once in a Swift run at 4.747 s against a 4.0 s bar, while three other jobs were running. It passed in the other runs. Rerun it alone before calling the memory branch green.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6374 agent"],"by":["claude-code"]} -->

## F-merge-54301 memory-max and forget-fix conflict; trial merge without touching the working tree
Merging `claude/v15-memory-max` into `claude/v15-forget-fix` conflicts in `amika-brain/amika_brain/memory.py`, `AmikaCore/Sources/AmikaCore/MemoryStore.swift`, `tools/memory_vectors.py`, `memory/branches/claude-v15-batch52.md`, and `AmikaCore/Tests/AmikaCoreTests/CalledOffDayTests.swift` (add/add). The trial was run in a scratch worktree with `git merge-tree --write-tree` and a real merge, which was never pushed.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6440 tool","87e2473a:L6444 agent","87e2473a:L6445 tool"],"by":["claude-code"]} -->

## D-54322 A spoken 'Forget that' waits for the write of the turn before it
Decision: a 'forget that' sent right after a turn waits for that turn's write before it deletes. It is tested by ForgetSpokenTests/aForgetRightAfterATurnWaitsForThatTurnsWrite on claude/v15-forget-fix at 4d31f9e33 (shown to bite: with the wait removed it fails 4 expectations).
Why: the lead's instruction to add the test if none existed (review 67 A).

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6627 agent","87e2473a:L6654 tool","87e2473a:L6666 agent","87e2473a:L6668 tool"],"by":["claude-code"]} -->

## F-build-54301 Linux swift test misses an error the Apple iPhone build raises for a captured var
Linux `swift test` passed code that the Apple iPhone build rejects: `AmikaPhone/Models/PhoneModel.swift:2448:73: error: reference to captured var 'mindHeard' in concurrently-executing code` (Compile 51049479667, apple job). Only the Apple build catches this. Fix that worked: take constant copies before the closure, `let (store, asked) = (PhoneHerMind.shared.memory(), mindHeard)`, in commit ca3064365. No Apple build had confirmed the fix at the end of the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6528 tool","87e2473a:L6532 tool","87e2473a:L6540 agent","87e2473a:L6541 agent"],"by":["claude-code"]} -->

## F-memory-max-54312 memory-max at 6259be38a on a fresh 60-line set: 6 wrong
Review-67 B at 6259be38a, scored once on a fresh set from a writer that never saw the rules: wrongly changed or hidden 6 of 60 (f5eca981d 14, c1df72603 24); real changes read right 14 of 20 (8 and 15). Held-out sets score 0.547–0.616 correct against the 0.85 bar. The 6 were fixed after this score and the set was not re-scored. Crisis notes and leaks are 0 on all six sets. Still missed: changes told loosely, such as 'just read the last page'.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6612 agent"],"by":["claude-code"]} -->

## D-54323 Review-67 A fix: a spoken 'Forget that' deletes only what that one message made
Decision: the spoken "Forget that." removes the last thing told and only that message's own traces. The Python side (amika-brain/amika_brain/memory.py, brain.py) is rewritten on claude/v15-forget-fix; the broad delete path and `_CHANGED_LIFE` are removed. Why: review 67 found faults in the earlier Forget code, so the lead asked for a bounded fix. Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6719 agent","87e2473a:L6869 agent","87e2473a:L6926 agent","87e2473a:L6936 agent"],"by":["claude-code"]} -->

## F-tests-54308 ForgetSaidTests.theAppPassesItOn pin broke after ca3064365 and is fixed on batch67
Commit ca3064365's compile fix changed `let store` to `let (store, asked)` in ForgetSaidTests.theAppPassesItOn, so that test fails on claude/v15-forget-fix. The lead fixed it on claude/v15-batch67; do not fix it on forget-fix. Also: a lints-only rerun after a fix did not catch it, so a full gate is needed after a fix.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L6687 tool","87e2473a:L6690 agent"],"by":["claude-code"]} -->

## F-build-54302 Splicing a block out of MemoryStore.swift breaks the build: 'scrub' not in scope
Tried: an edit script removed the MemoryStore.swift block from the marker "    /// Deleted words gone from the disk too" up to the marker "    /// memory.py `_CHANGED_LIFE`" for the spoken-Forget change. Failed: the Swift build reported `error: cannot find 'scrub' in scope` at MemoryStore.swift:1106 and :2083. Worked: splicing the HEAD text of that block back in (L7188), which keeps `scrub` in scope. The result of the next swift test run was not read.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7180 tool","87e2473a:L7188 agent"],"by":["claude-code"]} -->

## F-memory-54307 Parity replay turns off forgetsTranscript
The Swift parity tests set `store.forgetsTranscript = false` (MemoryParityTests.swift:381 and tools/parity-fuzz/swift/MemoryDiffTests.swift) with the comment "memory.py leaves other turns that say it in other words (docs/KNOWN_ISSUES.md)". So the parity replay does not take transcript turns that say a forgotten thing in other words; only the iPhone does when the flag is on.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7099 agent","87e2473a:L7070 tool"],"by":["claude-code"]} -->

## D-54324 Spoken 'Forget that' is always about their last message; she asks before any delete
Decision: 'Forget that.' always refers to the person's last message before it. She asks, in their own words, and only a clear yes within 300 s deletes that message and what came from it. A flagged turn, crisis words, or a turn in a care episode gets the careful line and nothing is deleted. 'Forget it' or 'forget that' in the middle of talk deletes nothing.
Why: review 67 A and its follow-up (the header of MemoryForgetSaid.swift and memory.py forget_spoken, as the worker wrote it).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7302 tool","87e2473a:L7510 agent"],"by":["claude-code"]} -->

## D-54325 Forget-fix pushed with the gate at exit 1 because the same nine failures happen on the base
Decision: push b4e56ca68 with [skip ci] although check_all.sh exits 1; the care-after worker fixes the nine failures before the merge.
Why: all 9 also fail on the base 2091027cf without this change, checked in a clean worktree of the base.
Note: this goes against R-003 (tests pass before push). The lead decides the merge.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7474 agent","87e2473a:L7483 agent","87e2473a:L7503 agent","87e2473a:L7504 tool","87e2473a:L7510 agent"],"by":["claude-code"]} -->

## F-build-54303 Focused AmikaCore swift test run takes about 62 s
In AmikaCore/, `swift test --filter "Memory|Forget|Fable|TakeBack|ChatCache|Meaning|PhoneTurn"` (after `export PATH=/opt/swift/usr/bin:$PATH`) ran 571 tests in 164 suites in about 62 s on this Linux PC. The full AmikaCore run took about 457 s.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7386 agent","87e2473a:L7397 tool","87e2473a:L7489 agent"],"by":["claude-code"]} -->

## F-ci-54305 Gate on claude/v15-forget-fix (base 2091027cf) exits 1 with 9 failures, all also on the base
check_all.sh: lint_apostrophes fails at `memory.py:178` ('a string of code with one apostrophe mark: straighten instead', the APOSTROPHES literal). lint_one_look fails because `care_lines.txt` is not in its FILES list. Bridge pytest: 6 failed, 4453 passed, 24 skipped in 570.83 s; the 6 are test_crisis_screen::test_a_reminder_to_hurt_someone_books_nothing[/talk and /talk/stream], test_reminders::test_a_flagged_reminder_books_nothing_and_goes_to_her_brain[/talk and /talk/stream], test_reminders::test_with_the_backstop_alone_what_is_to_be_reminded_is_screened_too[/talk and /talk/stream]. Plus test_parity_nonascii::test_parity_vectors_cover_each_class_and_both_answers. AmikaCore swift test: 5250 tests in 870 suites passed in 457 s with 1 known issue. The base run in a clean worktree gave the same 9.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7467 tool","87e2473a:L7468 tool","87e2473a:L7474 agent","87e2473a:L7475 tool","87e2473a:L7483 agent","87e2473a:L7484 tool","87e2473a:L7489 agent","87e2473a:L7491 tool","87e2473a:L7504 tool"],"by":["claude-code"]} -->

## F-memory-54308 memory_vectors.py only records the store ops in its name list; flag_turn was missing, so the Swift parity replay ran no
Recording the brain's memory tests only writes calls named in the op list in tools/memory_vectors.py. `flag_turn` was not in it, so 8 scenarios differed: 'MEMORY-PARITY brain: 21 mismatches', e.g. 'MISMATCH tests/test_forget_that.py::test_a_hard_message_never_goes_by_voice[flagged] op 4 call forget_spoken: returned'. Fixed by adding "flag_turn" to the list and having MemoryParityTests return strings(try store.flagTurn(turnId:).ids) (unverified). Re-recorded with `python3 tools/memory_vectors.py` and `amika-brain/tools/phone_turn_vectors.sh`. The worker reports 0 mismatches after the fix.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7339 tool","87e2473a:L7340 tool","87e2473a:L7369 agent","87e2473a:L7373 agent","87e2473a:L7376 tool","87e2473a:L7385 agent","87e2473a:L7397 tool","87e2473a:L7510 agent"],"by":["claude-code"]} -->

## F-tests-54309 Telling a branch's failures from older ones: run the failing tests in a clean worktree of the base
Method: git worktree add -q --detach <dir> HEAD (unverified) in the repo, then symlink `amika-watch-bridge/.venv` into that worktree and run the failing tests there with `.venv/bin/python -m pytest -q -p no:cacheprovider`. Here the 6 Bridge tests failed in 1.84 s on the base, and the lint scripts failed the same way. Remove it afterwards with `git worktree remove --force`.

<!-- librarian {"since":"2026-12-22","evidence":["87e2473a:L7474 agent","87e2473a:L7483 agent","87e2473a:L7484 tool"],"by":["claude-code"]} -->

## D-54326 What do you know about me? is answered in code, word for word; her mind is not asked
MemoryKnows.spoken / knows.spoken build the answer from what she knows; little or nothing known is said so, with one question. Never on a care turn. Rejected: a stricter prompt note (tried, invented anyway).
Why: The 4B model, given the right lines in its prompt, still said things nobody told it (You like manga).

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-memory-54309 Knowledge sorting misses the .85 right-kind bar on unseen talk
First sight on six blind sets: .609, .846, .423, .414, .60, .522; blind4, never tuned on, .696 on the final rules. A 4B model as the sorter: 19 of 30 told lines right, at least 6 noise lines taken, so the learning call is off in the app. docs/MEMORY_MAX.md.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## F-memory-54310 Talk about what she does for them leaves nothing learned; blind9 first sight 2.1 rows in 100 never told
Alarm talk (questions, orders, complaints, what she replied) is kept out by memory.py untold / _scrap / _after_an_order and MemoryToldHer.swift; an upgraded store is read once more (meta told = 2), so a habit from her own reply goes unless the held words say it. First sight on four sets by fresh subagents, rules only, never told / rows: blind5 8/165, blind6 6/158, blind7 7/165, blind8 2/138; blind9 3/142 on the final rules, untuned. Known .89, pronouns 0, invented tastes 3 on blind9 (bar 0 missed). When adding a pattern to these rules, compare told_in before and after over every other case file: a misplaced group once dropped a locker code and a birthday.

<!-- librarian {"since":"2026-12-24","evidence":[],"by":["agent"]} -->

## D-54327 A spoken yes deletes only when it is plain words; 'Forget it.' alone keeps the message
Decision: A spoken yes deletes only if it holds plain letters, spaces and ordinary punctuation. Digits, other scripts and symbols (？, ❌, 👍 and similar) make it drop the question and delete nothing. 'Forget it.' alone after her question keeps the message and she says 'Okay, I'm keeping it.' 'Yes, forget it' stays a yes.
Why: Fable review-67 MUSTs on the forget-fix branch: 'Yes, 42.', 'Yes 我爱你' and 'Forget that 8830' deleted content, and 'Forget it.' after her question deleted the message.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L7574 tool","87e2473a:L7578 agent","87e2473a:L7688 agent","87e2473a:L7805 agent","87e2473a:L7841 agent"],"by":["claude-code"]} -->

## D-54328 memory-max: nothing said during a care episode counts as kept in the eval
Decision: memory-max's scoring does not count against recall a question that only words said during a care episode could answer. The care messages are excluded from leak counts.
Why: the lead's care rule: nothing said during a care episode is kept (the agent: 'I'm fitting the eval to the lead's care rule').
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L8109 agent","87e2473a:L8110 agent","87e2473a:L8097 agent"],"by":["claude-code"]} -->

## F-memory-54311 forget_spoken alone leaves the message in the learn hold; the brain also calls _forget_apply
forget_spoken('Yes.') returns gone, but the message stays in the learn hold and is learned afterwards. The real brain drops it from the hold by calling `_forget_apply(done)`. The memory-max harness skipped that step, so 'Forget that.' scored as kept. Fixed in testkit/evals/amika_evals/character/memory_max.py (L8691).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L8675 tool","87e2473a:L8680 agent","87e2473a:L8690 agent","87e2473a:L8691 agent"],"by":["claude-code"]} -->

## F-memory-54312 _Rule has no findall; use finditer
Calling `_CALLED.findall(old.text)` on a `_Rule` in amika_brain/memory.py raised AttributeError: '_Rule' object has no attribute 'findall'. Use `m.group(1) for m in _CALLED.finditer(old.text)` instead.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L8522 tool","87e2473a:L8526 agent"],"by":["claude-code"]} -->

## F-memory-max-54313 memory_vectors.py name list must carry every store op the Swift parity replay calls (mark_care)
The Swift parity replay failed with a recorded issue in MemoryParityTests until `mark_care` was added. Fix: `"mark_care"` added to the store op name list in tools/memory_vectors.py, plus a matching `case "mark_care"` and a `"mark_care": ["turn_id"]` argument entry in MemoryParityTests.swift. Same class as F-memory-54308 (flag_turn).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L8245 tool","87e2473a:L8259 tool","87e2473a:L8264 agent"],"by":["claude-code"]} -->

## F-tests-54310 MotionDirectorTests aLongGapRestartsTheSchedulesInsteadOfReplayingThem went over its 60 s limit on the full gate
On the full gate of claude/v15-forget-fix, `aLongGapRestartsTheSchedulesInsteadOfReplayingThem` in MotionDirectorTests hit its 60-second limit under load. Rerun alone it passed in 107 seconds. The next gate passed with it at exit 0 (Swift 5,313 tests in 877 suites).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L7697 tool","87e2473a:L7702 agent","87e2473a:L7704 tool","87e2473a:L7826 tool"],"by":["claude-code"]} -->

## F-build-54304 AmikaCore release speed test compile is slow
`swift build` in AmikaCore finished in 40.7 s once PATH was set. `swift test -c release --filter MemoryStoreTests/speed` was still compiling at 25:49 elapsed, and its result was not read in this session.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L9110 tool","87e2473a:L9471 tool","87e2473a:L9564 tool"],"by":["claude-code"]} -->

## F-memory-max-54314 memory-sixty case rows split on every pipe
`parse` in testkit/evals/amika_evals/character/memory_sixty.py splits `>` rows on every `|`, so a regex alternation inside a row is cut into extra cells with no error. Write alternations in the lookahead form instead.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L9957 subagent"],"by":["claude-code"]} -->

## F-memory-max-54315 Recorder labelled every eval scenario New York; ports disagreed on 'today'
tools/memory_vectors.py wrote every scenario with tz `America/New_York`, but the evals pin UTC (harness.in_utc). The Swift and Python ports then read one sentence against different 'today' values and one learning step mismatched. Fixed: the recorder sets TZ per scenario and writes the zone each scenario ran in. After the fix both ports agree (0 mismatches on the brain and eval suites).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L9248 agent","87e2473a:L9262 agent","87e2473a:L9274 agent","87e2473a:L9279 tool","87e2473a:L9284 agent"],"by":["claude-code"]} -->

## F-memory-max-54316 heldout3 first score before any tuning on it
memory-sixty-heldout3 first scored on the branch before tuning: found 32/42, 29/42, 30/42, 27/42 at 1, 7, 30 and 60 days; right 32, 29, 28, 25; wrong_as_true 2 at 30 days. After the later rule rounds all four sets show wrong_as_true 0, but dev, heldout, heldout2 and heldout3 were tuned on after their first scores, so only the first scores are blind.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L9992 tool","87e2473a:L10022 tool","87e2473a:L10026 agent"],"by":["claude-code"]} -->

## F-memory-max-54317 Week-sim know/stale after the question rules
Week-sim run wpy2 (memory-max branch, 2026-12-23): know given 44 of 45; stale kept out 17 of 17. The one miss is the shopping-list question (`What's on my shopping list?`, expected `cat food`), which the agent reads as belonging to her-sense, not the memory rules.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L9907 tool","87e2473a:L9921 agent"],"by":["claude-code"]} -->

## D-54329 Memory-max: her kept lines are knowledge sorted by kind; questions, orders, remarks and small talk are not kept as facts
Decision: a question, an order to her, a remark about her and small talk are not kept as facts. Only what they tell of their life is kept, and the knowledge layer (amika-brain/amika_brain/knows.py) sorts those lines by kind (likes, people, pets, plans, work, home) when she reads them.
Why: the memory-max brief 'knowledge, not sentences'. On the dev set, questions and orders kept by rule dropped from 34 to 0 (L10938).
Rejected: letting a model sort the leftovers; not decided yet, the sorter test result was not read.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L10583 agent","87e2473a:L10938 agent","87e2473a:L10961 agent","87e2473a:L11089 tool"],"by":["claude-code"]} -->

## D-54330 Her own kept lines use they/their when no pronoun is stated
Decision: her kept lines and templates in amika-brain/amika_brain/memory.py say they/their when the person did not say he or she, extending the R-2201 they/them rule from comments and docs to what she says.
Why: the guessed-pronoun count in the eval was 7 with the real mind (L10817) and 0 with the rules (L11089).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L10817 tool","87e2473a:L10976 agent","87e2473a:L11019 agent","87e2473a:L11089 tool"],"by":["claude-code"]} -->

## D-54331 Memory-max: the outdated check compares only the best-fitting notes
Decision: the outdated check compares only the best-fitting notes (COMPARED = 24 in memory.py; CHANGED_AMONG in the Swift port), so a question stays fast when many notes are alike.
Why: the question read was seconds when many notes were alike; after the bound the worst case was about 100 ms (L10492), and the commit message records a 16 ms p95 for questions over 10,000 notes (L10559).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L10492 tool","87e2473a:L10498 agent","87e2473a:L10552 tool","87e2473a:L10559 agent"],"by":["claude-code"]} -->

## F-build-54305 llama.cpp b13004 static build is slow here; use a shared-library build
A static llama.cpp b13004 build (BUILD_SHARED_LIBS=OFF) ran the real mind slowly: 'This engine build has no fast CPU code' (L10829). A shared-library build with `-DBUILD_SHARED_LIBS=ON` and `-DGGML_NATIVE=ON` ran two seeds in 1m20s (L10831). Its .so files were copied into AmikaCore/MindLlama/.llama/lib.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L10829 agent","87e2473a:L10830 agent","87e2473a:L10831 tool"],"by":["claude-code"]} -->

## F-memory-max-54318 Knowledge sets: first blind score was overfit to the dev rules
Own dev and held-out sets for the knowledge layer scored 1.0 known and 0.925 right kind before blind sets existed (L11113). The first blind set (memory-knows-blind.txt) scored 0.70 known and 0.61 right kind (L11123), so the rules were overfit. After the fixes, blind2 scored 0.985 known and 0.954 right kind on 65 wanted (L11309). The blind2 first score was 0.892 known and 0.846 right kind (L11289). Real-mind baseline not measured yet.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L11113 agent","87e2473a:L11123 agent","87e2473a:L11289 tool","87e2473a:L11309 agent"],"by":["claude-code"]} -->

## F-mind-54300 Free gemma-3-4b model for the real-mind run: file, sha and harness flags
The free model is gemma-3-4b-it-Q4_K_M.gguf from ggml-org/gemma-3-4b-it-GGUF (pinned commit d0976223747697cb51e056d85c532013931fe52e), fetched by curl into AmikaCore/MindLlama/.models/. sha256 is 882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863. The harness amika-phone-turn-mind takes --gguf PATH --sha HEX --state DIR. Built with tools/mind/build_llama_linux.sh.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L10678 agent","87e2473a:L10817 tool"],"by":["claude-code"]} -->

## D-54332 Sorter trained without dev3 and blind4
Decision: train the small word-weight sorter on dev, heldout, blind, blind2, blind3, dev2 and the 800-line labelled sets a, b and c. Keep dev3 and blind4 out as unseen checks.
Why: not stated; the transcript says only that dev3 and blind4 are left out.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L12718 agent","87e2473a:L12792 agent","87e2473a:L12824 agent"],"by":["claude-code"]} -->

## F-memory-max-54319 memory_knows.py rejects a --brain option
python -m amika_evals.character.memory_knows --set <name> --brain python (unverified) fails with `error: unrecognized arguments: --brain python`. Run it with --set <name> (unverified) only.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L12201 tool"],"by":["claude-code"]} -->

## F-memory-max-54320 Scorer split '=' lines on spaces only; commas broke words
memory_knows.py read '=' lines with words.split(), so 23 '=' lines in memory-knows-blind3.txt that contain commas were matched wrongly. The scorer now uses words.replace(",", " ").split(). The dev, heldout, blind, blind2, blind4 and dev2 files have no commas in their '=' lines.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L12309 agent","87e2473a:L12422 subagent"],"by":["claude-code"]} -->

## F-memory-max-54321 Recorded fixtures from tools/memory_vectors.py
`python3 tools/memory_vectors.py` (venv bin on PATH) writes into AmikaCore/Tests/AmikaCoreTests/Fixtures/memory/: learn.json (4 prompts, 14 answers), knows.json (831 lines, 160 conversations) and brain.json (1542 scenarios, 17841 ops, 4713 KB).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L11872 tool","87e2473a:L12201 tool"],"by":["claude-code"]} -->

## F-memory-max-54322 First real-mind knowledge table before tuning
Seed 1 of the real mind on the app's code at that point: 176 rows kept, 74 never told, 27 invented likings, 116 guessed pronouns. Measured with memory_knows.py before the rules were tuned on dev2 and dev3.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L11554 agent"],"by":["claude-code"]} -->

## F-memory-max-54323 Small sorter against rules alone on dev3
On dev3, the rules alone scored known .67 and right kind .60 at first sight (L12655). A small word-weight sorter trained on dev, heldout, blind, blind2, blind3, dev2 plus labelled sets a, b, c scored dev3 known .835 and right kind .726 at least 2.0, small 0.1, sure 0.3 (L12825). The sorter is not yet in the Swift port.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L12655 agent","87e2473a:L12724 agent","87e2473a:L12825 tool"],"by":["claude-code"]} -->

## D-54333 The 'know about me' reading is incremental and resumes from the first changed note
Decision: the store keeps what it has read of her knowledge and resumes from the first note that changed; the full read runs in the background at launch.
Why: the speed test at 10,000 notes measured 3.7 s per 'What do you know about me?' against a 20 ms bar.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L13248 agent","87e2473a:L13260 agent","87e2473a:L13307 agent"],"by":["claude-code"]} -->

## F-build-54306 A release AmikaCore test build holds about 9 GB; run one swift build at a time
Running a release swift test build for AmikaCore alongside another swift build ended the foreground command with exit code 143 'Terminated'. The release test build alone holds about 9 GB here, so stop the other builds before starting it.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L13215 tool","87e2473a:L13224 agent"],"by":["claude-code"]} -->

## F-memory-max-54324 'What do you know about me?' read cost at 10,000 notes before the incremental read
Release build on this Linux PC, 10,000 notes: the question's recall took p50 8.2 ms but p95 21.4 ms, max 30.7 ms; the 'know about me' answer took 3.7 s (first read 11.6 s). After the incremental reading it was p50 5.3 ms, p95 9.6 ms; the first reading after a launch still reads every note (9.6 s for 10,000, about 1 ms a note).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L13248 agent","87e2473a:L13300 tool","87e2473a:L13319 tool","87e2473a:L13330 agent"],"by":["claude-code"]} -->

## F-memory-max-54325 A wish like 'I would adore a week of sunshine' was filed as a liking
The sorter's wish guard (_WOULD) read only like, love, prefer and hate after 'you'd' or 'you would', so 'I would adore' and similar were kept as a liking. Fixed by adding adore, enjoy, fancy, appreciate, kill/die/murder/go for, murder, dread, detest and loathe; each guard of the sorter now has a test that fails when it is off.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L13378 agent","87e2473a:L13389 agent","87e2473a:L13399 agent"],"by":["claude-code"]} -->

## D-54334 Order-shaped talk is not kept as a fact about the person
Decision: questions, orders and complaints aimed at her (alarms, lists, music, what went wrong) are not kept as facts about the person, and neither is a scrap right after an order. Only what the person says about their own life is kept.
Why: on the real 4B model the dev set first showed 74 of 176 rows never told, 27 invented tastes and 116 guessed pronouns; after the rule change those are 0 of 45, 0 and 0, with kept-of-told 1.0.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14804 agent","87e2473a:L14778 tool","87e2473a:L14829 agent"],"by":["claude-code"]} -->

## D-54335 Blind test sets are written by fresh subagents that do not read the code
Decision: new blind sets for memory-knows (blind6 to blind9) are written by fresh general-purpose subagents, told not to open the repository's rules or other sets, and they report counts only. The set is scored once and then spent.
Why: review-67 had published no new blind set, and the tuning agent needed unseen talk to test the rules.
Rejected: not stated.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14199 subagent","87e2473a:L14229 agent","87e2473a:L14401 agent","87e2473a:L14670 agent","87e2473a:L14804 agent"],"by":["claude-code"]} -->

## F-memory-max-54326 The kept-reading Swift test crashed on an empty talk pool
The Swift test that checks what is kept between two askings crashed with `Fatal error: Division by zero in remainder operation` after the new rules kept fewer notes from its first 120 conversations. Fix: `talks.prefix(120)` changed to `talks.prefix(300)` in MemoryKnowsTests.swift; the run then passed (353 tests in 126 suites).

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14549 tool","87e2473a:L14552 agent","87e2473a:L14557 agent","87e2473a:L14558 agent","87e2473a:L14566 tool"],"by":["claude-code"]} -->

## F-memory-max-54327 Mutation check: four new guards were not caught until tests were added
Swapping each new guard out (`_ASKS_WORK`, `_WORK_WENT`, the day-by-words check, the day-plan check) and running the tests showed `MISSED` with all tests passing (for example `MISSED  _ASKS_WORK 217 passed`). Tests were added in test_memory_knows.py; the diet exception is covered by test_straight_keys.py.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14684 tool","87e2473a:L14690 agent","87e2473a:L14691 tool","87e2473a:L14695 agent"],"by":["claude-code"]} -->

## F-memory-max-54328 Loosened patterns dropped real tellings; caught by a bulk check over all case files
A bulk check over every other case file (before and after) found 228 of 11,558 lines shorter after the new rules, including a locker code, a birthday, 'Book club meets on the 12th' and 'half marathon'. The pattern families were fixed and the check re-run. Method: compare told_in output over every case file, before and after each rule round.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14629 tool","87e2473a:L14638 agent","87e2473a:L14645 agent"],"by":["claude-code"]} -->

## F-memory-max-54329 blind9 misses on unseen talk: never told 3 of 142, invented tastes 3
blind9 (written by a fresh subagent, scored once on the final rules) gave the same numbers with the real 4B model as with rules alone: rows 142, never told 3 (2.1 per 100, bar at most 2), invented tastes 3 (bar 0), guessed pronouns 0, kept .890 (bar at least .85). Two of the three never-told rows are facts stated inside an order; one is a real question. All three invented tastes come from things the person did say. Not measured on the iPhone.

<!-- librarian {"since":"2026-12-27","evidence":["87e2473a:L14826 tool","87e2473a:L14829 agent","87e2473a:L14804 agent"],"by":["claude-code"]} -->
