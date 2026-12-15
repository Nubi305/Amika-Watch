---
title: Notes from branch claude/v15-easy-setup
type: branch-notes
branch: claude/v15-easy-setup
---
# Notes from branch `claude/v15-easy-setup`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-1500 Easy setup: first-run order is mind, permissions, Watch, Mac (optional); mail only on the Mac's path
OnboardingFlow order: welcome, disclaimer, mind, permissions (no mail), watch, mac, [bridgeSetup + mail only after Add my Mac], demo (Try her), defaults. isLive = Bridge test passed OR her mind chosen (Download). DemoMode.shouldUse(mindChosen:) is false once her mind is chosen. A flow saved at bridgeSetup resumes at .mac (fixtures recorded from 078dd8f). Taps: 10 to her first reply, 12 to Home (EasySetupTests). Rejected: keeping mail on the default path.
Why: The brief wants her first real reply with no Mac; mail lives on the Mac, so asking it on the default path is a dead ques

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1501 Easy setup wire: SetupWire outside WCMessage, status in the application context under 'setup', hello with an 8 s round t
setup_hello / setup_hello_ack via sendMessage with replyHandler (Watch answers in didReceiveMessage:replyHandler:); 'Connected.' only after the ack (SetupHello, timeout 8 s). setup_status merged into the context by SetupWire.context(previous:settings:setup:). Free-space margin for her mind: 1 GB on top of the file. Handlers built in nonisolated static helpers and the error goes through AmikaLog.sendFailed (ResilienceAuditTests rule).
Why: WCMessage switches are exhaustive and owned by phone-turn; the application context is one dictionary (latest wins) that

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1502 list: at accessibility XXXL, Settings > Setup is audited in its first group only (a known limit of the audit)
At the largest size, EasySetupUITests audits only Settings > Setup's first group. Each later group prints AUDIT-IGNORED naming the scheme, the size, the screen, and its group number and section titles. The test asserts that the second group's section titles (Apple Watch) were audited on Home's Setup card at the same size in the same run. The whole card is audited in Settings at the default size. This is a limit of the audit, not a pass for the text under the bar. Evidence from probe 47703472564 (dark): 'Ready, on this iPhone.' measured 1.85:1 at (36, 28.7) under the bar, against 17.62:1 for the same text in group 1. Rows are about 16 pt apart against a 145 pt top band. Not audited at XXXL anywhere: the Mac (optional) row's section in Settings (Home's short card does not show it), apart from the Add my Mac sheet's own audit. Rejected: (a) widening AuditRules to named failures across a navigation bar edge (D-210); (c) leaving it for the person's D-416 decision. Code: AmikaPhoneUITests/EasySetupUITests.swift auditInGroups(firstGroupOnly:).
Why: Lead's decision (b) after probe 47703472564: text above any later group stays under the navigation bar's scroll-edge fad

<!-- librarian {"since":"2026-12-06","evidence":[],"by":["agent"]} -->

## D-1503 Easy setup: Health and Camera are asked at first use, not in first run
Decision: first run asks only Notifications and Microphone before Home; Health and Camera leave first run and are asked at first use (Look asks for the camera when it is undetermined).
Why: the lead's round asked for it, and the code already asks for both at first use (Look for the camera, the Health Context toggle in Settings).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L949 agent","f1ed87bd:L950 agent","f1ed87bd:L1097 agent"],"by":["claude-code"]} -->

## D-1504 Add my Mac runs `--mac-brain-only` as a literal line
Decision: MacSetupCommand.line is the exact literal line `bash <(curl -fsSL https://raw.githubusercontent.com/Nubi305/Amika-Watch/claude/epic-brown-wgr4lg/install-amika.sh) --mac-brain-only`, written out with no string interpolation, and the separate branch constant was removed.
Why: phone-ship's test looks for the exact literal line in SetupStatus.swift; `--mac-brain` would reinstall everything on the iPhone first.
Rejected: `--mac-brain` (reinstalls the iPhone part first).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1164 agent","f1ed87bd:L1172 agent","f1ed87bd:L1192 agent","f1ed87bd:L1205 agent"],"by":["claude-code"]} -->

## D-1505 Demo Mode only via Skip; Later with no Mac finishes live as Lite
Decision: Demo Mode (and its 'Connect Bridge' banner) is offered only by 'Skip Setup, Use Demo Mode'. Later with no Mac finishes live on Lite, with a Lite banner on the tabs. Old flows get her mind's step. Space is checked on Try again.
Why: the Fable reviewer's findings R-001 and R-006 on d281946; the lead then decided the design questions and asked for a merge of 40cb9b5.
Rejected: keeping Demo Mode after Later with no Mac.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1840 agent","f1ed87bd:L1862 agent","f1ed87bd:L1891 agent","f1ed87bd:L1907 agent"],"by":["claude-code"]} -->

## D-1506 Context guard exception is only the exact SetupWire.context call
Decision: check_guards' wc_channels rule lets the updateApplicationContext setup stage through only for the exact SetupWire.context(previous:settings:nil,setup:) call; any other payload still fails, covered by six reverse tests.
Why: not stated beyond the lead's note on d281946 (the narrowing the lead asked for).
Rejected: allowing any setup payload on that line.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1303 agent","f1ed87bd:L1467 agent"],"by":["claude-code"]} -->

## D-1507 Easy setup audit: settle, then place the notice and card clear of both edges, then audit at rest
Decision: before each audit the test waits until the screen stops moving, then scrolls the 'Her mind is ready' notice and the Setup card into the clear zone between the top safe area and the tab bar by the exact difference, and audits them at rest. Add my Mac is placed the same way before its tap. No audit rule is loosened.
Why: probe 47615100315 (9697a95) failed the dark, light and largest-text light audits although every flagged text measured 4.5:1 or better when checked directly; content moved 25 pt or more between screenshot and audit. The lead suggested settle-and-place.
Rejected: the earlier edge-band scroll (clearOfTop), which the lead's suggestion replaced.
Why: in the light audit, one card line sat just above the tab bar, inside the bottom strip the audit samples against the bar, so that line was checked against the wrong background.
Why: the Settings "Add my Mac" placement works. One test got through that step, the screen behind the button opened and passed its audit, and all 10 functional and onboarding tests passed.
Why the commit is held unpushed: the rule is no push while a macOS run is in progress. Probe run 47615100315 has now ended, but the commit (8a2752a) is still unpushed because the full gate on the merged tree has not yet passed.
Corrected 2026-12-12 by the self-check (L3177, L3285, L3289); it said: "Decision: before each audit the test waits until the screen stops moving, then scrolls the 'Her mind is ready' notice and the Setup card into the clear zon…

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L3097 agent","f1ed87bd:L3112 agent","f1ed87bd:L3285 agent","f1ed87bd:L3159 agent","f1ed87bd:L3289 agent","f1ed87bd:L3177 tool"],"by":["claude-code"]} -->

## D-1508 Home's Setup card is short at accessibility text sizes; Show all opens the whole card
Decision: at accessibility text sizes Home's Setup card shows one row (SetupStatus.firstUnfinished: a required row not done leads, else the row the user is on) plus a Show all button. Show all presents the whole card as SetupSheet case .all. Settings > Setup still shows every row.
Why: the full card at the largest text size was about 2,117 pt against a 563 pt clear zone, so the audit could not place it (the lead asked for a short card).
Rejected: not stated.
Why the sheet-swap UI test taps her mind's Download inside Show all: SwiftUI's documented rule is that changing the sheet item while one is open closes it and opens the new one. Whether it actually swaps on the simulator only shows in the next probe.
Why a required unfinished step always leads the short card: her mind's download must show ahead of any other row's button even when an install is near expiry. A Linux test covers that case.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L3493 agent","f1ed87bd:L3609 tool","f1ed87bd:L3611 agent","f1ed87bd:L3630 agent","f1ed87bd:L3738 agent","f1ed87bd:L3930 agent"],"by":["claude-code"]} -->

## D-1509 Delete All stops her mind's download before forgetting consent; the Watch says finish on your iPhone while it runs
Decision: Delete All stops the mind download first (ModelDownloads.wipe bumps wipes, pauses, clears failure, then forgets consent, whether or not the files are kept). A run begun before the wipe drops its outcome, so it cannot set ready. PhoneOnboarding.firstRunDone is false while a wipe runs, so the Watch gets 'finish on your iPhone' rather than 'Ready'. Delete All also brings the Setup card back on Home at once.
Why: the lead's review S1-S4: Delete All during her mind's download, with the files kept, forgot the consent and returned before pause(); the download went on with no consent on record and ready came true later (L3722).
Rejected: not stated.
Why PhoneModel gets one added line: Delete All clears saved settings before first run is flagged to restart, so the Watch could still be briefly told "Ready" in that gap. PhoneOnboarding.firstRunDone is false while a wipe runs, so the Watch gets "finish on your iPhone" instead.
Rejected: a change in SetupStatus alone for the Watch "Ready" problem, because it was not a one-line change. It needed one line in PhoneOnboarding and one added line in phone-turn's PhoneModel.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L3634 agent","f1ed87bd:L3646 agent","f1ed87bd:L3650 agent","f1ed87bd:L3657 agent","f1ed87bd:L3679 agent","f1ed87bd:L3722 agent","f1ed87bd:L3738 agent"],"by":["claude-code"]} -->

## D-1510 Easy setup audit: contrast first on its own, then the other checks, with a print when the page moves
Decision: the Easy setup audit runs the contrast audit on its own first, then every other check, as CrisisUITests does. It prints a line when Home moves during either part. No rule is widened, so text that fails contrast still fails the test by name.
Why: one audit of every type moved Home 419 pt during the run (run 47629769364, dark-xxxl-home-setup-1, all texts dy=419 dh=0).
Rejected: not stated.
Why contrast is checked first on its own: the crisis test already handles the same problem this way. The page had been still for 6 seconds before the screenshot, so the 419 pt move happened during the audit. That means the Dark audit failures were not only a measuring problem.
Rejected: the 24 pt slack in 77b6d1f as the fix, because it does not touch the 419 pt move during the audit.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L4111 agent","f1ed87bd:L4126 agent","f1ed87bd:L4129 agent"],"by":["claude-code"]} -->

## D-1511 At the largest size the Easy setup test hides the composer so the audit does not scroll Home to it
Decision: at the largest text size only, the Easy setup UI test launches with HomeBisect 'composer' hidden. Its only aim is to stop Apple's audit from scrolling Home to the message box. Not measured yet: probe 47639774196 decides it.
Why: in runs 47629769364 and 47632254030 the audit always left Home at the same place, with 'Message Amika' at y 500, so the Setup card's later sections were measured off-screen.
Rejected: not stated.
Why hiding the composer at the largest size is the fix: phone-amika agreed to it as the right fix for Home.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L4182 agent","f1ed87bd:L4204 agent","f1ed87bd:L4236 agent","f1ed87bd:L4259 agent"],"by":["claude-code"]} -->

## D-1512 Easy setup: at the largest size the notice's contrast is measured from pixels, not by Apple's contrast pass
Decision: at accessibility XXXL, the 'Her mind is ready' notice (mindReadyNoticeHome) skips Apple's contrast pass. Its title and OK are measured by ContrastMeter from the screen (printed as AUDIT-MEASURED, required 4.5:1 or more). SetupReadyNoticeContrastTests checks the same colours from their tokens. Every other audit check still runs on the notice, and the contrast pass still runs at the default size.
Why: Apple's contrast pass returned 'Audit failed to complete in time' (-56) on that notice at the largest size, 7 of 7 across three runs with 0 failures each time, and one retry did not help. The lead chose this fallback.
Rejected: a retry alone (29f6cbd5 and 84cb5a30 retried twice; both still -56).
Why: the -56 timeout hit in the notice's second audit pass on both Largest tests, and the Dark test hit -56 three times in a row at 22 s each, even after the screen had settled, so retrying did not clear it.
Unsure (self-check): The note says 29f6cbd5 retried twice, but that commit added only one retry; the two-retry version came later in 84cb5a30 (L5145, L5165). The transcript: "one retry when Apple's audit runs out of time (-56); probe only the two largest-size tests" (L5053).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L5024 tool","f1ed87bd:L5026 agent","f1ed87bd:L5296 agent","f1ed87bd:L5337 agent","f1ed87bd:L5346 agent","f1ed87bd:L5053 agent"],"by":["claude-code"]} -->

## D-1513 At the largest size, a contrast pass that ends in -56 is replaced by a pixel measure of each text
Decision: in AmikaPhoneUITests/EasySetupUITests.swift, at accessibilityXXXL, Apple's contrast pass runs first on Home's 'Her mind is ready' notice and on Home's Setup card. Only a pass that ends in -56 is replaced by a pixel measure of those elements (AUDIT-IGNORED with the reason, AUDIT-MEASURED with each ratio); a ratio under 4.5:1 fails. The other pass always runs.
Why: probe 47693731443 and 47698889678: Apple's contrast pass ended in -56 (`AUDIT-EASYSETUP-RETRY [light-xxxl-home-notice-contrast] -56 after 25 s: measured instead`) on the notice and the card; the lead's terms were to measure only after that failure.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5974 tool","f1ed87bd:L5988 agent","f1ed87bd:L6001 agent","f1ed87bd:L6403 tool"],"by":["claude-code"]} -->

## D-1514 Easy setup's memory check warns before her mind's download and never blocks it
Decision: in AmikaCore SetupStatus (MindMemory), the first run compares the app's available memory (os_proc_available_memory) with phone-mind's measured peak of 3,012,100,096 B RSS (macOS runner, run 47581414656). Below that it shows a plain warning with what she does without her mind; Download stays open. With no reading (0, off a device) it says 'not measured'.
Why: the peak was measured on a Mac test runner, not on a phone, and the phone's own footprint is not measured (phone-mind's numbers, L5923).
Rejected: blocking Download on the memory check (the bar is not measured on a phone).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6038 agent","f1ed87bd:L6047 agent","f1ed87bd:L6096 agent"],"by":["claude-code"]} -->

