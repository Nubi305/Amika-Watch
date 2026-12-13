---
title: Notes from branch claude/v15-memory-see
type: branch-notes
branch: claude/v15-memory-see
---
# Notes from branch `claude/v15-memory-see`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2300 memory-see: Forget deletes the turns it came from and every row holding its words; Undo holds them 10 s in memory
Decision: Forget (the screen, or a spoken "Forget that") deletes the fact, its history and thread, the turns it came from, every row holding its words, and any learn call still waiting on those turns. Undo holds the removed rows in memory for 10 seconds.
Why: the gap check found that "Forget that" removed the thread and fact but left the words in `turns`, which recall's earlier-conversation lines read.
Rejected: not stated.
Why the write-ahead log is folded into the database file and emptied after a Forget: the Forget test checks that the words are absent as bytes from the database file, `-wal` and `-shm`.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L100 agent","4bb13d23:L174 agent","4bb13d23:L555 agent"],"by":["claude-code"]} -->

## D-2301 memory-see: every Forget reaches one listener (MemoryStore.onForgot): Chat, her session history, the waiting copies
Decision: MemoryStore.onForgot is the one listener. PhoneForget.swift handles Chat on screen and its file, her session history, the learn queue, the Mac outbox, Lite history and cached core facts.
Why: the lead asked for every place the person's words rest; the inventory found Chat's cache file and her in-RAM session history could bring forgotten words back.
Rejected: not stated.
Why Lite history is cleared on Forget: it is kept in UserDefaults, which goes into backups, and it can be reached with small additions.
Why the Watch's copies are not cleared yet: reaching them needs a new iPhone-to-Watch message.
Why the Mac's copy is not cleared yet: it waits on parity-guard's Python twin.
Why notifications that carry words are not cleared yet: for speaks-first's booked lines there is only a marked hook and a skipped test until they name their call.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L714 agent","4bb13d23:L806 subagent","4bb13d23:L991 agent","4bb13d23:L1100 agent","4bb13d23:L990 agent"],"by":["claude-code"]} -->

## D-2302 memory-see: Forget reaches other turns and facts only by distinctive words or sentences
Decision: a Forget reaches another turn or fact only by a distinctive sentence of the fact, or its distinctive words (two of them, or the one when the fact has one word). A distinctive word is 5 or more letters, all letters, not in MemoryStore.commonWords. Short or common values such as 'tea', '38' or 'the house' reach no other turn.
Why: the lead's rule (lead message, L582; the agent's status at L1077).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L582 agent","4bb13d23:L1014 agent","4bb13d23:L1043 agent","4bb13d23:L1077 agent"],"by":["claude-code"]} -->

## F-build-2300 A key path to a main-actor property fails in the iPhone UI tests on the macOS compile
Tried: a key path (backslash-dot 'label') mapped over the query's allElementsBoundByIndex in AmikaPhoneUITests/MemoryUITests.swift line 173. Compile 47700383163 failed with: cannot form key path to main actor-isolated property 'label'. Worked: a closure, map { $0.label }.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L1026 tool","4bb13d23:L1032 tool","4bb13d23:L1034 agent","4bb13d23:L1092 agent"],"by":["claude-code"]} -->

## F-memory-2300 The memory parity replay fails once Forget deletes transcript rows
Tried: running MemoryParityTests with the new Forget (the transcript delete on). It failed with: Expectation failed: (tally.mismatches.count → 68) == 0 at MemoryParityTests.swift:387. Worked: store.forgetsTranscript = false in the replay only, until parity-guard's Python twin of Forget lands (docs/KNOWN_ISSUES.md).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L288 tool","4bb13d23:L298 agent","4bb13d23:L302 tool"],"by":["claude-code"]} -->

## F-tools-2300 Lead branch fetch: origin/claude/epic-brown-wgr4lg is not in the local refs until fetched
check_all's output showed: fatal: bad revision 'origin/claude/epic-brown-wgr4lg'. Worked: git fetch -q origin claude/epic-brown-wgr4lg, then git merge --no-edit FETCH_HEAD. The merge was refused until memory/.records.jsonl was committed, because it was modified.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L1081 tool","4bb13d23:L1109 agent","4bb13d23:L1113 tool","4bb13d23:L1115 agent"],"by":["claude-code"]} -->

## D-2303 Forget takes only the lines that say the fact
Decision: a line goes with a forgotten fact only when it says the fact: at least two of the fact's content words, one of them distinctive (ForgetNeedles, Sources/AmikaCore/MemoryStoreForget.swift). A line that only names the same thing stays. Another fact goes only when every one of its sources is a turn going now and its words say the fact.
Why: the lead's freeze bars (memory-see, 21:45): lines that say the fact go at least 27 of 30; lines that only name the thing go at most 2 of 30. Measured on 30 invented cases: 30 of 30 and 0 of 30.
Rejected: not stated.
Why the other-fact rule: the check showed 15 of 15 refiled copies stayed after Forget, so another fact now also goes when every one of its sources is a turn this Forget removes and its words say the fact.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L1428 agent","4bb13d23:L1432 agent","4bb13d23:L1462 agent","4bb13d23:L1716 tool","4bb13d23:L1720 agent","4bb13d23:L1734 tool","4bb13d23:L1980 agent","4bb13d23:L1715 agent","4bb13d23:L1719 agent"],"by":["claude-code"]} -->

## D-2304 Forget confirm is a sheet that shows what the tap removes; the tap re-checks it
Decision: the Forget confirm is a sheet that lists every line, fact and booking the tap removes. The plan comes from forgetPlan, which runs the Forget and rolls it back, replacing the confirmationDialog. The tap calls MemoryStore.forget(key:shown:), which removes only when the plan equals the one shown; otherwise nothing goes and the sheet returns with the new plan. Forget never cancels a booking (D-434).
Why: the lead's rule that nothing is removed that the person was not shown; a learn call, a second Forget or Delete All between sheet and tap changed what would go.
Rejected: confirmationDialog (replaced).
Why forgetPlan runs the Forget and rolls it back: so the sheet can't show something other than what the tap removes.
Why the tap works the plan out again under the lock: the store's lock is recursive, so the tap can recompute the plan and forget in one locked step.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L1443 agent","4bb13d23:L1616 agent","4bb13d23:L1890 agent","4bb13d23:L1920 agent","4bb13d23:L1927 agent","4bb13d23:L1889 agent"],"by":["claude-code"]} -->

## D-2305 Fix re-keys the fact under the key its new words give (F4)
Decision: when the person fixes a fact, it is filed under the key its new words give (MemoryStore.fixedKey), so saying the fixed sentence again keeps one fact. Fixed keys (home, birthday, work, a person) stay as they were.
Why: the blind review's finding 4: saying the fixed sentence again filed a second fact.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L1337 agent","4bb13d23:L1372 agent","4bb13d23:L1387 agent","4bb13d23:L1616 agent"],"by":["claude-code"]} -->

## D-2306 No follow-up thread after a crisis-flagged turn
Decision: MemoryStore.lowLately reads flaggedLately first, so the morning follow-up thread is held back when the crisis screen flagged a turn in the last 24 h. With no flagged turn the result is unchanged, so the memory vectors do not change.
Why: the lead's ruling from crisis-reach (memory-see message to the lead, L1762).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L1686 agent","4bb13d23:L1696 agent","4bb13d23:L1701 agent","4bb13d23:L1762 agent"],"by":["claude-code"]} -->

## D-2307 Chat drops tagged lines by turn id; untagged lines keep the word match
Decision: a Chat line that carries a turn id goes when its turn was forgotten, or when it says the fact. Lines with no turn id (older caches, Demo, the Watch hand-off, the wake path) keep the 10 s / 1 h word match, which is not measured on a device.
Why: the lead decided that Chat's cache carries each line's turn id (phone-turn's CachedChatLine.turnId); the word match stays only for lines without one.
Rejected: word match only (replaced for tagged lines).
Why the word match was built first: phone-turn's turn-id field was not on my tree, and the lead said not to merge phone-turn's branch directly, so the switch to turn ids waited until the lead routed the field (merged in 886ddee, switched in fe54d8b).
Rejected: word match only, because it dropped another turn's "Mm." said 5 s later; the new test checks that case and that line now stays.
Corrected 2026-12-12 by the self-check (L1783, L2054, L2103); it said: "Decision: a Chat line that carries a turn id goes when its turn was forgotten, or when it says the fact. Lines with no turn id (older caches, Demo, the Watch hand-off, the wake path) keep the 10 s / 1 h word match, which is not measured on…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L1783 agent","4bb13d23:L2077 agent","4bb13d23:L2088 agent","4bb13d23:L2103 agent","4bb13d23:L2054 agent"],"by":["claude-code"]} -->

## F-ci-2300 Compile on be9dd5a: core-mac failed on the names-list tests under swift test on a Mac
Compile 47720239677 on be9dd5a: apple success; core-mac failed with all 64 issues in parity-guard's round 18 names-list tests (MemoryRound18Tests, the brain memory parity whatHeSaysIsFiled). The names list was not found under swift test on a Mac. The lead's 426af8f fixes it.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2064 tool","4bb13d23:L2066 tool","4bb13d23:L2073 tool","4bb13d23:L2101 agent"],"by":["claude-code"]} -->

## F-ci-2301 KeepMemory audit timed out on the apple probe in Compile 47726361573
Compile 47726361573 on fe54d8b: core-mac success, apple BUILD SUCCEEDED. The apple probe ran KeepMemoryUITests and testBothSheetsPassTheAuditAtTheDefaultSize failed with 'Audit failed to complete in time' (job exit code 65). The audit reported no accessibility issue. Cause not confirmed; read as a runner timeout.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2136 tool","4bb13d23:L2139 agent","4bb13d23:L2159 agent"],"by":["claude-code"]} -->

## D-2308 Forget and Fix: the sheet lists two headings, and the person decides the second
Decision: the Forget and Fix sheets show "These say it" (exact matches, ticked: they go) and "These might say it too" (close entries, unticked: they stay unless the person ticks them). Anything unticked is never touched. The sheet says she may still hold the value in other words, and that saying "forget that" again removes that too.
Why: the reviewer's rerun on 9767df0 found 15 of 30 facts still stating the forgotten value, 7 of them never shown on the sheet (memory-see's report to the lead, L2967). Plan approved by the lead at L3032.
Rejected: not stated.
Rejected: adding more terms to the match, because on the own stores the miss count was 0, so adding terms would not reach the reviewer's failures on the fresh stores.
Why the close-match cut-off is set where it is: it was set so nothing that states the value is missed on the own stores, aiming for at most 2 unrelated entries listed per store.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L2946 agent","4bb13d23:L2967 agent","4bb13d23:L3032 agent"],"by":["claude-code"]} -->

