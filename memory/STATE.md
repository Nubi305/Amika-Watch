---
title: State
type: state
through: "2026-12-02T23:27:44.648Z"
newest: 2026-12-02
---
# State

> About 3,000 tokens. Look a note up rather than read this whole: `node .context-librarian/cli.mjs search <words>`, `node .context-librarian/cli.mjs show <ID>`, `node .context-librarian/cli.mjs changes`.

> Maintained by context-librarian. Your edits are kept: they are read back before every update. Tick a task's box to close it.

## Where we left off
- **Last step**: Merging the lead's latest (53 commits) before I push the Watch test fix, then running both suites. (then ran Bash)

## Goal (pinned)
**Outcome:** Build Amika Watch v1 as specified in AMIKA_WATCH_SPEC.md: Amika (the OpenAmika companion) on Apple Watch and iPhone, through a Python FastAPI Bridge on the PC that runs OpenAmika.
**Why:** Spec 1.1: 'Your AI companion Amika, on your wrist AND on your phone. She speaks to you on your Watch, tells you the time every hour, gives you an hourly digest of what messages still need you, and uses your Phone camera to see when you ask her to look.' For the user's own personal use, sideloaded with Xcode, not the App Store.
**Done when:** All of spec section 13 is true, checked on a real Watch and iPhone: Amika on the complication and full-screen Watch app; every hour the Watch taps and Amika speaks the time and digest on the Watch speaker; the digest shows NEEDS REPLY vs WAITING for Gmail and Outlook; a reply dictated on the Watch sends; Talk works and is heard on the Watch; Look works (Phone takes the photo, Amika says what she sees on the Watch, the photo is deleted, Photos library empty); the Phone app shows full Live2D Amika, full chat and camera view; the Phone speaks when the Watch is off-wrist; quiet hours respected; no crash when Bridge, iPhone or internet is down; battery drain within section 8.2; no API keys in git or on the Watch. Bridge tests (pytest) and Swift tests (xcodebuild test) pass.
_Pinned 2026-12-02 by the user; the librarian doesn't change it (`goal` changes or clears it)._

## Waiting on
- [ ] T-025 Lab session (claude/v15-lab): holds its Lab rows (headerProminence at LabView.swift:314) until design sends the audit cause; its Lab screen fails the same iPhone audit, so T-025 and T-026 wait on that fix.
- [ ] T-028 lead: CI run 46994252834 (lead branch claude/epic-brown-wgr4lg at bbed412) is queued. The lead merges claude/v15-design after both iPhone audits and the Watch UI tests pass (T-023).

