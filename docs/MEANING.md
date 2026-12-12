# Meaning vectors on the iPhone

Her memory on the phone matches rows by their words alone. So a fact said twice in other words ("Alarm goes at half
five" / "gets up at 5:30") is not seen as the same fact. Forget and Fix then miss it, and so does recall. This page
covers what fixes that: one small file and two AmikaCore types. They turn a memory row into a **meaning vector**, a
list of 384 numbers. Rows that state the same fact get vectors that point the same way. This page also covers what
it measured, what it cannot do, and the plan for putting it into the store (phone-meaning brief, 2026-12-12).

## What it is

- **No new model.** The crisis screen already ships BAAI/bge-small-en-v1.5 (MIT, `THIRD_PARTY_NOTICES.md`), a sentence
  encoder. Its file holds the weights with the crisis adapter merged in. That adapter bends the vectors toward the
  screen's three classes, and as it stands it finds same-fact rows *worse* than words do (the tables below).
- **One small file takes the adapter off again.** `meaning-factors-3ad3fbaa-fp16.bin` is 2,669,440 bytes. It holds
  the shipped adapter's rank-16 factors for its 72 matrices (A as stored, and B as −scale·B; both fp16, nothing
  rounded). Each adapted matrix is read as x·Wᵀ + (x·Aᵀ)·Bᵀ. That gives the base encoder back: on 222 made-up texts,
  the lowest cosine to the base is 0.999999 in Python and 0.99999976 in Swift.
- **A text's vector** comes from the screen's own tokenizer and windows (`prepare`; whole up to 128 pieces, else
  half-overlapping windows, at most 8). Each window gives the mean of its token vectors. A text read in several
  windows takes the plain mean of its windows' vectors (chosen and tested: `aLongTextIsTheMeanOfItsWindows`). The
  result is scaled to length 1, so the dot product of two vectors is their cosine.
- **Where it lives:**
  - `AmikaCore/Sources/AmikaCore/MeaningEncoder.swift`: `MeaningEncoder` and `ScreenFirstGate`.
  - `MeaningRank.swift`: the nearest N rows, ties broken by key. It is pure: no store, no model.
  - `amika-watch-bridge/bridge/meaning_model.py`: the same definition in Python, reading
    `crisis_model.Encoder` unchanged. It loads from the base files (`MeaningModel.base`, the Mac) or from the
    phone's two files (`MeaningModel.recovered`); `rank` matches `MeaningRank`.
- **Sharing.** `MeaningEncoder` reads the screen model's arrays and copies none of them (the test
  `theScreensModelIsSharedNotCopied` compares buffer addresses). It adds only the factors.
- **Off the main actor, cancellable.** `vectors(_:)` is `@concurrent`. It checks for cancellation before every window.
  CPU only. Nothing is stored, logged or sent.

### The screen goes first, and never waits for this

crisis-reach's four checks, and how each is met and tested:

| Check | How it is met | Test |
|---|---|---|
| Shared base arrays changed in place | The encoder keeps its own `layers` array: copies of the screen's `Layer` values with `low` filled in. A Swift array is copied only when it is written. Nothing writes the shared weight arrays, so they stay the screen's buffers, read-only. | `theScreensArraysAndLayersAreUnchangedAndShared` (made-up file): every array of the model, its routed and closer models included, is the same to the bit after 222 texts are read. The encoder's `qkv.w` and `ff2.w` have the screen's own buffer addresses, so nothing was copied. On the real file, `theScreensVerdictsAreTheSameToTheBit` checks the arrays too. |
| Adapter state left on the shared encoder | The factors live only in the encoder's `layers[*].low`. The screen's `layers[*].low` stays empty. The init refuses a model that already has `low`. | The same test: the screen's `low` is empty before and after, and the encoder's is filled. |
| A lock or queue a crisis read would share with a ranking | There is none. `ScreenFirstGate` is one `Atomic<Int>` (Synchronization). `screen { }` adds 1, runs on the caller's thread and subtracts 1, so it takes no lock and waits for nothing. Meaning work starts a window only while the count is 0. A window already running checks the count before each of its 12 layers and drops out when a screening starts; it is read again later. `MeaningNear`'s vector cache has its own `Mutex`, which the screen never touches. | `aScreeningNeverWaitsForAStepAlreadyRunning`: a step is blocked mid-way on a semaphore, and the screening still runs to its end. The step is told to give way. `aWindowGivesWayAtItsNextLayer`, `noRowStartsWhileAScreeningRuns`, `aWaitingCallCanBeCancelled`. |
| Load order on the phone file | The screen loads first, exactly as now: `CrisisScreen.prepare()`, the whole SHA-checked file. The encoder is built afterwards from that already-loaded model. It reads only the screen file's header (to pair the adapter's SHA) and the 2.7 MB factors file. If the screen's model is not there, there is no encoder and the sheet keeps word ranking (`nearRanker` nil). | The refusal tests (another adapter, a cut file, the wrong SHA). The bits test builds the encoder on a loaded model. |
| Verdict the same to the bit | It follows from the rows above: same arrays, same arithmetic, no shared mutable state. | `theScreensVerdictsAreTheSameToTheBitWithMeaningRunning` (made-up file) and `MeaningRealFilesTests.theScreensVerdictsAreTheSameToTheBit` (real file): `score` (alone, and with a turn before) and `read` bits on every text, measured with no meaning code built and again while `vectors` runs in a loop beside them, with the gate and without. They must be equal. A `CrisisScreen(model:)` on the shared model gives the same `care` as one on its own. The crisis parity suites (route, closer, parity, sentences) were also run with this code in the tree: 0 decisions differ. |

