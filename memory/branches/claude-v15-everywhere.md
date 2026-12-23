---
title: Notes from branch claude/v15-everywhere
type: branch-notes
branch: claude/v15-everywhere
---
# Notes from branch `claude/v15-everywhere`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-34600 Everywhere step 2: the Done button is offered only once a reminder is due
Decision: the Lock Screen and StandBy Done button appears only for a reminder or habit that is due (it has rung), not for one still pending.
Why: a pending reminder has no public cancel in the iOS APIs the agent checked, so a Done button for it would act on nothing the person can undo. Rejected: offering Done on every upcoming reminder.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L673 agent","79e0347f:L674 agent"],"by":["claude-code"]} -->

## D-34601 TestFlight: Communication Notifications input off by default
Decision: the TestFlight workflow input `communication_notifications` defaults to off, so the iPhone app is signed without Communication Notifications until the person ticks it in the developer portal.
Why: the agent's stated reason in the input's design: off so signing never breaks before the person ticks it. Her messages come as plain notifications titled Amika until then.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L364 agent","79e0347f:L370 agent"],"by":["claude-code"]} -->

## D-34602 Everywhere: her words on Lock Screen and StandBy surfaces are off by default
Decision: the Settings 'Where she shows up' Show previews switch is off by default, so an event shows as 'An event at 3pm' and her words (an event's title, a reminder's text) show only when the person turns it on.
Why: the code comment states the default: "Off by default" (L720); the brief's privacy stance keeps words off the locked screen, as the existing Keep words off the Lock Screen switch does.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L720 agent","79e0347f:L728 agent"],"by":["claude-code"]} -->

## F-tests-34600 swift test --filter matches Swift type names, not @Suite titles
`swift test --skip-build --filter "everywhere"` in AmikaCore ran 0 tests ("Test run with 0 tests in 0 suites passed"), because the @Suite display titles are not matched. `swift test --skip-build --filter "SurfaceTimelineTests|HerMessageTests"` matched the struct names and ran 16 tests in 2 suites.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L536 tool","79e0347f:L544 agent","79e0347f:L545 tool"],"by":["claude-code"]} -->

## F-tools-34600 A chained sleep longer than the Bash limit is blocked, but not reliably
Replaces F-tools-2504.

A chained sleep was refused by the Bash tool: `sleep 400; tail -5 <task output file>` returned "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block." Chained sleeps also ran normally in session 79e0347f: sleep 600; tail -3 <log> (unverified) (L459), sleep 300; tail -4 <log> (unverified) (L827) and sleep 580; tail -4 <log> (unverified) (L846) all returned output. So the block is not reliable. If a chained sleep is refused, wait with a background Bash call running an until-loop, or read the output file with Read.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L459 agent","79e0347f:L827 agent","79e0347f:L846 agent"],"by":["claude-code"]} -->

## D-34603 Compile probe names iPhone UI tests only
Decision: docs/compile/REQUEST.md's probe line names AmikaPhoneUITests/EverywhereUITests and AmikaPhoneUITests/EverywhereAliveUITests only.
Why: "The compile probe only runs iPhone UI tests; dropping the Watch name from the request so it doesn't trip the probe."
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1922 agent","79e0347f:L1923 agent"],"by":["claude-code"]} -->

## D-34604 Her one Live Activity replaces the pet activity's role (everywhere step 3)
Decision: one Live Activity for her (AmikaPhone/Services/PhoneHerActivity.swift, Shared/HerActivity.swift, AmikaWidgets/HerLiveActivity.swift) shows her thinking, helper jobs, things waiting for them, a timer, a place reminder or a download. A crisis flag ends it. The pet's Live Activity is routed through it.
Why: not stated beyond the everywhere step 3 brief (docs/briefs/everywhere.md).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1036 agent","79e0347f:L1114 agent"],"by":["claude-code"]} -->

## D-34605 Watch face follows the phone's surface snapshot
Decision: the iPhone sends its surface snapshot (care hold, previews switch, their day) and the Always-On switch to the Watch as surface_push (AmikaCore WCMessage case surfacePush). The Watch keeps the newest one for its face and its wrist-raise greeting.
Why: the agent's design note: "so the Watch face follows the same rules" (L1343).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1343 agent","79e0347f:L1632 agent"],"by":["claude-code"]} -->

## D-34606 Step 4 core tested in an isolated copy while the gate runs
Decision: build and test step 4's AmikaCore changes in the copy at scratchpad core4 while check_all runs on the working tree.
Why: "so the gate's tree stays untouched" (L1620).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1620 agent","79e0347f:L1627 agent"],"by":["claude-code"]} -->

