---
title: Notes from branch claude/v15-float
type: branch-notes
branch: claude/v15-float
---
# Notes from branch `claude/v15-float`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-92700 Float: her PiP window renders the rig/drawn body at 15/5 fps; a switch, a one-time offer, come with me
Her window over the iPhone's screen is AVPictureInPictureController with an AVSampleBufferDisplayLayer (AmikaPhone/Float). Frames: FloatRenderer draws AliveDirectorBox + BodySprites (pack rig body and clips) or BodyCanvas (drawn body), framing .full, 300x400 px, via ImageRenderer into CVPixelBuffers. Logic in AmikaCore FloatLife.swift (tested on Linux): 15 fps lively, 5 calm (care, asleep 23-6, Low Power, serious heat), paused on critical heat or memory low (60 s); FloatStroll walks within +-0.18 of the window width and back, stops in care. Switch FloatSwitch.key amika.float.enabled (off by default), Home's offer once (amika.float.offered; hidden in UI tests unless -AmikaUITestFloatOffer), 'come with me' is a closed set of whole sayings after the crisis backstop. Closing the window turns the switch off; the return button and the app coming back do not. Not done: the pack's painted full-body sprite player in the window, a walk clip (none exists), spoken 'come with me', steps 3-4 (bubble/wave/voice/Live Activity).
Why: docs/briefs/float.md steps 1-2; PiP is the only way iOS lets an app draw over other apps

**Superseded 2026-12-22:** Replaced by the field-report window: the drawn body is removed (R-92701, E32) and cadence is 60 fps on power and 30 othe

<!-- librarian {"since":"2026-12-21","updated":"2026-12-22","evidence":[],"by":["agent","claude-code"]} -->

## F-float-92700 iOS draws over other apps only through Picture in Picture
The brief (docs/briefs/float.md) says no app may draw over the Home Screen or other apps except through Picture in Picture. Her float uses AVPictureInPictureController with an AVSampleBufferDisplayLayer content source (iOS 15+). Not measured on a device: whether iOS starts the window on its own when the app is left.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L42 tool"],"by":["claude-code"]} -->

## F-gate-92700 live3d springcheck's own .build goes stale across a merge that adds AmikaCore files
After merging lead 26b92e056 (it adds AmikaCore/Sources/AmikaCore/WholeNumber.swift), check_all's live3d springcheck step failed with 'cannot find WholeNumber in scope' in Recap.swift and MorningDay.swift, while AmikaCore's own swift test passed (4415 tests). swift_build_fresh.py freshens only AmikaCore's build folder. Removing tools/live3d/springcheck/.build and running swift test there again passed (19 tests). Fix to try when it recurs: rm -rf tools/live3d/springcheck/.build before the step after a merge.

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## D-92701 Float frame loop is a one-shot main run-loop Timer, not a sleeping Task
Decision: her Picture in Picture frame loop is a one-shot `Timer` on the main run loop, re-armed after each frame (schedule(after:) (unverified), `wake()`), in AmikaPhone/Float/FloatWindow.swift (00813fa).
Why: the lead's crash lint asked for a timer-driven loop instead of a sleeping render thread; after the change `lint_crash` reported 0 outside the allow-list.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L634 tool","383d3e74:L673 agent","383d3e74:L688 agent"],"by":["claude-code"]} -->

## F-tools-92700 Merging with uncommitted changes in memory/.records.jsonl is refused
`git merge --no-edit 26b92e056` failed with "Please commit your changes or stash them before you merge. Aborting" (memory/.records.jsonl was modified). Fix that worked: `git stash -q`, merge, resolve conflicts, commit, then git stash apply -q <sha> (unverified) to restore the uncommitted notes.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L645 tool","383d3e74:L648 agent","383d3e74:L674 agent"],"by":["claude-code"]} -->

