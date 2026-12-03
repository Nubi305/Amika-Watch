---
title: State
type: state
through: "2026-12-03T00:45:14.046Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: While that builds, the Watch Home layout itself: (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-03 00:45): [in progress] Watch Home layout edit: the `watchHomeTime` token was added to AmikaCore/Sources/AmikaCore/DesignTokens.swift, and the grep confirmed `HoldTraceView(model: model)` at line 61 and `.modifier(HomeRoutes(model: model))` at line 80 of AmikaWatch/Views/WatchViews.swift. Next, check the background build (ID braqykxov, output at /tmp/claude-0/-home-user-Amika-Watch/a6386375-20a4-5551-9b55-66f9f7e58a76/tasks/braqykxov.output) before starting another build, then verify the Home layout change.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead: merge claude/v15-mac-brain (head e22191b) and give amika-brain's decision a number that does not collide: it was saved as D-023, which E25 (setup-mac) already uses.
- [ ] T-026 User: on the Mac, run `python -m amika_brain --check` in amika-brain/ and `python -m amika_brain.measure --models gemma3:4b`; nothing on the user's Mac is measured yet, and the README's Measured section waits on it.
- [ ] T-030 Lead: decide whether an Intel Mac sets TALK_TIMEOUT_S=20; on the Intel runner gemma3:4b turns took 7.7 to 11.6 s against the Bridge's 10 s limit.
- [ ] T-031 Lead: run the Swift honesty hook in AmikaPhone/Services/LiteAmika.swift on macOS; the macOS swift test job is skipped on the mac-brain branch, so the iPhone hook is not compiled yet.
- [ ] T-032 Lead: review claude/v15-phone-brain at 3d74b75 once its macOS CI run passes; the iPhone-mind code is first compiled there.
- [ ] T-035 watch-screens session: fix ScreensUITests.testWatchScreens, which failed on the 40 mm Watch in run 46986745974 ('Tap to Talk cannot be tapped' at ScreensUITests.swift:22; expected 'Mic not allowed - type instead' at line 78). Suspected cause sent at L2036, not proven.

## Next
- [ ] T-036 [in progress] Lead's request (smallest Watch): her whole face on Home's first screen on every Watch size, 40 mm to Ultra, with the time still readable. Edits made on claude/v15-design: WatchScreens.swift stage padding constant (head-turn room about 2 degrees); DesignTokens.swift and WatchViews.swift via a Python script at L2111 (result not shown; grep at L2115 shows HoldTraceView at WatchViews.swift:61 and the HomeRoutes modifier at :80). Next: confirm the script applied, run `swift test --filter "herWholeFace|homeButtons"` from AmikaCore/ (not run yet), add a UI test in…
- [ ] T-033 [in progress] Read CI run 47003050075 and the other runs on 3d74b75 (background task bg9a7smck): `python3 .github/scripts/ci_summary.py --branch claude/v15-phone-brain`. Then report to the lead; the macOS job is the first place the app code compiles.
- [ ] T-034 Before that report: read every removed line of `git diff origin/claude/epic-brown-wgr4lg` over the app and bridge dirs (F-voice-02). The merge diff at L877 listed removed lines such as `from . import honesty`; none were read yet.
- [ ] T-027 [in progress] Intel run 46977029603 (dispatched by hand on 3e51690 with models gemma3:4b, gemma3:1b, llama3.2:3b and threads 6,4) was in its Measure step at the last check. When it ends: read the honesty check, the persona read at start and the thread rows, put them in amika-brain/README.md under Measured, and send the lead one report. It predates e22191b, so the keep-warm retry is not tested on the runner.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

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
- `AmikaCore/Sources/AmikaCore/WatchScreens.swift`: stage padding constant added to WatchHomeLayout (room for the glow and the motion head turn); not tested or pushed (T-036).
- `AmikaCore/Sources/AmikaCore/DesignTokens.swift`: Python edit at L2111 adds `watchHomeTime` (28 pt) beside the existing `watchTime` (48 pt) token; result not shown, not yet tested (T-036). (checked 2026-12-03: `AmikaCore/Sources/AmikaCore/DesignTokens.swift` exists on disk)
- `AmikaWatch/Views/WatchViews.swift`: AmikaHomeView stage edit at L2111 (result not shown); HoldTraceView at line 61, HomeRoutes modifier at line 80 (T-036).
- `AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift`: being extended with a whole-face test for Home; not yet run (T-036). (checked 2026-12-03: `AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift` exists on disk)
- `amika-brain/amika_brain/ollama.py`: keep_warm starts with the brain, retries until Ollama answers, reads the persona, re-warms after an Ollama restart; loaded() checks GET /api/ps (e22191b).
- `AmikaWatchUITests/DesignUITests.swift`: pushed as c0184213 on claude/v15-design; Home swipes only when the bottom row is off screen; Settings scroll alternates drags; on failure saves a screenshot and prints WATCH-HIERARCHY.
- `.github/workflows/amika-brain.yml`: Ubuntu job for amika-brain tests and honesty-swift; last run 46987813464 on 991b55b: success.

