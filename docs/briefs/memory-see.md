# Task: memory-see (branch claude/v15-memory-see)

## Why

She keeps up to 2,000 facts and 5,000 turns about one person on their iPhone, and that person cannot see one of
them (docs/COMPANION_NEXT.md, problem 6). Read from code by the gap check; confirm each with a test before you fix it:

- No app code calls `MemoryStore.facts`, `history`, `threads` or `retire`; only the turn kit and tests do. There is no
  memory screen. Settings has footers only.
- Nothing tells the person a fact was kept. The learn call's counts go to the log (`BrainLearn.swift:51-54`).
- "Forget that" (`MemoryStore.swift:965-1023`, `forgetThread`) never deletes from the `turns` table, and recall's
  moments read turns (around 1454-1471): forgotten words can be quoted back as an earlier conversation. Old pages
  may stay in the `-wal` file.
- A wrong fact stays until a spoken correction happens to match it (715-753: needs a change word and one topic
  match). Undo exists in the engine for 10 minutes and is not shown.
- A learned fact gets the learn call's time, not the turn's (`BrainLearn.swift:389`), so it cannot be traced to the
  words it came from.
- Facts past 2,000 and turns past 5,000 are deleted oldest first without a word (644-651, 517).

The idea taken from the gap list: the person decides what is kept of what she learns, after the fact, so talk never
waits for a yes.

## What to build

1. **"What she remembers" on the iPhone.** Reached from Settings and from Home. Facts grouped in plain words (You
   told her / She worked out / People / Coming up), each with its date and the words it came from. Search. Empty
   state in her voice. Unknown stays unknown: no count or date is shown that the store does not hold.
2. **Forget, for real.** Forget on a fact removes the fact, the transcript rows it came from, anything derived from
   them, and checkpoints the WAL so the bytes are gone from the files. One confirm, then a 10-second Undo, then it
   is gone. The spoken "Forget that" uses the same path.
3. **Fix.** Edit a fact's value in place; the old value is retired, not kept beside the new one; she is told so the
   next turn uses the new one.
4. **"She learned" card.** After each learn call that kept something, a quiet card in Chat (and a row on the memory
   screen): what she kept, in the person's own words where the fact came from them, with **Keep** and **Forget**. No
   answer means keep. Never a notification, never a sound. A fact she worked out by herself (not the person's own
   words) is marked as such.
5. **Source.** A learned fact records the turn it came from, so the screen can show the words and Forget can find
   the rows.
6. **Limits said out loud.** When the oldest facts or turns are about to be dropped, the screen says how many she
   holds and that the oldest go first.
7. Store changes go in **Swift, in a new extension file** with its own tests. The Python twin for the Mac brain is
   parity-guard's (session_01E2FzvjVJEdkiULW5uNefQ9): write it the interface you built and the vectors that would
   pin it, and list it in `docs/KNOWN_ISSUES.md` as open until it lands. `tools/memory_vectors.py --check` must still
   say the vectors are the same as a fresh recording.

Waiting on the person, do not build yet: whether words from a crisis-flagged turn are kept after the conversation.
Build the screen so that either answer is one switch in the store, and show a flagged turn's words nowhere on it.

## The judge

- Store tests: after Forget on a made-up fact, **0 rows** in every table hold its words, and the string is **absent
  from the database, `-wal` and `-shm` files read as bytes**. After Fix, recall returns the new value and never the
  old one in 20 of 20 made-up cases.
- UI tests (macOS CI): with a store of 12 made-up facts, the screen lists all 12; Forget removes one and Undo within
  10 s brings it back; after a learn call that kept two facts, the card shows both and Forget on one leaves one.
- Accessibility: the existing audit passes on the new screens (labels, contrast, large text).
- The lead's gate passes: `bash .github/scripts/check_all.sh`. Compile green on your head.
- Test rule (F-ci-123): blocking test bodies inside `OffPool.run { }`, awaited work with `OffPool.start { }`, waits on
  app work poll with `Task.sleep`, no `DispatchQueue.global(` in tests.
- Fable reviews the delete path before the lead merges it (R-013, D-429: a round that deletes gets its blind round
  first).

## Files

Yours: new views under `AmikaPhone/Views/`, a new `AmikaCore/Sources/AmikaCore/MemoryStoreForget.swift` (or a name
you choose) and tests, the learn call's source field in `BrainLearn.swift`, the Chat card, UI tests.

Not yours: `amika-brain/amika_brain/memory.py` (**never edit it**; another session's edit to it was refused and is
held there, and parity-guard owns its twin work), the name rules in `MemoryStore.swift` that parity-guard is
changing in its round 19 (stay out of the learn-name code; ask before touching a shared function), the export and
import of her memory (phone-memory), recall's care rule (his-life), PRIVACY.md (the lead rewrites it once the
person has answered).
Held-out files you never open: `Fixtures/intent_dev_gauge.json`, `testkit/evals/character/cases/missed.json`, the
reviewers' files under `docs/reviews/`.
