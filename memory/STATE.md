---
title: State
type: state
through: "2026-12-02T23:38:02.528Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lead's two follow-ups are done and pushed as 8305fff. The macOS run that will show whether the two reply tests pass is still going (run 46996286665, started by hand). **Reply flows now run instead of skipping** - **iPhone:** no new test hook was needed. Under `-AmikaUITest` there's no Bridge key, so the app is in Demo Mode and already shows the mock digest. `DigestReplyUITests` now: - opens Sarah Lee's made-up thread and types a reply; - checks that Send asks for a confirmation and that Cancel sends nothing; - presses Send Reply and expects "Demo Mode - nothing was sent". - **Bug the…
- **Next action** (the librarian's reading at 2026-12-02 23:38): [in progress] Waiting for the background poll (task b9ynpam6s) on the `apple` job of macOS CI run 46996286665, dispatched on `claude/v15-ci-guards` at 8305fff. Done: both reply UI tests, the Watch `onError` logging, and the guard extension are pushed. Remaining: read the job result from the task output file, then report the outcome of the two reply tests to the lead.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lead (claude/epic-brown-wgr4lg): fix AmikaPhoneUITests/OnboardingUITests.swift (compile error on Xcode 26.3 at line 69) and the three failing Watch UI tests (FirstRun, Screens, Watch DesignUITests). Until then the iPhone build does not run on CI, so DigestReplyUITests (the iPhone reply flow) cannot run either.

## Next
- [ ] T-026 [in progress] Read the apple job of run 46996286665 (workflow_dispatch on 8305fff; background wait task b9ynpam6s). Check DigestReplyUITests and WatchReplyUITests. If either fails, fix on claude/v15-ci-guards with a passing AmikaCore test where possible, then report to the lead.
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 Review and merge: desktop (after its UI run and art pack on Mac), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 [as of 2026-12-02] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-02] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-004 [as of 2026-12-02] User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 [as of 2026-12-02] M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 [as of 2026-12-02] M3: WidgetKit complication (4 families) + hourly local notifications + spoken time
- [ ] T-008 [as of 2026-12-02] Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-010 [as of 2026-12-02] Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 [as of 2026-12-02] Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)
- [ ] T-012 [as of 2026-12-02] Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-007 [as of 2026-12-02] After the usage reset (Dec 5 01:00 UTC): re-review story (3144dae) and lite (3133679) whose reviewers died; alive pushes 96c9aa5+26e582f; perf (skip clock + D-47), voice (3 blocking), context, alive-art, watch-interaction, crisis, studio, bridge-ops, ci-guards report; heart B5 follow-up; talkloop name-memory failure on the lead
- [ ] T-013 [as of 2026-12-02] Then start phone-wiring, onboarding, watch-screens, resilience (briefs bffccd5) and streaming

## Files
- `AmikaPhoneUITests/DigestReplyUITests.swift`: rewritten, no skip. Runs Digest -> Sarah Lee's thread -> Send asks for confirmation -> Cancel sends nothing -> Send Reply on a Demo thread expects "Demo Mode - nothing was sent".
- `AmikaWatchUITests/WatchReplyUITests.swift`: rewritten, no skip. Uses -AmikaSeedDigest; taps suggested reply, Send, Yes; expects "Queued - will send when iPhone connects". testThreadOpenAndSend is @MainActor.
- `AmikaWatch/ViewModels/WatchViewModel.swift`: DEBUG-only -AmikaSeedDigest seed; the five connectivity.send calls now pass onError: AmikaLog.sendFailed(...) instead of an empty closure.
- `AmikaCore/Sources/AmikaCore/PhoneWiring.swift`: new ReplyOutcome.demo(item) rule, so a Demo thread never reaches the Bridge.
- `AmikaPhone/Models/PhoneWiring.swift`: sendReply returns ReplyOutcome.demo first (one line; phone-wiring owns this file).
- `AmikaCore/Tests/AmikaCoreTests/PhoneWiringTests.swift`: 2 tests for the Demo reply rule.
- `.github/scripts/check_guards.py`: wc_send_has_error_handler also fails an empty onError on the Watch's connectivity.send.
- `.github/scripts/test_check_guards.py`: 3 new tests planting an empty onError on the Watch send.
- `docs/TESTING.md`: updated for the reply flows and the -AmikaSeedDigest seed.
- Commit 8305fff on claude/v15-ci-guards: merge of the lead plus the seams work; pushed; run 46996286665 queued.