## D-1515 Settings' Mac group reads 'Your Mac (optional)' when no Mac is paired
Decision: With no Mac paired, Settings' root row and the Mac group's screen title read 'Your Mac (optional)' (SettingsMacGroup in AmikaCore/Sources/AmikaCore/SetupStatus.swift). With one paired they keep 'Bridge & Pairing'.
Why: phone-ship's finding: a person with no Mac met 'Bridge & Pairing' on Settings' root; the lead asked for the change.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6842 agent","f1ed87bd:L6854 agent"],"by":["claude-code"]} -->

## D-1516 The Watch's 'Bridge offline' banner comes only from a saved-key Bridge status
Decision: The iPhone sends a bridgeStatus message to the Watch only when an API key is saved. The rule is BridgeStatusReport.message(apiKey:bridgeUp:brainUp:) in AmikaCore/Sources/AmikaCore/TalkFlow.swift, and PhoneModel only sends what it returns.
Why: the Watch's 'Bridge offline - Check Mac is on' banner comes only from that message, so a person who never set up a Mac must never see it (the lead's no-Mac walk).
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7430 agent","f1ed87bd:L7442 agent","f1ed87bd:L7446 agent"],"by":["claude-code"]} -->

## D-1517 First run's helpline row opens unset
Decision: The first-run helpline screen's row opens on the unset choice, labelled from the region ('<country> (from your region)' or 'Any country ...'). Continue untouched saves nothing; only a country the person picks is saved (D-441).
Why: reviewer round 41 item 41-1 (MUST): Continue untouched saved the region as a chosen country (F-setup-06), so the card stopped following the region after a move.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7027 agent","f1ed87bd:L7066 agent","f1ed87bd:L7071 agent"],"by":["claude-code"]} -->

## D-1518 Largest-size probes run one at a time
Decision: The two Largest-size audit tests (LargestDark and LargestLight) are probed one at a time, not together.
Why: run 47727042386 ran LargestDark for 958 s, and LargestLight was still running at the 31-minute stop, so it saved no results. LargestLight alone then finished in 446 s (run 47737368071).
Rejected: running both together in one probe.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6779 agent","f1ed87bd:L6783 agent","f1ed87bd:L7235 agent"],"by":["claude-code"]} -->

## D-1519 DynamicType Pair's straddle-before-top change reverted
Decision: DynamicTypeUITests.swift is reverted to e14dfa07; the change that moved the list before the top audit is not kept.
Why: probe 47717309080 showed nothing crossing the navigation bar at the audit, so the move had nothing to move and the test still reported text clipped at the top without naming it.
Rejected: keeping the move.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6600 agent","f1ed87bd:L6611 agent","f1ed87bd:L6614 agent"],"by":["claude-code"]} -->

