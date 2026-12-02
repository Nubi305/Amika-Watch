# Brief: alive runtime (branch claude/v15-alive)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Amika is fully alive on screen: natural blinks, breathing, idle sway, gaze, emotions and lip-sync to her voice, on the Watch and the iPhone; the iPhone shows our own Amika by default with an optional Live2D switch (user decisions D-27, D-28).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-alive. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-alive&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own AmikaCore AliveDirector.swift and LipSync.swift (+ tests), the players in AmikaAvatar / the iPhone Home stage, and the Live2D switch view. The pet piece's code is merged and is your base: PetFrame (breath, blink, flap) and PetState.pngFrame are the seams to replace with AliveDirector; AmikaAvatar already falls back to the drawn AmikaFace (so CI tests everything without private art); the "amikaFace" accessibility id and the -AmikaPetCycle argument let CI screenshot every state; AvatarState.frame is the one state-to-art mapping (keep one). Shared files only additively.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Also merged: hourly (docs/HOURLY.md, HourlyRuntime), Always Listening (docs/ALWAYS_LISTENING.md), QR pairing, Amika Pet (PetState, PetFrame, AmikaAvatar, AmikaFace), Watch interaction (TalkModes, startTurnFromWake, Quick Ideas). Still to merge: perf. Running in parallel: alerts, heart, story, installer, red team. Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
1. AliveDirector (pure, tested with injected clocks and seeds): blinks at natural intervals (about 2-6 s, sometimes
double, never while the eyes are closed for an emotion), a breathing cycle and idle micro-sway, gaze (up while thinking,
toward you while listening), emotion transitions from AvatarState / M4's avatar_state, and calm stills under Reduce
Motion, Always On (luminance reduced) and Low Power.
2. LipSync: mouth shapes from her voice audio as it plays (amplitude envelope plus a simple vowel estimate from the
spectrum), tested on synthetic tones and vowels you synthesize; target: mouth within 50 ms of the audio; measure it.
3. Players: the Watch composites base + eye/mouth patches from the manifest written by the art tooling session (title
"Amika v1.5: alive art tooling"; agree the schema with it first, art/MANIFEST.md); the iPhone does the same at 1024 px on
Home; complications and widgets get stills; with no private art the drawn AmikaFace gets the same blink, breath and
lip-sync. CPU and frame time measured with a Lab check (docs/LAB.md).
4. Live2D switch (off by default): an iPhone view that loads OpenAmika's model from the user's PC through the Bridge
and renders it with the Cubism Web runtime in a WKWebView; read Live2D's license for the redistributable Core and say how
we comply; never bundle the model.
Judges: AmikaCore tests; CI UI tests show her blinking (screenshots over time differ only in the eye region, on the drawn
fallback); both accessibility audits pass for anything you add.

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.
