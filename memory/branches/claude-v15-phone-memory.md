---
title: Notes from branch claude/v15-phone-memory
type: branch-notes
branch: claude/v15-phone-memory
---
# Notes from branch `claude/v15-phone-memory`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-63926 MemoryStore speed bar stays at 20 ms; fix the noisy measurement first
Decision: the release recall and filing p95 bar stays at 20 ms. If it fails on a noisy runner, first take more passes with best-of; then a bar on process CPU time only if its p95 is stable. Rejected: raising 20 ms. Why: the lead's scheduled CI run failed the release recall assertion, and the lead ruled 'Not accepted: raising 20 ms.'
Why: the lead blamed a noisy shared runner for the failed scheduled CI run, so the agent first measures how much the timing varies over many passes before changing anything.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["2b5c70e6:L7667 tool","2b5c70e6:L7700 agent"],"by":["claude-code"]} -->

## D-63927 Recall takes at most 3 meaning-suggested rows beyond the word-chosen rows
Decision: recall takes at most 3 rows that the meaning search proposes beyond the rows the words chose (commit 4533cab5, phone-meaning's change relayed by the lead). Why: the lead's relay, 'at most K = 3 proposed rows beyond what words chose'; in the memory-comparison test added rows dropped from 1641 to 999 and no word-chosen row was pushed out.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7572 tool","2b5c70e6:L7595 agent"],"by":["claude-code"]} -->

## D-63928 VoiceCapture peak reads 16-bit samples unaligned and ignores a lone last byte
Decision: the loudest-sample read in VoiceCapture reads 16-bit values unaligned and leaves out a lone last byte (commit 426d13f2). Why: neither sanitizer here would catch the old code (the undefined-behaviour sanitizer is not supported on this Linux setup; the address sanitizer does not check alignment), so the change rests on the language rule, not on a crash seen. Not measured on an Apple device.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7595 agent"],"by":["claude-code"]} -->

## F-phone-memory-63905 Called-off and moved threads keep different times in MemoryStore
In AmikaCore/Sources/AmikaCore/MemoryStore.swift a later message that calls off a thread writes its time to `replaced_at` on the fact_history row and to `settled_at` on the thread, which is marked settled. A move changes the history row's time but not the thread's; the threads table has no column for when a thread was moved. The said-row written by the same message carries the same `at` as the changed rows; the only link between them is that equal time, not a key or id. Answered to the lead for memory-see's D-473 question.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7627 tool","2b5c70e6:L7636 tool","2b5c70e6:L7639 agent","2b5c70e6:L7645 agent"],"by":["claude-code"]} -->

## D-63929 Memory speed bar is CPU time (20 ms, best of 3), wall p95 printed and failing past 60 ms
Decision: the memory speed test (10,000 facts and 5,000 turns, release build) asserts recall and filing CPU p95 at most 20 ms, best of 3 passes, on the thread CPU clock (CLOCK_THREAD_CPUTIME_ID on Glibc and Darwin). Wall p95 is printed beside it, and the test fails only when wall p95 passes 60 ms (best of 3). A new test checks that the CPU clock moves with work. The debug tripwire is unchanged.
Why: scheduled run 49441321361 failed at wall p95 23.93 ms on a sha that read 15.30 ms two days earlier. Under 4 and 8 busy processes, wall p95 was 17.7 to 32.1 ms while CPU p95 stayed 9.7 to 13.8 ms. More passes did not help under constant load (best of 7 wall was still 25 ms with 8 busy processes). The lead approved it as written (L7783).
Rejected: keeping the wall-clock 20 ms bar and adding passes.
Why: the wall-clock failures come from the test timing recall with the wall clock, not from the memory code getting slower. Under load, CPU time stayed at 9.9 to 12.8 ms (4 busy processes) and 10.8 to 12.9 ms (8 busy processes), close to the quiet 9.7 to 13.8 ms, and a real slowdown in the code would still show up in CPU time.
Why: the 60 ms wall-clock ceiling is kept because it still catches a stall that isn't CPU time, such as a lock or disk wait, which the CPU clock would not see.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["2b5c70e6:L7731 agent","2b5c70e6:L7732 tool","2b5c70e6:L7741 agent","2b5c70e6:L7742 tool","2b5c70e6:L7770 agent","2b5c70e6:L7783 tool","2b5c70e6:L7817 agent"],"by":["claude-code"]} -->

## F-phone-memory-63906 Recall wall-clock p95 on a loaded Linux container goes past 20 ms while CPU time does not
On a 4-core Linux container, release build, 10,000 facts and 5,000 turns, 7 passes each: quiet wall p95 9.8 to 15.0 ms, CPU 9.7 to 13.8 ms; with 4 busy loops wall 17.7 to 23.0 ms, CPU 9.9 to 12.8 ms; with 8 busy loops wall 25.0 to 32.1 ms, CPU 10.8 to 12.9 ms. Measured with a temporary probe (not committed). Wall-clock timing fails the 20 ms bar on a busy runner; CPU time does not move with load.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7732 tool","2b5c70e6:L7742 tool","2b5c70e6:L7770 agent"],"by":["claude-code"]} -->
