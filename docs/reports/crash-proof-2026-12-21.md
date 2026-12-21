# Crash-proof report (docs/briefs/crash-proof.md), 2026-12-21

Branch `claude/v15-crash-proof`. Steps: `dbabc0f` (step 1), `5caaaaa` (step 2), `0b1d088` (step 3), step 4 (the
apps; its sha is in the lead's message and the branch log). Each step's gate (`.github/scripts/check_all.sh`) exited 0
before its push.

How each fix is proved: a test that traps, hangs or fails its time bound on the old source (the old file put back
with `git show <old>:<path>`, the test run, the file restored) and passes on the new. App files (AmikaPhone,
AmikaWatch, Shared, AmikaShare) do not build on Linux: their logic was moved into AmikaCore helpers with tests here,
and the old app expressions were run alone on Linux to show the trap (below). Their compile is the macOS Compile run.

## The crash lint (step 1)

`.github/scripts/lint_crash.py`, run by `check_all.sh` and `ci.yml`, with `test_lint_crash.py` (9 tests). Classes:
`try!`, `as!`, traps (`fatalError`, `precondition`, `preconditionFailure`), a force unwrap of outside input (a parse,
file, network or decode call followed by `!`), a force unwrap of a collection's end (`.first!`, `.last!`, `.max()!`
and the like), and blocking waits (`DispatchQueue.main.sync`, `.wait()`, `Thread.sleep`, `sleep(`). Every allowed line
carries its reason; an allowed line no longer in the code fails the lint. The test shows the old `Soul.cardLine` line
is caught at `a33feda` and gone now. Result: "none outside the allow-list in 444 files".

## Fixed, by file and class

