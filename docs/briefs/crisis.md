# Brief: crisis care (branch claude/v15-crisis)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: When the user is in crisis, Amika never misses it: a local guard model screens each turn beside OpenAmika and adds a crisis card next to her reply, with helplines for the user's country. It never hides or changes what she says (user decision D-31; docs/REUSE.md decision 1 and its Granite Guardian row).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-crisis. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-crisis&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own bridge/crisis.py (+ tests), the crisis card in AmikaCore (model, texts, helpline table) and its Watch and iPhone views, a Settings row (country, on by default), docs/CRISIS.md, and a small contract addition to the talk/audio reply (an optional `care` object; additive, fixtures updated). Shared files additively.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Also merged: hourly (docs/HOURLY.md, HourlyRuntime), Always Listening (docs/ALWAYS_LISTENING.md), QR pairing, Amika Pet (PetState, PetFrame, AmikaAvatar, AmikaFace), Watch interaction (TalkModes, startTurnFromWake, Quick Ideas). Still to merge: perf. Running in parallel: alerts, heart, story, installer, red team. Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch <your branch>` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Guard: Granite Guardian (ibm-granite, Apache-2.0 code and weights; the 4.x 8B GGUF through Ollama or llama.cpp on the
user's PC, pinned by revision and hash) screens the user's turn and her reply in parallel with the reply, never in its
path: if it is slow or down, her reply goes out unchanged and the card is skipped (fail open for the reply, logged
without content). Categories: self-harm/suicidal ideation, acute distress, and harm to others; thresholds tuned on a
labelled made-up set you write (positive, negative, tricky: song lyrics, jokes, "this meeting is killing me").
2. Card: shown beside her reply on the Watch and iPhone: a short, warm line in fixed wording (never generated), the
country's crisis line and text line, and the local emergency number, with a tap-to-call on the iPhone. Helpline table for
at least US, UK, Canada, Australia, Ireland, Germany, France, Spain, Mexico, Brazil, India, Japan, Philippines, plus the
international fallback (findahelpline.com, the local emergency number); every number sourced (official page URL in the
table) and tested for format; the user's country is set in Settings (ask during onboarding; default from the device
region, never guessed silently).
3. Privacy: the card event is never logged with content; nothing about it is stored beyond the conversation itself; Delete
All removes any trace. Heart's stress check-in (claude/v15-heart, merging) shows the same card when a check-in reply is
in crisis: coordinate with that session (title "Amika v1.5: Heart & rituals").
4. Tests: the guard behind a fake in pytest (no model in CI), the categories and thresholds on the labelled set with a
small real model run optional and marked, the card's texts and table in AmikaCore, a UI test that the card appears
beside a reply and passes the accessibility audit. VRAM and latency on the user's GPU: not measured; add a Lab check.

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.
