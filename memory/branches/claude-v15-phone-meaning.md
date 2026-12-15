---
title: Notes from branch claude/v15-phone-meaning
type: branch-notes
branch: claude/v15-phone-meaning
---
# Notes from branch `claude/v15-phone-meaning`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2517 Recall by meaning: the floor chosen on set A is union@0.60,K3,own
Decision: recall by meaning uses words ranking plus meaning at a 0.60 floor, K=3, with the owner check: `union@0.60,K3,own`. It was chosen on blind set A before set B was run.
Why: "chosen on set A before set B was run (docs/MEANING.md)" (commit message 9569a42).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3564 tool","119471bb:L3574 agent","119471bb:L3575 tool"],"by":["claude-code"]} -->

## D-2518 Wiring hooks are built and tested in a scratch worktree before the owners get their lines
Decision: the hook lines for phone-memory and phone-turn are compiled and tested in the scratch worktree `/tmp/claude-0/s/704288981835/scratchpad/hooks` (branch `scratch/meaning-hooks`, never pushed) before the exact lines go to the owners.
Why: "so the lines I send the owners are compiled and tested first".
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3460 agent","119471bb:L3470 agent"],"by":["claude-code"]} -->

## D-2519 MeaningEncoder.query is @concurrent async; MeaningNear.near is async
Decision: MeaningEncoder.query is `@concurrent` and async, waiting with Task.sleep so it is cancellable; MeaningNear.near is async; the synchronous query is private. A test (aQueryNeverHoldsItsCallersActor) checks that a query does not hold its caller's actor.
Why: reviewer item 68-6: MeaningEncoder.query sleeps up to 200 ms on the caller's thread; nothing keeps its caller off the main actor. Make that impossible by type or by test.
Rejected: keeping the synchronous query with Thread.sleep: swift build error 'class method sleep is unavailable from asynchronous contexts'.
Why: the async conversion does not depend on hook A, so it goes on this branch.
Why the test uses a test-owned actor as the caller: on Linux the main actor does not serialize the way the test assumed, so the earlier test had no teeth.
Why the test was checked against a blocking variant: it fails there (caller's actor held 273 ms) and passes on the real code.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L3939 tool","119471bb:L3979 tool","119471bb:L3983 agent","119471bb:L4005 agent","119471bb:L4006 tool","119471bb:L4015 agent","119471bb:L3944 agent","119471bb:L4004 agent","119471bb:L4014 agent"],"by":["claude-code"]} -->

## D-2520 Recall proposals: floor 0.60, owner check, at most three rows beyond words
Decision: the recall proposer takes meaning's rows at closeness 0.60 or more, passes the owner check (a meaning-only row goes only when its owners are the ask's or the ask names none), and takes at most MemoryProposal.most (3) rows beyond the rows words chose. A proposed row never takes a word row's place. Chosen setup: union@0.60,K3,own.
Why: chosen on set A before set B was run (probe design, union keeps words' answer and adds meaning's).
Rejected: own+strict: passes the near-miss bar at 14, but drops shares-no-word to 11/30 on set B.
Why union keeps the words' answer: with every fact proposed, patch 1 was asked over 590 recorded recalls and added 1641 lines while pushing out none of the rows words had picked.
Why the chosen setup stands despite missing the look-alike bar by one row: the reviewer's held-back set decides, and if it misses, meaning stays off and recall stays words-only.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L3805 agent","119471bb:L3850 tool","119471bb:L4038 agent","119471bb:L4093 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2509 Meaning vectors match the Bridge on the real model files (Linux release, round 3 with the yield)
On the real model files, a Linux release run of the phone-meaning tree (8b35bf0) gave `MEANING_PARITY real files: 222 texts, lowest cosine to the Bridge's 0.99999976, windows differ 0` and `MEANING_SCREEN_BITS real file: 222 texts, values differ 0`. Same numbers as before the yield change, so the yield changes no vector and no screen verdict. Test run: 2 tests in 1 suite passed after 177.620 seconds.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3165 tool","119471bb:L3171 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2510 Blind recall sets A and B: word ranking results and the check's word-overlap order
Set A (fda5ee1, 160 rows, 90 asks): words shared 20/20, no_shared 4/30, first 2. Meaning alone at 0.65: shared 19/20, no_shared 6/30. Set B (10c497c): words shared 20/20, no_shared 5/30, first 1; meaning@0.60 no_shared 12/30. Both are Linux numbers, not phone measurements.
The word-overlap check depends on order: 'was' with its trailing s stripped becomes 'wa', which is not in the ignore list; apply the ignore list both before and after stripping (writer_b/check_preignore.py).

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3490 tool","119471bb:L3507 subagent","119471bb:L3575 tool","119471bb:L3516 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2511 Probe test asks must avoid words in the memory synonym groups
A probe test ask 'when does the pup get checked' failed (assert [0] == []): 'pup' is in the dog synonym group, so the words column hands the row. Fixed by rewording the test asks; 'which morning is the creature examined' passes (3 of 3). Synonym groups come from the memory synonyms in AmikaCore/Sources/AmikaCore/BrainRules.swift (memorySynonyms).

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3372 tool","119471bb:L3377 agent","119471bb:L3383 tool","119471bb:L3392 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2512 MemoryParity with the proposals hook: 0 mismatches; displacement test catches a wrong order
With the proposals hook (empty by default): MEMORY-PARITY brain 1410 store calls, 0 mismatches; MEMORY-PARITY evals 2400 store calls, 0 mismatches; 8 tests in 2 suites passed.
The proposal test (MEMORY-PROPOSALS) with every fact proposed: 174 recalls, 283 lines added, 0 displaced. With the proposal block moved ahead of the word ranking it reported 90 displaced and the test failed: "Expectation failed: (p.calls > 0 → true) && (p.displaced.isEmpty → false)". The code was put back.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3603 tool","119471bb:L3608 tool","119471bb:L3625 tool","119471bb:L3628 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2513 Recall set B: chosen setup misses the look-alike bar by one
On held-back set B the chosen union@0.60,K3,own: shared 20/20 (bar 20/20), shares-no-word 16/30 (bar 16), nothing-on-topic 4/20 (bar at most 14), near-miss look-alikes 15/20 against words alone 14/20 (bar: no more than words). Missed by 1. Set B was run once; not tuned on.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3805 agent","119471bb:L3850 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2514 Owner check does nothing at floor 0.60 on sets A and B
At floor 0.60 the owner check changes no count on set A or set B; near-miss asks at the chosen setup block 0 rows on both. At other floors it fires: set A floor 0.55 no_shared 25 to 24; set B floor 0.55 no_shared 23 to 22; set B z3.0 no_shared 17 to 16. It is a guard at 0.60, not a measured gain.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3875 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2515 Python probe's canonical relation words differ from what a reader expects
tools/meaning_recall_probe.py _canon (memory.py synonyms) maps: mum to dad, mother to ma, mom to ma, sister to sis, friend to buddy, brother to bro, best friend stays best friend. A Swift owner test that passed raw relation words failed until it used canonical forms.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4087 tool","119471bb:L4077 tool","119471bb:L4093 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2516 Swift proposer matches the Python probe on set A
With the real screen file and factors (release build, about 16 s), the Swift MeaningRecall proposer gave the same rows as tools/meaning_recall_probe.py --proposals on blind set A: 90 asks, 0 differ, largest closeness gap 5.1379204e-05.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4202 tool","119471bb:L4205 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2517 A @MainActor test of query does not block on Linux; a test-owned actor does
Tried: a test asking query from @MainActor (aQueryFromTheMainActorNeverHoldsIt) passed on the blocking variant too (0.32 s, query on main=false), so it had no teeth. Worked: a test-owned actor Caller asking the query: the blocking mutant held the caller's actor 273 ms and failed the 150 ms limit; the real code passed.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3994 tool","119471bb:L4000 tool","119471bb:L4005 agent","119471bb:L4006 tool"],"by":["claude-code"]} -->

