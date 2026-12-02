# Brief: alive art tooling (branch claude/v15-alive-art)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: The tools that turn one locked portrait into a living Amika: blinks, breath, sway, mouth shapes, emotions (user decision D-27). art/ (docs in art/README.md, art/PIPELINE.md).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-alive-art. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-alive-art&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own art/layers.py, art/pose.py, art/manifest schema (shared with the runtime piece, claude/v15-alive), their tests, and the art/ docs. Nothing outside art/ except a CI step for the art tests.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Also merged: hourly (docs/HOURLY.md, HourlyRuntime), Always Listening (docs/ALWAYS_LISTENING.md), QR pairing, Amika Pet (PetState, PetFrame, AmikaAvatar, AmikaFace), Watch interaction (TalkModes, startTurnFromWake, Quick Ideas). Still to merge: perf. Running in parallel: alerts, heart, story, installer, red team. Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
PRIVACY (D-009, absolute): you never get or look for the user's portrait or any description of it. Build and judge
everything on a stand-in: generate a neutral anime girl with the existing pipeline, or use a CC-licensed sample. The lead
runs your tools on the private portrait in its own folder. Every output path stays git-ignored (art/.gitignore and its
check-ignore test already enforce this; extend them).
A. Layered sprites (art/layers.py): find the eye and mouth regions with a free, license-checked anime face/landmark
detector (or derive them, and say how); inpaint only those regions with SDXL inpainting on the same base model + IP-Adapter
for identity, fixed seed; eyes: open, half, closed, happy-closed, surprised, looking up; mouths: closed, a, i, u, e, o,
smile, frown; optional brows and blush overlays. Output a base image plus feathered patches with offsets and a manifest.
Judges: pixels outside each patch mask equal the base exactly; seams measured (gradient energy at the mask border); the
closed eye is really closed by an eye-openness measure you define and test.
B. Posing model (art/pose.py): Talking Head Anime 3 via the `tha3` PyPI package (MIT; weights CC BY 4.0, credit in
art/README). Weights from the Hugging Face mirrors ksuriuri/talking-head-anime-3-models and zalgo3/talking-head-anime-3-models:
their 20 .pt files have identical sha256 across both; pin those hashes and verify before load; load with
torch weights_only=True. Pad the input to THA's framing; render blink, vowel, emotion, head-sway and breathing sequences.
Both write: Watch sprite sets per size (40/41/42/44/45/46/49 mm) against spec 4.5's 200 KB budget (if alive needs more,
propose a budget with numbers), iPhone at 1024 px, and a manifest the runtime reads - agree its schema first with the
runtime session (title "Amika v1.5: alive runtime"; find its id with list_sessions) and put it in art/MANIFEST.md.
Compare A and B on the stand-in: sharpness at Watch size (Laplacian variance), drift between frames outside the face,
size, CPU time; recommend. Judges: art tests pass in CI on the stand-in; no image ever committed.

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.
