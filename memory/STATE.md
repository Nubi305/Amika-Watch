---
title: State
type: state
updated: "2026-12-02T16:16:04.453Z"
newest: 2026-12-02
---
# State

> About 1,250 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Lead at 212f467+ (pushed): merged art, approvals, lite, lab, design, pet, pairing, interaction, hourly, listening, installer, red team. Running sessions: perf, alerts, heart (fixing reviews), story, voice, talkloop, alive-art, alive, crisis, context, studio, red team follow-ups (iPhone Delete All), design (audit), lab (builder kit), lite/listening/interaction/installer (REUSE follow-ups). User decisions today: D-26..D-38 (speaks at :00, fully alive, our own model, Delete All includes backups, no CORS, crisis card, her voice on PC, no look training, Tailscale, no Prompt Guard, EventKit,…

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- (none)

## Next
- [ ] T-007 Merge in order as each fixes its review: perf (B1 duplicate turns, B2 stuck Speaking), alerts (cap race, error isolation, approval re-ring, DST), heart (after alerts; add HealthKitManager.shared.companionActive = { CompanionMode.shared.isActive } when the second of heart/voice lands), then story; review each new branch first (docs/reviews/)
- [ ] T-008 Start streaming once perf is merged (docs/briefs/streaming.md, includes Smart Turn)
- [ ] T-009 main fast-forwards only to a fully green lead run (D-019); blocker: iPhone accessibility audits (design session's plain-List experiment run)
- [ ] T-010 Act on docs/SPEC_STATUS.md when the completeness-audit workflow finishes: route gaps to owners; lead owns M7 docs (README, PRIVACY, CHANGELOG, KNOWN_ISSUES)
- [ ] T-011 Avatar: user saw v3 (lip-sync + body movement), wants a real full-body animated character: studio (PC GPU motion library), alive-art (See-through), alive runtime (uLipSync, rig) are on it; private preview scripts live in the lead's private scratch folder only (D-009)

## Still open, off the lists
_Left off Waiting on and Next with no Done line: still open until the notes show each finished or called off, or you take it out._
- [ ] T-001 Commit and push M1 Bridge; fast-forward main once tests pass
- [ ] T-002 M2: Swift app code (Watch + Phone) on the mock Bridge; shared logic in a Swift package with XCTest (runs on the user's Mac only)
- [ ] T-003 Ask user: vision route V1 or V2 (D-06)
- [ ] T-004 User: run docs/BUILD_ON_MAC.md (swift test, xcodegen, xcodebuild test for both schemes) and report; then fast-forward main
- [ ] T-005 M2b: Look from Watch when the iPhone is locked (Time Sensitive notification), real-device check
- [ ] T-006 M3: WidgetKit complication (4 families) + hourly local notifications + spoken time

## Tasks (the agent's own list)
_Copied from the agent's task tool calls in session 3d2a3f25, 2026-12-02._
- [in progress] #3 B2 record every planned hour as spoken/late/missed; didStart timeout
- [to do] #4 B3 smart alarm re-check at fire time + disarm on mute/settings/charging; N1 N2 N3 N4 N9 N13 N11
- [done] #1 Lead items 2-5 (iPhone hourly/Talk when Watch off; AirPods route change; iPhone TTS outside AL; hourly .default sound + Haptics Only)
- [done] #2 B1 pause wake detection during HourVoice playback (+tail), test wake-phrase line starts nothing

## Files
- (none)

## Done (recent)
- (none)

## Open questions
- (none)

## Key context
- (none)