## D-1520 No-Mac walk: 'Mac' may appear in optional-Mac labels; 'Bridge' appears nowhere
Decision: in the no-Mac walk, the word 'Mac' may appear only in labels that offer a Mac as optional (the Mac step, 'Add my Mac', the Setup card's 'Mac (optional)' row). 'Bridge' appears in no label of the walk.
Why: the lead's literal wording would rule out the Setup card's 'Mac (optional)' row, which is there by design; the lead approved this call (L7630).
Rejected: the stricter literal wording that bans 'Mac' everywhere (it would drop a row the design needs).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7592 agent","f1ed87bd:L7630 agent"],"by":["claude-code"]} -->

## D-1521 Easy-setup fix pushed with [skip ci] and no Compile until the lead's sha is merged
Decision: push the NSPredicate fix (68d200fd) with [skip ci] and start no Compile now; start ONE Compile for the three UI tests after the lead's new sha is merged into claude/v15-easy-setup, then send the lead the sha and run id.
Why: the lead's instruction, quoted: "ONE Compile, send sha + run id" (L7674 cross-session message); R-011 limits dispatches while the macOS jam lasts.
Rejected: starting a Compile on 68d200fd before the lead's sha arrives (the lead had asked for one Compile).
Why: the fix's gate had already passed, so the fix was ready to push now.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L7674 tool","f1ed87bd:L7677 agent","f1ed87bd:L7678 agent","f1ed87bd:L7683 agent"],"by":["claude-code"]} -->

## D-1522 Easy-setup's Compile waits for the lead's Compile to end, then runs once on the merged sha
Decision: after merging the lead's e57f47fa and passing check_all, claude/v15-easy-setup pushes once, then starts one Compile on that sha whose last REQUEST.md line is the probe naming the EasySetupUITests tests. The Compile starts only after the lead's Compile 49014851251 has ended.
Why: the lead's instruction: "ONE Compile on that sha whose probe line names your EasySetup UI tests (dispatch after the lead's Compile 49014851251 has ended)."
Rejected: not stated.
Why: no Mac runner run has yet covered the two memory-check UI tests or the no-Mac walk, so this Compile is their first run on the Mac runner.
Rejected: pushing the merged branch before the full local check run finishes, because rule R-003 says local checks must pass before a push, and the 37 commits being pushed are the lead's branch that was just merged in.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L7711 tool","f1ed87bd:L7734 agent","f1ed87bd:L7745 agent"],"by":["claude-code"]} -->

## D-1523 No-Mac walk: the demo notes Mac offers are allowed; a Core test pins the copied strings
Decision: the UI no-Mac walk (AmikaPhoneUITests/EasySetupUITests.swift, `optionalMacLabels`) also allows DemoMode.digestNote and DemoMode.lookLine, the Digest and Camera demo notes that offer the Mac. A Core test, `theNoMacWalkAllowsTheDemosMacOffersWordForWord` in AmikaCore/Tests/AmikaCoreTests/EasySetupTests.swift, reads the UI file and fails if the copied strings differ from the Core constants.
Why: Compile 49017790121 on 2ebd6137 failed the apple job's Probe on testLaterWithNoMacIsLiveOnLiteNotDemo (164.616 seconds) because the Digest demo note named the Mac. UI tests cannot import AmikaCore, so the copies could drift.
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7870 tool","f1ed87bd:L7873 agent","f1ed87bd:L7884 tool","f1ed87bd:L7888 tool","f1ed87bd:L7898 agent","f1ed87bd:L7925 agent","f1ed87bd:L7930 tool"],"by":["claude-code"]} -->

## F-build-1500 Xcode's type checker times out on a chained expression in the iPhone UI tests; Linux cannot see it
Run 47652931773 (b3eb5fb7) did not build: EasySetupUITests.swift:145 gave 'unable to type-check this expression in reasonable time' on a chained map, filter and max. Linux swift cannot compile the iPhone UI tests, so the quick gate passed anyway. Fix: name the lets with explicit types (CGFloat), with no force unwrap. swiftc -parse at /opt/swift/usr/bin/swiftc checks syntax only.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4607 agent","f1ed87bd:L4575 tool","f1ed87bd:L4583 agent"],"by":["claude-code"]} -->

## F-build-1501 Swift 6 rejects one NSPredicate sent to two UI queries in the iPhone UI tests
One `NSPredicate` passed to two XCUI queries (`app.staticTexts.matching(names)` and `app.buttons.matching(names)`) fails the Compile's test build on the Mac with a Swift 6 data-race error: `** TEST BUILD FAILED **`, exit 65 (Compile 47766809809, apple job). Fix: build a new NSPredicate for each query. Linux `swiftc -parse` does not catch this; only the macOS Compile does.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7598 tool","f1ed87bd:L7601 agent","f1ed87bd:L7602 agent","f1ed87bd:L7613 agent"],"by":["claude-code"]} -->

## F-ci-1500 amika-brain test_turn_vectors_are_current fails on the gate's default time zone
The gate run check_all.log (first run, default zone) failed `tests/test_brain_swift.py::test_turn_vectors_are_current` (AssertionError) with `1 failed, 1238 passed, 1 skipped`. The lead reports it passes with `TZ=America/Los_Angeles`; a rerun with that zone was started, and the base commit was not confirmed.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1108 tool","f1ed87bd:L1119 tool","f1ed87bd:L1114 agent","f1ed87bd:L1123 agent"],"by":["claude-code"]} -->

## F-ci-1501 Glass secondary buttons on an opaque card fail contrast
An AmikaButton secondary (Liquid Glass) placed on the opaque Setup card fails the Apple accessibility audit: AUDIT-EASYSETUP [dark-home-setup] 1.73:1 on 'Add my Mac' (probe run 47595983857 on 809a831). Fix: use CardSecondaryButton / AmikaCardButtonStyle (palette text on the palette surface, 44pt minimum height).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2089 tool","f1ed87bd:L2114 agent","f1ed87bd:L2119 agent","f1ed87bd:L2130 agent"],"by":["claude-code"]} -->

## F-ci-1502 Easy setup's iPhone audit must be given the real tab bar frame
Run 47601722382 (24ebeba) failed four audit tests because the helper called AuditRules.handle with tabBar: .zero, so rows under Home's floating glass tab bar were sampled against the glass. Passing tabBar: AuditRules.tabBarFrame(app) fixed the Setup card rows (run 47606132626). Read the tab bar frame before performAccessibilityAudit starts, not inside its handler.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2506 tool","f1ed87bd:L2536 tool","f1ed87bd:L2541 agent","f1ed87bd:L2602 agent"],"by":["claude-code"]} -->

## F-ci-1503 Apple's contrast pass on the notice at accessibilityXXXL does not finish
At accessibilityXXXL, Apple's accessibility audit on the 'Her mind is ready' notice fails with 'Audit failed to complete in time' (code -56) after about 22 to 27 s, even after the screen settles. Probe 47680948323 hit it twice and probe 47686809951 three times, with 0 failures each time. It is an audit that did not finish, not a finding on the screen. The fallback is the pixel measurement (see the decision on this notice).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5026 agent","f1ed87bd:L5296 agent","f1ed87bd:L5337 agent"],"by":["claude-code"]} -->

## F-ci-1504 The CI log keeps only lines tagged AUDIT
The easy-setup placement prints tagged EASY-SETUP never reached the CI log, because the log keeps only AUDIT lines. The placement lines are now tagged AUDIT-EASYSETUP-PLACE, so they show in the log.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4717 agent"],"by":["claude-code"]} -->

## F-ci-1505 Compile probe stops xcodebuild at 31 minutes; a probe can wait about 8 minutes for a runner
Finding: compile.yml's probe step stops xcodebuild at 31 minutes (a sleep, then SIGINT to xcodebuild). Probe 47703472564 waited about 8 minutes for a runner; its apple job then ran about 52 minutes. The log after the stop said the result bundle might be corrupted or the provided path is not a result bundle. Run 47727042386 showed the two Largest tests together (LargestDark 958 s) overrun the stop, so LargestLight was cut off and saved nothing; LargestLight alone took 446 s (run 47737368071). Plan probes with a 31-minute ceiling and one slow test per probe.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L6375 tool","f1ed87bd:L6389 tool","f1ed87bd:L6779 agent","f1ed87bd:L6783 agent","f1ed87bd:L7235 agent"],"by":["claude-code"]} -->

## F-ci-1506 A compile request without the 'probe:' keyword runs no probe
Compile run 47734155969 (467cb77b) ran no test: the log said 'no probe asked'. The request's last line had the test names but not the keyword. Fix: put 'probe:' before the names on the last line, e.g. '... overrun the 31-min stop) probe: AmikaPhoneUITests/...'. compile_probe.py reads only that last line (D-364).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6961 tool","f1ed87bd:L6966 agent","f1ed87bd:L6967 agent"],"by":["claude-code"]} -->

