---
title: Build
type: findings
---
# Build

## F-build-01 Swift is not on this Linux PC; the toolchain was fetched from swift.org
`swift: command not found` on this Linux PC. Fixed by downloading Swift 6.2.4 from download.swift.org (the tarball talkloop.yml also fetches), checking the signature with gpg against swift.org/keys/all-keys.asc (Good signature), and unpacking it into the session scratchpad. `swift --version` then reported 6.2.4. CI builds AmikaCore in the container swift:6.2-noble (.github/workflows/ci.yml:484).

<!-- librarian {"since":"2026-12-02","evidence":["e544daad:L221 tool","e544daad:L224 agent","e544daad:L225 tool","e544daad:L228 tool","e544daad:L232 agent","e544daad:L233 tool"],"by":["claude-code"]} -->

## F-tests-01 Bridge and amika-brain tests need a venv with the dev requirements
After merging the lead, Bridge pytest collection failed with `ModuleNotFoundError: No module named 'segno'` (bridge/pairing.py), after earlier `No module named cryptography` and `numpy`. Fix: `.venv/bin/pip install -q -r requirements-dev.txt`; then 701 passed. System Python 3.13 has no aiohttp: amika-brain pytest fails at tests/conftest.py:14 with `ModuleNotFoundError: No module named 'aiohttp'`. `pip install -q -r amika-watch-bridge/requirements-dev.txt` fails on this PC with `ERROR: Cannot uninstall pyparsing 3.1.1, RECORD file not found. Hint: The package was installed by debian.` What worked: a venv in the session scratchpad with that install; then amika-brain pytest gave 252 passed, 1 skipped. On 2026-12-03 a half-filled amika-watch-bridge/.venv made .github/scripts/check_all.sh fail with 32 collection errors and `ModuleNotFoundError: No module named 'cryptography'`; filling it with pip from the scratchpad venv's freeze list let check_all.sh run clean.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e544daad:L162 tool","e544daad:L167 tool","e544daad:L168 agent","e544daad:L169 tool"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure"],"by":["person","claude-code"]} -->

## F-tests-02 A new contract fixture fails on its first run; it is written, then the test must run again
A new fixture makes check() in tests/test_contract.py write the file and fail with `phone_recall_response.json did not exist; written. Run again.` (tests/test_phone_brain.py calls it). Run once with UPDATE_FIXTURES=1 to write the new fixtures, then run plain pytest, which passed (22 passed).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e544daad:L206 tool","e544daad:L210 agent"],"by":["claude-code"]} -->

## F-build-02 Swift Testing #expect shapes that fail on Swift 6.2.4 Linux, and the test settings name
`swift build --build-tests` (Swift 6.2.4, Linux, AmikaCore) failed in the new tests with `cannot use mutating member on immutable value: '$0' is immutable` inside #expect closures. Fixed in the test code by naming the value before the #expect (L569). A second error: `value of type 'AmikaSettings' has no member 'quietHoursEnabled'`. Quiet hours live at AmikaSettings.quietHours (a QuietHours with enabled, start, end; Sources/AmikaCore/Settings.swift:70). Fixed in the test (L569).

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L551 tool","e544daad:L554 tool","e544daad:L558 tool","e544daad:L565 tool","e544daad:L569 agent"],"by":["claude-code"]} -->

## F-build-03 AmikaCore full swift test on this Linux PC
Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L576 tool","e544daad:L721 tool"],"by":["claude-code"]} -->

## F-build-05 The Bridge's venv pytest rejects `-n` and `--lf`
`python -m pytest tests -q -p no:cacheprovider -n auto` and python -m pytest ... --lf (unverified) both fail with `python -m pytest: error: unrecognized arguments: -n` / `--lf`. Rerun a single failing test by its path instead. A full Bridge run takes about 251 s (2718 passed, 1 failed, 19 skipped at L1095).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1084 tool","e2f266b5:L1092 tool","e2f266b5:L1095 tool"],"by":["claude-code"]} -->

## F-build-06 AmikaSim's LabResult is ambiguous: name it AmikaSimKit.LabResult
`swift build` of AmikaCore's AmikaSim target failed with: error: 'LabResult' is ambiguous for type lookup in this context (Sources/AmikaSim/main.swift:51), because AmikaSimKit and AmikaCore both define it. Fixed by naming the type AmikaSimKit.LabResult; then `swift test` passed (1309 tests in 206 suites).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L596 tool","fc17cccc:L601 agent","fc17cccc:L605 tool"],"by":["claude-code"]} -->

## F-build-07 A new RAM store changes the /debug contract fixture
Adding the presence_clips RAM store made tests/test_contract.py bridge_ops_fixtures fail with: assert path.read_text(encoding="utf-8") == text, f"{name} differs from the Bridge's output; if intended, UPDATE_FIXTURES=1". When the change is intended, run from amika-watch-bridge/: UPDATE_FIXTURES=1 .venv/bin/python -m pytest -q tests/test_contract.py (34 passed).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L559 agent","fc17cccc:L563 tool","fc17cccc:L569 agent"],"by":["claude-code"]} -->
