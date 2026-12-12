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