## F-ci-1507 The lead rewrites docs/compile/REQUEST.md's last line on merge; a worker's probe line must stay last
The lead merges a worker's compile request by rewriting REQUEST.md's last line as a lead batch. The worker's probe line must remain the file's last non-empty line, and nothing else in the file may change, or the probe is not read (F-ci-1506, D-364). Checked on claude/v15-easy-setup after merging e57f47fa: the diff against the lead's file was only the probe line, placed last.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L7711 tool","f1ed87bd:L7723 agent","f1ed87bd:L7724 tool","f1ed87bd:L7727 agent"],"by":["claude-code"]} -->

## F-setup-1500 A container accessibilityIdentifier hides its rows' identifiers
Setting .accessibilityIdentifier("setupCard") on the Setup card's container overrode the ids of its rows, so setupLine-* and setupAction-* were never found by UI tests (5 tests failed on d281946, run 47592064825). Fix: the identifier was removed from SetupViews.swift.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1550 agent","f1ed87bd:L1558 agent","f1ed87bd:L1613 agent"],"by":["claude-code"]} -->

## F-setup-1501 Chat keeps turns across launches; a demo test needs a clean Chat
OnboardingUITests' Say hi in another test's onboarding is now a real turn, and Chat keeps turns across launches. The demo test resets the Chat with the UI-test cache arguments so its Say hi reply is the one it checks.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L2200 agent","f1ed87bd:L2208 agent"],"by":["claude-code"]} -->

## F-setup-1502 Home's Setup card and Settings > Setup share one setup sheet
Both cards bound the same setup.sheet, so the card in the hidden tab presented the sheet too and Settings' Add my Mac opened nothing (probe 47610355484 on 9a41a0d: testNewScreensPassTheAudit Light, Dark, LargestLight and LargestDark failed at the setupSheetDone wait). Fix: the sheet is presented only from the selected tab's card (shownSheet in AmikaPhone/Views/SetupViews.swift), with a source check in EasySetupTests.swift.
Unsure (self-check): The claim says all four audit tests failed at the setupSheetDone wait, but the transcript's own account of probe 47610355484 says Dark failed its contrast audit on the 'Her mind is ready' notice; only Light, LargestLight and LargestDark were the sheet-never-opened failures. The transcript: "**Dark:** the contrast audit failed on the "Her mind is ready" notice, which measured 17.62:1 and 7.97:1." (L3079).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L2921 tool","f1ed87bd:L2991 agent","f1ed87bd:L3024 agent","f1ed87bd:L3070 agent","f1ed87bd:L3079 agent"],"by":["claude-code"]} -->

## F-setup-1503 Easy setup taps: 8 to a first reply, 10 to Home (the D-1500 note says 10 and 12)
AmikaCore EasySetupTests has tapsToFirstReply 8 and tapsToHome 10. They were changed in 23ee236 (Health and Camera moved out of first run, saving two taps). The D-1500 note still says 10 and 12, so it is stale; the lead should correct it.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L3463 tool","f1ed87bd:L3465 agent","f1ed87bd:L3466 tool","f1ed87bd:L3493 agent"],"by":["claude-code"]} -->

## F-tests-1500 Easy setup at XXXL: Apple's audit moved Home by a fixed offset (dy 419, then 839)
In the largest-text Easy setup audits, every text on Home shifted by the same offset during the audit: dy=419 dh=0 in run 47629769364 (dark) and dy=839 in run 47632254030 (light). Apple's audit ended with Home at the same place every time: 'Message Amika' at y 500, Talk at y 74, Setup at y 1477.6. Contrast samples therefore read a different page from the screenshot.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4082 tool","f1ed87bd:L4126 agent","f1ed87bd:L4142 agent","f1ed87bd:L4236 agent","f1ed87bd:L4210 agent"],"by":["claude-code"]} -->

## F-tests-1501 setupAction-mind is on Home's short card and inside Show all; firstMatch picks Home's copy behind the sheet
The same identifier `setupAction-mind` is on Home's short Setup card and in the Show all sheet. In run 47632254030 XCUI's firstMatch found Home's copy behind the sheet, and the test failed with 'Failed to not hittable: setupAction-mind Download (36,274.7)' at EasySetupUITests.swift:440; the frame stayed at 274.7 through about 10 sheet drags. Fix: tap whichever copy is hittable, with a bounded wait and no tap by coordinate (58c5b6f).
Unsure (self-check): The note states as fact that firstMatch found Home's copy behind the sheet, but the transcript shows that as the assistant's unproven read, with no screenshot or hierarchy to confirm it. The transcript: "My read is that the test tapped Home's copy, not a sheet button a person can't tap. Not proved: the run printed no screenshot of that moment, and the UI hierarchy file was exported but not uploaded." (L4235, L4239).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["f1ed87bd:L4210 agent","f1ed87bd:L4239 agent","f1ed87bd:L4235 agent"],"by":["claude-code"]} -->

## F-tests-1502 At the largest size her mind's Download is below a lazy Form's fold in the Setup sheet
In run 47635913604 the mind card's Download sat below a lazy Form's fold at the largest text size. The test now waits for her mind card's first row (mindDownloadStatus / mindDownloadStart are in ModelDownloadViews.swift) instead of the Download button (09379da).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4312 agent","f1ed87bd:L4342 agent"],"by":["claude-code"]} -->

## F-tests-1503 A drag under about 10 pt does not move a scroll view
In the easy-setup audit, drags of 4.7 pt and 10 pt moved the page by nothing, and a 107.3 pt drag moved 97.3 pt. The first ~10 pt of a drag go to the scroll view's touch slop. drag() in EasySetupUITests now adds 10 pt.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L4904 agent","f1ed87bd:L4887 agent"],"by":["claude-code"]} -->

## F-tests-1504 Text under the navigation bar fails Apple's contrast audit at accessibilityXXXL; placement cannot clear it
At accessibilityXXXL, Settings > Setup's later groups scroll under the navigation bar. Their texts ('Her mind', 'Ready, on this iPhone.') measured 1.85:1 in Dark, because iOS draws a scroll-edge fade about 145 pt tall there; the same texts measure 17.62:1 in the first group. Rows are about 16 pt apart, so some text always sits in the fade. Not fixed by placement; AuditRules is not widened (D-210).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6392 agent","f1ed87bd:L6393 agent","f1ed87bd:L6410 agent","f1ed87bd:L6420 tool"],"by":["claude-code"]} -->

## F-tests-1505 First-run screens have no tab bar; reading a missing element's frame fails the test
Probe 47693731443 failed the dark test on the mind step's -56 retry: the wait-still check read app.tabBars.firstMatch on a first-run screen, which has no tab bar. Fixed by watching the tab bar only when it exists (`let bar = app.tabBars.firstMatch` with `bar.exists`).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5785 agent","f1ed87bd:L5805 agent"],"by":["claude-code"]} -->

## F-tests-1506 A whole-tree UI query times out at the largest text size
In probe 47719847806 (LargestLight), a check that searched the whole screen for leftovers after OK timed out at EasySetupUITests.swift:812 with 'Failed to resolve query: Timed out while evaluating UI query', and the probe ran past its limit. Fix: read only the notice's text and button, one firstMatch each (7b07e994, run 47727042386 then ran it).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L6685 agent","f1ed87bd:L6733 agent"],"by":["claude-code"]} -->

## F-tools-1500 A pytest run in a plain git worktree with system python fails on aiohttp
Running `python3 -m pytest -q tests/test_brain_swift.py::test_turn_vectors_are_current` in a fresh worktree failed at collection with `ModuleNotFoundError: No module named 'aiohttp'` (tests/conftest.py imports aiohttp). Run amika-brain tests with the gate's own interpreter ($PY in check_all.sh) instead.

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L1121 tool"],"by":["claude-code"]} -->

## F-tools-1501 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-42.

sleep 400; tail -5 <task output file> (unverified) was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done (unverified), run_in_background: true), or read the output file with Read.
Unsure (self-check): The note's title and body say a chained sleep is blocked because it is longer than the Bash limit and cite a sleep 400 refusal, but the transcript shows the block was on sleep 240, which is shorter than the 600 s limit; the trigger is the chained sleep itself, not its length. The transcript: "Blocked: sleep 240 followed by: tail -5" (L5822).

<!-- librarian {"since":"2026-12-12","evidence":["f1ed87bd:L5822 tool"],"missed":["2026-12-12 known_failure","2026-12-12 known_failure"],"by":["claude-code"]} -->