| File | Class | What happened before | Test (fails on the old code with) |
|---|---|---|---|
| AmikaCore AudioChunks.swift (`ChunkAssembler`, `PlaybackBuffer`) | integer overflow, unbounded range from the wire | an index of Int.max overflowed; a total of Int.max allocated 17.9 GB or hung | CrashProofTests (overflow at :130; "failed to allocate 17884512192 bytes"; 300 s timeout) |
| AmikaCore WholeNumber.swift (new), HandsWeather, Recap, MorningDay, HomeLines, HandsHealth, HealthSamplingPolicy | Int(Double) trap | a weather or health number past Int trapped | CrashProofTests ("Double value cannot be converted to Int") |
| AmikaCore Soul.swift `cardLine` | force unwrap of outside input | `rest.range(of:)` is nil for "they🏻" while the regex matched | CrashProofTests ("Unexpectedly found nil", Soul.swift:772) |
| AmikaCore BrainLearn.swift (learn loop) | actor reentrancy, `removeFirst` on empty | an exchange that left the queue during the learn call (a crisis verdict) trapped | CrashProofLearnTests ("Can't remove first element from an empty collection", :465) |
| AmikaCore MemoryForms.swift `wordsToDigits` (audit 4) | integer overflow | "one hundred hundred …" trapped on every Forget that read the turn; the final sum too (the Fable review's M1) | CrashProofAuditTests (overflow at MemoryForms.swift:243, then at the sum) |
| AmikaCore HandsReminder.swift `ownClause`, Hands.swift `twoParts`/`readWhole`, SpokenForms.swift `oneSpace` (audit 5) | super-linear regex, quadratic loop | 31 s, 26 s and 14 s on long messages (also MacNeed.of via Hands.intent); 46 s on 20,000 spaces (the review's S1) | CrashProofAuditTests (10 s bound; now under 1 s on 1,000 spaces, 400 joiners and 2,000 commas, and within the bound on 20,000 spaces). `twoParts` tries every joiner up to 32, past that the first and last 16 (a nine-item list before a second order still splits: the review's M2) |
| AmikaCore BodyClip.swift, ClipVideo.swift (audit 16) | Int(Double) trap | a canvas of 1e19, inf or NaN passed `problem()` | CrashProofAuditTests |
| AmikaCore MemorySQLite.swift `MemoryValue.int` (audit 17) | Int64(Double) trap | a REAL past Int64 in an imported file | CrashProofAuditTests ("cannot be converted to Int64") |
| AmikaCore WCMessage.swift `Reader.int` (audit 18) | Int(Double) trap | a Watch number past Int | CrashProofAuditTests |
| AmikaCore WakeWord.swift `WakeSnippetAssembler` (audit 18) | unbounded range from the wire | `0..<total` with a negative total | CrashProofAuditTests ("Range requires lowerBound <= upperBound") |
| AmikaCore ClockDrift.swift `amount` (audit 19) | Int(Double) trap | a Mac clock off by 1e300 s | CrashProofAuditTests |
| AmikaPhone PhonePlaceReminders.swift via AmikaCore AsyncOnce (audit 3) | actor reentrancy | two calls during `await CLMonitor(_:)` opened two monitors with one name | CrashProofAppTests (one making for 20 callers); the old pattern, run alone: 5 callers opened 5 |
| AmikaPhone MemoryNightTask.swift via AmikaCore FirstOnly (audit 6) | main-thread work, task not completed at expiry | the pass ran on main; expiry only cancelled a Task that never checked | CrashProofAppTests (one completion of 100); the pass now runs detached |
| AmikaPhone LiteVoice.swift, PhoneAlwaysListening.swift, AnalyzerSpeech.swift, AmikaWatch AudioManager.swift, AlwaysListeningEngine.swift via AmikaCore AudioFrames (audit 9, 10) | division by a 0 Hz rate, AVAudioFrameCount(inf) trap; a tap on a 0 Hz format | a route change's 0 Hz format trapped every tap | CrashProofAppTests; the old expression, run alone: signal 4 |
| AmikaWatch AudioManager.swift `node.play()` (audit 11) | exception from a stopped engine | play() after the engine stopped between the check and the call | not runnable on Linux: `engine.isRunning` is checked at the call |
| AmikaWatch AudioManager.swift `onChunk` (audit 19) | data race | the Lab swapped the handler on main while the tap thread called it | not runnable on Linux: the handler is now under the pipeline's lock (called outside it, so no deadlock) |
| AmikaCore ModelFetch.swift (audit 8) | memory growth | every 1 MiB chunk of a multi-GB model stayed in the autorelease pool until the fetch returned | ModelFetchTests still pass; the pool exists only on Apple platforms, its memory is not measured |
| Shared ArtPackDisplay.swift via AmikaCore ByteLRU (audit 12) | unbounded cache | every decoded pack image kept; watchOS has no memory warning | CrashProofAppTests (cap held, least recently used goes first); caps 24 MB Watch, 96 MB iPhone, not measured on a device |
| AmikaShare ShareViewController.swift (audit 14) | memory in an extension | the whole photo was loaded as Data before its thumbnail | HandsMoreReviewTests still holds; the file is read by ImageIO; not measured on a device |
| AmikaPhone Live3D/Live3DStage.swift (audit 15) | main-thread file read | the VRM (tens of MB) read on main | not runnable on Linux: read in a detached task, applied on main |
| MindLlama MindLlamaEngine.swift sampler (audit 19) | Int32(Int) trap | a decoded MindSampling with topK or repeatLastN past Int32 | not built on Linux: `Int32(clamping:)` |

## Left, with the reason

- Audit item 1 (WatchViewModel.swift `{ _ in }` and the lint_isolation.py regex): crash-hunt's, by the lead's split.
- Audit item 2 (MindGovernor resign timeout leaves Metal loaded): already fixed (review B-2): `leaveEngine` frees the
  GPU model as the timed-out reply leaves; MindGovernorLoadTests.swift:324 checks it.
- Audit item 7 (main-thread work at launch): checked; the Watch init reads small UserDefaults values, the iPhone's
  `prepareIfReady` opens SQLite and reads SOUL.md, and PhoneMind loads its model lazily. No stall was measured, so
  nothing is moved without a device trace.
- Audit item 13 (widget stills): each still composites the pack's full-size layers inside the widget extension. The
  fix is a design change (the app writes small pre-rendered stills to the App Group) and needs a device memory
  measurement; not done here.
- BrainCare's digit unwraps (audit 19): allowed in the lint with their reason: the patterns are `\d{1,2}` and the
  digits read are at most 15, so `Int(...)!` cannot fail.
- The lint's allow-list: crisis regexes (`try!` on fixed patterns, kept so the crisis screen never loses a fallback,
  R-022), fixed URLs, preconditions on programmer errors, and collection ends guarded on the same line. Each entry
  names its reason in `lint_crash.py`.
- A claim of mine withdrawn: StreamRelay's empty audio does not trap (`StreamSentence.audio` already returns nil);
  that change and its test were dropped.

## The Fable review (CHANGES), and what was done

- M1, M2 and S1: fixed as in the table, each with a test that fails on the code before the fix.
- S2: the lint has 9 tests (corrected above). S3: the constant sits under its own comment. S5: the one-making test now
  waits until all 20 callers are inside `value()`.
- S4 (left): at expiry the night task is completed, but the detached pass goes on until iOS suspends the app; the pass
  is one transaction, so a cut-short pass keeps none of it. Whether the memory file sits in an App Group container
  (where a suspension holding the SQLite lock is its own kill) is not checked.
- S6 (left): `engine.isRunning` narrows the `play()` race; closing it needs an Objective-C exception catch.
- S7 (left): only the file read moved off main; `Live3DSpringCenter.apply` still parses on main.

The re-review of d5e6a49 said MERGE. It ran a differential over 4,553 order sentences and found that `oneSpace`
changes no reading of single-spaced input, and that tab, NBSP and double-space variants now read as their plain
sentence. Its S8 (a doc comment out of place) is fixed. Its S9 is not this branch's: an order with leading
whitespace ("  Amika, how much did I sleep?") reads as no order, before and after. That is a follow-up for the owner
of `Hands.intent`'s callers.

## Not measured

Memory and time on a device for items 6, 8, 12, 14 and 15; any of the app-side fixes compiling until the macOS Compile
run passes on this branch.
