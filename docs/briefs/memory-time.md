# Brief: memory-time (facts that know their time, and why she remembers)

Branch `claude/v15-memory-time`, from the lead. Opus builds; a reviewer reads before the merge (R-013). Push with
`[skip ci]`; dispatch one Compile per step, only when at most one Compile is queued or running repo-wide.

## Why

A companion remembers like someone who listened:
- "exam tomorrow" becomes "how did it go?";
- a move closes the old address instead of erasing it;
- she can say why she remembers something.

Research: `docs/research/REPO_SWEEP_2026-12.md` ideas #5, #8 and #9, and `docs/research/TAKE_SHEETS_2026-12.md`,
"next wave: memory", once it lands:
- Graphiti (Apache-2.0)
- Miru (Apache-2.0)
- LightMem (MIT)
- supermemory (MIT)

Riverse is AGPL: ideas only. Build in her SQLite store, with no graph database on the phone (R-017).

## Rules

- Both ports, in parity: amika-brain memory.py and AmikaCore's MemoryStore. The parity fixtures and every memory
  eval (week, follow-up, memory-long) stay no-worse (D-459). Recall by meaning (D-589) is unchanged.
- Delete All and forget still remove everything, including any history kept by validity windows.
- The crisis and care rules come first. Follow-ups go through the remind-me worker's proactive gate once it lands.
- D-009: made-up people and facts only. R-024: fixed clock.

## What to build

1. **Validity windows:**
   - each fact gets valid_from and valid_until, and a link to the turn it came from;
   - a contradiction closes the old window instead of deleting it, so "where did I live before?" works;
   - "forget" still deletes outright.
2. **Time-bound facts:**
   - "exam tomorrow" expires after its day;
   - she asks once how it went, through the gate, then archives it.
3. **Confidence:**
   - facts climb from suspected to confirmed to established;
   - she checks an uncertain one naturally ("you're still at the bakery, right?") rather than stating it.
4. **Why she remembers:**
   - the memory screen shows each fact's source turn, its date and how often she used it;
   - writes come only from recorded turns, never from her replies.
5. **Her promises:**
   - a list of what she said she would do, shown on the memory screen;
   - she raises unfinished ones through the gate.
6. **Nightly pass:**
   - while charging (BGProcessingTask): merge duplicates, settle contradictions, expire stale follow-ups after 30
     days;
   - its time and battery on a device are not measured.

## Report

Your final message gives the shas, the Compile run ids, the memory evals before and after in both ports, and what
is not measured. The commit subject is the step plus the gate exit (R-28900).
