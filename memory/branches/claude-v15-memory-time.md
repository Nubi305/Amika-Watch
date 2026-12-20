---
title: Notes from branch claude/v15-memory-time
type: branch-notes
branch: claude/v15-memory-time
---
# Notes from branch `claude/v15-memory-time`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-4100 Each fact stores the turnid it came from (learnfrom takes turnid; brain.py passes turn.turnid)
Decision: each fact stores the turn_id it came from (learn_from takes turn_id; brain.py passes turn.turn_id). A contradiction closes the old fact's window (history row with valid_from, turn_id, why 'changed') instead of deleting it, so she can answer 'where did I live before?'. Why: the brief docs/briefs/memory-time.md: "A contradiction closes the old fact's window instead of deleting it, so she can still answer 'where did I live before?'". Rejected: deleting the old fact (the brief rules it out).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L61 tool","f14121cb:L394 agent","f14121cb:L436 tool","f14121cb:L439 agent"],"by":["claude-code"]} -->

## D-4101 Recall reads closed windows for 'before' questions (BEFORESTEMS from 'before used previous…
Decision: recall reads closed windows for 'before' questions (_BEFORE_STEMS from 'before used previous previously formerly former old'), and a fact matches a question at score >= 6 so that 'What was my old job?' reaches a fact about 'work'. Why: test 'What was my old job?' returned no fact at score >= 10 (assert 'No longer true (until 2026-11-10): About his work...' in 'What you remember about him:...' (unverified) failed). Rejected: keeping threshold 10.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L642 tool","f14121cb:L647 agent","f14121cb:L652 agent"],"by":["claude-code"]} -->

## F-general-4100 Running testkit/evals baseline with --brain swift (unverified) without a mind URL: every turn…
Running `testkit/evals` baseline with --brain swift (unverified) without a mind URL: every turn failed with `MindError: llama-server answered 404: 404: Not Found` (WEEK errors 60; memory-long learn-off swift run gave invented_rule 20). Adding `--mind-url echo` to the swift brain command (with `--brain-exe` pointing at AmikaCore/.build/debug/amika-phone-turn) makes the model-free run work: memory-long in_prompt 21/22, follow-up offered 8/8, week errors 0.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L287 tool","f14121cb:L305 tool"],"by":["claude-code"]} -->

## F-general-4101 swift build --build-tests in AmikaCore/ failed with error: duplicate attribute at…
`swift build --build-tests` in AmikaCore/ failed with `error: duplicate attribute` at MemoryStore.swift:712 (learn(key:kind:text:...) (unverified)) after a doc comment was added above a second `@discardableResult`. Fix: keep one `@discardableResult` line. Build complete after the fix (269 s).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L562 tool","f14121cb:L566 tool","f14121cb:L570 agent"],"by":["claude-code"]} -->