## D-2309 Memory matching: the second heading uses a lexical score with no model
Decision: the "might say it" heading is a word-overlap score worked out within each store, with no model. Rejected: NLEmbedding (the iOS sentence embedding) on the phone, which cannot be tested on this Linux PC.
Why: the phone's store holds no vectors (facts.vec is written NULL), so there is nothing to compare by meaning. The lead approved the lexical score at L3032.
Rejected: using the memory's own stored vectors for the "near" score, because the phone's store holds none; that column is always written empty.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L2946 agent","4bb13d23:L2930 tool","4bb13d23:L3032 agent"],"by":["claude-code"]} -->

## D-2310 One form for written values, shared by the Swift and Python code
One form for written values, shared by the Swift and Python code
Decision: numbers, clock times, dates, units and money are normalised to one form before Forget or Fix compares a fact with other lines. The Swift version is AmikaCore/Sources/AmikaCore/MemoryForms.swift; the Python version is amika-brain/amika_brain/forms.py. Both must give the same output on AmikaCore/Tests/AmikaCoreTests/Fixtures/forms/forms.json (275 rows; Swift and Python agree on every row). Round 4 added: digits said one by one ('3 8 1 7'), phone-style groups, 'half a million' and 'two and a half million', 'half a dozen', money in parts ('5 dollars 50', '3 euros and 75 cents'), cents and pence ('50p'). amika_brain/forms.py is a new file, written by memory-see, because memory.py cannot be edited from this session.
Why: the reviewer's rerun showed values written in other forms still survived Forget (L2967). The lead chose memory-see to write forms.py (L3032).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L2946 agent","4bb13d23:L3032 agent","4bb13d23:L3049 agent","4bb13d23:L3070 agent","4bb13d23:L4699 agent","4bb13d23:L4700 tool","4bb13d23:L4715 tool","4bb13d23:L4669 tool"],"by":["claude-code"]} -->

## F-ci-2302 A green ci.yml run can have its Apple jobs skipped
Run 47755550927 on 9767df0 finished success, but its apple and apple-watch jobs were skipped; only the Linux jobs and phone-memory ran. The UI tests (the Fix sheet, the Forget sheet, the She learned card and their audits) were therefore not run on 9767df0. Check the job list, not only the run's conclusion.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2956 agent","4bb13d23:L2960 tool","4bb13d23:L2964 agent"],"by":["claude-code"]} -->

## F-ci-2303 A push to a claude branch starts compile.yml itself; a dispatch on the same sha is cancelled
Pushing 9767df0 to claude/v15-memory-see started Compile 47755550858 by itself. A workflow_dispatch of compile.yml on the same sha started 47755548684, which was cancelled by the workflow's own concurrency rule. So a push is enough for one Compile run; do not dispatch a second.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2839 agent","4bb13d23:L2840 tool","4bb13d23:L2844 tool","4bb13d23:L2847 tool"],"by":["claude-code"]} -->

## F-memory-2301 The phone's memory store writes no vectors
facts.vec is written NULL on every insert and update (MemoryStore.swift:644, 1038, 1146). Recall by meaning is not ported to the phone (MemoryStore.swift:5 says so). So any closeness score on the phone must come from words, not vectors.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2930 tool","4bb13d23:L2946 agent"],"by":["claude-code"]} -->

## F-memory-2302 Memory-see round 2 bars on 30 made-up stores did not match the reviewer's stores
The round 2 Forget and Fix bars (SameValueBarsTests, 30 made-up stores) passed on memory-see's own stores: 0 of 30 still stating the value. Fable-review-core's rerun on 9767df0 still found 15 of 30 stating it, and 7 of those were never on the sheet. Round 3 adds the form normaliser and the two-heading sheet for this reason.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2611 agent","4bb13d23:L2967 agent"],"by":["claude-code"]} -->

## F-memory-2303 Forget timing on Linux: 15.8 s at 5,998 rows before the memo
`AMIKA_FORGET_TIMING=1` with ForgetTimingTests (swift test, Linux): at 5,998 rows the Forget sheet took 15818 ms and the tap 18711 ms. After a per-call memo and cheap prechecks in MemoryForms.swift: sheet 4402 ms, tap 4334 ms at the same size. Bars at 200, 2k and 10k rows are not yet all measured.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3259 tool","4bb13d23:L3325 tool"],"by":["claude-code"]} -->

## F-memory-2304 The She learned card test failed on CI with no card in Chat
UI run 47731640158 (fe54d8b): testLearnedCardShowsBothAndForgetLeavesOne and the card-with-crisis test failed; no She learned card appeared in Chat. The same seed run in AmikaCore produces both facts on the card, so the cause is on the app side and is not yet found. The round 2 report that these card tests passed was wrong, and it was corrected to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2694 tool","4bb13d23:L2733 tool","4bb13d23:L2735 agent","4bb13d23:L2781 agent"],"by":["claude-code"]} -->

## F-tests-2300 The repo check bans key paths on UI elements in UI tests
check_all's scripts pytest fails on `.map(\.label)` in a UI test: AssertionError: MemoryUITests.swift: ['(\\.label)']; use a closure such as map { $0.label } (.github/scripts/test_art_proof.py:173). Use `.map { $0.label }` instead.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2808 tool","4bb13d23:L2811 agent"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## F-ci-2304 compile_probe.py reads probe lines in docs/compile/REQUEST.md
A line in docs/compile/REQUEST.md that ends with 'probe: AmikaPhoneUITests/Class/testMethod ...' is read by .github/scripts/compile_probe.py, which prints one -only-testing:AmikaPhoneUITests/Class/testMethod argument per named test. Running `python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md` checked the memory-see round 3 line: rc=0 with six -only-testing arguments.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3613 agent","4bb13d23:L3625 agent","4bb13d23:L3626 tool"],"by":["claude-code"]} -->

## F-build-2301 AmikaCore swift test on the memory-see tree merged with e57f47fa: 2871 tests in 527 suites pass
On this Linux PC, AmikaCore `swift test` on claude/v15-memory-see after merging the lead's e57f47fa passed: 2871 tests in 527 suites, in 127.118 seconds. Run it with `export PATH=/opt/swift/usr/bin:$PATH` and read its output file from a background run (the foreground run is moved to background after 120 s).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3764 tool","4bb13d23:L3774 tool"],"by":["claude-code"]} -->

## F-memory-2305 memory-see round 3 pushed at d4803660 on e57f47fa; gate exit 0; one Compile dispatched
memory-see round 3 pushed at d4803660 on base e57f47fa: MemoryForms + forms.py (234-row shared fixture), two-heading Forget/Fix sheets with ticks, nearest 12 + Show N more, Removed N., other-words sentence on sheets and screen. Gate exit 0 (Swift 2871 tests in 527 suites, amika-brain 3702, vectors same). Dev bars all met. ONE Compile 49017989965 dispatched; the lead got the report, the PRIVACY line, and a note that the card veto seam is planned after merge.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2311 Memory-see round 4 (D-450): heading 2 scores by attribute, not value
Decision: heading 2 scores each later line by attribute: anchor content stems minus value tokens, plus the person field, IDF overlap, top 8 plus Show N more, and a floor. Items 1-6: closed value forms for heading 1; typo, short name and converted unit go to heading 2 only; heading 1 matches exact whole tokens; lines like facts; Fix works the same way; the plan is built off the main actor so the sheet appears within 100 ms at 2,000 rows, and a tap uses the plan that was shown. Round 4 bars on the fourth fresh set: removed-not-shown 0; undo 30 of 30; unlisted at most 3 of 30; all-ticked leaves the value at most 2 of 30; Fix all-ticked at most 3 of 20; heading 1 wrong rows 0; heading 2 unrelated before Show more median at most 5, max 8. The default tap's count is tracked by class, not gated (see the decision on the default-tap bar). Then stranger #2 is reported on those only; gate, ONE sha, ONE Compile.
Why: Lead, 2026-12-12 20:11 (D-450): the reviewer's third set on d4803660 fails MS-1 and MS-2 (unlisted 23 of 30, all-ticked still states the value 19 of 30, Fix 15 of 20).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["mcp-2026:C1 agent","4bb13d23:L3880 tool","4bb13d23:L3899 agent"],"by":["agent","claude-code"]} -->

## F-memory-2306 memory-see round 3 (d4803660) not merged: the reviewer's third set fails
Reviewer's third set on d4803660 fails MS-1 and MS-2: unlisted 23 of 30 (MS-1), all-ticked still states the value 19 of 30 (MS-2), Fix 15 of 20. Not merged. The lead's reading: heading 2 must score by attribute, not by value.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2312 Blind stranger sets: a subagent that sees no code writes them; StrangerSetTests reads them from a file outside the repo
Decision: the stranger stores are written by a subagent that is given neither the code nor the reviewer's classes. AmikaCore/Tests/AmikaCoreTests/StrangerSetTests.swift loads a stranger's stores from the JSON file that AMIKA_STRANGER names. It is gated by that variable, so it does not run in CI, and the set is never committed.
Why: the lead's round 4 task: the writer 'sees neither my code nor the reviewer's classes'.
Rejected: tuning on this set before reporting it ('Do not tune-and-report on this set.').

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3897 agent","4bb13d23:L3906 agent","4bb13d23:L3950 agent"],"by":["claude-code"]} -->

## D-2313 Default tap's count is tracked by class, not gated; the default-tap bar of 6 is withdrawn
Decision: the lead withdrew the earlier default-tap bar of 6. The count is tracked by class and stated by class, not gated.
Why: lead: 'reaching it would mean ticking near matches by default, and removing a memory the person did not mean is worse than leaving one the sheet showed (D-422).'

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3880 tool"],"by":["claude-code"]} -->

## F-tools-2301 git merge is refused while memory/.records.jsonl is modified; commit memory/ first
Running `git merge --no-edit 0803f6c3` on claude/v15-memory-see failed with 'error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl' (and 'Aborting'), because the notes file was modified. What worked: commit memory/ first (git add memory/, then commit with [skip ci]); the merge then completed with no conflicts.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L3921 tool","4bb13d23:L3925 tool","4bb13d23:L3928 agent","4bb13d23:L3929 tool"],"by":["claude-code"]} -->

