---
title: Notes from branch claude/v15-ways-in
type: branch-notes
branch: claude/v15-ways-in
---
# Notes from branch `claude/v15-ways-in`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2400 Ask and Tell need an unlocked iPhone (requiresLocalDeviceAuthentication)
Decision: AmikaPhone/Intents/AskTellIntents.swift declares authenticationPolicy requiresLocalDeviceAuthentication on Ask and Tell, so Siri asks the person to unlock the iPhone itself.
Why: Apple's pages say the default policy lets an intent run while locked, and requiresAuthentication accepts any one unlocked device such as the Watch; the lead's review asked for the iPhone's own unlock. Lock behaviour over CarPlay or AirPods is not measured.
Rejected: the default policy and requiresAuthentication.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L483 agent","8bf8fdb8:L487 tool","8bf8fdb8:L508 agent"],"by":["claude-code"]} -->

## D-2401 Ways-in door gives the crisis screen first, three ways
Decision: AmikaCore IntentDoor returns IntentTurnStart carrying TurnDoor.Screened. A flagged screen answers with the fixed crisis reply at once and her line is never awaited. An unknown screen (not run or not answered in time) answers at once with the app opened on Chat, and the phrase backstop still reads the words. A clear screen waits up to 25 s for this turn's own line; 'Got it.' is said only for a kept turn.
Why: the lead's review (2026-12-06): a flagged line must get the crisis reply whatever her mind's speed.
Rejected: waiting for her line before the screen answers.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L465 agent","8bf8fdb8:L470 agent","8bf8fdb8:L479 agent","8bf8fdb8:L945 agent","8bf8fdb8:L982 agent"],"by":["claude-code"]} -->

