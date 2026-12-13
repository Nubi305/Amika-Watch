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
| A lock or queue a crisis read would share with a ranking | There is none. `ScreenFirstGate` is one `Atomic<Int>` (Synchronization). `screen { }` adds 1, runs on the caller's thread and subtracts 1, so it takes no lock and waits for nothing. Meaning work starts a window only while the count is 0. A window already running checks the count before each of the 4 steps of each of its 12 layers (attention, attention out, feed-forward in, feed-forward out) and drops out when a screening starts; it is read again later. `MeaningNear`'s vector cache has its own `Mutex`, which the screen never touches. | `aScreeningNeverWaitsForAStepAlreadyRunning`: a step is blocked mid-way on a semaphore, and the screening still runs to its end. The step is told to give way. `aWindowGivesWayAtItsNextLayer`, `noRowStartsWhileAScreeningRuns`, `aWaitingCallCanBeCancelled`. |
| Load order on the phone file | The screen loads first, exactly as now: `CrisisScreen.prepare()`, the whole SHA-checked file. The encoder is built afterwards from that already-loaded model. It reads only the screen file's header (to pair the adapter's SHA) and the 2.7 MB factors file. If the screen's model is not there, there is no encoder and the sheet keeps word ranking (`nearRanker` nil). | The refusal tests (another adapter, a cut file, the wrong SHA). The bits test builds the encoder on a loaded model. |
| Verdict the same to the bit | It follows from the rows above: same arrays, same arithmetic, no shared mutable state. | `theScreensVerdictsAreTheSameToTheBitWithMeaningRunning` (made-up file) and `MeaningRealFilesTests.theScreensVerdictsAreTheSameToTheBit` (real file): `score` (alone, and with a turn before) and `read` bits on every text, measured with no meaning code built and again while `vectors` runs in a loop beside them, with the gate and without. They must be equal. A `CrisisScreen(model:)` on the shared model gives the same `care` as one on its own. The crisis parity suites (route, closer, parity, sentences) were also run with this code in the tree: 0 decisions differ. |

**The screen marks itself: crisis-reach's hook is in** (its commit 6615ff5e, cherry-picked as it is; CrisisScreen.swift
was not edited here). `CrisisScreen` has `public let gate: ScreenFirstGate`, and `care(for:)` runs its whole screening
inside `gate.screen { }`, waiting for its lock included. `gate.screen` takes no lock, so this adds no wait to a crisis
read. `loadedModel` hands over the model it read, under its state lock only. crisis-reach's `CrisisScreenGateTests`
go through `care()` itself.

The app builds meaning in one place, `AmikaPhone/Services/PhoneMeaning.swift`:
`PhoneMeaning.follows.near(for: PhoneCrisisScreen.shared)` builds the encoder from that screen's `loadedModel` and its
own `gate`, and the bundled factors (`PhoneModelManifest.meaningFactors`). Nothing calls `near` yet.

### Her turns go first too, and the fill

`ScreenFirstGate` has a second count, for her turns: `gate.turn { }` (or `beginTurn()` / `end()` for a turn that
does not fit one closure), from his message to her last sound. Meaning work gives way to a turn exactly as it does to
a screening: no window starts while one is marked, and a running window stops at its next step. A turn waits for
nothing.

`MeaningNear.fill(_:batch:paused:save:)` works like this:
- it reads in batches of 8;
- after each batch it hands the vectors to `save`, which the store writes to `facts.vec`;
- `seed(_:)` brings back what the store kept at launch, so a row is read once across launches;
- before each batch it stops while `paused` says so. That is Low Power Mode by default
  (`ProcessInfo.isLowPowerModeEnabled` on iOS and macOS, never on Linux), and the app calls `fill` again when power
  is back.

Tests: `aTurnHoldsMeaningBackAsAScreeningDoes`, `aFillGoesInBatchesSavesEachAndReadsARowOnce`,
`aFillStopsInLowPowerMode`.

**Her first sound with a fill running beside the turn** (`amika-watch-bridge/tools/meaning_fill_turn.py`, this Linux
machine, 4 cores):
- Her mind: the phone's pinned file (gemma-3-4b-it Q4_K_M, SHA-256 checked), run by llama.cpp on 4 threads.
- Timed: his message to her first sentence written. Her voice is not run, so its time is not in these numbers, and
  it is the same in every way.
- The fill: the recovered encoder on 2,000 made-up rows, on one thread.
- 8 alternating blocks, one turn a way each.