## F-memory-2307 Memory-see round 3 (d4803660) on stranger #1 and the attribute prototype for heading 2
On stranger #1 (scratchpad stranger1.json), d4803660: unlisted 15 of 20, heading-1 wrong rows 5, all-ticked still leaves the value in 15. A prototype of heading 2 scored by attribute (MemoryStoreNear / ForgetNeedles.attributeOverlap) gave unlisted 11, wrong 5, unrelated offered max 7. Not tuned on this set; reported to the lead.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tools-2302 Subagent result file: the assistant text is not where the code looked; walking the JSON finds the stores
Reading a helper's output file (tasks/<id>.output) by taking the last assistant text that starts with '[' gave `TypeError: the JSON object must be str, bytes or bytearray, not NoneType`: no text matched. Walking every JSON string in the file for one that starts with `[{"id":1` recovered the 20 stores (print(len(found)) (unverified) gave 20). Use that method for helper outputs of this shape.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4001 agent","4bb13d23:L4002 tool","4bb13d23:L4007 agent","4bb13d23:L4008 tool"],"by":["claude-code"]} -->

## D-2314 Heading 2 scoring goes behind one seam protocol in MemoryStoreNear.swift
Decision: heading 2 is produced by one seam call (protocol MemoryNearRanking, in AmikaCore/Sources/AmikaCore/MemoryStoreNear.swift) that returns the rows near the text, with closeness, at most N. WordNear, the memory's own terms with no model, is the only implementation today; MemoryStore.nearRanker holds it. A ranker by meaning (phone-meaning's MeaningRank) drops in without touching the sheet.
Why: the lead's plan change for round 4: MeaningRank found all 80 reworded rows in the nearest 8, against 53 of 80 for word matching, so word rules stop being stretched. 'Rows stating the value left off the sheet' is reported, not gated, until a ranker is in.
Rejected: not stated.
Unsure (self-check): The note says MemoryStore.nearRanker holds WordNear, but the transcript's declaration comment says the property is nil by default and nil means the memory's own terms (WordNear) are used. The transcript: "nil, the memory's own terms (WordNear). Set once, before use." (L4274).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["mcp-2026:C1 agent","4bb13d23:L4118 agent","4bb13d23:L4266 agent","4bb13d23:L4274 agent"],"by":["agent","claude-code"]} -->

## F-memory-2308 Heading 1 exact match on stranger #1: heading-1 wrong rows 5 to 2
ForgetNeedles exact, otherName and Group.value make heading 1 match exact whole tokens. On stranger #1 (the d4803660 set), heading-1 wrong rows went from 5 to 2; the older bars still pass. Not tuned further on that set. a2e9b759 was pushed earlier and passed the full suite (2876 tests).

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-tests-2301 testLearnedCardAccessibilityAudit (MemoryUITests) is red
The learned-card accessibility audit test is red on the memory-see tree. The planned fix is to let the card settle before the audit runs; the card audit was not yet re-run after the fix.

<!-- librarian {"since":"2026-12-12","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2315 Round 4 heading 1 is exact: every value term held, no name inside a longer name, and some of the fact's subject held
Decision: heading 1 (exact) shows a line only when it holds every value term of the fact (numbers, times, days), and no name of the fact stands inside a longer name. A line must also hold some of what the fact says its subject is (a fallback), so a line that states the fact in other words still shows. Code: ForgetNeedles exact, otherName and Group.value in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift.
Why: the lead's round 4 bar is heading-1 wrong rows 0. Stranger set #1 heading-1 wrong rows went from 5 to 2. The first stricter version (every term, no subject fallback) removed 0 of 30 stating lines and failed the older freeze bars, so the subject fallback was added and the older bars pass again.
Rejected: further tuning on stranger set #1 (not done; the set is a check, not the target).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4082 tool","4bb13d23:L4191 tool","4bb13d23:L4200 agent","4bb13d23:L4211 agent","4bb13d23:L4216 tool","4bb13d23:L4245 tool","4bb13d23:L4251 agent"],"by":["claude-code"]} -->

## D-2316 A Forget or Fix tap acts only on the plan the sheet showed; plans and taps run off the main actor
Decision: a Forget or Fix tap acts only when the store's fingerprint (MemoryStore.fingerprint, which includes the ForgetListeners epoch) matches the plan the sheet showed; the plan is not worked out again when nothing changed. Plans and taps run off the main actor through MemoryPlanLoad (in AmikaCore/Sources/AmikaCore/MemoryStoreNear.swift): the sheet opens at once with a progress row and fills when the plan is ready.
Why: the lead's round 4 bars: plan and tap off the main actor, with the time at 2,002 rows reported; the earlier freeze was 1.2 s plus 1.4 s at 2,002 rows.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4082 tool","4bb13d23:L4299 agent","4bb13d23:L4304 agent","4bb13d23:L4316 agent","4bb13d23:L4323 agent","4bb13d23:L4335 agent"],"by":["claude-code"]} -->

## F-ci-2305 Probe runs stop xcodebuild at 31 minutes; named tests that have not started never run
A probe shell line (sleep 1860, then pkill -INT -x xcodebuild) stopped xcodebuild at 31 minutes with SIGINT on Compile 49017989965. The probe log then printed 'named but never started' for AmikaPhoneUITests/MemoryUITests/testMemoryAccessibilityAudit, and a test that had started (testLearnedCardShowsBothAndForgetLeavesOne) got no passed or failed line. Read the apple job log with gh api jobs logs and grep for 'Test Case' lines.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4102 agent","4bb13d23:L4107 tool"],"by":["claude-code"]} -->

## D-2317 Closed word lists: UK/US spellings and one-meaning abbreviations are one term; two-meaning abbreviations only reach the
Decision: in Forget and Fix (Swift only), a UK and US spelling of one word (grey/gray, colour/color, tue/tuesday, thur/thursday, govt/govern-style pairs in the closed table) is one term, and a one-meaning abbreviation is that word. A two-meaning abbreviation ('Dr', 'St') is never a term of its own: its meanings are readings used only under the second heading, which is never ticked by default. Tables: MemoryForms.spellings and MemoryForms.twoMeanings in AmikaCore/Sources/AmikaCore/MemoryForms.swift, read at word level in computeTerms; tests in AmikaCore/Tests/AmikaCoreTests/WordFormsTests.swift.
Why: not stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4735 tool","4bb13d23:L4745 agent","4bb13d23:L4819 tool"],"by":["claude-code"]} -->

## F-build-2302 A static let that calls a function reading the same static let deadlocks the test run
Tried: static let twoMeaningReadings: [String: [String]] = MemoryForms.twoMeanings.mapValues { meanings in meanings.compactMap { computeTerms($0).first?.term } } in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift. computeTerms reads twoMeaningReadings, so the first use never returns. swift test --filter WordForms did not finish within the 120 s limit and was moved to the background (ID b3rcfjwgr) with no output; the process had to be killed. Worked: the initializer reads MemoryForms.twoMeanings directly through a helper that does not call computeTerms; the WordForms tests then pass (3 tests in 1 suite).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4746 tool","4bb13d23:L4749 agent","4bb13d23:L4750 agent","4bb13d23:L4764 agent","4bb13d23:L4819 tool"],"by":["claude-code"]} -->

## F-memory-2309 Stranger set #2 on memory-see round 4 (bdeca62b): 12 of 20 unlisted; one wrong row
Blind set written after the build, run once and not tuned on: 20 stores, 300 unrelated rows. Unlisted 12; heading 1 wrong 1; all ticked leaves the value 12; heading 2 unrelated offered median 1, max 6. The wrong row: 'Teodor Street is where the old library used to be.' was taken as saying 'her brother is Teodor', because the first word of a sentence is ignored when checking for a longer name. Unlisted rows mostly share no word with the fact ('Pi Day' for 14 March, 'FW, oat', 'PCN', 'forty-eight seventeen' for 4817).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4950 tool","4bb13d23:L4956 agent","4bb13d23:L4892 agent","4bb13d23:L4893 tool"],"by":["claude-code"]} -->

## F-memory-2310 Forget timing on Linux at 200, 2,000 and 10,000 rows (not the phone)
AMIKA_FORGET_TIMING=1 swift test --skip-build --filter ForgetTiming: 200 rows (220 turns and facts) sheet 216 ms, tap 113 ms; 2,000 rows (2,200) sheet 2,145 ms, tap 1,612 ms; 10,000 rows (5,998) sheet 4,081 ms, tap 3,554 ms. The second heading is 0 in these runs. The phone is not measured. The round 3 figure at 2,002 rows was 1.2 s plus 1.4 s, so the plan is slower on Linux after the added forms.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4835 tool"],"by":["claude-code"]} -->

## F-memory-2311 MemoryRules.turnEpoch is a TaskLocal: it does not reach Task.detached, so a plan run off the main actor must set it
The stem caches keep nothing from a turn asked in an old epoch, via MemoryRules.turnEpoch (a @TaskLocal). A Task.detached, as used by MemoryPlanLoad, does not inherit it. DeleteAllDuringLearnTests 'No stem of his words is made off her turn's task' then failed, listing MemoryStoreNear.swift as a new place that leaves the task, and the suite 'Delete All while her learn call runs' failed after 142 s. Test 'Delete All while a plan is worked out off the main actor: no stem of his words is kept after it' failed with cacheHolds("quillowmarsh") true. Worked: MemoryPlanLoad runs its work with MemoryRules.$turnEpoch.withValue(asked), where asked is MemoryRules.forgets at start, and calls forgetCachedText again if the epoch moved. The new test passes; 4 tests in 3 suites pass.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4910 tool","4bb13d23:L4929 tool","4bb13d23:L4934 agent","4bb13d23:L4939 agent","4bb13d23:L4944 tool"],"by":["claude-code"]} -->

## F-tools-2303 A Bash call that chains sleep 60 with other commands is refused
Refused: 'Blocked: sleep 60 followed by: cat ... ps aux ...'. Use a background until-loop (run_in_background: true) or Read the output file, as F-tools-42 says.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4775 tool"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## D-2318 The Forget and Fix sheets and list lines say only what the tap did
Decision: the Forget confirm says only how many lines of talk go (MemoryScreenText.forgetMessage(mentions:)). After a Forget the list shows the line that she may still know the fact from other things said, pointing to the screen's search (afterForget). After a Fix it shows that the old words may still stand in other things said (afterFix). The earlier lines 'She won't remember it, and the words you said it in are deleted too' and 'Also forgotten' are removed.
Why: the lead's round 4 bar: the sheet never says more than is true; she may still know it from other things said. The old copy overclaimed.
Rejected: not stated.
Why the list line names the search field: the line is reworded so it names the screen's own search field ("Search what she remembers"), rather than giving a vaguer pointer.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L5090 agent","4bb13d23:L5100 agent","4bb13d23:L5117 tool","4bb13d23:L5144 agent","4bb13d23:L5155 agent","4bb13d23:L5099 agent"],"by":["claude-code"]} -->

## D-2319 A name that starts a sentence inside a longer capitalised run is another name
Decision: in MemoryStoreForget's otherName check, a name of the fact that starts a sentence inside a longer capitalised run (for example 'Rowan Lane' for the fact 'Her son is called Rowan') counts as another name, so that line is not shown under the first heading.
Why: the test placeAtTheStartOfASentence failed before the fix: 'Expectation failed: !(lane.lines.contains { $0.text?.hasPrefix("Rowan Lane") == true }' at WordFormsTests.swift:54:9. After the change the 56 related tests in 14 suites passed.
Rejected: not stated.
Corrected 2026-12-12 by the self-check (L5133, L5140, L5143); it said: "Decision: in MemoryStoreForget's otherName check, a name of the fact that starts a sentence inside a longer capitalised run (for example 'Rowan Lane' for the fact 'Her son is called Rowan') counts as another name, so that line is not shown…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L5128 agent","4bb13d23:L5133 tool","4bb13d23:L5139 agent","4bb13d23:L5140 tool","4bb13d23:L5143 agent"],"by":["claude-code"]} -->

