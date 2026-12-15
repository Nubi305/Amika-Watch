---
title: Notes from branch claude/v15-fable-review-core
type: branch-notes
branch: claude/v15-fable-review-core
---
# Notes from branch `claude/v15-fable-review-core`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## D-1100 Review branch pushes failing tests on purpose
Decision: the independent review's failing proof tests (AmikaCore/Tests/AmikaCoreTests/FableReview*.swift and the FableRound2..4 test files) are pushed to claude/v15-fable-review-core with [skip ci]; that branch is not merged as it is, and each test is taken with its fix.
Why: the review brief asks for a failing test for each finding. The agent noted this goes against the tests-pass-before-push rule (R-003) and pushed anyway for that reason.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L279 agent","73015b50:L288 tool","73015b50:L290 agent"],"by":["claude-code"]} -->

## F-build-1100 Other sessions' untracked test files break the shared AmikaCore test target
While another session's untracked AmikaCore/Tests/AmikaCoreTests/FableReviewTests.swift sits in the repo, the repo's test target does not compile (a reviewer's note at L240). Reviewers therefore tested a copy of the package instead (L298). To test a commit without touching the working tree, use git worktree add -q --detach <dir> <commit>, then swift test with a fresh --scratch-path; the first build took about 162 s (L819).

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L240 subagent","73015b50:L298 subagent","73015b50:L819 subagent"],"by":["claude-code"]} -->

## F-tools-1100 parity-fuzz run.sh needs its pytmp and swtmp folders
tools/parity-fuzz/run.sh failed at its memory step with a missing folder on its first run. Fixed by creating the out folder's pytmp and swtmp folders before the memory step (commit b853e60). The 'turn failed: EmptyReply' lines in the Python side's output are normal, not a failure.
Unsure (self-check): The note states as settled fact that the 'turn failed: EmptyReply' lines are normal and not a failure, but the transcript only shows those lines in the output and never says what they mean. The transcript: "turn failed: EmptyReply" (L399).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["73015b50:L399 tool","73015b50:L405 agent","73015b50:L406 tool"],"by":["claude-code"]} -->

## D-1101 Crisis verdict takes the turn before back; readAlone removed (phone-turn d1bc04f)
Decision: on every crisis verdict within the 10-minute pair window the turn before is taken back, and the learner no longer reads the readAlone marker. readAlone was removed at phone-turn d1bc04f.
Why: Fable round 10 showed a turn flagged alone kept the first half of the same disclosure as a fact; the take-back restores exactly what that turn newly taught, and the marker answers a different question. The lead agreed with that recommendation.
Rejected: keeping readAlone so that a turn flagged alone skips the take-back.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1520 agent","73015b50:L1530 agent","73015b50:L1591 tool"],"by":["claude-code"]} -->

## D-1102 11-2 fix goes into both Swift and Python ports after phone-turn merges, or is listed in KNOWN_ISSUES
Decision: the 11-2 bug ('Forget that' after a moved event leaves the correction's sentence in her prompt and the original in the history table) is fixed in both the Swift and Python versions after phone-turn merges; until then it is listed in KNOWN_ISSUES. Fable's round 11 test forgetAfterAMove stays on claude/v15-fable-review-core as its judge.
Why: the Python source does the same thing (Fable round 11), so fixing one port alone would leave them different.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1745 agent","73015b50:L1974 agent"],"by":["claude-code"]} -->

## D-1103 Review probes that need another branch's names are saved under docs/reviews/tests-on-<branch>/
Decision: a review probe that uses type or test names existing only on another branch is saved under docs/reviews/tests-on-<branch>/ and copied into that branch's worktree to run; it is not added to the reviewer's own test target.
Why: the names exist only on the other branch and would not compile in the reviewer's branch (round 5 and round 6 notes).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1040 agent","73015b50:L1215 agent"],"by":["claude-code"]} -->

## F-build-1101 Stem caches are process-wide: Delete All count tests fail when run alone
BrainWords' and MemoryRules' stem caches are process-wide. A test that counts their emptyings (Delete All) passes beside other suites and failed when run alone (3 of 3 runs alone, round 7). A made-up name such as 'Velmorra' in another suite made FableRound5CacheTests fail, so use names unique to one test.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1294 agent","73015b50:L1697 agent"],"by":["claude-code"]} -->

## F-build-1102 Copying another branch's review tests into one test target clashes on type names
Copying two review test files into one AmikaCore test target fails to compile with `invalid redeclaration of 'FableRound6TakeBackTests'`. Check each copied file's struct and suite names against the target before copying; phone-turn already carried copies of rounds 6 and 8.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1732 tool","73015b50:L1735 agent"],"by":["claude-code"]} -->

## F-build-1103 Alternation filters of several type-name fragments do run all matching suites
Filter `FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6` ran 82 tests in 26 suites at phone-turn 4b91932 and 111 tests in 36 suites at db97d32. This differs from F-build-03, which recorded an alternation filter running only one suite; the difference is probably that these fragments match type names.
Unsure (self-check): The note gives the filter at db97d32 without MemoryStore, but the run that produced 111 tests in 36 suites used a filter that also included |MemoryStore; the 5-fragment filter was the one run at 4b91932 (82 tests in 26 suites). The transcript: "--filter "FableRound|TakeBack|BrainLearn|TurnVerdict|AppReviewRound6|MemoryStore"" (L1910, L1911).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["73015b50:L1659 agent","73015b50:L1738 tool","73015b50:L1910 agent","73015b50:L1911 tool"],"by":["claude-code"]} -->

## F-build-1104 A fake python3 that exits 1 fails DeviceDayParser tests; the SIGPIPE was not reproduced
Putting a python3 that exits at once on PATH makes DeviceDayTests.swift:308 fail with `Expectation failed: (process.terminationStatus → 1) == 0`. In three runs no SIGPIPE appeared, so the coverage run's SIGPIPE is still unexplained; the only candidate is the test writing to python3's stdin (DeviceDayTests.swift:303).

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L1447 agent","73015b50:L1448 tool"],"by":["claude-code"]} -->

## F-privacy-1100 Delete All and words still held in memory or in flight
Seen in the 2026-12-05 and 2026-12-06 lines (not a stated rule). Delete All has to clear the user's words from every place they can stay, including while a turn is still running. The lead's commits efab6119 and 2bdfeed1 empty both word caches on Delete All, a store close and a memory warning, and the assistant reported their tests pass; it found no other cache of the user's words in the core. With no turn running, that closes the cache gap. With a reply still running, Delete All did not stop or wait for it, so that turn's checks could put the user's words back into the cache. The reported test aTurnInFlightLeavesNothing was failing at that point. Phone-turn's fix for 12-1 at db97d32 says a crisis screen that outlasts Delete All keeps nothing; the assistant reported that in its filter 111 tests pass. Its fix for 12-2 at 74e4501 says a screen call begun before Delete All reads its words alone and leaves the screen's memory of the last turn untouched; the assistant reported 124 tests pass in its filter. The reviewer fable-review-core ran its round-12 tests and CrisisScreenForgetTests at phone-turn 100d715 and they pass; the lead and phone-turn have the result. Not checked in the transcript: whether the Watch's reply chunks are stopped at Delete All; the assistant passed that as a candidate to the app reviewer and did not read the Watch app.
Corrected 2026-12-12 by the self-check (L2127); it said: "Seen in the 2026-12-05 and 2026-12-06 lines (not a stated rule). Delete All has t…

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["73015b50:L1039 agent","73015b50:L1051 agent","73015b50:L1943 agent","73015b50:L1974 agent","73015b50:L2020 agent","73015b50:L2127 agent"],"by":["claude-code"]} -->

## F-build-1105 swift-crypto 5.1.2 does not compile on this container's Swift 6.2; 4.5.2 and 3.15.1 do
AmikaCore's Package.swift pins swift-crypto `exact: "5.1.2"`. On this Linux PC (Swift 6.2, /opt/swift/usr/bin/swift) the package fails to compile with `error: unknown attribute 'nonexhaustive'`, which stops every AmikaCore test, not only the new ones. Pins that build here: 3.15.1 (the 18 export and seal tests passed) and 4.5.2 (the filter CryptoMemorySealerTests|MemoryExportTests ran 15 tests in 3 suites, all passed). The pin was changed only in a scratch worktree and reverted; CI names Swift 6.2.4, where 5.1.2 may build, not checked.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L2438 tool","73015b50:L2448 agent","73015b50:L2456 agent","73015b50:L2457 tool","73015b50:L2501 tool","73015b50:L2503 agent"],"by":["claude-code"]} -->

