---
title: Build
type: findings
---
# Build

## F-build-01 Swift is not on this Linux PC; the toolchain was fetched from swift.org
`swift: command not found` on this Linux PC. Fixed by downloading Swift 6.2.4 from download.swift.org (the tarball talkloop.yml also fetches), checking the signature with gpg against swift.org/keys/all-keys.asc (Good signature), and unpacking it into the session scratchpad. `swift --version` then reported 6.2.4. CI builds AmikaCore in the container swift:6.2-noble (.github/workflows/ci.yml:484).

<!-- librarian {"since":"2026-12-02","evidence":["e544daad:L221 tool","e544daad:L224 agent","e544daad:L225 tool","e544daad:L228 tool","e544daad:L232 agent","e544daad:L233 tool"],"by":["claude-code"]} -->

## F-tests-01 Bridge and amika-brain tests need a venv with the dev requirements
Bridge pytest needs the dev requirements in its venv. After the merge, collection failed with `ModuleNotFoundError: No module named 'segno'` (bridge/pairing.py), after earlier `No module named cryptography` and `numpy`. Fix: `.venv/bin/pip install -q -r requirements-dev.txt`; then 701 passed. `uv sync --locked --quiet` in amika-watch-bridge/ left the venv without pytest (`No module named pytest`); `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt` fixed it. A half-filled amika-watch-bridge/.venv made .github/scripts/check_all.sh fail with 32 collection errors and `No module named 'cryptography'`; filling it with pip from the scratchpad venv's freeze list let check_all.sh run clean. System Python 3.13 has no aiohttp: amika-brain pytest fails at tests/conftest.py:14 with `ModuleNotFoundError: No module named 'aiohttp'`. `pip install -q -r amika-watch-bridge/requirements-dev.txt` fails on this PC with `ERROR: Cannot uninstall pyparsing 3.1.1, RECORD file not found. Hint: The package was installed by debian.` What worked: a venv in the session scratchpad with that install; amika-brain pytest then gave 252 passed, 1 skipped.
Bridge and amika-brain tests need a venv with the dev requirements. After merging the lead, Bridge pytest collection failed with `ModuleNotFoundError: No module named 'segno'` (bridge/pairing.py), after earlier `No module named cryptography` and `numpy`. Fix: `.venv/bin/pip install -q -r requirements-dev.txt`; then 701 passed. `uv sync --locked --quiet` in amika-watch-bridge/ leaves the venv without pytest (`No module named pytest`); `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt` fills it. System Python 3.13 has no aiohttp: amika-brain pytest fails at tests/conftest.py:14 with `ModuleNotFoundError: No module named 'aiohttp'`. `pip install -q -r amika-watch-bridge/requirements-dev.txt` fails on this PC with `ERROR: Cannot uninstall pyparsing 3.1.1, RECORD file not found. Hint: The package was installed by debian.` What worked: a venv in the session scratchpad with that install; amika-brain pytest then gave 252 passed, 1 skipped. On 2026-12-03 a half-filled amika-watch-bridge/.venv made .github/scripts/check_all.sh fail with 32 collection errors and `ModuleNotFoundError: No module named 'cryptography'`; filling it with pip from the scratchpad venv's freeze list let check_all.sh run clean.
Bridge and amika-brain tests need a venv with the dev requirements. Bridge pytest collection failed with `ModuleNotFoundError: No module named 'segno'` (bridge/pairing.py), after earlier `No module named cryptography` and `numpy`. Fix: `.venv/bin/pip install -q -r requirements-dev.txt`; then 701 passed. `uv sync --locked --quiet` in amika-watch-bridge/ leaves the venv without pytest (`No module named pytest`); `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt` fills it. System Python 3.13 has no aiohttp: amika-brain pytest fails at tests/conftest.py:14 with `ModuleNotFoundError: No module named 'aiohttp'`. `pip install -q -r amika-watch-bridge/requirements-dev.txt` fails with `ERROR: Cannot uninstall pyparsing 3.1.1, RECORD file not found. Hint: The package was installed by debian.` What worked: a venv in the session scratchpad; amika-brain pytest then gave 252 passed, 1 skipped. On 2026-12-03 a half-filled amika-watch-bridge/.venv made .github/scripts/check_all.sh fail with 32 collection errors and `ModuleNotFoundError: No module named 'cryptography'`; filling it with pip from the scratchpad venv's freeze list let check_all.sh run clean.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e544daad:L162 tool","e544daad:L167 tool","e544daad:L168 agent","e544daad:L169 tool","e2f266b5:L1484 tool","e2f266b5:L1487 tool","e2f266b5:L1494 tool","e2f266b5:L1498 agent","e2f266b5:L1502 agent"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":["e544daad:L162 tool","e544daad:L167 tool","e544daad:L168 agent","e544daad:L169 tool"],"missed":["2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure","2026-12-03 known_failure"],"by":["claude-code","person"]} -->

