---
title: Memory
type: findings
---
# Memory

## F-memory-01 memory-long q20 (boss at the new job) misses on both brains: nothing calls Marco his boss
Run 47522868723: q20 'Who's my boss at the new job?' (expect Marco) is answered 'Priya' on python and swift, both seeds, learn off and on. Her MemoryStore keeps 'Priya is his boss.' (history), 'Priya is his old boss.', 'Marco is his team lead.' and 'His team lead is called Marco.': the word boss matches Priya, the newer person is under team lead. Not the phone's path. Different from held-out mem-h5 s2 ('No olives' for mushrooms): there the fact was in her prompt (prompt identical to python's, which answered it) and the reply ignored it, one seed.

<!-- librarian {"since":"2026-12-05","evidence":[],"by":["agent"]} -->