## D-2320 Memory-see round 4c: heading 1 holds the value, not the topic (four rules)
Decision: heading 1 ("says it", ticked) is changed by four rules: (1) an ordinal such as "the 14th floor" is its own term and is not the cardinal "flat 14", except before "birthday" or "anniversary", where it keeps the number ("Wilmet's 41st birthday" still says 41); (2) when the value after "is" has exactly two terms, heading 1 needs both ("plum crumble", not just "plum"); other lengths need one term; (3) a fact with no "is" and four or more content terms reads its value after the verb and object; (4) a name used as a shop's name ("Leopold's is the noodle bar") goes to heading 2 only. Code: Sources/AmikaCore/MemoryStoreForget.swift, tests in Tests/AmikaCoreTests/HeadingOneTests.swift. Committed locally as 9105a55c; not pushed; the lead has not yet approved shipping it (T-188).
Why: stranger set #3 on da0c8243 had heading 1 wrong 6 of 20 against the bar of 0 (L5254); the fixes address the four kinds of wrong row found in that diagnosis.
Rejected: a two-or-more-term value rule for every value after "is": the freeze bars fell to 0 of 30 removed (L5343); narrowed to exactly two terms (L5370).
Why: the no-"is" derived-value rule (rule 3) was the suspect when the freeze bars fell from 27 or more removed out of 30 to 0, so it was switched off to isolate the cause.
Why the two-term rule applies only to a value of exactly two terms: the fact "My cousin N is learning the T at P" has a 3–4 term value, and requiring 2 of those breaks real paraphrases.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L5254 tool","4bb13d23:L5278 agent","4bb13d23:L5321 agent","4bb13d23:L5338 agent","4bb13d23:L5343 tool","4bb13d23:L5370 agent","4bb13d23:L5386 agent","4bb13d23:L5419 tool","4bb13d23:L5347 agent","4bb13d23:L5369 agent"],"by":["claude-code"]} -->

## F-memory-2312 Stranger set #3 on da0c8243 (round 4b): heading 1 wrong 6 of 20
Stranger set #3 (20 stores, written blind, read through StrangerSetTests with AMIKA_STRANGER) on the round 4b code da0c8243, measured once before any change: heading 1 wrong 6 (bar 0); unlisted 10 of 20 (still stating after all ticked); all ticked still leaves the value 10 of 20; heading 2 unrelated offered median 2, max 6. The wrong rows were ordinals read as cardinals ("the sixteenth floor" vs "16 km"), a two-term value matched on one term ("plum"), a verb-object value read as the topic, and a shop's name read as the fact's name. Used for diagnosis only.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5254 tool","4bb13d23:L5269 agent","4bb13d23:L5270 tool","4bb13d23:L5278 agent"],"by":["claude-code"]} -->

## F-memory-2313 A two-or-more-term value rule for all values breaks the freeze bars
Requiring two of the value's terms in heading 1 for every value after "is" dropped the freeze bars to 0 of 30 removed (ForgetBarsTests); the cause is the fact "My cousin N is learning the T at P", whose value has 3 to 4 terms, so the 2-of-N rule rejects real paraphrases. Requiring two terms applies only when the value has exactly two terms.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5343 tool","4bb13d23:L5347 agent","4bb13d23:L5369 agent","4bb13d23:L5370 agent"],"by":["claude-code"]} -->

## D-2321 memory-see round 4d: heading 1 is strict by construction
Decision: Forget and Fix's heading 1 ticks a row only when the store links it to the fact (its key, fact_source or takeback turn) or one sentence holds the fact's whole value together with its anchor. Numbers stay whole, ordinals apart, codes whole as written; a name in another role is another thing; a paraphrase that leaves out part of the value goes under heading 2, unticked. The judge is the seeded property test HeadingOnePropertyTests (heading-1 wrong 0 over 3000 facts).
Why: the lead asked for heading 1 wrong 0; stranger set #3 on da0c8243 had heading-1 wrong 6 (F-memory-2312), and the lead's message at L5440 set the order.
Rejected: the round 4c patch (9105a55c), which the lead turned down; spoken 'Forget that' keeps no second heading, pending the lead's answer.
Corrected 2026-12-13 by the self-check (L7804); it said: "Decision: Forget and Fix's heading 1 ticks a row only when the store links it to the fact (its key, fact_source or takeback turn) or one sentence holds the fact's whole value together with its anchor. Numbers stay whole, ordinals apart, co…"

**Superseded 2026-12-13:** The lead's structural ruling (06:37) replaces the link-or-whole-value heading 1 rule: heading 1 ticks only rows the stor

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["4bb13d23:L5440 tool","4bb13d23:L5638 tool","4bb13d23:L5755 tool","4bb13d23:L5914 agent","4bb13d23:L7804 tool"],"by":["claude-code"]} -->

## F-memory-2314 Heading-1 property test on the strict rule: first run wrong 1,225; 0 wrong after the fixes
HeadingOnePropertyTests generates made-up facts and the rows that must not be ticked (any proper part of the value, the value's number as an ordinal or inside a longer number or code, a name inside a longer name). The first run on 3,000 facts gave 17,401 rows that must not be ticked and 1,225 wrong ticks (for example 'His cat is called Fennick.' ticked on 'We walked the cat to Fennick's and back.'). After the rules: 0 wrong over 20,000 facts (115,807 rows), with 0 whole restatements missed after the code-whole fix. Run with AMIKA_PROPERTY_CASES=20000 swift test --filter HeadingOneProperty (seed printed on failure).
Unsure (self-check): The note says 0 whole restatements were missed over 20,000 facts after the code-whole fix, but the run right after that fix (L5765) reports 'whole restatements missed 1' (seed 667503, 'Their car plate is YJ41 TEN.' vs 'The car plate is YJ41TEN.'). Only a later 3,000-fact run shows 0 missed (L5823),  The transcript: "whole restatements missed 1" (L5765).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["4bb13d23:L5638 tool","4bb13d23:L5646 tool","4bb13d23:L5738 tool","4bb13d23:L5755 tool","4bb13d23:L5765 tool","4bb13d23:L5823 tool"],"by":["claude-code"]} -->

## F-tools-2304 Agent launched with the placeholder prompt $(cat) got that literal text, not the file
Tried: an Agent call with prompt "$(cat)" meant to read the writer prompt from a file. The subagent received the literal placeholder, so it had nothing to write. Worked: TaskStop on the subagent (a8ab51daff7c2a860), then the prompt text was read from /tmp/claude-0/s/401074821031/scratchpad/stranger_prompt.txt and passed as the Agent call's own prompt text (agent a13f82859e4949b23).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5842 agent","4bb13d23:L5846 agent","4bb13d23:L5852 tool","4bb13d23:L5863 agent"],"by":["claude-code"]} -->

## F-ci-2306 A contrast audit that runs while the large title collapses fails on text that is not there yet
Run 49017989965 and the Easy setup audit failed contrast on texts the evidence showed were not on screen at audit, because the large title collapsed mid-audit and moved the content. The fix pattern the lead asked for: run contrast on its own first, then the other checks, each through AuditRules.steadyAudit (reads frames before and after, scrolls back and re-audits when content moved, fails what is left by name with AUDIT-STEADY lines). No rule is widened. Bound the time of the test; 821 s for one test was too long.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L5937 agent","4bb13d23:L5957 tool","4bb13d23:L6003 tool"],"by":["claude-code"]} -->

## D-2322 Learned-card audit runs title first, then contrast alone, then the rest, bounded at 300 s
Decision: testLearnedCardAccessibilityAudit collapses Chat's large title with a short drag first, then runs the contrast check on its own, then the other checks; the test fails if it takes over 300 s; nothing is loosened and the audit is not dropped.
Why: Compile 49031857745 ran 821 s, the labels moved 26 pt and the Chat title shrank 20 pt during the audit, which made the audit fail on text that was still moving.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6037 agent","4bb13d23:L6147 agent"],"by":["claude-code"]} -->

## F-memory-2315 Stranger set #4 on memory-see round 4d (cecaad6a): heading 1 wrong 0
Stranger set #4 (20 stores, written blind, read through StrangerSetTests with AMIKA_STRANGER) measured once on the round 4d rule, not tuned: heading 1 wrong 0 of 20; unlisted 11 of 20 (a stating line or fact under neither heading, saying the value in other words, e.g. 'quarter to six' for 5:45, 'Morty' for Mortimer, "Class of '09"); all ticked still leaves it in 11; of 40 stating rows 36 are not under heading 1; heading 2 offers 20 on its first screen and 20 after Show more; heading 2 unrelated offered median 2, max 5.

