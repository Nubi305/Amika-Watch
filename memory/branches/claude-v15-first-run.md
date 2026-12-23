---
title: Notes from branch claude/v15-first-run
type: branch-notes
branch: claude/v15-first-run
---
# Notes from branch `claude/v15-first-run`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-12200 First run offers her look once, after the greeting
Decision: First run offers her look once, after the greeting: step `look` (skippable with Later, hidden when a pack is already kept). Until a pack is kept, Home shows HerLookHomeCard. One .zip Files picker serves setup, Home and Settings.
Why: The brief's build 23 install on 2026-12-19: "This is not the right art." A fresh install showed the built-in stand-in and the app had no step to add her real look.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L263 agent","fe57f5e4:L368 agent","fe57f5e4:L416 agent","fe57f5e4:L436 agent"],"by":["claude-code"]} -->

## D-12201 Her mind's download says what it waits for
Decision: Her mind's download states each thing it waits for: Wi-Fi only unless cellular is allowed for this download; a Low Power Mode pause has no action and reads as going on by itself (iOS holds it).
Why: The brief: her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved, and the screen did not say it was waiting for Wi-Fi.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L452 agent","fe57f5e4:L463 agent"],"by":["claude-code"]} -->

## D-12202 Her look's import moves into Settings > Appearance
Decision: Her look's import moves to Settings > Appearance under HerLookText.title. The drawn-face row now reads 'Stand-in look'. AmikaArtSettingsSection is removed from the Her Mind group.
Why: The brief says the person did not find Import Her Art, which it places in Settings > Appearance; the code had it in Her Mind's group.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L381 agent","fe57f5e4:L405 agent"],"by":["claude-code"]} -->

## F-install-12200 Her mind's cellular download is held unless the cellular switch is on
ModelDownloads.swift allows cellular only when the `cellular` switch is on. On the build 23 TestFlight install (2026-12-19) her mind sat at "Downloading her mind: 0% of 2.5 GB" on 5G and never moved; the screen did not say it was waiting for Wi-Fi.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L33 tool","fe57f5e4:L66 tool"],"by":["claude-code"]} -->

## D-12203 Network kind for her mind's download comes from the interfaces NWPathMonitor reports
Decision: the download's network kind is read from the interfaces NWPathMonitor reports, not from the expensive flag, so 5G that iOS does not mark as expensive is no longer counted as Wi-Fi.
Why: likely cause of build 23's '0% of 2.5 GB': 5G was counted as Wi-Fi, so the download sat waiting for Wi-Fi. Not confirmed on a device; not measured on the iPhone 17 Pro Max.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## D-12204 Her look is an optional first-run step; Home card repeats it until a pack is kept
Decision: the first run offers her look once, after the greeting, only when no art pack is kept. Later skips it; 'Add her look' opens the Files picker filtered to .zip and goes through ArtPackSync.importPack. Home shows a stand-in card with Add her look and Don't show again; it goes away once a pack is kept. Import Her Art lives under Settings > Appearance.
Why: docs/briefs/first-run.md step 1 and step 2 (the first-run brief). Not further stated.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## D-12205 Cellular download always asks first, with its size
Decision: 'Download on cellular (2.5 GB)' always asks first, with the size. Accepting turns the cellular switch on for this download only; a running Wi-Fi-only transfer resumes on the cellular session.
Why: not stated for this exact rule; the existing file header cites App Review 4.2.3(ii) and says Settings asks before it starts.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L563 tool","fe57f5e4:L1360 agent"],"by":["claude-code"]} -->

## F-ci-12200 compile_probe.py refuses a probe line with more than 6 names
`python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md` returned `probe refused: a probe runs at most 6 names, this one has 7`. Split the line into two probe lines of at most 6 names each.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L943 tool","fe57f5e4:L947 agent"],"by":["claude-code"]} -->

## F-tests-12200 A made-up art pack left on the simulator removes the look step from later walks
`-AmikaUITestFullBodyPack` (used by FirstRunUITests and HomeFullBodyUITests) leaves a made-up pack on the simulator. Once a pack is kept, the first-run walks do not show her look step; the walks now take that step only when it is offered. Probe run 50578625704 failed with `XCTAssertTrue failed - the step 'Her look' did not show`. Run the look-step UI tests before any test that installs that pack.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1199 agent","fe57f5e4:L1201 tool","fe57f5e4:L1209 agent","fe57f5e4:L1260 agent"],"by":["claude-code"]} -->

## F-tests-12201 art/test_layers_pose.py:465 speed margin test failed once on an unrelated change
The gate failed once at `art/test_layers_pose.py:465` with `assert 0.053 < (0.042 * 1.25)` (per[True] 0.053, per[False] 0.042). Nothing under art/ had changed; a full re-run passed (ALL PASSED). Timing tests on this runner are noisy; re-run the gate once before treating such a failure as real.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1100 tool","fe57f5e4:L1103 agent","fe57f5e4:L1132 tool"],"missed":["2026-12-20 known_failure"],"by":["claude-code"]} -->

## F-ui-probes-12200 Accessibility identifier on a stack is copied to every child
A SwiftUI `.accessibilityIdentifier("herLookCard")` on a stack was given to every text and button inside it, so `herLookCardLine` was not found. Fix: `.accessibilityElement(children: .contain)` before the identifier, which makes the card its own container. Seen in probe run 50571298163 (fix in commit 77dbdfb).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1038 agent","fe57f5e4:L1040 tool","fe57f5e4:L1045 agent"],"by":["claude-code"]} -->

## F-ui-probes-12201 iOS 26's file picker closes with an X, not Cancel
In the Files picker opened by 'Add her look' (iOS 26), the close control is an X, not a Cancel button. UI tests close it by tapping Cancel if present, else `Close`, else a swipe down. Seen in probe run 50571298163.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1077 agent","fe57f5e4:L1078 agent"],"by":["claude-code"]} -->