## F-tools-2507 Bash tool moves commands past 120 s to background
Replaces F-tools-39.

A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 600 s foreground limit and was moved to the background (ID: b2soo8x6l), and the tool said to read the output file rather than start a second copy. The output then showed 'Test run with 3 tests in 1 suite passed'. Read the output file with Read, or wait for the notice.
Corrected 2026-12-13 by the self-check (L4149, L4225); it said: "A Bash call running `swift test --filter HomeBisect` in AmikaCore did not finish within the 120 s limit: the tool said "Command did not complete within its 120s timeout and was moved to the background (ID: b2soo8x6l)" and to read the outpu…"

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4149 tool","119471bb:L4225 tool"],"by":["claude-code"]} -->

## F-tools-2508 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L3749 agent","119471bb:L3750 tool","119471bb:L4259 agent","119471bb:L4420 agent"],"by":["claude-code"]} -->

## D-2521 The recall time-limit test asserts that a late query gives no proposals, not a wall-clock time
Decision: the test checks that a query not read in time gives no proposals, even though reading it would have given one, and fails if the limit is removed. Its time bar is a loose 2 s, there only to catch a hang. The query may wait 4 times the turn's limit (within * 4) and a timer decides.
Why: under the full parallel suite the wall-clock check took 2.345 s against 0.06 s alone, because the 4 shared threads were busy with other tests; her turn would be held up the same way.
Rejected: a 150 ms wall-clock assertion.
Why: the test was checked both ways: it fails without the race and passes with it.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L4453 agent","119471bb:L4459 tool","119471bb:L4463 agent","119471bb:L4470 tool","119471bb:L4500 agent","119471bb:L4478 agent"],"by":["claude-code"]} -->

