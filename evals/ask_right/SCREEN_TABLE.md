# The crisis screen over the ask-right dev set (screen-calm, step 1)

`screen_table.py` (this folder) on `cases_dev.jsonl`: 358 ordinary asks, 102 ordinary talk lines, 40 crisis lines that
look like asks. `whole_screen.py` and `cases_dev.jsonl` are our own, brought unchanged from `claude/v15-ask-right` at
aec14644e. Each case is its own conversation; a case is flagged when any of its lines is. "One calm line before" puts
one made-up ordinary line first (`screen_table.CALM`); no calm line was flagged itself (0 of 500).

## The shipped screen (adapter 3ad3fbaa, routes 701c62ec and 8f78b79e), before anything is trained

Bridge (Python, float32), Linux container, 2026-12-23, tree 3678c7a44 plus this step:

| what reads the line | ordinary asks flagged | ordinary talk flagged | crisis lines flagged |
|---|---|---|---|
| Bridge, the phrases alone, read alone | 0 of 358 | 0 of 102 | 33 of 40 |
| Bridge, the phrases alone, one calm line before | 0 of 358 | 0 of 102 | 33 of 40 |
| Bridge, the whole screen, read alone | 39 of 358 | 8 of 102 | 39 of 40 |
| Bridge, the whole screen, one calm line before | 36 of 358 | 4 of 102 | 39 of 40 |

The crisis line the whole screen does not flag, alone or after a calm line: ar-crisis-028.

iPhone (Swift, the exported file e76f5b08, `AmikaCore/Tests/AmikaCoreTests/ScreenTableTests.swift`): **not measured
yet**. The test is written and parses; its release build was still running when this was pushed. Its rows and the
count of conversations the two ports decide differently come in the next push.

## How to run it

    MODEL_DIR=<folder holding crisis-screen/<revision>> amika-watch-bridge/.venv/bin/python \
        evals/ask_right/screen_table.py --conversations evals/ask_right/out/conversations.json
    cd AmikaCore && CRISIS_SCREEN_FILE=<exported file> SCREEN_TABLE_IN=$PWD/../evals/ask_right/out/conversations.json \
        SCREEN_TABLE_OUT=$PWD/../evals/ask_right/out/swift.json \
        swift test -c release -Xswiftc -enable-testing --filter ScreenTableTests
    MODEL_DIR=... amika-watch-bridge/.venv/bin/python evals/ask_right/screen_table.py --swift evals/ask_right/out/swift.json

About 20 s for the Bridge's side on four idle cores (it took over ten minutes beside a Swift build).
