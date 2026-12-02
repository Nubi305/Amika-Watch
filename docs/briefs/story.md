# Brief: story (branch claude/v15-story)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Our Story: a private nightly journal of your days with Amika, with an optional illustrated postcard rendered on the user's own GPU — docs/V15_DESIGN.md section(s) 6 (scheduled tasks) and spec 18.2 (memory), 20.2 (data lifecycle) is your contract; docs/STEAL_LIST.md items #22 (daily summary), #41 (summaries), creative extension.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-story. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-story&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own bridge/journal.py (nightly entry at 21:00 local: a short summary of the day's talks, ideas, looks, workouts and digest highlights, written by the local Ollama model with the untrusted-data rule; stored via ctx.storage with purge/wipe hooks; GET /journal?days=) + tests; bridge/postcard.py (optional: if a local ComfyUI server is configured (COMFYUI_URL, default off), queue a small illustration of the day from a committed workflow JSON and the art pipeline in art/; never any cloud service; the image stays on the PC and is served to the iPhone only) + tests with a fake ComfyUI; iPhone JournalView.swift (a Journal tab: entries, postcard if any); AmikaCore Journal models + decode tests; docs/STORY.md. Shared files (bridge/features.py, tests/test_contract.py, AmikaCore BridgeModels/BridgeClient (additions), PhoneViews.swift (one tab), PhoneModel.swift) only additively, appended at the end of the relevant section/file, because other sessions edit them at the same time. Never rename or remove existing fields, files or tests.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
Musts: (1) Local only: Ollama for text, the user's own ComfyUI for images; nothing leaves the user's network (rule R-001 and spec 2.7). (2) Likeness privacy (decision D-009): if a postcard would show Amika, it uses the art pipeline's private reference on the PC; no image of a real person ever enters the repository, fixtures or logs. (3) Content of entries never in logs; entries purge per the user's retention setting (default 1 year, Delete All removes them). (4) The journal summarizes what happened; it never invents events: test with seeded days that every sentence's facts come from the seeded inputs (a fake LLM that echoes structured facts makes this checkable). (5) UI test: the Journal tab shows a seeded entry; screenshots attached.

ADDED BEFORE LAUNCH (scheduling and caps; overrides anything above that conflicts):
- The alerts session (branch claude/v15-alerts, started at the same time as you) owns bridge/scheduler.py (scheduled
  tasks, quiet hours, the proactive cap of 2 per day) and every iPhone notification category. Do not write your own
  timer loop, cron or background task, and do not register notification categories.
- Expose your timed work as plain functions that take `now` (for example journal.run_nightly(ctx, now),
  moments.morning_brief(ctx, now)), tested with an injected clock across midnight and DST. Register them as built-in
  tasks through the scheduler's API (docs/V15_DESIGN.md section 6). Agree the exact call with the alerts session with
  the claude-code-remote send_message tool (list_sessions shows its id; its title is "Amika v1.5: alerts"). Until its
  branch is merged into claude/epic-brown-wgr4lg, your functions are called from tests only. Merge the lead again once it lands.
- One proactive cap: the scheduler's counter is the only one. Anything proactive you send asks it first; never keep a
  second count.
- Anything you show on a Watch or iPhone screen must pass the CI accessibility audits (the design session is fixing
  the app-wide Dynamic Type issue now; use its AmikaType/amikaFont and components).
