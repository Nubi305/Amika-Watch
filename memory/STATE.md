---
title: State
type: state
newest: 2026-12-02
---
# State

> About 1,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The lead's second batch is built and pushed (`b67b7e6`); the Swift side has not been compiled or run yet, and the Intel table is still pending. Tests on the build machine: Bridge 2548 passed, 19 skipped; amika-brain and CI tools 342 passed, 1 skipped. - **The three fixes to the rule:** - "Who is writing the report for Monday?" no longer counts as the question. - "Is this a real girl or a machine?" now does. - A leftover fragment like "I'm..." is dropped. - A test holds that only his messages, never her replies, can set up a role-play. - **Lite on the iPhone:** `AmikaCore/Sources/AmikaCore/Honesty.swift` is the same rule, with its patterns generated from `amika-brain/amika_brain/honesty.py`. Both sides are scored on one shared vector file, `AmikaCore/Tests/AmikaCoreTests/Fixtures/honesty.json`. It is applied in `AmikaPhone/Services/LiteAmika.swift`, and a reply to that question is not shown while it is being written. - **Intel voice order (D-69):** with `voice: auto` on an Intel Mac, live replies use Kokoro before her own Genie voice. The new setting `own_voice_live` turns her own voice on for live replies anyway; it is off on Intel and on elsewhere. Two runs are still going, and I send the lead one report when both end: - **CI 46986692996** is the first compile and `swift test` of the Swift code. - **Intel run 46977029603** gives the new table: persona read at start, the 6 and 4 thread rows, and the honesty check. It runs on the earlier commit `3e51690`, so it has the first version of the rule, not these fixes.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- (none)

## Next
- [ ] T-018 When run 46957712756 (4af8f5e) apple job reports: push the merged lead without [skip ci] (it holds context, talkloop, studio, alive, story, heart D-62, voice follow-ups); route failures; then merge perf-b 34eff5b, onboarding f969e98 + PC->Mac sweep, bridge-ops-b after r3, mac-setup after r2, isolation fixes; fast-forward main only on a fully green lead run.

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
- (none)

## Done (recent)
- (none)

## Open questions
- (none)

## Key context
- (none)