## Done (recent)
- [x] T-027 ci-guards: the five Watch connectivity.send calls log errors via AmikaLog.sendFailed; the guard fails an empty onError on the Watch send; pushed in 8305fff. Its macOS result is pending under T-026.
- [x] Seams reply flows built (iPhone Demo reply, Watch queued reply) and the lead merged into claude/v15-ci-guards at 8305fff (6 files). Local: 125 script tests, 1192 Swift tests, 2687 bridge tests (19 skipped) pass; all 9 guards clean.
- [x] ci-guards e02e01a merged by the lead at bbed412.
- [x] CI coverage: AmikaCore line coverage 93.8% (12,506 of 13,326 lines) in run 46986651680 (bf640f8), gate 60%. Earlier local run 95.2%.
- [x] Watch UI tests passed on macOS in run 46986745974: AccessibilityOrderUITests testVoiceOverOrderOnHome and testHomeAtTheLargestTextSize; TalkStopUITests testTalkStopThenHome.
- [x] Plist lint clean on the lead at 95bb061; the 9 guards tripped there on the Desk Mode placeholder and NWPathMonitor, and pass on ci-guards after the D-027 guard narrowing.
- [x] The apple job on run 46950442792 (commit a9a4ae8) waited 74 minutes on macos-26 and was cancelled; the lead moved apple to macos-15 (D-61).
- [x] T-003 (vision route V1 or V2) is answered by D-004: the user chose 'Try both'. Dropped from the open list.

## Open questions
- (none)

## Key context
- Branch claude/v15-ci-guards: head 8305fff (lead merged in). Last code commit before it: e02e01a. Lead branch: claude/epic-brown-wgr4lg.
- Branches: claude/v15-ci-guards (last code commit e02e01a; the lead at 95bb061 is merged in; the lead merged ci-guards at bbed412); lead branch claude/epic-brown-wgr4lg. Do not push while the branch's macOS job is queued or running (lead's instruction); merge the lead before pushing.
- Hand-start CI on a branch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-ci-guards. Run 46996286665 (8305fff) was queued at the end; push run 46996192823 was cancelled.
- iPhone: -AmikaUITest has no Bridge key, so the app shows AmikaCore's Demo digest. Watch digest comes only from the iPhone; -AmikaSeedDigest (DEBUG only) and -AmikaUITestScreens seed it for UI tests.
- Bridge tests: `cd amika-watch-bridge && .venv/bin/python -m pytest tests/ -q`. The venv needs requirements-dev.txt (psutil==7.1.3), or test_bridge_ops fails with assert 'unavailable' == 'psutil'.
- Guard tests from the repo root: `.venv/bin/python -m pytest .github/scripts -q` (use amika-watch-bridge/.venv/bin/python); run `python3 .github/scripts/check_guards.py` and `python3 .github/scripts/lint_plists.py`.
- Swift on this Linux box: `swift` is not on PATH. Run AmikaCore tests with `PATH=/opt/swift/usr/bin:$PATH swift test` in AmikaCore.
- CI gate: the apple job runs on a push only for the lead and main. Other branches need a manual workflow_dispatch of ci.yml (see F-ci-03 in the findings).
- Watch digest comes only from the iPhone. The -AmikaUITestScreens launch argument seeds a Watch digest (seedScreensUITest).
- Failing CI on ci-guards: run 46986745974 (bf640f8, workflow_dispatch) apple job failed on OnboardingUITests.swift; run 46978903913 failed on WatchResilience.swift:42 (fixed on ci-guards).

## Changed by the checks
- 2026-12-03: "Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion" became "Review and merge: desktop (after its UI run and art pack on Mac), new workers art-proof, seams, character, presence, motion" (self-check, L1007: "Bash result: create mode 100644 docs/briefs/seams.md ... bbed412 Lead: ci-guards e02e01a merged; full macOS build of everything merged")
- 2026-12-03: "Branches: claude/v15-ci-guards (last code commit e02e01a; the lead is merged in at bbed412); lead branch claude/epic-brown-wgr4lg. Do not push while the branch's macOS job is queued or running (lead's instruction); merge the lead before pu…" became "Branches: claude/v15-ci-guards (last code commit e02e01a; the lead at 95bb061 is merged in; the lead merged ci-guards at bbed412); lead branch claude/epic-brown-wgr4lg. Do not push while the branch's macOS job is queued or running (lead's …" (self-check, L1007, L898: "bbed412 Lead: ci-guards e02e01a merged; full macOS build of everything merged")
- 2026-12-03: "Failing CI on the lead: run 46986745974 (bf640f8) apple job failed on OnboardingUITests.swift; run 46978903913 failed on WatchResilience.swift:42 (fixed on ci-guards)." became "Failing CI on ci-guards: run 46986745974 (bf640f8, workflow_dispatch) apple job failed on OnboardingUITests.swift; run 46978903913 failed on WatchResilience.swift:42 (fixed on ci-guards)." (self-check, L911, L905: "46986745974 workflow_dispatch in_progress null")
- 2026-12-03: "All 9 guards and plist lint clean on the lead at 95bb061." became "Plist lint clean on the lead at 95bb061; the 9 guards tripped there on the Desk Mode placeholder and NWPathMonitor, and pass on ci-guards after the D-027 guard narrowing." (self-check, L873, L872: "[non_goals] AmikaCore/Sources/AmikaCore/PhoneWiring.swift:740: "Desk Mode" (Desk Mode is v2 (spec 1.4))")
