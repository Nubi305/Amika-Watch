---
title: State
type: state
through: "2026-12-03T00:01:58.305Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session e544daad, 2026-12-03 00:01, branch `claude/v15-phone-brain`): Use opus (after: "Core logic is written; now the BridgeClient calls and the AmikaCore tests, then the app wiring.")
- **Last step**: Writing docs/PHONE_BRAIN.md and the Lab entry. (then ran Bash)
- **Next action** (the librarian's reading at 2026-12-03 00:01): Phone-brain work is finished through docs: `docs/PHONE_BRAIN.md` and the Lab check 13 entry were written (L747, result "done" at L748). Next, the agent checks that the Lab entry landed in `docs/LAB.md` and that the new files parse, then reports the phone-brain work as complete.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 presence (session_01E2FzmFPNmeQHfxRcqKn3C): has not answered whether it will share the BrainSpeed UserDefaults key (D-028). The lead (session_01E2Fzvjg9MPV57DYBrUApSA) answered the honesty port names in its message b8df, and that is merged. Waits: the Auto choice's speed memory.

## Next
- [ ] T-026 [in progress] phone-brain on claude/v15-phone-brain: the iPhone side is written but not committed: AmikaPhone/Services/PhoneBrain.swift, AmikaPhone/Views/PhoneBrainViews.swift, the phone-brain extension at the end of AmikaPhone/Models/PhoneModel.swift, the PhoneWiring label merge, and docs/PHONE_BRAIN.md. Only `swiftc -parse` has run on them (no iOS SDK on Linux). Next: commit them, then leave the compile check to macOS CI.
- [ ] T-027 phone-brain: before pushing claude/v15-phone-brain, rerun the full Bridge pytest and amika-brain pytest in the venv (R-003). Then push, and fast-forward main only after the D-010 gate (green macOS and Ubuntu CI on that commit).
- [ ] T-021 [as of 2026-12-02] Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 [as of 2026-12-02] Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 [as of 2026-12-02] Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 [as of 2026-12-02] Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 [as of 2026-12-02] Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 [as of 2026-12-02] M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 [as of 2026-12-02] Ask user: vision route V1 or V2 (D-06)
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
- `docs/PHONE_BRAIN.md`: new, written (not committed). Explains the iPhone as her mind (D-70): when it answers, the Auto/mac/iPhone setting, the probe, her rules, and the Lab check 13 entry with every row 'not measured yet'.
- `AmikaPhone/Views/PhoneBrainViews.swift`: new, written (not committed, parse-checked only). The brain setting picker and the 'Her two minds' Lab screen, hooked into Settings.
- `AmikaPhone/Services/PhoneBrain.swift`: new, written (not committed, parse-checked only). iPhone state (setting, memory cache, turn outbox, BrainSpeed) and calls to Apple's on-device model.
- `AmikaPhone/Models/PhoneModel.swift`: phone-brain calls added in the Watch turn paths (answerAudio, the stream path, the upload wait) and a 'Phone brain' extension at the end. Not committed, parse-checked only.
- `AmikaCore/Sources/AmikaCore/PhoneWiring.swift`: CachedChatLine gets a phone flag (mode .phone); ChatCache.merged keeps it when the Bridge's copy has no label. Committed in 4bf4735.
- `AmikaCore/Sources/AmikaCore/BridgeClient.swift`: raw() overload with a JSON body for BrainChoice, and the brain probe call. Committed in 4bf4735.
- `AmikaCore/Sources/AmikaCore/BrainChoice.swift`: the choice rule (auto/mac/iPhone with reason), BrainSpeed, the probe, PhoneMemoryCache, the outbox, PhonePrompt, and the stream turn (PhoneBrainTurn), using the lead's Honesty and MedicalRule. Builds with Swift 6.2.4. Committed in 4bf4735.
- `AmikaCore/Tests/AmikaCoreTests/BrainChoiceTests.swift` and `AmikaCore/Tests/AmikaCoreTests/PhoneBrainRulesTests.swift`: new AmikaCore tests for the choice, speed, memory, the rules and the stream. Full `swift test` passes (1234 tests). Committed in 4bf4735.
- `AmikaCore/Tests/AmikaCoreTests/Fixtures/bridge/phone_probe_response.json`: new contract fixture for POST /brain/probe (first_word_ms 8123.4, probed true).
- `amika-watch-bridge/bridge/phone_brain.py`: adds POST /brain/probe (her brain's first token for a fixed short prompt; reason no_route, busy, etc.). Committed in 4bf4735.
- `amika-watch-bridge/tests/test_phone_brain.py`: 32 tests pass, including the probe, asks_ai on recall, and the fixture contract check.
- `amika-brain/amika_brain/phone_turns.py`: adds /api/build_f/probe. `amika-brain/tests/test_phone_turns.py`: 14 pass.
- Commits on claude/v15-phone-brain (all [skip ci], local only): fdb7495 (WIP choice rule and stream types), a6795e7 (merge of origin/claude/epic-brown-wgr4lg at 0acc9c6), 4bf4735 (AmikaCore compiled and tested, probe routes).

## Done (recent)
- [x] (AmikaCore part): BrainChoice.swift compiled with Swift 6.2.4 and the full AmikaCore `swift test` passed: 1234 tests in 191 suites (L576). Commit 4bf4735.
- [x] Merged the lead (origin/claude/epic-brown-wgr4lg at 0acc9c6) into claude/v15-phone-brain as a6795e7, and adopted the lead's Honesty and MedicalRule instead of a copy (D-029).
- [x] Added POST /brain/probe in the Bridge and /api/build_f/probe in amika-brain, with tests (commit 4bf4735, local).
- [x] Fixed two Swift test compile errors (immutable $0 in #expect, a missing quiet-hours name) and a 8.0/8.1 s string mismatch in BrainLab test (L569, L575).
- [x] [as of 2026-12-02] phone-brain Python side: recall and filing in amika-brain, and Bridge /brain/recall, /brain/turns, /brain/screen, with tests (commit bed1ab1, local only).
- [x] [as of 2026-12-02] Swift 6.2.4 toolchain installed on this PC from download.swift.org, signature checked; `swift --version` reports 6.2.4.

## Open questions
- (none)

## Key context
- Branch claude/v15-phone-brain, local commits only (not pushed). R-003: tests pass before push. R-004: fast-forward main only after tests pass; never force-push. D-010: a green macOS CI run counts as the user's Mac.
- Swift 6.2.4 toolchain: put `/tmp/claude-0/-home-user-Amika-Watch/e544daad-3df9-5e9d-977b-1b4abe67f9c3/scratchpad/swift/tc/usr/bin` on PATH before swift build or swift test (run from AmikaCore/).
- Bridge and amika-brain tests run in a venv in the same scratchpad folder, made with pip install -q -r amika-watch-bridge/requirements-dev.txt (system Python cannot run them, F-tests-01).
- Linux can check AmikaCore (swift build --build-tests, swift test) and Python. The iPhone and Watch app code can only be parsed here (swiftc -parse); compile it in macOS CI.
- [as of 2026-12-02] Peer sessions: lead session_01E2Fzvjg9MPV57DYBrUApSA; phone-brain (this one) session_01E2Fzvn5FxPtuDV4KoXaP52; presence session_01E2FzvmFPNmeQHfxRcqKn3C; session_01E2FzvnSsyJh381tYP6zveu (honesty port, D-65).
- Pinned goal (2026-12-02, the user): done when all of spec section 13 is true, checked on a real Watch and iPhone.
- [as of 2026-12-02] Branch claude/v15-phone-brain, created with `git checkout -B` from a detached HEAD. Brief: docs/briefs/phone-brain.md (continues claude/v15-lite).
