---
title: Notes from branch claude/v15-crash-proof
type: branch-notes
branch: claude/v15-crash-proof
---
# Notes from branch `claude/v15-crash-proof`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-75100 Outside Doubles become whole numbers through WholeNumber.of
Decision: a Double from outside the app (weather JSON, Health, sensors) is converted by `WholeNumber.of`: NaN or infinity reads as 0, and values past ±1e15 are held at that cap, not trapped.
Why: `Int(1e300)` trapped on a finite weather value (see the Int(Double) finding). Applied in HandsWeather, Recap, MorningDay, HomeLines, HandsHealth and HealthSamplingPolicy.

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L267 agent","b81a74c1:L443 tool"],"by":["claude-code"]} -->

## D-75101 Audio chunk index and total are capped at 6,000 chunks
Decision: `AudioChunker.maxChunks` = 6,000 (9,600-byte chunks, about 57 MB, past ten minutes of voice). A chunk index or `total_chunks` past it is dropped by ChunkAssembler and the playback buffer.
Why: an index of Int.max overflowed and trapped, and a total of two billion tried to allocate 17.9 GB (see the chunk finding).

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L245 agent","b81a74c1:L443 tool","b81a74c1:L460 tool"],"by":["claude-code"]} -->

## D-75102 Crisis screen's try! regexes stay on the lint allow-list
Decision: the two `try!` regexes in the crisis screen are allow-listed in lint_crash.py, not rewritten.
Why: a fallback that never matches would quietly switch the crisis screen off, which is worse than a trap that shows in tests (R-022).

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L620 agent","b81a74c1:L274 agent"],"by":["claude-code"]} -->

## F-build-75100 Recap.weather is on Recap, not Recap.Lines
Test code calling Recap.Lines.weather(MorningWeather, ...) (unverified) failed with `error: type 'Recap' has no member 'Lines'`. `static func weather` is on `public enum Recap` in AmikaCore/Sources/AmikaCore/Recap.swift (line 236), so call Recap.weather(...) (unverified).

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L419 tool","b81a74c1:L424 agent","b81a74c1:L429 agent"],"by":["claude-code"]} -->

## F-crash-75100 Foundation on Linux: a pronoun with a skin-tone mark matches the regex but range(of:) is nil
Tried: range(of: m.group(0))! (unverified) in `Soul.cardLine` (AmikaCore/Sources/AmikaCore/Soul.swift:772) on the text "they🏻 came". NSRegularExpression matches "they" there, but `range(of: "they")` returns nil, so the force unwrap trapped with `Fatal error: Unexpectedly found nil while unwrapping an Optional value`. Worked: use the regex match's own range. Not verified on Apple's Foundation.

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L340 agent","b81a74c1:L443 tool"],"by":["claude-code"]} -->

## F-crash-75101 Int(Double) traps on huge outside values
`Int(x)` on a Double past Int's range traps. A weather server's 1e300 degrees reached `Int(1e300)` and failed with `Fatal error: Double value cannot be converted to Int because the result would be greater than Int.max`. Worked: `WholeNumber.of` (AmikaCore/Sources/AmikaCore/WholeNumber.swift).

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L443 tool","b81a74c1:L267 agent"],"by":["claude-code"]} -->

## F-crash-75102 Chunk index Int.max overflows ChunkAssembler.missing
With an index of Int.max from the Watch, `ChunkAssembler.missing` did `max() + 1` and trapped with `Swift runtime failure: arithmetic overflow` at AmikaCore/Sources/AmikaCore/AudioChunks.swift:130. A `total_chunks` of two billion made `0..<total` try to allocate `failed to allocate 17884512192 bytes` (playback buffer, AudioChunks.swift:250) or ran past the test timeout (rc=124). Worked: indices and totals past `AudioChunker.maxChunks` (6,000) are dropped.

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L443 tool","b81a74c1:L460 tool","b81a74c1:L466 tool"],"by":["claude-code"]} -->

## D-75103 Crash-proof step 1 (dbabc0f): bound chunk numbers, whole numbers and the crash lint
Decision: bound watch-chunk indexes and counts at 6,000 (AudioChunks), convert outside numbers through WholeNumber.of, fix Soul.cardLine's skin-tone crash, and run lint_crash.py in check_all.sh and CI with an allow-list.
Why: on the old code a chunk index of Int.max overflowed, a count of two billion tried to allocate 17.9 GB or hit the 300 s timeout, and a weather reply of 1e300 degrees crashed the whole-number conversion. The crisis screen's two try! lines stay on the allow-list on purpose: a fallback that never matches would quietly turn the screen off (R-022).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L633 agent","b81a74c1:L669 agent","b81a74c1:L770 agent"],"by":["claude-code"]} -->