## D-1524 Easy-setup largest-size audit tests: OK re-placed after each audit pass, 900 s budget
Decision: in AmikaPhoneUITests/EasySetupUITests.swift, every audit pass is followed by a restore; the notice's OK is placed again and must be in reach before the tap; the audit tests have a 900 s budget (600 s for each split largest-size part), checked between steps, and a failure lists each step's time. All four auditNewScreens tests share this path.
Why: nightly 49032989540 failed after the audit's second pass moved OK under the tab bar; the slow retry ran every step 3 to 5 times slower, and passing runs took 963 s and 745 s.
Rejected: executionTimeAllowance, because CI runs with test timeouts off.
Why: the test side is at fault, not the app. Before the audit, a scroll of -52 pt brought OK to y 270, well inside the visible area. The audit's own scroll is what left OK under the tab bar, so the notice never stays stuck.
Why the placement check runs again right before the tap: if OK isn't in view and tappable, the test fails at once and prints the frames, instead of waiting twice for 10 seconds.
Why the fix covers all four tests: the light, dark and two largest-size tests run through one shared function, and no other test in the file taps right after an audit without first checking the control can be tapped.
Why a pin test was added: a new AmikaCore test checks that this shape stays in place, and it passes.
Corrected 2026-12-15 by the self-check (L10033, L10092); it said: "Decision: in AmikaPhoneUITests/EasySetupUITests.swift, every audit pass is followed by a restore; the no…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["f1ed87bd:L8113 agent","f1ed87bd:L8114 agent","f1ed87bd:L8135 agent","f1ed87bd:L8160 agent","f1ed87bd:L10033 tool","f1ed87bd:L10092 agent"],"by":["claude-code"]} -->

## D-1525 Easy-setup audit fix probe names two largest-size tests, not three
Decision: the compile probe for the audit fix names testNewScreensPassTheAuditLargestLight and testNewScreensPassTheAuditLargestDark only. The default-size twins are not in the probe; the lead can ask for a second Compile for one.
Why: the three tests together take about 35 minutes, the probe step's limit (compile.yml timeout-minutes 35 at line 82).
Rejected: the three-test probe the lead asked for.
Why the default-size twins are left out of the probe: they run the same code as the two largest-size tests, which together take about 28 minutes in the probe.

**Superseded 2026-12-13:** The two largest-size tests did not fit the probe step: Dark alone took 787 s, and Light was cut off at the 35-minute lim

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["f1ed87bd:L8146 tool","f1ed87bd:L8151 agent","f1ed87bd:L8160 agent"],"missed":["2026-12-13 misled","2026-12-13 misled"],"by":["claude-code"]} -->

## F-ci-1508 Nightly 49032989540: the largest-size easy-setup audit test failed after its second audit pass moved Home
Nightly run 49032989540 failed testNewScreensPassTheAuditLargestLight after 2157 s with XCTAssertTrue failed - OK closes her mind' at EasySetupUITests.swift:888. The second audit pass scrolled Home about 527 pt, so the notice's OK sat under the tab bar (frame 254.7, 796.3, hittable false) and the test tapped it anyway. In the slow retry every step ran 3 to 5 times slower (first screen 342 s instead of 46 s); no single step hung. Passing runs: 963 s (largest light), 745 s (largest dark). The app was not at fault.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8098 tool","f1ed87bd:L8104 agent","f1ed87bd:L8109 tool","f1ed87bd:L8113 agent","f1ed87bd:L8160 agent"],"by":["claude-code"]} -->

## F-ci-1509 executionTimeAllowance does not limit easy-setup UI tests on CI
CI runs with test timeouts off, so Xcode's per-test time limit (executionTimeAllowance) does nothing there. A test time budget has to be checked by the test itself between steps.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8160 agent"],"by":["claude-code"]} -->

## F-ci-1510 Compile 49022813092 on 2fe6ff78 is green for the no-Mac walk and memory tests
Compile run 49022813092 on commit 2fe6ff78 succeeded for the no-Mac walk and the memory tests on the Mac runner. The easy-setup audit fix that followed (a749cf09, code 582373f3) still needs the lead's single probe Compile for testNewScreensPassTheAuditLargestLight and testNewScreensPassTheAuditLargestDark.

<!-- librarian {"since":"2026-12-13","evidence":["mcp-2026:C1 agent"],"by":["agent"]} -->

## D-1526 The notice's restore and tap re-place it only when it has moved (placeIfMoved)
Decision: after each audit pass the notice's restore calls placeIfMoved, which waits until the page is still, then places the notice only if it has left the clear zone. The same check runs before the tap; OK must be hittable, or the test fails at once. No audit rule is loosened.
Why: the Light largest-size run hit the probe's 35-minute limit after full re-placements cost 25 s or more each, and over 2 minutes on the slow runner, even when nothing had moved.
Rejected: a full place() on every audit pass (582373f3), which made the Light run exceed the probe's 35-minute limit.
Why: the wait for stillness is so a page still scrolling isn't taken as placed, since the single frame read would otherwise count a moving notice as placed.
Why: the check is cheap when nothing has moved: it costs one quick check, rather than a full re-placement that took 25 s or more (over 2 minutes on the slow runner).

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["f1ed87bd:L8306 agent","f1ed87bd:L8312 agent","f1ed87bd:L8327 agent","f1ed87bd:L8332 agent","f1ed87bd:L8311 agent"],"by":["claude-code"]} -->

## D-1527 Easy-setup's compile probe names testNewScreensPassTheAuditLargestLight alone
Decision: the probe line in docs/compile/REQUEST.md was changed to name the three Light largest-size tests (FirstRun, Notice, Setup) instead of testNewScreensPassTheAuditLargestLight alone; the Dark three are left for a second probe. Dark had already passed on the placeIfMoved code (787 s).
Why: Compile 49050320424 hit the probe step's 35-minute limit while the two largest-size tests ran together; Dark took 787 s.
Rejected: keeping the two-test probe from D-1525 (D-1525).
Why: the three-part split (commit df36c04a, pushed as 440f0f9e) gives each test its own step, and all six tests would likely not fit the 31-minute probe limit.
Corrected 2026-12-15 by the self-check (L10199); it said: "Decision: the probe line in docs/compile/REQUEST.md names testNewScreensPassTheAuditLargestLight only; Dark has already passed on the placeIfMoved code. Why: Compile 49050320424 hit the probe step's 35-minute limit while the two largest-si…"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["f1ed87bd:L8322 agent","f1ed87bd:L8323 agent","f1ed87bd:L8332 agent","f1ed87bd:L10199 agent"],"by":["claude-code"]} -->

## F-ci-1511 Compile 49050320424 on 4dc869a8 cancelled: the probe step timed out at 35 minutes; the Dark largest-size audi
Compile 49050320424 on 4dc869a8 (claude/v15-easy-setup): build steps and core-mac succeeded. The probe step ran testNewScreensPassTheAuditLargestDark and then testNewScreensPassTheAuditLargestLight. Dark passed in 787.124 s. Light was cut off when the probe step hit its 35-minute limit: "The action 'Probe (the iPhone UI tests the request's last line names, if any)' has timed out after 35 minutes." The run ended cancelled; the job's 60-minute limit then ran out too. Placement calls that re-read every text's frame and wait for rest cost 25 s or more each, and over 2 minutes on the slow runner, even when nothing had moved. Not a proof of the fix. CI simulator only; a real phone: not measured.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8276 tool","f1ed87bd:L8281 tool","f1ed87bd:L8291 tool","f1ed87bd:L8295 agent","f1ed87bd:L8297 tool","f1ed87bd:L8332 agent"],"by":["claude-code"]} -->

## D-1528 Easy-setup largest-size placement: snapshot reads, waits only after a move, 900 s budget, Light alone in the probe
Decision: EasySetupUITests places the notice from one frame snapshot, waits only after it has moved, prints TIMING lines, and the largest-size Light audit is split into two parts (notice and setup), each failing past 600 s with a 500 s target. The compile probe names both Light parts: testNewScreensPassTheAuditLargestLightNotice and testNewScreensPassTheAuditLargestLightSetup.
Why: Lead's read of cancelled Compile 49050320424: LargestDark passed in 787 s, and both Largest tests cannot fit the 31-minute probe stop together. The lead said to split the test if Light still needs more than 15 minutes after the fix.
Rejected: asking for a longer probe step (the lead's line was a split, not a longer stop).
Why: The lead's read of the 150 s per placement was the cause to find. The likely cause is the edge check querying each text's and button's position separately, about 50 queries per round while the notice was up; this is a best explanation, not yet confirmed on a Mac. The fix reads every position from one snapshot of the screen.
Why placement waits only after it has scrolled: each "wait until the page stops moving" costs at least 6 s, so a notice that didn't move costs one wait instead of three.
Why TIMING lines are printed: they show how each placement's time splits between waiting, reading the screen and scrolling, against the lead's 20 s target per placement.
Corrected 2026-12-13 by the self-check (L8685, L8631); it said: "Decision: EasySetupUITests places the notice from one…

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["f1ed87bd:L8352 tool","f1ed87bd:L8344 agent","f1ed87bd:L8435 agent","f1ed87bd:L8355 agent","f1ed87bd:L8685 agent","f1ed87bd:L8631 agent"],"by":["claude-code"]} -->