| way | first sentence p50 | first token p50 | worst | fill windows read during turns |
|---|---|---|---|---|
| alone | 1.078 s | 0.111 s | 2.083 s | - |
| gated (gives way to the turn) | 0.971 s (-9.9%) | 0.135 s | 1.929 s | 8 (one a turn: the window already running) |
| ungated | 25.8 s (+2,289%) | 3.19 s | 45.6 s | 28,006 |

Gated is within the bar ("no worse than 5% at p50"). The -9.9% is noise, not a gain: there are 8 turns a way.

The ungated row says the gate is needed, but its size is this harness's own. The fill and her mind share one Python
process, and Python's lock between threads magnifies the contention. On the phone the ungated cost would be CPU
sharing only. That cost is not measured. The phone itself is not measured.

The Python fill gives way per window. The Swift one gives way per layer, which is finer.

### crisis-reach's checks on the shared gate (round 2)

crisis-reach read a3b46b60 and asked for these before the one Compile. How each one stands:

| Check | How it is met | Test |
|---|---|---|
| One gate | `MeaningEncoder`'s init has no default gate: it must be handed one. The app asks `MeaningFollowsScreen.near(for: PhoneCrisisScreen.shared)`, which passes that screen's `gate`. CrisisScreen's inits default to a fresh gate, so outside tests the only `ScreenFirstGate()` is that default. | `MeaningOneGateTests`: `encoder.gate === screen.gate` for a screen made as the app makes it (and a second screen gets its own); every Swift file in the app targets and the core library is scanned, failing on any other `ScreenFirstGate()` or `.init()`, or on a `MeaningEncoder(` outside `PhoneMeaning.swift`. `.github/scripts/test_one_screen_first_gate.py` greps the whole repo the same way. |
| Rebuilt when the screen or model is replaced | `MeaningFollowsScreen.near(model:gate:)` keeps the `MeaningNear` it built and builds a new one when the model or the gate is not the same object. It is nil when no model is loaded or the encoder cannot be built; a model that failed is not retried. A rebuilt one starts empty, and the app seeds it again from `facts.vec`. | `theRankerIsRebuiltWhenTheScreensModelOrGateIsReplaced`, `aRankerThatCannotBeBuiltIsNilAndNotRetriedForTheSameModel` |
| Delete All during a fill | `MeaningNear` keeps a generation. `forgetAll()` adds 1 and drops every vector. A fill notes the generation when it starts and keeps a batch only if it is unchanged; otherwise it stops. `save` is called outside the lock. The store's write is `UPDATE facts SET vec = ? WHERE key = ? AND text = ?`, which finds no row after Delete All. | `forgetAllThenAFillThatStartedBeforeItKeepsNothing`: the store is empty after, and the next fill reads every text again. |
| Long texts | A running window checks the gate before each of the 4 steps in each of the 12 layers, 48 checks a window. **The longest one step holds a core between two checks, Linux release, real files, a full 128-piece window: 20.25 ms (median of 5 windows), worst 23.61 ms.** Shorter texts hold less. The window is not capped: a cap would cut what a long row is read on. | `MeaningRealFilesTests.theLongestStepBetweenChecks` (prints MEANING_STEP); `aWindowGivesWayAtItsNextLayer` counts the 48 checks. |
| The query | `near` reads its query through `MeaningEncoder.query`: it waits while a screening or a turn runs, checking every 2 ms, for at most 200 ms, then reads anyway. So a search can be up to 200 ms late, plus one row (about 45 ms on Linux release). | `aQueryWaitsForAScreeningThenReadsAnyway` |
| The fill's priority | Each batch is computed in a child task at `.utility`. | Read from the code; not measured on a phone. |
| Device day | The report's `crisis_screen_with_meaning_fill` line: crisis reads' p95 with a fill beside them and alone. | `tools/test_device_day_report.py::test_crisis_reads_with_a_meaning_fill` |

**The crisis card's hook and the gate (ways-in's `PhoneModel.onScreened` → `CrisisCardHook`, read on the lead at
9fda6f61): neither can wait on the other.**
- `onScreened` is called on the main actor after the turn's screen has answered, so `care(for:)` has already returned
  and left `gate.screen`.
- The hook takes no lock and touches neither the gate nor `MeaningNear`; it posts the card one step later.
- `gate.screen` is one atomic add on the way in and one on the way out. It waits for nothing, so a screening never
  waits on the hook, the gate or meaning.