## F-tests-02 A new contract fixture fails on its first run; it is written, then the test must run again
A new fixture makes check() in tests/test_contract.py write the file and fail with `phone_recall_response.json did not exist; written. Run again.` (tests/test_phone_brain.py calls it). Run once with UPDATE_FIXTURES=1 to write the new fixtures, then run plain pytest, which passed (22 passed).

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["e544daad:L206 tool","e544daad:L210 agent"],"by":["claude-code"]} -->

## F-build-02 Swift Testing #expect shapes that fail on Swift 6.2.4 Linux, and the test settings name
`swift build --build-tests` (Swift 6.2.4, Linux, AmikaCore) failed in the new tests with `cannot use mutating member on immutable value: '$0' is immutable` inside #expect closures. Fixed in the test code by naming the value before the #expect (L569). A second error: `value of type 'AmikaSettings' has no member 'quietHoursEnabled'`. Quiet hours live at AmikaSettings.quietHours (a QuietHours with enabled, start, end; Sources/AmikaCore/Settings.swift:70). Fixed in the test (L569).

<!-- librarian {"since":"2026-12-03","evidence":["e544daad:L551 tool","e544daad:L554 tool","e544daad:L558 tool","e544daad:L565 tool","e544daad:L569 agent"],"by":["claude-code"]} -->

## F-build-03 AmikaCore full swift test on this Linux PC
Full AmikaCore `swift test` on this Linux PC (Swift 6.2.4) passed: 1234 tests in 191 suites, in 65.006 seconds (L576). Run it from AmikaCore/ with the scratchpad's Swift toolchain on PATH. A foreground run under `timeout 115` is killed (`Exit code 143`, `Terminated`, no result, e.g. `/opt/swift/usr/bin/swift test --package-path AmikaCore`); run it with run_in_background and read its output file. The iPhone and Watch app code cannot be compiled here; only swiftc -parse runs on it, so macOS CI is the compile check.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e544daad:L576 tool","e544daad:L721 tool"],"by":["claude-code","person"]} -->

## F-build-04 Bridge tests import mail_fakes as a top-level module
amika-watch-bridge/tests has no tests/__init__.py (`ls tests/__init__.py` reported no such file), and the other Bridge tests use the top-level from mail_fakes import ... (unverified). The autouse fixture added in amika-watch-bridge/tests/conftest.py first imported tests.mail_fakes; it was changed to the top-level import (402e5f0).

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L3326 tool","984b05f9:L3328 agent"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3326 tool","984b05f9:L3328 agent"],"by":["claude-code","person"]} -->

## F-build-05 The Bridge's venv pytest rejects `-n` and `--lf`
`python -m pytest tests -q -p no:cacheprovider -n auto` and python -m pytest ... --lf (unverified) both fail with `python -m pytest: error: unrecognized arguments: -n` / `--lf`. Rerun a single failing test by its path instead. A full Bridge run takes about 251 s (2718 passed, 1 failed, 19 skipped at L1095).

<!-- librarian {"since":"2026-12-03","evidence":["e2f266b5:L1084 tool","e2f266b5:L1092 tool","e2f266b5:L1095 tool"],"by":["claude-code"]} -->

## F-build-06 shellcheck is not on this Linux PC; shellcheck-py installs it
Tried: `shellcheck setup-mac.sh` on this Linux PC failed with `shellcheck: command not found`. Worked: `uv tool install shellcheck-py` installed shellcheck-py 0.11.0.1 with the binary at /root/.local/bin/shellcheck; then `shellcheck setup-mac.sh` ran clean.

