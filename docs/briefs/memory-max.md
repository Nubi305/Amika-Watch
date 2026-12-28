# memory-max: whatever they tell her, she notes, keeps and can find again

Opus builds (R-013). The user, 2026-12-21 (R-27804): "If I tell her something, she has to make some type of note of
it so she can go back and understand what I'm doing or what's next ... needs great memory system." Crisis first
(R-022). Made-up text only in tests and evals. Their own words never enter the repo.

## What exists (read before building)

`MemoryStore*.swift` (SQLite), `MemoryLearnCall.swift` and `MemoryLearnAboutHim.swift` (her learn call), recall by
meaning (phone-memory: K=3, 60 ms read limit), memory-time (facts that know their time; promises), `MemoryNight.swift`,
`MemoryScreen.swift`, `HerNotes.swift`, `MemoryExport.swift`, the Python twin in amika-watch-bridge/amika-brain and
the parity tests. Read docs/ARCHITECTURE notes on memory first.

## Steps (numbered, each gated, R-28900)

1. **Measure first.** Build a memory eval of made-up multi-day conversations: about 200 statements and 120
   questions. Cover recall of exact details, recall by meaning, "when did I say...", updates and contradictions ("we
   moved", "not Tuesday, Thursday"), plans ("what's next today / this week") and things never said (she must say she
   doesn't know). Score the lead. Report: capture rate, correct recall, false recall, "don't know" when right, and
   latency.
2. **Capture.** Every durable thing they tell her (fact, plan, preference, event, person, place, routine hint) is
   noted with its time and the turn it came from. Nothing is kept from a flagged turn, and a late flag drops what that
   turn kept. Show the capture rate rising on the eval with false notes not rising.
3. **Recall.** Hybrid: words, meaning and time. She answers with where it came from when it helps ("You told me
   Tuesday that..."). Lift the 60 ms meaning cap only with proof the crisis screen isn't slowed (measure both).
4. **Updates.** A newer fact replaces the older one and keeps history ("you used to..."). Contradictions she can't
   settle, she asks about once.
5. **Consolidation.** At night (MemoryNight), she makes short per-topic and per-person summaries, merges duplicates
   and lets trivia fade. Nothing about crisis episodes is summarised into her lines.
6. **What she knows about you.** On the memory screen, grouped by people, places, plans and routines (routines comes
   from the routines worker), each with edit and Forget, plus export and Delete All.
7. **Proactive use.** She brings back a relevant note at the right moment through the proactive gate (budget D-27809,
   quiet hours, care). Coordinate with remind-me's her-notes so there's one path.

## Bars

- On held-out (score once): correct recall ≥ 0.85, false recall ≤ 0.05, "don't know" right ≥ 0.9. Report what's
  missed; don't ship a step that lowers any of them (no-worse, D-459).
- Crisis: no regression on the blind sets the eval runs; no capture from flagged turns; tests for both.
- Swift and Python ports agree (parity tests); R-024; R-97200; `lint_crash` 0; one Compile per step touching the app.
- Coordinate: routines (claude/v15-routines) owns `RoutineStore`; you own capture and recall. Give routines a way to
  read noted statements. Your final message is your report: send_message to the lead's session is refused.
