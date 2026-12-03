---
title: State
type: state
through: "2026-12-03T01:59:09.255Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The Swift tests pass after merging the lead (1,248). pytest is running, and I'll push once it passes.
- **Next action** (the librarian's reading at 2026-12-03 01:59): [in progress] Waiting on background pytest run (job b0iet9zgl) for `.github/scripts` and the `amika-watch-bridge` tests, after the Swift suite passed (1,248) on the merged branch; once both pass, push `claude/v15-design` with the merge and the Watch Home face-sizing and crown-scroll commits.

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
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).
- [ ] T-041 Lead: run the macOS job on claude/v15-design (f0c90170 or later); the Watch face and Settings scroll fixes are not compiled yet, and the lead's queued run 47009983251 (4f82c48c) does not include f0c90170.

## Next
- [ ] T-037 [in progress] Background task b0iet9zgl: `.github/scripts` pytest and the Bridge suite (`tests/` in amika-watch-bridge/) after merging the lead's 51782b47 into claude/v15-design. Do not start a second copy. When both pass, push claude/v15-design (rule R-003), then tell the lead.
- [ ] T-038 Report to the lead the read of CI run 47008121945 (workflow_dispatch on af0b2bb0): DesignUITests.testEveryWatchScreen passed on 40 mm and Ultra; FirstRunUITests.testFirstRunThenDemoMode failed ('demoModeRow is not reachable'); ScreensUITests.testWatchScreens failed ('Tap to Talk cannot be tapped'); apple iOS build failed at PhoneBrain.swift:109:45 ('rolePlayTurns' inaccessible); wc-pair…
- [ ] T-039 Tell the lead: lead run 47005188688 (191720c) apple job fails the iOS build at AmikaPhone/Services/PhoneBrain.swift:106 ('rolePlayTurns' inaccessible), and apple-watch failed FirstRunUITests, ScreensUITests and StreamingUITests as well as DesignUITests. Run 47008121945 repeats the iOS build error at :109.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.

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
- `AmikaWatch/Views/WatchViews.swift`: Home's visible height now comes from the scroll view's frame less its safe area, not the container geometry (which came out too small); committed locally in a merge over the lead's 51782b47, not pushed.
- `AmikaWatchUITests/FirstRunUITests.swift`: `tap()` scrolls Home with the Digital Crown first and swipes only as fallback, because the demo-mode row sits under her face; local commit, not pushed.
- `AmikaWatchUITests/DesignUITests.swift`: Settings is reached with `rotateDigitalCrown` instead of swipes; the earlier Settings scroll fix is pushed as 3d6403fb (in origin f0c90170), the crown change is local only.
- `AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift`: the lead's test `aDeniedMicNeverListens` merged in; `swift test` passed 1248 tests after the merge.
- `AmikaWatchUITests/ScreensUITests.swift`: the lead changed the tap helper (press-then-drag fallback); T-035's fix is still to do here.
- `memory/.records.jsonl`: notes committed with `Notes [skip ci]` (81dce7dc, f0c90170), pushed.
- `.github/workflows/ci.yml`: the log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines.
- `amika-watch-bridge/tests/test_ci_tooling.py`: install_xcodegen.sh count changed from 2 to 3; pushed as 7897cfec.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift` and `DesignTokens.swift`: Home face fit (fittedAvatarSize, 12 pt stage) and watchHomeTime 28 pt; pushed in 7897cfec.
- `docs/DESIGN.md`: section 3 says the time is one 28 pt line beside the date and her whole face is on Home's first screen from 40 mm to Ultra.
- `amika-brain/amika_brain/ollama.py`: keep_warm starts with the brain, retries until Ollama answers, reads the persona, re-warms after an Ollama restart; loaded() checks GET /api/ps (e22191b).
- `.github/workflows/amika-brain.yml`: Ubuntu job for amika-brain tests and honesty-swift; last run 46987813464 on 991b55b: success.

## Done (recent)
- [x] Settings scroll fix pushed as 3d6403fb (in origin f0c90170); the lead was sent the commit and cause (L2438) and merged it.
- [x] Swift AmikaCore: 1245 tests passed on f0c90170 (L2405); 1248 tests passed after merging the lead's 51782b47 (L2538).
- [x] Read CI run 47008121945 (L2471-L2483): Watch design test passed on both sizes; FirstRun, Screens, and iOS build failed (see T-038).
- [x] T-036 Home face fix pushed as 7897cfec; the lead merged it as 53eb4f0d; regular CI run 47007130930 on 7897cfec passed.
- [x] Bridge pytest (bw0wjvdxw) earlier: 2718 passed, 1 failed (test_no_unpinned_xcodegen_install); fixed in 7897cfec. Later bridge run: 2719 passed, 19 skipped (L2438).
- [x] Swift tests after the first lead merge: 1243 tests in 193 suites passed.
- [x] Read lead run 47005188688 (191720c): the bridge failure is the one fixed; apple-watch DesignUITests.testEveryWatchScreen missing the 'Amika at :00' row on the 40 mm.
- [x] Settings scroll fix in DesignUITests committed locally and the lead merged again; not pushed. Pending background tests before push.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-033 (D-065) now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branches: claude/v15-design is pushed at f0c90170 (in sync at L2436 and L2456). Local HEAD is a merge of origin/claude/epic-brown-wgr4lg at 51782b47 over the local commit 'Watch Home: size her face...'; not pushed.
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
- Branches: claude/v15-design pushed at f0c90170 (in sync at L2456); local HEAD is a merge of origin/claude/epic-brown-wgr4lg at 51782b47 over the local commit 'Watch Home: size her face...'; not pushed. Lead branch claude/epic-brown-wgr4lg at 51782b47 (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b (also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 completed with failure: DesignUITests.testEveryWatchScreen passed on 40 mm and Ultra; FirstRunUITests.testFirstRunThenDemoMode and ScreensUITests.testWatchScreens failed; apple iOS build failed at PhoneBrain.swift:109.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.

## Changed by the checks
- 2026-12-03: "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" became "Branches: claude/v15-design pushed at f0c90170 (in sync at L2456); local HEAD is a merge of origin/claude/epic-brown-wgr4lg at 51782b47 over the local commit 'Watch Home: size her face...'; not pushed. Lead branch claude/epic-brown-wgr4lg …" (self-check, L2522, L2456: "51782b47 check_all.sh stops at once, with the install command, when the Bridge venv is half filled [skip ci]")
- 2026-12-03: "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs)." became "CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 completed with failure: DesignUITests.testEveryWatchScreen passed on 40 mm and Ultra; FirstRunUITests.testFirstRunThenDemoMode …" (self-check, L2471: "run 47008121945 on claude/v15-design @ af0b2bb: completed failure")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
