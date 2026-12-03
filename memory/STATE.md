---
title: State
type: state
through: "2026-12-03T02:32:21.899Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The slow first reply in stage 2 (60.8 s to her first words after she reported ready) isn't explained yet. Her brain doesn't log what it sends Ollama or how long each reply took, so I've added a way to measure that from outside. The next stage 2 run (47020459526) is waiting for a Mac runner. - **The recorder:** Ollama now runs on another port, and a small pass-through (`.github/scripts/ollama_tap.py`) sits where everything expects Ollama. - For each model call it logs who made it and the settings sent: model, context size, threads, how long the model stays loaded. - It also logs Ollama's own…
- **Next action** (the librarian's reading at 2026-12-03 02:32): [in progress] Waiting for stage 2 run 47020459526 (stage=evening, commit 0cbb94d) to finish in the background. Done: the Ollama tap, its tests, the workflow change, and the commit. Next: read the run's tap report and brain timing lines, then send the numbers to the lead and the mac-brain session.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so it is not compiled yet.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens, which failed on the 40 mm Watch in run 46986745974 ('Tap to Talk cannot be tapped' at ScreensUITests.swift:22; expected 'Mic not allowed - type instead' at line 78). Suspected cause sent at L2036, not proven.
- [ ] T-046 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-049 [in progress] Stage 2 run 47020459526 (commit 0cbb94d, stage=evening) is queued for a Mac runner; background task bxo0f4nmj waits for it. When it ends: read the ollama_tap report and her brain's health lines (tier, persona_read, warming) from the run log, find the cause of the 60.8 s first reply, and send the lead and mac-brain session_01E2FzvnSsyJh381tYP6zveu the per-Talk numbers they asked for (prompt tokens read, read seconds, load seconds, keep_alive and num_ctx sent).
- [ ] T-037 [in progress] background task bn4pcc3gp (AmikaCore `swift test` and Bridge pytest -x, run after merging the lead's latest into claude/v15-design). Do not start a second copy. When both pass, push claude/v15-design (rule R-003), then tell the lead.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-039 Tell the lead: lead run 47005188688 (191720c) apple job fails the iOS build at AmikaPhone/Services/PhoneBrain.swift:106 ('rolePlayTurns' inaccessible), and apple-watch failed FirstRunUITests, ScreensUITests and StreamingUITests as well as DesignUITests.
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-040 Fix the duplicate R-007 id in memory/rules.md (two rules, both 'use the Opus model'), which the librarian flag at L1001 reported.
- [ ] T-048 T-021, T-022: read lead CI run 46984894746 (apple job) and fix what it finds, then dispatch IPA on the lead; read Intel run 46986686477 (one whole Talk through Bridge and brain). T-023, T-024, T-007, T-010, T-011, T-012, T-013, T-001 to T-006, T-008 are still open and not started in this session (see the notes for each).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `.github/scripts/ollama_tap.py`: new pass-through in front of Ollama for art-proof stage 2. It logs each model call's options and Ollama's own counts, never message text (0cbb94d, pushed).
- `.github/scripts/test_ollama_tap.py`: tests that answers pass through unchanged and no message text is logged; 26 passed together with test_evening.py (0cbb94d, pushed).
- `.github/workflows/art-proof.yml`: stage 2 runs Ollama on 11435 and the tap on 11434 before setup-mac.sh, and prints her tier and health lines (0cbb94d, pushed).
- `.github/scripts/evening.py`: adds pair-link and pair-refresh (a new pairing code every 90 s until the UI test writes /tmp/amika-evening/stop), and judge counts each Bridge event once (72e6e27, pushed).
- `.github/scripts/test_evening.py`: tests for the refresher and the judge's counting; 23 passed (72e6e27, pushed).
- `AmikaPhoneUITests/FirstEveningUITests.swift`: stops the refresher by writing the stop file and reads the newest pairing code; swiftc -parse ok on Linux (72e6e27, pushed).
- `docs/ALIVE.md`: the Proof on a simulator section records what run 47012074203 showed for stage 1 (50122cf, pushed).
- `memory/STATE.md`: duplicate heading and task lines removed and a done line restored in 06055dc; pushed in 2f26f81.
- `memory/decisions.md`: restored after a sync --allow-deletions run removed D-039..D-043; 41 entries again (pushed in 2f26f81).
- `.github/scripts/check_all.sh`: the lead's all-Linux-checks script, run unchanged; `check_all.sh quick` passed on 0cbb94d (scripts 175 passed, amika-brain 345 passed, 1 skipped).

## Done (recent)
- [x] 0cbb94d pushed to claude/v15-art-proof: ollama_tap.py writes down each Ollama call; art-proof stage 2 runs it; check_all.sh quick ALL PASSED.
- [x] Run 47019627721 (72e6e27) was cancelled and replaced by run 47020459526 on 0cbb94d (stage=evening), which carries the pairing-code fix.
- [x] 50122cf pushed: docs/ALIVE.md records what the stage 1 proof showed in run 47012074203.
- [x] 72e6e27 pushed: art-proof stage 2 keeps a fresh pairing code until the UI test takes one; the judge counts each Bridge event once; the log step shows refused tokens.
- [x] Stage 1 of run 47012074203 (06055dc) passed in full: iPhone 5 of 5, Watch 6 of 6; Delete All brought the drawn face back; with no pack, the art test failed as it should.
- [x] Stage 2 of run 47012074203 reached pairing and stopped: the code expired (5 minutes) before the UI test started, 7 minutes after it was read. Before that, warming was answered in 0.1 s and she was ready after 117 s; then the first reply took 60.8 s after she said ready.
- [x] Stage 1 results were sent to the lead (L1712). Watch fit: her whole face is on the first screen (72 pt tall, ending about 167 of 197 pt), so nothing goes to design.
- [x] 2f26f81 pushed to claude/v15-art-proof: merged the lead's bandit fix and check_all.sh. check_all.sh: scripts 170 passed; bandit and pip-audit clean; amika-brain 345 passed, 1 skipped; Bridge 2732 passed, 19 skipped. AmikaCore 1253 tests passed when run on its own (the 10-minute limit cut the full script).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033) now has her never deny it (built and pushed); the user confirms or changes that.
- T-003 Ask user: vision route V1 or V2 (D-06)?

## Key context
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Stage 2 timing guess, not checked: the Mac runner has about 7 GB, so her brain likely picks the 8 GB tier (learn=True, idle fact-finding, Kokoro and whisper loaded), which could unload the model between Talks. The tap's log is meant to show it.
- Ollama 0.40 counts cached prompt tokens in prompt_eval_count, so read times need the tap's or measure.py's split.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "[in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summar…" was dropped (self-check, L1553, L1554, L1729: "A background watcher (task brk4ebcj0) waits for it. Read it with ci_summary.py --run 47012074203.")
- 2026-12-03: "Lead: make `tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` pass on claude/epic-brown-wgr4lg. It asserts install_xcodegen.sh appears 2 times in ci.yml, but ci.yml now has 3, so the Bridge pytest run shows 1 failed until this i…" was dropped (self-check, L1276, L1300: "the test_ci_tooling failure was mine and is fixed on the lead (it checks per job now)")
- 2026-12-03: "[in progress] Read run 47010327710 (dispatched at 549b3ee with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task bdmvhxry2) waits for it. Read it with ci_summar…" became "[in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summar…" (self-check, L1387, L1390: "47010327710 549b3ee completed cancelled")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
