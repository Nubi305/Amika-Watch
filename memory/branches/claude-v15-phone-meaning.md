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
Unsure (self-check): The note says any sleep chained with other commands is blocked, but…

<!-- librarian {"since":"2026-12-13","evidence":["119471bb:L3749 agent","119471bb:L3750 tool"],"by":["claude-code"]} -->