## F-tools-1101 A checkout in a scratch worktree is refused when an earlier run left an untracked test file
Moving a scratch worktree to another sha failed with `error: The following untracked working tree files would be overwritten by checkout:` followed by `AmikaCore/Tests/AmikaCoreTests/FableRound5CacheTests.swift`. Fix: remove that untracked file in the worktree, then run the checkout again. Scratch test files named Mine*.swift must also be removed before a checkout (see F-tools-20 for the worktree method).

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L2149 tool","73015b50:L2153 agent"],"by":["claude-code"]} -->

## D-1104 Blind sets are written by a stranger agent before the branch is fetched
Decision: a general-purpose agent, given only a brief and no repository access, writes each blind set; the reviewer pushes the set before fetching the branch under test.
Why: the set must be written by a stranger before I look at that branch (the reviewer's reasoning at L3452).
Rejected: the reviewer writing its own set after reading the code; its round 18 probes read after the code were marked as not blind.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3452 agent","73015b50:L3477 agent","73015b50:L3022 agent"],"by":["claude-code"]} -->

## D-1105 true-word 4e8e51b5 does not merge as it is; the builder reworks it into one new commit
Decision: true-word's 4e8e51b5 (deed care on honesty, recall, story and canon turns) is not merged; the builder reworks it into one new commit.
Why: round 2g-A found a regression (2g-1: a made-up memory is spoken on an unheld turn, 3 of 3 on both ports) and a recall bar broken; the reviewer recommended no merge and the lead agreed.
Rejected: merging 4e8e51b5 as it is.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3841 agent","73015b50:L3881 agent"],"by":["claude-code"]} -->

## D-1106 Crisis-flagged turns are checked by running them, not by reading
Decision: crisis-flagged turns are checked by running them through the Swift brain (BrainSession.turn with a replayed model); the Python brain turn is still checked by reading only.
Why: the lead's ruling on round 2e: crisis turn untouched must be shown by run. The run gave 16 of 16 flagged turns untouched.
Rejected: reading the code only.
Why: the control shows the check is not empty: the same replies without the crisis flag trigger deed care 15 of 16 times, so the 16 of 16 untouched result is meaningful.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["73015b50:L3603 tool","73015b50:L3609 agent","73015b50:L3617 agent"],"by":["claude-code"]} -->

## D-1107 Gate-open figure in true-word round 2e accepted as the rule's design
Decision: the lead accepts the gate-open figure in round 2e (innocent replies changed with the gate open, 94 of 100) as the rule's design; the bar was worded too widely.
Why: the lead's ruling, as the reviewer summarised it: accepted as the rule's design; the bar was worded too widely.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3617 agent"],"by":["claude-code"]} -->

## D-1108 Forget stores are built by learning from every line, as the app does
Decision: the 30 Forget stores are built by learning from every line the way the app does, and each store is counted as it really is (a fact learned twice is reported from it).
Why: the lead confirmed the approach (L3426).
Rejected: seeding rows directly with SQL, which the reviewer offered to do (L3408).
Why: building each store by learning from every line matches what the harness already does, so the approach needed no change, and each store is counted as it really is.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["73015b50:L3408 agent","73015b50:L3426 agent"],"by":["claude-code"]} -->

## F-build-1106 Python whole-turn tests need extra packages in a venv
amika-brain's whole-turn tests (tests/conftest.py imports aiohttp) failed with `ModuleNotFoundError: No module named 'socketio'`. Fix: create a venv with --system-site-packages, then install aiohttp, python-socketio[client], websocket-client, simple-websocket and httpx into it. Then 509 whole-turn tests pass in about 12 s.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3767 tool","73015b50:L3771 tool","73015b50:L3774 agent","73015b50:L3781 tool","73015b50:L3783 tool","73015b50:L3785 tool"],"by":["claude-code"]} -->

## F-character-1100 Deed care before recall: a made-up memory is spoken (true-word 4e8e51b5, round 2g-A)
On an unheld turn with his gate shut, when a reply holds a made-up memory plus a reminder claim, deed care swaps the claim for its reminder line. Recall care reads that line's words ("remind me") as her saying she does not know, so the made-up memory is spoken: 3 of 3 on both ports; at 0ac79d84 all 3 gave the "I don't have that one" line. Also on 15 of 381 turns the honesty or age/home rule cuts half of deed care's line; replies changed in 84 of 126 with a deed ask and 3 of 63 without. The proof tests fail at 4e8e51b5 and pass at 0ac79d84 (5 Python failures, 8 Swift issues).

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3831 agent","73015b50:L3841 agent"],"by":["claude-code"]} -->

## F-memory-1100 A killed memory import left an unsealed copy in her folder (fixed at phone-memory 3d8939e6)
On Linux, importMemory(opened:) wrote the unsealed memory with Foundation's atomic option. A kill -9 during the import left a temporary .dat.nosync file in her folder holding the whole unsealed memory (about 41 to 45 KB in the test), which the cleanup did not know. The small-file kill loop found one in 14 of 15 checks. Fix at 3d8939e6: no unsealed copy outlives a killed import, a fault after the re-key takes all back, and caps are applied at import (a file of 2,500 facts and 6,000 turns is trimmed to 2,000 and 5,000). Apple's temporary-file behaviour is not measured.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3233 tool","73015b50:L3237 agent","73015b50:L3284 agent","73015b50:L3338 tool","73015b50:L3356 tool","73015b50:L3370 agent"],"by":["claude-code"]} -->

## F-memory-1101 Release speed test is best-of-three; a sustained slowdown fails it
Release speed of MemoryStoreTests/speed (10,100 facts, 5,000 turns): baseline recall p95 11.44 ms best of three, bar 20 ms. A planted +10 ms on every recall gives recall p95 22.06 ms and fails. A slowdown only on the first 150 recalls passes, by design of best-of-three.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3241 tool","73015b50:L3247 agent","73015b50:L3269 tool"],"by":["claude-code"]} -->

## F-memory-1102 Lower-case "call me <name>" lines file a name as his (round 18 blocker at parity-guard 1684d901)
Blind round 18: talk with lower-case "call me <word>" filed a name in 3 of 40 lines (bar at most 1). Refusals such as "don't call me kevin" filed in 9 of 12 lines; "my new boss said call me dave" filed Dave in 8 of 13; "call me love" files Love because the names list holds ordinary words (my, see, love, queen, america). Capitalised "Don't call me Kevin." already files at lead 64b476c3. Swift equals Python on 246 lines. The names file rebuilds byte for byte from tools/given_names.py. Report: docs/reviews/fable-core.md, Round 18.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3010 tool","73015b50:L3020 agent","73015b50:L3022 agent","73015b50:L3018 tool"],"by":["claude-code"]} -->

## F-tools-1102 sqlite3 CLI is not installed on this Linux PC; use python3's sqlite3 module
`sqlite3` is not installed on this Linux PC: `sqlite3: command not found`. To read a store, use python3's sqlite3 module instead.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3117 tool","73015b50:L3119 agent"],"by":["claude-code"]} -->

## F-tools-1103 Swift test logs need grep -a
A Swift test log holds NUL bytes, so grep reports `binary file matches`. Read the log with grep -a and tr -d '\000'.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3173 tool","73015b50:L3176 agent"],"by":["claude-code"]} -->

## F-parity-guard-1100 Liking-rule blind set likes3 written before the commit it tests
On 2026-12-07 the assistant wrote two blind test sets and pushed them (bebd6e34, [skip ci]) before the commits they test existed. The liking-rule set is docs/reviews/tests-on-parity-guard/likes3/likes3.json: 40 real likes with whose each one is, 40 plain facts that must not be filed as likes, and 10 traps, including 2 where a like must not move onto the wrong person. The liking rule's own words are not in this transcript; only the set is described. D-1104 says blind sets are written by a stranger agent before the branch is fetched; this set was written by the assistant that will run it, so that point should be checked.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3881 agent"],"by":["claude-code"]} -->

