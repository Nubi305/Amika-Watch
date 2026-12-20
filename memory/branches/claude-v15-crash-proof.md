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