## D-34607 Idle Home body at 20 fps while still (everywhere step 5)
Decision: AlivePace (AmikaCore/Sources/AmikaCore/EverywhereAlive.swift) draws the Home body at 60 frames a second while a gesture, clip, emotion change or her mouth moves, and at 20 while only breath, sway and blinks move. It is never frozen while awake; Always On, asleep, Reduce Motion and Low Power keep their pauses.
Why: not stated beyond the step 5 task ('alive Home idle clips with energy measure').
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1779 agent","79e0347f:L1900 agent"],"by":["claude-code"]} -->

## F-build-34600 Watch build: Array passed where a Set is expected (HourlyScheduler.swift:57:42)
Compile 50621431914 on 5c214f9 (apple job) failed at AmikaWatch/Services/HourlyScheduler.swift:57:42 with error: cannot convert value of type 'Array<UNNotificationCategory>' to expected argument type 'Set<UNNotificationCategory>'. Fixed in b4de5be by wrapping the categories in a Set. Only the macOS Compile builds AmikaWatch code; the Linux gate does not.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["79e0347f:L1956 tool","79e0347f:L1966 tool","79e0347f:L1970 tool","79e0347f:L2003 agent","79e0347f:L2004 tool","79e0347f:L2020 agent","79e0347f:L2107 agent"],"by":["claude-code"]} -->

## F-build-34601 Linux syntax check for Swift files that only the Mac builds
/opt/swift/usr/bin/swiftc -parse <file> (unverified) parses one Swift file on Linux without type checking. It was used on AmikaPhone, Shared and AmikaWatch files, which only the macOS Compile builds.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1227 agent"],"by":["claude-code"]} -->

## F-ci-34600 lint_isolation rejects a NotificationCenter closure that is not @Sendable
check_all's lint_isolation failed on the observer closure in AmikaPhone/Services/PhoneHerActivity.swift (one test failed: test_lint_isolation.py::test_the_repository_passes). The lint wants a hop inside or `// isolation: <reason>`. What passed: `{ @Sendable _ in` with MainActor.assumeIsolated { ... } (unverified), as PhoneSurfaces does.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1601 tool","79e0347f:L1605 agent","79e0347f:L1606 agent"],"by":["claude-code"]} -->

## F-ci-34601 Compile probe runs iPhone UI tests only
The last line of docs/compile/REQUEST.md with probe: ... (unverified) runs only iPhone UI tests (compile.yml probe; comment at compile.yml line 9 names AmikaPhoneUITests). A Watch UI test name on that line is not run, so AmikaWatchUITests/WatchEverywhereUITests was removed from the probe line.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1917 tool","79e0347f:L1922 agent","79e0347f:L1923 agent"],"by":["claude-code"]} -->

## F-tests-34601 HandsMeansCareTests reads HeartRelay.swift source order
HandsMeansCareTests checks the order of lines in HeartRelay.swift with `inOrder`. Adding a step-3 line to `turnBegins` broke it (the AmikaCore swift test step failed with 2 issues). Fixed by changing the expected line to `func turnBegins(`.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1176 tool","79e0347f:L1189 agent","79e0347f:L1195 agent","79e0347f:L1203 agent","79e0347f:L1212 agent"],"by":["claude-code"]} -->

## F-tests-34602 Test time strings use the project's style: 12pm
A test expecting `12 PM` failed with `Expectation failed` in greeting.greet; the project writes times as `12pm`. Use `12pm` in expected strings.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L1642 tool","79e0347f:L1645 agent"],"by":["claude-code"]} -->

## D-34608 Watch notification categories are passed to setNotificationCategories as a Set
Decision: wrap the categories list (the hourly action category plus WatchSurfaces.categories) in a Set in AmikaWatch/Services/HourlyScheduler.swift configure().
Why: Compile 50621431914 failed at HourlyScheduler.swift:57:42: cannot convert 'Array<UNNotificationCategory>' to expected argument type 'Set<UNNotificationCategory>'.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2020 agent","79e0347f:L2021 tool","79e0347f:L2107 agent"],"by":["claude-code"]} -->

## D-34609 Reminder tap handler passes the reminder text, not the notification content, across actors
Decision: in the nonisolated didReceive delegate method, pass only the reminder text into WatchSurfaces.answered inside the @MainActor Task; the UNNotification content stays on the delegate's side.
Why: Compile 50625436187 on b4de5be failed at HourlyScheduler.swift:289:31 with 'sending content risks causing data races'.
Rejected: passing the content object itself (the cause of the error).

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2138 tool","79e0347f:L2149 agent","79e0347f:L2150 tool"],"by":["claude-code"]} -->