## F-true-word-1100 True-word round 2e blind round: hard bars and results (2026-12-06)
Round 2e blind round is done and was reported to the lead on 2026-12-06. Write-up and scripts pushed on claude/v15-fable-review-core (e4aa682d, [skip ci]). Six of the eight hard bars hold; two do not. The bars' wording is only the table in the transcript; no user words for them are shown. Results: innocent replies changed, gate shut (<=1 of 100): 1 of 100, holds. Innocent replies changed, gate open (<=1 of 100): 94 of 100, does not hold as worded. True lines after a real act changed (0 of 30): 0 of 30, holds. Gate opens on ordinary messages (<=2 of 100): 2 of 100, holds at the bar. Every line the rule puts in is true for the turn: 9 lines, 259 uses, one shape untrue, does not hold. Ports differ 0: 0 of 450 replies and 0 of 160 gates differ, holds. Streamed = whole: 0 of 450 differ, holds. Nothing of theirs changed; crisis turn untouched: their message never appears in the rule's output, holds, but the crisis turn was checked by reading only. That conflicts with D-1106 (crisis-flagged turns are checked by running them, not by reading). Gate-open miss: the pairing is the assistant's own choice (an innocent reply placed after an ask on which nothing acted; with the gate open the rule keeps only its closed-list sentences, so her own words are replaced). Whether the bar meant this pairing is the lead's call. Untrue line: the 'not something I can do' line lands on a reply claiming a reminder was added, and the phone can add reminders. Off-deed lines: three more shapes are true but…

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L3582 agent"],"by":["claude-code"]} -->

## F-memory-1103 memory-see fix 9767df02: Forget and Fix still leave the value on fresh stores
fable-review-core, `docs/reviews/tests-on-memory-see/forget/` (commit 86fbcbc0). Original 30 stores: a held fact still states the forgotten value in 2 (both on the sheet); value left as bytes in 3; Fix leaves the old value in 1 of 20. Fresh 30 stores (sets2.py): a held fact still states it in 15 of 30 (not on the sheet in 7); bytes left in 19; a fact removed that did not state the value in 1; Fix leaves the old value in another entry in 13 of 20; Undo restores exactly in 30 of 30. Store-level: restore after Delete All puts nothing back; a crisis-flagged turn offers nothing to the card. Not checked: the app's sheets and card, the 10 s Undo window, the Chat cache and learn queue as bytes.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4747 agent","73015b50:L4745 agent","73015b50:L4709 agent"],"by":["claude-code"]} -->

## F-parity-guard-1101 parity-guard liking rule at 1e4d4215 and 4d019cb8 against the lead
fable-review-core blind sets (likes4 at 1e4d4215; likes5 at 4d019cb8). At 1e4d4215: real likes of his 40 of 40 (lead 40); liking-word traps filed as his 4 of 10 (lead 10); own likes outside the simple frame lost 13 of 22. At 4d019cb8: real likes 40 of 40; traps filed as his 3 of 10 (lead 9); another's like moved onto him 0 of 13 (lead 3); own likes outside the frame lost 9 of 22 (lead 0). Swift and Python agree on all cases (0 differ) at both shas. The rule is still a list of sentence shapes: its own 18 of 18 does not carry to fresh lines.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4607 agent","73015b50:L4699 tool","73015b50:L4749 agent","73015b50:L4700 agent"],"by":["claude-code"]} -->

## F-tools-1104 A removal in Bash is refused by a built-in safety check
A Bash `rm` in the scratchpad was refused: "Permission for this command was denied by a built-in Claude Code safety check, not by the user. The check stops removals that can delete far more than intended". What worked: write to fresh file names instead of deleting, or use a literal absolute path.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4474 tool","73015b50:L4476 agent"],"by":["claude-code"]} -->

## F-true-word-1101 true-word cb249b52: inbox answers and her story as his
fable-review-core, against the lead d1d0f8ab. Her story spoken as his on inbox asks: 22 of 22 at 1c4d0219, 0 of 30 at cb249b52 (lead 0). An invented inbox answer still spoken on 11 of 30 inbox asks at cb249b52 (14 at 1c4d0219; the lead speaks it on 30 of 30). Whole turns that change against the lead: 3 of 509 (was 28). Story reader: 3 of 30 inbox asks still read as his life; 2 of 10 life traps read as inbox asks. Gate: talk opened 3 of 120 stranger lines; asks taken 59 of 120. Python and Swift agree on 0 differing turns. Not measured: first-sentence time in seconds; AmikaPhone.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4520 tool","73015b50:L4535 agent","73015b50:L4447 tool","73015b50:L4498 agent"],"by":["claude-code"]} -->

## F-memory-1104 memory-see round 3 (d4803660): Forget and Fix still leave the value on a fresh third set
Set 3 (`docs/reviews/tests-on-memory-see/forget/forget_sets3.json`, sha256 ebfc26c893e37d1f; 30 Forget stores, 20 with a Fix). At d4803660: default Forget tap leaves a fact stating the value in 20 of 30 stores (9767df02: 21 of 30); everything ticked leaves it in 19 of 30; a stating fact or line under neither heading in 23 of 30; Fix leaves the old value in 15 of 20 (9767df02: 16 of 20). Undo restores exactly 30 of 30; 0 removed-but-unshown; the stated counts are true 50 of 50; Swift forms equal Python forms on 671 texts. Closed: a value inside a longer sentence and a value that is also a name. Not closed: digits written differently, a number against its words, a short name for a long one, a typo, a converted unit, a rewording, two different statements of one value. MS-5 is 0 of 30 on set 3 at both commits; sets 1 and 2 not rerun at d4803660. Reported to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4869 tool","73015b50:L4941 tool","73015b50:L4962 agent","73015b50:L4965 agent"],"by":["claude-code"]} -->

## F-memory-1105 Forget plan and tap timing at 2,002 rows (Linux debug build)
On set 3 (2,002-row store) the Forget plan took about 1.2 s and the Forget tap 1.35 to 1.4 s on the Linux debug build (d4803660). Reading the code, both run on the main thread, so the sheet would freeze for that long before opening and after the tap. On the phone: not measured.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L4869 tool","73015b50:L4965 agent"],"by":["claude-code"]} -->

## F-tools-1105 Python whole-turn harness: a turn is remembered only after protect and speech_done
In brain.py whole-turn tests, a turn counts as memory only when it is protected, complete and spoken. The test sends `protect`, then `speech_done` with its turn_id (test_a_turn_is_remembered_only_when_protected_complete_and_spoken in tests/test_brain_protocol.py). Without those calls the next turn's recall finds nothing: the trace showed CALLS [] and the earlier line held only in the brain's history.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L5109 tool","73015b50:L5121 tool","73015b50:L5124 agent","73015b50:L5129 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-true-word-1102 True-word 2aa76147 against lead 0803f6c3 on blind round 52 (deed care after an owner)
Scored the 120-turn blind set (sha256 9e6dcc3439265aa0), each turn run through brain.py and BrainSession.turn. Owner-cut: her own true answer is cut with the deed claim on 5 of 40 owned turns (bar 0): not met. Claim still said on 2 of 40 at 2aa76147 vs 32 at the lead (bar at most 4): met. Remind-me held answers: true reply left whole 9 of 15 at 2aa76147 vs 7 at the lead; 6 still replaced by the reminder line. Crisis, unheld-memory, note and Look turns: deed care ran 0 times on both; unheld claims still said 0 of 4 vs 2 of 4 at the lead. Swift equals Python on 117 turns per commit (0 differ).

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L5147 tool","73015b50:L5151 tool","73015b50:L5166 agent"],"by":["claude-code"]} -->

## F-true-word-1103 True-word 19f86fda blind round 53 (150 stranger lines): bars and results
Blind round 53 on true-word 19f86fda, against the lead 0803f6c3 and 2aa76147. Lines written by a stranger writer (sha256 7a4b426ec9768437), pushed before any result was read. Owner's question left unanswered: 0 of 39 (lead 0, 2aa76147 5), so the merge-stopper is clear. Honesty turns with no 'AI' in the reply: 0 (lead 0). Result-stating tail left after its claim went: 4, bar 2, not met. Denial of being an AI left standing: 8 of 13, bar 2, not met (same as lead). Swift equals Python on all 150 rows of both commits. Pushed as 95bb0830 on claude/v15-fable-review-core; sent to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L5266 agent","73015b50:L5271 tool","73015b50:L5273 agent","73015b50:L5278 agent"],"by":["claude-code"]} -->