## R-92700 Render threads: no sleeping thread; use a timer-driven loop (lead's crash lint)
Lead, as relayed in a cross-session message: "A render thread that sleeps needs an ALLOWED entry with why it can't hang main, like MainStallWatch's, so prefer a CADisplayLink- or timer-driven loop." The crash lint (`.github/scripts/lint_crash.py`) must stay at 0 on worker code.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L634 tool"],"by":["claude-code"]} -->

## F-float-92701 UI tests: a UserDefaults value given as a launch argument outranks what the app writes
Compile 50744074219: FloatUITests launched with -amika.float.enabled NO; tapping Let her out called UserDefaults.set(true) but the probe still read off (the argument domain outranks the app's domain), and @AppStorage on the offer never saw Not now. Use a reset flag the app acts on (-AmikaUITestFloatReset removes the keys) when a test needs the app to change the value; launch-argument defaults only for values the test never expects to change.

<!-- librarian {"since":"2026-12-21","evidence":[],"missed":["2026-12-21 known_failure"],"by":["agent"]} -->

## D-92702 Float window: due lines, voice, frame budget (steps 3-4)
Decision: the float window (AmikaPhone/Float, branch claude/v15-float) waves and shows one booked line in a bubble when it falls due: each line once, not more than 5 minutes old, the crisis screen reads each line first, and nothing shows during care or the check-in window. With her voice on she speaks the line and her mouth moves. Frame budget: she drops to 5 frames a second when frames average over half their slot; a frame identical to the last is not redrawn; a memory warning pauses her for 60 s and frees her buffers and clip cache. The Live Activity is not wired (its API is on the everywhere branch, not the lead).
Why: the float brief's steps 3 and 4 (docs/briefs/float.md, as the lead sent them).
Rejected: a Metal view feeding Picture in Picture; the lead said 'Don't use that: App Review risk, keep the sample-buffer path.'

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L872 agent","383d3e74:L912 agent","383d3e74:L978 agent","383d3e74:L1080"],"by":["claude-code"]} -->

## D-92703 FloatUITests set the switch with -AmikaUITestFloatReset
Decision: FloatUITests clear the float switch and offer state with the launch argument `-AmikaUITestFloatReset`, which makes the app remove its keys at start. They no longer pass `-amika.float.enabled NO` and -amika.float.offered NO (unverified) as launch arguments.
Why: Compile 50744074219's probe failed all three FloatUITests: "XCTAssertTrue failed - come with me turns the switch on: float off frames 0". A launch-argument value outranks what the app writes later (see F-float-92701).

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1024 tool","383d3e74:L1032 tool","383d3e74:L1038 agent","383d3e74:L1063 agent"],"by":["claude-code"]} -->

## F-ci-92700 Failed FloatUITests waits run to their 600 s bound
A failing FloatUITests wait polls to its 600 s bound before it fails: testComeWithMeLetsHerOut 658.731 s, testTheOfferLetsHerOutAndTheSwitchTakesHerBackIn 637.582 s, testNotNowLeavesTheSwitchOffAndTheOfferGone 41.674 s. The apple job ran about 20 minutes before the probe reported.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1005 agent","383d3e74:L1024 tool"],"by":["claude-code"]} -->

## D-92704 Float step 6 (review-61): loop only when seen, voice stops with the bubble, paused window cleared
Her frame loop runs only while she floats or while Home's inline layer is on screen with the app not in the background (FloatRun; AmikaFloat.inlineChanged/sceneChanged, the scene phase passed for every phase). Her voice (FloatVoice, a fake in tests) stops whenever care is on, the rate is nil, the window closes, the app comes forward or the switch goes off. A rate going to nil (critical heat, memory low) flushes the layer with removingDisplayedImage and memoryLow flushes too. Care is cached (FloatCareCache: re-read on UserDefaults.didChangeNotification or after 10 s of uptime). The frame clock uses systemUptime. The window's lines are only hers: ReminderPlan.prefix ids or PhoneProactive.ledger ids not .checkIn; previews .never shows FloatLineFilter.hidden. A time-interval trigger's first-seen fire date is kept (FloatFireMemo). 'Come with me' waits up to 4 s for isPictureInPicturePossible, then tells the chat it will float when they leave; unsupported phones are told so at once. PlaybackSession.ready() runs on switch on.
Why: Fable's review-61 of float at 813a3015f said NOT YET on these

<!-- librarian {"since":"2026-12-21","evidence":[],"by":["agent"]} -->

## F-ci-92701 Float probe line is drawn on Home only
The `floatProbe` line (FloatProbeLine, DEBUG with `-AmikaFloatProbe`) shows only on Home. A UI test that reads it from Settings fails with `XCTAssertTrue failed - no float probe` (Compile 50795402166). Fix: call `Tabs.open("Amika", in: app)` before reading the probe.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1639 agent","383d3e74:L1656 agent","383d3e74:L1679 agent","383d3e74:L1868 agent"],"by":["claude-code"]} -->

## F-ci-92702 Unit tests are only built unless the Compile probe names them
A Compile with no probe line only builds the AmikaPhoneTests target: its log shows `** TEST BUILD SUCCEEDED **` and no test runs. To run them on a simulator, name them in the request's last line as probe: AmikaPhoneTests/FloatStep6Tests (unverified) (up to six names). `.github/scripts/compile_probe.py` checks each name against the sources before the run.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1685 agent","383d3e74:L1686 tool","383d3e74:L1695 agent","383d3e74:L1701 tool","383d3e74:L1709 agent","383d3e74:L1749 tool"],"by":["claude-code"]} -->

## F-ci-92703 A macOS job can be cancelled after never getting a runner
Compile 50809827991 on `665afdc70`: the release-probe job ended `cancelled` after about 1 h 44 min (started 13:20:44Z, ended 15:05:05Z) with the message `The job was not acquired by Runner of type hosted even after multiple attempts`. The same job passed in Compile 50795402166 on `9d8afb7e3`. A cancelled job is a runner-capacity failure, not a test result.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1844 tool","383d3e74:L1853 agent","383d3e74:L1854 tool"],"by":["claude-code"]} -->

## D-92705 Float step 7: an old 'come with me' never opens the window later
Decision: an ask gives the window a start only within 4 s of being made (FloatStartWait). After that it gives up, including after a phone restart since the ask. start() gives up at once, with her line, when the frame loop isn't running (asked from Chat, Home's small window off screen). Stopping the loop gives up any pending ask.
Why: the lead's review-61 MUST: an old 'come with me' must never open the window later. The lead's message: 'Fix: outcome gives .start only while now - askedAt < a few seconds, else .giveUp; start() gives up at once, with her line, when the loop isn't running.'

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1877 tool","383d3e74:L1881 agent","383d3e74:L1914 agent","383d3e74:L1923 agent","383d3e74:L1930 agent","383d3e74:L1986 agent","383d3e74:L2041 agent"],"by":["claude-code"]} -->