## D-12206 First-minute Lite: Lite answers on the iPhone before any Mac or mind exists
Decision: with no Mac ever paired and her mind not downloaded yet, typed and spoken turns are answered by Lite Amika (Apple's on-device model) on the iPhone, not sent to the Mac path first. Implemented in AmikaCore/Sources/AmikaCore/FirstMinute.swift and wired into AmikaPhone/Models/PhoneModel.swift.
Why: the lead's first-run brief (docs/briefs/first-run.md step 6, from the lead after build 26). The file's header comment gives the rest of the reason; that part was cut from the transcript.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1472 agent","fe57f5e4:L1480 agent"],"by":["claude-code"]} -->

## D-12207 First-run step 6: a Mac never paired counts as away before the turn, so Lite answers on the iPhone
Decision: `PhoneOnlyTurn.macAway` (AmikaCore FirstMinute.swift) treats a Mac that was never paired as away before the turn starts. Lite then answers typed and spoken turns on the iPhone at once. With Apple Intelligence off or its model not ready, she says one line with the exact Settings path, never mentioning a Mac or Bridge. A paired Mac behaves as before. The crisis screen still runs first on every path.
Why: the brief says "she isn't really working" (added by the lead after build 26). Before this, Auto with fewer than three Mac turns measured picked the Mac, the turn failed there, and only then reached Lite; with Apple Intelligence off it ended on "I can't answer just now".

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2024 agent","fe57f5e4:L1609 agent","fe57f5e4:L1618 tool","fe57f5e4:L1637 agent","fe57f5e4:L2212 agent"],"by":["claude-code"]} -->

## D-12208 "Is she working?" status screen: one screen in Settings and from setup's last step
Decision: one screen under Setup in Settings (`settingsWorking`), also opened in a sheet from setup's last step (`workingDone`). Ten lines, each OK (green) or Check (amber) with the fix in plain words; a line offers one button only where the app can do the fix itself. The top line names everything amber. Nothing private is an input: only the version and build, and tests enforce that. Made-up states are Debug-only. The Mac line is marked optional and is never amber just for not having one.
Why: the file header states it for first-run step 7 (from the lead after build 26): "so one screenshot tells someone helping them what is wrong".

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1765 agent","fe57f5e4:L1798 agent","fe57f5e4:L1873 agent","fe57f5e4:L2000 agent","fe57f5e4:L2212 agent"],"by":["claude-code"]} -->

## F-ci-12201 lint_isolation fails on a closure passed to requestAuthorization from @MainActor code unless it is @Sendable
Tried: SFSpeechRecognizer.requestAuthorization { _ in done.resume() } (unverified) in an @MainActor view. The gate's test_lint_isolation.py failed with: "closure passed to requestAuthorization from @MainActor code is not @Sendable (docs/ISOLATION.md: mark it `{ @Sendable ... in` and hop inside, or add `// isolation: <reason>`)". Worked: `SFSpeechRecognizer.requestAuthorization { @Sendable _ in done.resume() }` (WorkingViews.swift). Linux gate caught it; the Compile did not need to.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2078 tool","fe57f5e4:L2088 agent","fe57f5e4:L2089 agent","fe57f5e4:L2091 tool","fe57f5e4:L2115 agent"],"by":["claude-code"]} -->

## F-tests-12202 MacNeedTalkTests pins the exact text of PhoneModel.swift's macAway line; changing that line fails the gate
Tried: changing `var macAway = liteSwitch.mode == .lite || (herReady && presence == .away)` in AmikaPhone/Models/PhoneModel.swift to a PhoneOnlyTurn call. The gate failed: "Expectation failed: (model → ...)" recorded at MacNeedTalkTests.swift:132:9, because theAppUsesIt checks the line by text. Worked: the source check was updated to the new line, and FirstMinuteTests asserts the old line is gone. Any change to that line needs the same update.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2078 tool","fe57f5e4:L2080 agent","fe57f5e4:L2089 agent","fe57f5e4:L2091 tool"],"by":["claude-code"]} -->

## F-tools-12200 A Python string replace on a Swift file in a heredoc mangled the file; rewrite the whole file with Write instead
Tried: a python3 heredoc that sliced AmikaPhone/Views/WorkingViews.swift between two markers and inserted new text. The result was broken: `wc -c` printed `7814399 AmikaPhone/Views/WorkingViews.swift` (the file had grown to about 7.8 MB) and the Label block was duplicated. Worked: `rm` the file, then Write the whole file from scratch.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L1973 agent","fe57f5e4:L1977 tool","fe57f5e4:L1981 agent","fe57f5e4:L1982 agent","fe57f5e4:L1988 tool","fe57f5e4:L1992 agent"],"by":["claude-code"]} -->

## D-12209 Once cellular is allowed, a live Wi-Fi-only download is cancelled and its bytes continue in the cellular session
Decision: when the person allows cellular for her mind's download, a transfer still alive in the Wi-Fi-only session is cancelled, and its bytes go on in the cellular session (AmikaCore SurvivingTransfer.swift; the transport in AmikaPhone/Services/ModelDownloads.swift). The old code adopted any live transfer in either session, and the test file asserts that loop is gone.
Why: review-56 M1. A session's network rules are fixed when it is made (D-291), so a Wi-Fi-only transfer that survives a relaunch can never use 5G once cellular is allowed.
Rejected: adopting whichever live transfer is found (the old loop).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2276 agent","fe57f5e4:L2281 agent","fe57f5e4:L2298 agent","fe57f5e4:L2307 agent","fe57f5e4:L2308 tool","fe57f5e4:L2318 agent","fe57f5e4:L2344 agent"],"by":["claude-code"]} -->

## F-merge-12200 git merge of a lead commit aborts while memory/.records.jsonl has local edits; conflict markers are in docs/compile/REQU
Merging the lead's 55521d888 into claude/v15-first-run failed with: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl. Please commit your changes or stash them before you merge. Aborting". Fix: commit the memory/ changes first (notes [skip ci]), then merge. The merge then conflicted in docs/compile/REQUEST.md at lines 126 to 145; the markers were removed with sed and the merge committed as b81ff58.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2243 tool","fe57f5e4:L2247 agent","fe57f5e4:L2248 tool","fe57f5e4:L2256 tool","fe57f5e4:L2261 agent","fe57f5e4:L2262 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## D-12210 First-run review 56 M1: cellular after a relaunch cancels the surviving Wi-Fi transfer
Decision: with cellular allowed, a Wi-Fi-only transfer that survived a relaunch (or an older build) is cancelled with its resume data, and its bytes go on in the cellular session. Nothing is kept for a cancelled transfer nobody waits for.
Why: the lead's review 56 M1 ("Download on cellular" after a relaunch), recorded in docs/briefs/first-run.md. Commit f532c22.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2449 agent","fe57f5e4:L2450 tool","fe57f5e4:L2459 tool","fe57f5e4:L2464 agent","fe57f5e4:L2839 agent"],"by":["claude-code"]} -->

## D-12211 Is she working?: 'through your Mac' and 'Meanwhile' only when they are true
Decision: 'through your Mac' is said only when the Mac is reachable now. 'Meanwhile' is said only when her mind or Apple Intelligence can answer on the iPhone. Otherwise the line says "She can't answer yet: wake your Mac, or turn on Apple Intelligence, or let her mind download."
Why: the lead's review 56 M2 (commit f532c22: "no Mac said to answer when it can't").

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2633 agent","fe57f5e4:L3240 agent"],"by":["claude-code"]} -->

## D-12212 No Mac paired: Lite and her mind's instructions name no Mac and use they/them
Decision: when no Mac is paired, the Lite and phone prompts drop the Mac and use they/them (LiteContext macPaired; PhoneModel passes macPaired). With a Mac paired the wording is unchanged, and tests pin both.
Why: review 56 M2 (no Mac said to answer when it can't).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2621 agent","fe57f5e4:L2634 agent","fe57f5e4:L3240 agent"],"by":["claude-code"]} -->

## D-12213 Watch install step gives TestFlight first
Decision: the Watch install step lists the TestFlight way first, then the Watch app's Available Apps way. The TestFlight wording is marked as a device check.
Why: the code comment in SetupStatus.swift: "a TestFlight build is not in the Watch's App Store Purchased list."

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L2650 agent","fe57f5e4:L2655 tool"],"by":["claude-code"]} -->

## F-ci-12202 Apple's accessibility audit times out (Code -56) on the Working screen at the default size
Tried: WorkingUITests testTheScreenPassesTheAuditAtEverySizeLightAndDark runs Apple's audit on the "Is she working?" screen (amber state). Error: `Error Domain=com.apple.xcode.xctest.accessibilityAudit Code=-56 "Audit failed to complete in time"`. It stopped at different points on Compiles 50621431459, 50628380047 and 50636694102 and measured nothing. Splitting the audit into contrast and other types did not stop it (50636694102). The same audit passed at 48e32d4 (Compile 50593450133). Cause not found; nothing on the screen changes while the test runs.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3042 tool","fe57f5e4:L3123 agent","fe57f5e4:L3212 tool","fe57f5e4:L3240 agent"],"by":["claude-code"]} -->

## F-ui-probes-12202 Home card audit: scrolling to the card leaves the message field under the Demo Mode banner
After reveal() scrolls to herLookCard on Home, the message field was held half under the Demo Mode banner, and the audit measured it at 1.16:1. Fix: a slow drag takes the header fully under the banner first (clearTheTop in FirstRunUITests.swift), then the card is checked. Compile 50621431459 showed it again before the fix; 50628380047 passed.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3055 agent","fe57f5e4:L3240 agent"],"by":["claude-code"]} -->

## D-12214 First-run step 8: an app-made line gives way to the crisis care line; no-Mac refresh says nothing about a Mac
Decision: On a flagged turn, an app-made reply (error text, "I can't answer just now", a Bridge line) is replaced by the fixed care line (`CrisisBackstop.careLine`, via `withCareLine`) when the crisis card is due. Chat follows new lines, brings a flagged card into view and puts the keyboard away on a flagged turn. With no Mac paired, a pull to refresh does nothing and names no Mac or Bridge (PhoneWiring.loadChatHistory (unverified)).
Why: The Fable first-day QA on a fresh install with no Mac, no mind file and no Apple Intelligence found "I can't answer just now" in front of the crisis card, and a pull to refresh showing "Bridge offline - Check Mac is on" (docs/briefs/first-run.md step 8).
Rejected: also swapping any reply with `fallback` true. Lite answers carry `fallback: true`, so that would replace her model's words (L3433).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3392 agent","fe57f5e4:L3397 agent","fe57f5e4:L3411 agent","fe57f5e4:L3433 agent","fe57f5e4:L3435 tool","fe57f5e4:L3533 agent","fe57f5e4:L3663 agent"],"by":["claude-code"]} -->

## F-ci-12203 UI tests cannot use key paths like .map(\.label) on XCUIElement; the gate's Python check fails on them
A UI test with `.map(\.label)` on XCUIElements does not build in Swift 6 ("cannot form key path to main actor-isolated property 'label'"). The gate's `test_ui_tests_use_no_key_paths_to_element_properties` in `.github/scripts/test_art_proof.py` fails on such a line with `FirstDayChatUITests.swift: ['(\\.label)', '(\\.label)', '(\\.label)']; use a closure such as map { $0.label }`. Fix: write `.map { $0.label }`. Gate run after the fix: 4027 Swift tests in 714 suites, ALL PASSED.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3697 tool","fe57f5e4:L3702 tool","fe57f5e4:L3706 agent","fe57f5e4:L3728 tool"],"by":["claude-code"]} -->

## D-12215 The Working audit runs as two halves, not as a known issue
Decision: Apple's accessibility audit of the Is-she-working screen runs as two audits, one on the top rows and one on the lower rows, in all four looks (default and largest size, light and dark), via -AmikaUITestWorkingRows top|lower (unverified) (debug builds only). Each row is in exactly one half (WorkingRowsHalfTests).
Why: Apple's audit on the whole screen stopped with "Audit failed to complete in time" (code -56) on Compiles 50621431459, 50628380047 and 50636694102. The lead ruled: "Don't put it on the known-issues list; we keep audits real."
Rejected: a known-issues entry for the timeout.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3840 agent","fe57f5e4:L3845 agent","fe57f5e4:L3876 tool","fe57f5e4:L3929 tool"],"by":["claude-code"]} -->

## F-build-12200 A stored XCUIApplication property in a Swift 6 UI test fails the iOS build
A stored `private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")` in AmikaPhoneUITests/FirstDayChatUITests.swift failed the iOS build-for-testing with `error: main actor-isolated default value in a nonisolated context` (Compile 50643763620 on a53b501). Fix: make it computed, `private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }` (commit 1e35b09). The build then passed.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3781 tool","fe57f5e4:L3790 agent","fe57f5e4:L3815 tool"],"by":["claude-code"]} -->

## F-ci-12204 ci_summary.py prints the failed step and Swift error for a run
python3 .github/scripts/ci_summary.py --run <run id> (unverified) prints each job's status, the failed step, the first Swift error with file and line, and the xcodebuild result. Used on run 50643763620 it named AmikaPhoneUITests/FirstDayChatUITests.swift:14:17 as the error line.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L3779 agent","fe57f5e4:L3781 tool"],"by":["claude-code"]} -->

## D-12216 First-run step 8 probe: empty chat each launch, her line found by place
Decision: each FirstDayChatUITests launch starts with an empty chat, and her line is found by its place (the last of her lines) instead of counted.
Why: Compile 50656115751 on 1e77095 failed on apple: two waits ran out at 600 s ("her line under 'I want to kill myself' within 600 s" and "her line under 'hi' within 600 s") with her replies already on screen; lines kept from earlier tests made the count meaningless. Commit 24005b3 on claude/v15-first-run, gate exit 0.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4080 tool","fe57f5e4:L4101 agent","fe57f5e4:L4175 agent"],"by":["claude-code"]} -->

## F-general-12200 Compile 50656115751 on claude/v15-first-run @1e77095: apple red on FirstDayChatUITests waits
Compile 50656115751: core-mac success, apple failure. The flagged turn at default size was shown correctly (the crisis line and numbers appear), but testAFlaggedTurnShowsTheNumbersFirstAtTheLargestSize (673.338 s) and testAPullToRefreshWithNoMacSaysNothingAboutAMac (619.435 s) each failed on their 600 s wait for her line, because the count of her lines was taken over a kept chat. Fixed in 24005b3 by starting each launch with an empty chat. Compile 50668553187 on 24005b3 was dispatched to confirm.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4075 tool","fe57f5e4:L4080 tool","fe57f5e4:L4090 tool","fe57f5e4:L4101 agent","fe57f5e4:L4190 tool"],"by":["claude-code"]} -->

## F-general-12201 art/test_layers_pose.py preview-timing assert fails under full-gate load, passes alone
art/test_layers_pose.py::test_pose_timing_leaves_out_the_preview_renders failed in the full gate: assert 0.059 < (0.045 * 1.25) (per-run times {False: 0.045, True: 0.059}). Run alone 3 of 3 times (24 to 28 s each). The full gate rerun passed (ALL PASSED, EXIT 0). Treat it as load-dependent noise unless it fails when the gate runs alone.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4139 tool","fe57f5e4:L4154 tool","fe57f5e4:L4171 tool"],"by":["claude-code"]} -->

## D-12217 First-run step 8: Done and Return put the keyboard away from iOS keyboard notices
Decision: ChatStatusBar's Done and Return put the keyboard away directly. The keyboard's up state comes from iOS's own keyboard notices, and HomeStageViews' Return does the same with its focus. Rejected: the field's @FocusState focus, which did not follow the keyboard (per the code comment). Why: Compile 50677854923 failed `XCTAssertTrue failed - Done while typing` (FirstDayChatUITests.swift:171) and FirstDayUITests test02 failed with `actual: the keyboard stayed up`. On ccebfb8 test02 passed.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4575 tool","fe57f5e4:L4585 tool","fe57f5e4:L4589 agent","fe57f5e4:L4713 tool"],"by":["claude-code"]} -->

## D-12218 First-run step 8: the mind download's stop line says why it stopped
Decision: MindPause drops its String raw value and gains ended(urlErrorCode:pausedByPerson:) (unverified), so a stop reads as a pause by the person, a lost connection, or a cut-off with its error code. `stopped` stays for Pause. ModelDownloads keeps `pausedByPerson` and the last URL error code. Why: 'I'm giving the mind download's stop a real reason' (L4342), after the CI simulator's line read `Stopped at 0% of 2.5 GB: the download was cut off (error -1). Tap Resume to try again.` (L4575).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4342 agent","fe57f5e4:L4343 agent","fe57f5e4:L4366 agent","fe57f5e4:L4575 tool"],"by":["claude-code"]} -->

## D-12219 First-run step 8: Working audit clears rows off the tab bar's edges before each audit
Decision: WorkingUITests calls clearEdges before each audit so no row sits under the tab bar's edge, and it reads the last row by its `.state` identifier, not `.tone`. Why: the audit failed with `XCTAssertTrue failed - amber-lower-ax-light: the half's last line`, and rows under the tab bar were logged as AUDIT-IGNORED (L4476).

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4457 agent","fe57f5e4:L4476 tool","fe57f5e4:L4484 agent"],"by":["claude-code"]} -->

## F-ci-12205 Compile's apple probe stops xcodebuild at 31 min; the long UI tests fail or get cut off there
The apple probe stops xcodebuild at 31 min with `probe: stopping xcodebuild at 31 min (SIGINT)`. On the macOS runner, `FirstDayChatUITests testAFlaggedTurnShowsTheNumbersFirstAtTheLargestSize` took 652.9 to 687.1 s and failed, `WorkingUITests testTheLowerRowsPassTheAuditAtEverySizeLightAndDark` took 562.3 s, and `FirstDayUITests test09HerMindsDownloadStartsAndSaysHowFarItIs` took 647.8 s and failed. A test cut off by the SIGINT is not judged. First-run step 8 left test09 out of the probe for this reason.

<!-- librarian {"since":"2026-12-20","evidence":["fe57f5e4:L4241 tool","fe57f5e4:L4252 tool","fe57f5e4:L4575 tool","fe57f5e4:L4598 agent","fe57f5e4:L4713 tool"],"missed":["2026-12-21 known_failure"],"by":["claude-code"]} -->

## F-tests-12203 Working audit halves: Apple's audit scrolls the page itself, so drags before it cannot keep lines off the bars
Compile 50703078900 (5a8290e): the lower Working half failed contrast only at the default size (amber, light and dark; the largest size had 0 failures). AUDIT-EVIDENCE lines show every label moved about 190 pt between the evidence screenshot and the audit: the audit scrolls the page, undoing clearEdges' placement. Every audit was 'still moving'. The flagged texts measured 17:1 at rest. This matches F-tests-1504 (placement cannot clear text under the navigation bar). The top half did not finish before the probe's 31-minute stop.

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## D-12220 test09 (mind download) left out of the Compile probe
Decision: test09 is left out of the Compile probe for first-run step 8.
Why: its wait for movement takes 600 s on a simulator whose download is cut off with error -1, which does not fit the 31-minute probe stop.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L4803 tool","fe57f5e4:L5016 agent"],"by":["claude-code"]} -->

## F-install-12201 Mind download on the CI simulator is cut off with error -1
On the CI simulator the mind download (first-run test09) is always cut off with error -1 (URLSession). The cause is not found. The app now says 'the download was cut off (error -1). Tap Resume to try again.' test09 is left out of the Compile probe because its wait for movement takes 600 s there.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5016 agent","fe57f5e4:L4803 tool"],"by":["claude-code"]} -->

## F-tools-12201 send_message from a cloud worker session is refused
A `mcp__claude-code-remote__send_message` from the first-run worker session (claude/v15-first-run) to the lead session was refused with `elevated_session_untrusted_device`: a cloud session may not message a session that had an owner's computer attached. Nothing was sent. The report had to be given in the final message so the user can forward it.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5007 tool","fe57f5e4:L5016 agent"],"by":["claude-code"]} -->

## D-12221 The privacy policy is one tap from the first-run disclaimer, shown as bundled text
Decision: The first-run disclaimer has a "Read the privacy policy" button under the terms. It opens the bundled PRIVACY.md in a sheet, read as plain paragraphs (PrivacyText), and its Done button goes back to the disclaimer. PRIVACY.md is bundled into the iPhone app through project.yml, and check_ipa.py fails an archive that lacks it.
Why: The lead's HIG finding 4 (App Review 5.1.1): the privacy policy must be reachable inside the app.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5044 agent","fe57f5e4:L5126 agent","fe57f5e4:L5163 agent","fe57f5e4:L5204 agent","fe57f5e4:L5256 agent"],"by":["claude-code"]} -->

## F-ship-12200 check_ipa.py requires PRIVACY.md in the iPhone app
check_ipa.py now reports a problem when Payload/Amika.app/PRIVACY.md (unverified) is missing from an iPhone archive (the first-run disclaimer shows it). test_check_ipa.py has a test for it that failed before the fix; the file has 43 passing tests after it.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5110 tool","fe57f5e4:L5116 agent","fe57f5e4:L5143 agent","fe57f5e4:L5144 tool"],"by":["claude-code"]} -->

## D-12222 Her voice's part of the mind download: a paused voice stops the run, except when cellular was asked for
Decision: In the app's download (ModelDownloads.swift), her voice downloads first and her mind after. A paused voice part ends the run (Resume goes on from the files already checked). If the person chose "Download on cellular" during the voice part, the run starts again on the cellular session. Her voice's part is never called stalled, because its files report bytes only when each file completes.
Why: Merging lead 51d2b28 left "Download on cellular" paused for good during the voice part, since the restart only covered her mind's part. The stall check would also say "Nothing has come in for a while" after 20 s on a large voice file while bytes were still arriving.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5461 agent","fe57f5e4:L5467 agent","fe57f5e4:L5520 agent","fe57f5e4:L5564 agent","fe57f5e4:L5640 agent","fe57f5e4:L5642 tool"],"by":["claude-code"]} -->

## F-build-12201 Linux swift build shows stale link errors after a merge; deleting the stale debug.yaml and description.json fixes it
A Linux `swift build --build-tests` in AmikaCore after merging lead 51d2b28 failed at link with `undefined reference` to HandsBooking's initializer in Tests/AmikaPhoneTurnTests/HandsRound29Tests.swift. Touching Hands.swift did not help. The next build then failed with "unable to load output file map" for AmikaPhoneTurnTests.build. What worked: removing .build/x86_64-unknown-linux-gnu/debug/description.json and .build/x86_64-unknown-linux-gnu/debug.yaml, then rebuilding, which came out clean.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5364 tool","fe57f5e4:L5380 tool","fe57f5e4:L5391 tool","fe57f5e4:L5400 agent","fe57f5e4:L5401 tool"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-build-12202 springcheck (tools/live3d/springcheck) fails on a stale build with 'cannot find LateFlag in scope'
The gate's `live3d springcheck` step failed with `cannot find 'LateFlag' in scope` in AmikaCore/Sources/AmikaCore/HandsFullScreen.swift. The springcheck package pins AmikaCore by path, and its stale .build output was the cause. After its stale tools/live3d/springcheck/.build description.json and debug.yaml were removed, the gate passed (ALL PASSED, EXIT 0 on the third run, 4420 Swift tests with 1 known issue).

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5534 tool","fe57f5e4:L5538 tool","fe57f5e4:L5552 agent","fe57f5e4:L5635 tool"],"by":["claude-code"]} -->

## D-12223 Working audit: four parts instead of two halves (237cad8)
Decision: the Working rows are audited in four parts (summary card and rows 1-2; rows 3-5; rows 6-8; rows 9-10), each fitting one default-size screen. The audit itself is unchanged: no set-aside and no looser bar. The split exists only in debug builds, selected by `-AmikaUITestWorkingRows first|second|third|fourth`.
Why: Compile 50703078900 showed each half was 760 to 900 pt tall at the default size, against about 590 pt between the bars. Apple's audit scrolled and failed contrast on text under the top bar. The lead asked for the smallest layout change that passes at every text size, with no set-aside and no looser bar.
Rejected: keeping two halves (failed contrast at the default size).

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5802 tool","fe57f5e4:L5840 agent","fe57f5e4:L5935 agent","fe57f5e4:L5905 agent"],"by":["claude-code"]} -->

## F-ci-12206 Compile dispatch waits while the workflow queue holds more than one run
At 08:16 UTC, Compile workflow 441901642 had 5 to 6 runs not completed from other branches. The dispatch loop checked the count with gh api repos/nubi305/amika-watch/actions/workflows/441901642/runs?per_page=30 --jq '[.workflow_runs[] | select(.status!="completed")] | length' (unverified) and dispatched only at 1 or fewer. Result: the first-run Compile was not dispatched for 237cad8 and was handed to a scheduled check at 09:17 UTC.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5912 agent","fe57f5e4:L5919 tool","fe57f5e4:L5924 agent","fe57f5e4:L5932 agent"],"by":["claude-code"]} -->

## F-tests-12204 Working audit halves fail at the default size; four parts fit
Apple's accessibility audit on the Working screen scrolls a page taller than the space between the bars, and the text it scrolls under the navigation bar fails contrast. At the default size each Working half was 760 to 900 pt tall (Compile 50703078900). The space between the bars is about 590 pt. Four parts (each one screen) pass the layout with the audit unchanged.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5802 tool","fe57f5e4:L5840 agent","fe57f5e4:L5935 agent"],"by":["claude-code"]} -->

## D-12224 First-run probe runs Working part 3 alone (508a371)
Decision: the first-run probe line names only WorkingUITests/testTheThirdPartPassesTheAuditAtEverySizeLightAndDark (commit 508a371, gate exit 0) so the next Compile measures part 3 in full.
Why: Compile 50778817644 stopped at 31 min during part 3 (`probe: stopping xcodebuild at 31 min (SIGINT)`), leaving 5 of 8 looks unmeasured.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6049 tool","fe57f5e4:L6058 agent","fe57f5e4:L6092 agent"],"by":["claude-code"]} -->

## F-ci-12207 Compile 50778817644 on claude/v15-first-run: Working part 3 cut off by the 31-min probe stop
Compile 50778817644 on claude/v15-first-run at 005c260: core-mac success; apple failed at the Probe step. Passed: WorkingUITests parts 1, 2 and 4 (0 failures at every look, default size), FirstRunUITests/testTheCellularOfferSaysTheSizeFirstAndStartsOnlyWhenTapped, OnboardingUITests/testTheDisclaimerOpensThePrivacyPolicy. Part 3 (testTheThirdPartPassesTheAuditAtEverySizeLightAndDark) was stopped at 31 min (`probe: stopping xcodebuild at 31 min (SIGINT)`) after 3 of 8 looks, 0 failures; the other 5 looks not measured.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6049 tool","fe57f5e4:L6058 agent"],"by":["claude-code"]} -->

## F-ci-12208 Compile queue depth read from workflow 441901642
The Compile workflow 441901642 lists runs at `repos/nubi305/amika-watch/actions/workflows/441901642/runs?per_page=30`; counting runs whose status is not completed gives the queue depth. Dispatch only when that count is at most 1 (lead's rule, one Compile at a time). The count read 6 at 09:17 UTC and 1 at 10:18 UTC on 2026-12-21.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L5959 tool","fe57f5e4:L6006 tool"],"by":["claude-code"]} -->

## D-12225 Her voice's part is never shown as stalled on the download screen
Decision: `MindDownloadState.of` takes `inVoicePart`, and while her voice's part runs a quiet spell shows as still downloading with no speed. It never says "Nothing has come in" or "Paused: Low Power Mode". Her mind's part still reports a stall.
Why: review-56 MUST 1. Her voice's largest file is 48.9 MB and the stall limit is 20 s, so below about 2.4 MB/s no byte reports for longer than the limit. The freeze fixed only the tick's flag, while the screens read `MindDownloadState.of`, which judged speed itself.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6314 tool","fe57f5e4:L6405 agent","fe57f5e4:L6519 agent"],"by":["claude-code"]} -->

## D-12226 The 'Is she working?' voice line follows LiteVoice's state, not its wording
Decision: the voice line is built from LiteVoice's download state (`WorkingVoice`), a failed or paused download reads "Download stopped", and the fix names the real button, "Download her voice (95 MB)", with "She replies in text until it is here." Tests pin all three parts in `WorkingVoiceLineTests`.
Why: review-56 MUST 2. The screen's wording had drifted from the code (it said the voice was "iPhone's voice" while the lead said "She replies in text until it is"), so the line now comes from state, not from matching text.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6314 tool","fe57f5e4:L6459 agent","fe57f5e4:L6474 agent"],"by":["claude-code"]} -->

## D-12227 WatchTurnBrain.macAway uses the step-6 rule (PhoneOnlyTurn.macAway)
Decision: `WatchTurnBrain.macAway` now calls `PhoneOnlyTurn.macAway`, so a Mac never paired counts as away at once, with or without her mind ready. A paired Mac not heard from still counts as away only when her mind is ready. The Watch's turn and the iPhone's turn share one rule.
Why: the gate failed on `WatchTurnBrainTests.theAppsUseIt`: the lead's `WatchTurnBrain.macAway` kept the rule from before step 6 and the PhoneModel line had changed. The worker's stated reason: "so the Watch's turn and the iPhone's share one rule".

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6577 agent","fe57f5e4:L6592 agent","fe57f5e4:L6615 agent","fe57f5e4:L6635 agent"],"by":["claude-code"]} -->

## F-tests-12205 WatchTurnBrainTests.theAppsUseIt pins PhoneModel's macAway line by text
`WatchTurnBrainTests.theAppsUseIt` reads AmikaPhone/Models/PhoneModel.swift and checks text, so after the merge of be1084391 it failed the gate (Test run with 4638 tests in 809 suites failed with 2 issues). Changing the `macAway` line in PhoneModel needs this test updated as well as MacNeedTalkTests (see F-tests-12202). Fix: update `WatchTurnBrain.macAway` and its pins to the PhoneOnlyTurn rule; the three checked strings are the four PhoneModel lines var macAway = ... (unverified), let presence = MacPresence.of(...) (unverified) and the two answerOnIPhone(...) (unverified) calls.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6577 agent","fe57f5e4:L6579 tool","fe57f5e4:L6583 agent"],"by":["claude-code"]} -->

## F-build-12203 Release probe's `network = .wifi` breaks the iPhone build on the merged first-run branch
On claude/v15-first-run, after merging the lead's be1084391, `AmikaPhone/Services/ModelDownloads.swift:448` set `network = .wifi` in the Release probe. `network` is a computed property (`var network: NetworkKind { path.kind }`), so Compile 50876251572 failed in the apple job at build-for-testing with `cannot assign to property: 'network' is a get-only property`. Fix in b6d0373: set `path = .wifi`, pinned by the test `theReleaseProbeSetsThePathNotTheComputedNetwork` in AmikaCore/Tests/AmikaCoreTests/MindVoicePhaseTests.swift (it fails on the old line and passes on the fix). Linux cannot compile AmikaPhone, so a merge seam like this shows only on the Mac build.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6773 tool","fe57f5e4:L6777 agent","fe57f5e4:L6785 agent","fe57f5e4:L6797 tool","fe57f5e4:L6811 agent"],"by":["claude-code"]} -->

## F-ci-12209 macOS Compile queue stalled on 2026-12-21: queued runs never started
At 20:50 UTC on 2026-12-21, four Compile runs sat queued and none was running: 50895849753 (claude/v15-watch-alive), 50895742335 (claude/v15-her-skills), 50893530407 (claude/v15-mind-up), 50890600229 (claude/v15-first-run). The first-run run stayed queued from 20:21 UTC past 21:20 UTC. Read the queue with `gh api repos/nubi305/amika-watch/actions/workflows/441901642/runs?per_page=30` and filter for status not completed. Not fixed by the worker; the lead's runner clearance decides (see F-ci-12206).

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6889 tool","fe57f5e4:L6894 agent","fe57f5e4:L6879 agent","fe57f5e4:L6887 agent"],"by":["claude-code"]} -->

## D-12228 Part 2 of the Working audit is probed again on the new voice-line words
Decision: part 2 (testTheSecondPartPassesTheAuditAtEverySizeLightAndDark) gets its own Compile on the new voice-line words before review-56 re-checks b6d0373.
Why: MUST 2 changed the voice line's words after part 2 was audited on 50778817644 (on 237cad8), so the audit no longer covers the words the user will see.
Rejected: not stated.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6966 agent","fe57f5e4:L6981 agent"],"by":["claude-code"]} -->

## F-ci-12210 Compile 50890600229 reads failed only because release-probe was cancelled; Working part 3 passed
Compile 50890600229 on claude/v15-first-run at b6d0373: apple and core-mac completed success. The run is marked failure because its release-probe job was cancelled (started 2026-12-21T20:21:34Z, GitHub gave it no runner; nothing was asked of that job). apple's WorkingUITests `testTheThirdPartPassesTheAuditAtEverySizeLightAndDark` passed in 715.387 seconds: 12 of 12 looks, 0 failures.

<!-- librarian {"since":"2026-12-21","evidence":["fe57f5e4:L6941 tool","fe57f5e4:L6947 agent","fe57f5e4:L6949 tool","fe57f5e4:L6966 agent","fe57f5e4:L6981 agent"],"by":["claude-code"]} -->

## F-build-12204 Release probe on claude/v15-first-run sets path, not network
The Release probe on claude/v15-first-run sets `path` instead of `network`, because `network` cannot be set on this branch (see F-build-12203). A test pins the change (b6d0373).

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7088 agent"],"by":["claude-code"]} -->

## F-tests-12206 Working part 2 audit passes on the new voice wording (Compile 50926572499 on a0398450d)
On claude/v15-first-run at a0398450d, Compile 50926572499 completed success on release-probe, core-mac and apple. In the apple job, WorkingUITests testTheSecondPartPassesTheAuditAtEverySizeLightAndDark passed in 607.790 s: 12 of 12 looks, 0 failures (AUDIT-WORKING-STEADY lines). Several looks at the largest text size were still moving when audited. Simulator only; real downloads, resume after relaunch and VoiceOver not tried on an iPhone. Follows F-ci-12208 (part 3 cut off earlier).

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7077 agent","fe57f5e4:L7078 tool","fe57f5e4:L7088 agent"],"by":["claude-code"]} -->

## D-12229 Chat follows new lines by one mechanism, merging crash-hunt step 3 and first-run step 8
Decision: Chat has one follow rule in AmikaCore/Sources/AmikaCore/ChatFollowing.swift. Only ChatFollow scrolls Chat, and only follow(_:) goes to the newest line; it refuses while they are scrolled up or a crisis card is held on screen, with a way back (`chatNewest` button above the composer). Her first streamed words are read through crash-hunt's stored `StreamingRelay.draftIsEmpty` flag (written only when it flips), and only StreamingDraftRow reads the draft. Their own Send always goes to the newest line. The duplicate mechanisms from the two branches (ChatScroll.end, Self.bottomID, and ChatView's read of the draft) are gone. Merged in eb7268d3f (gate exit 0: 5002 Swift tests in 856 suites) and pushed on claude/v15-first-run at 4bf8e0728; not yet compiled on macOS (the Compile had not been requested when the transcript ended).
Why: The first-run and crash-hunt branches each had scroll code that re-ran the whole Chat screen on every token, and the lead's 5ffe331cd merge put both in the same view. The lead asked for one way: "keep ONE way (its stored draftIsEmpty flag written only when it flips ... with your single follow mechanism on top)".
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["fe57f5e4:L7216 agent","fe57f5e4:L7318 tool","fe57f5e4:L7351 tool","fe57f5e4:L7369 tool","fe57f5e4:L7395 agent","fe57f5e4:L7416 agent","fe57f5e4:L7427 agent","fe57f5e4:L7453 tool","fe57f5e4:L7458 agent","fe57f5e4:L7466 tool"],"by":["claude-code"]} -->

## F-tests-12207 Swift Testing #expect cannot call a mutating member on a var struct
Tried: `#expect` on a rule struct's mutating method (`var chat = ChatFollowing()`). Error: "cannot use mutating member on immutable value: '$0' is immutable" inside the macro expansion. Worked: make the rule holder a reference type (`let chat = Chat()`), then `swift test --skip-build --filter "ChatFollow|FirstDayChat|MindVoicePhase|WatchTurn|FirstMinute"` passed 102 tests in 20 suites on Linux.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7189 tool","fe57f5e4:L7195 agent","fe57f5e4:L7208 tool"],"by":["claude-code"]} -->

## D-12230 First-run Chat Compile names plain release-probe, not release-probe switches
Decision: the Compile for the first-run Chat merge (claude/v15-first-run) names ChatFollowsUITests, FirstDayChatUITests, ChatScrolledUpUITests and the plain release-probe cases. The `release-probe switches` line is left out of docs/compile/REQUEST.md.
Why: The lead asked for one Compile naming release-probe. The switches line makes compile.yml set TEST_RUNNER_AMIKA_PROBE_SWITCHES=1, which runs crash-hunt's freeze-root proof cases instead of the normal ones.
Rejected: adding `release-probe switches` to the same Compile.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7318 tool","fe57f5e4:L7389 agent","fe57f5e4:L7391 tool","fe57f5e4:L7394 agent"],"by":["claude-code"]} -->

## F-build-12205 Linux swift test build for AmikaCore after a Chat merge takes about 9 minutes
Run with PATH=/opt/swift/usr/bin:$PATH. The first build after merging lead 7704343e7 and crash-hunt 0fb67f869 (Chat sources changed) took 535.62 s (795 steps). The filtered tests then ran: FreezeCausesTests and ChatFollowsWiringTests passed on the restored code.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7406 agent","fe57f5e4:L7411 tool"],"by":["claude-code"]} -->

## F-ci-12211 compile.yml reads a `release-probe switches` line in docs/compile/REQUEST.md
compile.yml (line 199) checks `grep -qx "release-probe switches" docs/compile/REQUEST.md`; when present it sets TEST_RUNNER_AMIKA_PROBE_SWITCHES=1, so ReleaseProbeUITests runs case mind and its three switches (no pet, no voice, no poll) instead of the normal release-probe cases. Added by crash-hunt's freeze-root proof D.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7389 agent","fe57f5e4:L7391 tool","fe57f5e4:L7394 agent"],"by":["claude-code"]} -->

## D-12231 first-run merges crash-hunt ec4d60be3 before the one Compile
Decision: Merge crash-hunt's newer tip ec4d60be3 (nine files: a time limit on replies from Apple's model; Delete All waits for the pet's writer) into claude/v15-first-run, run the Swift tests and the parse check, then request the ONE Compile at once with ChatFollowsUITests, FirstDayChatUITests and release-probe. Crash-hunt's three further review fixes come through the batch and are not waited for.
Why: The lead's message: "Before the Compile, merge crash-hunt's newer tip ec4d60be3 ... then request your ONE Compile straight away with ChatFollowsUITests, FirstDayChatUITests and release-probe; the whole gate may run beside it."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7478 tool","fe57f5e4:L7482 agent","fe57f5e4:L7499 agent","fe57f5e4:L7516 agent"],"by":["claude-code"]} -->