## F-tests-1507 Easy-setup notice placement at XXXL: about 150 s per place or restore (suspected per-element frame queries)
In Compile 49050320424 (4dc869a8) the lead read each place or restore of Home's notice at accessibilityXXXL as taking about 150 s. Suspected cause: clearTheEdges read each text's and button's frame with a separate query, about 50 per round. Fix in 32aa074f: frames come from one snapshot, waits run only after a move, TIMING lines print per step. Not confirmed until a Mac run prints the TIMING lines.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8352 tool","f1ed87bd:L8361 tool","f1ed87bd:L8371 tool","f1ed87bd:L8426 agent"],"by":["claude-code"]} -->

## F-tests-1508 Easy-setup largest-size audit: one screen read per placement cut the notice time, but waiting for stillness and the setu
Compile 49059247519 on ff1604d2 (code 32aa074f; CI simulator, not a phone): testNewScreensPassTheAuditLargestLight passed in 862.8 s (budget 900 s, target 600 s). Reads from one snapshot take 0.1 to 1.2 s. In that run no frame moved during any wait (no 'moved' line at all), so the app kept still; the cost was the test's own 6 s quiet after each scroll. Notice placement was 58.3 s, 44.1 s of it waiting for stillness; setup card part 2 was 102.2 s, 47.7 s waiting. Handled in ec1f2603 (split into two parts, 2 s rest after the test's own drag) and 4cc3bff4 (waits and auditInGroups read from one snapshot). Not confirmed until the next Compile prints the TIMING lines.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["f1ed87bd:L8521 tool","f1ed87bd:L8530 agent","f1ed87bd:L8539 agent","f1ed87bd:L8557 tool","f1ed87bd:L8563 tool","f1ed87bd:L8631 agent","f1ed87bd:L8695 agent"],"by":["claude-code"]} -->

