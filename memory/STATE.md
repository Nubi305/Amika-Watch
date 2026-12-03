---
title: State
type: state
through: "2026-12-02T23:57:13.488Z"
newest: 2026-12-02
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session e2f266b5, 2026-12-02 23:57, branch `claude/v15-art-proof`): Use opus
- **Last step**: Run 46999081091 is now running on the macOS runner; nothing has been measured on a simulator yet. **First run (46992292482) failed, and it was not the proof's fault:** - **iPhone:** the UI tests did not compile on Xcode 26.3 because of a Swift 6 data-race error in the lead's `OnboardingUITests.swift:69`. The lead had already fixed this in 6e58c3b, and I merged the lead. - **Watch:** because the iPhone build stopped, the Bridge steps were skipped and the Watch tests ran with no art pack to load. The no-pack test passed and saw the drawn face; the five pack tests failed only because there were…
- **Next action** (the librarian's reading at 2026-12-02 23:57): [in progress] Stage 2 of the art proof: a UI-test-only launch switch that hands the app a pairing link as if scanned. Done so far: the stage 1 workflow fix is pushed as 4f6db07, and proof run 46999081091 is running in the background. Remaining, in order: read the pairing controls and Bridge `/pair` routes (the grep at L619 is returning them), add the launch switch in the iPhone pairing flow, then build and test once stage 1 is green. The user's "Use opus" request is a model switch and does not change this work.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 motion session (claude/v15-motion): adds head and body groups to the pack format and to art/proofpack.py once on the lead; the art-proof pack and its checks follow that format (T-024 waits on it).

## Next
- [ ] T-026 [in progress] art-proof stage 1: run 46999081091 (dispatched on claude/v15-art-proof at 4f6db07) was queued and a background wait was started on it. When it completes, read it with python3 .github/scripts/ci_summary.py --run 46999081091, read the screenshots from the job log, fix each failure with a test, push, dispatch again, and report run ids to the lead.
- [ ] T-027 art-proof stage 2, only after stage 1 runs green: a UI-test-only launch switch hands the iPhone app the pairing link (no camera on a simulator); the app's own pairing code runs for real. Then her first evening with the real brain (docs/briefs/art-proof.md, stage 2).
- [ ] T-021 Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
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
- `.github/workflows/art-proof.yml`: the Watch half now runs first on its own Bridge; each Bridge is stopped before the next starts; the no-pack phase checks the pack is 404 (4f6db07).
- `.github/scripts/art_proof.py`: `served` handles a missing Bridge log. (checked 2026-12-02: `.github/scripts/art_proof.py` exists on disk)
- `.github/scripts/test_art_proof.py`: tests for the workflow order, the Bridge stop and `served` (133 passed in .github/scripts).
- `memory/ARCHIVE.md` and `memory/.records.jsonl`: merge of the lead's notes (579b2d4); the ARCHIVE.md conflict kept the lead's F-mac-03 entry and its superseded line.
- `art/proofpack.py` and `art/test_proofpack.py`: made-up amika-alive/1 pack drawn in code (8 targets); the test reads the palette from the Swift sources.
- `AmikaCore/Sources/AmikaCore/ArtPackSideload.swift` and `AmikaCore/Tests/AmikaCoreTests/ArtPackSideloadTests.swift`: the sideload logic and tests, plus an env-gated proof-pack test (AMIKA_PROOF_PACK).
- `AmikaWatch/Services/ArtPackReceiver.swift` and `AmikaWatch/AmikaWatchApp.swift`: DEBUG and simulator-only `-AmikaUITestArtPack <folder>` and `-AmikaUITestArtPackDelete` switches; logging through AmikaLog.app.
- `AmikaPhone/Models/PhoneModel.swift`: UI-test hook so apiKey can come from the test Bridge key before the Keychain.
- `AmikaPhoneUITests/ArtProofCheck.swift`, `AmikaPhoneUITests/ArtProofUITests.swift`, `AmikaWatchUITests/ArtProofCheck.swift`, `AmikaWatchUITests/ArtProofUITests.swift`: screenshot checks (Home shows the pack's art, blinks, mouth moves, Delete All brings the drawn face back).
- `docs/ALIVE.md`: section 'Proof on a simulator' (what the art-proof run shows and what it does not measure).
- `art/.gitignore`: allow-lists `proofpack.py` and `test_proofpack.py`; the rest of art/ stays ignored.
- `memory/STATE.md`: written (L365)

## Done (recent)
- [x] art-proof stage 1 run 46992292482 (ab229a1) failed: the iPhone UI tests did not compile (OnboardingUITests.swift:69, sending 'predicate' risks causing data races); the Bridge steps were skipped, so the Watch tests ran with no pack files. The lead's fix 6e58c3b is merged (579b2d4).
- [x] workflow fixes pushed as 4f6db07 on claude/v15-art-proof. Local checks at 4f6db07 pass: AmikaCore swift test 1196 tests in 183 suites; Bridge pytest 2687 passed, 19 skipped; .github/scripts pytest 133 passed; art/test_proofpack.py 7 passed; bandit clean; lint_isolation and lint_unwrapped_self clean.
- [x] T-003 vision route: the user answered 'Try both' (D-004); both routes are built (VISION_PROVIDER ollama and openamika, plus mock).
- [x] art-proof stage 1 written and pushed on claude/v15-art-proof; head ab229a1 after merging the lead's c00c122 (the Watch compile fix and lint_unwrapped_self.py).
- [x] Local checks on ab229a1 pass: AmikaCore swift test 1179 tests; Bridge pytest 2623 passed; .github/scripts and art/test_proofpack.py 72 passed; bandit clean; lint_isolation and lint_unwrapped_self clean. Nothing is measured on a simulator yet.
- [x] Run 46989966222 (registered by the one-time push trigger) was cancelled; the first workflow_dispatch run is 46992292482 (queued at ab229a1).

## Open questions
- (none)

## Key context
- Branch claude/v15-art-proof: head 4f6db07, after merging the lead's claude/epic-brown-wgr4lg (merge 579b2d4, which includes 6e58c3b). Work branches push first; main fast-forwards only after green CI (D-010, R-004). Never force-push.
- Dispatch: gh api -X POST repos/nubi305/amika-watch/actions/workflows/art-proof.yml/dispatches -f ref=claude/v15-art-proof. Dispatch works once the workflow has run once (F-ci-03).
- Failed run summary: python3 .github/scripts/ci_summary.py --run 46992292482. Its job log is downloadable through the Actions jobs API for that run.
- Pack tool: `python3 art/proofpack.py <folder>` writes the made-up pack; the Bridge serves it with ART_PACK_DIR pointing at that folder (checked locally: 8 targets, 88 files, every file listed).
- Nothing is measured on a simulator yet. Real-device checks (speaker, haptics, battery, WatchConnectivity between real devices) are not measured.
- The user's Mac is an Intel 2019 MacBook Pro on Sequoia 15.4 (F-mac-01); the proof runs on macos-15 with Xcode 26.3 (D-61), not macos-26.
- Watch sideload switches (DEBUG and simulator only): `-AmikaUITestArtPack <folder>` and `-AmikaUITestArtPackDelete`. The Watch's files go through the same ArtPackReceiver path a WatchConnectivity transfer ends in; the transfer itself is not measured.
- Stage 2 brief is in docs/briefs/art-proof.md (lead's follow-up message arrived after stage 1 was sent).