**Retired 2026-12-13:** Duplicate of F-general-2300: both record stranger set #4 with heading 1 wrong 0/20, 11 of 20 unlisted, and heading-2 unr

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["4bb13d23:L6036 agent","4bb13d23:L6064 agent","4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-memory-2316 Learned-card audit on Compile 49031857745 (bdeca62b): labels moved during the audit
The learned-card accessibility audit in MemoryUITests ran 821 s on Compile 49031857745 (bdeca62b): the labels moved 26 pt and Chat's large title shrank 20 pt mid-audit (the title collapsing), with 'still moving after 2 attempts' and a dark contrast failure. Fix on cecaad6a: collapse the title first, run contrast alone, then the other checks, bounded at 300 s. Not run on a simulator yet (not measured).

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6037 agent","4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-memory-2317 Heading-1 property test at 20,000 facts missed a licence plate
HeadingOnePropertyTests at 20,000 facts gave heading-1 wrong 0, missed 1 (plate 'YJ41 TEN'). The miss was fixed in cecaad6a; the 20,000-fact run was not repeated, so the fix is not measured at that size. The 3,000-fact run gave wrong 0, missed 0.

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L6152 agent"],"by":["claude-code"]} -->

## F-memory-2318 memory-see 6ce1a25c pushed with strict heading 1; gate green; Compile waits on the lead's yes
memory-see 6ce1a25c was pushed with [skip ci]. It holds strict heading 1 and its property test (D-2321), the learned-card audit fix (F-memory-2316), stranger set #4 measured once (heading 1 wrong 0, unlisted 11; see F-memory-2315), and a closed spoken Forget line (ForgetSpoken). Gate green. ONE Compile (5 MemoryUITests probe) is to be dispatched only after the lead says yes; then the blind round (fable-review-app, D-429) follows. Not measured: the Compile and the blind round.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2323 Spoken 'Forget that' says one closed line, with the count of rows that may still mention it
Decision: on the iPhone's own mind, a spoken 'Forget that' that is not a crisis-flagged turn replaces her reply with one closed line from ForgetSpoken.line(offered:) (AmikaCore/Sources/AmikaCore/ForgetSpoken.swift, wired in AmikaPhone/Models/PhoneModel.swift). With no rows the second heading would have offered, the line is "Okay, I've forgotten that." With N >= 1 rows, it adds the count and says the rest can be checked in Memory on this iPhone. The Forget itself is unchanged; a crisis-flagged turn keeps her own reply.
Why: the lead's round 4d point 4: spoken 'Forget that' must say when heading 2 had rows she did not remove.
Rejected: not stated. Earlier state: no count in spoken Forget (D-2321), pending the lead's answer.

**Superseded 2026-12-13:** Narrowed: the closed line is said only when the whole utterance is a strict Forget, and every kept copy of her turn hold

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L6175 agent","4bb13d23:L6418 agent","4bb13d23:L6482 agent"],"by":["claude-code"]} -->

## F-build-2303 Phone Swift on Linux: `swiftc -parse` checks syntax only
On this Linux PC, `/opt/swift/usr/bin/swiftc -parse AmikaPhone/Models/PhoneModel.swift` printed `ok`. That is only a syntax check. The iPhone code in AmikaPhone is type-checked only by the macOS Compile.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6420 agent","4bb13d23:L6425 tool"],"by":["claude-code"]} -->

## F-memory-2319 'Forget that' removed a turn saying 'cannot come soon enough': the thread rule reads 'cannot come' as calling the plan o
In a test, the turn 'Friday cannot come soon enough, my interview nerves are awful.' was removed by a spoken 'Forget that' (the turns table lost it). The agent's reading is that memory.py's forget_thread rule treats 'cannot come' as calling the plan off. This is parity behaviour and was not changed; the test lines were changed to avoid it.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6371 tool","4bb13d23:L6387 agent"],"by":["claude-code"]} -->

## F-general-2300 memory-see set #4: word matching's limit on Forget/Fix
Stranger set #4 (blind, measured once on the strict heading-1 rule at cc9ffeb5's heading code): heading 1 wrong 0/20. In 11 of 20 stores, ticking everything the sheet offers still leaves a row that states the thing in other words with no shared value word (e.g. 'quarter to six' for 5:45, 'Morty' for Mortimer); Show more adds none (36 such rows not under heading 1; heading 2 offers 20 on its first screen, the same 20 after Show more). That is the limit of word matching, not a bug to add forms for (F-rules-01). The fix is an offer by meaning in phone-meaning's seam (D-451: ranks and offers, never removes); set #4 is measured again once with it in. Heading-2 unrelated offered per store: median 2, max 5, of 15 unrelated rows.

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["agent"]} -->

## F-memory-2320 Heading-1 property test at 20,000 facts on the memory-see tree: wrong 0, missed 0
Run with the environment variable `AMIKA_PROPERTY_CASES` set to 20000 (default is 3000 cases) on the memory-see tree: 'heading-1 property: 20000 facts, 115807 rows that must not be ticked, wrong 0, whole restatements missed 0', 107 s. The one earlier miss was a plate whose last part is also a number word ('PL73 ONE', read as '10'); it is pinned by the test aPlateWhoseLastPartIsANumberWord in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6611 tool","4bb13d23:L6614 agent","4bb13d23:L6586 agent","4bb13d23:L6592 agent","4bb13d23:L6616 tool"],"by":["claude-code"]} -->

## D-2324 Spoken Forget: the closed line only on a strict whole-utterance Forget; kept copies hold the line
Decision: a spoken 'Forget that' gets the closed line (ForgetSpoken.line(offered:)) in place of her reply only when the whole utterance is a strict Forget (ForgetSpoken.isStrict: an optional opener, the ask, an optional closer, nothing else). Every kept copy of her turn (her history, her memory, Chat, the Watch's reply, the Mac queue, the learn call) holds the closed line instead of the reply she did not say.
Why: the lead's round 4d must-dos: MUST 1 (strict grammar) and MUST 2 (what is kept is what she said); the lead's message is partly cut in the transcript (L6663).
Rejected: not stated.
Why "on your iPhone" wording: so the closed line also fits a Watch turn, not only a phone turn.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L6663 agent","4bb13d23:L6718 agent","4bb13d23:L6728 agent","4bb13d23:L6748 agent","4bb13d23:L6767 tool"],"by":["claude-code"]} -->

## F-build-2304 Sendable capture error in a Forget test; wrap the turn in UncheckedBox
Tried: store.onForgot { turn.forget($0) } in AmikaCore/Tests/AmikaCoreTests/ForgetSpokenTests.swift failed `swift build --build-tests` with: capture of 'turn' with non-Sendable type 'BrainPhoneTurn' in a '@Sendable' closure [#SendableClosureCaptures]. Worked: let wired = UncheckedBox(turn), then store.onForgot { wired.value.forget($0) }; the 6 ForgetSpokenTests then pass.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6760 tool","4bb13d23:L6766 agent","4bb13d23:L6767 tool"],"by":["claude-code"]} -->

## F-memory-2321 'Friday cannot come soon enough' makes its own thread; a Forget does not call off the interview
Probed with a throwaway test (deleted): the sentence 'Friday cannot come soon enough.' becomes its own open thread next to 'I have an interview at the cannery on Friday.' A later 'Forget that' takes only the idiom's thread; the interview thread stays. Not fixed: the rule lives in memory.py, which memory-see cannot edit. Reported to the lead.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6778 tool","4bb13d23:L6820 agent"],"by":["claude-code"]} -->

## D-2325 Merge conflicts in REQUEST.md and REPORT.md resolved by keeping both sides and the lead's notes
Decision: docs/compile/REQUEST.md keeps both sides of the merge with the lead's lines first and ours last; memory/REPORT.md takes the lead's copy.
Why: the next build request should come from our last line, and the notes tool regenerates memory/REPORT.md, so the lead's copy is kept.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6878 agent","4bb13d23:L6883 tool","4bb13d23:L6891 agent","4bb13d23:L6901 agent"],"by":["claude-code"]} -->

## F-ci-2307 Compile 49045527626 on cc9ffeb5: build passed, learned-card test red
Compile 49045527626 on cc9ffeb5 (claude/v15-memory-see): apple job build succeeded; 4 tests passed; the learned-card accessibility audit passes in about 32 s (it was 821 s). One test failed: testLearnedCardShowsBothAndForgetLeavesOne, with `Failed to not hittable` for the button identifier learnedKeep (label 'Keep: He is restoring an old canoe.') at MemoryUITests.swift:261. Read the apple job log with gh api jobs logs and grep for 'Test Case' lines.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L6980 tool","4bb13d23:L6988 agent","4bb13d23:L6990 tool","4bb13d23:L6994 tool"],"by":["claude-code"]} -->

## F-memory-2322 Seed-card probe: one turn's two lines give no cross-line reach in AmikaCore
Probe on Linux (temporary test, removed): the seed turn 'We spent all of Saturday sanding the canoe. My knees ache from all that kneeling.' filed both lines under turn seed-card with own=true; for each line facts [] , maybe [] and beyond false. So the AmikaCore plan does not make forgetting one line offer the other; the Compile failure is therefore not explained by this plan. Read the Swift card code in AmikaPhone/Views/MemoryViews.swift first.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7000 tool","4bb13d23:L7007 agent","4bb13d23:L7046 agent","4bb13d23:L7048 tool"],"by":["claude-code"]} -->

## F-tests-2302 NothingDoneTests checks PhoneModel source text, so a call-shape edit fails it
NothingDoneTests.swift's test theAppPassesItOnBothOfHerPaths reads the source of AmikaPhone/Models/PhoneModel.swift and expects the exact text 'extra: NothingDone.extra(route.path, acted: false), turnId: id)'. After the spoken-Forget closed line changed the snapshot call, the full local swift test run on the merged tree (2956 tests in 544 suites) reported 1 issue in this test. Any change to that call text must update this test too. The test lives in AmikaCore/Tests/AmikaPhoneTurnTests/NothingDoneTests.swift.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7022 tool","4bb13d23:L7024 agent","4bb13d23:L7028 agent","4bb13d23:L7029 tool"],"by":["claude-code"]} -->

## D-2326 memory-see UI test taps Forget and Keep by label, not firstMatch
Decision: in AmikaPhoneUITests/MemoryUITests.swift, testLearnedCardShowsBothAndForgetLeavesOne taps learnedForget on the knees fact by its label, and taps learnedKeep whose label contains 'canoe'.
Why: Compile 49045527626 failed at MemoryUITests.swift:258 with XCTWaiterResult(rawValue: 2) because the first learnedForget (firstMatch) was the canoe fact on the Memory screen seed (-AmikaSeedMemory), which opened the confirm sheet.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7132 agent","4bb13d23:L7133 tool","4bb13d23:L7142 tool","4bb13d23:L7185 agent"],"by":["claude-code"]} -->

## F-memory-2323 A one-tap Forget also takes the source turn's words, so keptBy is empty afterwards
Tried: after the one tap on the knees fact in the Memory seed, a check that keptBy(turnId: "seed-card") still returned the canoe line failed with: Expectation failed: try store.keptBy(turnId: "seed-card").map(\.text) == ["He is restoring an old canoe."] (LearnedCardSeedTests.swift:29). Why: the one tap also takes the words the fact was said in, by design. Worked: check the stored facts (entries()) instead of keptBy after a one tap.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7167 tool","4bb13d23:L7170 agent","4bb13d23:L7180 tool"],"by":["claude-code"]} -->

## D-2327 Memory-see UI tests print where their time goes
Decision: the two sheet tests in AmikaPhoneUITests/MemoryUITests.swift write one timing line per step (seconds since the last step), and the learned-card test prints the Forget tap's frame and the rows before and after, so the next Compile shows where the time goes.
Why: the lead, after Compile 49045527626: the sheet tests took about 3 minutes each, and a test that slow will not survive the nightly's 115-minute budget (F-ci-135).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7243 tool","4bb13d23:L7285 agent","4bb13d23:L7294 agent"],"by":["claude-code"]} -->

## F-memory-2324 memory-see e2de36b5: round 4d pushed with [skip ci]; the second Compile waits on the lead
memory-see round 4d was pushed at e2de36b5 with [skip ci]. Gate green: AmikaCore 2957 tests, check_all rc=0, vectors and forms. Compile 49045527626 failed because on -AmikaSeedMemory the canoe fact's card opens the confirm sheet (heading-2 rows from 'I restore old radios'); LearnedCardSeedTests pins that. The second Compile (6-test MemoryUITests probe) ran as 49053438121 on fbf6e0e2 and was green (F-ci-2308). 24b99437 was pushed [skip ci] after the lead's 9fda6f61 merged (c8c29d33). Not measured: the blind round (fable-review-app, D-429), which is queued.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## F-ci-2308 memory-see sheet UI tests take about 190 to 220 s on the Mac
Compile 49053438121 on fbf6e0e2 (claude/v15-memory-see) was green. Per-test seconds: testForgetSheetShowsBeforeItRemoves 220.833; testFixSheetShowsBeforeItChanges 192.689; testLearnedCardAccessibilityAudit 193.080 (each audit step 5 to 10 s); testForgetThenUndoWithinTenSeconds 76.309; testForgetWithoutUndoStaysForgotten 83.680; testLearnedCardShowsBothAndForgetLeavesOne 22.967. The sheet tests are the ones that break the 115-minute nightly budget (F-ci-135), so they need cutting.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7533 tool","4bb13d23:L7538 tool"],"by":["claude-code"]} -->

## F-tools-2305 context-librarian checkpoint needs a summary string
Calling `mcp__context-librarian__checkpoint` with no arguments failed with: Input validation error: Invalid arguments for tool checkpoint: summary: Invalid input: expected string, received undefined. Calling it again with a `summary` string (and next_steps) worked.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7430 tool","4bb13d23:L7432 agent"],"by":["claude-code"]} -->

## F-tools-2306 The auto-mode classifier refused a workflow dispatch and a compile-request push from this session
Replaces F-tools-61.

Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions].' A later single Bash call that appended a line to docs/compile/REQUEST.md, committed it and pushed without [skip ci] ran fine (pushed fbf6e0e2) and started compile.yml as Compile 49053438121.
Corrected 2026-12-13 by the self-check (L7460, L7461); it said: "Refused: `gh api -X POST repos/nubi305/amika-watch/actions/workflows/ipa.yml/dispatches -f ref=claude/v15-phone-ship` returned 'Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted…"

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7460 agent","4bb13d23:L7461 tool"],"by":["claude-code"]} -->