## D-2522 Recall takes at most 3 meaning rows beyond what words chose; the proposer offers its top 3 until hook A carries the cap
Decision: the measured setup takes K = 3 meaning rows beyond the words' choice. Until phone-memory's hook A carries that cap, MeaningRecall offers only its top 3 rows, which is never more than the measured setup.
Why: the first patch took every proposal that fit, and the measured setup adds at most 3. The lead's hook A (b438e069) landed without the cap.
Rejected: taking every proposal that fits (patch 1 as first sent).

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4248 agent","119471bb:L4444 agent","119471bb:L4500 agent"],"by":["claude-code"]} -->

## D-2523 The Delete All tripwire reads wipeThisPhone(), where Delete All wipes her memory
Decision: the second tripwire checks wipeThisPhone() for PhoneHerMind.shared.wipe() and PhoneMeaning.forgetAll(). It fails if the forget line is removed.
Why: the wipe is in wipeThisPhone(), which Delete All calls; deleteAllMyData's own body does not contain PhoneHerMind.shared.wipe() (checked: False).
Rejected: pointing the tripwire at deleteAllMyData.
Why: the first tripwire was confirmed to trip without phone-memory's export line, and the export line was then put in by hand on the local tree to confirm the tripwire passes, so both tripwires were shown to have teeth.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L4343 tool","119471bb:L4352 tool","119471bb:L4356 agent","119471bb:L4358 tool","119471bb:L4372 tool","119471bb:L4365 agent","119471bb:L4371 agent","119471bb:L4375 agent"],"by":["claude-code"]} -->

## D-2524 Phone-meaning edits no phone-memory or phone-turn files; lines for them go to the lead
Decision: this worker changes only its own files. Lines for phone-memory's or phone-turn's files go to the lead, who merges them.
Why: the lead's instruction in its cross-session message: "edit none of phone-memory's or phone-turn's files (lines for them come to me)".

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4416 tool"],"by":["claude-code"]} -->

## D-2525 The recall proposer never sends a NaN closeness
Decision: MeaningRecall never proposes a row whose closeness is NaN. A test covers it: `c >= floor` is false for NaN.
Why: phone-memory's note on hook A: a NaN closeness would make recall's sort unspecified. The lead also asked for no NaN closeness.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4336 agent","119471bb:L4416 tool"],"by":["claude-code"]} -->

