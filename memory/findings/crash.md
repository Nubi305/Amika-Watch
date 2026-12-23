---
title: Crash
type: findings
---
# Crash

## F-crash-27800 TestFlight crash: PhoneHerMind's makeRequest closure inferred MainActor, called off-main by BrainMindModel.stream
Build 23 (475cb1232) crashed with EXC_BREAKPOINT 4.9 s after launch: _dispatch_assert_queue_fail via swift_task_isCurrentExecutor on the cooperative pool. Symbolicated by Compile 50673533727 (rebuilt __TEXT vmsize 0x1034000 equals the report's 16990208; the UUID differs). Frames: closure in PhoneHerMind.prepareIfReady (PhoneHerMind.swift:158), then BrainMindModel.stream (BrainMindModel.swift:42, makeRequest), then the Task in BrainFittingModel.stream (BrainFittingModel.swift:45). PhoneHerMind is MainActor and makeRequest's type is not Sendable, so the closure is inferred MainActor; Swift 6's runtime check traps when the Task calls it. Every on-device reply takes this path; CI's fake engines never do. Also: the iPhone and Watch apps are both Amika.app, so the archive keeps only the Watch's Amika.app.dSYM.
Why: Found from the person's crash report; the fix and a lint for the pattern are with crash-hunt.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-crash-27801 Her on-device mind has never been seen to finish a reply in a Release build
Release probe on the iOS simulator (CPU only): case mind-fullbody (Qwen2.5-0.5B q4_0) gave no reply after 613 s, Stop shown; case mind failed before any text (XCTest background assertion). The on-device reply path has no time bound. Slow vs stalled not established. Sent to crash-hunt as the top product item (journey 1): instrument stages, find the cause, add a first-token and stall bound with an honest line and the next rung.
Why: crash-hunt's F-crash-hunt-56403 on Compile 50718324397 (a7ae8e7ce): mind-fullbody gave no line after 613 s with Stop sho

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-crash-75100 Foundation on Linux: a pronoun with a skin-tone mark matches the regex but range(of:) is nil
Tried: range(of: m.group(0))! (unverified) in `Soul.cardLine` (AmikaCore/Sources/AmikaCore/Soul.swift:772) on the text "they🏻 came". NSRegularExpression matches "they" there, but `range(of: "they")` returns nil, so the force unwrap trapped with `Fatal error: Unexpectedly found nil while unwrapping an Optional value`. Worked: use the regex match's own range. Not verified on Apple's Foundation.

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L340 agent","b81a74c1:L443 tool"],"by":["claude-code"]} -->

## F-crash-75101 Int(Double) traps on huge outside values
`Int(x)` on a Double past Int's range traps. A weather server's 1e300 degrees reached `Int(1e300)` and failed with `Fatal error: Double value cannot be converted to Int because the result would be greater than Int.max`. Worked: `WholeNumber.of` (AmikaCore/Sources/AmikaCore/WholeNumber.swift).

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L443 tool","b81a74c1:L267 agent"],"by":["claude-code"]} -->

## F-crash-75102 Chunk index Int.max overflows ChunkAssembler.missing
With an index of Int.max from the Watch, `ChunkAssembler.missing` did `max() + 1` and trapped with `Swift runtime failure: arithmetic overflow` at AmikaCore/Sources/AmikaCore/AudioChunks.swift:130. A `total_chunks` of two billion made `0..<total` try to allocate `failed to allocate 17884512192 bytes` (playback buffer, AudioChunks.swift:250) or ran past the test timeout (rc=124). Worked: indices and totals past `AudioChunker.maxChunks` (6,000) are dropped.

<!-- librarian {"since":"2026-12-20","evidence":["b81a74c1:L443 tool","b81a74c1:L460 tool","b81a74c1:L466 tool"],"by":["claude-code"]} -->

## F-crash-75103 Overlapping whitespace regexes make Hands.read and twoParts slow
Tried: timing probe on Hands.intent with input "a," repeated 645 times: MacNeed.of, Hands.intent and twoParts each took about 1.5 s per call (route and ownClause were fast). Cause: Hands.read/readWhole and the `\s*,?\s+` joiner patterns overlap and backtrack. Rewriting them to (?:\s*,)?\s+ (unverified) did not cut Hands.read (still 1.446 s). What was changed after (not measured yet): readWhole made linear and twoParts joiners capped at `joinersTried = 8`.

<!-- librarian {"since":"2026-12-21","evidence":["b81a74c1:L835 tool","b81a74c1:L851 tool","b81a74c1:L867 tool","b81a74c1:L881 agent","b81a74c1:L885 tool"],"by":["claude-code"]} -->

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