## Next
- [ ] T-026 [in progress] Design (claude/v15-design): the Watch UI test fix is uncommitted in AmikaWatchUITests/DesignUITests.swift after the lead merge (stash popped; the notes-file conflict took theirs). It scrolls to the voiceAtHourRow with scrollUntilHittable, and home-bottom swipes only when Settings is not hittable. Next: run `/opt/swift/usr/bin/swift test --package-path AmikaCore` and the Bridge pytest, commit, push, then dispatch CI by hand with `gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-design`, and read the AUDIT and AUDIT-DT-CLIPPED…
- [ ] T-027 Design: when both iPhone audits pass, send the lead the single final report (at most 120 words, with the run id). Until then the brief's 'audit must pass' requirement is unmet.
- [ ] T-021 Read lead CI run 46984894746 (apple job) and fix what it finds; then dispatch IPA (device build) on the lead
- [ ] T-022 Read Intel run 46986686477 (one whole Talk through Bridge and brain)
- [ ] T-023 Review and merge: desktop (after its UI run and art pack on Mac), ci-guards (after it merges the lead), new workers art-proof, seams, character, presence, motion
- [ ] T-024 Private art: check parts_more frames, rebuild the pack when motion's grouped format lands, show the user ONE preview
- [ ] T-029 Still open from earlier lists, not started in this session: T-001 (commit and push M1 Bridge), T-002 (M2 Swift app on the mock Bridge), T-004 (user runs docs/BUILD_ON_MAC.md), T-005, T-006, T-008 (streaming), T-010 (act on docs/SPEC_STATUS.md), T-011 (avatar), T-012 (round 3 reviews), T-013 (phone-wiring, onboarding, watch-screens, resilience, streaming).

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
- `AmikaWatchUITests/DesignUITests.swift`: uncommitted. The Watch screens test scrolls to the Amika at :00 row with scrollUntilHittable; home-bottom swipes only when Settings is not hittable. Targets the Watch failures in run 46986745974 (ScreensUITests 'Tap to Talk cannot be tapped'; voiceAtHourRow not tapped on Ultra).
- `AmikaWatch/Services/WatchResilience.swift`: `self?.linkChanged()` after guard let self changed to `self.linkChanged()` (commit 871005d) for Xcode 26.3.
- `Shared/AmikaFace.swift`: mouth openness as CGFloat (06d979d) for Xcode 26.3's ambiguous '-'; the lead's version was taken on the next merge.
- `AmikaPhoneUITests/AuditRules.swift`: one rule set for the light, dark and Lab iPhone audits. Ignores only the Dynamic Type 'partially unsupported' issue and under-tab-bar contrast, each logged as AUDIT-IGNORED. tabBarFrame returns .zero when the screen hides the tab bar (Lab).
- `AmikaPhoneUITests/DynamicTypeUITests.swift`: at accessibilityXXXL each screen's key text must be reachable and pass Apple's text-clipped audit with no ignores (lines AUDIT-DT-CLIPPED).
- `AmikaPhone/Views/PhoneViews.swift`: Camera rebuilt as a ScrollView of cards (833c18f); Delete All uses palette danger on the palette surface; Demo Mode banner applied inside each screen, not on the TabView.
- `AmikaPhone/Views/LabView.swift`: the two Lab row Labels got vertical fixedSize (design edit; Lab session told not to change them).
- `AmikaPhone/Views/HelpersRow.swift`: Home helper buttons use AmikaCardButtonStyle (palette text on palette surface) instead of .bordered, which failed dark contrast on CI.
- `Shared/AmikaComponents.swift`: new AmikaCardButtonStyle.
- `AmikaCore/Tests/AmikaCoreTests/DesignTokensTests.swift`: banner and card-button pairs pass 4.5:1 in every iPhone theme.
- `docs/DESIGN.md`: audit rules (D-46, D-25), DynamicTypeUITests, Camera as cards.
- `AmikaPhone/AmikaPhoneApp.swift`, `Shared/AmikaDesign.swift`, `AmikaPhoneUITests/AuditBisectUITests.swift`: bisect hooks, plain-List experiment and bisect test removed (9779531, after merging the lead).
- `a.zip`: written (L1919)

## Done (recent)
- [x] (partly): bisect code removed; one audit rule set; Demo Mode banner moved into each screen. Run 46932585760 (f248378): Home dark contrast failures gone; Camera, Settings and Lab still failed.
- [x] 833c18f: Camera rebuilt as cards; Delete All palette colours; Lab and Dynamic Type tests handle a hidden tab bar. Its run 46950545503 was cancelled, so not checked.
- [x] 06d979d: AmikaFace mouth CGFloat compile fix (Xcode 26.3). swift test 1038 tests passed before pushing; pytest 2003 passed, 15 skipped was run after the push.
- [x] 871005d: WatchResilience self fix (run 46980141769 failed on it). Before pushing: swift test 1168 tests in 178 suites; pytest 2563 passed, 19 skipped.
- [x] T-003 answered: the user chose 'Try both' for vision (D-004); both routes are built.
- [x] Design system pushed to claude/v15-design: contrast-tested tokens for 7 themes (203 pairs at 4.5:1 or better, checked on Linux), SwiftUI components, showcase, restyled iPhone and Watch screens.
- [x] CI run 46839310040 (commit c2f6154): Watch builds, Watch audit and Ultra screenshots pass; iPhone audit fails (Home, Camera, Settings text).
- [x] 9d84bc1: Watch Digest 'Queued - will send when iPhone connects' is no longer shown as a red error (ListScreenState.watchDigest, tested).