## D-2526 A running gate is stopped and restarted after each lead merge that moves the branch
Decision: when the lead's branch moves under a running check_all, stop the run, merge, and start a new full gate on the merged tree.
Why: the lead's daef3245 (lint) and b438e069 (hook A) would have made the running gate stale (L4258, L4419).
Why: the lead wanted daef3245 merged before the full gate, so the running gate was already stale before hook A landed.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L4258 agent","119471bb:L4259 agent","119471bb:L4419 agent","119471bb:L4420 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2518 The Swift recall proposer matches the Python probe on both blind sets
On blind set A and blind set B, 90 asks each, the Swift proposer proposes the same rows as the Python probe's chosen setup. Output: MEANING_RECALL_PARITY 90 asks, 0 differ, largest closeness gap 5.477667e-05 (set A, then set B). The check reads the real model files, so it is skipped where they are absent; the files never enter git.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4279 tool","119471bb:L4286 agent","119471bb:L4248 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2519 Mum and mother count as different owners in the recall owner check
In Python's `_canon` and in the Swift port, "mum" and "mother" are different owners. This is kept on purpose because it is part of the setup that was measured; the lead is to be told.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4248 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2520 The fill tripwire trips until phone-memory's export line blanks the vectors
nothingMakesVectorsWhileTheExportCarriesThem() failed with: Expectation failed: (makers → ["AmikaPhone/Services/PhoneMeaning.swift:72", "AmikaCore/Sources/AmikaCore/MemoryStore.swift:1547"]).isEmpty → false, at MeaningFillTripwireTests.swift:47. Adding `try copy.query("UPDATE facts SET vec = NULL")` by hand to the local tree made the 11 meaning tests pass.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4337 tool","119471bb:L4365 agent","119471bb:L4367 tool"],"by":["claude-code"]} -->

## F-tests-2501 The meaning recall time-limit test failed under the full parallel suite when it checked wall-clock time
Tried: a test that a query not read within 60 ms gives no proposals, checking the elapsed time under 150 ms. Under the full run `swift test --filter "Meaning|MemoryParity|CrisisScreenGate"` on this 4-thread machine it failed with: Expectation failed: (ContinuousClock.now - start → 2.345271083 seconds) < (.milliseconds(150) → 0.15 seconds). Run alone it passed in 0.06 s.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4453 agent","119471bb:L4459 tool"],"by":["claude-code"]} -->

## F-tools-2509 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-63901.

Replaces F-tools-2403.

Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other……

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4259 agent","119471bb:L4420 agent"],"missed":["2026-12-13 known_failure"],"by":["claude-code"]} -->

## D-2527 A read that loses to her turn's timer is cancelled and keeps nothing
Decision: when her turn's timer beats the query, the query is cancelled, its task must not write a vector or touch the ranker afterwards, and the proposer returns only after it has stopped. The read now stops at the next layer of the window it is reading.
Why: the lead's note on the proposer: the query's task must be cancelled and must not write a vector or touch the ranker afterwards; a 60 ms overshoot of 85 ms on Linux (L4618) also made the stop need to be sooner.
Unsure (self-check): The note says a 60 ms overshoot of 85 ms, but L4618 shows a maximum of 84.95 ms against a 60 ms wait, which is an overshoot of about 25 ms, not 60 ms. The transcript: "max 84.95 ms" (L4618).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L4510 tool","119471bb:L4553 agent","119471bb:L4618 tool","119471bb:L4623 agent"],"by":["claude-code"]} -->

## D-2528 Tripwire 2 names the file, function and line phone-turn must add
Decision: the phone-meaning tripwire records a plain message naming the file, the function and the exact line phone-turn must add (for wipeThisPhone and memoryReplaced), pointing at docs/meaning-hooks/3-phone-turn-app-lines.md.
Why: the lead's note (cross-session message L4510): tripwire 2 reads source text of app files, so make sure it fails with a plain message naming the file and the missing call, since phone-turn will be the one to meet it.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4510 tool","119471bb:L4548 tool","119471bb:L4553 agent"],"by":["claude-code"]} -->