## D-1529 Easy-setup largest Light audit: split into two parts, 2 s rest after the test's own drag, one-snapshot frame reads
Decision: AmikaPhoneUITests/EasySetupUITests.swift runs the largest-size Light audit as two tests, testNewScreensPassTheAuditLargestLightNotice (first-run screens, Home and the notice) and testNewScreensPassTheAuditLargestLightSetup (Home's setup card and Settings > Setup, which taps through first run and closes the notice unaudited). Each fails past 600 s with a 500 s target. After the test's own drag, waitStill rests 2 s; the first wait after a page appears keeps 6 s. waitStill and auditInGroups read frames from one snapshot, with a printed fallback to per-element reads when positions disagree. The audit rules and their tolerances are unchanged.
Why: Compile 49059247519 passed in 862.8 s against a 900 s budget, 37 s of margin, and no frame moved during any wait; the lead said to split the test rather than widen the budget.
Rejected: an ignore rule or a wider tolerance (the lead's terms: 'No ignore rule and no wider tolerance to get there').
Why the 2 s rest is safe to try: if a late 25 to 32 pt shift gets through, the rule is to go back to 6 s for that placement, not widen a tolerance.
Why the wait is shortened to 2 s: the log line for a moving watched element never appeared in the green run, so the app stood still the whole time. The 6 s stillness demand was after every scroll the test made, and a placement made 3 to 7 scrolls; for the notice, that waiting was 44 s of its 58 s.

**Superseded 2026-12-15:** Task #5 (largest-size audit tests under 300 s each) replaces the two-part split with a 500 s target; the new decision ad

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["f1ed87bd:L8547 agent","f1ed87bd:L8579 tool","f1ed87bd:L8631 agent","f1ed87bd:L8695 agent"],"by":["claude-code"]} -->

## F-ci-1512 Largest-Light easy-setup audit split: both parts pass on Compile 49065149830; placements still over 20 s
Compile 49065149830 on 791e2b3e is green (apple and core-mac). testNewScreensPassTheAuditLargestLightNotice passed in 385 s and testNewScreensPassTheAuditLargestLightSetup in 497 s (target 500 s; the split test was 863 s before). Four placements were over the 20 s target: notice 35.7 s, closing the notice in the setup part 38.8 s, first setup card part 22.9 s, second setup card part 33.3 s. No element needed the old one-by-one search, and no 2 s wait let a late shift through. Cause: the page must move 120 to 960 pt, but each drag moves at most 300 pt and costs about 2.6 s, plus 2 s rest and reads. The first wait after a page appears adds 6 s. Shorter reads (0.2 s each) are no longer the cost.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8920 tool","f1ed87bd:L8925 agent","f1ed87bd:L8930 tool","f1ed87bd:L8940 agent"],"by":["claude-code"]} -->

## D-1530 Setup split: no further change now; tripwire at 550 s twice
Decision: No new sha for the largest-size Setup audit split now. If a nightly shows either testNewScreensPassTheAuditLargestLight part over 550 s twice, the placement gets one drag of the whole distance.
Why: the lead: "a drag plus 2 s of quiet, and a 6 s first wait after a reveal. That is a measured cause, not a tolerance, and another sha for fewer, longer drags risks new movement for about a minute of CI."
Rejected: a further sha with fewer, longer drags now.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L8961 tool","f1ed87bd:L8964 agent","f1ed87bd:L9002 agent"],"by":["claude-code"]} -->

## D-1531 Task #4 (Show all sheet at XXXL, Mac section) follows the lead's ruling
Decision: Merge the lead first; write a failing test before any fix; run the audit in the open with no new ignore rule; print measured heights or clips as MEASURE lines; run the full gate; push with a [skip ci] head; send the sha to the lead, who confirms ONE Compile with the probe named. If the sheet fits at XXXL, say so with the measurement and close it.
Why: The lead's direction in the cross-session message: 'If the sheet turns out to be fine at XXXL, say so with the measurement and close it; do not invent work.'

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9054 agent"],"by":["claude-code"]} -->

## F-setup-1504 Home's Show all sheet: the existing XXXL test does not measure the Mac section
testHomesSetupCardIsShortAtTheLargestSize (AmikaPhoneUITests/EasySetupUITests.swift:895) opens Show all with `setupCardShowAll` (AmikaPhone/Views/SetupViews.swift:74) at the largest text size and taps Add my Mac, but it never audits the sheet or measures the Mac section's height or clipping.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9074 agent","f1ed87bd:L9079 agent"],"by":["claude-code"]} -->

## D-1532 Home's Show all sheet Mac section is audited at accessibility XXXL in the open
Decision: the two new tests in AmikaPhoneUITests/EasySetupUITests.swift audit Home's Show all sheet's Mac section from 'Mac (optional)' to Add my Mac at the largest text size, with no firstGroupOnly. Round 2 allows one exception, by geometry only: a contrast failure crossing the sheet's navigation bar's lower edge is set aside as AUDIT-IGNORED with its ratio and frame. They print MEASURE lines for each part's frame and the section's height, in Light and Dark, with a 600 s budget each.
Why: the lead's Task #4 ruling (D-1531). The existing XXXL test never audited the sheet or measured the Mac section (F-setup-1504).
Corrected 2026-12-15 by the self-check (L10124); it said: "Decision: the two new tests in AmikaPhoneUITests/EasySetupUITests.swift audit Home's Show all sheet's Mac section from 'Mac (optional)' to Add my Mac at the largest text size, with no firstGroupOnly and no ignore. They print MEASURE lines …"

<!-- librarian {"since":"2026-12-13","updated":"2026-12-15","evidence":["f1ed87bd:L9160 agent","f1ed87bd:L9175 agent","f1ed87bd:L9193 agent","f1ed87bd:L9210 tool","f1ed87bd:L10124 tool"],"by":["claude-code"]} -->

## D-1533 Task #4 Show all Mac-section audit stays on the ce1639ba base until the lead's Watch fix
Decision: Task #4 (9908e87a, pushed with [skip ci]) is built on ce1639ba. The lead's newer head fdfd29cb is not merged, and no Compile is requested until the lead sends the fix sha for the Watch device build failure; then the fix is merged, the gate run, and one Compile requested with the probe.
Why: the lead's message: "Merge the lead's fix sha instead; I send it when its gate is through. ... Until then, build Task #4 on what you have and request no Compile." The lead's run 49073528519 on ce1639ba was red at the Watch device build.
Rejected: merging fdfd29cb as first asked (merge 617f841e was made, then reset away unpushed, after the lead's correction).

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9280 agent","f1ed87bd:L9290 agent","f1ed87bd:L9317 tool","f1ed87bd:L9320 agent","f1ed87bd:L9328 agent","f1ed87bd:L9341 agent","f1ed87bd:L9396 agent","f1ed87bd:L9401 agent"],"by":["claude-code"]} -->

## F-build-1502 Watch device build (arm64_32) fails on a decimal literal over 2,147,483,647
Lead's Mac run 49073528519 on ce1639ba is red at 'The Watch app for a real Watch (device build, arm64_32)': a decimal literal over the Watch's 32-bit Int in ./AmikaCore/Sources/AmikaCore/BrainCare.swift, so any Compile on a tree holding ce1639ba or later fails that step. The lead's fix adds lint_int32_literals.py to check_all: a decimal literal over 2,147,483,647 in Watch-compiled Swift needs a 64-bit type on its line.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9317 tool"],"by":["claude-code"]} -->

## D-1534 Show all Mac-section test: measure before the audit
Decision: in the Show all Mac-section test, the measure (place each part, print its frame, height and whether it is clipped) runs before the contrast audit, and Add my Mac is checked hittable before the audit too. AmikaCore EasySetupTests pins that order.
Why: Compile 49082925229 stopped at the audit and printed no MEASURE line, so the Mac section's position and size were not measured.
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9586 agent","f1ed87bd:L9587 tool","f1ed87bd:L9591 agent"],"by":["claude-code"]} -->

## F-ci-1513 Compile 49082925229 on c63634ca: both Show all Mac-section tests failed at the contrast audit on the 'Apple Watch' headi
Compile 49082925229 (claude/v15-easy-setup at c63634ca) ran core-mac success and apple failed at the Probe step. testShowAllsMacSectionPassesTheAuditAtTheLargestSizeLight failed in 166.974 s and ...Dark in 181.997 s, against a 600 s budget. Both stopped at the audit: 'Contrast failed | label='Apple Watch' id='' frame=(40.66666793823242, 31.33333396911621, 217.6666717529297, 125.33333587646484)'. Measured 3.27:1 in Light and 4.92:1 in Dark. The heading crosses the sheet's top bar. The audit ran before the measure, so no MEASURE line printed.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9555 tool","f1ed87bd:L9559 agent","f1ed87bd:L9569 tool","f1ed87bd:L9586 agent"],"by":["claude-code"]} -->

## D-1535 Show all at XXXL: a contrast failure on an element crossing the top bar's lower edge is set aside, by geometry only
Decision: AmikaCore/Sources/AmikaCore/AuditBarEdge.swift (commit d40e3e25) sets aside, and logs as AUDIT-IGNORED with its measured ratio and frame, only a contrast failure on an element whose frame crosses the sheet's navigation bar's lower edge (top < edge - 0.5 and bottom > edge + 0.5). The whole audit still runs. Only the Show all test uses it; AmikaCore pins one caller and contrast only, with no label check. An element wholly below the edge still fails.
Why: the lead's ruling after Compile 49082925229: one exception, by geometry only. Text under the bar is blurred by the system bar's fade (measured 3.27:1 light, 4.92:1 dark on the part under the bar).
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9618 tool","f1ed87bd:L9621 agent","f1ed87bd:L9667 agent","f1ed87bd:L9683 agent","f1ed87bd:L9690 tool","f1ed87bd:L9707 agent","f1ed87bd:L9713 tool","f1ed87bd:L9716 agent"],"by":["claude-code"]} -->

## D-1536 Show all's Mac section measures before it audits
Decision: in the Show all Mac-section test, the measurement and its asserts run before the audit, and Add my Mac is placed again before its tap (commit a2add505, local, with [skip ci]). AmikaCore pins the order.
Why: Compile 49082925229 stopped at the audit (the Watch row's title across the sheet's navigation bar edge, the decision (b) limit) and printed no MEASURE line.
Rejected: not stated.
Why the commit stays local for now: the project rule is that tests pass before a push, so it is pushed with `[skip ci]` only once the full test run passes.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["f1ed87bd:L9606 agent","f1ed87bd:L9607 tool"],"by":["claude-code"]} -->

## F-tests-1509 Show all title under the top bar at XXXL is blurred by the bar's fade
At the largest text size, a title passing under Show all's top bar while scrolling is blurred by the system bar for that moment. Measured on the part under the bar: 3.27:1 light, 4.92:1 dark. Recorded as a known issue (docs/KNOWN_ISSUES.md). Related: F-tests-1504.

<!-- librarian {"since":"2026-12-13","evidence":["f1ed87bd:L9618 tool","f1ed87bd:L9707 agent"],"by":["claude-code"]} -->

## F-ui-audit-1500 Nightly 49441321361: largest-size Light audits over the 600 s budget, and a failed terminate cascades
Nightly run 49441321361 on lead 90dcb22e: apple (rest) job 152191380707 was cancelled at 115 min. testNewScreensPassTheAuditLargestLightNotice failed at 628.462 s (budget 600): home-notice-again placement took 109.8 s (drag 9.9 s, snapshot 0.5 s, still 49.2 s). Its retry failed at 60.276 s with `Failed to terminate com.yourname.amikawatch`, and testNewScreensPassTheAuditLargestLightSetup then failed at 1322.283 s, its tap placement alone 213.4 s. Passing run 49065149830 finished the Light notice test in 385 s. Per-element frame reads cost about 150 s per placement, so placements now read one snapshot.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L9827 tool","f1ed87bd:L9831 tool","f1ed87bd:L9855 tool","f1ed87bd:L9860 agent","f1ed87bd:L9866 tool","f1ed87bd:L9876 tool","f1ed87bd:L9886 tool"],"by":["claude-code"]} -->

## D-1537 Easy-setup largest-size audits: three parts, 300 s target, budget at every screen, teardown ends the app
Decision: AmikaPhoneUITests/EasySetupUITests.swift runs the largest-size audits as three parts: testNewScreensPassTheAuditLargestLightFirstRun, testNewScreensPassTheAuditLargestLightNotice and testNewScreensPassTheAuditLargestLightSetup. Placement reads the window, tab bar, span and zone from one snapshot. The budget is 600 s to fail and a 300 s target, checked at every screen, including tapped-through ones. tearDown ends the app the test launched and prints its time.
Why: nightly 49441321361 showed the largest-size Light audits over the 600 s budget, and a "Failed to terminate" cascaded into the next test, which then took 1322 s. Per-element frame queries cost seconds each on the runner.
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10092 agent","f1ed87bd:L10106 agent","f1ed87bd:L10133 tool","f1ed87bd:L10153 agent"],"by":["claude-code"]} -->

## D-1538 Show all Mac-section zone left unchanged pending the lead's ruling on its bottom edge
Decision: Task #4's zone is not changed by the agent. The lead rules whether the zone's bottom stays at the tab bar (708) or uses the sheet's own bottom edge (about 840). The agent recommends the sheet's edge, and only if the same run confirms the tab bar is hittable while the sheet is up; otherwise the test fails.
Why: changing where the zone ends changes what the audit is judged by, so the agent asked the lead to rule rather than decide it.
Rejected: moving the zone bottom to 840 on the agent's own judgement, because it would change the audit's pass criteria without the lead's ruling.
Why: The Show all test from Task #4 failed in Compile `49596890056` (light 231 s, dark 271 s). The Mac section measures 392 pt, which fits in the 563 pt audit zone, but the sheet won't scroll it any higher: it ends at y 804 while the zone ends at 708. The zone's bottom edge comes from Home's tab bar, which sits behind the large sheet, so the audit and MEASURE lines never ran.
Unsure (self-check): The note says the sheet's edge is used only if the run confirms the tab bar is hittable while the sheet is up, but the transcript says the sheet's edge is chosen if the tab bar is covered, and the test fails if the bar is hittable while the sheet is up, so the condition is reversed. The transcript: "fails if the bar is hittable while the sheet is up" (L10285).

**Superseded 2026-12-15:** The lead ruled (b) after Compile 49596890056: the sheet's own floor while it covers the tab bar. The new decision is the

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["f1ed87bd:L10285 agent","f1ed87bd:L10303 agent"],"by":["claude-code"]} -->

## F-ci-1514 Compile 49596890056 on 02c78ec3: Show all XXXL Mac-section tests failed at the measure placement, zone ends at the tab b
Compile 49596890056 on claude/v15-easy-setup at 02c78ec3 (code df36c04a not in it): core-mac success; apple failed at the Probe step. testShowAllsMacSectionPassesTheAuditAtTheLargestSizeLight failed in 231.104 s and ...Dark in 271.055 s. Both failed at EasySetupUITests.swift:456: 'XCTAssertTrue failed - <theme>-xxxl-show-all-mac-measure: 412.0...803.9999999999999 not in 145.0...708.0'. The tab bar frame is (0.0, 791.0, 402.0, 83.0); the sheet's Mac section ends at y 804 while the zone ends at 708, so the section cannot be placed in the zone. Light placement took 126.7 s (drag 40.7 s, snapshot 0.3 s, still 72.5 s). The audit and the MEASURE lines never ran. Not measured: the same test on df36c04a.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10267 tool","f1ed87bd:L10276 tool"],"by":["claude-code"]} -->

