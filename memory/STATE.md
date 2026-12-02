---
title: State
type: state
updated: "2026-12-02T17:18:17.469Z"
newest: 2026-12-02
---
# State

> About 1,280 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Lead at 87c65c9: talkloop merged (D-48). Spec audit in docs/SPEC_STATUS.md; lead fixes (vision cloud refusal, Watch snippet 120, BridgeSettingsSync, privacySensitive names, plist duplicates, clips out of backups) pushed. Decisions D-39..D-48 recorded (D-46 audit filter for the 'partially unsupported' false positive; D-47 16 kHz uploads). Round 2 reviews published in docs/reviews; fixes sent to perf, heart, alerts, redteam, voice, story, context. New sessions: bridge-ops, ci-guards. No-Mac path: CI .ipa works (installer), art pack from the Bridge (alive). macOS runners are the bottleneck; all…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- (none)

## Next
- [ ] T-007 Merge in order as fixes land and re-reviews pass: perf -> voice+heart (add companionActive wiring) -> alerts -> redteam -> story, context; design+pairing together once design's audit run is green
- [ ] T-012 Round 3 reviews running (workflow wsthn5cwa): alive 9bc6189, artpack b2d6101 (base 9bc6189), alive-art 55e45d9, installer f0e1001, lite, listening, lab, watch-interaction, pairing; then crisis and studio when they report
- [ ] T-013 After design/pairing/redteam/perf merge: create sessions for phone-wiring, onboarding, watch-screens, resilience (briefs committed in bffccd5); streaming after perf
- [ ] T-009 Fast-forward main only on a fully green lead run (D-019)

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

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session bb488ffb, 2026-12-02._
- [in progress] #1 Studio core: CLI, preflight, resume state, pins/download, estimates
- [to do] #2 Lip-sync profile job (MFCC port + cross-check fixture)
- [to do] #3 Voice fallback: Genie conversion job + Bridge fallback_voice feature
- [to do] #4 Motion library job + manifest + AmikaCore MotionManifest
- [to do] #5 Docs, CI workflow, push, CI green, report to lead

## Files
- (none)

## Done (recent)
- (none)

## Open questions
- (none)

## Key context
- (none)