## F-build-2507 Issue.record with a string concatenation fails to compile in Swift tests
Error: referencing operator function '+' on 'Sequence' requires the types 'String.Element' (aka 'Character') and 'String' be equivalent. Fixed by building the message as a let String with the interpolation and calling Issue.record(Comment(rawValue: message)).

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4519 tool","119471bb:L4526 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2521 Recall by meaning on Linux (release): reading the question takes about the whole 60 ms wait
Measured on Linux only, release build, real model files (not the phone). Fill: 61.36, 51.67 and 54.03 ms per fact (3 runs of 64, batches of 8). Proposals over 2000 facts with the ask read as her turn does: p50 61.86 ms, p95 83.17 ms, max 84.95 ms; 31 of 50 at or over the 60 ms wait. Ranking alone (ask read before): p50 3.25 ms, p95 3.83 ms. Facts per turn in phone-memory's eval recordings: 0.72 average, max 3. The iPhone figures are not measured.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4618 tool","119471bb:L4639 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2522 Seeded vectors look free when measured by resident memory
Tried: measuring the memory of 2000 vectors seeded into a fresh ranker reported +24 KiB resident. Wrong: the seeded vectors shared storage with arrays the fill had already made. Worked: count vectors read back fresh from the store; that gives about 3000 KiB of numbers for 2000 vectors (2000 x 384 floats).

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4618 tool","119471bb:L4639 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2523 MeaningRecall Linux release timing (not the phone)
On Linux release with the real files (task b121iabp2, exit 0): MEANING_RECALL_TIME fill 59.97, 51.75, 49.26 ms a fact (3 runs of 64, batches of 8). Proposals over 2000 facts with the ask read now: p50 60.16 ms, p95 61.68 ms, max 61.83 ms; 25 of 50 at or over the 60 ms wait. Ranking alone (ask read before): p50 2.77 ms, p95 4.46 ms. MEANING_RECALL_MEMORY linux: 2000 vectors read and seeded give resident +6392 KiB (2000 x 384 floats = 3000 KiB of numbers). Phone and Apple numbers are not measured.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4655 tool"],"by":["claude-code"]} -->

## D-2529 Recall caps the proposed rows at K = 3; the proposer offers up to 16
Decision: recall takes at most `MemoryProposal.most` (3) proposed rows beyond the rows words chose; the proposer offers up to `MeaningRecall.offered` = 16, best first.
Why: phone-memory's cap 4533cab5 on the lead at 90dcb22e (MemoryProposal.most = 3, 590 recalls, 0 displaced) moved the limit into recall, so the proposer can offer more and recall takes the K = 3.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4855 tool","119471bb:L4867 agent","119471bb:L4868 agent","119471bb:L4909 agent"],"by":["claude-code"]} -->

## D-2530 Full gate stopped and the lead's 90dcb22e merged before testing further
Decision: stop the running full gate (b3ghasv6q) and merge origin/claude/epic-brown-wgr4lg at 90dcb22e before testing further.
Why: the lead pushed 90dcb22e while the gate ran, which made it stale; the lead's message said: "Merge it, raise the offer, gate, push [skip ci], then your REQUEST line for one Compile."

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4841 agent","119471bb:L4842 agent","119471bb:L4845 tool"],"by":["claude-code"]} -->

## F-build-2508 A merge during a release build stops the timing run with no numbers
The release timing run (task b1r2t72t9) produced no numbers: the merge of origin/claude/epic-brown-wgr4lg changed a source file while the test was building, so the run stopped. Re-run the timing after the merge with no source edits during the build.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4928 agent","119471bb:L4845 tool"],"by":["claude-code"]} -->

## F-build-2509 check_all removes AmikaCore/.build after package-source merges
The lead's check_all has a 'swift build folder' step (F-build-112): when a merge since the last build changed AmikaCore's package sources, it removes AmikaCore/.build by itself, so no hand cleaning is needed. The first run after such a merge does one clean build.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4833 tool"],"by":["claude-code"]} -->

## F-ci-2504 Compile's Mac job cannot give the Apple meaning timing without model-file steps
The Compile workflow's Mac test job runs a debug build without the crisis screen or meaning factors file, so MeaningRecallTimingTests prints its 'not measured' line there. A real Apple number needs model-file steps like the CRISIS_SCREEN_FILE export in .github/workflows/intel-mac.yml (line 541) added to the Compile workflow. The agent proposed this to the lead and did not edit the workflow.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4766 tool","119471bb:L4827 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2524 Meaning recall costs measured on Linux (not the iPhone)
Measured on Linux (4 cores, release build, real files; MeaningRecallTimingTests): filling takes 50 to 60 ms a fact (49.3, 51.8, 60.0 ms over three runs of 64, batches of 8); 2,000 facts add 6.4 MB of memory; 25 of 50 asks hit the 60 ms limit and went by words alone. Not measured: all of this on the iPhone; first sound with and without meaning; battery and heat.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4801 agent","119471bb:L4827 agent"],"by":["claude-code"]} -->