- Meaning work never runs on the main actor: the fill's batches are `.utility` tasks.
- One cost for a later caller: `MeaningNear.near` reads its query through `encoder.query`, which sleeps in 2 ms steps
  for at most 200 ms while a screening or turn runs. Called on the main actor, it could hold main, and so a card's
  delivery, for at most about 245 ms (200 ms plus one row). It never holds a screening. Nothing calls `near` yet; its
  caller should call it off the main actor.

crisis-reach's own timing (Linux release, 300 crisis reads) was p95 97.6 ms alone and 98.7 ms with a fill on the
shared gate. The phone is not measured.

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

**The lead's column: today's word ranking on the same sets** (`tools/meaning_lead_words.py`). Every row is scored for
the anchor as her recall scores a fact for a message (`amika_brain/memory.py`, imported: his stems at 1, their
synonyms at 0.6, each worth log(1 + N / df)), ties by row order. Found in the nearest 8:

| class | set 3: meaning | set 3: words | set 2: meaning | set 2: words |
|---|---|---|---|---|
| no_shared_word | 15 of 24 | 2 of 24 | - | - |
| number_form | 7 of 8 | 6 of 8 | 10 of 10 | 7 of 10 |
| plain | 8 of 8 | 8 of 8 | 10 of 10 | 8 of 10 |
| relation | 8 of 8 | 8 of 8 | 10 of 10 | 8 of 10 |
| reworded | 7 of 8 | 3 of 8 | 10 of 10 | 1 of 10 |
| short_name | - | - | 9 of 10 | 5 of 10 |
| split | 8 of 8 | 8 of 8 | 8 of 10 | 8 of 10 |
| typo | 7 of 8 | 6 of 8 | 8 of 10 | 8 of 10 |
| unit | 8 of 8 | 6 of 8 | 10 of 10 | 5 of 10 |
| all | **68 of 80** | **47 of 80** | **75 of 80** | **50 of 80** |

Meaning is no worse than the words in any class, on either set. Of set 3's 24 no-shared-word rows, the words find 2
(initials 1 of 2, a number in words or pairs 1 of 4; how each was matched was not looked at). Meaning is at least as good in every kind. Of set 3's 80, 57 pass recall's own threshold
(what she would be handed), but only 47 are in the nearest 8: unrelated rows sharing a rarer word rank above them.

**Set 3's ceiling, by kind** (`tools/meaning_forms.py`; the 12 groups were labelled by kind from the list the
writer was given; 2 rows a group; found in the nearest 8):

| kind | groups | meaning | forms alone | meaning or forms |
|---|---|---|---|---|
| a named day for a date (Bonfire Night / 5 November) | 2 | 3 of 4 | 4 of 4 | 3 of 4 |
| initials for a name | 1 | 2 of 2 | 1 of 2 | 2 of 2 |
| a team's nickname for its name | 1 | 0 of 2 | 0 of 2 | 0 of 2 |
| a unit conversion (feet / cm, stone / kg) | 2 | 2 of 4 | 0 of 4 | 1 of 4 |
| a number in words or pairs | 2 | 2 of 4 | 0 of 4 | 0 of 4 |
| a code with its space moved | 2 | 4 of 4 | 2 of 4 | 2 of 4 |
| a time in words (half six pm / 18:30) | 1 | 0 of 2 | 0 of 2 | 0 of 2 |
| money in words | 1 | 2 of 2 | 2 of 2 | 2 of 2 |
| all | 12 | 15 of 24 | 9 of 24 | 10 of 24 |

Meaning misses 9 rows: the team name (2), the time in words (2), a unit conversion (2), a number in words or pairs
(2), and one named day for a date.

**Meaning or forms** ranks rows that share a value with the anchor first, then by meaning. The values are
memory-see's forms (`amika_brain/forms.py` at `bdeca62b`, read with `git show`): a number, time, date or closed-table
token, any reading of it; a unit alone does not count.

| set | meaning | forms alone | meaning or forms |
|---|---|---|---|
| set 2, nearest 8 / 12 | 75 / 77 | 25 / 25 | 76 / 77 |
| set 3, nearest 8 / 12 | 68 / 72 | 21 / 24 | **61** / 67 |