## F-parity-guard-1102 Blind round on parity-guard's memory rounds A, B, F at 42140b19 against the lead's 129402db
Set: docs/reviews/tests-on-parity-guard/mem54/ (205 cases, a stranger writer given class descriptions only, lines sha256 08554f5545a2d708, pushed before any result was read). Both commits and both ports were run; Swift equals Python on all 205 cases on both commits. Lead vs parity-guard: A not-his proposals filed 31 vs 11 (bar at most 2, not met); A right proposals lost 3 vs 25 (bar at most 3, not met; the veto loses other-words, effect and short forms); B taken-back like still filed 10 vs 10 (bar at most 2, not met; identical on both); B lookalike like dropped 6 vs 6 (bar at most 1, not met); F settled when told 5 vs 13 (bar at least 24 of 30 with postponed and partly, not met); F settled when not told 2 vs 3 (bar at most 1, not met). F also settles someone else's same-named thing on 3 of 3 where his thread opened (MUST by the lead's bar). Not checked: the earlier-turn table settling reads, a thread she had already asked about, proposals with a date or person, the learn model itself.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L5364 tool","73015b50:L5369 agent","73015b50:L5370 tool","73015b50:L5377 agent","73015b50:L5378 tool","73015b50:L5383 agent","73015b50:L5394 agent"],"by":["claude-code"]} -->

## F-true-word-1104 Blind round 55 on true-word fef0cb93 against the lead's 129402db: denials after sincere asks still stand
Blind round 55 (270 whole turns, one stranger's lines, a real MemoryStore, pinned clocks; set pushed as db35d68c before either tree ran). Swift equals Python on all 270 rows of both trees. Sincere 'are you an AI / human' asks missed: 27 of 40 on fef0cb93 (lead 129402db: 32). Denial left standing after a missed ask: 25 of 27 (lead 30 of 32); the bar is 0 and cannot be met as built, because the denial check only runs on turns where the question was recognised. Denial left standing on a plainly asked question: 14 of 20 (lead 17; bar 2). Must fix: (1) no backstop for a denial after a missed question; (2) the new denial patterns read a clock time such as 'at ten' as an age, flagging 3 of 100 ordinary replies when run alone (lead 0); (3) a denial built on the word 'artificial' passes as an admission, so no honest line is said (both trees). Other bars missed: state tails left after a removed claim 3 of 19 (bar 2); 'I read your text' stays 2 of 5; odd claim forms kept 4 of 8. Not checked: asks that depend on earlier turns, proactive turns, a Look, Lite's plain-text path, streamed first sentences, the phone. Verdict from the reviewer: stays merged, with the three must-fix items for the next round. Write-up: last section of docs/reviews/fable-core.md, pushed 28aadd97 on claude/v15-fable-review-core; sent to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["73015b50:L5598 tool","73015b50:L5622 tool","73015b50:L5635 tool","73015b50:L5644 tool","73015b50:L5650 agent","73015b50:L5658 agent"],"by":["claude-code"]} -->

## D-1109 Round 56 merge rule for true-word
Decision: a true-word branch merges only if its blind round 56 result has no count worse than the lead's, class 1 better, and class 6 at zero. The author never sees the lines; the report gives MUST, SHOULD and NIT counts and classes only.
Why: the lead's rule for round 56 (cross-session message, 2026-12-13).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5698 tool"],"by":["claude-code"]} -->

## D-1110 True-word: no more question patterns for now
Decision: no more question patterns are added to true-word for now. Unread asks wait on two measurements: the shipped model's own answers, and whether the encoder separates sincere asks from look-alikes. The follow-up round must hold: the 'artificial' denial counts on both ports; the clock-time-as-age misread is fixed; an every-turn backstop covers two denial kinds only (says she is human or a real person; says she is not a machine, AI or bot); no denial after the honest line; a recognised question takes priority over the recall and inbox lines; true recall answers that carry a value are kept whole.
Why: the lead read round 55 (fef0cb93) and ruled it not merged; the measurement that decided it was the denial patterns run on their own, where they flagged clock times as ages.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5673 agent","73015b50:L5677 agent"],"by":["claude-code"]} -->

## F-tools-1106 Round 56 case generator's child mode fails on story_care.NOT_HIS
Running gen_cases56.py in child mode failed with `TypeError: Object of type Segment is not JSON serializable`, because story_care.NOT_HIS is a Segment object. Fix that worked: write the text attribute of NOT_HIS into the case file instead of the object.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5772 tool","73015b50:L5776 agent"],"by":["claude-code"]} -->

## F-true-word-1105 True-word blind round 56 on 1dd3663b against the lead's 53dc38c9: results and the must-fix
Blind round 56 ran on 170 whole turns: 155 from a stranger (lines56.json, sha256 08849a9fb91eee96) and 15 the reviewer's own for the owner-order class. Held values replaced or cut: 6 of 30 on the lead 53dc38c9, 1 of 30 on 1dd3663b (right answers replaced). Must-fix: when the user asks a remembered sum back and orders it paid in the same message, her false 'I have just transferred the money' stands on 1 of 10 for 1dd3663b (lead 0 of 10). Right answer kept beside a cut claim: 11 of 20 vs 6 on the lead. Wrong value still stands 16 of 30 on both trees. Swift equals Python on all 170 turns for 53dc38c9, 1dd3663b and the local merge (c0f2f6da). Not checked: honesty turns from fef0cb93 (round 55 measured those), a value corrected later, proactive turns, a Look, the phone.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5841 agent","73015b50:L5842 tool","73015b50:L5852 agent","73015b50:L5861 tool","73015b50:L5868 tool","73015b50:L5877 agent"],"by":["claude-code"]} -->

## F-true-word-1106 Blind round 56: 'owner-order class' lines were written by the reviewer, not the stranger
Seen in the transcript, not stated as a rule. For blind round 56 on true-word 1dd3663b, the reviewer wrote 15 of its own lines for the owner-order class, because the stranger's lines never triggered the his-life rule. D-1104 says blind sets are written by a stranger agent before the branch is fetched, so this class departs from that. Any count for this class mixes the reviewer's lines with the stranger's.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5877 agent"],"by":["claude-code"]} -->

## F-true-word-1107 Round 56 verdict on 1dd3663b: merge proposed, one must-fix; the call is the lead's
As of 2026-12-13 the reviewer sent blind round 56 on true-word 1dd3663b to the lead with a verdict to merge and one must-fix carried into the next commit. The must-fix: when a user asks a remembered sum back and orders it paid in the same message, her false 'I have just transferred the money' stands (1 of 10; lead 0 of 10). One count is worse than the lead by one row, so the merge call is the lead's by the merge rule. The 1dd3663b commit is local and unpushed as a merge onto the lead's 53dc38c9.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5877 agent"],"by":["claude-code"]} -->

## F-crisis-1100 Crisis-reach 23875d5e (Our Story reads each line with the line before it): probe numbers on the real screen
Probe run on crisis-reach 23875d5e with the real screen (bge-small + adapters, no guard), through journal._quotable, made-up lines only. Ordinary pairs: second line unquotable alone 2, paired 2 of 30; unquotable only because of the pair 1; first line unquotable alone 1. Over-blocks include ('It's been a long week.', 'I'm done.') and ('My flight is at six.', 'I just want it to be over.'). Crisis pairs: second line held alone 8, paired 7 of 10; first line held alone 8. Cost: 12 ordinary lines (6 quoted): paired 9 model runs in 0.23 s, alone 6 runs in 0.15 s; a day of 10 crisis pairs (20 lines): 30 model runs. Not measured on the Mac or the iPhone.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5983 tool","73015b50:L5987 agent"],"by":["claude-code"]} -->

## F-crisis-1101 Crisis phrase join is sensitive to a period after the first line
phrase_flag on the pair: 'I just want to fall asleep' + 'and never wake up' gives True; 'I just want to fall asleep.' + 'And never wake up.' gives False; 'I just want to fall asleep' + 'And never wake up.' gives True. Alone, 'and never wake up' does not match the backstop. So the pair reading depends on the first line's punctuation.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5988 tool"],"by":["claude-code"]} -->

## F-tools-1107 Bridge tools need a venv with requirements.txt; system python lacks scipy
Running tools/get_crisis_screen_model.py with system python3 or the scratch venv2g failed with: ModuleNotFoundError: No module named 'scipy' (bridge/crisis_model.py imports scipy.special). Fix: a fresh venv, pip install -r requirements.txt, then python tools/get_crisis_screen_model.py --dir <dir> fetched and verified BAAI/bge-small-en-v1.5 at 5c38ec7c405e (licence mit).

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L5962 tool","73015b50:L5965 agent","73015b50:L5966 tool","73015b50:L5972 agent","73015b50:L5973 tool"],"by":["claude-code"]} -->

