# Task: phone-meaning (branch claude/v15-phone-meaning)

## Why

Her memory on the iPhone matches by words only. That is why Forget and Fix miss a fact said twice in different
words: on the reviewer's third fresh set a stating row was offered under neither heading in 23 of 30 stores, and on a
stranger's 20 stores words alone (value forms plus the attribute's words) still left 11 of 20 unlisted
("Alarm goes at half five" against "gets up at 5:30"; a relative named in one row and called by the relation in the
next). Recall has the same limit: `MemoryStore.swift` says "Recall by meaning (embeddings) is not ported".

The lead measured what the encoder already inside the app can do (`amika-watch-bridge/tools/meaning_probe.py`, on
`tests/data/meaning_set1.json`: 40 groups a stranger wrote, each one anchor row and 2 rows stating the same fact in
other words, among 300 unrelated rows about the same made-up person; 2026-12-12):

| rows ranked by | same-fact rows in the nearest 8 | groups whole in the nearest 8 |
|---|---|---|
| words (IDF-weighted stems) | 53 of 80 | 20 of 40 |
| bge-small as pinned, no adapter, mean of the token vectors | **80 of 80** | 40 of 40 |
| the same, first token's vector | 75 of 80 | 35 of 40 |
| the crisis adapter merged in (what the phone's file holds) | 50 of 80 | 16 of 40 |
| the phone's file minus the adapter's low-rank factors (fp16) | **80 of 80** | 40 of 40 |

So the crisis screen's file cannot be used as it is (the adapter bends the vectors: worse than words), but the base
encoder comes back exactly (lowest cosine of a row against base: 1.000000) from what the phone already holds plus
one small file: the shipped adapter's rank-16 factors over 72 matrices, **2,654,208 bytes** as fp16. No new model,
no download, about 2.7 MB of app size (the .ipa is at 183.4 MB of 200). One set of 420 rows on a Linux machine in
numpy: not a store of 2,000 rows, not Swift, not a phone.

## What to build

1. **The small file.** A tool beside `tools/export_crisis_screen.py` that writes the shipped adapter's factors as
   fp16 with a header (adapter SHA-256, rank, scale, the matrices' names and shapes), deterministic, with its own
   pinned SHA-256. It goes in the iPhone's model manifest (`.github/scripts/phone_models.py`,
   `PhoneModels/phone_models.json`) like the other bundled files, and `check_ipa` counts it.
2. **`MeaningEncoder` in AmikaCore** (Swift): built from the crisis screen's loaded weights and that file, sharing
   every array (no second copy of the 77 MB in memory); a text in, one unit vector out (the mean of the token
   vectors, the tokenizer and its limit as the screen has them; a text over the limit is read in the screen's own
   windows and averaged: say what you chose and test it). CPU only, nothing stored, no network. Off the main actor,
   cancellable, and it never runs while a turn is being screened (the screen always goes first: the two share one
   set of weights and one lock, and a crisis read must not wait behind a batch of memory rows).
3. **The same in Python** (`amika-watch-bridge/bridge/meaning_model.py`, using `crisis_model.Encoder` without
   changing it), so the Mac path and the tests have one definition.
4. **A pure ranking type** in AmikaCore, `MeaningRank`: vectors in, the nearest N rows out with their closeness,
   ties broken by the row's key, no store access. This is what memory-see's sheet and, later, recall will call.
5. **Parity.** Swift and Python give the same vector (cosine at least 0.9999) on at least 200 made-up texts: empty,
   one word, over the token limit, emoji, another script, the screen's `prepare` cases. In the gate with the tiny
   made-up model the crisis tests already use; with the real files wherever the crisis tests run with them.
6. **Numbers.** Time for one row and for 2,000 rows in Swift (release, one thread) on Linux and on the CI Mac; the
   memory the encoder adds; the .ipa's size with the file. On an iPhone: **not measured** (R-002); write the check
   for the Device day (`docs/DEVICE_DAY.md`: time for 200 rows, and that a Talk turn's screen is not delayed).
7. **A page**, `docs/MEANING.md`: what it is, the numbers, what it cannot do, how the file is made and pinned.

Not in this task (the lead orders them after your merge): vectors in the store (`facts.vec` is there and empty on
the phone), Forget's "might say it too" by meaning (memory-see), recall by meaning (parity-guard). Do write, in
`docs/MEANING.md`, the plan you would give them: where vectors live, when rows are embedded, how Delete All, Undo
and a changed row keep vectors and text in step, and what a store of 2,000 rows costs once.

## The judge

- **A stranger's set, before you tune anything** (D-450): one writer subagent who sees neither this brief's table,
  nor the probe, nor `meaning_set1.json` writes a new set of the same shape with at least **1,000** unrelated rows
  (text made up; kept out of git if you tune on it, in git if you only report it). Report from the probe, by class:
  same-fact rows in the nearest 8 and 12 for words, base and recovered. Bar: recovered at least **72 of 80** in the
  nearest 8, and not below base. `meaning_set1.json` is the lead's and is not the set you report.
- **A floor for a short list.** On set 1 a floor of 0.65 offers 73 of 80 same-fact rows and 2.0 other rows an
  anchor; 0.70 offers 64 and 0.5. On your stranger's set, give the table for "nearest 8 and above a floor": the
  lead picks the floor from it.
- **The crisis screen is untouched.** Its file is byte for byte the same (same SHA-256), every crisis test passes,
  and the recorded crisis vectors give 0 verdicts that differ. The lead reruns its blind crisis sets on your head
  before merging; a single verdict that differs stops the merge.
- Parity as in item 5. Recovered against base: cosine at least 0.9999 on every text.
- The .ipa stays under 200 MB with at least 12 MB to spare; the file is at most 3 MB.
- The lead's gate passes: `bash .github/scripts/check_all.sh`. ONE Compile on your final sha (core-mac runs your
  tests; say the Mac's time for 2,000 rows from its log).
- Test rule (F-ci-123): blocking test bodies inside `OffPool.run { }`, awaited work with `OffPool.start { }`, waits
  on app work poll with `Task.sleep`, no `DispatchQueue.global(` in tests; a decision in time reads an injected
  clock, and no test lets a fixed date meet `Date()`.
- Claim only what was checked (R-002). Free and already shipped (R-001): bge-small-en-v1.5 is MIT and in
  `THIRD_PARTY_NOTICES.md`; the new file is our own adapter's numbers. No new dependency.

## Files

Yours: the export tool and `bridge/meaning_model.py` with tests, `AmikaCore/Sources/AmikaCore/MeaningEncoder.swift`
and `MeaningRank.swift` with tests, the manifest entry, `docs/MEANING.md`, `tools/meaning_probe.py` (the lead's;
extend it, keep its output).

Not yours: `bridge/crisis_model.py`, `CrisisScreen*.swift` and the crisis file (crisis-reach,
session_01E2FzvkFbWcPMVeTej6HUA2). If the encoder cannot be built without a hook inside `CrisisScreenModel.swift`
(its `embed` is internal, its low-rank reader may be private), the change there is additive only: no existing line's
behaviour changes; say exactly which lines in your report. `MemoryStore.swift`, `amika-brain/amika_brain/memory.py`
(**never edit it**; parity-guard's), memory-see's sheet, `PRIVACY.md` (draft the sentence for the lead: vectors are
made on the phone from the person's own rows, stay there, hold no words, and go with the row and at Delete All).
Held-out files you never open: `Fixtures/intent_dev_gauge.json`, `testkit/evals/character/cases/missed.json`,
`testkit/evals/amika_evals/character/missed.py`, the reviewers' files under `docs/reviews/`.

## Rules that bind this task

R-001 free models only. R-002 claim only what was checked; "not measured" for the rest. R-003 passing tests before
a push. R-004 your branch only; never force-push. R-005 don't change context-librarian. R-011 `[skip ci]` on every
push but the one that asks for your Compile. D-337 they/them for the person in notes, comments and docs. D-422
precision first. D-450 a stranger's lines before the build; never report a set you tuned on. Test text is made up
(D-32). No third-party SDKs (D-188). Report to the lead (session_01E2Fzvjg9MPV57DYBrUApSA, by send_message) with
the sha, the tables and the gate's counts at the end of each round.
