# Brief: alerts (branch claude/v15-alerts)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: Alerts that reach you (Bark / app / APNs-ready), scheduled tasks, proactive Amika, actionable notifications — docs/V15_DESIGN.md section(s) 5, 6, 9 is your contract; docs/STEAL_LIST.md items #1, #15, #22 (daily summary), #29, #33.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-alerts. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-25).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-alerts&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: you own bridge/alerts.py (channels app, bark, apns-stub per V15_DESIGN 5; Bark encryption with a free library such as cryptography), bridge/scheduler.py (cron tasks CRUD, runner via OpenAmika inject, built-in hourly + 21:00 daily summary, proactive cap 2/day, quiet hours downgrade), their tests; iPhone Notifications.swift (categories and actions of V15_DESIGN 9, handling replies/approve/deny/snooze/mute/hear-result), AlertsFetcher.swift (GET /alerts on launch, background refresh, hourly wake); docs/BARK.md (self-hosted bark-server next to the Bridge, public server, encryption setup in the Bark app). Shared files (bridge/features.py, bridge/config.py (BARK_*, ALERT_CHANNELS), .env.example, requirements.txt, tests/test_contract.py, AmikaCore WCMessage.swift / BridgeModels.swift / BridgeClient.swift (additions), PhoneModel.swift, AmikaPhoneApp.swift (notification delegate), Info.plist (BGTaskSchedulerPermittedIdentifiers)) only additively, appended at the end of the relevant section/file, because other sessions edit them at the same time. Never rename or remove existing fields, files or tests.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg already holds, merged and tested: M3 AmikaCore logic (complication timeline, hourly notification plan, error matrix, onboarding, accessibility text, background refresh planner), M4 live OpenAmika client (chat history, Server-Timing, emotion), M5 Gmail/Outlook triage, M6/M7 operations (settings, health context, avatar state, feedback, Delete All, backups, Bonjour, keys, /debug), and the v1.5 pieces approvals/jobs, Lite Amika, Amika Lab, the design system (AmikaPalette/AmikaType/AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and the art pipeline. Being merged now: hourly, Always Listening, QR pairing, Amika Pet, Watch interaction (talk modes, Quick Ideas), perf (chunk relay, PlaybackBuffer). Use them; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). Each Watch/iPhone screen you add must pass the accessibility audit in CI.

PIECE SPECIFICS:
Musts: (1) Bark payload encryption tested end to end: encrypt with your code, decrypt with an independent implementation in the test (e.g. the cryptography primitives directly) using Bark's documented AES mode; on the public server without a key the body is reduced to "Amika: <kind>". (2) Quiet hours and Focus downgrade call->notify->passive; proactive cap 2/day, tested with an injected clock across midnight and DST. (3) No real network in tests (fake Bark server). (4) APNs/PushKit/CallKit: only the interface and a clear 'needs a paid Apple Developer account' error (D-005); no fake implementation that pretends to work. (5) Notification actions work from the Lock Screen and the Watch (mirrored iPhone notifications): reply text sends as a confirmed reply; Approve requires authentication. (6) UI/unit tests for the category registration and action routing. Screenshots of a delivered notification are not possible on CI; say so.

ADDED FROM THE SPEC AUDIT (you own these too): (a) Look while the iPhone is locked (spec 4.7, 16.5): post a Time Sensitive 'Amika wants to look - Tap to let her see' notification (category amika-look); tapping it opens the app, takes the photo and answers the Watch's pending look_request; the Watch shows 'Tap notification on phone to let Amika look' meanwhile, with the 10 s timeout; (b) the Bridge->iPhone->Watch 'Bridge disconnected / PC asleep' status (bridge_status message) if the lead hasn't merged it by then.

Decision numbering: don't add numbered entries to docs/DECISIONS.md; list decisions in your report and the lead assigns IDs at merge.

ADDED AFTER THE HOURLY AND APPROVALS PIECES MERGED (these override anything above about hourly):
- The hourly piece owns hourly scheduling on both devices: the Watch's HourlyScheduler.swift and the iPhone's
  HourlyClipRenderer.swift (12 hours ahead, from AmikaCore HourlyRuntime and M3's HourlyNotificationPlan; docs/HOURLY.md).
  Do not schedule a second hourly. Your scheduler's built-in hourly task is that piece's: call it, and gate any
  iPhone hourly notification on HourlyRuntime's speaker decision (Watch or iPhone).
- You own registering every UNNotificationCategory in one place, because two registrations overwrite each other. That
  includes the hourly piece's `amika-hourly` (Open Digest / Snooze 1h / Mute Hourly Today, M3 HourlyNotificationAction)
  and the approvals piece's `amika-approval` (Approve needs authentication, AmikaCore ApprovalNotification). Route
  their actions to the code that already handles them (hourly mute/snooze, ApprovalQueue decisions) and do not
  reimplement it.
- Delete All on the iPhone (when it lands) must call the wipe hooks that exist: PhoneModel.wipeLite(), PetStore.clear(),
  the hourly clip wipe() and the ideas outbox wipe(). Add any your piece stores.
- The user is still deciding the :00 question (tap-to-hear vs an experimental alarm session). Build nothing for the alarm.
- The heart (morning greeting, stress check-in, bedtime wind-down) and story (21:00 journal) sessions start with you.
  They will not build timers: they call your scheduler's API to register built-in tasks and ask your proactive cap
  before anything proactive. Make that API small, documented in docs/V15_DESIGN.md section 6 (additively), and
  answer their send_message questions promptly.

