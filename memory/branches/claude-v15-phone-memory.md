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
