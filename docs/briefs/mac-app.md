# Brief: mac-app (branch claude/v15-mac-app)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Amika on the user's Mac (D-52): a native macOS app, the third Apple device she lives on. The user has a Mac laptop and no Windows PC, so this is where they will first see her: a floating window on the desk where she sits, breathes, blinks and talks with the same face and lip-sync as on the Watch and iPhone, a menu bar icon, a push-to-talk hotkey, and the day's things one click away. It must feel like a real companion, not a dashboard.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-mac-app. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-mac-app&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: a new AmikaMac target in project.yml (macOS 26, SwiftUI, App Sandbox on, reusing AmikaCore and the Shared/ views: AmikaFace, AliveDirector, AmikaAvatar, design tokens), AmikaMac/ (new), AmikaMacUITests/ (new), a CI job for it in its own workflow file (macOS runners are scarce: workflow_dispatch and pushes to main only, plus a build-only check on the lead), docs/MAC_APP.md and a section in docs/BUILD_ON_MAC.md. Shared/ edits only additive (#if os(macOS) where needed) and small: the Watch and iPhone targets compile the same files.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-mac-app` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Her presence: a floating, borderless, always-on-top "on the desk" window (draggable, remembers its corner and
   size, optional click-through, hides in full-screen apps) showing her alive stage: the private art pack when the
   Bridge has one (GET /art/manifest, /art/file: the alive branch's routes), else the drawn face; idle breathing,
   blinks and gaze; her mouth follows her real voice (AmikaCore LipSync / VoiceMouth). Double-click opens the full
   window.
2. Talk: a global push-to-talk hotkey (default Control+Space, configurable; RegisterEventHotKey, which needs no
   Accessibility permission) and a button; records 16 kHz mono PCM (D-47) and posts to the Bridge's /audio, or typed
   text to /talk; plays her reply audio and shows her words; talking over her stops her. Microphone permission asked
   in plain words at first use.
3. The full window: today's digest (NEEDS REPLY / WAITING) with replies that go out only after an explicit Yes,
   approvals (never automatic), chat history, Our Story when present, the next calendar event and weather when the
   context routes exist, Bridge and OpenAmika status with the ErrorMatrix texts, Settings (the same AmikaSettings,
   kept in step with the Bridge through BridgeSettingsSync).
4. The hourly at :00 on the Mac when the Watch isn't worn or the user is at the desk (follow the Watch's rules and
   quiet hours; never both devices at once: decide the rule, record it, test it in AmikaCore).
5. Menu bar extra: Show, On the desk, Talk, Quiet until tomorrow, Settings, Quit; launch at login (SMAppService,
   opt-in); notifications for her hourly line when the window is hidden, approvals and replies needing a Yes.
6. Connecting: the Bridge usually runs on this same Mac (install.sh, launchd): find it at 127.0.0.1 and pair with the
   existing one-time /pair token flow (no typing the key); the key goes in the macOS Keychain
   (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly). If the Bridge isn't running, say so with the one-line fix from
   docs/INSTALL.md. A laptop sleeps: when the Mac wakes, reconnect quietly and catch up.
7. Delete All (red team's DeleteAll on the lead) reaches the Mac app's data too.
8. Tests: AmikaCore logic with swift-testing on Linux; macOS UI tests with the accessibility audit (AuditRules, D-46)
   for every window; screenshots with the drawn face only (D-009: never the private art in CI or the repo).
9. The user builds and runs it on their own Mac (docs/BUILD_ON_MAC.md: open the generated project in Xcode, pick
   AmikaMac, Run; a free Apple ID is enough for a Mac app run locally). Write those steps for someone who has never
   used Xcode. Not measured until they run it: real microphone, hotkey and notifications on their Mac.