## F-build-34602 Watch build: passing UNNotification content into a main-actor Task fails (HourlyScheduler.swift:289:31)
Compile 50625436187 on b4de5be (apple job) failed at AmikaWatch/Services/HourlyScheduler.swift:289:31 with error: sending 'content' risks causing data races. The cause: the nonisolated UNUserNotificationCenterDelegate method took `response.notification.request.content` and handed it to a Task { @MainActor in ... } (unverified). Fix that worked on the Linux parse check: pass only the reminder text across actors, and have WatchSurfaces.answered take that text. Only the Mac build confirms it; the Linux gate does not build AmikaWatch.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2138 tool","79e0347f:L2140 agent","79e0347f:L2144 tool","79e0347f:L2149 agent","79e0347f:L2150 tool"],"by":["claude-code"]} -->

## F-ci-34602 Compile 50631432266 on 735efe5: apple and core-mac green; everywhere UI probe passed
Compile 50631432266 on claude/v15-everywhere at 735efe5 finished apple success and core-mac success. The probe ran AmikaPhoneUITests/EverywhereUITests and EverywhereAliveUITests: testHomeIdleIsAliveAtALowerFrameRate passed in 58.953 s, testEverySurfaceInLightDarkAndTheLargestText passed in 156.040 s, testTheirWordsShowOnlyWithPreviewsOn passed in 9.178 s. Frame rate is simulator-only; device energy not measured.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2200 tool","79e0347f:L2205 tool","79e0347f:L2218 tool"],"by":["claude-code"]} -->

## F-ci-34603 Compile log screenshots: decode SCREENSHOT-BEGIN blocks; the HOME-IDLE-FPS print was not found by grep
The Compile log has 31 SCREENSHOT-BEGIN ... SCREENSHOT-END blocks. A Python script that collects the base64 lines between them wrote 31 PNG files, but one block failed with 'Incorrect padding', so that key was not written. Grepping the log for 'fps' or 'IDLE' found only the test-case lines, not the HOME-IDLE-FPS print, so the frame-rate number is not read from the log yet. Screenshots still arrive in the log.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2218 tool","79e0347f:L2222 agent","79e0347f:L2223 tool"],"by":["claude-code"]} -->

## F-merge-34600 Lead merge into claude/v15-everywhere conflicts in three files; keep both sides
Merging origin/claude/epic-brown-wgr4lg (148 commits) into claude/v15-everywhere conflicts in .github/workflows/testflight.yml, docs/compile/REQUEST.md and memory/REPORT.md. Check first with `git merge --no-commit --no-ff origin/claude/epic-brown-wgr4lg`, read `git diff --name-only --diff-filter=U`, then `git merge --abort`. Resolved: testflight.yml keeps both the `communication_notifications` input (default off) and the `homekit` input with its if-block; REQUEST.md keeps both sides' lines; memory/REPORT.md taken from ours with `git checkout --ours`. grep -rln '<<<<<<<' (unverified) lists memory/findings/merge.md and ci.md, but grep -n '^<<<<<<<\|^>>>>>>>' (unverified) on them finds nothing, so they are not real conflicts.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2250 tool","79e0347f:L2256 tool","79e0347f:L2264 agent","79e0347f:L2265 tool","79e0347f:L2272 tool","79e0347f:L2279 agent","79e0347f:L2284 agent","79e0347f:L2288 tool"],"by":["claude-code"]} -->

## D-34610 review-57 crisis gaps fixed on the surfaces (M1, M2, M3, SHOULD 1 and 6)
Decision: a flag reaches every surface at once. M1: every reading of their words writes the surfaces again (test everyReadingOfTheirWordsWritesTheSurfacesAgain). M2: her timer and place doings carry the turn that booked them (HerActivitySources), so a late flag ends the Live Activity at once. M3: the Watch's care check also reads the late care (test theWatchReadsCareFromALateFlagToo). SHOULD 1: while the screen is dimmed her face takes Home's place, except while care is here (SurfaceAlwaysOn.coversHome). SHOULD 6: the Watch nudge keeps its sound (completionHandler([.banner, .sound])).
Why: the lead's review-57 verdict on 7df9a5db2: "NOT YET — three crisis gaps, each a small fix; everything else holds."

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2515 agent","79e0347f:L2560 agent","79e0347f:L2571 agent","79e0347f:L2639 agent","79e0347f:L2549 agent"],"by":["claude-code"]} -->

