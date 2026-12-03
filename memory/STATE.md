---
title: State
type: state
through: "2026-12-03T01:41:16.978Z"
newest: 2026-12-03
---
# State

> About 4,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: I pushed the change the lead asked for (commit 6ebba4c): scrolling Home with a finger that starts on Amika's face no longer opens the mic. It hasn't run on macOS yet. **What changed:** - **Scrolling is silent.** Hold-to-talk now waits until the finger has stayed still for 150 ms before it starts. A finger that moves more than 24 points before then does nothing: no mic, no "Listening...", no haptic. - **A held finger still talks.** The press starts at 150 ms. A small timer triggers it, because a finger held still sends no movement events. - **A quick tap behaves as before.** Lifting before…
- **Next action** (the librarian's reading at 2026-12-03 01:41): [in progress] Waiting on background job blwwgaisv, which waits for push run of 6ebba4c to finish, dispatches the macOS run on claude/v15-watch-screens, and extracts apple-watch results and screenshots; then read its output file and send the lead the run id, apple-watch result and screenshot findings.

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
- [ ] T-035 watch-screens session: the ScreensUITests.testWatchScreens fix is pushed (78b8fd5, carried in claude/v15-watch-screens 6ebba4c) but has not yet run on macOS CI. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable).

## Next
- [ ] T-038 Read full CI run 47008121945 (workflow_dispatch on af0b2bb0, watcher b50wr9r6d): WATCH-FACE, WATCH-SCROLL and WATCH-HIERARCHY lines for 40 mm and Ultra, and the DesignUITests.testEveryWatchScreen result. Report to the lead (R-003).
- [ ] T-039 Tell the lead: lead run 47005188688 (191720c) apple job fails the iOS build at AmikaPhone/Services/PhoneBrain.swift:106 ('rolePlayTurns' inaccessible), and apple-watch failed FirstRunUITests, ScreensUITests, StreamingUITests as well as DesignUITests.
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-040 T-021, T-022: read lead CI run 46984894746 (apple job) and fix what it finds, then dispatch IPA on the lead; read Intel run 46986686477 (one whole Talk through Bridge and brain). T-023, T-024, T-007, T-010, T-011, T-012, T-013, T-001 to T-006, T-008 are still open and not started in this session (see the notes for each).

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
- `AmikaWatch/Interaction/HoldToTalk.swift`: the hold area starts the press from a 150 ms timer through HoldTouch and reports each touch's outcome to UI tests with uiTestRecordTouch (6ebba4c).
- `AmikaCore/Sources/AmikaCore/TalkModes.swift`: HoldTouch waits HoldTouch.pressDelay (0.15 s) before pressDown; a move past scrollSlop (24 pt) before that gives no input; ended(at:) returns [TalkInput]; 1 ms slack for rounding (6ebba4c).
- `AmikaCore/Tests/AmikaCoreTests/TalkModesTests.swift`: b1_aCancelledGestureEndsTheTouchLikeARelease and press-delay cases: scroll silent, still hold starts after the delay, quick tap unchanged (6ebba4c).
- `AmikaCore/Tests/AmikaCoreTests/AppFacingAPITests.swift` and `AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift`: callers updated for the delayed HoldTouch (6ebba4c).
- `AmikaWatch/ViewModels/WatchViewModel.swift`: uiTestRecordTouch records what the hold area made of the last touch for UI tests (6ebba4c).
- `AmikaWatchUITests/ScreensUITests.swift`: checks that a scroll from her face is silent through the hold trace, and prints the simulator drag's timing; fails if a scroll started the mic (6ebba4c). Earlier: the scroll-from-face check and the mic-denial fix (78b8fd5, carried in 371972e).
- `AmikaWatchUITests/DesignUITests.swift`: scrollUntilHittable tries plain swipes first, with leading-edge press-then-drags only as a fallback; the Settings text list drops 'Voice' and 'iPhone' (merged, pushed in 7897cfec or after).
- `.github/workflows/ci.yml`: the log greps keep WATCH-HIERARCHY, WATCH-SCROLL and WATCH-FACE lines.
- `amika-watch-bridge/tests/test_ci_tooling.py`: install_xcodegen.sh count is 3 (iPhone and Watch jobs split in 191720ca). Pushed as 7897cfec.
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift` and AmikaCore/Sources/AmikaCore/DesignTokens.swift (unverified): Home face fit (fittedAvatarSize, 12 pt stage) and watchHomeTime 28 pt. Pushed in 7897cfec.
- `docs/DESIGN.md`: section 3 says the time is one 28 pt line beside the date and her whole face is on Home's first screen from 40 mm to Ultra.
- `amika-brain/amika_brain/ollama.py`: keep_warm starts with the brain, retries until Ollama answers, reads the persona, re-warms after an Ollama restart; loaded() checks GET /api/ps (e22191b).
- `memory/` files: the lead's notes merged in; the lead's version of each conflict was taken.

## Done (recent)
- [x] 6ebba4c pushed on claude/v15-watch-screens: a finger that starts on her face and scrolls is silent (HoldTouch press after 150 ms). Lead 3b9e3e0 merged first. `.github/scripts/check_all.sh` ALL PASSED: scripts 136 passed, amika-brain 345 passed 1 skipped, Bridge 2732 passed 19 skipped, AmikaCore passed (1248 tests). Not yet run on macOS. (checked 2026-12-03: `.github/scripts/check_all.sh` exists…
- [x] 371972e pushed (merge of lead 4f82c48, incl. 53eb4f0d) with 78b8fd5: the hold gesture runs alongside Home's scroll, and the fake mic denial lasts the whole UI test run. Push runs 47011226240 and 47011226287 on 371972e: success.
- [x] 2d05552: merge of lead 3b9e3e0 into claude/v15-watch-screens.
- [x] 6ebba4c (claude/v15-watch-screens): hold-to-talk presses only after 150 ms still (AmikaCore HoldTouch.pressDelay), so a scroll from her face gives no input; lead 3b9e3e0 merged first as 2d05552; check_all.sh ALL PASSED. macOS dispatch pending (watcher blwwgaisv).
- [x] Cancelled queued dispatch 47012276764 (code of 371972e) so the next macOS run covers 6ebba4c.
- [x] 371972e: pushed the merge of lead 4f82c48 (AmikaCore 1246 passed; Bridge 2719 passed, 19 skipped); push runs 47011226240/47011226287 passed.
- [x] 8d3adda: merged the lead origin/claude/epic-brown-wgr4lg at 4f82c48 into claude/v15-watch-screens (25 files changed); the merge's memory/ conflicts took the lead's side.
- [x] 3a17570: committed and pushed the librarian's notes file to claude/v15-watch-screens; CI ignores memory/, so no run started.

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-065 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branches: claude/v15-watch-screens at 6ebba4c (pushed, this session's branch; lead branch claude/epic-brown-wgr4lg merged through 3b9e3e0). claude/v15-design pushed at af0b2bb0. claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b.
- Linux checks before any push: `.github/scripts/check_all.sh` (every Linux check CI runs; `quick` skips the Bridge pytest and AmikaCore swift test). Run it before pushing (R-003).
- Bridge tests: the system python3 has no fastapi (`ModuleNotFoundError: No module named 'fastapi'`); use the venv: `.venv/bin/python -m pytest tests/ -q -p no:cacheprovider` from amika-watch-bridge/. The 80% coverage gate is in .github/workflows/ci.yml:72.
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b (also T-036)
- CI on claude/v15-design: push run 47007130930 (7897cfec) success; workflow_dispatch run 47008121945 on af0b2bb0 queued (full run with the Mac jobs).
- Swift on this Linux PC: `/opt/swift/usr/bin/swift test --package-path AmikaCore` (6.2.4 toolchain). Full run passed 1239 tests in 192 suites before the lead merge; post-merge run is task buh0wmwkl.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.

## Changed by the checks
- 2026-12-03: "watch-screens session: fix ScreensUITests.testWatchScreens. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188688 (audit: 'Listening...' label on talkStateLabel is not human-readable)." became "watch-screens session: the ScreensUITests.testWatchScreens fix is pushed (78b8fd5, carried in claude/v15-watch-screens 6ebba4c) but has not yet run on macOS CI. It failed on the 40 mm Watch in run 46986745974 and again in lead run 47005188…" (self-check, L1036, L1155: "The fix for the `ScreensUITests.testWatchScreens` failures has not run on macOS yet, so I don't yet know whether it works.")
- 2026-12-03: "Branches: claude/v15-design pushed at 7897cfec; local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (includes 7897cfec, per the lead). claude/v…" became "Branches: claude/v15-design pushed at af0b2bb0 (the notes commit on top of 7897cfec); local HEAD is a merge of origin/claude/epic-brown-wgr4lg with the Settings scroll fix, not pushed. Lead branch claude/epic-brown-wgr4lg at 53eb4f0d (incl…" (self-check, L2308, L2322: "it's on the notes commit af0b2bb0, which has the same code")
