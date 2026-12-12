---
title: Notes from branch claude/v15-phone-meaning
type: branch-notes
branch: claude/v15-phone-meaning
---
# Notes from branch `claude/v15-phone-meaning`

New notes filed and saved on this branch (D-148): one entry per id, each added at the end. The home branch reads this file in at its next sync and never edits it; a note here that starts "Replaces D-x" takes D-x's place there.

## F-tools-2500 Meaning vectors: recovered bge-small finds 75/80 same-fact rows on a stranger's set (words 40/80)
phone-meaning round 1 (2026-12-12). On `amika-watch-bridge/tests/data/meaning_set2.json` (blind writer, 40 groups, 1,050 unrelated rows, never tuned on), same-fact rows in the nearest 8 / 12 of 80: words 40/43, base bge-small mean-pooled 75/77, the screen file as it is (adapter merged) 53/56, recovered (screen file + meaning factors) 75/77. Factors file `meaning-factors-3ad3fbaa-fp16.bin`: 2,669,440 bytes, sha256 `377cdf72e25745b5…` (pinned in `MeaningEncoder.swift`). Swift against Python on the real files: lowest cosine 0.99999976 on 222 made-up texts. Swift on Linux, release, one thread: 51 ms a row, 2,000 rows in 103.7 s; the encoder adds 5.5 MB. Floor table: `docs/MEANING.md`. iPhone: not measured.
Why: The judge's numbers for phone-meaning; the lead picks the floor from docs/MEANING.md.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-2500 Meaning vector of a long text: plain mean of the screen's window vectors; screen gate hook reported, not edited
`MeaningEncoder` (AmikaCore) and `bridge/meaning_model.py` read a text in the crisis screen's own windows (`prepare`, 128 pieces, half-overlapping, at most 8). They take the plain mean of each window's mean-pooled vector, then scale it to length 1. Rejected: weighting windows by their piece count, and reading only the last window. Meaning work goes through `ScreenFirstGate` one window at a time, so a screening waits at most one window. The hook in `CrisisScreen.care(for:)` was reported to the lead and not edited, because `CrisisScreen.swift` is crisis-reach's file; `docs/MEANING.md` ("The screen goes first") gives the exact lines.
Why: The brief asked for the screen's windows averaged, chosen and tested; the lead asked for a report rather than edits in f

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-2501 Phone meaning vectors: the base encoder comes back from the screen file plus the factors, not the screen file as shipped
Decision: MeaningEncoder reads the base encoder (BAAI/bge-small-en-v1.5) by taking the crisis adapter's low-rank factors off the screen file. The factors come from `amika-watch-bridge/tools/export_meaning_factors.py` (2,669,440 bytes as fp16, sha256 `377cdf72e25745b52754ca1651b4163bba71b7bc2751a804759effff50674b0f`, pinned in MeaningEncoder.swift).
Why: on the blind stranger's set (tests/data/meaning_set2.json, 40 groups), same-fact rows in the nearest 8 of 80: the screen file as shipped (adapter merged) 53, recovered 75, base 75; words alone 40.
Rejected: the screen file as shipped (adapter merged in), which finds 53 of 80; words alone, which finds 40 of 80.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L264 tool","119471bb:L287 tool","119471bb:L292 agent"],"by":["claude-code"]} -->

## F-build-2500 Release swift test: two MeaningTimingTests expressions failed to type-check and an async call lacked await
swift test -c release -Xswiftc -enable-testing --filter Meaning (unverified) in AmikaCore failed to compile MeaningTimingTests.swift with `the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions` (lines 41 and 174) and `expression is 'async' but is not marked with 'await'` (line 76). Fixed by splitting the string-builder expression into typed lets and awaiting the call; the release run then compiled and passed.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L338 tool","119471bb:L342 agent","119471bb:L343 tool"],"by":["claude-code"]} -->

## D-2502 Phone meaning vectors use the base bge-small encoder; the crisis adapter's factors sit in their own file
Decision: the meaning code's encoder is the base bge-small with the crisis adapter's rank-16 factors in a separate file (2,669,440 bytes, fp16, -scale*B folded exactly). The crisis screen's own file is not edited and stays at sha256 e76f5b08.
Why: the lead's brief requires the crisis read to stay unaffected by memory ranking; the commit message says the factors take the adapter off the screen's file again.
Rejected: leaving the adapter on the shared encoder (the shared-state risk the lead asked crisis-reach to check).

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L513 agent","119471bb:L556 agent"],"by":["claude-code"]} -->

## F-crisis-2500 Phone-meaning round 1 tree: crisis screen parity unchanged, 0 decisions differ on every parity set
On the phone-meaning round 1 tree (d5ccca2), the Swift crisis screen read from the pinned file matched Python on every set: CRISIS_SCREEN_PARITY 366 lines, 0 differ, largest P(card) difference 0.0009; CRISIS_SCREEN_ROUTE_PARITY 729 lines (routed 729), 0 differ; CRISIS_SCREEN_CLOSER_PARITY 900 lines (closer route 360), 0 differ, largest 0.0007; CRISIS_SCREEN_SENTENCES_PARITY off, last1 and pair 846 lines each, 0 differ, largest 0.000002. CRISIS_SCREEN_LONG 320 lines, turn before clear: card 39 of 40, false cards 4 of 40. Measured on this Linux PC, not the phone.

<!-- librarian {"since":"2026-12-12","evidence":["119471bb:L532 tool"],"by":["claude-code"]} -->