## F-build-34603 After a merge, a link error names a changed init: clear the build with swift_build_fresh.py, not by hand
After the lead's merge 7cbec91, `swift test --filter EverywhereFlagTests` in AmikaCore failed to link: undefined reference to '$s9AmikaCore12HandsBookingV2id4kind6fireAt...' (unverified) at AmikaPhoneTurnTests HandsRound29Tests.swift:154 (also 155, 168, 186), then `clang: error: linker command failed`. Tried: `rm -rf .build/*/debug/AmikaPhoneTurnTests.build`; the next run failed with error: unable to load output file map ... output-file-map.json ... noEntry (unverified). Worked: `python3 .github/scripts/swift_build_fresh.py` (it removed AmikaCore/.build), then the swift test run passed.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2584 tool","79e0347f:L2592 agent","79e0347f:L2607 tool","79e0347f:L2616 tool","79e0347f:L2631 tool"],"by":["claude-code"]} -->

## F-ci-34604 Home idle frame-rate test passes but its HOME-IDLE-FPS line is not in the Compile job log
Compile 50638041322 (job 156251628771) passed testHomeIdleIsAliveAtALowerFrameRate, but the log has no HOME-IDLE-FPS line, so the exact frame rate is not recorded. The test bounds it: every 5 s window above 5 fps, lowest below 40. The lead asked for the line to be attached or put in the step summary; the 20 fps target is not measured by the log.

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2399 tool","79e0347f:L2417 agent","79e0347f:L2449 tool"],"by":["claude-code"]} -->

## F-tools-34601 context-librarian checkpoint: put --next before the -- separator, then the summary
node .context-librarian/cli.mjs checkpoint "<summary>" --next "<step>" (unverified) printed the usage text instead of saving: `checkpoint [--next STEP]... [--session ID] [--file FILE] [--json] <summary...|->`. The form that saved: node .context-librarian/cli.mjs checkpoint --next "<step>" -- "<summary>" (unverified) (reply: "Checkpoint saved").

<!-- librarian {"since":"2026-12-20","evidence":["79e0347f:L2362 agent","79e0347f:L2363 tool","79e0347f:L2369 tool","79e0347f:L2372 agent","79e0347f:L2374 tool"],"by":["claude-code"]} -->

## D-34611 Everywhere 7925c49 keeps review-57 SHOULD 1 and SHOULD 6 despite the lead's 'No SHOULDs'
Decision: keep SHOULD 1 (while care is here, the dimmed Always On screen keeps Home so the helplines stay in sight) and SHOULD 6 (a Watch reminder that arrives while the app is open has its sound back) in 7925c49. Lead to decide; the worker offered to remove them.
Why: each undoes a regression that the worker's own step 4 introduced, not a new feature.
Rejected: removing them now (offered to the lead, not done).

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2800 agent","79e0347f:L2703 agent"],"by":["claude-code"]} -->

## D-34612 Everywhere feature freeze: fix only review-57 MUSTs M1-M3
Decision: during the freeze, the everywhere branch fixes only review-57's MUSTs M1-M3 (a late crisis flag reaches every surface: the Live Activity ends; the Watch greeting and widgets drop the turn), with one late-flag path (D-67002). No SHOULDs, nothing new. Merge the lead first (51d2b28).
Why: the lead relayed that the person said 'We need first a working product'.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2748 tool","79e0347f:L2800 agent"],"by":["claude-code"]} -->

## F-ci-34605 Compile 50703769885 on everywhere 7925c49: three iPhone UI tests passed
Compile 50703769885 on claude/v15-everywhere at 7925c49: apple and core-mac green. Ran EverywhereAliveUITests testHomeIdleIsAliveAtALowerFrameRate (61.6 s), EverywhereUITests testEverySurfaceInLightDarkAndTheLargestText (158.6 s) and testTheirWordsShowOnlyWithPreviewsOn (8.0 s), all passed. The Watch UI test file was built but not run, because the compile probe runs iPhone UI tests only.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2698 tool"],"by":["claude-code"]} -->

## F-merge-34601 Lead 51d2b28 merged into claude/v15-everywhere: three conflicts, resolved to the lead's code
Merging origin/claude/epic-brown-wgr4lg (51d2b28) into claude/v15-everywhere conflicted in AmikaPhone/Models/PhoneModel.swift (late-flag undo: the lead's PhoneHands.shared.undo(turn:) (unverified) returns a tuple), AmikaPhone/Services/ModelDownloads.swift (the lead's voice-then-mind download; `VoiceDownloadPlan`) and docs/compile/REQUEST.md. Resolved keeping the lead's code, then adding review-57 M1 `PhoneSurfaces.refresh()` after the undo and the Live Activity progress after the download. Merge 69ce925; gate exit 0.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2762 tool","79e0347f:L2766 tool","79e0347f:L2771 agent","79e0347f:L2778 agent","79e0347f:L2784 tool","79e0347f:L2819 tool"],"by":["claude-code"]} -->

