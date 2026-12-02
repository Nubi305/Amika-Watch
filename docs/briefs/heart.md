# Brief: heart (branch claude/v15-heart)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Heart & rituals: she notices and cares (stress check-in with wrist-guided breathing, morning greeting, bedtime wind-down) — docs/V15_DESIGN.md section(s) 5, 6 (alerts, scheduling), 8 (pet states) and spec 4.8, 17.8 (health), 18.2 (medical safety), 18.4 is your contract; docs/STEAL_LIST.md items #15, #22 (creative extension).

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-heart. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-heart&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own AmikaCore Moments.swift (trigger rules: sustained high heart rate while still for N minutes, first wrist raise after sleep, bedtime from quiet-hours start; caps: at most 2 proactive moments per day, never in quiet hours except the bedtime wind-down at its start, cooldowns; the breathing pattern as data) + tests; Watch BreathingView.swift (a 1-minute guided breathing session: haptic in/out pattern, animated ring, WKExtendedRuntimeSession of type mindfulness), MorningView.swift; bridge/moments.py (morning brief text: time, sleep if available, the digest summary, first job/approval; through her own voice: sent to OpenAmika as an inject with context when live) + tests; docs/MOMENTS.md. Shared files (WCMessage.swift (moment_push), WatchViewModel.swift, WatchViews.swift, bridge/features.py, the alerts channel (use bridge/alerts.py from the lead branch, don't build another), AmikaSettings (moment toggles appended)) only additively, appended at the end of the relevant section/file, because other sessions edit them at the same time. Never rename or remove existing fields, files or tests.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
Musts: (1) Never medical advice: the stress check-in says what it noticed ('your heart rate has been high for a while and you've been still') and offers breathing; it never diagnoses, and it shows the spec 16.15 health disclaimer once. (2) Every moment has its own toggle (default: morning on, stress check-in on, bedtime on) and respects quiet hours, Focus, workouts (no stress check-in during a workout) and the 2-per-day cap, tested with injected clocks across midnight and DST. (3) Breathing works with Voice off (haptics + visuals only) and with Reduce Motion (no animation, haptics stay). (4) Health data stays on the user's devices and Bridge (spec 2.7). (5) UI tests: the breathing view runs a shortened session in -AmikaUITest mode; screenshots attached.

ADDED FROM THE SPEC AUDIT (you own these too): HealthKit app code was in no brief. Own Watch HealthKitManager.swift: authorization for exactly the spec 17.8 types (heart rate, steps, active energy, workouts, optional sleep), denial handled with no crash and no re-prompting, sampling per AmikaCore HealthSamplingPolicy (from the lead's M3 merge), workout start/end detection, background delivery at most hourly, health_update to the iPhone and on to the Bridge's /health-context only when Health Context is on (spec 2.7); add NSHealth* strings to the iPhone Info.plist too (spec 17.1) and the HealthKit entitlement (allowed on a free Apple ID per F-listening-01).

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.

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
