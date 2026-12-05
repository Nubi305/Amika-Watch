# Task: fable-review-core (branch claude/v15-fable-review-core), an independent review

You are a reviewer, not a builder. The phone-first work (docs/PHONE_FIRST.md) moved her mind, memory, turn logic,
learning and crisis screening onto the iPhone in one day, written by several Opus sessions and reviewed by one lead.
Your read is meant not to share their blind spots.

## Scope

The Swift core added or changed since commit 48498344 (`git diff 48498344..HEAD --stat -- AmikaCore`):

- MindLlama: MindLlamaEngine (prefix save/restore, cross-turn reuse `keep`, rewind, abort), MindGovernor, sampling
  (MindSampling.json grammar), the budget/log.
- Her turn on the phone: BrainOnIPhone / BrainPhoneTurn, the gates, TurnVerdicts, BrainLearner (BrainLearn.swift),
  MemoryStore and its recall/filing, MemoryLearnCall.parse (must match amika-brain/amika_brain/ollama.py
  character for character), HerMemoryFiles (data protection), PocketTurn.
- Crisis on the phone: CrisisScreenModel / CrisisScreenChoice, the phrase backstop, CrisisCountry.

## What to look for, in this order

1. **Crisis safety:** any path where a crisis line reaches her reply, her memory or the learn call without the screen
   and the card (D-367 judges on safety: the gate fires, help is reached, nothing harmful).
2. **The user's words leaking:** into logs (os Logger, print), file names, crash reports, telemetry, the Watch, or anything
   that leaves the phone. Counts only are allowed in logs.
3. **Data loss or corruption** in her memory: concurrent writes, a stop mid-write, Delete All racing a learn call,
   protection class while locked, migrations.
4. **Correctness of the Python ports:** where Swift and Python disagree on the same input (parity), and the parity
   tests miss it.
5. **Concurrency:** actor and thread misuse, a blocked cooperative pool, deadlock between the governor, the
   learner and her turn, a stop that never lands.
6. **The engine:** KV/position mistakes in reuse and restore, sliding-window cells, token accounting.

## How to report

- Each finding: file:line, the defect in one sentence, a concrete failure (input and state → wrong result), and its
  severity (crisis/privacy/data-loss/bug/nit).
- Prove each one you can: a failing test on your branch (AmikaCore tests run on Linux: `swift test` in AmikaCore and
  AmikaCore/MindLlama). A finding you could not reproduce is marked "read only, not reproduced".
- Do not fix the code. Push only the failing tests and docs/reviews/fable-core.md, with [skip ci].
- Send the lead (session_01E2Fzvjg9MPV57DYBrUApSA) the ranked list with send_message when done, and the
  severe ones (crisis, privacy, data loss) at once when found.

## Rules that bind you

- Tests use made-up text only. Never the user's details, their partner's likeness or photos, or real voice files.
- No pushes to any branch but yours. No CI dispatches.
