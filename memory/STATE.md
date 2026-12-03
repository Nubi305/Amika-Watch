---
title: State
type: state
through: "2026-12-03T01:42:26.179Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I merged the lead's latest changes, their bandit fix and the new `check_all.sh` script, and pushed them as 2f26f81. Run 47012074203, with both stages, is still waiting for Mac runners, so there are no new proof results yet. **Checks on the merged code:** `check_all.sh` passed every step it finished: - 170 script tests passed. - bandit and pip-audit are clean. - amika-brain: 345 tests passed. Bridge: 2732 tests passed. AmikaCore was still running when my 10-minute command limit stopped the script. I ran it on its own and all 1253 tests passed. For the script to run, the Bridge's `.venv`…
- **Next action** (the librarian's reading at 2026-12-03 01:42): [in progress] Waiting for art-proof run 47012074203 (stage=both, at 06055dc, merged with the lead's fixes as 2f26f81) to finish on the Mac runners. Done: the lead's bandit fix and check_all.sh are merged, the Linux checks pass, and the notes are restored and pushed. Remaining: read the stage 1 and stage 2 results from the background watcher (brk4ebcj0), report them to the lead, and send design the 41 mm face-position numbers if her mouth is still below the first screen.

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
- [ ] T-037 [in progress] background task bn4pcc3gp (AmikaCore `swift test` and Bridge pytest -x, run after merging the lead's latest into claude/v15-design). Do not start a second copy. When both pass, push claude/v15-design (rule R-003), then tell the lead.
- [ ] T-039 Tell the lead: lead run 47005188688 (191720c) apple job fails the iOS build at AmikaPhone/Services/PhoneBrain.swift:106 ('rolePlayTurns' inaccessible), and apple-watch failed FirstRunUITests, ScreensUITests and StreamingUITests as well as DesignUITests.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-047 [in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summary.py --run 47012074203. Stage 2 needs her warming reply ('I'm still waking up', error 'warming') and mind_state 'ready' from GET http://127.0.0.1:5202/api/evo/health before the first Chat message. Stage 1 must now pass the Watch mouth test (drags start on the time, not her face) and the iPhone Delete All test (tab bar reopened by Tabs.open).
- [ ] T-040 Fix the duplicate R-007 id in memory/rules.md (two rules, both 'use the Opus model'), which the librarian flag at L1001 reported.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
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
- `memory/decisions.md`: restored from the previous commit after a `sync --allow-deletions` run had removed D-039..D-043; 41 entries again, including the lead's D-041. Committed and pushed in 2f26f81.
- `memory/STATE.md`: duplicate '## Open questions' heading and duplicate question merged; the four duplicated task lines (T-042..T-045) removed; 32 lines restored in 06055dc. Pushed in 2f26f81.
- `memory/.records.jsonl`: changed by the librarian sync; committed with the notes in 2f26f81.
- `amika-watch-bridge/.venv`: not tracked by git; filled with pip from the scratchpad venv's frozen package list so `.github/scripts/check_all.sh` could collect the Bridge tests.
- `.github/scripts/check_all.sh`: the lead's all-Linux-checks script, run unchanged on 2f26f81; passed the steps it finished.
- `AmikaPhoneUITests/ArtProofUITests.swift`, `AmikaPhoneUITests/FirstEveningUITests.swift`, `AmikaWatchUITests/ArtProofUITests.swift`, `.github/scripts/test_art_proof.py`, `.github/workflows/art-proof.yml`, `.github/scripts/evening.py`: from earlier commits 549b3ee and 90c3679, now on claude/v15-art-proof behind the lead's merges.
- `AmikaWatchUITests/DesignUITests.swift`: Settings scroll fix committed locally and merged; not pushed on its own. The lead's face-fit (bd15eb6d) is merged in the art-proof branch.

## Done (recent)
- [x] 2f26f81 pushed to claude/v15-art-proof: merged the lead's bandit fix and check_all.sh. check_all.sh: scripts 170 passed; bandit and pip-audit clean; amika-brain 345 passed, 1 skipped; Bridge 2732 passed, 19 skipped. AmikaCore 1253 tests passed when run on its own (the 10-minute limit cut the full script).
- [x] Run 47010327710 (549b3ee, stage=both) stopped at the iPhone build: `'rolePlayTurns' is inaccessible due to 'internal' protection level` at PhoneBrain.swift:109. The lead fixed it in 76682f6. The run was cancelled and 47012074203 was dispatched at 06055dc with stage=both.
- [x] 55d5eec pushed: merged the lead's latest. The bandit gate then failed on the lead's bridge/ollama_options.py (B404, B603). The lead fixed it (nosec and docs/SECURITY.md).
- [x] 06055dc pushed: put back 32 STATE.md lines that the merge had dropped.
- [x] Bridge test_ci_tooling count fixed in 7897cfec (install_xcodegen.sh count 2 to 3); the lead's own fix (76682f6, CI tooling test counts per job) is now merged, so T-041 is closed.
- [x] Swift tests after the merges: 1253 tests in 196 suites passed (L1508).
- [x] Earlier: c0184213 and 3d74b75 (claude/v15-phone-brain) pushed with the lead's merges; amika-brain 329 passed, 1 skipped at 3d74b75.
- [x] Full AmikaCore `swift test` before the lead merge: 1239 tests in 192 suites passed (L2189).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 (D-033) now has her never deny it (built and pushed); the user confirms or changes that.
- T-003 Ask user: vision route V1 or V2 (D-06)?

## Key context
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b (also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Background outputs: /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/bn4pcc3gp.output (swift + pytest), b50wr9r6d (CI 47008121945 watcher), bg9a7smck (phone-brain CI).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.

## Changed by the checks
- 2026-12-03: "Lead: make `tests/test_ci_tooling.py::test_no_unpinned_xcodegen_install` pass on claude/epic-brown-wgr4lg. It asserts install_xcodegen.sh appears 2 times in ci.yml, but ci.yml now has 3, so the Bridge pytest run shows 1 failed until this i…" was dropped (self-check, L1276, L1300: "the test_ci_tooling failure was mine and is fixed on the lead (it checks per job now)")
- 2026-12-03: "[in progress] Read run 47010327710 (dispatched at 549b3ee with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task bdmvhxry2) waits for it. Read it with ci_summar…" became "[in progress] Read run 47012074203 (dispatched at 06055dc with stage=both: stage 1 art proof and stage 2 her first evening run in parallel on two macos-15 runners). A background watcher (task brk4ebcj0) waits for it. Read it with ci_summar…" (self-check, L1387, L1390: "47010327710 549b3ee completed cancelled")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