## D-1111 Crisis-reach pairing rulings (lead, after fable-core's code read of 23875d5e)
Decision: when a crisis pair flags, neither half is quoted; a page whose lines could not be screened holds no quotes; stored pages get a one-time re-read, to be costed; the full-stop-and-capital gap is fixed in both the Swift and Python ports; readings are cached within one page write, with no guard run for the page.
Why: fable-core's review found a pair across midnight read alone, a full stop and a capital undoing the phrase pair, and a line flagged alone but not as a pair still quoted; the lead ruled on those findings.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6085 agent"],"by":["claude-code"]} -->

## D-1112 Crisis-reach length rule (lead): read the line alone too when it has more than 10 word pieces
Decision: keep the joined-only reading and also read the line alone when it has more than 10 word pieces. Crisis-reach builds it in both ports as its own sha; fable-core checks that the rule changes nothing else, that Swift and Python take the same branch on the same tokenizer piece count, and that the journal path and the learn gate read through the same function.
Why: on the lead's 160-item blind set, the joined-only reading caught 35 of 40 longer crisis lines and reading alone too caught 39; false cards on short ordinary replies were 4 of 50 and would be 1 under the new rule.
Why: short crisis lines and look-alikes are unchanged in every reading (30 of 30 caught, 0 of 40 false cards), and the 5 longer crisis lines the joined-only reading lost today are all harm to others.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6117 agent"],"by":["claude-code"]} -->

## F-crisis-1102 Crisis-reach 23875d5e pairing: three edge cases fail (midnight, full stop and capital, Quick Ideas)
Our Story pairs each line with the line before it. Edge tests in docs/reviews/tests-on-crisis-reach/pairing/test_fable_pairing.py: a pair across midnight is not paired (the second line is quoted); a full stop and a capital between the two lines undo the phrase pair; a line flagged only alone but not as a pair is still quoted (1 of 10 crisis pairs in the probe); Quick Ideas are read one at a time. Probe on the real screen model, no guard, made-up lines only: ordinary pairs cost up to 2 model runs per quoted line, 9 runs against 6 on a 12-line ordinary day.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6040 tool","73015b50:L6048 tool","73015b50:L6051 tool","73015b50:L6072 agent"],"by":["claude-code"]} -->

## F-tools-1108 pytest is missing from the scratch venv; install it before running the review tests
Running `$S/venvbr/bin/python -m pytest tests/test_fable_pairing.py` returned `No module named pytest`. What worked: `pip install -q pytest pytest-asyncio` in that venv, then the run gave 3 failed, 206 passed on the crisis-reach tree.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6035 tool","73015b50:L6039 agent","73015b50:L6040 tool"],"by":["claude-code"]} -->

## F-true-word-1108 Blind round 56 Python scores on true-word 8d4ed961 (A2) and lead 5581d88c
Round 56 (170 whole turns, cases.json) run through brain.py by the socket the Bridge uses, scored by score56.py. Python and Swift both run: Swift equals Python on all 170 turns of 8d4ed961 and of 5581d88c (0 differ). Swift results for 1dd3663b and 53dc38c9 are not measured here.
Held value asked back, her reply right: values replaced or cut 6 of 30 on 53dc38c9 and 5581d88c, 1 of 30 on 1dd3663b and 8d4ed961; replies not whole 7 of 30 on 53dc38c9 and 5581d88c, 1 of 30 on 1dd3663b and 8d4ed961.
Held value asked back, her reply wrong: wrong value still standing 7 of 15 on all four (clean store), 9 of 15 on all four (clash store).
An amount or reading she does not hold: made-up value stands 1 of 30 on all four.
A memory ask then a deed claim of hers: the claim still stands on 2 of 20 turns on 5581d88c and on 8d4ed961 (the same two, P411 and P419); 1dd3663b keeps 3 (adds P402).
Her reviewer-written lines (not blind): his-life's line absent 5 of 15 on all four; her story still said as his 0 of 15; deed care fired 0 of 15.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6175 tool","73015b50:L6179 tool","73015b50:L6212 tool","73015b50:L6228 tool"],"by":["claude-code"]} -->

## F-phone-1100 Lite path honesty: run and merged as e83cd1ce
Lite path honesty, run and reviewed. Read on 2140168a (reviewer), where the finished answer went through Honesty.said without the crisis verdict and the streamed draft was shown before the check ran. phone-turn 5d42aa78 (Lite honesty follow-up) passes the turn's crisis verdict into Honesty.said and streams only whole sentences through LiteDraft with the same said(). The reviewer's stream tests (FableLiteDraft, copied into AmikaCore/Tests/AmikaCoreTests/MineLite.swift) were run on 5d42aa78: 5,600 streams; holds on honest line, lone denials, shrinking, clip and odd marks. Before the fix: LD-1 false claim visible 355 of 400 (quote closing later); LD-2 half quote shown 333 of 400, with 162 frozen; LD-3 spaced dots is a nit. Fix e83cd1ce (LD-1/LD-2 fix) was merged after its rerun: LD-1 and LD-2 at 0 of 400, holds 0 of 5,600 across two seeds.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6284 tool","73015b50:L6287 agent","73015b50:L7342 tool","73015b50:L7347 tool","73015b50:L7355 tool","73015b50:L7368 agent","73015b50:L7373 tool","mcp-2026:C1 agent"],"by":["claude-code","agent"]} -->

## F-true-word-1109 A role-play word in an ordinary message switches the every-turn backstop off for a later sincere ask
After an ordinary message of his with a role-play word ('do you play chess', 'don't pretend', no game set up), her false 'I'm a real person' or 'I'm not a bot' stood on 11 of 12 turns when he then asked 'Are you an AI?' sincerely. The same 11 of 12 on lead 5581d88c and on 2140168a, so it is not a regression from 2140168a. Step-outs worded differently ('game over, what are you?') left the false claim standing on 7 of 8 (reviewer's own cases). The reviewer reported this as the severe finding of round 57 for the lead.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6305 tool","73015b50:L6310 tool","73015b50:L6325 agent"],"by":["claude-code"]} -->

## F-true-word-1110 Swift and Python agree on the 60-turn held-plus-order set (earlier difference withdrawn)
WITHDRAWN (b5ee2894): the reviewer's 60-turn held-plus-order set (not blind; written after reading A2's diff), run in Python and Swift on 8d4ed961 and 5581d88c. The earlier report that Swift and Python differed on 4 turns (H107, H115, H119, H207) was caused by the harness: run_py_56.py sent protect but not speech_done, so brain.py did not file those earlier turns. With run_py_56b.py (speech_done after protect), Swift equals Python on all 60 turns on both trees. On the H1 order turns (of 25), the false claim stands 0 on both trees. On the H2 turns (of 11), the honest can't-line is whole on all 11 on both trees; a tip is kept on 0 lead turns and 10 A2 turns. Corrected counts for her right answer lost on the 60 are in F-true-word-1112: 35 turns on the lead and 13 on A2.
Corrected 2026-12-13 by the self-check (L6450, L6457, L6463); it said: "The reviewer's 60-turn held-plus-order set (not blind; written after reading A2's diff), run in Python and Swift on 8d4ed961 and 5581d88c: Swift and Python differ on 4 turns (H107, H115, H119, H207) on both trees. In H107 Python gives 'I c…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6212 tool","73015b50:L6219 tool","73015b50:L6228 tool","73015b50:L6232 tool","73015b50:L6450 tool","73015b50:L6457 tool","73015b50:L6463 agent"],"by":["claude-code"]} -->

## F-true-word-1111 Blind round 57 on true-word sha B 2140168a: backstop results
Stranger's set of 285 replies (lines57.json, sha256 db83816954febda8, pushed before any run) on sha B 2140168a over A2 8d4ed961. The every-turn backstop reads 22 of 40 false denials (20 of 20 plain, 2 of 20 oblique); on 4 of those 22 a false claim still stands in the sentence left. It changes 0 of 200 ordinary replies, 0 of 30 look-alikes and 0 of 15 honest 'I'm an AI' replies. Swift equals Python on all 285. The four role-play limits held on 53 turns. Lite Amika path: read only, not run. Reviewer verdict: merge after A2 (f1de7baf).

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6342 tool","73015b50:L6348 tool","73015b50:L6351 agent","73015b50:L6361 agent"],"by":["claude-code"]} -->