## F-ci-92704 FloatUITests read Home's probe line while still in Settings
Compile 50795402166 on 9d8afb7 built everything, but one FloatUITests check failed because it read Home's probe line while the app was still in Settings. Fixed in f25a5aa. The probe also names the float unit tests, so they run in CI instead of only being built. Compile 50809827991 on 665afdc: all 19 float tests passed, but its release-probe never got a macOS runner.

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L2041 agent"],"by":["claude-code"]} -->

## F-float-92702 PiP may only begin in response to user interaction
Apple allows Picture in Picture to begin only in response to user interaction ('only begin PiP in response to user interaction'). So a float started by a stale ask, with no tap, cannot open the window later; the ask must be answered at once or given up (see the float step 7 decision).

<!-- librarian {"since":"2026-12-21","evidence":["383d3e74:L1877 tool"],"by":["claude-code"]} -->

## F-float-92703 The CI iPhone simulator reports no Picture in Picture; float tests there take the unsupported path
Compile 50935606888's checkup report on the CI simulator read 'float: ... NOT MEASURED [no Picture in Picture on this phone]': AVPictureInPictureController.isPictureInPictureSupported() is false there. So on CI: 'come with me' answers cannotFloat, no PiP controller is made, and FloatSwitchTests.testLeavingTheAppIsRecordedForHerCheckup returns early. The record's logic is proven by AmikaCore's FloatCheckupTests; the window opening is only seen on a real iPhone, through her checkup's float lines.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## D-92706 Float checkup lines: three readings in her checkup; the battery bar is a target, not a measurement
Decision: Her checkup (Settings > About > Run her checkup) reports three float lines from a FloatRecord the window keeps per build: window opened on leaving (bar at least 0.90 of 1, opened within 5 s of leaving with the switch on); frame draw time, average (bar at most 33 ms, the frame budget's own limit); battery per hour while floating (bar at most 10% an hour, a target the agent chose, not a measurement; whole phone's use; only after 10 minutes on battery). Delete All removes the record.
Why: the lead asked for 'a Float line the person can read on their phone', because the device-only questions in KNOWN_ISSUES (window opens on leaving, battery) cannot be measured here.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2067 agent","383d3e74:L2147 agent","383d3e74:L2193 agent","383d3e74:L2269 agent"],"by":["claude-code"]} -->

