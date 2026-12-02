# Brief: bridge-ops (branch claude/v15-bridge-ops)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Make the Bridge hold up on the user's real PC for months: notice and recover when OpenAmika crashes, guard the GPU, export the user's data, check the OpenAmika version it was built against, survive a disaster restore, and close the Bridge-side contract gaps the spec audit found (docs/SPEC_STATUS.md section 2.13). Bridge only: no Watch or iPhone screens (the phone-wiring piece adds the buttons later; you add the AmikaCore client calls and fixtures they will use).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-bridge-ops. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-bridge-ops&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: new Bridge modules you add (bridge/openamika_watch.py, bridge/gpu_guard.py, bridge/export.py, bridge/version_check.py or similar names) + tests; additive edits to schemas.py, features.py, ops.py (/debug), logging_setup.py, triage files; AmikaCore BridgeClient methods + models + fixtures for what you add; docs in amika-watch-bridge/README.md. Shared files additively.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-bridge-ops` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. (H, spec 17.3) OpenAmika crash watch: probe OpenAmika's health (the live client already knows how; docs/OPENAMIKA_API.md)
every 30 s while the Bridge runs. When it stops answering: /health says openamika "down" at once (it may already; make
sure it is the probe's result, not only the last request's), log `openamika_down`, and if OPENAMIKA_RESTART_CMD is set in
.env, run it (no shell; argv list; at most 3 tries with 30 s / 2 min / 5 min backoff, then stop and log
`openamika_restart_gave_up`). Never restart something the user did not configure. Tests with a fake OpenAmika and a fake
command. On Windows the command is the user's own .bat; document an example in the README.
2. (M, 18.4, 24.1, 24.5) Contract additions, additive and optional so older apps still decode: digest `sections` (an
ordered list of {kind, title, item_ids}; kinds today: needs_reply, waiting, done; calendar comes later from context) and
Look `mode` ("single" | "continuous"; only "single" is accepted now: "continuous" answers 400 "not_in_v1"). Fixtures and
AmikaCore decoding tests.
3. (M, 17.4) GPU guard: read `nvidia-smi --query-gpu=memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits`
when nvidia-smi exists (none in CI: fake its output). Above GPU_MAX_TEMP_C (default 83) or GPU_MAX_VRAM_PCT (default 95),
heavy routes (vision, and any route other pieces mark heavy) answer 503 {"error": "pc_busy"} with Retry-After; /talk is
never refused by the guard. /debug shows the last reading. No reading available = no guard (say so in /debug).
4. (M, 20.3, CCPA in spec 16.x) GET /export: one JSON of everything the Bridge keeps about the user (chat history, digest
marks (done/snooze/mute), settings, ideas, feedback, journal if present), authed, LAN/tailnet only like /debug, never
logged. AmikaCore `exportData()` + fixture. Not included: mail bodies (never stored), photos and audio (never stored).
5. (M, 21.2) A disaster test: a backup is made, .env and bridge.db are deleted, the documented restore steps run, then
/health, /talk and /chat/history answer as before. If the restore steps in the README are wrong, fix the README.
6. (M, 24.3, 17.2) Version pin: at startup and once a day, ask OpenAmika for its version or commit if its API offers one
(check docs/OPENAMIKA_API.md and the source at eaf2a641; if it offers none, say so and compare what is available, e.g. a
persona hash). A different version: log `openamika_version_changed` and show it in /debug and /health (`openamika_version`
plus `openamika_pinned` true/false). Persona changes: hash the persona summary the Bridge already caches; log a change.
7. (L, 21.1, 25.5) Log lines: `ts` with a UTC offset and a `component` field; a test checks the request-log line's
fields (spec 25.5 lists them). BRIDGE_USER_ID: read it and use it where the spec says, with a test (section 4 of the audit).
8. (L, 21.1) /debug adds Gmail and Outlook status and the PC's CPU, RAM and GPU (psutil is fine if pinned in requirements
with a hash like the rest; or stdlib where it works on Windows, macOS and Linux).
9. (L, 16.4-h, 16.4-g, 4.9, 17.9) Small reply and triage rules, each with a test: a non-English request gets one short
English "I only speak English for now" line before her reply only if the brain answered in another language (detect with
a cheap script check, not a model); a group thread counts as NEEDS REPLY only when the user is named or asked; Outlook
lists unread first.
Not yours: the medical note (the crisis piece owns it), Bark/alerts notifications about OpenAmika being down (alerts adds
those after both merge: expose a clean `openamika_down_since` in /health for it).