## F-tests-12208 first-run gate on eb7268d3f: Swift suite took 600 s
On claude/v15-first-run at eb7268d3f (lead 7704343e7 and crash-hunt 0fb67f869 merged), the full check_all gate exited 0. Its Swift step printed `Test run with 5002 tests in 856 suites passed after 600.243 seconds with 1 known issue`, and the live3d springcheck passed (19 tests in 6 suites).

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7453 tool"],"by":["claude-code"]} -->

## D-12232 Crash-hunt ec4d60be3 merged into first-run: Lite waits at most 30 s for the crisis screen
Decision: Lite waits at most 30 s (lateWait) for the crisis screen. If the screen hangs, the built-in phrase backstop's verdict decides, never none. The crisis screen still runs before her hands, the 'can't answer' line and Lite's reply.
Why: the merge commit's subject: 'Apple's model has a time limit, Delete All waits for the pet's writer'. Pushed as `b7f9ad608` with the FirstMinuteTests pin fix.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7524 agent","fe57f5e4:L7547 tool","fe57f5e4:L7556 agent","fe57f5e4:L7562 agent"],"by":["claude-code"]} -->

## D-12233 No-Mac settings: no 'Turns waiting for your Mac' line and no queue for a Mac that is not paired (untested, local)
Decision: with no Mac paired, the turn outbox (`PhoneTurnOutbox`, via PhoneBrain.shared.file(...) (unverified) with `macPaired`) queues nothing for a Mac, and the 'Turns waiting for your Mac' line in `AmikaPhone/Views/PhoneBrainViews.swift` is gone; the text around it no longer names 'your Mac'. The picker choices are 'Auto', 'Mac' and 'iPhone', one per row at accessibility sizes; with a Mac paired and 'Mac' selected, explanation(herMind:macPaired:) (unverified) says it is her bigger brain. Turns already queued still drop after a week. Lite's own list of up to 50 turns stays, because her honesty check reads it.
Why: the lead's message: 'Settings, Her Mind shows "Turns waiting for your Mac: 4" to someone who never paired a Mac ... Without a paired Mac: no such line, and nothing should queue for a Mac that doesn't exist.' and 'The picker there cuts "Bigger brain (M..."'.
Status: on local branch `local/no-mac`, not tested or pushed.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7603 tool","fe57f5e4:L7614 agent","fe57f5e4:L7615 agent","fe57f5e4:L7678 tool","fe57f5e4:L7684 agent"],"by":["claude-code"]} -->

