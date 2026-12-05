# Task: phone-memory (branch claude/v15-phone-memory)

The goal (docs/PHONE_FIRST.md): her memory lives on his iPhone with no Mac. Today the iPhone never writes memory
itself. Recall and filing are Bridge calls, and without the Mac it has 12 cached core facts and a 50-turn outbox
(F-phone-04). Her memory is `amika-brain/amika_brain/memory.py`: 1,303 lines, one SQLite file, stdlib only, and
recall and filing make no model call (F-phone-02).

## What to build

`MemoryStore` in Swift, in AmikaCore, equal to the Python one, on SQLite. It must build on iOS and on Linux: a system
SQLite target, or another way you prove.

- **Storage:** the tables turns, facts, fact_history, threads and meta (`memory.py:45-80`), with the same columns.
- **Recall** (`memory.py:1119-1265`): what `recall(message, max_turns)` returns, block text included, with the
  140-token budget (`memory.py:99`). Recall by meaning stays off, as it is off by default (`config.py:69`).
- **Filing by rules** (`learn_from`, 930): the transcript, the facts his words state, and the quiet-moment learning
  as the Python files it. Corrections and fact history included.
- **Threads and follow-ups** (584-634): raised once, then marked.
- **The rest:** archive, Delete All (her memory and anything derived from it), and the honest limits the Python has.
- **An optional one-time import of the Mac's store** (the same SQLite schema), for a user who has a Mac. Sync between
  the two is not this task.
- **The learn call** (`ollama.py:491-515`, idle-time, JSON, on Apple Silicon only): build its prompt and the parser
  of its answer with parity. The model call goes through phone-mind's `Mind` protocol later. The bars below run with
  learn off, as the eval does.

## How it is checked (the judge)

- **Script parity.**
  - Run every week, follow-up and memory-long eval script, and the brain's memory tests' scenarios, through Python
    and Swift.
  - After each turn the store's rows are identical (ids and timestamps under a fixed clock), and recall's output is
    identical for every message, on 100%.
  - Record the vectors with a tool you add (made-up text only).
- **Speed** on GitHub's arm64 macOS runner or Linux: recall at most 20 ms p95 with 10,000 facts and 5,000 turns.
  Filing at most 20 ms p95.
- Delete All leaves no row and no file behind (test).
- AmikaCore `swift test` on Linux, amika-brain pytest, `check_all.sh`, `check_guards.py`.

## Files you own

- New AmikaCore `Memory*.swift` with tests and vectors.
- Your recorder and tools.
- Package.swift: a SQLite target only.

Ask the lead before changing `memory.py` or anything else in `amika-brain/amika_brain/`. phone-turn owns the turn
and its gates.