## D-75104 Crash-proof step 2 (5caaaaa): the learn loop stores nothing for an exchange that left the queue mid-call
Decision: in BrainLearner, when a crisis verdict takes the exchange in flight out of the queue during its call, the call's end stores nothing for it.
Why: on the old code the test trapped with "Fatal error: Can't remove first element from an empty collection" at BrainLearn.swift:465 (queue.removeFirst on an emptied queue); on a longer queue it removed the wrong exchange.
Rejected: the StreamRelay empty-audio change; StreamSentence.audio already returns nil for empty data (StreamEvents.swift:49-52), and the old code passed that test, so it was reverted.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L706 tool","b81a74c1:L716 tool","b81a74c1:L720 agent","b81a74c1:L755 tool","b81a74c1:L766 tool"],"by":["claude-code"]} -->

## D-75105 Crash-audit item 1 belongs to crash-hunt, not this session
Decision: skip the unmarked `{ _ in }` closure at WatchViewModel.swift:1471-1472 and the lint_isolation.py:39 regex gap; they are crash-hunt's.
Why: the lead's message: "Lead, crash-proof: one owner per item. crash-audit item 1 (the unmarked `{ _ in }` closure at `WatchViewModel.swift:1471-1472`, plus the `lint_isolation.py:39` regex gap) is crash-hunt's, since isolation is its class. Skip it. Every other item on the list is yours."

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L784 tool"],"by":["claude-code"]} -->

## D-75106 Spelled-number overflow in MemoryForms.wordsToDigits ends at the word before (not yet tested)
Decision: make the running total and current step optional in wordsToDigits (MemoryForms.swift), so a spelled number that would overflow stops at the word before.
Why: another session's probe reported "Swift runtime failure: arithmetic overflow" at `MemoryForms.swift:243:78`, reached from forgetPlan, fixPlan and spokenForgetOffered.
Status: edited at L807; no test run yet.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L784 tool","b81a74c1:L791 agent","b81a74c1:L807 agent"],"by":["claude-code"]} -->

## F-crash-75103 Overlapping whitespace regexes make Hands.read and twoParts slow
Tried: timing probe on Hands.intent with input "a," repeated 645 times: MacNeed.of, Hands.intent and twoParts each took about 1.5 s per call (route and ownClause were fast). Cause: Hands.read/readWhole and the `\s*,?\s+` joiner patterns overlap and backtrack. Rewriting them to (?:\s*,)?\s+ (unverified) did not cut Hands.read (still 1.446 s). What was changed after (not measured yet): readWhole made linear and twoParts joiners capped at `joinersTried = 8`.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L835 tool","b81a74c1:L851 tool","b81a74c1:L867 tool","b81a74c1:L881 agent","b81a74c1:L885 tool"],"by":["claude-code"]} -->

## D-75107 Crash-proof: item 2 counted as fixed; items 1, 7 and 13 left with reasons
Decision: item 2 is already handled by leaveEngine (test MindGovernorLoadTests.swift:324); item 1 belongs to crash-hunt; item 7 has no heavy launch work found in prepareIfReady; item 13 (widget stills) needs pre-rendered stills and a device measurement.
Why: checked in the code (PhoneMind loads its model lazily, so no hash or load at init); item 1 is crash-hunt's per D-75105.
Rejected: moving launch code without a device trace.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1199 agent","b81a74c1:L1200 agent","b81a74c1:L1258 agent","b81a74c1:L1260 tool","b81a74c1:L1332 agent","b81a74c1:L1341 tool"],"by":["claude-code"]} -->

## D-75108 Hands.twoParts tries joiner counts up to 32
Decision: twoParts tries every joiner count up to 32; longer lists stay one order.
Why: Fable review M2: with the cap at 8 (Hands.joinersTried = 8), a nine-item list followed by a second order was not split.
Rejected: none stated.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1748 subagent","b81a74c1:L1778 agent","b81a74c1:L1809 agent"],"by":["claude-code"]} -->

## D-75109 Crash-proof reports to the lead through its final reply
Decision: the worker reports to the lead in its final reply, and the user forwards it, not through send_message.
Why: send_message was refused: 'non-retryable (elevated_session_untrusted_device)'.
Rejected: retrying send_message.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1877 agent","b81a74c1:L1878 tool","b81a74c1:L1893 agent"],"by":["claude-code"]} -->

## D-75110 Five audio taps size through AudioFrames; no tap at 0 Hz
Decision: the five audio taps size buffers through AudioFrames.capacity, and LiteVoice installs no tap when the rate is 0 Hz.
Why: the 0 Hz rate trapped the old expression (audit items 9 and 10).
Rejected: a guard at each call site.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1515 tool","b81a74c1:L1586 agent"],"by":["claude-code"]} -->

## F-build-75101 A swift test beside the gate can run the machine out of memory
While check_all.sh ran, a reviewer's swift test build ran alongside it and the kernel killed a process: 'the kernel killed at least one process for lack of memory. All commands in this session share one memory limit.' Run one Swift build at a time while a gate runs.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1712 tool","b81a74c1:L1717 agent"],"by":["claude-code"]} -->