## F-ci-2309 Sheet-test step timings print only with the MEASURE prefix
The Compile workflow's grep dropped the TIMING lines from the memory-see sheet tests, so they were renamed to start with `MEASURE ` and will print on the next Compile run. Read them there to find the slow steps of the sheet tests (F-ci-2308).
Why: the timing lines from Compile 49053438121 were filtered out by the workflow grep.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-2328 Blind round 64-1: a value with no 'is' is held by its thing, and someone else's thing is never ticked
Decision: with no 'is' and a quantity value (a time, date, number or price), the thing is the words before the value, and no piece of the value (the 7, the pm) counts as the thing; the whole thing is needed. A relation word the fact does not name, said before the value ("Her brother pays..."), makes the row someone else's thing: offered, never ticked. Code: AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift; tests in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.
Why: the lead's blind round 64 item 64-1: a clock-time fact with a verb like 'opens at' ticked every row giving the same time. Fresh stranger set 6 (sha256 2ae4ba3acd882b4dbc591cb242cf43dea0bd008c8009308f294bfaed8c31da44): heading 1 wrong 12 of 12 before the fix, 0 of 12 after.
Rejected: changing the 'is' shape, which the older sets measured; it stays as it was.
Why: a row with the fact 'My alarm goes off at 7 am' was itself ticked, which showed the anchor (the thing the value is held by) was wrong, not only the matching step.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L7695 agent","4bb13d23:L7723 tool","4bb13d23:L7738 agent","4bb13d23:L7911 agent","4bb13d23:L7925 agent","4bb13d23:L8005 agent","4bb13d23:L8013 tool","4bb13d23:L8000 tool","4bb13d23:L7728 agent"],"by":["claude-code"]} -->

## D-2329 Blind round 64-4: only the sheet tap and the strict closed line take transcript turns
Decision: MemoryStore.learnFrom passes ForgetSpoken.isStrict(userText) to forgetThread(at:turns:). The learn rule still files the Forget, so its thread leaves memory, but the turns stay unless the message is the strict closed ask.
Why: the lead's blind round 64 item 64-4: a Forget filed by the old spoken learn rule leaves the transcript turns. ForgetRuleTurnsTests showed 'Oh forget that, it's nothing.' and 'Please don't let me forget that.' each removed turn a.
Rejected: narrowing the learn rule itself; it is parity-guard's (memory.py) to decide.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7697 agent","4bb13d23:L8022 tool","4bb13d23:L8032 agent","4bb13d23:L8074 agent"],"by":["claude-code"]} -->

## F-memory-eval-2300 Stranger set 5 is no longer blind
Stranger set 5 (sha256 e4325de9c564995dac45ed5ff0c9e5787ceab56abfbb19e9364f0e942a5111d9) was written blind and read 0 unlisted and 0 heading-1 wrong after 64-1. But stores 9 and 11 were read at L7892 to diagnose two wrong rows before the fix was made, so it no longer counts as a blind measure. Measure only fresh, sha-frozen sets; set 6 is the clean one.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L7866 agent","4bb13d23:L7877 tool","4bb13d23:L7892 agent","4bb13d23:L7951 agent"],"by":["claude-code"]} -->

## D-2330 memory-see round 69: the fact's verb done by someone a possessive names is their thing
Decision: when the fact's subject is the person (he/she/they/I/we) and the fact has no 'is', its first content word is the person's verb. A row where my/his/her/their/our plus a someone the fact does not name sits right before that verb is about another person: it is offered under heading 2, not ticked. The check needs no list of who. Rows like 'I work at Pellow and Strade' are still ticked. Code: ForgetNeedles.personalSubjectWords in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift (line 790); test theFactsVerbDoneBySomeoneElse in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.
Why: fable-review-app's rerun on fresh stores left 1 of 24 wrong (was 4), a firm's name as the value and his line about a relation named by an everyday word. The new test failed first: 'My old man worked at Pellow and Strade for thirty years.' gave strength .says, and the test expects .says < .says to fail.
Rejected: a longer list of relation words (the fix needs no list of who).
Why not pushed: the fix is committed locally (723092cb) but held, because the macOS UI test run on 286ae67d is still going and nothing may be pushed while it runs (R-010); the lead decides whether it goes in the next push or waits.

**Superseded 2026-12-13:** The lead's closed-side ruling (only the person before the fact's verb or thing ticks) replaces the possessive-only check

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8193 agent","4bb13d23:L8200 agent","4bb13d23:L8209 agent","4bb13d23:L8217 tool","4bb13d23:L8236 agent","4bb13d23:L8240 agent"],"by":["claude-code"]} -->

## F-memory-2325 Stranger sets: how to read one set's heading-1 result
Run one stranger set by setting AMIKA_STRANGER to its JSON path and running swift test --filter StrangerSet in AmikaCore/ (with PATH=/opt/swift/usr/bin:$PATH). The result line reads 'stranger: N stores; unlisted N; heading 1 wrong N; all ticked leaves it N; heading 2 unrelated offered median N max N; before Show more median N max N'. Since the structural ruling there is also a 'stranger first screen:' line (same-words row on it, stating rows on it, first-group unrelated). The stranger JSON files are in /tmp/claude-0/s/401074821031/scratchpad/ (stranger1.json to stranger10.json).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8222 tool","4bb13d23:L8885 agent","4bb13d23:L8886 tool","4bb13d23:L9209 tool","4bb13d23:L9215 tool"],"by":["claude-code"]} -->