**The gate makes meaning give way only once the screen marks itself.** That needs a hook in `CrisisScreen.swift`,
which is crisis-reach's file and was not edited here. Without the hook, a screening still waits for nothing: the
two only compete for CPU. The exact change:

- add `public let gate: ScreenFirstGate`, set in each `init` with a default `ScreenFirstGate()` parameter;
- in `care(for:)`, change `return locked { careLocked(text, forgotWhenCalled: forgotWhenCalled) }` to
  `return gate.screen { locked { careLocked(text, forgotWhenCalled: forgotWhenCalled) } }`. `gate.screen` takes no
  lock, so this adds no wait to a crisis read.

The app then gives the encoder the screen's loaded model and the screen's `gate`. That needs either a read-only
accessor for the loaded model on `CrisisScreen`, or the app loading the model once and passing it to
`CrisisScreen(model:)`. Both are crisis-reach's choice.

### The seam for memory-see's sheet

`MeaningRank.near(to:among:id:texts:vector:limit:floor:)` reads the caller's own rows in place, through `id` and
`texts`, and makes no copy of them. A row's closeness is its nearest text's cosine, clamped to 0...1. Rows whose
texts have no vector yet are left out. Ties go by id. `MeaningNear` holds the encoder and the vectors read so far
(in memory only). `fill(_:)` reads texts in the background with the screen going first. `near` reads only the query
now (about 50 ms) and ranks. Once memory-see's `MemoryNearRanking` is on the lead, the conformance is three lines
(in the comment on `MeaningNear`), with no adapter that copies rows. Its default floor is 0.65, from set 2's floor
table below; that floor is the lead's to pick.

## The numbers

### Same-fact rows found (tools/meaning_probe.py)

Each set has 40 groups: one anchor row plus 2 rows that state the same fact in other words, among unrelated rows
about the same made-up person. For each anchor, every other row is ranked.

**Set 2: a stranger's set, the one reported.** It was written blind by a writer who saw neither the probe, nor set 1,
nor these tables (`amika-watch-bridge/tests/data/meaning_set2.json`: 1,050 unrelated rows, 1,170 in all). Nothing was
tuned on it. Nothing in the method changed after it was read.