## F-build-75102 A copied AmikaCore/.build does not build incrementally
Copying AmikaCore/.build to another path gives no incremental build: the PCH module cache path is absolute. A clean build with tests takes about 5 minutes on 4 cores on this box.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1748 subagent"],"by":["claude-code"]} -->

## F-crash-75104 MemoryForms.wordsToDigits trapped on a spelled-out number past Int
Before crash-proof step 3, a Forget whose turn held a spelled-out number past Int (for example 'one hundred hundred ...') trapped at MemoryForms.swift:243 (Swift runtime: arithmetic overflow). Fixed with a checked add; the final sum needed its own check (Fable review M1, d5e6a49). Test: CrashProofAuditTests.numberPastInt.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1049 tool","b81a74c1:L1054 agent","b81a74c1:L1748 subagent","b81a74c1:L1778 agent"],"by":["claude-code"]} -->

## F-crash-75105 Hands.twoParts cost grows with the joiner count
On the old code, Hands.twoParts took 3.9 s for a string with 150 'and then' joiners (0.0009 s for 150 words with no joiner). On the step-4 code, a 400-joiner order took 22.9 s in the test. Fixed by a cap of joiners tried plus linear space-run handling; see the crash-proof report.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1056 tool","b81a74c1:L1061 agent","b81a74c1:L1820 tool"],"by":["claude-code"]} -->

## F-crash-75106 A 0 Hz audio rate trapped the tap buffer sizing
A probe of the old tap expression UInt32(Double(4096) * 16_000 / rate) + 32 with rate 0 crashed with '*** Signal 4: Backtracing'. The five taps now size through AudioFrames.capacity, and LiteVoice installs no tap at 0 Hz (audit items 9 and 10).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1514 agent","b81a74c1:L1515 tool","b81a74c1:L1586 agent"],"by":["claude-code"]} -->

## F-crash-75107 Old place-monitor open made one CLMonitor per caller
The old PhonePlaceMonitor pattern (check the optional, then await the open) let 5 concurrent callers open 5 CLMonitors with one name; the probe printed 'monitors opened: 5'. AsyncOnce now opens once for all callers (audit item 3).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1514 agent","b81a74c1:L1515 tool","b81a74c1:L1420 agent"],"by":["claude-code"]} -->

## F-tests-75100 Source-reading tests fail in an AmikaCore copy outside the repo
WatchRealSourceTests, ModelFetchTests and others read ../AmikaPhone and ../PhoneModels, so they fail in a copy of AmikaCore outside the repo. Run them inside the repo.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1748 subagent"],"by":["claude-code"]} -->

## F-tests-75101 Proving a test fails on old code
Restore the old files with git show <sha>^2:<path> (unverified), add a shim for any missing symbol, then run one test per process with `swift test --skip-build --filter`, because a trap ends the whole run. Earlier attempts with git stash were refused by the auto-mode classifier (see F-tools-2309).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1019 agent","b81a74c1:L1748 subagent"],"by":["claude-code"]} -->

## D-75111 Thread.sleep in PhoneHangWatch.run is allowed in the crash lint
Decision: `.github/scripts/lint_crash.py` has one allow-list entry for `Thread.sleep(forTimeInterval: 0.5)` in `AmikaPhone/Services/PhoneCrashShield.swift` (the iPhone hang watch's run(), on its own Thread "PhoneHangWatch", started in start(), never main). Added by the lead in `claude/v15-batch58` (26b92e056); merged into claude/v15-crash-proof (7857956, pushed as c53f2a2).
Why: the sleep runs off the main thread, the same design as MainStallWatch on the Watch; the agent read the code and agreed.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L2013 agent","b81a74c1:L2019 tool","b81a74c1:L2024 agent","b81a74c1:L2038 tool"],"by":["claude-code"]} -->

## F-crash-75108 Odd whitespace in orders: oneSpace fixes the reading, not the cost
Before SpokenForms.oneSpace (d5e6a49), a tab, NBSP or double space inside an order gave nil for 1,576 of about 20,000 variants where the plain sentence gave an order. After it, the differential found no change in reading for 4,553 single-spaced order sentences across Hands.intent, Hands.twoParts and HandsReminder.ownClause.
The order patterns' `\s+` around joiners take time that grows with the square of a whitespace run's length: 20,000 spaces took 43 s, 33 s and 21 s on three runs (crash-proof S1). oneSpace folds each run to one character.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1904 subagent","b81a74c1:L1914 tool"],"by":["claude-code"]} -->

## F-hands-75100 Leading whitespace stops an order from being read
`Hands.intent` returns nil for an order with leading whitespace, e.g. "  Amika, how much did I sleep?  " (the trimmed sentence reads as health). Same on ae9de07 and d5e6a49; not caused by claude/v15-crash-proof. All 29 such cases in the reviewer's corpus read the same before and after. Not fixed on this branch; needs an owner (S9 in docs/reports/crash-proof-2026-12-21.md).

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L1904 subagent","b81a74c1:L1912 agent"],"by":["claude-code"]} -->
