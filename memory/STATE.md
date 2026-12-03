---
title: State
type: state
through: "2026-12-03T03:42:57.227Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Stage 2 is running again as run 47029648006, waiting for a Mac runner; nothing on her brain is measured yet. **Why the last run stopped:** run 47020459526 failed to build the iPhone app because of one line in the stage 2 UI test, `FirstEveningUITests.swift:59`. The Mac's Swift 6 compiler refuses `.map(\.label)` on screen elements, and the parse-only check I can run here doesn't catch that. Nothing after the build ran, so it recorded no Ollama calls and no tier line. **What I changed (pushed as 0f208ac):** - That line now uses a closure, which the Mac compiler accepts. - A new test fails if…
- **Next action** (the librarian's reading at 2026-12-03 03:42): [in progress] Waiting for art-proof stage 2 run 47029648006 (head 0f208ac) to finish. The first-evening job is still queued and the art-proof job has completed. Once the background watcher reports the run done, read the first-evening log for the pairing result, the three Chat turns, the audio check, the per-Talk Ollama timings and her tier line, then send those to the lead and mac-brain.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head 3ababe6) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 [as of 2026-12-02] User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac keeps TALK_TIMEOUT_S=20 (set by e7b3a4b); on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on claude/v15-mac-brain, so it is not compiled yet.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-049 [in progress] Stage 2 run 47029648006 (0f208ac, stage=evening) is queued, waiting for a Mac runner; background task bm9fob8hb waits for it. When it completes, read the ollama_tap report, her brain's health lines (tier, persona_read, warming), the pairing, the three Chat turns and the audio step from the run log; find the cause of the 60.8 s first reply; send the lead and mac-brain session_01E2FzvnSsyJh381tYP6zveu the per-Talk numbers (prompt tokens read, read seconds, load seconds, keep_alive and num_ctx sent).
- [ ] T-037 [in progress] background task bn4pcc3gp (AmikaCore `swift test` and Bridge pytest -x, run after merging the lead's latest into claude/v15-design). Do not start a second copy. When both pass, push claude/v15-design (rule R-003), then tell the lead.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-039 Tell the lead: lead run 47005188688 (191720c) apple job fails the iOS build at AmikaPhone/Services/PhoneBrain.swift:106 ('rolePlayTurns' inaccessible), and apple-watch failed FirstRunUITests, ScreensUITests and StreamingUITests as well as DesignUITests.
- [ ] T-050 Push claude/v15-mac-setup-c, dispatch the setup-mac-intel workflow on that branch, and report the three Talks with their times (the 'one Talk through the Bridge' step), labelled as the Intel runner, not the user's Mac.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-040 Still open, not started in these sessions: T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art, one preview to the user), T-001 to T-013 (see the notes for each).
- [ ] T-038 T-038, T-039, T-021, T-022, T-040: read full CI run 47008121945 (WATCH-FACE, WATCH-SCROLL, WATCH-HIERARCHY lines and DesignUITests.testEveryWatchScreen) and report; tell the lead about apple-job failure in run 47005188688 (PhoneBrain.swift:106) and the apple-watch UI failures; then read lead run 46984894746 and Intel run 46986686477, fix, and dispatch IPA on the lead.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-048 T-021, T-022: read lead CI run 46984894746 (apple job) and fix what it finds, then dispatch IPA on the lead; read Intel run 46986686477 (one whole Talk through Bridge and brain). T-023, T-024, T-007, T-010, T-011, T-012, T-013, T-001 to T-006, T-008 are still open and not started in this session (see the notes for each).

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
- `AmikaPhoneUITests/FirstEveningUITests.swift`: line 59 now uses `.map { $0.label }` instead of the key path Swift 6 refused (0f208ac, pushed).
- `.github/scripts/test_art_proof.py`: new test test_ui_tests_use_no_key_paths_to_element_properties; scripts tests 179 passed (0f208ac, pushed).
- `memory/findings/mac.md`: the lead's notes merged with mine, both sides kept; my keep_alive finding is F-mac-11 and the 60.8 s finding is F-mac-12 (0f208ac).
- `memory/STATE.md`, `memory/decisions.md`, `memory/findings/ci.md`: merge conflicts union-resolved; duplicate task lines dropped; my six dropped decisions restored from HEAD (0f208ac).
- `.github/scripts/ollama_tap.py`: pass-through in front of Ollama for art-proof stage 2; logs each model call's options and Ollama's own counts, never message text (0cbb94d, pushed).
- `.github/scripts/test_ollama_tap.py`: tests that answers pass through unchanged and no message text is logged (0cbb94d, pushed).
- `.github/workflows/art-proof.yml`: stage 2 runs Ollama on 11435 and the tap on 11434 before setup-mac.sh, and prints her tier and health lines (0cbb94d, pushed).
- `.github/scripts/evening.py`: pair-link and pair-refresh; a new pairing code every 90 s until the UI test writes /tmp/amika-evening/stop (72e6e27, pushed).
- `.github/scripts/test_evening.py`: tests for the refresher and judge counting (72e6e27, pushed).
- `docs/ALIVE.md`: Proof on a simulator section records run 47012074203 stage 1 (50122cf, pushed).

## Done (recent)
- [x] 0f208ac pushed to claude/v15-art-proof: build fix for run 47020459526 (`.map(\.label)` changed to a closure), a guard test, and the lead's latest merged; check_all.sh passed on the merged tree (Bridge 2748 passed, 19 skipped; AmikaCore ALL PASSED), scripts tests 179 passed.
- [x] Run 47020459526 (0cbb94d) failed at the iPhone build (FirstEveningUITests.swift:59:66), so no Ollama calls or tier line were recorded.
- [x] Run 47029648006 dispatched at 0f208ac with stage=evening; queued.
- [x] Sent the lead the stage 2 build-fix report (L1975; delivered L1977). The per-Talk numbers are not sent yet.
- [x] Stage 2 of run 47012074203 reached pairing and stopped: the code expired (5 minutes) before the UI test started. Warming was answered in 0.1 s and she was ready after 117 s; then the first reply took 60.8 s after she said ready.
- [x] 0cbb94d pushed to claude/v15-art-proof: ollama_tap.py logs each Ollama call; art-proof stage 2 runs it; check_all.sh quick ALL PASSED.
- [x] Run 47019627721 (72e6e27) was cancelled and replaced by run 47020459526 on 0cbb94d (stage=evening), which carries the pairing-code fix.
- [x] 50122cf pushed: docs/ALIVE.md records what the stage 1 proof showed in run 47012074203.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033 in decisions.md) now has her never deny it, built and pushed; the user confirms or changes that.

## Key context
- Lead's question (answered from code, not measured): the Bridge changes keep_alive and num_ctx on her model only when MAC_TIER=b-lite, which setup-mac.sh writes on Intel only. The crisis guard uses a separate model, amika-guard, installed only by install.sh --guard, so the runner's evening does not touch her model. Mail sorting uses OLLAMA_MODEL (her model) with Ollama defaults and would force a…
- Still open, not started (see the notes): T-001 to T-013, T-023 (review and merge desktop, ci-guards, art-proof, seams, character, presence, motion), T-024 (private art; one preview to the user), T-040.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Run `bash .github/scripts/check_all.sh` before every push (F-ci-11).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4).
- Intel runner numbers (run 46958678644, not the user's Mac): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s, both word for word.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).

## Changed by the checks
- 2026-12-03: "[in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summar…" was dropped (self-check, L1553, L1554, L1729: "A background watcher (task brk4ebcj0) waits for it. Read it with ci_summary.py --run 47012074203.")
- 2026-12-03: "Lead: make `tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` pass on claude/epic-brown-wgr4lg. It asserts install_xcodegen.sh appears 2 times in ci.yml, but ci.yml now has 3, so the Bridge pytest run shows 1 failed until this i…" was dropped (self-check, L1276, L1300: "the test_ci_tooling failure was mine and is fixed on the lead (it checks per job now)")
- 2026-12-03: "[in progress] Read run 47010327710 (dispatched at 549b3ee with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task bdmvhxry2) waits for it. Read it with ci_summar…" became "[in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summar…" (self-check, L1387, L1390: "47010327710 549b3ee completed cancelled")
- Branch claude/v15-mac-setup-c was created at L40 from the current HEAD (2d4e4dff, the origin/claude/epic-brown-wgr4lg tip), not from origin/claude/v15-mac-setup (c55e95f); origin/claude/epic-brown-wgr4lg is at 2d4e4dff.
- Bridge tests: use the venv in amika-watch-bridge/. `.venv/bin/python -m pytest -q -p no:cacheprovider tests/test_setup_mac_sh.py` runs the setup-mac tests. Half-filled or stale venv: `uv pip install -q --python .venv/bin/python -r requirements.txt -r requirements-dev.txt`. System python3 has no fastapi.
- check_all.sh: `.github/scripts/check_all.sh` (quick skips the Bridge pytest and AmikaCore swift test). Run it before every push (F-ci-11).
