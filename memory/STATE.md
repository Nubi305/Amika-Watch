---
title: State
type: state
through: "2026-12-02T23:08:25.200Z"
newest: 2026-12-02
---
# State

> About 2,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Swift 6.2.4 is installed (signature checked). Starting the baseline AmikaCore build in the background while I write the choice rule. (then ran Bash, Write)
- **Next action** (the librarian's reading at 2026-12-02 23:08): [in progress] Phone-brain work: the Python side (amika-brain phone_turns routes and Bridge phone_brain routes) is committed as bed1ab1, and BrainChoice.swift is written in AmikaCore. Next, build AmikaCore with Swift 6.2.4 (`swift build --build-tests`) to check the new file compiles, then run the AmikaCore tests, then add BrainChoice tests and wire the choice into the iPhone app.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 lead (session_01E2Fzvjg9MPV57DYBrUApSA), presence (session_01E2FzvmFPNmeQHfxRcqKn3C) and session_01E2FzvnSsyJh381tYP6zveu: no reply yet to phone-brain's design message (BrainChoice rule, a shared BrainSpeed store, honesty port names for D-65). Phone-brain holds the app wiring until they answer.

## Next
- [ ] T-026 [in progress] phone-brain on claude/v15-phone-brain: AmikaCore/Sources/AmikaCore/BrainChoice.swift is written (L257) but not compiled. A baseline `swift build --build-tests` ran in the background from AmikaCore with the Swift 6.2.4 toolchain (task b6n43t5zq). Next: read that build's output, fix compile errors, then write AmikaCore tests for BrainChoice and BrainSpeed.
- [ ] T-027 phone-brain: push claude/v15-phone-brain (bed1ab1 is local only) once AmikaCore swift test and the Bridge and brain pytest pass. Fast-forward main only through the D-010 CI gate.
- [ ] T-021 Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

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
- amika-brain/amika_brain/phone_turns.py: new. Recall and filing routes for turns the iPhone answers (/api/build_f/recall, /api/build_f/turns). Committed locally in bed1ab1.
- amika-brain/amika_brain/brain.py: imports phone_turns and calls phone_turns.register(self) after the persona route (one line).
- amika-brain/tests/test_phone_turns.py and amika-brain/tests/test_phone_turns_bridge.py: route tests, and the Bridge against the real brain. 252 passed, 1 skipped in the venv.
- amika-watch-bridge/bridge/phone_brain.py: new. Bridge routes /brain/recall, /brain/turns, /brain/screen (X-API-Key), built on the brain's routes and the crisis screen.
- bridge/features.py: registers bridge.phone_brain in FEATURES.
- tests/test_phone_brain.py (amika-watch-bridge): 22 pass. Contract fixtures phone_turns_request.json, phone_recall_response.json and phone_screen_response.json are in the AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge folder.
- AmikaCore/Sources/AmikaCore/BrainChoice.swift: new, uncommitted, written but not compiled: the brain choice rule and BrainSpeed.
- `../amika-brain/tests/test_phone_turns_bridge.py`: written (L210)

## Done (recent)
- [x] phone-brain Python side: recall and filing in amika-brain, and Bridge /brain/recall, /brain/turns, /brain/screen, with tests (commit bed1ab1, local only).
- [x] Swift 6.2.4 toolchain installed on this PC from download.swift.org, signature checked; `swift --version` reports 6.2.4.

## Open questions
- (none)

## Key context
- Branch claude/v15-phone-brain, created with `git checkout -B` from a detached HEAD. Brief: docs/briefs/phone-brain.md (continues claude/v15-lite).
- Bridge and amika-brain tests run in a venv made in this session's scratchpad, with `pip install -q -r amika-watch-bridge/requirements-dev.txt`. System Python cannot run them (see notes). New contract fixtures: run once with UPDATE_FIXTURES=1.
- Swift toolchain: scratchpad swift/tc/usr/bin (put it on PATH before swift build). Baseline build is background task b6n43t5zq.
- Peer sessions: lead session_01E2Fzvjg9MPV57DYBrUApSA; phone-brain (this one) session_01E2Fzvn5FxPtuDV4KoXaP52; presence session_01E2FzvmFPNmeQHfxRcqKn3C; session_01E2FzvnSsyJh381tYP6zveu (honesty port, D-65).
- Rule R-003: tests pass before push. R-004: work on the branch, fast-forward main only after tests pass, never force-push. D-010: a green macOS CI run counts as the user's Mac.
