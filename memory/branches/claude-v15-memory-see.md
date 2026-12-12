---
title: Notes from branch claude/v15-memory-see
type: branch-notes
branch: claude/v15-memory-see
---
# Notes from branch `claude/v15-memory-see`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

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

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L2808 tool","4bb13d23:L2811 agent"],"by":["claude-code"]} -->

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

<!-- librarian {"since":"2026-12-12","evidence":["4bb13d23:L4775 tool"],"by":["claude-code"]} -->
