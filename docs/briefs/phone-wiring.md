# Brief: phone-wiring (branch claude/v15-phone-wiring)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Show on the iPhone what AmikaCore and the Bridge already do: the client calls exist and are tested, but no screen uses them (docs/SPEC_STATUS.md sections 2.6 and 2.10). Chat that survives a relaunch, mail Reconnect, thread actions, real Quiet Hours, a Debug screen, Feedback and Export, the camera's orientation and permission row, and a Talk button.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-phone-wiring. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-phone-wiring&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: new iPhone view files (AmikaPhone/Views/...), the AmikaCore logic and texts they need (+ tests), small additive edits to PhoneViews.swift / PhoneModel.swift / PhoneServices.swift (camera), UI tests for each flow. Shared files additively.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-wiring` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
Work from the top; each row's spec ids and evidence are in docs/SPEC_STATUS.md 2.6 / 2.10.
1. (H) Chat survives a relaunch: load `chatHistory()` on open and pull-to-refresh, search, keep the last 50 turns on the
   iPhone (7 days, Delete All clears them). Empty state per spec 19.4.
2. (H) Mail sources: a disconnected Gmail or Outlook shows a badge and a Reconnect button (it explains the PC step:
   `python -m bridge.connect gmail` on the PC; the iPhone can't do OAuth, D-42) and the Digest error offers Reconnect, not
   only Retry; Settings shows each account's email and a Disconnect (`mailSources()`/`disconnectMail`). Outlook's token
   is deleted but never revoked at Microsoft: revoke it in bridge/connect.py if Microsoft offers a revoke endpoint for
   this flow (check the docs; say what you found), else record it.
3. (M) Quiet Hours start/end pickers (Settings; the Bridge copy now follows by itself through BridgeSettingsSync).
4. (M) Thread actions: Mark Done, Snooze 1 h, Mute Sender (long-press menu and the thread screen); a failed reply keeps
   the draft and offers Retry.
5. (M) Settings > Debug: `debugInfo()`, last error, last digest time, WatchConnectivity state, Gmail/Outlook/Health
   status, Watch and Bridge versions, and Report Bug (copy + share sheet, no message text in it). The clock-drift warning
   (ClockDrift.swift), "Bridge moved? Re-scan" (Onboarding.swift BridgeMoved), the connection-test hints, and "OpenAmika
   down" shown with the ErrorMatrix text instead of the raw status.
6. (M) Send Feedback (`sendFeedback`) and Export My Data (calls the Bridge's GET /export once bridge-ops lands; until
   then the button is hidden behind a capability check on /health or a 404, never a dead button).
7. (M, camera) Set the capture orientation from the device orientation (videoRotationAngle) so a landscape Look is
   upright; a camera-permission row with Open Settings when denied; stopRunning on every path including a throw; limit
   capture to the spec's size (maxPhotoDimensions) and check the 300 KB target before sending (resize if over, keep the
   Bridge's 1 MB cap).
8. (L) iPhone Talk button on Home (spec 4.2 screen 1, 19.4): hold to talk through the same Bridge /audio path Lite and
   Always Listening use; if docs/DESIGN.md argues against it, tell the lead instead of building it.
9. (L) Hide the iMessage switch (D-45). Filter by source, paperclip and Invite badges, "Open Gmail to see all", Home's
   10 s "Tap to retry", the spec's empty-state text, a 50-item 7-day digest cache, a cap and 7-day rule for cameraLog,
   a disabled Desk Mode placeholder only if docs/DECISIONS.md doesn't already rule it out.
Each item: an AmikaCore test for the logic and a UI test for the flow (mock Bridge), audit clean.