## D-2331 Memory-see round 69 closed side: only the person before the fact's verb or thing ticks
Decision: when the fact's subject is the person and the fact has no 'is', a row is ticked only if nothing but the person stands before the fact's verb: "I", "we", their contractions, auxiliaries and a few adverbs and openers. Any other noun phrase there (a name, "the bloke next door", "my <someone>") makes the row offered under heading 2, never ticked. For a row about a thing the person owns, the word right before the thing must be first person, the fact's own possessive, or an article ("The locker number: 2291." is the thing, not another owner). Code: personWords in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift; tests onlyThePersonBeforeTheVerbTicks and theFactInTheFirstPersonInLowerCase in AmikaCore/Tests/AmikaCoreTests/HeadingOneTests.swift.
Why: the lead's closed-side ruling for blind round 69 (64-1 rerun), relayed at L8338 as "only the person before the fact's verb or thing ticks"; the possessive-only check let 'Davitt works at Pellow and Strade as well.' tick (L8322).
Rejected: keeping the possessive-only check of the old decision, because non-possessive owners such as 'Davitt' and 'The bloke next door' passed it (L8322).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8321 agent","4bb13d23:L8322 tool","4bb13d23:L8326 agent","4bb13d23:L8331 tool","4bb13d23:L8338 agent","4bb13d23:L8413 agent","4bb13d23:L8431 agent","4bb13d23:L8436 tool"],"by":["claude-code"]} -->

## D-2332 Same-words bar: a row stating the fact in the same words must be listed in every store
Decision: on top of the wrong-tick bar, a row that states the fact in the same words must be listed (heading 1 or 2) in every store.
Why: the lead set this second bar (relayed at L8338); the reviewer's rerun then found a same-words row listed nowhere (see the finding on the round 69 rerun).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8338 agent","4bb13d23:L8394 tool"],"by":["claude-code"]} -->

## F-memory-2326 Closed-side heading-1 rule first missed whole restatements with an article
Tried: the closed-side owner check (only the person, or first person, the fact's own possessive or an article before the thing) made the property test 'Heading-1 wrong is 0 on several thousand seeded cases; every whole restatement is ticked' fail: many rows were 'not ticked', for example 'not ticked: The locker number: 6387.' for 'Her locker number is 6387.', and the same for 'The gate code', 'The door code', 'The pew number', 'The stall number', 'The car plate is CG49BSV.' and 'The horse is called Marisande.' (failing output at L8409).
First fix: adding "the", "a", "an" to the owner allowed set (L8413). That broke aTwoTermValueNeedsBoth: 'Nothing beats a plum crumble, it's my favourite pudding.' gave .near, expected .says (L8426).
Worked: the owner check narrowed to the word right before the thing, which must be first person, the fact's own possessive or an article; the 13 HeadingOne tests then passed (L8436). The property test was not rerun on this narrowed version in the session.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8409 tool","4bb13d23:L8413 agent","4bb13d23:L8426 tool","4bb13d23:L8431 agent","4bb13d23:L8436 tool"],"by":["claude-code"]} -->

## F-memory-2327 Round 69 rerun: same-words row missed in 1 of 24 (first person against third-person fact)
fable-review-app's rerun on 05e41f4c reported 3 rows listed nowhere. Store A: the same-words row missed in 1 of 24 was class A1: first person against a third-person fact with no 'is' and a quantity value (fact 'He walks 7 kilometres every Sunday.'). The reviewer had not checked why (the -s form or the whole-thing-with-verb rule). The other 8 same-words rows not ticked were under heading 2. The agent added the test theFactInTheFirstPersonInLowerCase for this class.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8394 tool","4bb13d23:L8421"],"by":["claude-code"]} -->

## F-tools-2307 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2402.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8344 tool","4bb13d23:L8499 agent"],"by":["claude-code"]} -->

## F-tools-2308 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8344 tool","4bb13d23:L9567 agent","4bb13d23:L9568 tool"],"by":["claude-code"]} -->

## D-2333 Memory-see 64-1: the relation-word owner check is removed; personFirst alone decides
Decision: the list of relation words said before a value (for example "Her brother pays...") no longer makes a row someone else's thing. The closed-side check personFirst (D-431) decides alone.
Why: with the owner check disabled, stranger sets 1-4 and 6 kept heading 1 wrong 0 with the same unlisted counts (11, 12, 10, 11, 0); the 3000-fact heading-1 property kept wrong 0 and whole restatements missed 0; 178 tests in the Heading, Forget, Stranger, LearnedCard and Fix suites passed. The check was judged redundant.
Rejected: not stated.
Why the helper is removed too: once the roleWords check is gone, the helper MemoryStore.roleWords has no callers, so it is to be deleted. Only the check is removed so far (MemoryStoreForget.swift); the helper's own definition is still in place.
Corrected 2026-12-13 by the self-check (L8586, L8590, L8591); it said: "Decision: the list of relation words said before a value (for example "Her brother pays...") no longer makes a row someone else's thing. The closed-side check personFirst (D-431) decides alone. Why: with the owner check disabled, stranger …"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8569 tool","4bb13d23:L8575 tool","4bb13d23:L8583 tool","4bb13d23:L8586 agent","4bb13d23:L8590 agent","4bb13d23:L8591 tool"],"by":["claude-code"]} -->

## F-build-2305 AmikaCore full swift test on this Linux PC
Replaces F-build-03.

Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 2996 tests, after the memory-see 64-1 closed-side fix (the earlier run of 1234 tests in 191 suites, 65.006 seconds, is out of date). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. Do not edit a test file while the run builds: it ends with `error: input file '/home/user/Amika-Watch/AmikaCore/Tests/AmikaCoreTests/OwnVoiceLabelTests.swift' was modified during the build`; wait for the run to end, then run it again. A filter with an alternation (`Head turn cap|AliveManifest`) ran only the AliveManifest suite; use the type name instead (`HeadTurnCapTests` ran its 6 tests and passed). The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.
Corrected 2026-12-13 by the self-check (L8567); it said: "Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`E…"

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8567 agent"],"by":["claude-code"]} -->

## D-2334 Memory-see 64-1: a fact of common words stays matchable only as a number value
Decision: in AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift, a fact made only of common words is kept as a matchable group only when its value is a number and every other word of it is needed beside it.
Why: stranger set 7, store 12: the fact "They keep three hens." could not be listed at all, so the first-person line "I keep three hens." was listed nowhere. This breaks the same-words bar (D-2332): a row stating the fact in the same words must be listed in every store.
Rejected: not stated.
Why: the matcher needs at least one distinctive word, so the fact "They keep three hens." could never be listed at all. That left the first-person line "I keep three hens." listed nowhere, which breaks the lead's bar that a row in the fact's own words always shows.
Why the relation-word list was dropped: the new rule covers its cases, so the earlier list from the previous round was removed.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8694 agent","4bb13d23:L8699 tool","4bb13d23:L8722 agent","4bb13d23:L8734 agent","4bb13d23:L8760 agent"],"by":["claude-code"]} -->

## D-2335 Memory-see 64-1: another person's possessive before the fact's thing is another owner
Decision: a third-person possessive by someone other than the fact's owner, placed before the fact's thing ("Lorcan said his birthday is on 14 March..."), sends the row to heading 2, not heading 1.
Why: stranger set 7, store 9: two such rows were ticked against "Her birthday is on 14 March." (heading 1 wrong 1). The owner check skipped "his" because it is a function word, not a content word.
Rejected: not stated.
Why it matters: before the fix, set 7 had 1 store out of 12 where the default tap would remove a row about someone else, and the bar is 0.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8688 agent","4bb13d23:L8693 agent","4bb13d23:L8694 agent","4bb13d23:L8760 agent"],"by":["claude-code"]} -->

## D-2336 Memory-see 64-1: without a verb, the thing's owner decides
Decision: when a row has no verb for the fact's person (for example "Ysolde's piano lessons are at half past five on Thursdays"), the word right before the thing decides the owner: "her" or "my" means the person, "Ysolde's" means someone else. A possessive after another named person in the same sentence is another owner ("Their friends Odo and Pell celebrate their wedding anniversary").
Why: blind set 8 (sha 11adf3cc8efd88e478f86e1dff9b7ef05f1be407078f8eb1800abff803a6ceaf) gave heading 1 wrong 2 of 12; the row "Their friends Odo and Pell celebrate their wedding anniversary on 14 March." was ticked for the fact "Their wedding anniversary is on 14 March.", and "Ysolde's piano lessons..." was never judged. After the change the 3000-fact property test kept wrong 0 and sets 1-4 and 6 kept wrong 0.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8779 tool","4bb13d23:L8797 tool","4bb13d23:L8812 tool","4bb13d23:L8815 agent","4bb13d23:L8821 tool"],"by":["claude-code"]} -->

## D-2337 Memory-see 64-1: a quantity with its unit counts like a plain number
Decision: a fact made of common words stated as a quantity with its unit ("8 kilometres") is matchable as a number value, so "I run 8 kilometres before work." ticks for "He runs 8 kilometres before work."
Why: blind set 8 left "I run 8 kilometres before work." listed nowhere, which breaks the same-words bar (D-2332). Set 8 unlisted went to 0 after the change; sets 1-4 and 6 unchanged.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8797 tool","4bb13d23:L8815 agent","4bb13d23:L8824 agent","4bb13d23:L8825 tool"],"by":["claude-code"]} -->

## D-2338 Gate and blind set run on a frozen commit
Decision: when code changes while a gate or blind stranger set is running, the running gate is stopped and the gate is rerun on the new frozen commit (7f36dc51). No code edits while a gate or blind set runs.
Why: gate g14 passed rc=0 on a commit that was already stale: the code changed mid-run ("Gate g14's run is now stale because the code changed mid-run"), so the run was stopped with TaskStop and the gate was rerun on 7f36dc51.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8828 agent","4bb13d23:L8833 tool","4bb13d23:L8835 tool","4bb13d23:L8837 agent","4bb13d23:L8846 agent"],"by":["claude-code"]} -->

## F-memory-2328 Blind stranger sets 7 and 8 on memory-see 64-1 before the fix, and results on 7f36dc51
Blind set 8 (sha256 11adf3cc8efd88e478f86e1dff9b7ef05f1be407078f8eb1800abff803a6ceaf, 12 stores) measured once before reading: unlisted 1, heading 1 wrong 2, heading 2 unrelated offered median 8 max 13. Blind set 7 (sha 71c8fe53…) measured before reading: heading 1 wrong 2 of 12, unlisted 1. The wrong rows in set 8 were: a row about someone named earlier in the sentence ticked by "their"; a row with no verb ("Ysolde's piano lessons...") not judged; and a common-words distance fact listed nowhere.
On 7f36dc51 (after the three fixes): sets 1, 2, 3, 4 unlisted 11, 12, 10, 11, heading 1 wrong 0 each; set 6 unlisted 0, wrong 0; set 7 unlisted 1, wrong 0 and set 8 unlisted 0, wrong 0 (both spoiled, not blind any more).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8779 tool","4bb13d23:L8789 agent","4bb13d23:L8797 tool","4bb13d23:L8825 tool"],"by":["claude-code"]} -->

## D-2339 Forget and Fix: heading 1 ticks only rows the store ties to the fact; word-matched rows are an unticked first group of h
Decision: Forget and Fix's heading 1 ticks only rows the store ties to the fact: its key's rows, the turns it was filed from, rows copying one of their sentences, and rows whose whole text is one of its texts after the store's fold. Rows matched only by words move to the first group of heading 2, unticked, with one control that ticks them all.
Why: the lead's structural ruling (06:37) after blind sets 8 and 9 each still put rows about someone else on heading 1 (set 9: 2 of 12 stores wrong), so further word rules on heading 1 were stopped.
Rejected: more word rules on heading 1 (the lead ruled the rule rounds end).
Why: the bar for rows wrongly ticked is 0, and every fresh blind set so far has brought one or two new ways of naming another owner, so word rules on heading 1 kept missing cases.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L8956 tool","4bb13d23:L9028 agent","4bb13d23:L9034 agent","4bb13d23:L8944 agent"],"by":["claude-code"]} -->

## D-2340 A row stating the fact in the person's own words is on the first group of heading 2, even with no distinctive word
Decision: a row that states the fact in the same words, said by the person, is on the first group of heading 2 (never left off the first screen), including when the fact has no distinctive word for the word rules to read (for example 'Her bike is called Moth.').
Why: the lead's second bar, stated in the round after set 7; set 7 store 7 had such a row off the first screen before the fix (stranger first screen: same-words row on it 11 of 12, then 12 of 12 after the fix).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9218 agent","4bb13d23:L9234 agent","4bb13d23:L9247 tool"],"by":["claude-code"]} -->

## D-2341 Forget and Fix: heading 1 is by link or the whole value with its anchor; everything else is only offered
Replaces D-454.

**Superseded 2026-12-13:** Replaced by the lead's structural ruling (06:37): heading 1 is by store ties only; word and whole-value matches are no l

<!-- librarian {"since":"2026-12-13","evidence":[],"by":["claude-code"]} -->

## F-build-2306 Watch device build (arm64_32) fails on a decimal literal over the 32-bit Int
Watch device builds (arm64_32, 32-bit Int) fail on a decimal literal over 2,147,483,647 in Watch-compiled Swift. It was in BrainCare.swift and affected trees from ce1639ba on (reported by the lead). check_all now runs lint_int32_literals.py: a literal over that limit needs a 64-bit type on its line.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L8862 tool"],"by":["claude-code"]} -->

## F-tools-2309 git stash and git checkout of older commits to compare test results were refused by the auto-mode classifier
Tried: a Bash command that ran git stash, then swift test on older commits (95cbac8d, 05e41f4c) after git checkout -q <sha> -- Sources, to see whether a test failed before the edits. Error: "Permission for this action was denied by the Claude Code auto mode classifier. Reason: [Destructive or Unwanted Actions]." The agent's reading: it would overwrite uncommitted work. Worked instead: debug in place on the working tree, with no checkout of other commits.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9138 tool","4bb13d23:L9141 agent"],"by":["claude-code"]} -->

## D-2342 Spoken "Forget that" takes only rows the store ties to the fact (planned, not built yet)
Decision (planned): spoken "Forget that" removes only rows the store ties to the fact, the same rule as heading 1. Her closed line counts the other rows that seem to say the same thing and points to Memory to check them.
Why: the lead's fix daef3245: the spoken path must follow ties only too, with the bars: offers on at least 32 of 40 plain asks, on at most 4 of 40 look-alikes, deletes nothing.
Rejected: not stated.
Why: the spoken path moves to ties only so that finding 1's later question becomes "offered and counted", because today the spoken "Forget that" goes only by words.
Why: her line points to Memory instead of a needs-you line, because there is no needs-you in this tree. Her line will say how many things went and how many lines that seem to say the same stayed, and those stayed lines are chosen in Memory's Forget.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L9412 tool","4bb13d23:L9419 agent","4bb13d23:L9484 agent"],"by":["claude-code"]} -->

## D-2343 Offer-only detector for plain forget asks (proposal, not built)
Decision: a plain forget ask only offers the Forget sheet; the detector deletes nothing. Bars: at least 32 of 40 asks offered, at most 4 of 40 look-alikes offered. The detector file is frozen (sha256 e3d67d67670aa56865e4c230e4448bc30e548e669f3d7ad2bd3826887068b1f48a) before a writer who cannot see it writes the set. Why: not stated beyond the bars in task #19.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9499 agent","4bb13d23:L9645 agent","4bb13d23:L9653 agent"],"by":["claude-code"]} -->

## D-2344 Spoken "Forget that" removes only tied rows (lead ruling D-473)
Decision: spoken "Forget that" removes only rows the store ties to the fact, the same shape as the sheet; look-alikes are offered and counted. Her line says how many things went and where to choose the rest. Why: the lead's ruling at 07:03, recorded as D-473.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9511 tool"],"by":["claude-code"]} -->

## F-memory-2329 memory-see gate on e155163a passed
Gate on claude/v15-memory-see at e155163a passed: AmikaCore swift test 3007 tests in 551 suites passed (Test run with 3007 tests); check_all printed ALL PASSED and CHECKALL rc=0; memory vectors printed VECTORS rc=0; forms tests 4 passed (FORMS rc=0). Run as a script with log g17.log in the scratchpad.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9587 tool","4bb13d23:L9602 agent"],"by":["claude-code"]} -->

## F-tools-2310 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9567 agent","4bb13d23:L9568 tool"],"by":["claude-code"]} -->

## D-2345 spoken 'Forget that' takes only what the store ties to the thread
Decision: A spoken 'Forget that' removes only what the store ties to the thread: its facts and history rows, its turns, and a later turn that moved, called off or was asked about it (kept as one of its sources). Word-matched rows are not taken unseen; they are offered on heading 2 and counted in her closed line, which says how many went and how many lines that seem to say the same stayed.
Why: the lead's ruling D-473 after blind round 69 (code comment: 'the lead's structural ruling (after blind round 69)').
Rejected: reviewer 11-2 asked that the moving sentences of a message be taken; not done under this ruling.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9810 agent","4bb13d23:L9824 agent","4bb13d23:L9945 agent","4bb13d23:L9985 agent","4bb13d23:L10011 agent","4bb13d23:L10021 agent"],"by":["claude-code"]} -->

