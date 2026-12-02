# Brief: ci-guards (branch claude/v15-ci-guards)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Turn the things that are "true by inspection" into checks that fail CI, measure Swift test coverage, and add the UI-test flows the spec asks for that no test covers (docs/SPEC_STATUS.md sections 2.18 and 4, the rows marked ci-guards). You change tests, checks and CI only: when a check finds a real violation in app code, report it to the lead with file and line instead of fixing the app (unless the fix is one line and obviously right).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-ci-guards. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-ci-guards&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: .github/scripts/ (new check scripts and their pytest tests), new workflow files under .github/workflows/, new UI test files in AmikaPhoneUITests/ and AmikaWatchUITests/, docs/TESTING.md (new: what each check guards and how to run it). Don't edit ci.yml except to add one line that runs a new script in an existing job if a new file can't do it.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-ci-guards` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Static guards as Python scripts with pytest tests (run by the bridge job's `pytest .github/scripts`, which already
exists; each test must fail on a planted violation in a temp copy and pass on the repository):
   - No AVCapture in the Watch, complication or Shared targets (spec 2.1, 1.4).
   - No URLSession, NWConnection, URLSessionWebSocketTask or "http://" literals in the Watch targets (2.2, 22.1-a); the
     Watch talks only through WatchConnectivity.
   - No API key strings, Keychain use or "X-API-Key" in the Watch targets; no WCMessage case carries a key or token (7,
     13.12b, 20.4).
   - No remote Swift package except an allowlist (empty today; lite may add one later), no analytics or crash SDK
     names (17.2, 16.12-c), no `aps-environment` in any entitlements file (18.6).
   - Bundle IDs and the App Group agree across the 4 targets' entitlements, Info.plists and project.yml (17.1).
   - Every WCSession `sendMessage`/`sendMessageData` call passes a non-empty errorHandler (22.5-g); each message kind
     uses the channel the spec gives it (22.1-d/e: digest by transferUserInfo, settings by application context).
   - Non-goal guards (1.4, 16.16-b, spec 26 "never" list): no extra DM sources, no Desk Mode, no second persona prompt
     outside the documented Lite exception (docs/LITE.md).
   - lint_plists.py: add the health-permission strings must say they are not medical advice (16.15-c) and the
     cross-target checks above if they fit there.
2. Coverage: a new workflow file (Linux runner, swift:6.2 container or the swift.org toolchain, no macOS minutes) that
runs `swift test --enable-code-coverage` for AmikaCore and fails under 60% line coverage of Sources (23.1-e, 24.5);
the Bridge already has an 80% gate in ci.yml (--cov-fail-under=80). Report the measured numbers.
3. UI tests (23.1-j/k, 13.4, 13.10, 19.5, 21.7), each in its own new file, using the existing launch arguments and mock
Bridge (read AmikaPhoneUITests/ and AmikaWatchUITests/ first): iPhone Digest -> thread -> reply (mock, confirmation);
Watch thread open and send; Watch Talk -> Stop -> Home; Watch with the iPhone unreachable (the existing launch flags or
a new -AmikaSimulate... argument handled in a DEBUG-only seam; ask the lead before adding a seam to app code); largest
Dynamic Type on Home and Digest; Reduce Motion (no avatar animation runs); VoiceOver order on Watch Home (Home, Talk,
Digest, Look, Settings). A flow that fails because the app lacks the feature (e.g. no Retry button) is a finding: write
it as XCTSkip with the SPEC_STATUS row named, not a red test, and list it in your report.
4. Not now (decided by the lead): no auto-formatter on the existing code (it would conflict with 20 open branches), no
second simulator runtime (macOS runners are scarce), no Watch .app size check here (the installer's .ipa checker owns it).
