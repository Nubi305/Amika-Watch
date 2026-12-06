# parity-fuzz: the Swift ports against the Python they port

The review's judge (docs/reviews/fable-core.md): the Python side writes what it gives for generated inputs, and the
Swift side replays them. Every line of text is made up.

## What is here

- `rules/gen_vectors.py OUT.json [seed] [n]`: function-level vectors for her turn's rules (crisis_care, recall_care,
  story_care, canon_care, day_care, context_guard, honesty, persona's reply reader, the Bridge's sanitize and context line).
- `rules/gen_turns.py OUT.json seed n`: whole turns through the real AmikaBrain with made-up, fuzzed model replies.
- `rules/classify.py`: reads `turns_report.txt` in the current folder and sorts the differing turns.
- `memory/gen.py OUT.json`: memory.py and ollama.py's learn call (`texts.txt`, `raws.txt`, `scenarios.py`; `mk.py` wrote the two lists).
- `swift/`: the replays (`ParityVectorsTests`, `ParityTurnsTests`, `MemoryDiffTests`). They are not part of the AmikaCore test
  target: `run.sh` builds a mirror package (the repo's Sources by link, these tests only).
- `run.sh`: all of it.

## Run

    PATH=<swift 6.2>/usr/bin:$PATH tools/parity-fuzz/run.sh

- `PARITY_FUZZ_OUT` (default `/tmp/parity-fuzz`): where the vectors, the mirror package and the reports go.
- `PARITY_FUZZ_PYTHON` (default `amika-watch-bridge/.venv/bin/python`): a Python with the Bridge's and amika-brain's requirements.
- `PARITY_FUZZ_TURN_SEEDS` (default `11 12 13`, 1,500 conversations each).

Each Swift test fails while the two sides differ; read the counts and the reports (`report.txt`, `turns_report.txt`,
`diff-report.txt` in the out folder).

## Counts

From this folder on 2026-12-05 (Linux, Swift 6.2 with swift-corelibs Foundation and its ICU, Python 3.13), before any fix:

| What | Cases | Differ |
| --- | --- | --- |
| Rule vectors (`gen_vectors.py`, seed 7, n 300) | 40,862 in 51 kinds | 966 |
| Whole turns (`gen_turns.py`, seeds 11, 12, 13, 1,500 conversations each) | 7,142 turns | 48 turns (99 differing items) |
| Memory and the learn call (`memory/gen.py`) | 63,385 | 706 |

The review's own run gave the same reports. Its message said 970 rule vectors: the report's lines add to 966, and 966 is
the number to hold a fix against. The 48 turns are what `classify.py` counts; the Swift test's own line counts items (99).
The judge for a fix: the differing count goes down and nothing that agreed starts to differ (compare `report.txt` before and after).
Apple's regex and JSON are not measured: only Linux was run.

## Memory: Unicode version on its own line (F-parity-1404)

Where an input holds code points the running Python's `unicodedata` has unassigned (Cn), `memory/gen.py` also records
Python's answer with each set of them taken out. `MemoryDiffTests` counts a difference as Unicode-version when Swift's
tables know some of those code points and, with exactly those taken out, Swift gives what Python gives. Those cases go
to `unicode-report.txt` and their own `MEMREVIEW unicode-version` line; `diff-report.txt` and `MEMREVIEW mismatches`
are the rest, the number to hold a fix against. No code point is named: the rule follows whichever Python runs it.

From this folder on 2026-12-06 (Linux, Swift 6.2, Python 3.13 with Unicode 15.1), on claude/v15-parity-guard after the
round that closed final sigma, far days and canonically equivalent cache keys:

| What | Differ |
| --- | --- |
| Rule vectors, seeds 7, 8, 9 | 0, 0, 0 |
| Whole turns, seeds 11, 12, 13 | 0 |
| Memory, `MEMREVIEW mismatches` | 0 of 63,385 |
| Memory, Unicode version (accepted) | 481: oneLine 125, sentences 126, statements 125, chunksFrom 104, factsFrom 1 |

The same judge on the code before that round: 61 mismatches (bare 54, factsFrom 1, stems/keyFor/topic 1 each, eventDate/
eventDay/threadOf 1 each), the same 481 Unicode-version: the rule took none of the others.