## D-2402 Ask and Tell call phone-turn's turn entry, not the interim Send path
Decision: Ask and Tell call PhoneModel.turn with source .intent (phone-turn's entry, branch claude/v15-phone-turn) and no longer write through Send and read the reply from Chat.
Why: phone-turn's entry landed (b9a43001); the interim could not tell a plain turn from one the hands took, so Tell could not say 'Got it.' honestly.
Rejected: the interim Send path with the draft swap.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L620 agent","8bf8fdb8:L650 agent","8bf8fdb8:L651 agent","8bf8fdb8:L675 agent"],"by":["claude-code"]} -->

## D-2403 Hand-over head is the lead's door plus ways-in's own files
Decision: the hand-over head a15d7fa is the lead's 0dd4a52 plus ways-in's 22 files only. phone-turn's branch and the agent's revert of its merge are not in its contents, so the lead can take a net diff.
Why: the lead said not to merge phone-turn's whole branch into ways-in, because that branch carries a true-word deed rule not approved for the lead (L751).
Rejected: merging the lead into ways-in with phone-turn's whole branch kept, since a later merge could drop changes.
Why `docs/LAB.md` was patched rather than copied: only `docs/LAB.md` changed on the lead's branch, so the diff was applied to that file instead of copying the lead's version.
Why the macOS compile and the full gate were stopped: Ask and Tell already call phone-turn's `turn(...)` entry, which is not on the lead's branch yet, so the app won't compile until the lead brings that entry onto their branch.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L749 agent","8bf8fdb8:L751 agent","8bf8fdb8:L817 agent","8bf8fdb8:L1004 agent","8bf8fdb8:L1014 agent","8bf8fdb8:L1030 agent","8bf8fdb8:L1031 tool","8bf8fdb8:L1013 agent"],"by":["claude-code"]} -->

## D-2404 Watch Talk is an OpenIntent in app and complication, with an App Group mailbox
Decision: AmikaWatch/Interaction/TalkIntent.swift is an OpenIntent compiled into the Watch app and AmikaComplication; the request also passes through the App Group mailbox (TalkRequestMailbox), taken when the app comes to the front.
Why: the previous plain intent left its request in the extension's memory, so Talk could never start; Apple's controls page says a control opens the app only through an OpenIntent in both targets.
Rejected: the plain intent.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L140 agent","8bf8fdb8:L337 agent","8bf8fdb8:L342 agent","8bf8fdb8:L349 agent","8bf8fdb8:L352 agent"],"by":["claude-code"]} -->

## F-build-2400 Phone-turn door: extension with stored properties fails the apple compile
Finding: compile 47709390415 on claude/v15-ways-in at 12b6622 failed the apple job with the error 'extensions must not contain stored properties' at AmikaPhone/Models/PhoneModel.swift lines 1359 and 1368 (`var onScreened` and `@ObservationIgnored private var door`, from phone-turn's a39f7ff). Fixed by phone-turn in 2cc8e9b5, which moves both into the PhoneModel class body and adds a Linux test for it. core-mac passed on that run.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L874 tool","8bf8fdb8:L885 agent","8bf8fdb8:L891 agent","8bf8fdb8:L907 agent"],"by":["claude-code"]} -->

## F-ci-2400 Memory-parity tests fail core-mac on the lead's head and on ways-in's hand-over head
Finding: on compile 47718137110 (a15d7fa) core-mac failed in MemoryRound18Tests (eachLineGivesWhatPythonGave) and MemoryParityTests with the error 'recorded an issue at MemoryParityTests.swift:387:9: Expectation failed: (tally.mismatches.count → 2) == 0'; the run reports 64 issues in 2472 tests. The lead's own compile 47717517358 on 0dd4a52 failed core-mac and apple too. The failing tests are not in ways-in's files. apple passed on 47718137110.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1081 tool","8bf8fdb8:L1089 agent","8bf8fdb8:L1090 tool"],"by":["claude-code"]} -->

## F-tools-2400 git revert refuses to run while memory/ notes are uncommitted
Finding: 'git revert -m 1 --no-edit 739da20' failed with 'Please commit your changes or stash them before you merge.' 'Aborting' 'fatal: revert failed' because memory/.records.jsonl was modified. Fix: commit the memory/ notes first, then run the revert.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L726 tool","8bf8fdb8:L728 agent","8bf8fdb8:L801 tool","8bf8fdb8:L804 agent"],"by":["claude-code"]} -->

## F-watch-2400 A control's intent opens the app only as an OpenIntent in both targets
Finding: Apple's controls article (widgetkit/creating-controls-to-perform-actions-across-the-system) says a control can perform app actions from Control Center, the Lock Screen and the Action button; for it to open the app the intent must be an OpenIntent compiled into both the app and the extension. A plain intent's request stays in the extension's memory, so the Watch's Talk control could not start the app (ways-in found this on 2026-12-06).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L140 agent","8bf8fdb8:L342 agent"],"by":["claude-code"]} -->

## D-2405 A flagged intent turn never asks the system to bring the app to the front
Decision: On a flagged Ask or Tell, IntentAnswer.foreground is false, so continueInForeground is never called; Siri's dialog carries the crisis numbers first.
Why: reviewer round 38-2: the system may ask to confirm opening the app, and the numbers must not wait behind that prompt.
Rejected: opening the app after the spoken answer, which needs an intent type whose Apple page was not read.
Why: the lead confirmed that a flagged turn never brings the app to the front.
Why: so that when the person next opens Amika, the crisis card is already on screen.
Why the Siri line "Your words are in Amika's chat.": the system may decline to open the app, so Siri must not claim "I've opened Amika" when the app didn't open.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L1510 agent","8bf8fdb8:L1523 agent","8bf8fdb8:L1545 agent"],"by":["claude-code"]} -->

## D-2406 On an intent turn the app speaks her reply only when the screen is unknown
Decision: On an Ask or Tell turn the app itself speaks her reply only when the crisis screen's first verdict is unknown. Clear: the app is silent, because Siri's dialog carries her line. Flagged: the app is silent and Siri reads the crisis reply. Unknown: as for a typed turn. One rule, IntentDoor.appSpeaks.
Why: reviewer round 38-5: so her reply is not heard twice when Siri already says it, and nothing of hers is spoken on a flagged turn.
Why the app speaks on an unknown screen: Siri says nothing of hers in that case, and the app opens on Chat.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L1615 agent","8bf8fdb8:L1656 agent","8bf8fdb8:L1816 agent"],"by":["claude-code"]} -->

## D-2407 A dropped flagged turn still shows its crisis card, full screen above any sheet already open
Decision: A flagged turn the door drops (Send's queue full, or Delete All while it waited) still shows its crisis card. CrisisCardHook listens to PhoneModel.onScreened and keeps any listener set before it. The card is presented in a window of its own above the app's (CrisisCardCover creates a UIWindow at .alert + 1), so a sheet already open stays under it.
Why: reviewer round 42-3: the door's global hook had no listener, so a dropped flagged turn showed no card. Reviewer round 43-3: a sheet already open hid the card.
Corrected 2026-12-13 by the self-check (L3666, L3655); it said: "Decision: A flagged turn the door drops (Send's queue full, or Delete All while it waited) still shows its crisis card. CrisisCardHook listens to PhoneModel.onScreened and keeps any listener set before it. The card is presented full screen…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["8bf8fdb8:L1917 agent","8bf8fdb8:L1926 agent","8bf8fdb8:L1930 agent","8bf8fdb8:L1960 agent","8bf8fdb8:L2156 agent","8bf8fdb8:L2157 tool","8bf8fdb8:L2139 agent","8bf8fdb8:L3666 tool","8bf8fdb8:L3655 agent"],"by":["claude-code"]} -->

## D-2408 amika://crisis shows the card even before first run is finished
Decision: amika://crisis shows the crisis card during first run. Every other link does nothing before first run is finished (D-447 path).
Why: the agent's stated reason: the numbers should never wait. The lead confirmed this choice.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1523 agent","8bf8fdb8:L1545 agent"],"by":["claude-code"]} -->

## D-2409 With no phone number on the card, the crisis reply names its link
Decision: when the person's country is not in the helpline table, Siri's crisis reply ends "Amika has a link to find a helpline near you." and never says "numbers".
Why: the lead's nit from the review of easy-setup (D-441).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1729 agent","8bf8fdb8:L1749 agent"],"by":["claude-code"]} -->

## D-2410 A phrase screen alone is unknown; clear needs the model screen
Decision: In the new door, a clear result needs the model screen. The phrase screen alone (model screen missing or not pinned) counts as unknown. TurnDoor.Screened.of takes modelRead:. After unknown, a later screen result speaks nothing more, and the app shows the turn in Chat.
Why: the lead's door round 32 fixes (886ddee8) added the modelRead: parameter.
Why a late screen result after unknown speaks nothing more: Ask and Tell have already spoken the unscreened line. This was the lead's default.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L1137 agent","8bf8fdb8:L1152 agent","8bf8fdb8:L1165 agent"],"by":["claude-code"]} -->

## F-ci-2401 The UI probe's printed summary does not reach the CI job log
The WaysInUITests probe prints WAYS-IN-PROBE, but the line does not reach the apple job log (grep found nothing). The probe's result is read from the screenshots: .github/scripts/screens_from_log.py <job log> <out dir> writes the SCREENSHOT-BEGIN blocks as images.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1350 agent","8bf8fdb8:L1351 agent","8bf8fdb8:L1358 agent","8bf8fdb8:L1371 agent"],"by":["claude-code"]} -->

## F-intent-2400 The simulator has no crisis-screening model, so a plain Ask gets the 'screen not clear' line
In Compile 47730681989 on 1f899bd, the plain Ask on the simulator said "I've opened Amika. Your words are in her chat." (the screen was not clear, so her reply was not read). The flagged Ask said the crisis reply and opened amika://crisis. Her real reply reaching Siri needs a real iPhone with the screening model (docs/LAB.md check 17).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1364 tool","8bf8fdb8:L1370 agent","8bf8fdb8:L1374 agent"],"by":["claude-code"]} -->

## F-memory-2400 core-mac memory tests failed on the lead's 0dd4a52 until the names-file loader was fixed
Run 47718137110 on the lead's 0dd4a52 (the turn door): core-mac failed 64 tests, all in the memory tests that compare her Swift memory with memory.py (e.g. 'call me zoë please', the given-names tests). They pass on Linux. Run 47723765494 on 886ddee8 merged with ways-in: core-mac passed after the lead's names-file loading fix.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L1096 tool","8bf8fdb8:L1248 tool"],"by":["claude-code"]} -->

## D-2411 Ways-in crisis card is presented full screen from the screen in front (CrisisCardCover), not in its own window
Decision: amika://crisis and a dropped flagged turn show the crisis card through CrisisCardCover, a full-screen cover presented from the screen in front. The card is not put in a separate window (CrisisCardWindow). The keyboard is resigned first.
Why: Compile 47768291697 failed WaysInUITests.testTheCrisisLinkShowsItsCardOverASheetAlreadyUp with "XCTAssertTrue failed - the sheet under the card did not stay". The own-window card showed, but the sheet under it did not survive it.
Rejected: CrisisCardWindow, a separate window above the app's.

**Superseded 2026-12-12:** Compile 49023911059 on 8c198e0c: the card presented full screen from the screen in front was lost when the app replaced

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L2042 tool","8bf8fdb8:L2086 tool","8bf8fdb8:L2139 agent","8bf8fdb8:L2147 agent","8bf8fdb8:L2156 agent"],"by":["claude-code"]} -->

## F-tools-2401 screens_from_log.py finds no screenshots in a raw gh run log; cut the job's lines first
Running `python3 .github/scripts/screens_from_log.py` on the raw gh run view --log (unverified) output of run 47768291697 printed "0 screenshots". Each line carries the job prefix (apple, then UNKNOWN STEP, then a timestamp). Cutting the apple lines to their text (grep "^apple" then cut -f3- then sed to drop the timestamp) and running the script on that file printed "3 screenshots".

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2047 tool","8bf8fdb8:L2081 agent","8bf8fdb8:L2082 tool"],"by":["claude-code"]} -->

## D-2412 Crisis card stays owed until Done clears it; the cover brings it back when the app closes the sheet under it
Decision: CrisisCardCover keeps the crisis card owed (AppNavigator.crisisCard) until Done clears it. It retries until the card is seen on screen, and shows it again if anything but Done removes it. crisisCard is private(set) and is set only through showCrisis, which tells the cover at once.
Why: the lead's round 51 MUST: "the card is up over a sheet and the app closes that sheet by itself (its binding goes false): UIKit dismisses everything above it, the card too, with Done never tapped."
Rejected: not stated.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2296 agent","8bf8fdb8:L2297 agent","8bf8fdb8:L2351 agent","8bf8fdb8:L2360 agent"],"by":["claude-code"]} -->

## F-ci-2402 Compile 49018503882 on claude/v15-ways-in at a6464aaf: core-mac success; apple completed failure…
Compile 49018503882 on claude/v15-ways-in at a6464aaf: core-mac success; apple completed failure at the Probe step (the iPhone UI tests the request's last line names). Failed test visible in the log: AmikaPhoneUITests.WaysInUITests testTheCrisisCardShowsOverTheKeyboard (46.114 s). The lead's report also names OverASheetAlreadyUp as failing. Five probe tests passed: both Ask tests, the audit (0 failures over 21 labels), and the keyboard MEASURE.
Why: the ways-in round 51 probe, sent to the lead at L2375.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2346 tool","8bf8fdb8:L2375 agent"],"by":["claude-code"]} -->

## D-2413 Ways-in crisis card is in a window of its own above the app's, and the app's other windows are hidden from VoiceOver whi
Decision: The ways-in crisis card is presented in a window of its own above the app's, whose root is the card itself. While it shows, the app's other windows are hidden from VoiceOver; they are given back at Done, with a screen change posted (round 54-1).
Why: Compile 49023911059 on 8c198e0c: "Done took the card away, but a card presented over the import sheet took that sheet with it", and when the app replaced the sheet "the card went and never came back".
Rejected: presenting the card full screen from the screen in front (CrisisCardCover, the earlier D-2411), which that compile showed to fail.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2455 agent","8bf8fdb8:L2436 agent","8bf8fdb8:L2531 agent"],"by":["claude-code"]} -->

## F-ci-2403 Compile 49023911059 on claude/v15-ways-in at 8c198e0c: three crisis-card UI tests failed; the apple Probe step failed
Compile 49023911059 on claude/v15-ways-in at 8c198e0c: BUILD SUCCEEDED; apple Probe step failed. Failed: testTheCardComesBackWhenTheAppClosesTheSheetUnderIt (63.143 s), testTheCrisisCardShowsOverTheKeyboard (40.649 s), testTheCrisisLinkShowsItsCardOverASheetAlreadyUp (34.521 s). Passed: testTheCrisisCardPassesTheAccessibilityAudit, testTheCrisisLinkWhileASheetComesIn, testTheCrisisLinkWhileASheetGoes. MEASURE ways-in crisis-over-keyboard keyboard-before=true keyboard-hittable-under-card=false done-hittable=true.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2417 tool","8bf8fdb8:L2421 agent","8bf8fdb8:L2427 tool"],"by":["claude-code"]} -->

## F-tools-2402 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript shows ch…

<!-- librarian {"since":"2026-12-12","updated":"2026-12-13","evidence":["8bf8fdb8:L2397 agent","8bf8fdb8:L2531 agent","8bf8fdb8:L4052 agent","8bf8fdb8:L4053 tool"],"by":["claude-code"]} -->

## F-ci-2404 Compile 49030318585 on claude/v15-ways-in at 028f197d: three crisis-card UI tests failed in the apple Probe s
Compile 49030318585 on claude/v15-ways-in at 028f197d: core-mac success; apple completed failure at the Probe step. Failed: AmikaPhoneUITests.WaysInUITests testTheCardStaysWhenTheAppClosesTheSheetUnderIt (60.498 s), testTheCrisisCardShowsOverTheKeyboard (49.924 s), testTheCrisisLinkShowsItsCardOverASheetAlreadyUp (35.514 s). The error at WaysInUITests.swift:149 was 'XCTAssertTrue failed - the sheet under the card did not stay'. Passed: 7 tests, including testTheCrisisCardThroughTheBackgroundAndTwoLinks, testTheCrisisLinkWhileASheetComesIn and testTheCrisisLinkWhileASheetGoes. xcodebuild reported BUILD SUCCEEDED. Why: ways-in round 54 compile, reported to the lead as the probe for the crisis card over a sheet.
Unsure (self-check): The note gives one error for all three failed tests, but the grep shows testTheCardStaysWhenTheAppClosesTheSheetUnderIt failing at lines 203, 205 and 178 ("the crisis card did not show", "the card's Done is not on screen", "the card did not stay on screen"); only testTheCrisisCardShowsOverTheKeyboar The transcript: "The error at WaysInUITests.swift:149 was 'XCTAssertTrue failed - the sheet under the card did not stay'." (L2774).

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L2579 tool","8bf8fdb8:L2553 tool","8bf8fdb8:L2561 agent","8bf8fdb8:L2774 tool"],"by":["claude-code"]} -->

## D-2414 Diagnose the fresh-Home probe failure before changing app code
Decision: add a process-id check to each WaysInUITests link test and the crash-report print to compile.yml, run one Compile, and change no app code until the run names the cause.
Why: the failed test left the screen on a fresh Home with no card or sheet, a state no link makes, and xcodebuild's log showed no crash (the failing assertion was 'XCTAssertTrue failed - the sheet under the card did not stay').

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2688 tool","8bf8fdb8:L2693 tool","8bf8fdb8:L2700 agent","8bf8fdb8:L2705 agent","8bf8fdb8:L2783 tool","8bf8fdb8:L2861 agent"],"by":["claude-code"]} -->

## F-ci-2405 compile.yml prints the app's crash reports after a probe
Compile 49030318585 on claude/v15-ways-in at 028f197d: three probe tests ended with the screen on a fresh Home and no card or sheet, and xcodebuild's log showed no crash. compile.yml's apple job now has a `Job start` step (writes JOB_START) and a `Probe crash reports` step that always runs and never fails the job. It prints the AmikaPhone .ips reports newer than JOB_START (crash_reports.py --since) as CRASH-REPORT and CRASH- lines; with none it prints CRASH-NONE and the simulator's errors, faults and app-end lines from the last 40 minutes. Not measured yet: no run has shown a crash report.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L2705 agent","8bf8fdb8:L2769 tool","8bf8fdb8:L2792 agent","8bf8fdb8:L2825 agent","8bf8fdb8:L2866 agent","8bf8fdb8:L2935 agent","8bf8fdb8:L2958 agent","8bf8fdb8:L2959 tool","8bf8fdb8:L2994 agent","8bf8fdb8:L3006 agent"],"by":["claude-code"]} -->

## D-2415 Crash probe reads reports from this run and searches the simulator log for 40 minutes
Decision: the crash probe in compile.yml reads only .ips reports newer than the job start, and when there are none it searches the simulator log for the last 40 minutes.
Why: the UI tests take about 20 minutes, so a 2-minute window would miss earlier failures (the agent's reason at L3006).
Rejected: the 2-minute window the lead suggested.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2935 agent","8bf8fdb8:L2994 agent","8bf8fdb8:L3006 agent"],"by":["claude-code"]} -->

## D-2416 Ways-in UI test opens the crisis link through the system as well as the harness
Decision: WaysInUITests opens amika://crisis through the system with the app left running, in addition to the harness-opened links, and each link prints MEASURE pid before/now/same.
Why: the lead's round 54 asked for a pid check. The agent's reason (L2999): if only the harness way starts a new process, the harness is the cause, not a crash.
Rejected: opening the link only through the test harness.

**Superseded 2026-12-12:** Compile 49037406572 measured that XCUIApplication.open starts a new app process at every link (MEASURE ways-in crisis-pr

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L2994 agent","8bf8fdb8:L2999 agent"],"by":["claude-code"]} -->

## F-ci-2406 Python exact-text replace on compile.yml fails: its steps block appears in two jobs
The steps block of compile.yml (checkout, then the Toolchain step) is the same in the apple and core-mac jobs. A Python rep() on that text failed with `AssertionError` (the anchor count was 2; the agent noted 'core-mac has the same steps'). What worked: anchor the replace on `timeout-minutes: 60` followed by the apple job's steps, then re-run the YAML parse and the pytest checks.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2947 agent","8bf8fdb8:L2952 tool","8bf8fdb8:L2957 agent","8bf8fdb8:L2958 agent","8bf8fdb8:L2959 tool"],"by":["claude-code"]} -->

## F-crisis-2400 The lead branch shows the crisis card as a sheet; keyboard and sheet-closing cases not measured
On origin/claude/epic-brown-wgr4lg the crisis card is a SwiftUI sheet: AmikaPhone/AmikaPhoneApp.swift:55-56 `Color.clear.sheet(item: Bindable(AppNavigator.shared).crisisCard)` shows CrisisLinkSheet. Read by code only (L2975-2981): the card can wait behind another open sheet (note 43-3). Not measured: a card over the keyboard, the app closing the sheet under it, whether typed text survives, and whether the lead can crash there.

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L2975 agent","8bf8fdb8:L2976 tool","8bf8fdb8:L2981 tool"],"by":["claude-code"]} -->

## F-door-2400 XCUIApplication.open(URL) starts a new app process at every link; the crisis card's sheet 'losses' were the harness
Replaces F-door-11.

Compile 49037406572 on ways-in ac4aa3f5 printed the app's pid before and after each link. Every link opened with XCUIApplication.open(URL) gave a new pid: over a sheet already up, over the keyboard, the app closing the sheet under the card, a sheet coming in, one going, and from the background. There was no AmikaPhone crash report since the job's start, and no termination line in the simulator's log. The same link opened with XCUIDevice.shared.system.open, the app left running, kept the pid: the card over a sheet already up, then Done, the sheet still there, the keyboard back, a character typed, all passed. So round 51's and 54's 'Done takes the sheet' and 'the card goes when the app closes the sheet' were a fresh process with no sheet, not the card. F-door-11 read Compile 49023911059 (the presented card) the same way; that run had no pid check, so whether the presented card really took the sheet is NOT MEASURED. ways-in's WaysInUITests now open every link through the system (link(_:)). Other UI tests that use XCUIApplication.open over a state they built (KeepMemoryUITests' Open in Amika with the export sheet up) may be testing a relaunch too: not checked.

<!-- librarian {"since":"2026-12-12","evidence":[],"by":["agent"]} -->

## D-2417 WaysInUITests opens every crisis link through the system, the app left running, and checks the same process at each link
Decision: WaysInUITests opens every crisis link through XCUIDevice.shared.system.open (the AppLinks.open helper, which wraps it), with the app left running, and checks the app's pid is the same before and after each link.
Why: Compile 49037406572 on ac4aa3f5 printed the pid for each link: XCUIApplication.open gave a new pid each time (for example before=27810 now=28143 same=false), while the system open kept the process.
Rejected: opening links with XCUIApplication.open, which started a new process at each link.
Corrected 2026-12-12 by the self-check (L3218, L3223); it said: "Decision: WaysInUITests opens every crisis link through XCUIDevice.shared.system.open (the link(_:) helper), with the app left running, and checks the app's pid is the same before and after each link. Why: Compile 49037406572 on ac4aa3f5 p…"

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L3099 tool","8bf8fdb8:L3124 agent","8bf8fdb8:L3125 tool","8bf8fdb8:L3173 agent","8bf8fdb8:L3218 agent","8bf8fdb8:L3223 tool"],"by":["claude-code"]} -->

## D-2418 UI tests open amika:// links through AppLinks with the app left running; lint_ui_links.py fails any other XCUIApplicatio
Decision: every UI test opens an amika:// link through AppLinks.open, which uses XCUIDevice.shared.system.open with the app left running, and checks the app's pid is the same afterwards. Only one test, the cold-start link test, starts the app by a link on purpose (openStartingANewProcess via app.open) and asserts the pid changed. .github/scripts/lint_ui_links.py fails on any XCUIApplication.open outside AppLinks.swift; it runs in check_all.sh and ci.yml.
Why: Compile 49037406572 on ac4aa3f5 printed a new pid at every XCUIApplication.open link (before=27810 now=28143 same=false, no crash report), while the system open kept the process; so the earlier sheet and card failures were the harness starting a fresh app.
Rejected: not stated.
Why the Keep-memory test uses the link helper: it had never been measured properly, because the old way started a fresh app with no export sheet to replace.
Rejected: changing the app in this commit to make the Keep-memory test pass if it fails, because a failure would be a real problem with opening a file over a sheet, so it is reported separately and the app is left unchanged in this commit.
Why the lint can be relied on: it has tests for each form of call and it caught all 10 calls in the old WaysInUITests.

<!-- librarian {"since":"2026-12-12","updated":"2026-12-12","evidence":["8bf8fdb8:L3216 agent","8bf8fdb8:L3243 agent","8bf8fdb8:L3279 agent"],"by":["claude-code"]} -->

## F-tests-2400 Script tests fail to collect with the bare interpreter: httpx is missing
Tried: `python3 -m pytest -q -p no:cacheprovider .github/scripts` for the lint tests. It stopped with 'Interrupted: 1 error during collection' and 'ModuleNotFoundError: No module named 'httpx'' while importing test_watch_reply.py. Worked: run the script tests in check_all.sh's venv, or run the single new test file, test_lint_ui_links.py, which passes (5 passed).

<!-- librarian {"since":"2026-12-12","evidence":["8bf8fdb8:L3247 agent","8bf8fdb8:L3257 tool","8bf8fdb8:L3261 tool"],"by":["claude-code"]} -->

## F-ci-2407 Compile 49044898314 on claude/v15-ways-in at d435ea1a: all 12 probe tests passed
Compile 49044898314 on claude/v15-ways-in at d435ea1a: build succeeded; core-mac AmikaCore swift test passed (2843 tests in 518 suites); apple probe passed 12 of 12 (WaysInUITests, KeepMemoryUITests/testOpenInAmikaWithTheExportSheetUpShowsTheFile). Keep-memory test passed in the same process (pid 28742). CRASH-NONE since the job's start. Not measured: VoiceOver focus and speech, app switcher snapshot, permission alert on screen, a real iPhone.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3331 tool","8bf8fdb8:L3339 agent"],"by":["claude-code"]} -->

## F-tests-2401 lint_ui_links.py reports 0 direct link opens on the merged tree (ff427106)
After merging the lead's 8b45e99c into claude/v15-ways-in, `python3 .github/scripts/lint_ui_links.py` printed `lint_ui_links: ok`, and `grep` for `app.open(URL` or `.open(URL` in AmikaPhoneUITests (excluding AppLinks.swift) found 0. No UI test needed refit.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3378 tool","8bf8fdb8:L3383 agent"],"by":["claude-code"]} -->

## D-2419 UI link lint is an allow-list, and every link opened through AppLinks needs a process check after it
Decision: `.github/scripts/lint_ui_links.py` fails on any `.open` in AmikaPhoneUITests and AmikaWatchUITests unless its receiver is AppLinks, XCUIDevice.shared.system, SettingsNav or Tabs. It also fails an AppLinks.open with no AppLinks.sameProcess call after it in the same function. A bare open inside an extension of XCUIApplication fails too.
Why: reviewer round 57-1 found 19 shapes of .open that the first version passed without a flag.
Rejected: a deny-list of XCUIApplication.open calls, which the reviewer showed could be bypassed.
Why the process check fails when the process id can't be read: before the fix it passed on "?" == "?", so an unreadable id counted as the same process.
Why the lint reads the receiver as the last name before `.open` on its own: once spacing was removed, the previous statement merged into the receiver, so the allowed check failed on valid forms.
Why the lint tests have one row per shape: each of the 19 shapes the reviewer listed gets its own case, plus the allowed forms, so each shape is checked separately.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["8bf8fdb8:L3519 agent","8bf8fdb8:L3529 agent","8bf8fdb8:L3541 agent","8bf8fdb8:L3581 agent","8bf8fdb8:L3540 agent","8bf8fdb8:L3528 agent"],"by":["claude-code"]} -->

## F-crisis-2401 amika://crisis with the crisis card setting off opens Chat with no card
amika://crisis with the crisis card setting off opens Chat with no card (by reading, round 57). The lead's ruling: a link is an ask and always shows its card. Fixed locally in 11e85b56 (not pushed): CrisisCard.forLink and forLinkOpened in AmikaCore; AmikaCore tests pass (2887 tests in 524 suites). UI test testTheCrisisLinkShowsItsCardWithTheCardSwitchedOff is written but has not run on a Mac; it waits for the Compile.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["8bf8fdb8:L3554 agent","8bf8fdb8:L3559 tool","8bf8fdb8:L3565 tool","8bf8fdb8:L3633 agent","8bf8fdb8:L3639 agent","8bf8fdb8:L3649 agent","8bf8fdb8:L3674 agent","8bf8fdb8:L3873 agent","8bf8fdb8:L3807 agent","8bf8fdb8:L3837 agent"],"by":["claude-code"]} -->

## D-2420 A bare amika://crisis link shows the crisis card even with the card switch off; a flagged intent verdict keeps the switc
Decision: a bare amika://crisis link (no verdict) always shows its card (CrisisCard.forLink). A link carrying a flagged intent turn's verdict keeps Settings > Crisis support's card switch (CrisisCard.forReply, nil when the card is off).
Why: the lead's round 57 ruling: "a link is an ask, opened by the person or a control they tapped, so it shows the card even with Settings > Crisis support's card switched off." The switch governs the cards the app shows by itself.
Rejected: not stated.
Why: a flagged Ask passes its own verdict and stays on `forReply`, which honours the Settings > Crisis support switch; only a bare link with no verdict gets the new `forLink`.
Rejected: an optional-chain check at the call site, because it is too subtle; a verdict whose card is off has to stay empty rather than fall through to the link card.
Why: the choice is put in AmikaCore as one tested function, so the verdict-versus-link selection is not left to inline optional-chaining.

<!-- librarian {"since":"2026-12-13","updated":"2026-12-13","evidence":["8bf8fdb8:L3633 agent","8bf8fdb8:L3649 agent","8bf8fdb8:L3674 agent","8bf8fdb8:L3648 agent"],"by":["claude-code"]} -->

## D-2421 A window the scene shows while the crisis card is up is hidden from VoiceOver and given back at Done
Decision: while the crisis card is up, any window that becomes visible in the scene is hidden from accessibility (WindowWatch in CrisisCardCover), and Done gives it back with the others.
Why: reviewer round 57-3 (KNOWN_ISSUES: a window the app adds while the card is up was not hidden, so VoiceOver might reach it).
Rejected: not stated. Not measured: whether VoiceOver stays on the card.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3837 agent","8bf8fdb8:L3873 agent"],"by":["claude-code"]} -->

## F-ci-2408 compile_probe.py refuses a probe with more than 6 test names
Tried: a compile probe listing the 12 crisis tests of AmikaPhoneUITests/WaysInUITests one by one. Error from `python3 .github/scripts/compile_probe.py docs/compile/REQUEST.md`: `probe refused: a probe runs at most 6 names, this one has 12`. Worked: the last line of docs/compile/REQUEST.md is `probe: AmikaPhoneUITests/WaysInUITests`, which runs the whole class (14 tests, including the talk and ask ones) as one name.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3847 tool","8bf8fdb8:L3851 agent"],"by":["claude-code"]} -->

## D-2422 Ways-in round 57 follow-up pushed before its own Compile, after the lead's batch 21
Decision: merge the lead's 9fda6f61 (batch 21) into claude/v15-ways-in, run check_all on the merged tree, push 9196cd01 with `[skip ci]` on the head commit, and start ways-in's one Compile only after the lead's Compile 49053200870 result and fable-review-app's read.
Why: rule R-003 (tests pass before push), and the lead's order: "Wait for the lead's Compile result before you request yours, so a red there is fixed in the same sha."
Rejected: not stated.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3954 tool","8bf8fdb8:L3991 agent","8bf8fdb8:L4020 agent"],"by":["claude-code"]} -->

## F-ci-2409 WaysInUITests whole class (14 tests) fits one probe
On Compile 49044898314 the 14 WaysInUITests tests took about 281 s in all (longest: the background test 43 s, cold start 36 s), well inside the 31-minute probe stop, so the whole class can be one probe name.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L3965 agent","8bf8fdb8:L4020 agent"],"by":["claude-code"]} -->

## D-2423 Ways-in follow-up: docs-only merge after the lead's batch 24, no second Compile
Decision: ways-in does not dispatch a second Compile. After the lead pushes batch 24, ways-in merges that head, adds its KNOWN_ISSUES line, runs check_all, pushes with `[skip ci]` and sends the head to the lead. The lead has read 49055471117 and merged 9196cd01 as a0925e31.
Why: the lead's message: 'Agreed as you planned: no second Compile.' and 'a docs-only merge, no Compile.'
Rejected: a second Compile on the merged sha, which the lead had offered to approve first.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4156 tool","8bf8fdb8:L4201 tool"],"by":["claude-code"]} -->

## F-ci-2410 Compile 49055471117 on claude/v15-ways-in at 9196cd01: 14 of 14 WaysIn probe tests passed, switch-off link measured
Compile 49055471117 on claude/v15-ways-in at 9196cd01: success. All 14 AmikaPhoneUITests.WaysInUITests passed in 277.602 s total (about 8 min for the probe step including the build). Card switch-off test testTheCrisisLinkShowsItsCardWithTheCardSwitchedOff passed in 19.039 s; MEASURE ways-in crisis-card-off link-card-gone-at-done=true. amika://crisis still showed its card in the same app process; Done took it away. No crash report (CRASH-NONE). Swift on the Mac: 'Test run with 2890 tests in 525 suites passed after 204.334 seconds'. Why: ways-in round 57 follow-up, the probe for the card switch-off and the 14 WaysIn tests.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4166 tool","8bf8fdb8:L4171 tool","8bf8fdb8:L4189 agent","8bf8fdb8:L4209 tool"],"by":["claude-code"]} -->

## F-crisis-2402 Round 57-3 (crisis card's hidden windows) has no UI test; only a wiring test reads the source
The crisis card's cover hides windows the scene adds while the card is up (reviewer round 57-3). No UI test covers this; only a wiring test reads the source text, and fable-review-app's NIT 61-2 says so. Not measured on Mac or simulator. The KNOWN_ISSUES entry stays 'fixed by reading'. Its NIT 61-1 (quieted holds windows strongly until Done) also stays.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4056 agent","8bf8fdb8:L4216 agent"],"by":["claude-code"]} -->

## F-tools-2403 A chained sleep longer than the Bash limit is blocked
Replaces F-tools-1605.

Replaces F-tools-17701.

Replaces F-tools-42.

A chained sleep is blocked by the Bash tool. `sleep 400; tail -5 <task output file>` was refused: "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Also `sleep 30` followed by pgrep -fa ... (unverified) was refused with "Blocked: sleep 30 followed by:", so any sleep chained with other commands is blocked, not only long ones. Instead, wait with a background Bash call running an until-loop (until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done, run_in_background: true), or read the output file with Read.
Unsure (self-check): The note generalizes from one refused `sleep 30` to 'any sleep chained with other commands is blocked', but the transcript shows short chained sleeps running fine: `sleep 15; gh api ...` (L10700), `&& sleep 8; gh api ...` (L10558) and `sleep 2; cd ...` (L10872) all returned normal results. The transcript: "sleep 15; gh api" (L10700, L10558).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but the transcript only shows a 240 s chained sleep refused (L14762), while `sleep 20; gh api repos/nubi305/amika-watch/actions/runs/47685836803` ran and returned normal results (L14088). The transcript: "Blocked: sleep 240 followed by: tail -2" (L14762, L14088).
Unsure (self-check): The note says any sleep chained with other commands is blocked, but a chained loop with sle…

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4052 agent","8bf8fdb8:L4053 tool"],"by":["claude-code"]} -->

## F-tests-2402 FableReviewLearnStopTests.testLearnStopDoesNotAbortThePromptRead failed once under full-suite load
In the full check_all run on claude/v15-ways-in (after merging the lead's a0925e31), AmikaCore swift test failed with: error: FableReviewLearnStopTests.testLearnStopDoesNotAbortThePromptRead : XCTAssertGreaterThan failed: ("0") is not greater than ("0") - the engine was never told to stop. The test passed 6 of 6 runs when run alone with --filter FableReviewLearnStopTests, and a full rerun of AmikaCore swift test passed (2904 tests in 525 suites). The test reads a cancel count after a 1 s prefill engine, so it looks timing-sensitive under load. It came in with the lead's merge; the lead was told.

<!-- librarian {"since":"2026-12-13","evidence":["8bf8fdb8:L4307 tool","8bf8fdb8:L4312 agent","8bf8fdb8:L4326 tool","8bf8fdb8:L4331 agent","8bf8fdb8:L4332 tool","8bf8fdb8:L4336 tool"],"by":["claude-code"]} -->
