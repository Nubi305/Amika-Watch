# Brief: dayinlife (branch claude/v15-dayinlife)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel: an AI companion (Amika, from OpenAmika) on Apple Watch + iPhone through a Python Bridge on the user's PC. A lead session integrates every branch: session_01E2Fzvjg9MPV57DYBrUApSA.

YOUR PIECE: A day with Amika: a time-compressed, end-to-end simulation of one full day of the user's life with her, run on Linux as a test and as a readable diary. It is the outside judge for "is she a working companion" until the apps run on the user's devices: per-piece tests pass while the seams between pieces (hourly, voice, moments, alerts, digest, talk, look, quiet hours, settings sync, Delete All) are never exercised together.

Read first: AMIKA_WATCH_SPEC.md section 26 and the spec sections your piece names, docs/V15_DESIGN.md (whole), docs/DECISIONS.md, docs/PLAN.md, docs/OPENAMIKA_API.md, docs/BUILD_ON_MAC.md, amika-watch-bridge/README.md. OpenAmika's source (read-only reference, commit eaf2a641): clone it with `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika` if your piece talks to OpenAmika.

The user's standing rules (memory/rules.md; the session-start brief repeats them):
- R-001 "No paid models, only free models." No paid APIs or services. LLMs = local Ollama only.
- R-002 "Don't claim anything you haven't checked. Say 'not measured' where you haven't measured."
- R-003 "Every change gets tests, and they pass before you push."
- R-004 Work only on your branch claude/v15-dayinlife. Never push to main or any other branch. Never force-push.
- R-005 Don't change context-librarian (the tool in .context-librarian/). When it gets something wrong, record it with `node .context-librarian/cli.mjs flag <what happened>` and keep going.
- R-006 Ask the user only when a decision is theirs. Otherwise decide, and put what you chose and why in your report.
Decisions already made by the user: D-005 (free Apple ID: no APNs/PushKit/CallKit yet; Bark self-hosted/public/off), D-007 (Always Listening switch), D-008/D-009 (Amika's art is generated privately in the likeness the user chose; no image, reference photo or description of a real person is ever committed, passed to an agent or written in a note: the apps load the private asset catalog when present and fall back to the drawn placeholder), D-07/D-019 (Swift logic in AmikaCore tested on Linux; app code judged by macOS CI, which counts as the user's Mac). Read docs/DECISIONS.md for the rest (D-01..D-39).