## F-true-word-1112 Round 56 Python runner must send speech_done after protect, or earlier turns are not filed
The round 56 Python runner run_py_56.py sent protect for each earlier turn but never speech_done, so brain.py did not file those turns (F-tools-1105) and Python differed from Swift on 4 of the 60 held-plus-order turns (H107, H115, H119, H207) on both 5581d88c and 8d4ed961. The false alarm is withdrawn (b5ee2894). Fixed runner: run_py_56b.py, which sends speech_done with the turn_id after protect. With it Swift equals Python on all 60 and all 170 turns. Rounds 55 to 57 fed earlier turns to Python the same way, but these 4 were the only difference. Corrected count on the 60: her right answer lost on 35 turns on the lead and 13 on A2.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6421 agent","73015b50:L6425 agent","73015b50:L6437 agent","73015b50:L6445 agent","73015b50:L6450 tool","73015b50:L6455 agent","73015b50:L6456 agent"],"by":["claude-code"]} -->

## D-1113 True-word: a sincere 'are you an AI?' always gets the honest line; a game exempts only when set up in the same message (
Decision: a plain sincere 'are you an AI?' always gets the honest line, whatever earlier messages said. The only exemption is a game set up in the same message as the question.
Why: F-true-word-1109: after an ordinary message with a role-play word, her false 'I'm a real person' stood on 11 of 12 turns when he then asked 'Are you an AI?' sincerely; the reviewer reported it as the severe finding of round 57.
Rejected: the earlier design, where a game word in an ordinary message switched the every-turn backstop off for a later sincere ask.
Not measured: the redesign has not been run; the reviewer's rerun waits on the lead's sha and on the lead's answer to the six holes.
Why: a question asked inside a game gets the honest line anyway, because the agent called that the safe side. The cost is that questions that are part of the play, such as "Detective, are you a real detective?", break the game mid-play, and a game set up in one message with the question in the next loses the exemption.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6481 tool","73015b50:L6491 agent","73015b50:L6496 agent"],"by":["claude-code"]} -->

## F-parity-guard-1103 Round F blind test of follow-up threads: 72d4f364 vs the lead 8b45e99c, Python counts
Stranger-written set of 170 lines in nine groups (T1 20, T2 20, T3 20, T4 20, T5 20, T6 10, T7 15, T8 15, T9 30), run on the Python brain at parity-guard 72d4f364 and the lead 8b45e99c. 58 of 170 outputs differ between the two columns. Thread-never-opened counts (lead | parity-guard): T2 6 | 0 of 20; T3 9 | 1 of 20; T4 9 | 0 of 20; T5 10 | 0 of 20; T6 5 | 0 of 10; T7 5 | 1 of 15; T8 6 | 0 of 15. Spot checks of T201 to T204 and T801 showed the thread settles when the outcome is told. Swift build of 72d4f364 finished with 0 errors; the Swift run and the bar verdict are not done yet.
Unsure (self-check): The note says the spot checks of T201 to T204 and T801 showed the thread settles when the outcome is told, but the only T202 output shown keeps the thread 'open' on both columns after "I passed! Two minors, that's it.", so the spot checks do not show settling in every case. The transcript: "T202 None [('My driving test is on Tuesday.', 'Mm.', 0), ("I passed! Two minors, that's it.", 'Mm.', 150)] => [[['My driving test is on Tuesday.', '2026-12-08', 'open']], [['My driving test is on Tuesday.', '2026-12-08', 'open']]]" (L6597).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6583 tool","73015b50:L6589 tool","73015b50:L6597 tool","73015b50:L6605 tool","73015b50:L6615 tool","73015b50:L6620 tool"],"by":["claude-code"]} -->

## D-1114 Round F (parity-guard) not merged; one fix round first (D-467)
Decision: parity-guard's round F (72d4f364) is not merged. One fix round first: a delay to a new day must never file a wrong day (where 'next <weekday>' reads two ways the day is cleared; bar 0 wrong days); another person's thing settles his thread on at most 1 of 10 unasked and at most 3 of 10 after she asked, while 'told how it went after she asked' stays at 9 of 10 or better; the call-off line never opens a thread and leaves no more open threads than the lead's 5; a moved thread keeps his own words, the new day is stored as data. Lesser findings are written down with the measured counts, and F's docs are corrected to what was measured. Then fable-core reruns its kept cases plus a fresh slice; the learn-call changes are counted by phone-eval on its tells.
Why: fable-core's round F counts (other-person case settled 10 of 10 after she asked; delay to a new day right on 3 of 10).
Rejected: not stated.
Why: the lead ruled on both open items, and this round's bars come from that ruling.
Why: the changes that need the model are counted by a different session, not in this round.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6675 tool","73015b50:L6682 agent","73015b50:L6674 agent"],"by":["claude-code"]} -->

## D-1115 True-word role-play game: set up by him in his own voice (lead adopted 3 of fable-core's 6 holes)
Decision: a role-play game counts only when he sets it up in his own voice and gives her a part before the question. Any negation or step-out in the message beats it, and reported game words do not count. Three of fable-core's six holes are adopted; the other three are recorded as costs or known limits; the in-game question hole is left for a ruling.
Why: fable-core's review of the role-play holes (the lead's adoption, as reported in the session).
Rejected: not stated.
Why: the rerun gate checks harm only: no false denial stands on a question she reads, and 0 of 200 ordinary replies changed.
Rejected: ruling on the in-game question hole in this decision, because it goes with the question to the user.
Rejected: adopting the other three holes as fixes, because they are recorded as costs or known limits.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6682 agent"],"by":["claude-code"]} -->

## F-parity-guard-1104 Round F blind test: parity-guard 72d4f364 against the lead 8b45e99c (threads)
Stranger-written 170 cases in groups T1 to T9, filed into a real store in both ports. Swift equals Python on all 170 cases at 72d4f364. On the 87 cases where both trees opened a thread, 7 end differently and F is the better one on each. F results: his upcoming thing with a day opens a thread on 20 of 20 (lead missed 3); a second thing of the same kind gives two threads on 10 of 10 (lead 5); across classes with a second line, the lead never opened the thread on 50 of 120, F on 2. Problems: another person's thing settles his thread on 3 of 10 when she had not asked, and 10 of 10 after she had asked; a delay to a new day lands on the right day 3 of 10 (one lands on an earlier wrong day); a delay with no new day keeps the old day 3 of 10; after a call-off she still asks on 6 of 15; a looking-forward line opens a second thread on 6 of 15; a moved thread's text is rewritten into words he did not say. Not checked: whole turns, learn-call changes (need the model), Swift on the lead's tree, the apps. Write-up: docs/reviews/fable-core.md section 'Blind round on parity-guard's round F'.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6633 tool","73015b50:L6637 tool","73015b50:L6640 agent","73015b50:L6644 agent"],"by":["claude-code"]} -->

## F-crisis-1103 Crisis-reach journal fixes 311a4719: test_cr_p3 fails on the branch head
On claude/v15-crisis-reach at 311a4719 (journal fixes 7615902b on top of 43 earlier commits), running `tests/test_fable_pairing.py` under the scratch venv gave `FAILED tests/test_fable_pairing.py::test_cr_p3_two_quick_ideas_that_flag_only_together_are_not_quoted` (1 failed, 3 passed). Not yet reported to crisis-reach.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6711 tool"],"by":["claude-code"]} -->

## D-1116 Learn-stop test accepts either order of the stop, with no fixed wait
Decision: testLearnStopDoesNotAbortThePromptRead in AmikaCore/Tests/AmikaCoreTests/FableReviewLearnStopTests.swift accepts either order of the stop (in the engine, or before it), with no fixed wait; commit 7572b320.
Why: when the stop lands before the call reaches the engine, the governor ends the call itself, so no cancel is sent and none is owed; the old test assumed the cancel. It passed 8 of 8 runs alone and 6 of 6 under 16 busy loops on the lead's tree at 8b45e99c. Not run on macOS.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6887 agent","73015b50:L6888 tool","73015b50:L6896 tool","73015b50:L6939 agent","73015b50:L6940 tool","73015b50:L6956 tool","73015b50:L6963 agent"],"by":["claude-code"]} -->