| rows ranked by | in the nearest 8 | in the nearest 12 | groups whole in 8 |
|---|---|---|---|
| words (IDF-weighted stems) | 40 of 80 | 43 of 80 | 12 of 40 |
| base (bge-small, no adapter, mean of tokens) | 75 of 80 | 77 of 80 | 36 of 40 |
| the screen's file as it is (adapter merged) | 53 of 80 | 56 of 80 | 20 of 40 |
| **recovered** (the screen's file + the factors) | **75 of 80** | **77 of 80** | 36 of 40 |

By class, out of 10 each (nearest 8, then nearest 12):

| class | words | base | recovered |
|---|---|---|---|
| number_form | 6, 6 | 10, 10 | 10, 10 |
| plain | 6, 7 | 10, 10 | 10, 10 |
| relation | 5, 6 | 10, 10 | 10, 10 |
| reworded | 0, 0 | 10, 10 | 10, 10 |
| short_name | 5, 5 | 9, 10 | 9, 10 |
| split | 8, 8 | 8, 8 | 8, 8 |
| typo | 7, 8 | 8, 9 | 8, 9 |
| unit | 3, 3 | 10, 10 | 10, 10 |

The bar was "recovered at least 72 of 80 in the nearest 8, and not below base". It is met: 75, the same as base.

**Set 3: a second stranger's set, with rows that share no word.** It was written blind after memory-see's finding
(`amika-watch-bridge/tests/data/meaning_set3.json`: 1,050 unrelated rows, 1,170 in all). The writer was given the
kinds and no lines: a named day for a date, initials for a name, a team's nickname, feet against cm, stone against
kg, a number in words or pairs, a code with its space moved, "half six pm" against 18:30. There are 12 such groups;
the 7 other classes have 4 groups each. Nothing was tuned on it, and nothing changed after it was read. Of the
unrelated rows, 759 are diary lines built from templates (the writer's note), so they may be easier to set apart
than handwritten rows.

| rows ranked by | in the nearest 8 | in the nearest 12 | groups whole in 8 |
|---|---|---|---|
| words | 39 of 80 | 41 of 80 | 16 of 40 |
| base | 68 of 80 | 72 of 80 | 31 of 40 |
| the screen's file as it is | 45 of 80 | 48 of 80 | 17 of 40 |
| **recovered** | **68 of 80** | **72 of 80** | 31 of 40 |

| class (rows) | words, 8 / 12 | recovered, 8 / 12 |
|---|---|---|
| no_shared_word (24) | 0 / 2 | 15 / 17 |
| number_form (8) | 4 / 4 | 7 / 7 |
| plain (8) | 8 / 8 | 8 / 8 |
| relation (8) | 7 / 7 | 8 / 8 |
| reworded (8) | 1 / 1 | 7 / 8 |
| split (8) | 7 / 7 | 8 / 8 |
| typo (8) | 5 / 5 | 7 / 8 |
| unit (8) | 7 / 7 | 8 / 8 |

On set 3, recovered is **below the 72-of-80 bar in the nearest 8: 68.** It equals base, so the factors lose nothing.
The loss is in the new class. Meaning finds 15 of the 24 rows that share no word (words find 0), and 53 of the other
56. Floors on set 3 (recovered): 0.60 gives 68 and +5.95 other rows an anchor; 0.65 gives 66 and +4.6; 0.70 gives 57
and +2.42.

**Set 1: the lead's first set,** now a tuning set (`meaning_set1.json`, 300 unrelated rows). Words 53 of 80, base 80,
merged 50, recovered 80 in the nearest 8.

### A floor for a short list (set 2)

This table covers rows in the nearest 8 *and* at least this close. It gives the same-fact rows offered (of 80) and
the other rows offered per anchor (mean); base and recovered are identical. The lead picks the floor.

| floor | 0.50 | 0.55 | 0.60 | 0.65 | 0.70 | 0.75 | 0.80 | 0.85 |
|---|---|---|---|---|---|---|---|---|
| same-fact rows | 75 | 75 | 75 | 71 | 61 | 46 | 32 | 15 |
| other rows an anchor | 6.12 | 6.12 | 6.03 | 4.08 | 1.62 | 0.50 | 0.05 | 0.03 |

On set 1 the same table reads: 0.65 gives 73 and +1.88; 0.70 gives 64 and +0.47. Set 2's unrelated rows hold
deliberate near misses on the same people. Its writer noted a few borderline rows, such as "lactase tablets" against
a lactose group, so "other rows" there are not all wrong offers.

### Time and memory

| what | where | number |
|---|---|---|
| one row (median of 50 made-up rows, 11.8 pieces each) | Linux x86-64, 4 cores, Swift release, one thread | 51.0 ms |
| 2,000 rows | same | 103.7 s |
| one row / 2,000 rows, made-up weights of bge-small's shape | same | 47.5 ms / 94.8 s |
| one row / 2,000 rows | CI's Mac (core-mac, a debug build, other tests running beside it) | see the round's report |
| memory the encoder adds to the loaded screen | Linux, real files (resident memory before and after) | 5.5 MB (the factors as Float32: 5.3 MB) |
| the factors file | | 2,669,440 bytes (at most 3 MB: met) |
| the .ipa with the file | | **not measured** (183.4 MB before; the file adds about 2.7 MB) |
| anything on an iPhone | | **not measured** (see below) |

Linux uses the plain-Swift matrix loop. Apple platforms use Accelerate. Python (numpy, multi-threaded BLAS) took
about 15 ms a row on the same Linux machine.

**On an iPhone: not measured.** The Device day check is in `docs/DEVICE_DAY.md` ("Meaning check").

## What it cannot do

- It finds rows that **say** the same thing. It does not decide that two rows are the same fact. Rows that differ
  only in a number ("runs 5k" / "runs 10k") sit close, and so do "my sister lives in Leeds" and "my sister hates
  Leeds". Any use that removes or merges a row must show it to the person first.
- English only, as the base was trained. Other scripts get a vector, but it has not been measured.
- At most 8 windows of 128 pieces are read. A longer text's middle is not read, exactly as the screen reads it.
- The made-up rows timed here are 11.8 pieces. A long row costs more: one window's cost grows with its length.
- Set 2 is one writer's 40 groups. "split" (8 of 10) and "typo" (8 of 10) are the weakest classes, and two rows'
  difference does not tell a class's real rate.

## How the file is made and pinned

- `python tools/export_meaning_factors.py OUT.bin` (in `amika-watch-bridge`). It needs only the adapter in git
  (`bridge/crisis_screen_adapter.npz`, pinned by `crisis_model.ADAPTER_SHA256`) and no download.
- The output is deterministic: tensors in name order, the header's keys sorted, no time.
- The header holds the adapter's SHA-256, rank, scale, the folding, the shape and every tensor's name, shape and offset.
- The file is pinned by `MeaningEncoder.sha256`, `.fileName` and `.byteCount`. `PhoneModels/phone_models.json` reads
  those constants (`phone_models.py meaning_pin`), so the two cannot drift.
- `.github/scripts/build_meaning_factors.sh PhoneModels/voice` builds it in `ipa.yml` and `testflight.yml` before
  `phone_models.py fetch`, and refuses any other bytes. `check_ipa.py` counts it with the other bundled files.
- `MeaningEncoder` refuses a factors file that is not the pinned one. It also refuses one written for an adapter other
  than the one the screen's file merged: it compares the screen file's header with its own.
- **When crisis-reach ships a new main adapter, the factors must be made again.** A new route or closer does not need
  that. The pairing check refuses stale factors, and the app then has no meaning vectors, never wrong ones.
- `--tiny DIR` writes the made-up factors and vectors AmikaCore's tests use (`Fixtures/meaning`).
- `--vectors V.json --screen SCREEN.bin` writes the real files' parity vectors (`Fixtures/meaning/real_vectors.json`).
- Swift's real-file tests: `CRISIS_SCREEN_FILE=… MEANING_FACTORS_FILE=… swift test -c release --filter MeaningRealFiles`.

## The plan for the next tasks (memory-see, parity-guard)

**Where vectors live.** `facts.vec` already exists on the phone and is always NULL there. It should hold the 384
Float32s little-endian (1,536 bytes), as memory.py reads its own `vec` (`array("f")`). The Mac's vectors come from
another embedding model (memory.py's `embed`, through Ollama), so a vector must say which encoder made it. Two ways:
a `vec_model` column holding `MeaningEncoder.sha256`'s first 8 characters, or rows whose length is not 384 never
ranking (`MeaningRank` already leaves those out). A store moved between the Mac and the phone re-embeds the rows
whose vectors are not this encoder's.

**When rows are embedded.** Never in a Talk turn's path. In her idle time: after a turn ends and the screen is done,
a background task asks the store for rows with `vec IS NULL` (the newest first). It embeds them through
`vectors(_:)`, through the gate, a few at a time, and writes each vector back only if the row's text is still the
text it read: `UPDATE facts SET vec = ? WHERE key = ? AND text = ?`. A row changed in between keeps NULL and is
taken next time.

**Keeping vectors and text in step:**

- A changed row already sets `vec = NULL` in every write that changes `text` (the upsert's
  `CASE WHEN facts.text = excluded.text THEN facts.vec ELSE NULL END`, the person-line and event rewrites). New
  writes must keep that rule.
- **Undo** (takeback) already saves and restores `vec` with the row, so an undone change gets back the vector that
  matched its text.
- **Delete All** removes the rows, and their vectors with them. Nothing is kept anywhere else. The background task
  must be cancelled first (it checks for cancellation before every window, and a write after Delete All finds no row).
- Forget of one row: the vector goes with the row.

**What a store of 2,000 rows costs once.** On Linux, one thread, release: 104 s of one core, about 3 MB of vectors
(2,000 × 1,536 bytes), and 5.5 MB of memory while the encoder is loaded. **On the phone: not measured.** It runs
once, in the background, in small batches, and a new row afterwards costs one row's time. A query is one vector
plus a dot product per row (2,000 × 384 multiply-adds, well under a millisecond).

**For memory-see** ("might say it too"): show the nearest 8 above the lead's floor, closest first. **For recall:**
mix the closeness into memory.py's existing relevance (the cosine it already adds when an embedding model is set), with
the parity rules that file sets.

### PRIVACY.md, drafted for the lead

> To find memories that say the same thing in other words, the app turns each memory into a list of numbers on your
> iPhone, using a model already inside the app. The numbers are made from your own memories, stay on the phone, hold
> no words, are never sent anywhere, and are deleted with the memory they came from and with Delete All.