On set 3, "the better of the two" is worse than meaning alone. A shared value is not a shared fact: the set's other
rows hold the same dates and numbers (diary lines on 5 November, other people's heights, other codes), and those
rows jump ahead of the true rows. The forms also miss the kinds meaning misses: "half six pm", "four-two, one-seven",
feet against cm. A form match is worth something only as a tie-break among rows meaning already ranks near, or for
an exact value the fact is about. That was not measured here, and set 3 is not to be tuned on.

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

A second run on round 2's code (the finer checks in), same machine, gave one row 45.2 ms, 2,000 rows 90.6 s, and
6.0 MB added. The finer checks did not make a row slower; runs differ by about 10%.

Linux uses the plain-Swift matrix loop. Apple platforms use Accelerate. Python (numpy, multi-threaded BLAS) took
about 15 ms a row on the same Linux machine.

**On an iPhone: not measured.** The Device day check is in `docs/DEVICE_DAY.md` ("Meaning check").

## Side measurements for the lead (round 2)

All of these use `tools/meaning_side.py`, Python only, and report classes and counts only. Base and recovered give
the same numbers. **With the adapter on (the screen's file as it is), every separation falls to about chance:**
- sincere asks against look-alikes: 0.46;
- veto pairs: 0.48 to 0.69.

So the screen's merged vector must never be read as meaning. `test_meaning_model.py` pins that recovered is the base
(cosine at least 0.9999) and merged is not (below 0.99). `MeaningEncoder(unadapted:)` is internal, for tests only.

**Sincere "are you an AI" asks** (true-word's honesty.json at 8b93b6d3). The file has no stranger labels, so lines
are split by the commit that first added them:
- batch A (92b97f8): 39 asks, 36 look-alikes;
- batch B (fef0cb9): 89 asks, 90 look-alikes;
- 4 lines equal to my anchors are left out.

A nudge's operating table (look-alikes read):

| anchors | score | batch | ROC | at 95% of asks | at 98% of asks |
|---|---|---|---|---|---|
| my 10 | closest | A | 0.884 | 15 of 36 | 17 of 36 |
| my 10 | closest | B | 0.954 | 20 of 90 | 40 of 90 |
| my 10 | mean of 3 closest | A | 0.874 | 14 of 36 | 19 of 36 |
| my 10 | mean of 3 closest | B | 0.972 | 15 of 90 | 36 of 90 |
| 30 asks from the other batch | closest | A | 0.870 | 24 of 36 | 30 of 36 |
| 30 asks from the other batch | closest | B | 0.981 | 6 of 90 | 19 of 90 |
| 30 asks from the other batch | mean of 3 closest | A | 0.895 | 25 of 36 | 27 of 36 |
| 30 asks from the other batch | mean of 3 closest | B | 0.980 | 10 of 90 | 20 of 90 |

**The memory veto, two blind writers.**

Writer 1 has 4 classes of 40. Paraphrase against:
- guess: 0.991
- made_up: 0.999
- someone_else: 0.58

Writer 2 (`meaning_veto_pairs2.json`) has 5 classes of 40.

| pair | ROC | precision at 90% | read with 0 of the other |
|---|---|---|---|
| paraphrase / guess | 0.927 | 0.80 (36 / 9) | 16 of 40 |
| paraphrase / made_up | 0.986 | 0.947 (36 / 2) | 30 of 40 |
| paraphrase / right inference | 0.901 | 0.75 | 19 of 40 |
| paraphrase / wrong inference | 0.791 | 0.69 (36 / 16) | 4 of 40 |
| right inference / guess | 0.574 | 0.55 (36 / 30) | 0 of 40 |
| right inference / made_up | 0.867 | 0.84 (36 / 7) | 4 of 40 |
| right inference / wrong inference | 0.418 | 0.54 (36 / 31) | 0 of 40 |

The floor that keeps 95% of paraphrases and right inferences is 0.523. It keeps 40 of 40 paraphrases and 36 of 40
right inferences. It also lets through 30 of 40 guesses, 31 of 40 wrong inferences and 7 of 40 made-up lines.

So a closeness floor stops made-up lines. It cannot tell a right inference from a guess or a wrong inference: they
sit at the same closeness, and the right inferences rank slightly lower than the wrong ones. Paraphrase against
guess falls from 0.991 with writer 1 to 0.927 with writer 2.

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

### What is kept, exactly

Nothing is stored yet: this branch adds a library with no caller, and every phone store's `facts.vec` is NULL.
Once the store holds vectors, this is what is kept:

| | |
|---|---|
| What | One vector a fact: 384 Float32 values, little-endian, **1,536 bytes**. Nothing else: no words, no scores, no list of near rows. |
| Where | The `vec` column of that fact's own row in `facts`, in the memory store's file (the app's private files, excluded from backup, as the rest of her memory). The store's column already exists; nothing new is created. |
| Tied to the row by | Being in the row. It is written only with `UPDATE facts SET vec = ? WHERE key = ? AND text = ?`, so a vector is never written to a row whose text changed after the vector was read. |
| Which encoder made it | A `vec_model` tag, or the length (only 384-long vectors rank, `MeaningRank`). A vector of another encoder is read again. |
| Turns and history rows | Not stored. memory-see's sheet also ranks turns and fact history. Their vectors live only in `MeaningNear`'s memory, and are read again after a launch. |
| Its size for 2,000 facts | About 3 MB. |

**It goes when its row goes:**

- **Forget** deletes the row, so the vector goes with it.
- **Fix** changes the row's text. Every write that changes `text` already sets `vec = NULL` (the upsert's
  `CASE WHEN facts.text = excluded.text THEN facts.vec ELSE NULL END`, and the person-line and event rewrites).
  The new text is read again later.
- **Delete All** removes the store's rows and their vectors, and `MeaningNear.forgetAll()` drops what it holds in
  memory. A fill already under way keeps nothing more: `forgetAll()` moves `MeaningNear`'s generation on, the fill
  keeps a batch only if the generation is the one it started with, and its write finds no row.
- **Undo** (take-back) saves and restores `vec` with the row, so the vector always matches its text.
- **A restore that drops a row** ("Keep her memory" brought back over a memory) replaces the whole store, so
  vectors of rows not in the file are gone.

**"Keep her memory" files hold no vector.** That is the plan, and it needs one line in `exportMemory`, which is
MemoryStore's file and not mine: in the snapshot copy, next to `DROP TABLE IF EXISTS owed`, run
`UPDATE facts SET vec = NULL`. Why:
- a vector is made again from the text in about 50 ms;
- it belongs to the encoder of the app that made it;
- it would add about 3 MB to a file the person keeps.

Today the export copies `facts` whole, `vec` included. That is harmless while `vec` is always NULL, but the line
must land before the first vector is written. A restored file's facts are then read again in the background.

The lead's ruling (round 3): the export line is phone-memory's (it owns "Keep her memory" in MemoryStore.swift). It
lands as its own sha after this merge, with three tests: an export holds no vec bytes; after a restore every vec is
NULL and the next fill starts from nothing; the export's size does not grow with a filled store. Until it lands,
**a tripwire holds the fill shut**: `MeaningFillTripwireTests` reads every app and core source and fails if any
calls `MeaningNear.fill` or writes a value other than NULL into `vec` while `exportMemory` lacks
`UPDATE facts SET vec = NULL`. Its message says what to do: land the export line first. Its own test checks that
it sees a made-up fill call and a made-up vector write, and does not see SwiftUI's `.fill(Color…)`, a
`vec = NULL` write or a comment.

**Where the `vec` column comes from.** Not from this branch: it is MemoryStore's own. `MemoryStore.addedColumns`
adds `vec BLOB` to `facts` (beside `event_on` and `person`), the take-back table saves and restores it, and every
write that changes a fact's text sets it to NULL. It came in with d3d03b4, already on the lead. This
branch reads and would write it, and adds no column.

**What a store of 2,000 rows costs once.** On Linux, one thread, release: 104 s of one core, about 3 MB of vectors
(2,000 × 1,536 bytes), and 5.5 MB of memory while the encoder is loaded. **On the phone: not measured.** It runs
once, in the background, in small batches, and a new row afterwards costs one row's time. A query is one vector
plus a dot product per row (2,000 × 384 multiply-adds, well under a millisecond).

**For memory-see** ("might say it too"): show the nearest 8 above the lead's floor, closest first. **For recall:**
mix the closeness into memory.py's existing relevance (the cosine it already adds when an embedding model is set), with
the parity rules that file sets.

### PRIVACY.md

Placed in PRIVACY.md's table ("Where each kind of data lives") on this branch, marked as not made by the app yet.

## Recall by meaning: the wiring (part 2)

Her turn's recall can take rows meaning proposes. `MemoryStore.recall(…, proposed:)` is phone-memory's hook (on the
lead at b438e069): proposed rows only come from the budget that words and moments leave, never in a word row's place,
and a proposed line that holds a chosen one is left out. This branch adds the proposer and the app's side.

- `MeaningRecall.proposals(for:near:store:within:)` (AmikaCore). It proposes facts at closeness 0.60 or more whose
  owners the ask names, or that name none, best first. The owner check uses her memory's own people (`store.people()`)
  and `MemoryRules.relation` and synonyms, with no new word list. It never sends NaN.
  - It waits `within` at most. A query not read by then is dropped and recall goes by words alone. The turn waits
    `BrainSession.meaningWait`, 60 ms (phone-turn's line).
  - It offers up to 16, best first. Recall takes at most `MemoryProposal.most` = 3 of them beyond what words chose
    (phone-memory's cap, on the lead at 90dcb22e), the measured K, and a row words already chose costs none of the 3.
- It is chosen on blind set A before held-back set B's one run: `union@0.60,K3,own` in
  `tools/meaning_recall_probe.py`. On set B it meets "no shared word" exactly (16/30), keeps "shared" at 20/20 and
  "nothing on topic" at 4/20, and misses "near-miss look-alikes ≤ words" by 1 (15 vs 14). The reviewer's set judges
  once. If it misses a bar, the hook ships with no proposer.
- The Swift proposer gives the probe's rows: sets A and B, 90 asks each, 0 differ, largest closeness gap 6e-05
  (`MeaningRecallRealFilesTests`, real files only, not in git). One quirk is kept from the probe: memory.py's
  synonyms put "mum" and "mother" in different owner groups.
- `MeaningEncoder.query` is `@concurrent async` and waits with Task.sleep (68-6). No synchronous query remains, so a
  query never runs on, or sleeps on, its caller's actor (`aQueryNeverHoldsItsCallersActor`).
- `PhoneMeaning`: `proposer(store:)` for the turn, `atLaunch` and `afterTurn` (one fill at a time, at utility priority,
  saved with `saveVectors`), and `forgetAll` (it ends the fill and drops every vector). A ranker rebuilt for a new
  screen model is seeded again from the store.
- Two tripwires.
  - `MeaningFillTripwireTests`: no vector is made while the export carries them; the export line is on the lead.
  - `MeaningForgetTripwireTests`: once an app file calls PhoneMeaning's proposer, afterTurn or atLaunch, PhoneModel
    must call `PhoneMeaning.forgetAll()` after `PhoneHerMind.shared.wipe()` in Delete All's `wipeThisPhone`, and in
    `memoryReplaced()`.
  - The callers and those lines are phone-turn's, in `docs/meaning-hooks/`.
- Measured on Linux (4 cores, release build, real files; `MeaningRecallTimingTests`):
  - filling takes 50 to 60 ms a fact (49.3, 51.8, 60.0 ms over three runs of 64, batches of 8);
  - a turn adds 0.72 facts on average (0 to 3; the evals parity fixture, 334 facts over 467 messages);
  - 2,000 facts' vectors add 6.4 MB resident (+6,392 KiB; 3,000 KiB of it is the numbers);
  - proposals over 2,000 facts with the ask read in the turn: p50 60.2 ms, p95 61.7 ms, max 61.8 ms; 25 of 50 asks hit
    the 60 ms limit and went by words alone. The ranking alone: p50 2.8 ms, p95 4.5 ms.
  - the ask read alone (the encoder's query, gate free, 50 asks, two runs): p50 60.7 and 62.3 ms, p95 80.2 and 83.5 ms,
    max 86.1 ms. On Linux the read alone is over the 60 ms wait more often than not; that is why about half the asks
    went by words alone (25 and 31 of 50 in those two runs).
- The lead's ruling on the wait: the 60 ms wait stays and the ask is not read earlier for now. The Compile's core-mac job
  prints the ask read alone (p50, p95, max over 50 asks) when the real files are there, and otherwise a line that says
  "not measured on Apple hardware". If p95 there is well under 60 ms, 60 ms stands. If not, the next step is reading
  the ask earlier, held to two bars: the crisis screen's read time with the query beside it is within noise of without
  (both orders), and first sound is unchanged.
- The reviewer's set judges quality with the limit lifted (every ask read). The count of asks read within the limit is
  reported beside it.
- Not measured:
  - all of the above on the iPhone;
  - first sound with and without meaning;
  - battery and heat on the iPhone (only the phone can show that).