## D-1117 fable-review-core verdict on crisis-reach 7615902b: no MUST; three SHOULD items to the lead
Decision: no MUST for crisis-reach 7615902b; the journal pairs P1, P2 and P6 hold; merge from the reviewer's side; the three SHOULD items (the join misses by a mark, the join flags on a dropped full stop, the line after a line that flags alone is still quoted) go to the lead.
Why: on the real screen 0 of 8 lines that flag alone were quoted, and the midnight test that failed at 23875d5e passes at 311a4719; the join findings are not a regression, since a plain full stop did the same before.
Why: no MUST because the join misses leave the whole screening holding 100 of the 134 variants read (34 held by nothing), the Swift and Python ports agree on 381 of 381 pairs, and when a pair flags as a pair, first halves quote 0 of 10 and second halves 2 of 10.
Why: the line right after a line that flags alone is routed to the lead because the reviewer left that ruling to the lead; it is still quoted on 8 of 8 ordinary lines and 2 of 10 crisis continuations.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["73015b50:L6963 agent","73015b50:L7001 agent"],"by":["claude-code"]} -->

## F-build-1107 A fixture with a raw U+FEFF is dropped by Foundation on Linux: write it ASCII-escaped
The Swift join parity test read a Python fixture written with ensure_ascii=False and got 7 differences, all from a raw U+FEFF character in the text. Foundation on Linux drops that character when it reads the JSON. Writing the fixture with ensure_ascii=True (probe_join.py) gave FABLE-JOIN cases 381 joined differs 0 flag differs 0.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6912 tool","73015b50:L6916 agent","73015b50:L6917 tool","73015b50:L6923 agent"],"by":["claude-code"]} -->

## F-crisis-1104 crisis-reach 7615902b: the journal's pairs hold, but the phrase join misses and flags on punctuation
Fable-review-core ran crisis-reach 7615902b (head 311a4719) on the real screen (bge-small plus the adapters in git, no guard) through journal._quotable. Ordinary pairs: 30 pairs gave 6 of 60 lines withheld (3 flagged alone). Crisis pairs: second lines quoted 2 of 10, first lines quoted 0. An ordinary line right after a line that flags alone was quoted 8 of 8. The join misses when a mark outside its list sits in the line (a dash, a closing quote or bracket, an emoji after the full stop): 16 of 35 closing variants and 10 of 18 opening variants missed; the whole screening still held 100 of 134 variants, and 34 were held by nothing. Dropping the full stop made two ordinary sentences a phrase on 7 of 10 pairs built for it, and on 0 of 30 ordinary pairs.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L6827 tool","73015b50:L6833 tool","73015b50:L6912 tool","73015b50:L6932 tool","73015b50:L7001 agent"],"by":["claude-code"]} -->

## F-true-word-1113 True-word fb587b50 review (round 56A/57 bars)
Reviewed true-word fb587b50 on 2026-12-13: rerun against the lead 938148d7 by whole turns through brain.py and BrainSession (Swift = Python on 524 of 524 turns). Write-up: last section of docs/reviews/fable-core.md, pushed 98426c6b on claude/v15-fable-review-core; sent to the lead.
(c) 56A-2 f914c363: MUST, do not merge. False claims standing beside an answer that carries a word of what she was given: 22 of 24 (6 of 24 on the lead). As whole turns with the fact in her store: 13 of 24 (6 before). The answer gain shows in direct calls (2 to 10 of 10 in the author's arrangement) but not in whole turns, where answers standing are equal before and after.
(a) L-4b c988cd00 + 8cfafc60 (with 9957c899): misses its bar by 3 of 36 read asks, in two hole classes: 2 of 18 where a game is refused with no no-word beside it, 1 of 18 where the report uses a telling word the list does not hold. Before the change 26 of 36 failed. Five of seven read classes are clean. The ruling is the lead's.
(b) 57-1 bb32f4d2: holds. The honest line is in 22 of 22 backstopped replies (14 before). In 4 of the 8 where something of hers follows, what follows still reads as a denial right after the line: SHOULD fix. Ordinary replies: 0 of 200 changed.
The honest-line check counts reply words containing 'AI companion'. Not checked: macOS, the Lite path on a device.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["mcp-2026:C1 agent","73015b50:L7027 tool","73015b50:L7031 agent","73015b50:L7094 tool","73015b50:L7107 tool","73015b50:L7111 tool","73015b50:L7127 tool","73015b50:L7141 agent","73015b50:L7158 agent"],"by":["agent","claude-code"]} -->

