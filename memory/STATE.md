---
title: State
type: state
newest: 2026-12-02
---
# State

> About 1,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: The manual iOS/Watch CI run on `99d5148` (run 46980141769) failed to compile again, so none of my screen or audit fixes have been tested on CI yet. This time the only error was in `AmikaWatch/Services/WatchResilience.swift` line 42, which isn't my code. It calls `self?.linkChanged()` after `self` has already been unwrapped, and Xcode 26.3 rejects that. The lead's branch has the same line. **What I did:** - Merged the lead's latest branch, taking their version of `Shared/AmikaFace.swift` as they asked. - Changed that line to `self.linkChanged()` and pushed it as `871005d` on `claude/v15-design`. - Before pushing, AmikaCore `swift test` passed (1168 tests in 178 suites) and the Bridge tests passed (2563 passed, 19 skipped). - Told the lead about the fix. I got two things wrong along the way: - I first gave the lead and my CI watcher a commit id I hadn't looked up (`1a5e6b0`). That watcher would have waited forever. I stopped it, restarted it with the real head `871005d`, and sent the lead a correction. - My first try at the merge didn't happen, because an uncommitted notes file blocked it. I committed the notes, merged, and checked the merge was in before testing. The watcher starts the manual iOS/Watch run once the automatic run for `871005d` ends, then follows it. I'll report its audit lines to the lead when it finishes.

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
