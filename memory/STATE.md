---
title: State
type: state
through: "2026-12-03T00:01:21.386Z"
newest: 2026-12-03
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Latest request** (session 3fb22bc2, 2026-12-03 00:45, branch `claude/v15-watch-screens`): Use opus (after: "I pushed the fast-forward and dispatched a second macOS run on `eb805cf`. A background poll wakes me when it completes; then I read the approval test result and screenshots and report to the lead with the run id.")
- **Last step**: The macOS run is dispatched this time: run `46999733841`, building `87ac612`, which has the same code as `78b8fd5`. It is currently queued. A background poll waits for it to finish. It will then pull out three things: the summary, the screenshots, and the results of the screens, approval and hold-to-talk UI tests. The hold-to-talk test is included because its gesture changed. The report to the lead follows once that is in.
- **Next action** (the librarian's reading at 2026-12-03 00:01): [in progress] Waiting on macOS CI run 46999733841 (queued, building 87ac612, same code as 78b8fd5). Done so far: the approval fix (9c33feb, merged to eb805cf) and the screens-test fix (78b8fd5, notes in 87ac612). Next, when the background poll completes: read the run summary, the screenshots, and the ScreensUITests, WatchApprovalUITests and hold-to-talk results, then report to the lead with run id 46999733841.

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 lead: merge claude/v15-watch-screens (tip 87ac612; code 78b8fd5, approval card 9c33feb) and route its apple-job failures back; the Watch screens and approval code have not been compiled past the apple job yet

## Next
- [ ] T-026 [in progress] Read macOS run 46999733841 (dispatched by hand on 87ac612, queued): its summary, the ScreensUITests, WatchApprovalUITests and InteractionUITests results, and screenshots (extract with .github/scripts/screens_from_log.py from the apple job log). Background poll bysynv5i3 is watching it. Then report the run id to the lead.
- [ ] T-027 If the run is red on the watch-screens tests: merge the lead first, fix on claude/v15-watch-screens, add an AmikaCore test for the fix, then dispatch one macOS run by hand.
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
- AmikaWatchUITests/ScreensUITests.swift: keeps the mic denied for the whole run, scrolls Home in drags under 40 pt, Talk steps first (78b8fd5)
- AmikaWatch/Interaction/HoldToTalk.swift: hold-to-talk on the avatar is a simultaneous gesture so Home still scrolls (78b8fd5)
- AmikaWatch/Views/ApprovalCard.swift: approval card is an opaque full-screen cover; the hold approves on the ring's own clock (9c33feb)
- AmikaCore/Sources/AmikaCore/WatchScreens.swift: Watch screen decisions (replay, thread actions, retry, typed fallback, Look stages, storage, layout, swipe minimumDistance 40, approval hold, LastLook purge at 7 days)
- AmikaCore/Tests/AmikaCoreTests/WatchScreensTests.swift: tests for the above, including mic-denied and approval hold
- AmikaWatch/Views/WatchScreens.swift: Home button grid, Settings rows, typed fallback and thread views
- AmikaWatch/ViewModels/WatchViewModel.swift: wiring for the screens, UI-test seeding, reply voice path
- AmikaWatch/Views/WatchViews.swift: Home wiring for the new screens
- AmikaPhone/Interaction/WatchThreadRelay.swift: Mark Done and Open on iPhone relay for the Watch thread screen
- CHANGELOG.md: watch-screens entry; says what the 5 MB limit counts

## Done (recent)
- [x] Watch screens piece pushed to claude/v15-watch-screens; AmikaCore logic and tests in WatchScreens.swift and WatchScreensTests.swift; Watch views and ScreensUITests added; the lead merged up to 0acc9c6
- [x] Review B1 fixed in 063be96: a last Look older than 7 days is purged from the Watch's storage at launch (tested)
- [x] Approval card fix pushed as 9c33feb; the lead's compile fix for Shared/AmikaFace.swift came in through the merge
- [x] Hold gesture made simultaneous and the screens UI test keeps the mic denied (78b8fd5); AmikaCore 1191 and Bridge 2687 passed here
- [x] Report to the lead sent with the branch, test counts and open review items; Linux CI run 46964962413 on ebd4699 succeeded (apple job skipped on team branches)

## Open questions
- Should the background-reply notification keep showing up to 140 characters of her answer (it can quote mail), or be generic? The decision is the lead's or the user's.

## Key context
- Branch claude/v15-watch-screens; tip 87ac612 (notes only); last app code 78b8fd5; lead branch claude/epic-brown-wgr4lg, merged up to 0acc9c6 (merge commit 4000458).
- Tests here: `/opt/swift/usr/bin/swift test` run in AmikaCore (1191 passed at 78b8fd5); `.venv/bin/python -m pytest tests/ -q` in amika-watch-bridge (2687 passed, 19 skipped). App files only pass `swiftc -parse`; no Watch or iPhone build has been run here.
- Manual macOS run: gh api -X POST repos/nubi305/amika-watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-watch-screens (the push run on a team branch skips the apple job).
- Cancelled runs: 46942192510 (on 3e4274d), 46959334025 (on 063be96), 46998798556 (dispatched on 78b8fd5, cancelled by a push within 3 seconds).
- Lead's apple run 46977549688 on 9c33feb failed at Shared/AmikaFace.swift:279 'ambiguous use of operator -' (lead already fixed). Lead's run 46986745974 failed ScreensUITests 'Tap to Talk cannot be tapped'; fixed in 78b8fd5.
- Lead's rules relayed to this session: merge the lead before each app push; push once the lead gives the word; one macOS run at a time, about 2 hours apart; macOS runs by hand as the lead allows.
- Process deviation to the lead: pushed 063be96 before the lead's word, about 90 minutes after the first app push (reported).
- Not measured on any device or simulator: swipes, volume slider, background notification, complication badge, accessibility audit on 40 mm and Ultra.
