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
