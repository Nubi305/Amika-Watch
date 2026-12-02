# Brief: desktop (branch claude/v15-desktop)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: A Windows desktop companion (D-50): the companion-web interface (claude/v15-companion-web) inside a light native shell, so Amika lives on the user's PC: a small always-on-top window where she sits, breathes and talks, a full window for everything else, a tray icon, a push-to-talk hotkey, start at login, and Windows notifications. The PC already runs OpenAmika and the Bridge; this makes her visible and present there.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-desktop. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-desktop&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: desktop/ (new: a Tauri 2 app, Rust + the system WebView2, free and MIT/Apache), its CI workflow file (build on windows-latest and ubuntu, never macOS: runners are scarce), docs/DESKTOP.md, and a short section in docs/INSTALL.md. The interface itself is companion-web's: load it from the Bridge's /app (same origin, D-51) rather than copying it.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-desktop` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Two windows: "on the desk" (small, frameless, transparent, always on top, draggable, remembers its corner and
   size, click-through optional) showing her stage only; and the full companion window. Switch from the tray or a
   double-click on her.
2. Push-to-talk global hotkey (default Ctrl+Space, configurable, conflicts handled) that tells the page to start and
   stop listening; the mic permission flow explained in plain words.
3. Start at login (opt-in, on by default after the first run asks), tray menu (Show, On the desk, Talk, Quiet until
   tomorrow, Quit), Windows notifications for her hourly line when the window is hidden, approvals and replies that
   need a Yes (clicking opens the window there).
4. Connecting: on first run, find the Bridge on this PC (127.0.0.1 and the port from the installer's .env or
   http://127.0.0.1:8000), check /health, and get the key without the user typing it: read it from the Bridge's .env
   only after the user says yes in the app (explain why), or use companion-web's 127.0.0.1-only key route. Never
   store the key in plain text outside Windows' Credential Manager (use the keyring crate). If the Bridge isn't
   installed or running, show the one-line fix from docs/INSTALL.md and a button that starts it if installed.
5. Security: the WebView only loads the Bridge's own origin and bundled pages; navigation elsewhere opens the system
   browser; Tauri's capability allowlist is minimal (no shell, no fs beyond what step 4 needs); CSP per D-51.
6. Packaging: an NSIS or MSI installer built by CI on windows-latest and uploaded as an artifact (workflow_dispatch and
   pushes to main only; on branches, build without packaging to check it compiles). Unsigned: document the SmartScreen
   warning and how to verify the artifact's SHA-256. A Linux AppImage build in CI to test the shell there.
7. Tests: Rust unit tests for the shell logic (Bridge discovery, key handling, window state), a smoke test that
   launches the built app headless on Linux CI against a fake Bridge and checks the window loads /app (WebKitGTK), and
   cargo audit clean. Every dependency pinned (Cargo.lock committed).
8. Not measured until the user runs it: real WebView2 behaviour, the hotkey on their keyboard, notifications on their
   Windows version. Say so.