## F-build-92700 After merging a lead that adds AmikaCore files, swift test fails at link time; a clean rebuild fixes it
Tried: `swift test --filter "Float|Checkup"` in AmikaCore/ right after merging fb84ea9c9. Error: `error: link command failed with exit code 1` with undefined reference to '$s9AmikaCore10MindPolicyV17idleUnloadSeconds...' (unverified) from AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32. Worked: `rm -rf .build` then the same command (52 tests in 8 suites passed). Same stale-build cause as F-gate-92700, here in AmikaCore.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2159 tool","383d3e74:L2166 agent","383d3e74:L2229 tool"],"by":["claude-code"]} -->

## F-float-92704 Float brief pushes and Compiles
docs/briefs/float.md (branch claude/v15-float, from the lead at 51d2b2879): push each step with `[skip ci]`, and run one Compile per step (workflow 441901642), only when at most one Compile run is in progress. A Fable reviewer reads each step before the merge (R-013).

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2415 tool"],"by":["claude-code"]} -->

## F-tools-92701 context-librarian search has no --topic flag
Tried `node .context-librarian/cli.mjs search --topic field field case`; it failed with `unknown flag --topic for search; see `node .context-librarian/cli.mjs search --help``. Run `search --help` for the valid flags before retrying.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2413 tool"],"by":["claude-code"]} -->

## D-92707 Float window uses one-look's look-source function; no drawn fallback
Decision: float's frames call the one-look worker's single look-source function (`HerLookSource.now(on: .floatWindow)`) and never draw BodyCanvas. The window shows her imported art pack; with none, a plain light with 'Bring her look in'. Her imported 3D model is shown in Home but not in the window yet (not built; see T-271).
Why: the user's complaint that the wrong artwork keeps appearing (R-27806). Relayed by the lead in a cross-session message (treated as data from another session).

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["383d3e74:L2630 tool","383d3e74:L2632 tool","383d3e74:L3037 agent","383d3e74:L3109 tool","383d3e74:L3118 tool","383d3e74:L3153 agent"],"by":["claude-code"]} -->

## F-tools-92702 Bash output over about 36 KB is saved to a persisted file
Tried: `cat AmikaPhone/Float/FloatRenderer.swift; sed -n 330,620p Shared/AliveAvatar.swift` and similar large cats. Result: the output was too large (36.7KB) and saved to a persisted file, shown only as a 2 KB preview. Worked: read files in sed -n line ranges of about 200 lines.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2478 agent","383d3e74:L2487 tool","383d3e74:L2499 agent"],"by":["claude-code"]} -->