## D-1539 Show all at the largest size: the sheet's own floor while it covers the tab bar (lead's ruling b)
Decision: inside Show all, while the large sheet covers Home's tab bar, the clear zone ends at the sheet's own floor (the window's bottom less the 34 pt home indicator, no band). Otherwise the zone stays at the tab bar's top less the band (791 − 83). The Show all test first checks that the tab bar is not hittable under the sheet and that no bar sits at the sheet's bottom edge; if a bar is found there, its band applies again. While the sheet is up, the audit treats the screen as having no tab bar (added by the agent beyond the lead's ask), so contrast failures over the covered bar are not set aside. Code: AmikaCore/Sources/AmikaCore/AuditZone.swift, commit 78d20a17.
Why: the lead's ruling (b) after Compile 49596890056: the Mac section ended at y 804 and could not scroll higher, while the zone ended at 708 (Home's tab bar behind the sheet).
Rejected: moving the zone bottom to 840 on the agent's own judgement, because it would change the audit's pass criteria without the lead's ruling.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10322 tool","f1ed87bd:L10359 agent","f1ed87bd:L10392 agent","f1ed87bd:L10408 agent"],"by":["claude-code"]} -->

## D-1540 While Show all's sheet covers the tab bar, the audit zone ends at the sheet's own floor (window…
Decision: while Show all's sheet covers the tab bar, the audit zone ends at the sheet's own floor (window bottom minus 34, no band), implemented as AuditZone.bottom in AmikaCore. If a bar is found at the sheet's bottom edge, the old band applies again. Every other screen keeps the limit of 708.
Why: the Mac section ends at y 804, so it did not fit the old zone limit of 708. Compile 49632014130 confirmed it: the section runs 412 to 804 and fits the zone ending at 840, and Show all Dark passed in 586 s.
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10412 agent","f1ed87bd:L10433 agent","f1ed87bd:L10539 agent","f1ed87bd:L10557"],"by":["claude-code"]} -->

## D-1541 While the Show all sheet is up, the contrast audit treats the screen as having no tab bar
Decision: while the Show all sheet is up, the contrast audit treats the screen as having no tab bar.
Why: without this, contrast failures on elements over the covered tab bar would be set aside, which loosens an audit rule. The agent added this beyond the lead's ruling and offered to revert it; the lead accepted it ("accepted, including the tab bar handle at .zero while the sheet is up").
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10433 agent","f1ed87bd:L10471 tool"],"by":["claude-code"]} -->

## D-1542 Do not push to claude/v15-easy-setup (head 65cf99b6, code 78d20a17) until the lead has rules on…
Decision: do not push to claude/v15-easy-setup (head 65cf99b6, code 78d20a17) until the lead has rules on Setup's 527 s time.
Why: the lead's message: "Keep the branch still." and later "The branch stays still until you say." (sent by the agent after Compile 49632014130).
Rejected: not stated.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10495 agent","f1ed87bd:L10539 agent"],"by":["claude-code"]} -->

## F-ci-1515 From the lead's message: GitHub's macOS runners are scarce; when five are queued, a job that gets…
From the lead's message: GitHub's macOS runners are scarce; when five are queued, a job that gets no runner in 15 min is cancelled. A cancel is not a test failure; the lead re-runs the job.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10493 tool"],"by":["claude-code"]} -->

## F-ui-audit-1501 Compile 49632014130 on ebdfce67 (code 78d20a17): the apple job failed only at the Probe step,…
Compile 49632014130 on ebdfce67 (code 78d20a17): the apple job failed only at the Probe step, which hit its 35-minute limit. Four tests passed: LightFirstRun in 189 s, LightNotice in 248 s, LightSetup in 527 s, Show all Dark in 586 s. Show all Light was cut off and is not measured. xcodebuild ran the tests in name order, not in the probe line's order, so Show all Light ran last. core-mac was cancelled. No test failed.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10517 tool","f1ed87bd:L10525 tool","f1ed87bd:L10534 tool"],"by":["claude-code"]} -->

## F-ui-audit-1502 In Compile 49632014130, LightSetup took 527 s, over its 300 s target
In Compile 49632014130, LightSetup took 527 s, over its 300 s target. AuditRules.evidence() reads every element one by one before each audit pass, 4 to 24 s per pass (about 107 s in total), while the audit calls took 0.7 to 4 s. Tapping through to Home took 115 s. Each placement on screen took 20 to 35 s (home-notice-tap 21.7 s, home-setup-1 20.2 s against a target of 20 s; waits for stillness were about 14 s of each). The agent's options to the lead: (1) snapshot evidence, estimated about 420 s, not measured; (2) split Setup, which needs a change to the Settings-skip rule; (3) leave the taps as they are.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10534 tool","f1ed87bd:L10525 tool","f1ed87bd:L10558 agent"],"by":["claude-code"]} -->

## D-1543 Largest-size Show all and Setup audits: 480 s bar per test, probed in two steps
Decision: each largest-size audit test must finish within 480 s on CI, with the same screens and checks (lead's ruling). Probe 1 (docs/compile/REQUEST.md, line added in 2bd0cc03) names the two Show all tests at the largest size, Light and Dark. Probe 2, a separate [skip ci] sha sent after probe 1 is green, names testNewScreensPassTheAuditLargestLightSetup alone. Each probe's named tests stay under about 25 minutes in total.
Why: the lead's message: LargestLightSetup took 527 s, over the 480 s bar, and Show all's Dark test took 586 s in the last run.

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10564 tool","f1ed87bd:L10651 agent","f1ed87bd:L10652 tool"],"by":["claude-code"]} -->

## D-1544 Easy-setup placement: one drag per round, rest wait skipped when unchanged, evidence frames from one snapshot
Decision: placement makes one combined drag per round to centre the group and clear the edges; the rest wait is skipped while the frame tree matches the last rest read, and any drag resets it; the shared evidence walk reads frames from one snapshot (evidenceFramesOnMain in AmikaPhoneUITests/AuditRules.swift), with the old one-element-at-a-time read kept as a fallback.
Why: the evidence walk cost 4 to 24 s per audit pass, about 107 s in the Setup test, against the lead's 480 s bar (agent's measurement, L10665).
Approved: the lead approved the shared AuditRules.swift change (L10771); it is in commit 9124e8e8, not pushed.
Why the shared evidence change is in its own commit: the lead asked that the commit message name `AuditRules` as shared, and the commit does so.
Why the old per-element read stays as a fallback: a new UI test reads both ways on one screen in the same run and checks that they match.
Why the lead's bar is 480 s per test with 300 s as the target to report against: the lead set both when approving the changes, and kept Setup as one test.
Why nothing is pushed yet: the full gate is running on the two commits on a clean build; push waits until the gate passes and no run is in progress on the branch.
Why a second probe runs the Light Setup test on its own: it runs only after the two Show all tests pass, and whether each test finishes under 480 s is not measured until the lead's Compile.

<!-- librarian {"since":"2026-12-15","updated":"2026-12-15","evidence":["f1ed87bd:L10665 agent","f1ed87bd:L10641 tool","f1ed87bd:L10617 agent","f1ed87bd:L10771 agent","f1ed87bd:L10733 agent","f1ed87bd:L10775 agent"],"by":["claude-code"]} -->

## D-1545 Easy-setup rest wait: two equal snapshots end it
Decision: the rest wait ends when two successive snapshot reads 0.5 s apart show the same frames for the watched elements and the tab bar; the 600 s ceiling stays; the old fixed quiet (2 s after a drag, 6 s on a first wait) is removed.
Why: the lead's ruling after Compile 49632014130, where each wait took 14 to 28 s and no frame changed during the waits in the earlier run (doc comment in EasySetupUITests.swift, L10734).

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10733 agent","f1ed87bd:L10771 agent"],"by":["claude-code"]} -->

## F-testing-1500 swiftc -parse checks UI test Swift files on Linux
`/opt/swift/usr/bin/swiftc -parse AmikaPhoneUITests/AuditRules.swift` runs on this Linux PC and prints OK when the file parses. It does not compile the UI test target; AmikaPhoneUITests compiles and runs only on the macOS CI runner (Compile probes and ci.yml).

<!-- librarian {"since":"2026-12-15","evidence":["f1ed87bd:L10696 agent","f1ed87bd:L10707 agent"],"by":["claude-code"]} -->
