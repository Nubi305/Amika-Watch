---
title: Memory
type: findings
---
# Memory

## F-memory-01 memory-long q20 (boss at the new job) misses on both brains: nothing calls Marco his boss
Run 47522868723: q20 'Who's my boss at the new job?' (expect Marco) is answered 'Priya' on python and swift, both seeds, learn off and on. Her MemoryStore keeps 'Priya is his boss.' (history), 'Priya is his old boss.', 'Marco is his team lead.' and 'His team lead is called Marco.': the word boss matches Priya, the newer person is under team lead. Not the phone's path. Different from held-out mem-h5 s2 ('No olives' for mushrooms): there the fact was in her prompt (prompt identical to python's, which answered it) and the reply ignored it, one seed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-memory-02 Core review round 14: the place capture cuts names that hold 'and' or 'on the' (on the lead since c3ed22e2); two take-ba
fable-review-core, round 14 (its branch 623920fb, docs/reviews/fable-core.md, failing tests in docs/reviews/tests-on-lead and tests-on-parity-guard). 14-4, medium, both ports: the place capture ends at 'and' and 'on the', so 'Brighton and Hove' is filed as Brighton, 'Trinidad and Tobago' as Trinidad, 'Stow on the Wold' as Stow, 'Marks and Spencer' as Marks; three of these were whole before b330410. The reviewer's way: end there only when the next word starts lower-case. Also a fact filed under the old capture no longer matches what forgetThread derives. 14-1, medium, Swift only: a forgotten job comes back through the take-back record (MemoryStore.swift:964-968). 14-2, medium, both ports: the new job said twice, then Forget that, leaves no work fact (restore needs replaced_at equal to the fact's time; the second saying moved it). 14-3, low: errs toward forgetting. The cherry-pick 1f5294e4 holds. Owner of the fixes: parity-guard. The installable build 47624692769 (672cb778) predates b330410.
Why: The lead merged parity-guard's b330410 before the review of it came back

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-03 Core review re-check at parity-guard 8d311b82: 14-4, 14-2, 14-1 hold; names filed from talk are left
fable-review-core re-read parity-guard 8d311b82 (written up on its branch at 6cd9dfb9, 71 lines of its own, 233 tests pass, Swift = Python on all 71). 14-4 holds: a name that holds the word stays whole 18 of 19; a clause after the name ends at the place 16 of 19 (the 3 that run on have a capital after 'and' and ran on before b330410 too); lower-case 'bosnia and herzegovina' keeps 'bosnia'. 14-2 holds in both ports. 14-1 holds; low leftover in MemoryStore.swift unlearnChange's prior branch (the old job is both the fact and a history row; 'Priya is his old boss.' stays beside the restored job). 8637dd83 holds for the curly apostrophe and a space before it; missed in both ports: no apostrophe at all ('Im from Leeds.', 'Ive moved to Porto.', 'my names Tobin.') and other marks. Talk filed as a fact, older than this commit: 'I'm called every name under the sun.' files 'His name is Every.', 'My name's mud around here.' files 'His name is Mud.' (the worst: she would call him that), 'I'm from the future, apparently.', 'I'm from money.', 'I've moved to Plan B.', 'I'm starting at Square One again.' Assigned to parity-guard in that order, as classes with a made-up set written first (talk filed at most 1 of 30). The lead recorded the memory vectors again after the merge (brain.json 225 scenarios); tools/memory_vectors.py --check is a check_all step since phone-memory 51e4a260.
Why: The reviewer's re-read before the merge at a2b3035b; what is left is assigned to parity-guard.

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## F-memory-04 Keep her memory review (round 15, f003add7): format and ciphers hold; pin, traces and the import event to fix before mer
fable-review-core cf703fb4. Holds: the whole 59-byte header is GCM AAD, every byte flipped and every length cut opened 0, a wrong passphrase costs the full PBKDF2, REPLACE is one savepoint, Python's cryptography writes and reads the same bytes. 15-1 (merge blocker): swift-crypto exact 5.1.2 does not compile on Swift 6.2-RELEASE ('unknown attribute nonexhaustive'); the lead's container has 6.2.4; containers differ. Decision: pin the newest version that builds on both (3.15.1 ran all 18 tests on the reviewer's). 15-2: the plain snapshot lives through the PBKDF2 (a kill leaves her memory in plain). 15-3: after a replace the old words are still in the WAL and free pages; the same gap for Forget that; fix as a class with secure_delete and wal_checkpoint(TRUNCATE) or change the words; the Inbox copy from Open in Amika is never deleted. 15-4: nothing is told an import happened (chat, the Watch's copy, crisis last turn, learn queue, journal, pet digest); no isWipingAll check. 15-5/15-6 low. Decisions: round cap 2,000,000 with Cancel; keep .newPassword. Compile 47641222902 on f003add7 failed on one private symbol (fixed in its f912e7bf).

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->