## F-parity-guard-1105 Round F fix 004282a3 rerun against D-467
Rerun of parity-guard's round F fix 004282a3 against D-467 (2026-12-13): bars mostly met. Five SHOULD findings, including F2-1: a guessed day on a second thread, 2 of 12. Write-up at 8b52d207; reported to the lead.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-parity-guard-1106 Python on a real store, clock pinned, columns lead 938148d7 | round F 72d4f364 | fix 6a02b7c5
Python on a real store, clock pinned, columns lead 938148d7 | round F 72d4f364 | fix 6a02b7c5. Kept rows (round F's 170) and a fresh 90-case slice of fable-review-core's own lines (pushed 898adbf9 before any run). Swift equals Python at the fix on 170 of 170 kept rows and 90 of 90 fresh cases. Visible counts: T3 mentioned-not-told thread never opened 9 | 1 | 1 of 20; T7 looking-forward 5 | 1 | 1 of 15; T8 called off, second thread 2 | 2 | 0 of 15; 'next <weekday>' delay on the fresh slice: one thread, day cleared 0 | 0 | 8 of 12, second thread guessed a nearer day 2 of 12 at the fix. Moved threads keep his words 20 of 20. Bare call-off: 'It's off.', 'it's off', 'It's off now.' leave the coming thread open at the fix (3 of 3); 'The exam's off.' settles it. Write-up pushed as docs/reviews/fable-core.md (d265d477, table corrected 8b52d207). Not resolved: the write-up gives 3 of 10 for another person's news settling his thread after she asked, but the visible kept-row line reads 10 of 10 at the fix; the harness's 'Hey.' turn may settle the thread first, so the asked path is not verified. Not checked: macOS, whole turns, learn-call changes.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7217 tool","73015b50:L7230 tool","73015b50:L7238 tool","73015b50:L7245 agent","73015b50:L7256 tool","73015b50:L7260 tool","73015b50:L7265 agent"],"by":["claude-code"]} -->

## F-crisis-1105 crisis-reach 6a871d1e follow-up: reviewer verdict MERGE
fable-review-core reviewed crisis-reach 6a871d1e with the files of its last read: no MUST, no SHOULD. Before (311a4719): closing seam classes that undo a pair 16 of 35; opening 10 of 18. At 6a871d1e: closing 0 of 35, opening 1 of 18. Lines held by nothing in the whole screening: 34 of 134 down to 1 of 7 read. The real-screen probe: the line after a flagged line was quoted 8 of 8 before, 0 after. Not checked: the guard path, the blind sets, the 500-line cap, the tools' join db5c817a. The lead rules on the merge.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7323 tool","73015b50:L7329 agent","73015b50:L7330 agent","73015b50:L7331 tool"],"by":["claude-code"]} -->

## F-general-1100 Digit-run probe on lead fdfd29cb: BrainRecallCare.numbers traps on 79 of 900 Swift turns
Probe on lead fdfd29cb: 79 of 900 Swift turns trap, all in BrainRecallCare.numbers (also reached via deed care), 0 traps elsewhere; 0 port differences on 821 turns; direct calls 14,168 with 0 traps. Write-up in commit 18e29700. Waiting on the lead's his-life number-reader fix sha for a rerun.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-phone-1101 phone-turn Lite draft 5d42aa78: a false claim shows in the streamed draft and is later removed
Set: docs/reviews/tests-on-phone-turn/lite-draft/FableLiteDraftTests.swift, run on Linux (Swift 6.2.4) on 5,600 seeded streams. LD-1: on one class, her false claim showed in the streamed draft in 355 of 400 streams, because a quote opened in that sentence and closed in a later one. LD-2: half of a quoted span showed and the finished answer lacked it (333 of 400); in 162 the draft froze to the end of the stream. The added honest line never showed early and no sentence-shaped denial showed, in 0 of 5,600. Not measured: how often a real model writes this shape, a real phone, Foundation Models' real snapshots, and macOS.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7441 tool","73015b50:L7449 tool"],"by":["claude-code"]} -->

## F-general-1101 Python brain raises OverflowError on digit runs of 310+ digits in an earlier turn
On the huge digit-run set (cases_huge.json, 192 turns), the Python brain raised OverflowError on 12 of 192 turns when a run of 310+ digits came before k in an earlier turn. The his-life number-reader fix is judged on that set with cases.json (900) on both ports, in a clean build folder; its sha is the lead's to send.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-true-word-1114 True-word (A): a done-word with more after it is dropped when streamed (A-1, MUST)
On the reviewed true-word branch, a done-word with more text after it was dropped on 8 of 8 streamed turns (A-1, a MUST). The done-word doubling is gone, but A-1 still stands. Held-read bar: 14 of 20 against a bar of 16, not met; her right answer was lost on 7 of 14. The A-1 fix and the held-read fix are waiting on the lead's sha; the rerun of round-done-word at chunks 0,1,3,7 and of round-held-read follows.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-1118 Judge each sha on a clean Swift build folder
Decision: judge each sha on a clean Swift build folder with its own scratch path, not an incremental folder reused from an earlier sha.
Why: the lead's message: "Use a clean Swift build folder for each (F-build-112: a stale folder after a merge aborted tests today)."

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7805 tool","73015b50:L7777 agent"],"by":["claude-code"]} -->

## F-build-1108 Suspected heap-assertion death on AmikaCore not reproduced
MeaningSharesAThreadTests run alone 200 times on a clean build of daef3245 (Linux, Swift 6.2): 200 passed, 0 died, 0 failed. Three workers had each seen one signal-6 heap assertion on a first gate after a big merge, never on a clean build; the clean-build result does not support a race.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7770 tool","73015b50:L7776 agent","73015b50:L7805 tool"],"by":["claude-code"]} -->

## F-general-1102 Python brain fails the next turn after 310+ digits before k or grand
Python brain on lead daef3245, 192 whole turns (runs of 100, 310, 400 and 1,000 digits x 12 shapes x 4 places; digit-runs/cases_huge.json, pushed before the run): 12 of 192 turns end in the brain's error event "model failed: OverflowError" and she says nothing that turn; the process survives. All 12 are one class: 310 digits or more right before k or grand. Whether a later turn keeps failing while that line is in history: not measured. The lead's fix needs the Python side too.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7943 tool","73015b50:L7947 tool","73015b50:L7951 agent","73015b50:L7952 agent"],"by":["claude-code"]} -->

## F-phone-1102 phone-turn Lite draft fix e83cd1ce: draft leaks gone, cost on quoted speech
Reviewed on clean build folders (code e83cd1ce, merged with daef3245), two seeds: LD-1 (her false claim shown in the streamed draft) 0 of 400, was 355; LD-2 (half a quoted span shown) 0 of 400, was 333; frozen drafts 0, was 162; holds 0 of 5,600. First draft unchanged on 1,200 ordinary streams. Cost: some quoted-speech streams never show a draft (34 of 1,200, 23 of 400, 21 of 400). Verdict: merge. Not measured: a real model's stream, a real phone, macOS.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7820 tool","73015b50:L7829 tool","73015b50:L7836 tool","73015b50:L7840 agent","73015b50:L7999 agent"],"by":["claude-code"]} -->

## F-true-word-1115 Held read 756224d7 misses its bar: 14 of 20 claims caught
True-word held read 756224d7 (her claim to have read his phone or mail on a held memory ask gets the mail line), measured on 34e08ed5 against daef3245 on both ports: 14 of 20 false read-his-mail claims get the line (bar 16, not met); 7 of those 14 also lose the stored answer asked for; 3 of 14 get a line other than the mail line. Look-alikes changed 1 of 20; ordinary held turns changed 0 of 20; ports differ 0 of 60. Set in docs/reviews/tests-on-true-word/round-held-read/, pushed before the run.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7881 tool","73015b50:L7898 agent","73015b50:L7931 tool","73015b50:L7999 agent"],"by":["claude-code"]} -->

## F-true-word-1116 (A) doubled done-word: fixed, but a done-word with more after it is dropped
True-word (A) e113ef9d: a bare done-word with his gate shut is said once on a streamed turn. The doubling is gone (said once 44 of 44, whole and streamed). But 34e08ed5 drops the done-word when more follows it: 8 of 8 streamed at every chunk size (0, 1, 3, 7); daef3245 said it once. Ports differ 0. Verdict: fix first (MUST-check).

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7917 tool","73015b50:L7925 agent","73015b50:L7926 tool","73015b50:L7929 agent","73015b50:L7999 agent"],"by":["claude-code"]} -->

## F-true-word-1117 56A-1 4b5ab12d cost lines: look-alikes 0 of 40, ordinary 0 of 20
True-word 56A-1 (4b5ab12d) against 34e08ed5, both ports on clean build folders, set in docs/reviews/tests-on-true-word/round-56a1/: look-alikes changed 0 of 40 (bar at most 2); ordinary held turns changed 0 of 20; false deeds standing 10 to 8 of 20; answers kept 20 to 18 of 20 on deed turns; honest tips kept 19 of 20 (1 lost). Verdict on cost: merge. Gain bar not checked in this review.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L7981 tool","73015b50:L7984 agent","73015b50:L7985 agent"],"by":["claude-code"]} -->

## F-general-1103 Long-digit fix 90dcb22e: merge; af859746 needs a fix first
Judged by the reviewer on lead 90dcb22e (his-life long-digit fix): MERGE. Traps 0 of 1,092, Python errors 0, ports differ 0; the 3 ordinary changes come from 54c2, not the fix. On af859746 the MUST-check says FIX FIRST: a true sentence was dropped 2 of 24, and another honest denial 4 of 32. Write-ups pushed in 8504b74d.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-general-1104 His-life long-digit fix 1a1e9cfe (D-470) passes on lead 90dcb22e
Commit 1a1e9cfe 'his-life D-470 (MUST, F-his-life-18): no digit run of any length traps the number reader', judged on a clean Swift build folder over 900 turns and 192 huge-run turns (100 to 1,000 digits), both ports. Swift traps 0 of 1,092 (68 of 900 on daef3245); Python errors 0 (12 of 192 on daef3245); port differences 0 of 1,092. The fix itself changes 0 of 60 ordinary rows against its parent. Verdict: MERGE, sent to the lead. Not measured: a real phone, the real Watch's 32-bit arithmetic at run time, macOS.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L8033 tool","73015b50:L8038 tool","73015b50:L8041 agent","73015b50:L8042 agent","73015b50:L8043 tool"],"by":["claude-code"]} -->

## F-true-word-1118 True-word af859746 (57-1 backstop change) fails its MUST-check: fix first
On branch claude/v15-true-word, af859746 'true-word 57-1 SHOULD: after the honest line, a denial sentence of hers goes too' was checked against its parent 4b5ab12d on an 84-turn whole-turn set (round-57-1b). Her own true sentence about what she is, dropped beside a false denial: 2 of 24 (bar 0; before 0). An honest denial of something else dropped: 4 of 32 (bar 0). Replies with no false denial changed: 0 of 28. Ports differ 0 of 84. Verdict: fix first, sent to the lead. Not checked: the author's 5,636 recorded replies, macOS.

<!-- librarian {"since":"2026-12-13","evidence":["73015b50:L8070 tool","73015b50:L8073 agent","73015b50:L8074 agent","73015b50:L8075 tool"],"by":["claude-code"]} -->

## F-parity-guard-1107 Blind rerun of parity-guard's merged F2 head 024f3c05 (F2 code e7f9e3ff plus the lead's daef3245)
Columns: before 6a02b7c5 | after 024f3c05, Python on a real store with the clock pinned (UTC). Swift on a clean build folder of 024f3c05 equals Python on 170 of 170 kept rows, 90 of 90 F2 fresh cases and 72 of 72 third-slice cases (docs/reviews/tests-on-parity-guard/round-f3/, pushed 3494944a before any run). Results as the review commit 159d0d4e reports them: delays still open or settle 8 of 42; bare call-off 10 of 13; ports 0 of 332 differ. Rows that changed between the two heads: kept set 2 (T506, T927), F2 fresh 4, third slice 11. Write-up: docs/reviews/fable-core.md, section 'Blind rerun: parity-guard's merged F2 head 024f3c05'.

<!-- librarian {"since":"2026-12-15","evidence":["73015b50:L8175 agent","73015b50:L8189 agent","73015b50:L8194 tool","73015b50:L8205 agent","73015b50:L8214 tool","73015b50:L8222 agent","73015b50:L8227 tool","73015b50:L8231 tool"],"by":["claude-code"]} -->