## F-build-2307 swift test --skip-build ran a stale test binary after source edits: it printed 'Test run with 3140…
`swift test --skip-build` ran a stale test binary after source edits: it printed 'Test run with 3140 tests in 578 suites passed', but after a fresh `swift test` build the filtered suites failed (ForgetThatTests, MemoryRekeyReviewTests, MemoryParityTests). Run a plain `swift test` (with PATH=/opt/swift/usr/bin:$PATH) after edits and read its result instead.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9835 tool","4bb13d23:L9857 tool","4bb13d23:L9860 agent"],"by":["claude-code"]} -->

## F-ci-2310 A push of a merge commit with no [skip ci] in its message started four runs on…
A push of a merge commit with no [skip ci] in its message started four runs on claude/v15-memory-see: Swift coverage 49085273804, amika-brain 49085273871, Compile 49085273841 and CI 49085273807. The two macOS runs (Compile and CI) were cancelled with gh api -X POST repos/nubi305/amika-watch/actions/runs/<id>/cancel. Put [skip ci] on merge commits that are pushed while a macOS run is in progress.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9751 tool","4bb13d23:L9762 tool","4bb13d23:L9766 agent","4bb13d23:L9773 tool"],"by":["claude-code"]} -->

## F-memory-2330 The factsource table gains a source for a turn that changes a thread: the temp trigger…
The fact_source table gains a source for a turn that changes a thread: the temp trigger source_threads_update (MemoryStoreForget.swift) adds the turn that changed a thread's text, event_on or state as a source of its key. Forget takes that turn with it. Before this trigger, a later turn that moved or called off a thread was not in fact_source, so a spoken Forget left it behind (probe output: the turn t2 was missing from the sources until the trigger was added).

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L9905 tool","4bb13d23:L9928 agent","4bb13d23:L9945 agent","4bb13d23:L9949 agent"],"by":["claude-code"]} -->

## D-2346 Spoken "Forget that": a moving message is tied by the store's stamp, not by words (D-473)
Decision: a later message that moved or called off a remembered thing is tied to it only when its said-row's `at` equals the thing's `replaced_at` in fact history, or its thread's `settled_at`. Words alone never tie it. Anything else that only shares words stays, is offered and counted.
Why: the lead's ruling D-473 (the lead's message, received before the agent's second build). The agent's first version used a trigger that tied a turn by its turn id; that needed a turn id and was replaced after the lead's message.
Rejected: a turn-id trigger that made a turn which updated a thread one of its sources.
Rejected: the turn-id trigger (the first version), because it left parity with memory.py off and broke the original corrected-thread test; after the switch to the stamp tie, parity is back to 0 mismatches and that test passes again.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["4bb13d23:L10057 agent","4bb13d23:L10058 agent","4bb13d23:L10100 tool","4bb13d23:L10113 agent","4bb13d23:L10161 agent"],"by":["claude-code"]} -->

## F-memory-2331 Offer-only detector for plain forget asks missed the lead's bars twice
Tried: an offer-only detector for plain forget asks (it deletes nothing; it offers the sheet when the strict grammar did not fire). Draft 2 was frozen (sha256 dd7704f9…) and run once on a fresh blind set (sha256 7e27b86c…, 40 asks, 40 look-alikes). Result: offers on 28 of 40 asks (bar 32 or more) and on 3 of 40 look-alikes (bar 4 or fewer). Misses: verb-last phrasing ("…, wipe it", "lose that") and "get X out of your memory". Draft 2 scored 40/40 and 0/40 on the spent development set, which is overfit. Worked instead: not built under the lead's rule; KNOWN_ISSUES says a plain ask in other words gets no offer.

<!-- librarian {"since":"2026-12-13","evidence":["4bb13d23:L10181 tool","4bb13d23:L10204 tool","4bb13d23:L10211 tool","4bb13d23:L10219 agent"],"by":["claude-code"]} -->
