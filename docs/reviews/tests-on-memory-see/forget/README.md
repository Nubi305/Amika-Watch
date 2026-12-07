# Forget, Undo and Fix: the set and harness for memory-see's delete path

Prepared before memory-see's freeze, on the lead's order. Made-up people, places and things only.

- `sets.py` writes `forget_sets.json`: 30 stores (4 people, 4 places, 4 everyday things, 4 dates, 4 numbers, 4 pets,
  4 jobs, 2 plans), 370 turns. Each: the fact's source turn, 2 to 4 turns that say it again (his and hers), 3 to 6
  that only name the same person or thing, 1 to 3 other facts, unrelated talk. The first 20 carry a Fix. The script
  checks itself: a value to forget appears only in the source and say-again turns.
- `FableForgetHarness.swift`: builds each store through the store's own calls (addTurn, learnFrom), then previews,
  forgets, counts, restores. The five calls under "the adapter" are bound to memory-see's API at the freeze.
- Bars (the lead's): say-again turns all gone in at least 27 of 30 stores; name-only turns lost in at most 2 of 30;
  other facts lost that do not share the source turn's words 0; removed but not shown by the preview 0; the value
  absent as bytes from the db, -wal and -shm 30 of 30; Undo exact 30 of 30. Fix: new value recalled, old never,
  old absent as bytes, no duplicate when said again.
- Still to write at the freeze, once the code is there to read: the Chat cache file and the learn queue file as
  bytes, Undo after its 10 s, an export made before the Forget and imported after, a fact learned twice, and the
  kill loop between the confirm and the checkpoint (as round 20's `kill.sh`).

memory-see is told classes and counts only, never these lines.

At the freeze (fe54d8ba): `FableForgetAttackTests.swift` (short facts, the tap against the sheet, Undo and the list
after Delete All, a flagged turn, an older file) and `FableForgetMeasureTests.swift` (the bars over the 30 stores
with Fix typed in the fact's own words; the list against what is held; two sheets on one turn). The harness's own
Fix lines sometimes hold the old value themselves: read Fix from the measure file. Results: docs/reviews/fable-core.md.