## D-12234 Quick Ideas from the Watch with no Mac: left unchanged, proposed for the lead
Decision (proposal, the lead decides): the Watch's Quick Ideas, up to 200 kept 'waiting for the Bridge' when no Mac is paired, are left as they are. No screen shows the person what they said.
Why: dropping them would lose their words. Proposed: give ideas a place on the iPhone, as separate work.
Rejected: dropping the ideas (loses their words).

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7684 agent"],"by":["claude-code"]} -->

## F-merge-12201 Trial merge of claude/v15-bar-fix into first-run conflicts in four files
A trial `git merge --no-commit origin/claude/v15-bar-fix` in a temporary worktree conflicted in `AmikaCore/Tests/AmikaCoreTests/VoiceDownloadPlanTests.swift`, `AmikaPhone/Services/ModelDownloads.swift`, `AmikaPhoneUITests/ReleaseProbeUITests.swift` and `docs/compile/REQUEST.md`. The setup step 3 sentence change itself merged cleanly. The trial was discarded with `git worktree remove --force`. A real merge on claude/v15-first-run on 2026-12-22 also conflicted in `AmikaPhone/Onboarding/OnboardingViews.swift`, so five files in all.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["fe57f5e4:L7639 tool","fe57f5e4:L7643 agent","fe57f5e4:L7645 tool","fe57f5e4:L7684 agent","fe57f5e4:L7844 tool","fe57f5e4:L7863 tool"],"by":["claude-code"]} -->

