---
title: Build
type: findings
---
# Build

## F-build-01 Swift is not on this Linux PC; the toolchain was fetched from swift.org
`swift: command not found` on this Linux PC. Fixed by downloading Swift 6.2.4 from download.swift.org (the tarball talkloop.yml also fetches), checking the signature with gpg against swift.org/keys/all-keys.asc (Good signature), and unpacking it into the session scratchpad. `swift --version` then reported 6.2.4. CI builds AmikaCore in the container swift:6.2-noble (.github/workflows/ci.yml:484).

<!-- librarian {"since":"2026-12-02","evidence":["e544daad:L221 tool","e544daad:L224 agent","e544daad:L225 tool","e544daad:L228 tool","e544daad:L232 agent","e544daad:L233 tool"],"by":["claude-code"]} -->

## F-ci-01 macos-15 runners start fast but carry only iOS/watchOS 26.2; the apps target 26.5
Runner probe run 46933457255 (2026-12-02): macos-15 started after 16 min (macOS 15.8.2, Xcode 26.3 build 17C529, simulators iOS 26.0-26.2 and watchOS 26.1-26.2); the same job on macos-26 had not started after 30+ min. project.yml deploymentTarget is iOS 26.5 / watchOS 26.5, above the 26.2 SDK, so the apple job cannot move to macos-15 without lowering the minimum OS (not done: unverified whether the code uses 26.3+ APIs). The probe workflow .github/workflows/runner-probe.yml can go in the next code push.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":[],"by":["agent"]} -->

## F-tests-01 Bridge and amika-brain tests need a venv; system Python fails
System Python 3.13 has no aiohttp: amika-brain pytest fails at tests/conftest.py:14 with `ModuleNotFoundError: No module named 'aiohttp'`. `pip install -q -r amika-watch-bridge/requirements-dev.txt` fails on this PC with `ERROR: Cannot uninstall pyparsing 3.1.1, RECORD file not found. Hint: The package was installed by debian.` What worked: a venv in the session scratchpad with that install. Then amika-brain pytest gave 252 passed, 1 skipped.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e544daad:L162 tool","e544daad:L167 tool","e544daad:L168 agent","e544daad:L169 tool"],"by":["claude-code"]} -->

## F-tests-02 A new contract fixture fails on its first run; it is written, then the test must run again
A new fixture makes check() in tests/test_contract.py write the file and fail with `phone_recall_response.json did not exist; written. Run again.` (tests/test_phone_brain.py calls it). Run once with UPDATE_FIXTURES=1 to write the new fixtures, then run plain pytest, which passed (22 passed).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e544daad:L206 tool","e544daad:L210 agent"],"by":["claude-code"]} -->

## F-build-02 Swift Testing #expect shapes that fail on Swift 6.2.4 Linux, and the test settings name
`swift build --build-tests` (Swift 6.2.4, Linux, AmikaCore) failed in the new tests with `cannot use mutating member on immutable value: '$0' is immutable` inside #expect closures. Fixed in the test code by naming the value before the #expect (L569). A second error: `value of type 'AmikaSettings' has no member 'quietHoursEnabled'`. Quiet hours live at AmikaSettings.quietHours (a QuietHours with enabled, start, end; Sources/AmikaCore/Settings.swift:70). Fixed in the test (L569).

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L551 tool","e544daad:L554 tool","e544daad:L558 tool","e544daad:L565 tool","e544daad:L569 agent"],"by":["claude-code"]} -->

## F-build-03 AmikaCore full swift test on this Linux PC
Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L576 tool","e544daad:L721 tool"],"by":["claude-code"]} -->