## D-34613 HerDoingKind ordering uses an explicit rank, not a force-unwrapped lookup
Decision: HerDoingKind gets an explicit `rank` property (one case per line), and its `<` compares ranks.
Why: lint_crash flagged the forced `firstIndex` lookup at EverywhereActivity.swift:25, and review-57 said 'not yet' on 69ce925 for that reason.
Rejected: adding a line to ALLOWED in lint_crash.py, since the lint's own rule is to fix each line it names.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2926 tool","79e0347f:L2936 agent","79e0347f:L2957 agent"],"by":["claude-code"]} -->

## F-ci-34606 lint_crash rejects a force unwrap of outside input; fix with an explicit rank
`python3 .github/scripts/lint_crash.py` flagged `AmikaCore/Sources/AmikaCore/EverywhereActivity.swift:25: force unwrap of outside input: allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)!` and reported `1 crash-class line(s)`, which failed the gate on claude/v15-everywhere at 69ce925. Fixed by giving each HerDoingKind case an explicit `rank` and a test that the order matches the declared one; the lint then reports `crash classes: none outside the allow-list in 473 files` with no allow-list entry added.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2926 tool","79e0347f:L2936 agent","79e0347f:L2942 tool"],"by":["claude-code"]} -->

## F-merge-34602 Lead 26b92e0 conflicts in DeleteAll.swift and REQUEST.md
Merging origin/claude/epic-brown-wgr4lg (26b92e0) into claude/v15-everywhere conflicted in AmikaCore/Sources/AmikaCore/DeleteAll.swift (both sides added a new enum case at the end of the store list: the everywhere siriDonations and the lead's crashShield) and docs/compile/REQUEST.md. Resolved keeping both sides in each, with a python regex that replaced every conflict block. Merge commit 42480f2.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2917 tool","79e0347f:L2921 tool","79e0347f:L2924 agent"],"by":["claude-code"]} -->

## F-phone-34600 Notification entry point for alive-phone
Her one-off notifications go through `PhoneHerMessages.styled(_ content: UNMutableNotificationContent, identifier: String) async -> UNNotificationContent` in AmikaPhone/Services/PhoneHerMessages.swift (main actor). It only changes identifiers that `HerMessage.isHers(identifier:)` accepts (`amika-first-` or the recap prefix). alive-phone should book through the speaks-first path in AmikaPhone/Interaction/HeartRelay.swift, which calls `styled` at line 452 and also applies the crisis hold, 'Keep her words off' and the 2-a-day budget (D-3713). Calling `styled` directly skips those three.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L2854 tool","79e0347f:L2858 agent","79e0347f:L2870 agent"],"by":["claude-code"]} -->

## D-34614 Lead be10843 merge keeps both sides in every conflict
Decision: where the lead's be10843 and this branch both changed a list or a switch, keep both sides: the DeleteAll storing patterns, WCMessage cases errandResult and surfacePush, and both Compile request lines.
Why: the lead's instruction: "Resolve three conflicts by hand. ... keep both errandResult and surfacePush ... docs/compile/REQUEST.md: keep both." (cross-session message, L3082).

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3082 agent","79e0347f:L3112 agent"],"by":["claude-code"]} -->

## F-ci-34607 A Compile dispatched by gh api is not listed at once; poll for its run id
`gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/441901642/dispatches -f ref=claude/v15-everywhere` followed by a 20 s sleep and a runs query returned no run (null fields). A query about 30 s later listed run 50852641935 as in_progress on caf9ead. This refines F-ci-2704, which says the run id is readable straight after dispatch: poll for it.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3173 agent","79e0347f:L3174 tool","79e0347f:L3183 tool"],"by":["claude-code"]} -->

## F-merge-34603 Lead be10843 merge conflicts in DeleteAll, WCMessage and REQUEST.md, plus a duplicate Info.plist key
Merging lead be1084391 (batch61) into claude/v15-everywhere conflicted in AmikaCore/Sources/AmikaCore/DeleteAll.swift (`.donate(` on this branch vs the lead's `indexAppEntities` and `indexSearchableItems` in the storing-patterns line), AmikaCore/Sources/AmikaCore/WCMessage.swift (`surfacePush` vs `errandResult` in the enum, the decode and the dictionary switch) and docs/compile/REQUEST.md. AmikaPhone/Info.plist then had two `NSUserActivityTypes` keys (`INSendMessageIntent` and `app.amika.reminder`) with no conflict marker. Resolved by hand, keeping both sides, and merged into one key. `python3 .github/scripts/lint_plists.py` clean; merge commit caf9ead.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3092 tool","79e0347f:L3097 tool","79e0347f:L3107 tool","79e0347f:L3114 tool","79e0347f:L3127 agent"],"by":["claude-code"]} -->

## D-34615 Watch: careHere and the crisis card read one homeCare property
Decision: `careHere` and `crisisCard` in AmikaWatch/ViewModels/WatchViewModel.swift both read one `homeCare` property (lastCare ?? lateCare ?? IdeaStore.shared.care, with ErrandStore.shared.careNotice for errands), so the wrist greeting and the crisis card cannot drift apart.
Why: the lead's review-57 round 5 message: "derive both from ONE property so they can't drift".
Rejected: keeping two separate expressions, which is how the flagged Quick Idea and errand cases were missed.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3250 tool","79e0347f:L3277 agent"],"by":["claude-code"]} -->

## D-34616 Surface write guard ignores updatedAt
Decision: the unchanged-write guard in Shared/SurfaceStore.swift compares snapshots with showsTheSame(as:) (unverified) in AmikaCore/Sources/AmikaCore/EverywhereSurfaces.swift, which compares everything except `updatedAt`.
Why: the lead's review-57 round 5 message: the "unchanged" guard compared updatedAt, so it never held.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3250 tool","79e0347f:L3297 agent"],"by":["claude-code"]} -->

## F-tests-34603 Mutation check for a source-coverage test
To see that a test catches a dropped source: copy the file to the scratchpad, sed out one term (here the errand and idea terms in careHere/homeCare in AmikaWatch/ViewModels/WatchViewModel.swift), run `swift test --filter "everyCrisisCardSourceIsCareForTheWrist"` in AmikaCore/, check for the three "is missing" issues, then copy the backup back and check `git diff --stat`. It worked: the test reported 3 issues on the mutant.

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3354 agent","79e0347f:L3355 tool"],"by":["claude-code"]} -->

## F-tests-34604 Stamp-only snapshot test needs a non-mood change
A test that builds two SurfaceSnapshot.make(...) with mood `.happy` and expects them to show the same failed: "✘ Test aNewTimeStampAloneShowsTheSame() failed after 0.020 seconds with 1 issue." The agent read `.happy` as not kept as a surface mood. It worked after the test varied the event title instead, and the suites then passed: "Test run with 21 tests in 2 suites passed".

<!-- librarian {"since":"2026-12-21","evidence":["79e0347f:L3336 agent","79e0347f:L3337 tool","79e0347f:L3342 agent","79e0347f:L3343 agent","79e0347f:L3344 tool"],"by":["claude-code"]} -->

## D-34617 careHere covers every crisis card on the Watch through homeCare
Decision: WatchViewModel.homeCare (unverified) (`lastCare ?? lateCare ?? IdeaStore.shared.care`) feeds both Home's crisis card and `careHere`; `careHere` is `homeCare != nil || ErrandStore.shared.careNotice != nil`, so the wrist greeting and the dimmed Always-On screen stand aside whenever any crisis card has a verdict.
Why: review-57 round 5 MUST: a flagged Quick Idea or errand was care for the wrist but did not reach careHere.

<!-- librarian {"since":"2026-12-22","evidence":["79e0347f:L3489 agent"],"by":["claude-code"]} -->

## D-34618 SurfaceStore.write skips a snapshot that differs only in its time stamp
Decision: SurfaceStore.write skips when only the time stamp changed, using `SurfaceSnapshot.showsTheSame(as:)` in AmikaCore, with a test.
Why: one of the two quick fixes the lead listed for everywhere round 5.

<!-- librarian {"since":"2026-12-22","evidence":["79e0347f:L3489 agent"],"by":["claude-code"]} -->

## F-apps-34600 The older Live Activity draws the drawn face directly, bypassing AmikaStill
`AmikaWidgets/AmikaLiveActivity.swift` lines 13, 33, 47 and 52 call `AmikaFace` directly, so the older Live Activity shows the drawn face even when an art pack is imported. A change inside `AmikaStill` (`Shared/ArtPackDisplay.swift:264`) does not reach it.

<!-- librarian {"since":"2026-12-22","evidence":["79e0347f:L3523 tool","79e0347f:L3535 agent"],"by":["claude-code"]} -->

## F-apps-34601 Notification face is made once per launch and cached; a look change needs forgetFace()
`AmikaPhone/Services/PhoneHerMessages.swift` makes the notification picture once per launch and keeps it. Any change to her look must call `PhoneHerMessages.forgetFace()`, or notifications keep the old image until the next launch. The code only checks for an art pack, so it also needs to learn about an imported 3D model.

<!-- librarian {"since":"2026-12-22","evidence":["79e0347f:L3523 tool","79e0347f:L3535 agent"],"by":["claude-code"]} -->

## R-34600 built-in drawn artwork is deleted everywhere; her look comes only from an imported 3D model or approved art pac
The person's rule, relayed by the lead: "the built-in drawn artwork is deleted everywhere — widgets, Lock Screen, StandBy, Dynamic Island, Live Activities, notifications with her face included. Her look comes only from her imported 3D model or her approved art pack, else a neutral non-character placeholder." The worker one-look (claude/v15-one-look) owns the deletion and the single look-source function. Other workers route their surfaces through it once it lands and add no drawing or fallback art of their own.

<!-- librarian {"since":"2026-12-22","evidence":["79e0347f:L3509 tool","79e0347f:L3532 agent"],"by":["claude-code"]} -->

## F-art-34600 one-look is not in batch68 (7b971b613)
`git merge-base --is-ancestor origin/claude/v15-one-look 7b971b613` reported one-look-not-in, so the one-look deletion of built-in drawn art is not on the merged base. AmikaStill already routes through the one look source (HerLookSource, Shared/HerLook.swift; AmikaCore HerLook.swift).

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3586 tool","79e0347f:L3608 agent"],"by":["claude-code"]} -->

## F-merge-34604 Merging origin/claude/v15-batch68 (7b971b613) into the everywhere branch conflicts in ten files
Merging `origin/claude/v15-batch68` at 7b971b613 into the everywhere branch gave 'Automatic merge failed' with ten conflicts: AmikaCore/Tests/AmikaCoreTests/CrisisLateWatchTests.swift, AmikaPhone/Models/PhoneModel.swift, AmikaPhone/Pet/PhonePet.swift, AmikaPhone/Services/ModelDownloads.swift, AmikaPhone/Services/PhoneHerMessages.swift (add/add, both sides have the file), AmikaWatch/Services/HourlyScheduler.swift, AmikaWatch/ViewModels/WatchViewModel.swift, Shared/AliveBodyView.swift, docs/compile/REQUEST.md, and one more. Hunks were read with awk over the unmerged files before resolving.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3567 tool","79e0347f:L3581 tool","79e0347f:L3598 tool"],"by":["claude-code"]} -->

## F-phone-34601 Her fixed prefix is read ahead of the first message (batch68 7b971b613)
After the load-ahead, once her model is loaded and has read nothing, MindGovernor.prime reads her fixed prefix (BrainPersona.primeRequest) so their first message reads only its own words. Before this change the first read was 2,664 tokens and 39 s (Stability 51292323551); on candidate 2 it was 2,585 tokens and 35.7 s (Compile 51316919168). Rules each have a test that fails if the guard is removed.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3568 tool"],"by":["claude-code"]} -->

## F-ship-34600 Candidate 2 (claude/v15-batch67) is held; its screens run failed
Candidate 2 (`claude/v15-batch67` at 381f396be) is held (F-release-27800): its screens run 51317083583 (job 158556315892) failed. Most of that is the harness, but release-qa lists five app faults; the person is on build 51, which fails setup and the crisis line. Fix branch: `claude/v15-ship-fix` from batch68, brief docs/briefs/ship-fix.md; candidate 3 is cut from batch68 with the lead's fixes (D-27839).
Unsure (self-check): The note says release-qa lists five app faults, but the brief says release-qa lists five things that look like the app, and that each must be fixed or shown with evidence not to be the app. The transcript: "release-qa lists five things that look like the app" (L3690).

<!-- librarian {"since":"2026-12-23","updated":"2026-12-23","evidence":["79e0347f:L3690 tool"],"by":["claude-code"]} -->

## F-tools-34602 Decision ids D-27830 and D-27838 are not in context-librarian
`node .context-librarian/cli.mjs show D-27830 D-27838` returned 'no entry' for both. The commits of batch68 cite them, so read the commit message for the reason.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3655 tool"],"by":["claude-code"]} -->

## D-34619 Her message notification carries no picture without imported art
Decision: PhoneMessageFace draws her face from HerLookSource on `.notification`. With no imported art there is no picture, as PhoneHerPicture already does for reminders; her name and line still show.
Why: the lead settled it for reminders: with nothing imported a notification carries no picture, because a glow would say nothing there.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4012 agent","79e0347f:L4013 agent","79e0347f:L4018 tool"],"by":["claude-code"]} -->

## D-34620 A flagged Quick Idea or errand is care for the wrist
Decision: a flagged idea or errand shows the one crisis card on the Watch, and the test aFlaggedIdeaOrErrandIsCareForTheWrist pins it.
Why: merge commit ea50937fc: 'a flagged idea or errand is care for the wrist'.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4026 tool","79e0347f:L4035 agent"],"by":["claude-code"]} -->

## D-34621 A dimmed Watch in a care episode keeps her face with care true
Decision: SurfaceAlwaysOn.show(on: true, entry:) returns `.face(.idle, next: nil, care: true)` during a care episode; the test inACareEpisodeTheWatchRaisesNothing now expects that.
Why: not stated. The test expected care false and failed at L3938 with 'recorded an issue'; the expectation was changed to match.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3938 tool","79e0347f:L3954 agent"],"by":["claude-code"]} -->

## F-ci-34608 A bash 'Terminated' line can corrupt a screenshot's base64 in the CI log
In job 158556315892's log, line 546 held `.github/scripts/storm_shots.sh: line 75: 91886 Terminated: 15 python3 .github/scripts/storm_hangs.py watch ...` inside the base64 of pack/iphone-widget.png, so the image showed a grey band. Bash prints it when took() kills the background hangs watcher while the pictures are printed. Removing that one line and decoding again gave a clean picture. Fix not yet applied: keep only base64 lines between SCREENSHOT-BEGIN and SCREENSHOT-END in screens_from_log.py, or `wait` or disown the hangs watcher after the kill in storm_shots.sh.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3968 agent","79e0347f:L3973 agent","79e0347f:L3975 tool","79e0347f:L3981 tool","79e0347f:L3988 agent"],"by":["claude-code"]} -->

## F-tools-34603 send_message from this session is refused: elevated_session_untrusted_device
`mcp__claude-code-remote__send_message` returned `non-retryable (elevated_session_untrusted_device)`: a session that has or had an owner's computer attached cannot message other sessions. Nothing was sent, and the owner must send it from a trusted device. Report such findings in the final reply instead of retrying.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L3989 agent","79e0347f:L3993 tool","79e0347f:L4001 agent"],"by":["claude-code"]} -->

## D-34622 lint_one_look reads Shared/SurfaceViews.swift and Shared/HerActivity.swift under the extensions' rule 7
Decision: `.github/scripts/lint_one_look.py` checks the two Shared files the widget extensions and Live Activity draw (`Shared/SurfaceViews.swift`, `Shared/HerActivity.swift`) under rule 7 (extension rules), with new tests in `.github/scripts/test_lint_one_look.py`.
Why: after the merge the lint reported 12 problems, though those two files draw her only through `AmikaStill`.
Rejected: not stated.
The lead must check this change: it touches a shared guard.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4187 tool","79e0347f:L4193 agent","79e0347f:L4201 agent"],"by":["claude-code"]} -->

## F-ci-34609 lint_section_headers fails on a grey Settings section header; use palette text or AmikaListHeader
`.github/scripts/lint_section_headers.py` fails on an iPhone List or Form section header that draws the system grey. The everywhere gate on ea50937fc reported `AmikaPhone/Views/EverywhereViews.swift:25: a section header in the system grey` and `lint_section_headers: 1 problem(s)`. Fix that worked: `.foregroundStyle(.amikaText)` on the header (or Section(amika: ...) (unverified) / `AmikaListHeader`).

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4142 tool","79e0347f:L4153 tool","79e0347f:L4187 tool"],"by":["claude-code"]} -->

## F-tests-34605 KeptPackTests pins the look code in PhoneHerActivity.swift now, not PhonePet.swift
`AmikaCore/Tests/AmikaCoreTests/KeptPackTests.swift` checked for her look in `AmikaPhone/Pet/PhonePet.swift`; after the everywhere step 3 move that code is in `AmikaPhone/Services/PhoneHerActivity.swift`, so the test failed. Fixed in c59432486 to read the new file, including that it never reads the disk.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4153 tool","79e0347f:L4193 agent","79e0347f:L4201 agent"],"by":["claude-code"]} -->

## F-tools-34604 The bash trailer '[exited with code 0]' does not show a gate's exit code; read the GATE_EXIT line
Running `check_all.sh` through a background wrapper printed `[exited with code 0]` while the log's line read `GATE_EXIT=1`. The worker trusted the trailer, then found the failure in the log (`2 failed, 1129 passed, 1 skipped in 333.27s`). Read `GATE_EXIT=` from the log file before saying a gate passed.

<!-- librarian {"since":"2026-12-23","evidence":["79e0347f:L4132 tool","79e0347f:L4136 agent"],"by":["claude-code"]} -->