## Open questions
- (none)

## Key context
- Design branch: claude/v15-design (repo Nubi305/Amika-Watch). Lead branch: claude/epic-brown-wgr4lg (head bbed412; run 46994252834 queued). Design head 871005d pushed; the lead's 53 commits merged locally, plus the uncommitted DesignUITests change.
- CI runs on design: 46932585760 (f248378) apple failed (Camera, Settings, Lab, Pair audits); 46950545503 (833c18f) cancelled; 46966673790 failed to compile (AmikaFace.swift:279 'ambiguous use of operator -'); 46980141769 failed to compile (WatchResilience.swift:42); 46986745974 apple failed on Watch UI tests; 46989201133 cancelled at the lead's request.
- macOS jobs run on a push only for the lead branch and main (lead commit 8084369). Other branches need a manual run: `gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/ci.yml/dispatches -f ref=claude/v15-design`.
- Read results: `python3 .github/scripts/ci_summary.py --run 46994252834` for one run; `python3 .github/scripts/ci_summary.py --branch claude/v15-design` for the latest on a branch. Screenshots: `python3 -I .github/scripts/screens_from_log.py` on a saved job log (the Actions artifact download is blocked here).
- macos-15 runners carry Xcode 26.3; the apps target iOS/watchOS 26.5 (F-ci-01). Xcode 26.3 finds shapes Linux does not (F-ci-02).
- Watch test errors on the Ultra (49mm) run: ScreensUITests.swift:22 'Tap to Talk cannot be tapped'; DesignUITests testEveryWatchScreen 'Failed to tap voiceAtHourRow' (identifier voiceAtHourRow, in Settings).
- Lead's CI rules (cross-session message): merge the lead before each push; batch fixes into one push; do not push while your run is pending, since a new push cancels a queued run on the same branch.
- Local checks: `/opt/swift/usr/bin/swift test --package-path AmikaCore` and `.venv/bin/python -m pytest tests/ -q` run from amika-watch-bridge. After a merge, `.venv/bin/pip install -q -r requirements-dev.txt` is needed (numpy, cryptography, segno missing otherwise).
- Audit scope now: AuditRules ignores only 'partially unsupported' Dynamic Type and under-tab-bar contrast (D-25). DynamicTypeUITests replaces the skipped check; large text is judged by reachability and the clipped audit, not height.
- Watch sizes on CI: 40mm-class is Apple Watch SE 3 40mm; Ultra is 49mm (watch211-* files). The Watch audit passed on both before this run.
- Scratch files outside the repo, never committed: the downloaded a.zip in the session scratchpad; s/manifest.json, Package.swift, Sources/dump/main.swift, fakebin/xcrun.
- Design work is on branch claude/v15-design (repo Nubi305/Amika-Watch); lead branch claude/epic-brown-wgr4lg. Last pushed head 4f9cfa1 (notes); compile-broken bisect commit 1e771c4 under CI run 46848626715 (apple job failed on compile; bridge job passed).

## Changed by the checks
- 2026-12-02: "06d979d: AmikaFace mouth CGFloat compile fix (Xcode 26.3). Before pushing: swift test 1038 tests passed; pytest 2003 passed, 15 skipped." became "06d979d: AmikaFace mouth CGFloat compile fix (Xcode 26.3). swift test 1038 tests passed before pushing; pytest 2003 passed, 15 skipped was run after the push." (self-check, L1750, L1764: "I pushed before the Bridge test result showed up: its output came back empty.")