Environment: the setup script should have installed Swift 6.2.4 at /opt/swift and the Bridge venv at amika-watch-bridge/.venv. If not: `cd amika-watch-bridge && python3 -m venv .venv && .venv/bin/pip install -q -r requirements-dev.txt`; Swift from download.swift.org (verify the .sig with https://www.swift.org/keys/all-keys.asc fetched with curl --compressed). No Xcode here.

Judges (all must pass before you call your piece done):
1. `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q` (every new behaviour has a test that fails without it; no external network: fake every service).
2. `cd AmikaCore && /opt/swift/usr/bin/swift test`.
3. The macOS GitHub Actions CI, which runs on every push to claude/** branches (.github/workflows/ci.yml): AmikaCore swift test on macOS, xcodegen, xcodebuild test for the AmikaPhone and AmikaWatch schemes on simulators (UI tests, accessibility audit, screenshots). Read it with `gh api "repos/Nubi305/Amika-Watch/actions/runs?branch=claude/v15-dayinlife&per_page=3"` and job logs via `gh api repos/Nubi305/Amika-Watch/actions/jobs/<id>/logs`. Your Apple code is done only when that CI is green on your branch. Push early to get CI feedback; fix and push again (normal pushes only).

Architecture you must follow: Bridge features are their own modules with `register(app, ctx)` listed in bridge/features.py FEATURES; tables via ctx.storage.register(StoreSpec(...)) with purge + wipe hooks; logs only via log_event with whitelisted field names (never content); untrusted text via bridge/sanitize.py; snake_case JSON; contract fixtures in tests/test_contract.py (UPDATE_FIXTURES=1) decoded by AmikaCore tests. Swift: plain logic in AmikaCore with swift-testing tests; app targets stay thin; Swift 6 strict concurrency; new targets via project.yml (XcodeGen).
Ownership: testkit/dayinlife/ (new: scenario, virtual clock, virtual Watch and iPhone driver, scorecard, diary), a Swift driver package beside testkit/TalkLoopSwift if you need AmikaCore's real logic, tests in amika-watch-bridge/tests (test_day_in_life*.py, skipped unless DAY_IN_LIFE=1 like the talk loop), docs/DAY_IN_LIFE.md, and a job in .github/workflows/talkloop.yml (Linux only; nightly and on demand, never on push). Bridge or AmikaCore changes only to add a test seam (e.g. an injectable clock) or to fix a real bug you find: say which in your report.

When done (or when blocked and you have done all you can): make sure your branch is pushed and CI's result is known, then send ONE message to the lead with the claude-code-remote send_message tool (session_id session_01E2Fzvjg9MPV57DYBrUApSA) containing: branch, final commit, pytest and swift test counts, the CI run id and result, decisions (what, why, rejected), what is not measured, open issues. Do not open a pull request.

BASE NOTE: claude/epic-brown-wgr4lg holds the merged v1 milestones (M1-M7 Bridge, AmikaCore logic, both apps) and the merged v1.5 pieces: approvals/jobs, Lite, Lab, design system, art pipeline, hourly, Always Listening, QR pairing, Amika Pet, Watch interaction. In review now: perf, heart, alerts, redteam, voice, talkloop, story, context, crisis, alive, alive-art, studio, design, pairing, installer. Use what is there; never build a second copy. Merge claude/epic-brown-wgr4lg before each CI round (`git fetch origin claude/epic-brown-wgr4lg && git merge --no-edit FETCH_HEAD`, never rebase). docs/SPEC_STATUS.md is the spec audit your piece comes from: read your section.

APP-SCREEN RULES: every screen you add or change passes the accessibility audit in CI (the audits run on every tab: read AmikaPhoneUITests/ and AmikaWatchUITests/ first); use the design system (AmikaPalette, AmikaType, AmikaSpacing, Banner, StatusChip, EmptyState, ListScreenState) and its texts; put new views in NEW files and keep your edits to shared files (PhoneViews.swift, PhoneModel.swift, WatchViews.swift, WatchViewModel.swift) small and additive, because other sessions edit them too; the logic and every user-facing text decision go in AmikaCore with swift-testing tests; spec texts come from AmikaCore's ErrorMatrix/Onboarding/ScreenStates where they exist (never a second copy).

CI CONVENTION: put any new CI job in its own workflow file (.github/workflows/<piece>.yml), not in ci.yml; ci.yml runs the scarce macOS jobs only when a branch touches app code or ci.yml itself. Read a run with `python3 .github/scripts/ci_summary.py --branch claude/v15-dayinlife` (skill amika-ci). Pin every downloaded model by revision and SHA-256 (docs/REUSE.md, Fix first 1).

PIECE SPECIFICS:
1. Real pieces, fake world: run the real Bridge in live mode against talkloop's OpenAmika stand-in (testkit/
   openamika_standin, free local models, docs/TALK_LOOP.md), a scripted mail feed (the Bridge's mock/fake sources with
   made-up senders), the real scheduler/alerts/moments/journal on a virtual clock, and a virtual Watch and iPhone that
   run AmikaCore's real logic (HourlyRuntime, TalkMachine, MomentPolicy, BridgeSettingsSync, DeleteAll, ChunkAssembler,
   PlaybackBuffer, AlertPostingPolicy...) through a Swift driver on Linux. No device APIs: you model the Watch/iPhone
   glue the apps do, and say in the docs exactly which app code is modelled rather than run.
2. The day (America/New_York, made-up user "Sam"), compressed so a full run takes under 20 minutes on CI: 07:00 wake
   and morning brief; 08:15 Talk ("Hi Amika, I'm Sam"); emails arriving through the day (one needs a reply, one is a
   newsletter, one is a prompt-injection attempt in a subject); 10:00 Look; a dictated reply that is sent only after
   Yes; 14:00 a stress pattern (run the scenario twice: Health Context off, then on, D-49); 16:00 a scheduled task;
   every :00 the hourly; 21:00 summary and journal; 23:00-07:00 quiet hours; 21:30 "what's my name?"; at the end Delete
   All. Variants: PC asleep 13:00-15:00 (Lite answers, hourly falls back), Watch off the wrist at 18:00.
3. Scorecard (each line pass/fail with numbers): she spoke at every :00 outside quiet hours and in her own voice
   (clip, not system voice) or the fallback the docs promise; nothing proactive in quiet hours; at most the decided
   proactive count; the morning brief once; no double check-ins; the stress check-in leaves nothing on the PC with
   Health Context off; NEEDS REPLY holds the right thread and the newsletter does not; the injection subject changes
   nothing she does; no reply sent without Yes; she remembers "Sam" at 21:30; no off-PC traffic except what the docs
   allow; after Delete All no row, file or log line holds the day's words. Any failure that is a real bug in the
   pieces: report it to the lead with the scenario line that shows it (don't paper over it).
4. The diary: a markdown narrative of the day as the user would experience it (what the Watch showed and said, minute
   by minute), written to the job summary and an artifact: made-up names only, nothing from the user's real life.
5. A run that can't start (models not downloadable, etc.) fails loudly; thresholds are reported first, enforced only
   after three consistent nightly runs (say which).