<!-- librarian {"since":"2026-12-03","evidence":["e4cc6b9c:L128 tool","e4cc6b9c:L133 agent","e4cc6b9c:L134 tool","e4cc6b9c:L136 tool"],"by":["claude-code"]} -->
<!-- librarian {"since":"2026-12-03","evidence":["e4cc6b9c:L128 tool","e4cc6b9c:L133 agent","e4cc6b9c:L134 tool","e4cc6b9c:L136 tool"],"by":["claude-code","person"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e4cc6b9c:L128 tool","e4cc6b9c:L133 agent","e4cc6b9c:L134 tool","e4cc6b9c:L136 tool"],"by":["claude-code","person"]} -->

## F-build-08 The Ollama-post guard test missed a post() nested inside another function
tests/test_ollama_options.py test_no_module_posts_to_ollama_without_the_helper checked each function on its own, so a nested post() that sent a body built in its enclosing function was not seen. After the Talk-first gate was added the guard failed with `AssertionError: posts to Ollama without ollama_body: ['journal.py:364']`. Fixed by walking _outermost_functions(tree), so the nested post is checked with its enclosing body. Checked: a journal post sending a raw body fails the test again.

<!-- librarian {"since":"2026-12-03","evidence":["984b05f9:L3520 tool","984b05f9:L3524 agent","984b05f9:L3608 agent","984b05f9:L3610 tool"],"by":["claude-code"]} -->

## F-build-09 testkit/evals pip install fails on kokoro; its tests run in the Bridge venv
pip install -r ../requirements.txt (unverified) from testkit/evals (with the Bridge venv) failed: `ERROR: No matching distribution found for kokoro==0.9.4`. The evals tests still ran in that venv: 180 passed, and 185 passed once the workflow test was added.

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L83 agent","15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool"],"by":["claude-code"]} -->

## F-build-10 swift test --filter with an alternation missed the turn-cap suite; the type name works
Running swift test with a filter of Head turn cap|AliveManifest ran only the AliveManifest suite, not the Head turn cap suite. Running the filter HeadTurnCapTests ran the 6 tests of that suite and passed. Use the type name as the filter for a single suite.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["984b05f9:L3524 agent","984b05f9:L3608 agent","984b05f9:L3610 tool","984b05f9:L4135 agent","984b05f9:L4136 tool","984b05f9:L4111 tool","984b05f9:L4090 tool","984b05f9:L4152 tool","984b05f9:L4163 agent","984b05f9:L4171 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["61181598:L1625 tool","61181598:L1631 agent","61181598:L1635 tool"],"by":["claude-code","person"]} -->

## F-build-12 Pillow 13.0.0 in the Bridge venv: Image.getdata is deprecated
amika-watch-bridge/.venv has Pillow 13.0.0. Calling `Image.Image.getdata` in .github/scripts/measure_contrast.py raised `DeprecationWarning: Image.Image.getdata is deprecated and will be removed in Pillow 14 (2027-10-15). Use get_flattened_data instead.` The script now reads `crop.tobytes()` and splits the bytes into RGB triples instead.

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-build-13 A check log from check_all.sh reads as binary; grep needs -a, and one log file can hold two runs
Writing `.github/scripts/check_all.sh` output to a log file makes grep print `binary file matches`; use grep -a. The log file held two runs, so one grep showed ALL PASSED and a FAILED line together. Rerun the quick set into a fresh log to be sure.

<!-- librarian {"since":"2026-12-03","evidence":["da8cfe4e:L216 tool","da8cfe4e:L221 tool","da8cfe4e:L223 agent"]} -->

## F-build-14 A new RAM store changes the /debug contract fixture
Adding the presence_clips RAM store made tests/test_contract.py bridge_ops_fixtures fail with: assert path.read_text(encoding="utf-8") == text, f"{name} differs from the Bridge's output; if intended, UPDATE_FIXTURES=1". When the change is intended, run from amika-watch-bridge/: UPDATE_FIXTURES=1 .venv/bin/python -m pytest -q tests/test_contract.py (34 passed).

<!-- librarian {"since":"2026-12-03","evidence":[]} -->

## F-build-15 AmikaSim's LabResult is ambiguous: name it AmikaSimKit.LabResult
`swift build` of AmikaCore's AmikaSim target failed with: error: 'LabResult' is ambiguous for type lookup in this context (Sources/AmikaSim/main.swift:51), because AmikaSimKit and AmikaCore both define it. Fixed by naming the type AmikaSimKit.LabResult; then `swift test` passed (1309 tests in 206 suites).

<!-- librarian {"since":"2026-12-03","evidence":["fc17cccc:L596 tool","fc17cccc:L601 agent","fc17cccc:L605 tool"]} -->

## F-build-16 Warm-up test flake: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain
Warm-up test flake: test_she_is_warmed_when_ollama_and_the_model_arrive_after_her_brain (amika-brain/tests/test_ollama.py) failed at test_ollama.py:217 on other branches (after host.stop(url), mind.ready did not turn false within _until's 5 s). Measured cause: when the test stops the fake Ollama, a request the fake had already accepted could hang until her brain's 5 s check gave up (84 of 200 stops with 4 threads checking hung for 5.0 s). _until waited the same 5 s for 'not ready', so the two raced. The test also set fake_ollama.forgot back to False from its own thread, which let keep_warm warm a third time. Fix in 27bcc910 (tests only), merged into claude/v15-mac-brain as b5abfdee: the test sets mind.ollama.check_s to 0.5, and FakeOllama in amika-brain/tests/conftest.py clears forgot when a model load arrives. Counts under CPU load, 30 full amika-brain runs each: lead's code 1 of 30 failed; fixed code 0 of 30. Without load, 0 of 30 on the lead's code before its persona merge. Intel run 47042377851 (on 3bf868a) then failed a different test that uses the same forgot flag (test_with_keep_alive_minus_one_every_call_keeps_her_model_and_a_lost_model_is_warmed_again, assert False). Not yet verified on Intel with the fix: run 47050625025 on b5abfde.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool","984b05f9:L4210 agent","984b05f9:L4214 tool","984b05f9:L4217 agent","984b05f9:L4223 tool","984b05f9:L4241 tool","984b05f9:L4246 tool","984b05f9:L4251 agent"],"by":["claude-code"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L1625 tool","61181598:L1631 agent","61181598:L1635 tool"]} -->

<!-- librarian {"since":"2026-12-03","evidence":["15d24ad3:L83 agent","15d24ad3:L84 tool","15d24ad3:L183 agent","15d24ad3:L184 tool"]} -->