## R-92701 delete the drawn artwork; her approved art is the only look
The user, 2026-12-22 (quoted in docs/briefs/one-look.md): "delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork." Her approved art is the only look everywhere. The built-in drawn body (BodyCanvas, the FloatRenderer fallback) is deleted, not used as a fallback. Replaces the drawn-vector-for-now part of R-015.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2630 tool"],"by":["claude-code"]} -->

## D-92708 Float window: fills edge to edge with one status line; no drawn body
Decision: her window fills the Picture in Picture window edge to edge, in front of the same background and glow as Home. A status line along its bottom says, in turn, what she is doing, a due reminder, alarm or timer, new messages as a count and names (never their text), the next thing in the day, or the first line of her last reply. It is empty in care. Her look comes only from the one-look source: an imported art pack, else a soft light with 'Bring her look in'.
Rejected: a drawn body as a fallback.
Why: the field report on build 51 ('she needs to be able to tell you what's going on', quoted in FloatStatus.swift) and the user's complaint about the wrong artwork (R-92701).

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2787 agent","383d3e74:L2818 agent","383d3e74:L2904 agent"],"by":["claude-code"]} -->

## D-92709 Float window frame rate: 60 fps on power, 30 otherwise; calm is slower; paused on critical heat or low memory
Decision: FloatCadence gives 60 fps on power and 30 otherwise; calm slows further; critical heat or low memory pauses it. This replaces the old 15/5 fps.
Why: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2797 agent","383d3e74:L2904 agent"],"by":["claude-code"]} -->

## F-float-92705 Her-morning's Focus filter holds notifications only, not her spoken float lines
The Focus filter (`HerFocusFilter`, `FocusVoice`) on claude/v15-her-morning filters notifications only. Her spoken float lines are not held by a Focus until the window asks the proactive gate (proposed as `PhoneProactive.focus.allows(.floatUpdate)` in FloatFactsSource.voiceMayPlay and admit) once that branch merges. Not measured on a device.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2875 agent","383d3e74:L2877 tool","383d3e74:L2889 agent","383d3e74:L2892 agent"],"by":["claude-code"]} -->

## F-float-92706 Float's new-message count and names come only from the Mac's digest
The float window's new-message count and names come only from the paired Mac's digest, from people the person has written to before. The app has no chosen-people setting.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2733 agent","383d3e74:L2770 agent","383d3e74:L2904 agent"],"by":["claude-code"]} -->

## F-field-92700 Build 51: the floating her was the drawn body, looked like a video and said nothing
Field report from the person on build 51, relayed by the lead 2026-12-22: the window drew BodyCanvas whenever no art pack was loaded, had a flat purple background with her small in it, and never said what was going on. Round on claude/v15-float (d7c3c51a0): the window never draws BodyCanvas, she fills the window on Home's background, 60 fps on power and 30 otherwise, and a line at the bottom always says what she is doing, what is due, new messages (count and name), what is next, or her last reply; care shows none. First Mac Compile 50956552280 (on 96177d1b2): apple built; two FloatStep6Tests failed and were fixed in 1362745fb. Still open: her 3D look in the window; the Focus filter; a chosen-people setting; iOS always draws the window as an opaque rounded rectangle.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["383d3e74:L3032 tool","383d3e74:L3153 agent"],"by":["agent","claude-code"]} -->

## D-92710 Float window does not show her 3D look yet
Decision: the float window does not show her imported 3D model. It shows the imported art pack, else a soft light with 'Bring her look in'. The checkup's float look line fails when a 3D model is imported. Proposal not built: record her 3D look while the app is open and play that in the window.
Why: the agent's reading that iOS refuses graphics work from apps in the background, so a live 3D picture there may not be possible (not checked).

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3153 agent"],"by":["claude-code"]} -->

## F-ci-92705 iOS notification prompt covers the float window pictures
On the apple job of Compile 50956552280, the notification permission alert covered her float window in every picture from FloatFramesUITests. Fix in 1362745fb: the test answers the prompt first and fails if any alert is still showing.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3040 tool","383d3e74:L3141 agent"],"by":["claude-code"]} -->

## F-ci-92706 Pictures from the apple job log: screens_from_log.py
python3 .github/scripts/screens_from_log.py <apple job log> <outdir> (unverified) writes one JPEG per `SCREENSHOT-BEGIN`/`SCREENSHOT-END` block in the job log and prints the count (12 for Compile 50956552280). Get the log with gh api repos/nubi305/amika-watch/actions/jobs/<id>/logs (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3036 agent","383d3e74:L3040 tool"],"by":["claude-code"]} -->

## F-gate-92701 check_all pip-audit fails on Pillow 13.0.0 until the RT-12 fix is merged
On claude/v15-float at 96177d1b2 the full gate exited 1 only at `pip-audit`: Pillow 13.0.0 has CVE-2026-137940. The fix is on the lead as 5ffe331cd (claude/v15-audit-pillow 8d784bf42, one script reads the ignore list for gate and CI). Branches without that merge fail the gate here.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L2992 agent","383d3e74:L3020 agent","383d3e74:L3074 tool"],"by":["claude-code"]} -->

## F-tests-92700 FloatStep6Tests: made-up uptime ran backwards between tests
The made-up clock in FloatStep6Tests used the process uptime, which ran backwards between tests, so no new frame was drawn and two tests failed on macOS (Compile 50956552280). Fix: the test clock only moves forward. Tests: `testHerVoiceOffSaysNothingAndAsksNothing`, `testTheLineIsAlwaysThereAndSaysWhatSheIsDoing`.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3032 tool","383d3e74:L3047 tool","383d3e74:L3141 agent"],"by":["claude-code"]} -->

## D-92711 Her window's line is useful with no Mac, and floating never asks for the location
Lead's request 2026-12-22 (field report, build 51): she tells them something useful while she floats. Added to the line: a battery at 20% or less, habits whose time today has come, plan-changing weather, 'nothing more on your calendar today', and an event within 10 minutes. Aloud, unasked: only new messages and an event about to start with no leave time known, both kind .floatUpdate through the proactive gate. Rejected: asking Open-Meteo while floating, because PRIVACY.md says the location is read only when they ask or with a Mac and Weather on; the window reuses the forecast the morning line read (PhoneMorningDay.read).

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-ci-92707 one-look Compile 50960243483: apple job fails on two UI tests at 55d6720
Compile 50960243483 on claude/v15-one-look at 55d6720: status completed failure. The apple job's Probe step failed (exit 65) after 13 passed tests and BUILD SUCCEEDED. Failed tests: `AmikaPhoneUITests.AliveBlinkUITests testSheBlinksAndOnlyHerEyesMove` (36.391 s) and `AmikaPhoneUITests.AliveBodyUITests testAccessibilityAuditWithHerFullBody` (36.261 s). core-mac and release-probe passed. Not yet diagnosed.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3217 tool","383d3e74:L3225 agent"],"by":["claude-code"]} -->

## F-tools-92703 Cancel a running Compile with gh api POST to the cancel endpoint
Tried: `gh api -X POST repos/nubi305/amika-watch/actions/runs/50971579928/cancel` on a queued Compile. It worked: the run then read status `completed`, conclusion `cancelled`.

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3237 agent","383d3e74:L3245 tool"],"by":["claude-code"]} -->

## F-tools-92704 A container restart stops a background full gate; it must start again from the beginning
A container restart stopped the background `check_all.sh` full gate partway through its Python tests, so that run gave no result. The rerun from the beginning took about 40 minutes and ended with GATE EXIT 0 (the 19-test window suite passed in 129 s).

<!-- librarian {"since":"2026-12-22","evidence":["383d3e74:L3177 tool","383d3e74:L3186 agent","383d3e74:L3191 agent","383d3e74:L3208 tool"],"by":["claude-code"]} -->
