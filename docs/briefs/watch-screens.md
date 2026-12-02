# Brief: watch-screens (branch claude/v15-watch-screens)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Bring the Watch screens to spec 4.1 and 19 and wire the tested states they skip (docs/SPEC_STATUS.md 2.8): replay, thread actions, Retry everywhere a failure can happen, a typed fallback when the mic is denied, timeouts, the last Look, 44 pt targets, and the small layout gaps.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-watch-screens. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-watch-screens&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: new Watch view files, the AmikaCore logic and texts they need (+ tests), small additive edits to WatchViews.swift, WatchViewModel.swift, TalkModes.swift, HoldToTalk.swift; Watch UI tests. Shared files additively; the alive piece owns the avatar's drawing and players, so size and place it, don't redraw it.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-watch-screens` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. (M, 4.1 screen 3, 4.6) "Tap to replay audio" replays her last reply (keep the last reply's audio in memory only,
   dropped when the next turn starts or after 5 minutes; never on disk).
2. (M) Thread screen: Mark Done and Open on iPhone.
3. (M, 19.4, 16.10-a, 4.9, 16.5-g) Retry on the Home Bridge-offline banner, on "iPhone not connected" and on a failed
   reply; Try Again / Cancel after a Look times out.
4. (M, 19.1) Home's four buttons are about 30 pt wide on 40 mm: meet 44 pt (two rows, or a smaller set with More).
5. (M, 16.10-g) Mic denied: offer typed input (Scribble/dictation-free text field) and send `text_request`.
6. (M) The Digest skeleton times out into the error state; the last Look description is kept (7 days, Delete All);
   storage stays under 5 MB with a "Storage full" state; a reply arriving in the background gives a haptic and a
   notification (22.5-e); a second tap during the mic-permission wait can't start the recorder twice (23.5-b).
7. (L) Spec layout: avatar 120 pt, last text 2 lines, Talk 60 pt; swipe left to Digest, up to Settings, down to cancel
   Talk; Digest rows with initial, source badge, bold NEEDS REPLY, 2-line snippet; an "Amika is looking..." stage; Watch
   Settings rows for Health Context, sources, voice speed, volume (VoicePlayer.volume) and About; "Open Digest" from the
   hourly navigates to the Digest; low battery switches Look and the hourly to text and Stop ends the session.
8. "All caught up" shows her happy avatar (coordinate with alive through the lead), and the complication shows an
   approvals badge in circular and corner families (ApprovalsSummary.badge).
Every change has an AmikaCore test for the logic and a Watch UI test for the flow; the audit stays clean on 40 mm and
Ultra.
