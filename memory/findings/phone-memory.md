---
title: Phone memory
type: findings
---
# Phone memory

## F-phone-memory-17700 MemoryStore.learn: an unchanged rewrite moves a fact's time with no fact_history row
memory.py's rule: fact_history gets a row only when the text changes. So takeBack(writtenAt:) used to delete a fact he had said earlier if a later write repeated it. Round 10 keeps the earlier time in memory (the newest 64 writes) and restores it; after a relaunch such a fact is still deleted. Other learnFrom side effects (retire, settled threads, moved events) are not undone by takeBack. That is why the app now learns from his words only once the verdict is final (MemoryStoreBrainMemory learnsAtKeep false + BrainLearner learnsHisWords true).

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