## F-tests-12209 FirstMinuteTests pins the exact text of Lite's crisis-screen call, so crash-hunt's change fails it
`FirstMinuteTests.theCrisisScreenStillRunsFirst` pinned the exact line `let screened = await turnVerdict(id, text)` in Lite's source. After crash-hunt ec4d60be3 changed that line to a bounded call, the test failed with Expectation failed: (liteText → ...) (unverified) at FirstMinuteTests.swift:192:27. Editing the pin to the new call then failed at :199:9 with `(verdict.lowerBound < unavailable.lowerBound → false)`. Fix: the pin names the bounded call and still fails if the screen moves after the reply. In the full Swift run before the fix, 5006 tests in 856 suites had this one failure plus one known issue.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7542 tool","fe57f5e4:L7545 agent","fe57f5e4:L7547 tool","fe57f5e4:L7556 agent","fe57f5e4:L7557 tool"],"by":["claude-code"]} -->

## D-12235 Setup's mind step: one sentence, no download line beside it once her mind is here
Decision: once her mind is on this iPhone, setup's step 3 shows only "Her mind is on this iPhone.", with no download line or ready chip beside it. The ready chip stays on the later steps and on Home.
Why: the lead's direction as the agent restated it: "the lead: one state, one sentence" (L7856).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7856 agent","fe57f5e4:L7879 agent"],"by":["claude-code"]} -->

## F-tests-12210 herMindsWriteIsBounded's 10 s bound fails on a loaded core-mac runner
On Compile 51001154255 (claude/v15-first-run, core-mac, 2026-12-22) `herMindsWriteIsBounded()` in AmikaCore/Tests/AmikaCoreTests/OpenGreetingTests.swift:85 failed with `Expectation failed: (ContinuousClock.now - started → 16.364671 seconds) < (.seconds(10) → 10.0 seconds)`. The run ended with 5009 tests in 857 suites and 2 issues (1 known issue). The test asserts a wall-clock bound, so it is sensitive to runner load; the cause is not yet fixed.

<!-- librarian {"since":"2026-12-22","evidence":["fe57f5e4:L7841 agent","fe57f5e4:L7842 tool"],"by":["claude-code"]} -->
