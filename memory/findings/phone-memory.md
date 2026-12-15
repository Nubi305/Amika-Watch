---
title: Phone memory
type: findings
---
# Phone memory

## F-phone-memory-17700 MemoryStore.learn: an unchanged rewrite moves a fact's time with no fact_history row
memory.py's rule: fact_history gets a row only when the text changes. So takeBack(writtenAt:) used to delete a fact he had said earlier if a later write repeated it. Round 10 keeps the earlier time in memory (the newest 64 writes) and restores it; after a relaunch such a fact is still deleted. Other learnFrom side effects (retire, settled threads, moved events) are not undone by takeBack. That is why the app now learns from his words only once the verdict is final (MemoryStoreBrainMemory learnsAtKeep false + BrainLearner learnsHisWords true).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->

## F-phone-memory-63900 Irregular past forms reach their verb only through a hand table; 'grew' was missing
`stem()` maps an irregular past to its verb only through a hand-written table: Python `_IRREGULAR` at amika-brain/amika_brain/memory.py line 111, Swift `MemoryRules.irregular` at about line 398. 'grew' was not in it, so 'Which town did I grow up in?' never found 'I grew up in Bend.' Adding 94 verb forms (`bled` and `bred` left out: stem() maps them to `ble` and `bre`). A scratch probe on a copy with the forms added found 22 of 22 in-block recall hits. Python and Swift must carry the same table or the parity vectors break (809 mismatches with the Swift half alone).

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1954 tool","2b5c70e6:L1957 agent","2b5c70e6:L1976 agent","2b5c70e6:L1977 tool","2b5c70e6:L2054 agent","2b5c70e6:L2055 tool","2b5c70e6:L2131 agent"],"by":["claude-code"]} -->

## F-phone-memory-63901 Protection tests shared NotificationCenter.default and flaked in parallel
Two MemoryStoreTests listened on NotificationCenter.default. The one that posts `protectedDataAvailable` gave the other store an extra forced retry when they ran in parallel (phone-eval saw it in 1 of 4 runs: tried() 4, then 5). Fix in d5f4928: each test uses its own NotificationCenter, passed to MemoryStore's internal init as `notifications:`; the public init is unchanged. After the fix, 30 of 30 filter runs passed.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L1778 agent","2b5c70e6:L1779 tool","2b5c70e6:L1825 agent","2b5c70e6:L1832 agent","2b5c70e6:L1856 tool"],"by":["claude-code"]} -->

## F-phone-memory-63902 WAL checkpoint cost on Linux
Forget that and a replace each end with a WAL checkpoint. On a 2.2 MB store of made-up data on this Linux PC: debug Forget that 0.017 s, replace 0.040 s; release Forget that 0.013 s, replace 0.028 s. Not measured on an iPhone.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L4049 tool","2b5c70e6:L4242 agent"],"by":["claude-code"]} -->

## F-phone-memory-63903 MemoryRules.keyFor hashes the stems of the text, so repeated identical sentences share one…
MemoryRules.keyFor hashes the stems of the text, so repeated identical sentences share one `facts.key`. A 2,000-fact measurement that repeated one sentence failed with `Caught error: step: UNIQUE constraint failed: facts.key`. Each made-up line needs its own word.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5309 tool","2b5c70e6:L5317 agent"],"by":["claude-code"]} -->

## F-phone-memory-63904 Import of a memory with 2,000 facts, 5,000 turns and 60 threads, all keys old, Linux debug build
Import of a memory with 2,000 facts, 5,000 turns and 60 threads, all keys old, Linux debug build. Before the index: 0.62 s with no fact history; 6.21 s with 20 history rows per fact. After parity-guard's index on fact_history(key) (merged as b9ba322f): 1.09–1.72 s with no history; 2.07–2.53 s with 20 history rows. iPhone not measured.

<!-- librarian {"since":"2026-12-13","evidence":["2b5c70e6:L5322 tool","2b5c70e6:L5686 tool","2b5c70e6:L5691 tool","2b5c70e6:L5739 agent"],"by":["claude-code"]} -->

## F-phone-memory-63905 Called-off and moved threads keep different times in MemoryStore
In AmikaCore/Sources/AmikaCore/MemoryStore.swift a later message that calls off a thread writes its time to `replaced_at` on the fact_history row and to `settled_at` on the thread, which is marked settled. A move changes the history row's time but not the thread's; the threads table has no column for when a thread was moved. The said-row written by the same message carries the same `at` as the changed rows; the only link between them is that equal time, not a key or id. Answered to the lead for memory-see's D-473 question.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7627 tool","2b5c70e6:L7636 tool","2b5c70e6:L7639 agent","2b5c70e6:L7645 agent"],"by":["claude-code"]} -->

## F-phone-memory-63906 Recall wall-clock p95 on a loaded Linux container goes past 20 ms while CPU time does not
On a 4-core Linux container, release build, 10,000 facts and 5,000 turns, 7 passes each: quiet wall p95 9.8 to 15.0 ms, CPU 9.7 to 13.8 ms; with 4 busy loops wall 17.7 to 23.0 ms, CPU 9.9 to 12.8 ms; with 8 busy loops wall 25.0 to 32.1 ms, CPU 10.8 to 12.9 ms. Measured with a temporary probe (not committed). Wall-clock timing fails the 20 ms bar on a busy runner; CPU time does not move with load.

<!-- librarian {"since":"2026-12-15","evidence":["2b5c70e6:L7732 tool","2b5c70e6:L7742 tool","2b5c70e6:L7770 agent"],"by":["claude-code"]} -->

## F-phone-memory-01 A prompt change to stop other people's facts being filed as the user's did not work; a rule-based filter does better on
A prompt change meant to stop other people's facts being filed as the user's gave 11 per seed against a bar of 3, so it stays out. A rule-based filter, replayed on recorded runs, gets 1-2 per seed. It has not yet been run live.

<!-- librarian {"since":"2026-12-06","evidence":["ca86516d:L36534 agent","ca86516d:L36865 agent"],"by":["claude-code"]} -->

## F-phone-memory-02 The app's on-device encoder can rebuild the base encoder from the phone's file
The crisis screen's on-device encoder (bge-small base, low-rank adapters) can be recovered from what the phone's file holds (adapter merged, fp16) plus 2,654,208 bytes of low-rank factors (rank 16): recovered vs base cosine min 1.000000, mean 1.000000. Probe: amika-watch-bridge/tools/meaning_probe.py on amika-watch-bridge/tests/data/meaning_set1.json (40 groups, 300 unrelated rows, stranger-written, committed 2a1a0236). Probe numbers were not visible in the transcript; they are not recorded here.

<!-- librarian {"since":"2026-12-12","evidence":["ca86516d:L51604 tool","ca86516d:L51623 tool","ca86516d:L51659 tool"],"by":["claude-code"]} -->