## Done (recent)
- [x] a4fbd4fd: merged the lead's 15685acc into claude/v15-design (notes conflicts taken from the lead); base for the Home face fix (T-036).
- [x] c0184213: Watch design test fix pushed to claude/v15-design after merging the lead's 53 commits. Before pushing: AmikaCore swift test 1190 tests in 181 suites passed; Bridge pytest 2687 passed, 19 skipped.
- [x] Phone-brain: pushed claude/v15-phone-brain at 3d74b75, merged the lead (5b9e5fa, which includes ecf0b95 and D-71). After the merge: AmikaCore 1238 tests in 192 suites pass; bridge 2719 passed, 19 skipped; amika-brain 329 passed, 1 skipped; CI scripts 123 passed; bandit exit 0; check_guards and lint scripts exit 0. The Swift app files only parse (swiftc -parse); they are not compiled.
- [x] e22191b: persona read at start and keep-warm retry pushed; Genie voice (D-63) as e5c9947; Intel voice order (D-69) after that.
- [x] 4bf4735: BrainChoice.swift; full AmikaCore `swift test` passed on Swift 6.2.4 Linux: 1234 tests in 191 suites (L576).
- [x] Sent the ci-guards analysis of run 46986745974 to the lead and the watch-screens session (L2036, L2037): DesignUITests failed only on the Ultra step; ScreensUITests failed on 40 mm.
- [x] Manual run 46989201133 cancelled at the lead's request; no new manual run started.
- [x] 871005d: WatchResilience self fix (run 46980141769 failed on it). 06d979d: AmikaFace mouth CGFloat fix. Design system pushed to claude/v15-design (contrast-tested tokens for 7 themes).

## Open questions
- Should Amika, asked sincerely whether she is an AI, admit it? D-65 now has her never deny it (built and pushed); the user confirms or changes that.

## Key context
- Branches: claude/v15-phone-brain at 3d74b75; claude/v15-mac-brain at e22191b; lead is claude/epic-brown-wgr4lg at 15685acc; claude/v15-design at a4fbd4fd (plus any uncommitted T-036 edits).
- Swift on this Linux PC: 6.2.4 toolchain unpacked in the session scratchpad (swift/tc/usr/bin). Run `swift test` from AmikaCore/ with that bin on PATH; last full run 1238 tests in 192 suites passed.
- Bridge tests from amika-watch-bridge/: `python -m pytest tests/ -q -p no:cacheprovider --cov=bridge --cov=main --cov-fail-under=80` (80% gate; 95.64% before the merge). Bandit: `bandit -q -r bridge main.py -b bandit-baseline.json`.
- Repo-root test command: `amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests .github/scripts -q`.
- The user's Mac: 15-inch 2019 MacBook Pro, Intel 6-core i7, 16 GB, macOS Sequoia 15.4, Xcode 26.3 at most. The user's iPhone 17 Pro Max runs iOS 27.2.1 (24B156).
- Commands: `python -m amika_brain` (start), `python -m amika_brain --check`, `python -m amika_brain.measure --models gemma3:4b`. Tests: `cd .. && amika-watch-bridge/.venv/bin/python -m pytest amika-brain/tests -q -p no:cacheprovider`.
- Intel runner (GitHub macos-15-intel), not the user's Mac: Intel Core i7-8700B 3.2 GHz, 4 logical CPUs, 14 GB, macOS 15.7.9, Python 3.12.10, Ollama 0.40.19 official build, all models on CPU. The user's Mac is a 6-core i7 with 16 GB.
- Bridge turn limit is 10 s; TALK_TIMEOUT_S=20 is recommended for Intel (not applied).
- Honesty rule is English only. Lite hook: AmikaPhone/Services/LiteAmika.swift in reply(to:).
- Superseded run 46974643213 was cancelled by the 3e51690 dispatch. CI 46986692996 and amika-brain 46987813464 are the current green runs.
- Data: `AMIKA_BRAIN_HOME` defaults to `~/Library/Application Support/AmikaBrain`; speech models cache in `~/.cache/huggingface`.
- Intel numbers (run 46958678644): gemma3:4b load 16.6 s, first turn 112.4 s (1819 prompt tokens), later turns 7.7 to 11.6 s; qwen3:4b wrote its reasoning as the reply; qwen3:8b first turn 191.2 s, later 32 to 40 s. Ears: base.en 0.77 s vs small.en 2.46 s on the test clip, both word for word.