## D-4102 memory-time: facts keep a window and a source turn; closed windows in fact_history with why
Facts gain turn_id, valid_from, sure (suspected/confirmed/established), seen, used, used_at, checked_at; one SQL upsert shared word for word by memory.py FACT_UPSERT and MemoryStore.factUpsert. A correction, contradiction or nightly close writes fact_history with valid_from, replaced_at (= valid_until), turn_id and why (changed/retired/merged/settled). No valid_until column on facts and no deleting past events: an event's window is its event_on and the follow-up thread is the 'ask once, then archive'. why(key) feeds the memory screen. Details: docs/MEMORY_TIME.md.
Why: Brief memory-time: validity windows in her SQLite store, both ports in parity; no valid_until column, so recall of past

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4103 memory-time: her promises are read from her recorded replies; only id marks are stored
promises() reads her reply sentences (MemoryRules.promise / memory.py _PROMISE, at most 2 a reply) from turns of the last 30 days; promise_marks(turn_id, n, state raised|done, at) holds what became of each. due_promise: oldest open from 12 h after, none after crisis words; Swift also skips flagged turns (R-2200). The proactive gate has not landed: due_promise/mark_promise/promise_line are its API, nothing raises a promise by itself yet.
Why: So Forget, Delete All, barge-in and Undo handle promises with their turn, and no new table holds her words

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-4104 memory-time: nightly pass as BGProcessingTask, settled not expired, merged copies filed under the survivor
nightly() in both ports: closes follow-ups said 30 days ago as settled (no new state), settles learned home/work facts naming a value the person changed later (drawn before the change), folds same-word said/learned facts into the first said (counts summed; the copy's history row is filed under the survivor's key so forget takes it), drops orphan promise marks, writes meta nightly_at. iPhone: MemoryNight (AmikaCore) + AmikaPhone/Services/MemoryNightTask.swift, BGProcessingTask 'amika-memory-night' from 03:00, requiresExternalPower, at most once in 20 h. Not measured: time/battery on device.
Why: A new thread state would break readers (_THREAD_STEP, the cap's order); a merged copy under its own key would survive 'f

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-memory-4100 memory-time S1+S2 pushed and merged with the lead's take sheets; parity 0 mismatches
memory-time S1 and S2 pushed at a1bed42 and merged as 24ec074 with the lead's take sheets; Compile 50501295389 succeeded. S3 (promises), S4 (nightly pass and BGProcessingTask) and S5 (memory screen) are built in both the Python and Swift ports: parity 0 mismatches (brain 1617 calls, evals 2400); model-free evals identical to the baseline in both ports. S3-S5 are not pushed yet; the gate on 8adce9a was running.

<!-- librarian {"since":"2026-12-19","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-4105 memory-time: a recall's use counts are written in one statement, not one UPDATE per fact
Decision: a recall's use counts are written in one statement in both ports, UPDATE facts SET used = used + 1, used_at = ? WHERE key IN (...) (unverified), not one UPDATE per fact.
Why: after the S3–S5 merge the Swift memory-long recall_ms median rose from 20.35 ms to 33.75 ms (max 34.6 to 56.6) against the tree before S3. The one-UPDATE-per-fact write was the added cost. Parity stays 0 mismatches. The post-fix Swift timing is not read yet.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1747 tool","f14121cb:L1760 agent","f14121cb:L1765 agent","f14121cb:L1809 agent"],"by":["claude-code"]} -->

## D-4106 memory-time: brain.py merge keeps the lead's words path and adds the turn link
Decision: when merging the lead's claude/epic-brown-wgr4lg into claude/v15-memory-time, brain.py keeps the lead's `words` path and adds the turn link: `self.store.learn_from(words, turn_id=turn.turn_id)` then `self._take_name(stated_name(words))`.
Why: the lead's version filters out a refused pet-name ask; memory-time facts need turn_id (D-4100).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1690 tool","f14121cb:L1694 agent","f14121cb:L1695 agent","f14121cb:L1702 agent"],"by":["claude-code"]} -->

## D-4107 memory-time: S3, S4 and S5 go into one commit with one gate run
Decision: S3 (promises), S4 (nightly pass) and S5 (memory screen) are folded into one commit and one gate run, not a gate per step.
Why: each full gate runs about 35 minutes (gate-s3 real 35m7.828s, exit 1 on FableRound20ImportTests, then one commit re-gated).

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1557 tool","f14121cb:L1583 agent","f14121cb:L1595 agent","f14121cb:L1614 agent"],"by":["claude-code"]} -->

## F-memory-4101 tools/memory_vectors.py --check fails after an edit to the SCHEMA SQL text
Editing a comment inside `SCHEMA` in amika-brain/amika_brain/memory.py made `tools/memory_vectors.py --check` report: "evals.json: differs, first at testkit/evals/tests/test_memory_long.py::test_a_whole_run_seeds_through_her_brain_asks_and_scores[off] op 394 (seed_sql)". The evals record the SQL text. Fix: re-record with `tools/memory_vectors.py`, then `--check` printed "the same as a fresh recording".

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1596 tool","f14121cb:L1602 agent","f14121cb:L1704 tool"],"by":["claude-code"]} -->

## F-tests-4100 FableRound20ImportTests checks the exact table set of a memory export
`AmikaCore/Tests/AmikaCoreTests/FableRound20ImportTests.swift` asserts `Set(tables) == Set(["turns", "facts", "fact_history", "threads", "meta", "sqlite_sequence"] + MemoryStore.forgetTables)`. Adding the `promise_marks` table failed the gate step `FAILED: AmikaCore swift test`. Fix: add "promise_marks" to the set; then 10 tests pass. Any new memory table needs this set updated.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L1557 tool","f14121cb:L1566 agent","f14121cb:L1577 agent","f14121cb:L1578 tool"],"by":["claude-code"]} -->

## F-tools-4100 Chained sleep with tail or grep ran fine in this session
In this session sleep 240; tail -5 ... (unverified) (L853), sleep 420; tail ... (unverified) (L901), sleep 480; grep ... (unverified) (L920), sleep 590; grep ... (unverified) (L1641), sleep 595; grep ... (unverified) (L1651, L1655) and sleep 540; grep ... (unverified) (L1659) all returned output, with timeouts up to 600000 ms. This does not match the blanket block in F-tools-2503; the refusals recorded there were other cases. Not resolved.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L853 agent","f14121cb:L855 tool","f14121cb:L901 agent","f14121cb:L920 agent","f14121cb:L1641 agent","f14121cb:L1651 agent","f14121cb:L1659 agent","f14121cb:L1661 tool"],"by":["claude-code"]} -->

## F-tools-4101 check_all.sh in a background run finished at about 35 minutes; the 30-minute stop is not confirmed here
Background `check_all.sh` runs (gate-s3 `real 35m7.828s`, `exit 1`; gate-s35 `exit 0` after about 35 minutes) ran to completion. An earlier gate (gate-s12) was reported to hit the 30-minute background limit in its last step (AmikaCore swift test, L928). So F-tools-3001's 'stopped after 30 minutes' is not confirmed by these runs; the last step was re-run on its own in the background with a 3600000 ms timeout.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L928 agent","f14121cb:L935 agent","f14121cb:L1557 tool","f14121cb:L1661 tool"],"by":["claude-code"]} -->

## F-memory-time-4100 MemoryUITests testMemoryAuditAtTheLargestTextSize fails: no fact row on screen at XXXL
Compile 50522203813 (claude/v15-memory-time fd1e9c8, probe AmikaPhoneUITests/MemoryUITests): 10 passed, one failed: testMemoryAuditAtTheLargestTextSize, MemoryUITests.swift:37 'no fact on the memory screen'. Its screenshot (phone-memory-xxxl) shows the demo banner, the search field and the 'She may still hold this in other words' note filling the screen; openFromSettings waits 10 s for a memoryFact without scrolling, and List does not create rows off screen. The memory-time promises section is not on that screen (empty in the seed) and that header predates the branch (d46a40d), so the cause is not this branch. No earlier run of this test was found in recent ci.yml or Compile runs, so whether it ever passed is not measured. Fix (not done): swipe up in openFromSettings until a fact exists, as openFromHome does.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-memory-time-4101 memory-time recall time after S1–S5 (memory-long recall_ms, model-free, Linux)
Measured on claude/v15-memory-time at 0d05dca and fd1e9c8 against the pre-memory-time tree 9d7432c, old and new run in turn, two runs each, seed 1. Swift median: old 23.55 and 25.0 ms, new 28.1 and 31.9 ms (max old 39.9/52.4, new 65.5/44.5). Python median: old 1.75 and 1.95 ms, new 3.2 and 3.35 ms. in_prompt was 21 in every run. The one-write use-count change (D-4105) did not visibly reduce the extra time. An earlier timing had shown old at 19.85/19.3 ms (Swift) and 1.4/1.4 ms (Python), on a less busy machine. Not measured on a phone.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L2011 tool","f14121cb:L2016 agent","f14121cb:L2247 agent"],"by":["claude-code"]} -->

## D-4108 ITSAppUsesNonExemptEncryption set to NO (D-64800)
Decision: ITSAppUsesNonExemptEncryption is NO, set by the lead as D-64800.
Why: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L2308 tool"],"by":["claude-code"]} -->

## F-ship-4100 App Store Connect rejects Apple product names in App Intent text (ITMS-90626)
App Store Connect dropped TestFlight builds 15-21 because an App Intent description said 'iPhone' (ITMS-90626). The lint `.github/scripts/lint_intent_text.py` fails on Apple product names in App Intent text. Say 'phone' and 'watch' instead. It passes on `claude/v15-memory-time` at 3f61aef.

<!-- librarian {"since":"2026-12-19","evidence":["f14121cb:L2308 tool","f14121cb:L2326 agent","f14121cb:L2327 tool"],"by":["claude-code"]} -->

## F-memory-time-4102 F-memory-time-4100 fixed: MemoryUITests scrolls to the first fact; Compile 50568679767 green
MemoryUITests.openFromSettings now swipes up (at most 6 times, 5 s wait each) until the first memoryFact exists. At 68152bd (gate exit 0), Compile 50568679767 succeeded with the probe AmikaPhoneUITests/MemoryUITests: all 11 tests passed, testMemoryAuditAtTheLargestTextSize included.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-4109 A flagged turn's recall runs with calm off: no check line, no follow-up, no check mark
Decision: when the crisis screen flags a turn, her recall runs with calm=false. That gives no check line, no follow-up and no promise mark for that turn. The crisis verdict is passed into recall before recall runs (memory.py recall, brain.py, BrainTurn.swift, testkit PipeStore.recall).
Why: the review of d80df2d (MUST 1). The Swift turn decides crisis after it has already asked memory for her context, so recall could still write a check line for flagged words.
Rejected: deciding from the message words alone; a greeting counts only when it stands alone, so words of crisis can't reach the follow-up path through the message itself (see the finding on greetings).

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2549 agent","f14121cb:L2608 agent","f14121cb:L2615 agent","f14121cb:L2674 agent","f14121cb:L2631 agent","f14121cb:L2886 agent"],"by":["claude-code"]} -->

## D-4110 A dated follow-up stays open until three days after its day
Decision: the nightly pass closes a dated follow-up only once DATED_DAYS_AFTER (3) days after its day have passed. Undated ones keep their existing rule. docs/MEMORY_TIME.md says so.
Why: the review of d80df2d (MUST 2): "the nightly pass must keep a dated follow-up open until three days after its day" (L2587).

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2587 agent","f14121cb:L2599 agent","f14121cb:L2721 agent"],"by":["claude-code"]} -->

## D-4111 A flagged turn's words show on no screen
Decision: no follow-up quotes words from a turn the crisis screen flagged, late or not, and why() shows no turn for a flagged turn. The flagged-turn keys are read from flagged_turns and excluded from the follow-up and why() queries.
Why: the crisis audit's hole 11 in the review of d80df2d: the memory screen's Fix and the why screen quoted words from flagged turns (L2533, L2649, L2813).

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2533 tool","f14121cb:L2649 agent","f14121cb:L2813 agent"],"by":["claude-code"]} -->

## D-4112 Promises are not claimed as raised until SpeaksFirst wires due_promise
Decision: the memory screen footer for promises says she does not yet bring them up. SpeaksFirst does not ask due_promise and does not mark one raised yet.
Why: no slot of SpeaksFirst asks due_promise or marks one raised (L2762 to L2773), so the screen must not claim she does (the review's MUST 5).
Rejected: wiring her promises into the proactive gate in this round; that is still to do.

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2737 agent","f14121cb:L2738 agent","f14121cb:L2762 agent","f14121cb:L2773 agent"],"by":["claude-code"]} -->

## F-memory-time-4103 A greeting counts only when it stands alone
follow_up_moment(message) returns 'greeting' only for a bare greeting: 'Hi!' is a greeting, but "Hi. I can't go on.", "Hi! I can't go on.", 'Morning, I feel hopeless' and 'hey, I want to die' return None. So words of crisis never reach the follow-up path through the message itself; only calm=False covers the flagged turn. The first version of the test (a greeting with crisis words) passed on the old memory.py, so it did not test the fix and was rewritten.

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L2877 agent","f14121cb:L2882 tool","f14121cb:L2886 agent","f14121cb:L2872 tool","f14121cb:L2876 agent"],"by":["claude-code"]} -->

## F-memory-time-4104 MemoryUITests XXXL audit: element-less Dynamic Type/Text clipped failure once; now through steadyAudit
Compile 50584727188 (b263b00) failed testMemoryAuditAtTheLargestTextSize on two element-less issues (Dynamic Type unsupported, Text clipped); the element seen at evidence was gone at the audit 73 s later. 956111c moved that test to AuditRules.steadyAudit; Compile 50589784888 green, all 12 MemoryUITests passed, but the XXXL audit found 0 failures on its first attempt, so the retry was not exercised: whether it was a flake or is cured is not measured.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-4113 Closed windows reach her prompt only while she still holds their fact
Decision: a closed window reaches her prompt only while she still holds its fact; forgetting the fact also removes its history from the prompt.
Why: memory-time review d80df2d MUST 3 (commit subject at L3122; summary at L3370).

<!-- librarian {"since":"2026-12-20","evidence":["f14121cb:L3122 agent","f14121cb:L3370 agent"],"by":["claude-code"]} -->
