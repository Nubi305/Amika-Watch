# Brief: companion-web (branch claude/v15-companion-web)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Amika you can see and talk to on the PC and in the iPhone's browser (D-50): one web interface served by the Bridge at /app. It must feel like a real companion, not a dashboard: her face alive and front and centre, her voice, and the day's things around her. The desktop session (claude/v15-desktop) wraps this same interface in a Windows app; agree the seams with it (session id in your first message from the lead).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-companion-web. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-companion-web&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: amika-watch-bridge/web/ (new: the interface's source and its build), a new Bridge feature module that serves /app and its static files (registered in features.py; same-origin rules per D-51 in bridge/hardening.py, additively), Playwright tests (Chromium is pre-installed: require('playwright') works, chromium.launch() needs no options) against a fake Bridge, a CI job in its own workflow file on Linux, docs/COMPANION_APP.md.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-companion-web` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Her presence first. A large stage with Amika alive: the amika-alive/1 art pack from GET /art/manifest and
   /art/file (the alive-b session is finishing that route; until it's on the lead, build against its contract in
   docs/ALIVE.md and the art/MANIFEST.md format, and fall back to a drawn face in SVG/canvas modelled on Shared's
   AmikaFace). Port AmikaCore's AliveDirector logic (blink, breath, sway, gaze, emotion cross-fade) and LipSync to
   TypeScript, and prove the port with parity tests: generate golden JSON from the Swift implementation (a small
   swift test or script in AmikaCore that writes frames for fixed seeds and times) and assert the TS output matches.
   Her mouth follows her real voice (visemes or amplitude from the reply audio, per AmikaCore's LipSync).
2. Talk: push-to-talk (button and Space) records 16 kHz 16-bit mono PCM (D-47) with an AudioWorklet and posts to the
   Bridge's /audio (and /talk for typed text); plays her reply audio; shows her words. Interrupting her stops playback
   (streaming session adds server-side cancel later: leave the seam).
3. Around her: today's digest (NEEDS REPLY / WAITING), reply with an explicit Yes confirmation, approvals (approve /
   deny, never automatic), chat history (/chat/history), the journal ("Our Story") when present, the next calendar
   event and weather when the context routes exist, Bridge and OpenAmika status with the ErrorMatrix texts.
4. The hourly at :00 on the PC: when the page (or the desktop app) is open, she speaks the hourly line in her voice
   (/hourly/clip) unless quiet hours, Health/settings say otherwise; respect the same settings as the Watch.
5. Security (D-51, R-001, D-009): same-origin only; the key in an Authorization/X-API-Key header from storage, never
   a cookie; strict CSP (no inline script/style, no third-party origins, no CDN: everything bundled and pinned);
   every untrusted string (mail, vision, web, journal quotes) rendered with textContent, never innerHTML; a Playwright
   test proves an HTML/script payload in a subject renders as text and runs nothing. Pairing: on the PC itself, a
   127.0.0.1-only route hands the page a key (or the desktop shell injects it); a phone pairs with the existing
   one-time /pair token flow. Delete All (the Bridge's) also clears the page's stored key and caches.
6. PWA: manifest and service worker so the iPhone can Add to Home Screen; document that the mic needs HTTPS there
   (Tailscale serve, docs/INSTALL.md) and what works without it.
7. Accessibility and craft: keyboard-only use, screen reader labels, reduced motion stops the animation, contrast
   4.5:1 from the same palette tokens (Shared/AmikaDesign.swift values), light and dark. Playwright runs axe-core (a
   pinned npm dependency) on every screen; screenshots in CI with the drawn face (no private art ever).
8. Bundle size and dependencies: few, pinned, free (R-001); a lockfile; npm audit clean.