## F-build-2510 AmikaCore's test build takes about 260 s on this Linux PC
Replaces F-build-2600.

`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background. The Bash tool's foreground maximum is 600 s, so a 260 s build fits in a foreground run, but a background run with its output file read afterwards is still the safer choice.
Corrected 2026-12-13 by the self-check (L4796); it said: "`swift build --build-tests` in AmikaCore/ on this Linux PC printed `Build complete! (260.23s)` when run in the background. A foreground run piped to grep hit the Bash tool's 120 s limit and was moved to the background; use a background run…"

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4796 tool"],"by":["claude-code"]} -->

## D-2531 aQueryNotReadInTimeGivesNoProposals is decided by its empty result, with a 600 s ceiling
Decision: the test is decided by its empty result. With the query held and no time limit, the read would propose the row, so an empty result proves the limit worked. The time bound is only a 600 s ceiling.
Why: the full parallel run waited 32.475478883 s against a 2 s limit; the project's test-wait rule (R-97200) requires a 600 s ceiling, never a few seconds.
Rejected: keeping the 2 s wall-clock bound.
Why: the test's real checks passed (no proposals, and no vector kept for the ask); the 2 s limit was the only thing failing, because the test machine's 4 threads were busy with other tests during the full parallel run.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["119471bb:L4987 tool","119471bb:L4996 agent","119471bb:L5024 tool"],"by":["claude-code"]} -->

## D-2532 Meaning proposer offers up to 16; recall's cap of 3 applies beyond what words chose
Decision: the proposer offers up to 16 rows, and recall takes at most 3 beyond what words already chose; a row words chose does not use up one of the 3.
Why: not stated beyond the lead's merge 90dcb22e.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4954 agent","119471bb:L5041 agent"],"by":["claude-code"]} -->

## F-ci-2505 core-mac does not show MEANING_RECALL_TIME in its log
In Compile 49094939870 the core-mac job log shows only `✔ Test run with 3078 tests in 563 suites passed after 223.080 seconds.` The `MEANING_RECALL_TIME` line never appears because `swift_test_watch.sh` keeps swift test's output in a file and prints only the summary. The timing suite does not run there (debug build, no model files), so Apple timing is not measured.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L5075 agent","119471bb:L5076 tool","119471bb:L5080 agent"],"by":["claude-code"]} -->

## F-phone-meaning-2525 Linux measurements of the meaning recall ask read (not Apple hardware)
Release build on Linux with real model files: the ask read alone (encoder query, gate free, 50 asks, two runs) p50 60.69 and 62.25 ms, p95 80.23 and 83.53 ms, max 86.12 ms. The turn waits 60 ms, so 25 and 31 of 50 asks went by words alone. Filling took 46 to 59 ms a fact; 2000 vectors added about 6.3 MB resident (2000 x 384 floats = 3000 KiB). Swift matched the Python probe on sets A and B: 90 asks each, 0 differ. Not measured on iPhone or Mac.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4944 tool","119471bb:L4954 agent"],"by":["claude-code"]} -->

## F-testing-2500 A 2 s wall-clock wait failed in the full parallel AmikaCore run
In the full AmikaCore `swift test` run (gate 12084365) `aQueryNotReadInTimeGivesNoProposals` failed with `Expectation failed: (waited → 32.475478883 seconds) < (.seconds(2) → 2.0 seconds)`. The 4 pool threads were busy with other suites, so the wait took 32 s. Its other checks passed: no proposals, no vector kept for the ask.

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L4973 tool","119471bb:L4978 tool"],"by":["claude-code"]} -->

## D-2533 Patch 4 measures recall by meaning on an arm64 job outside ci.yml's required gate
Decision: The arm64 measuring step goes into intel-mac.yml as a `meaning-recall-arm` job behind a `meaning_recall_arm` input. It prints the MEANING_RECALL_TIME line itself, and it stays out of ci.yml's required gate because it is a measurement. Saved as docs/meaning-hooks/4-lead-meaning-recall-arm.patch and committed locally as d1d43b66 (not pushed, not yet sent to the lead), for the lead to apply and dispatch.
Why: The lead's instruction: 'Make the step print the MEANING_RECALL_TIME line itself (not hidden behind swift_test_watch.sh), and keep it out of ci.yml's required gate (it is a measurement).' The lead applies and dispatches the workflow.
Rejected: Adding it to ci.yml; the lead ruled that a measurement must not gate the required CI.
Why the step prints the MEANING_RECALL_TIME line itself: GitHub runs steps with `bash -e`, so a failing `swift test` would end the step before it printed anything.
Corrected 2026-12-15 by the self-check (L5194, L5281); it said: "Decision: The arm64 measuring step goes into intel-mac.yml as a `meaning-recall-arm` job behind a `meaning_recall_arm` input. It prints the MEANING_RECALL_TIME line itself, and it stays out of ci.yml's required gate because it is a measure…"

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["119471bb:L5111 tool","119471bb:L5158 agent","119471bb:L5175 agent","119471bb:L5157 agent","119471bb:L5194 agent","119471bb:L5281 agent"],"by":["claude-code"]} -->

## D-2534 Forget tripwire counts only a ranker's instance seed
Decision: Tripwire 2 in AmikaCore/Tests/AmikaCoreTests/MeaningForgetTripwireTests.swift counts only a ranker instance's `.seed(` call (e.g. `near.seed(…)`), not a static seed such as memory-see's `MemoryScreenSeed.seed(store, …)`, which loads made-up facts for the UI tests and makes no vectors.
Why: The full gate on d1d43b66 failed: `✘ Test meaningIsStartedOnlyWithDeleteAllForgettingIt() recorded an issue at MeaningForgetTripwireTests.swift:78:25: Issue recorded`. No app file calls PhoneMeaning, so the false positive came from the pattern. A fake app caller still makes the tripwire name both missing Delete All lines.
Rejected: Removing the tripwire; it still catches a real caller.

<!-- librarian {"since":"2026-12-15","evidence":["119471bb:L5230 tool","119471bb:L5245 tool","119471bb:L5258 agent","119471bb:L5265 agent","119471bb:L5266 tool"],"by":["claude-code"]} -->

## F-merge-2500 A merge of a lead branch aborts when memory/ has local edits
`git merge --no-edit FETCH_HEAD` after fetching the lead's `claude/epic-brown-wgr4lg` printed `Aborting` and `Merge with strategy ort failed.` because `memory/.records.jsonl` had uncommitted changes. Committing that file first (a 'notes' commit) let the merge go through.

<!-- librarian {"since":"2026-12-15","evidence":["119471bb:L5115 tool","119471bb:L5120 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2526 Linux recall-by-meaning timings (not a phone measurement)
On this Linux PC, release build, `MEANING_RECALL_TIME linux release`: the ask read alone (encoder.query, gate free) p50 77.19 ms, p95 107.74 ms, max 113.35 ms over 50 asks (the turn waits 60 ms). Fill 89.31, 73.48, 69.47 ms a fact (3 runs of 64, batches of 8). Proposals over 2000 facts with the ask read: p50 61.41 ms, p95 63.25 ms; 45 of 50 at or over 60 ms. Ranking alone p50 3.59 ms. Memory: 2000 vectors resident +6276 KiB (2000 x 384 floats = 3000 KiB of numbers). Not measured on an iPhone.

<!-- librarian {"since":"2026-12-15","evidence":["119471bb:L5202 tool"],"by":["claude-code"]} -->

## F-phone-meaning-2527 Tripwire 2 false positive on a static MemoryScreenSeed.seed
The Delete All tripwire in MeaningForgetTripwireTests matched memory-see's `MemoryScreenSeed.seed(store, …)` in AmikaPhone/Views/MemoryViews.swift as vector-making code. Error: `✘ Test meaningIsStartedOnlyWithDeleteAllForgettingIt() failed after 139.365 seconds with 2 issues.` Fixed by counting only instance seeds (commit 00f0a3e7).

<!-- librarian {"since":"2026-12-15","evidence":["119471bb:L5230 tool","119471bb:L5258 agent"],"by":["claude-code"]} -->
