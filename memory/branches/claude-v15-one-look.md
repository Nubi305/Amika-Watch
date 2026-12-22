---
title: Notes from branch claude/v15-one-look
type: branch-notes
branch: claude/v15-one-look
---
# Notes from branch `claude/v15-one-look`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## F-tools-49200 is not in the notes CLI on claude/v15-one-look
On branch claude/v15-one-look, `node .context-librarian/cli.mjs show R-27806` returned `no entry R-27806`. The entry is in origin/claude/v15-batch52 at memory/branches/claude-v15-batch52.md (line 274); read it with git show on that branch.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L37 tool","b5c1150d:L51 tool","b5c1150d:L61 agent"],"by":["claude-code"]} -->

## R-49200 delete the built-in drawn artwork; only her approved art shows
Delete the built-in drawn artwork: only her approved art (or her 3D model) ever shows, never a fallback drawing. Replaces R-015's 'drawn vector for now' (the user, 2026-12-22).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L51 tool"],"by":["claude-code"]} -->

## D-49200 One look for every surface: her approved art only, no drawn fallback
Decision: AmikaCore's HerLook.swift picks her look in one place for every surface: her imported 3D model, else her imported art pack, else a neutral glow placeholder that is not a character. Shared/HerLook.swift's HerLookSource is the apps' one caller, and no view decides for itself. The built-in drawn artwork is removed.
Why: the user, 2026-12-22: only her approved art (or her 3D model) ever shows, never a fallback drawing (rule R-49200).
Rejected: not stated.
Not measured: nothing compiled or run yet.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L364 agent","b5c1150d:L397 agent","b5c1150d:L416 tool"],"by":["claude-code"]} -->

## F-tools-49201 Bash output over about 39 KB is saved to a file, not shown inline
Bash tool output over about 30 KB is saved to a file, not shown inline. Tried: `cat` and `sed` of large Swift files and grep output (L285, L286, L351, L355) returned "Output too large (50.7KB). Full output saved to: /root/.claude/projects/-home-user-Amika-Watch/b5c1150d-bf8b-5078-b01b-c8fa0f662473/tool-results/bv1ple55n.txt" with only the start and end shown. Outputs of 39.3KB, 43.8KB, 52.5KB were saved the same way; in session b5c1150d outputs of 31.1KB (L2107), 36.3KB (L2159) and 30.1KB (L2166) were saved too. Worked: grep or sed on the saved file path (L365 grep on bdovzowpp.txt; L2178 tail -n +60 and head on the saved file). Keep each Bash read small enough to show inline, well under 30 KB.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["b5c1150d:L285 tool","b5c1150d:L286 tool","b5c1150d:L351 tool","b5c1150d:L355 tool","b5c1150d:L365 agent","b5c1150d:L2107 tool","b5c1150d:L2159 tool","b5c1150d:L2166 tool","b5c1150d:L2178 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## D-49201 Bring her look in button on Home while nothing of hers is imported
Decision: Home shows a 'Bring her look in' control over the placeholder while nothing of hers is imported. One tap goes to Import Her Art or Import Her 3D Model, the same imports as in Settings (ArtPackSync, Her3DModel). It says why when a file is refused, and goes when her look is in.
Why: docs/briefs/one-look.md step 1, as the code comment in AmikaPhone/Pet/BringHerLookIn.swift states it. Rejected: none stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L523 agent"],"by":["claude-code"]} -->

## D-49202 UI tests use a made-up look pack through -AmikaUITestLookPack
Decision: UI tests get her look from a made-up pack in Shared/HerLookTestPack.swift, chosen by the launch option -AmikaUITestLookPack (bust, body, none). The body mode is a jointed body of blocks so her rig moves.
Why: not stated explicitly in the transcript; the drawn face is being removed (rule R-49200) and her real art stays out of git (D-009).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L523 agent","b5c1150d:L591 agent","b5c1150d:L600 agent"],"by":["claude-code"]} -->

## D-49203 One-look step 1: drawn body code deleted; AmikaFace renamed AmikaAvatar; her look comes only from HerLookSource
Decision: Her drawn fallback code is deleted from AmikaCore (BodyFigure.swift, DrawnMouth.swift, the drawn parts of Pet.swift, VectorScene.swift and AliveBody.swift). Shared/AmikaFace.swift is renamed Shared/AmikaAvatar.swift, and her look comes only from HerLookSource (Shared/HerLook.swift).
Why: R-49200 (delete the built-in drawn artwork; only her approved art shows) and D-49200 (one look for every surface).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L745 tool","b5c1150d:L776 agent","b5c1150d:L812 agent"],"by":["claude-code"]} -->

## D-49204 lint_one_look.py guard runs in check_all.sh and ci.yml
Decision: `.github/scripts/lint_one_look.py` fails when any app, widget, Watch or Mac target shows Amika from anything but HerLookSource. It runs in `.github/scripts/check_all.sh` and in `.github/workflows/ci.yml` after lint_int32_literals.
Why: the user's words, as quoted in the script's docstring: "delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L821 agent","b5c1150d:L829 agent","b5c1150d:L840 agent"],"by":["claude-code"]} -->

## F-build-49200 Full AmikaCore swift test on this Linux PC takes about 380 to 410 s
`swift test --package-path AmikaCore` on the one-look tree ran 4706 tests in 812 suites and printed `Test run with 4706 tests in 812 suites failed after 408.735 seconds with 3 issues (including 1 known issue)`. Run it in the background and read the output file; a foreground run hits the Bash limit.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L963 tool","b5c1150d:L985 agent"],"by":["claude-code"]} -->

## F-ci-49200 Quick gate pip-audit fails on pillow 13.0.0 (CVE-2026-137940)
The quick gate's pip-audit step printed `Found 1 known vulnerability in 1 package` for pillow 13.0.0, ID CVE-2026-137940, and the gate printed `FAILED: pip-audit`. The lead's commit 8d784bf42 (`pip-audit RT-12 fix`, one script reads the ignore list for gate and CI) was merged into tmp-step2 at 4c8b0a097; whether it clears the step has not been re-run.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L932 tool","b5c1150d:L1000 tool","b5c1150d:L1010 tool"],"by":["claude-code"]} -->

## F-tests-49200 DeleteAll knownStoringCalls must list every storing call in the apps
Full `swift test --package-path AmikaCore` failed `everyStoringCallInTheAppsIsAListedStore` on `AmikaPhone/Services/PhoneHerPicture.swift .write(to:` (Expectation failed: found.subtracting(known) == []). The file's write was missing from DeleteAll.knownStoringCalls; fixed in commit 38e16a133 (not yet re-run on the full tree).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L963 tool","b5c1150d:L970 agent","b5c1150d:L972 tool","b5c1150d:L977 tool","b5c1150d:L984 agent"],"by":["claude-code"]} -->

## D-49205 One-look steps are gated and pushed one at a time, with one Compile per push
Decision: Each one-look step is merged with the lead's latest first, gated on that merged tree, and pushed with its own Compile. Step 1 (`1048b7949`) was pushed alone as `55d67202d` with Compile `50960243483`. Steps 2-4 (`440801c06`, `761804968`, `8831b536e`) stay local until their Swift, art and script checks pass.
Why: R-003 says "Every change gets tests, and they pass before you push." Also the lead's rule: one Compile when at most one is running.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1063 agent","b5c1150d:L1086 agent","b5c1150d:L1123 agent","b5c1150d:L1124 agent","b5c1150d:L1170 agent","b5c1150d:L1171 tool","b5c1150d:L1179 agent","b5c1150d:L1194 agent"],"by":["claude-code"]} -->

## F-ci-49201 Quick gate pip-audit passes again after the RT-12 fix
The quick gate's pip-audit failure (pillow CVE) is gone after lead merge `5ffe331cd` brought in `8d784bf42` (RT-12: one script reads the ignore list for the gate and CI; a test runs it). On the step 1 tree the quick part exited 0 (`quick 0`, 'ALL PASSED').

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1051 agent","b5c1150d:L1106 tool","b5c1150d:L1114 tool"],"by":["claude-code"]} -->

## D-49206 Tests answer iOS's notification alert instead of changing the app
Decision: the one-look UI tests dismiss iOS's own notification permission alert in a shared helper (AmikaPhoneUITests/SystemAlert.swift), not by changing Home or the app.
Why: the alert is iOS's system dialog that the hourly's first-run ask produces on a fresh simulator, and it covered her face in every screenshot of Compile 50960243483.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1277 agent","b5c1150d:L1293 agent","b5c1150d:L1298 agent"],"by":["claude-code"]} -->

## D-49207 One-look step 4 pictures on one labelled sheet per look
Decision: every surface's picture for a look goes on one labelled sheet, not one image per surface.
Why: the Compile log keeps at most 30 pictures, and step 4 would have printed 33 ("Step 4 would print 33 pictures and the Compile log keeps at most 30").

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1312 agent","b5c1150d:L1313 agent"],"by":["claude-code"]} -->

## F-ci-49202 A fresh iOS simulator's notification alert covers Home and fails the alive-blink check
Compile 50960243483 (one-look step 1, on 55d67202d): AliveBlinkUITests testSheBlinksAndOnlyHerEyesMove failed at AliveBlinkCheck.swift:108 with 'pixels changed outside the eye region'. The cause was iOS's own notification permission alert in front of Home, which the hourly's first-run ask produces on a fresh simulator; it covered her in every screenshot. 13 of 15 probe tests passed. Fix: AmikaPhoneUITests/SystemAlert.swift answers the alert (waitForNonExistence, timeout 600) and tests call SystemAlert.answer() after app.launch(). Build: DynamicTypeUITests already handles the same alert via addUIInterruptionMonitor.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1237 agent","b5c1150d:L1241 tool","b5c1150d:L1263 tool","b5c1150d:L1273 tool","b5c1150d:L1277 agent","b5c1150d:L1293 agent","b5c1150d:L1298 agent"],"by":["claude-code"]} -->

## D-49208 One-look step 4: guard tests prove they bite via strict expected failures and a faint probe flag
Decision: the blink and body-audit UI tests dismiss iOS's notification alert first and use only the made-up pack. Two new tests show each guard fails when it should: the blink check fails when her head moves (-AmikaAliveHeadTest) or nothing blinks (-AmikaAliveBlinkTest), and the audit fails on a faint probe (-AmikaBodyFrameProbeFaint). No assertion is loosened.
Why: the lead asked for the two tests to prove the guards bite. Compile 50960243483 failed both tests because the notification alert covered Home in every screenshot.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1352 agent","b5c1150d:L1370 agent","b5c1150d:L1374 tool","b5c1150d:L1378 agent"],"by":["claude-code"]} -->

## F-git-49200 Signing unpushed commits: commit-tree -S works; %G? verification needs allowedSignersFile
Unpushed commits can be recreated signed with git commit-tree -S (unverified) using the same tree and parent (git -c user.email=... -c user.name=... commit-tree -S (unverified)). git log --format='%h %G?' (unverified) then prints `N` for unsigned commits and the verify check fails with `error: gpg.ssh.allowedSignersFile needs to be configured and exist for ssh signature verification`. Already-pushed commits were left unsigned, because rewriting pushed history is ruled out (R-004).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1329 agent","b5c1150d:L1331 tool","b5c1150d:L1335 tool","b5c1150d:L1337 agent"],"by":["claude-code"]} -->

## D-49209 One-look steps 2-4: drawn Amika deleted; Safe Mode Home shows her look too
Decision: the drawn Amika (BodyFigure, DrawnMouth, drawn face, and their tests) is deleted. Every surface gets her look from HerLookSource: her 3D model, else her art pack, else a soft glow, never a drawing. Safe Mode's Home is covered by a UI test as well. `lint_one_look` fails the gate if a drawn character comes back.
Why: the lead's message said release-qa found the drawing on the Safe Mode Home screen (Compile 50945166446), so Safe Mode had to show the same look.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1465 tool","b5c1150d:L1470 agent","b5c1150d:L1499 agent","b5c1150d:L1510 agent"],"by":["claude-code"]} -->

## F-tools-49202 A session restart stops a background check_all gate; its scratchpad logs can be lost
Tried: a background run of the quick and swift gate (check_all.sh quick plus swift test) was running when the session restarted. The restart stopped it, and the expected log `g_swift.log` in the scratchpad was gone (`tail: cannot open '/tmp/claude-0/s/567937970168/scratchpad/g_swift.log' for reading: No such file or directory`). The commits and the Bridge result survived. Worked: the agent checked what survived, then reran the two lost parts as a detached script that writes its results to disk.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1424 agent","b5c1150d:L1425 agent","b5c1150d:L1426 tool","b5c1150d:L1436 agent"],"by":["claude-code"]} -->

## D-49210 AmikaFace.swift removed in the batch65 merge
Decision: Shared/AmikaFace.swift is deleted in the batch65 merge resolution; its life-layer behaviour (care, wrist-down pause, Low Power, walking, mirroring) carries over onto the pack players and the glow.
Why: the drawn face is removed; her look comes only from her approved art (D-49203, R-49200).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1574 agent","b5c1150d:L1575 agent"],"by":["claude-code"]} -->

## F-merge-49200 batch65 merge conflicts: AmikaFace.swift modify/delete and seven content conflicts
Merging `claude/v15-batch65` (7704343e7) into the lead branch conflicts in AmikaCore/Sources/AmikaCore/Checkup/CheckupReport.swift, Checkup/CheckupRunner.swift, CHANGELOG.md, Shared/AliveAvatar.swift, Shared/AliveBodyView.swift, docs/compile/REQUEST.md, and a modify/delete on Shared/AmikaFace.swift (deleted in HEAD, modified in 7704343e7). Resolution: the agent removed Shared/AmikaFace.swift with git rm --cached and rm -f, keeping the life-layer behaviour in the pack players.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1540 tool","b5c1150d:L1574 agent","b5c1150d:L1575 agent"],"by":["claude-code"]} -->

## D-49211 TestFlight build without the extensions' App Group, with the app telling the person
Decision: testflight.yml has an `extension_app_group` input. When it is `off`, the App Group is removed from the widgets, watch face and share sheet entitlements, and the built app stamps `AmikaExtensionAppGroup` in its Info.plist. The app's checkup, Settings and the still's VoiceOver then say her art can't show on those surfaces and what fixes it. The fix is for the person to tick App Groups in the developer portal; signing is not touched.
Why: the lead's review (MUST 1) found the app did not know when its extensions lacked the App Group. The API key cannot tick App Groups in the portal (testflight.yml comment).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1860 tool","b5c1150d:L1823 tool","b5c1150d:L1897 tool"],"by":["claude-code"]} -->

## F-build-49201 Stale AmikaCore build after a merge that changes MindGovernor's init
Tried: `swift test` in AmikaCore after the batch65 merge. Error: `error: undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy9appActive5clockAcA0C6Engine_p_AA0C6PolicyVSb20FoundationEssentials4DateVyYbctcfC'` at link time, with `clang: error: linker command failed with exit code 1`.
Why: MindGovernor's init gained a parameter in the merge; the old object files still pointed at the previous signature.
Worked: a clean rebuild (`rm -rf .build` in AmikaCore, then `swift test`) passed.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1788 tool","b5c1150d:L1794 agent","b5c1150d:L1797 tool","b5c1150d:L1804 agent"],"by":["claude-code"]} -->

## F-tests-49201 Full Swift run: a MeaningSharesAThread test failed by timing under load
Full `swift test` in AmikaCore on the batch65 merge: `Test run with 4857 tests in 832 suites failed after 489.295 seconds with 2 issues (including 1 known issue)`. The failing test was `aTaskBesideAnEndlessFillRunsOnTheSameThread` (suite "Meaning vectors share a thread with the tasks beside them"), failing after 441.946 seconds with 1 issue. The known issue was `aCasualAskWithNoSubjectIsAKnownGap` (SpeaksFirstCheckInSpaceTests.swift:45:13).
What happened next: the focused run of the Meaning, Checkup, HomeWander, PackStates and HerLook tests passed (53 tests in 7 suites). Whether the full-run failure is load-only is not measured.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1870 tool","b5c1150d:L1882 agent","b5c1150d:L1893 agent"],"by":["claude-code"]} -->

## D-49212 A build missing the App Group says so; Safe Mode glow says her look is resting
Decision: a build whose widgets and Watch face lack the App Group says so in Settings and in her checkup, with what fixes it; the glow no longer tells VoiceOver that nothing was imported. The same glow in Safe Mode says her look is resting. Why: lead review-68 MUST 1 on the one-look branch (the app must know when its extensions lack the App Group).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2011 agent","b5c1150d:L2015 tool"],"by":["claude-code"]} -->

## F-ci-49203 One-look Compile 50973147304 on 6a48c7b92: apple red on two UI tests
Run 50973147304 on claude/v15-one-look @ 6a48c7b92: release-probe and core-mac green, apple failed. Failed tests: AmikaPhoneUITests.AliveBodyUITests.testTheAuditFailsWhenATextOnHerCannotBeRead (70.764 s) and AmikaPhoneUITests.OneLookUITests.testSafeModesHomeShowsThePackElseTheGlow (46.766 s). Safe Mode Home showed the glow even with a pack imported. Fix in progress on the worker branch; the lead's review-68 items extend it.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L1932 tool","b5c1150d:L1940 tool","b5c1150d:L1944 agent"],"by":["claude-code"]} -->

## F-lint-49200 lint_one_look.py flags CGImageDestinationAddImage as a picture
`.github/scripts/lint_one_look.py` matched `CGImageDestinationAddImage` as a picture other than a plain symbol (AmikaShare/ShareViewController.swift:98), and the share extension failed the lint. Fixed by excluding CG-prefixed names from the picture regex and allow-listing AmikaShare; lint then reports 0 problems and `python3 -m pytest -q .github/scripts/test_lint_one_look.py` passes 72 tests.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2412 tool","b5c1150d:L2415 agent","b5c1150d:L2421 tool"],"by":["claude-code"]} -->

## D-49213 Watch Safe Mode loads her still only once the app is in front
Decision: On the Watch, Safe Mode's still of her art pack is loaded only after the app has been in front in this run (WatchCrashShield.cameToFront, flag inFront). A crash before the front is not counted by the Watch's shield; a still that then crashes the app is set aside, and the next launch shows the glow.
Why: the Watch's running marker follows the scene, and WKApplication must not be touched from App.init, so a launch that never reaches the front cannot be marked. The agent's test comment wrongly said both apps call markLaunching first.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2584 agent","b5c1150d:L2585 agent","b5c1150d:L2586 agent","b5c1150d:L2609 agent","b5c1150d:L2610 tool"],"by":["claude-code"]} -->

## F-tools-49203 Bash tool moves commands past 120 s to background
Replaces F-tools-26804.

Bash tool moves commands to the background: a call with no timeout was moved to the background after 120 s, with the notice 'Command did not complete within its 120s timeout and was moved to the background (ID: bs42u1wy7)' and a note to read the output file rather than start a second copy (`swift test` in AmikaCore, L2581). A longer job (the full gate, about 25 min) started with run_in_background returned at once with 'Command running in background with ID: bzu7mrp4h' (L2624). A 600 s maximum is recorded in earlier sessions only for calls that set a longer timeout; not checked in this session. Read the output file with Read, or wait for the notice.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2581 tool","b5c1150d:L2621 agent","b5c1150d:L2624 tool"],"by":["claude-code"]} -->

## F-watch-49200 markLaunching is called only on the phone; the Watch's running marker follows the scene
markLaunching is called only in AmikaPhone/Services/PhoneCrashShield.swift:44 (phone, unless ActivePrewarm is set). The Watch sets its marker from WatchResilience.sceneChanged, via WatchCrashShield, and does not call WKApplication from App.init. A test comment saying 'both apps' call markLaunching first was wrong and was corrected.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2581 tool","b5c1150d:L2584 agent","b5c1150d:L2591 tool","b5c1150d:L2609 agent"],"by":["claude-code"]} -->

## D-49214 In AmikaPhoneUITests/AliveBodyUITests.swift the failures are collected in a Judged class instance,…
Decision: in AmikaPhoneUITests/AliveBodyUITests.swift the failures are collected in a `Judged` class instance, so the audit closure does not capture a local `var`. Why: the Swift 6 build error sending value of non-Sendable type ... risks causing data races (unverified) at line 52 (Compile 50998758663). Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2697 agent","b5c1150d:L2720 agent"],"by":["claude-code"]} -->

## F-ci-49204 Compile 50998758663 on claude/v15-one-look at 2ae6fb975: apple failed at build-for-testing with…
Compile 50998758663 on claude/v15-one-look at 2ae6fb975: apple failed at build-for-testing with `/Users/runner/work/Amika-Watch/Amika-Watch/AmikaPhoneUITests/AliveBodyUITests.swift:52:17: error: sending value of non-Sendable type '(XCUIAccessibilityAuditIssue) -> Bool' risks causing data races`. Cause: the performAccessibilityAudit handler captured a local `var` (failed). Fix tried: a `Judged` class (reference type) holding the failures. Not yet gated at the end of the transcript.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2680 tool","b5c1150d:L2684 tool","b5c1150d:L2697 agent","b5c1150d:L2720 agent"],"by":["claude-code"]} -->

## F-ci-49205 core-mac in Compile 50998758663 printed SWIFT-TEST-STALLED (no output for 150 s, 317 s into the…
core-mac in Compile 50998758663 printed SWIFT-TEST-STALLED (no output for 150 s, 317 s into the run) and stopped the run; the thread dump showed 2890 threads at MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing. Earlier passing runs on the same tests: 50973147304 SWIFT-TEST-BUILD done in 424 s; 50960637048 passed 4732 tests in 501 s. Whether the code or the runner caused the stall is not shown: not measured.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2699 agent","b5c1150d:L2709 agent","b5c1150d:L2711 tool"],"by":["claude-code"]} -->

## D-49215 A pack kept without the App Group moves into the group once
Decision: when a build has the App Group, an art pack kept in the app's own folder is copied to the group's folder once (copy, check, then switch; the old folder is never deleted before the new one is whole; newer version wins when both hold packs).
Why: the lead's review-68: a pack a build without the group kept would be out of sight once a build has it, so she would turn into the glow and ask to be imported again.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2889 agent","b5c1150d:L2898 agent","b5c1150d:L2843 tool"],"by":["claude-code"]} -->

## D-49216 A gate run is stopped when a new lead message adds a MUST
Decision: the gate run started at L2800 (bz8br37or) was stopped and restarted (bz9y8vsb9) after the lead's second message added a MUST (TestFlight folder move), so its result would be stale.
Why: the lead's message: 'That adds real work, including a MUST, so this gate's result would be stale.' Nothing is pushed until the gate exits 0 on the final tree (R-003).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2824 agent","b5c1150d:L2825 agent","b5c1150d:L2925 agent"],"by":["claude-code"]} -->

## F-ci-49206 TestFlight upload job log returns HTTP 404 through gh api
`gh api repos/nubi305/amika-watch/actions/jobs/157221541966/logs` returned `gh: HTTP 404` for the upload job of TestFlight run 50930523902 (2026-12-21). Other job logs worked earlier (F-tools-29). Whether the signed build uses the App Group is not shown: not measured. Read the gate and rehearsal jobs' logs instead, or check the run page.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2883 agent","b5c1150d:L2884 tool","b5c1150d:L2874 tool"],"by":["claude-code"]} -->

## F-git-49201 A merge fails while memory/.records.jsonl has uncommitted changes
`git merge --no-commit --no-ff FETCH_HEAD` aborted with `error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge.` Fix: commit the notes file first (`git add -A memory; git commit`), then merge. The merge then stopped with one conflict in docs/compile/REQUEST.md, resolved by hand.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2770 tool","b5c1150d:L2780 agent","b5c1150d:L2782 tool"],"by":["claude-code"]} -->

## F-ci-49207 Home pictures from a Compile job log: screens_from_log.py
Fetch a job log with gh api repos/nubi305/amika-watch/actions/jobs/<job id>/logs > <log> (unverified), then run python3 .github/scripts/screens_from_log.py <log> <outdir> (unverified). It writes one picture per screen, named like `pack_iphone-home.jpg` (her look pack on), `none_iphone-home.jpg` (no pack), and variants such as `pack-dark-large_iphone-home.jpg`. Open them with the Read tool to look at them before reporting.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2963 agent","b5c1150d:L2965 tool"],"by":["claude-code"]} -->

## F-ui-audit-49200 Home glow is clipped by its own frame: a hard-sided pink box and a square at lower left
`HomeGlow` (AmikaPhone/Views/HomeStageViews.swift:283, used at :135 and :173) is drawn in a frame narrower than its radius (0.62 of her height), so the gradient is still strong where the frame ends. In the Home picture from Compile job 157412675950 this shows as a hard-sided pink box and a square at the lower left. Not yet fixed. The lead's fix: give the glow its own frame, wide enough to fade to 0 at its edge, on both call sites, without moving the layout or catching touches; also look at Stage in Shared/AmikaComponents.swift:441; test that the gradient is 0 at the frame edge for the widths and heights Home uses.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L2951 tool","b5c1150d:L2990 agent"],"by":["claude-code"]} -->

## D-49217 One-look light and dark Home check uses the app's own launch hook
Decision: the Home light and dark check in AmikaPhoneUITests/OneLookUITests.swift uses the app's `-amikaTheme` / `-AmikaScheme` launch hook, not `XCUIDevice.shared.appearance`.
Why: the app already has its own launch hook for light and dark, so the test does not need to change the simulator's settings.
Rejected: XCUIDevice.shared.appearance.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3088 agent"],"by":["claude-code"]} -->

## F-ci-49208 Compile 51017316105 on claude/v15-one-look at 32e5f488a: apple failed on a missing argument in AliveMemoryWarningTests
Compile 51017316105 on claude/v15-one-look at 32e5f488a: apple failed at build-for-testing with `/Users/runner/work/Amika-Watch/Amika-Watch/AmikaPhoneTests/AliveMemoryWarningTests.swift:34:89: error: missing argument for parameter 'version' in call` and the same error at line 52:89. core-mac and release-probe were cancelled (cause not read). Fix: add `version: "1"` to both AliveImageCache.image(at:) (unverified) calls. The fix is uncommitted at the end of the transcript; the quick gate is running.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3171 tool","b5c1150d:L3176 agent","b5c1150d:L3185 agent"],"by":["claude-code"]} -->

## F-tools-49204 Linux type-check of AmikaPhoneUITests: what works and what gives false errors
`swiftc -typecheck` on the AmikaPhoneUITests files fails with `no such module 'ImageIO'`. A single-file `-emit-sil -o` fails with `cannot specify -o when generating multiple output files`. What worked: swiftc -emit-sil -wmo -o <out>.sil -swift-version 6 -module-name UIT -I AmikaCore/.build/debug/Modules -I <dir of XCTest.swiftmodule> <files> (unverified). Against a stub XCTest, XCUI members (`firstMatch`, `addUIInterruptionMonitor`, CGVector.zero (unverified), `elementType`) report errors that are stub gaps, not real errors. To separate them, compare with the old file at 2ae6fb975. Without ImageIO, `CGImageSourceCreateWithData` and `CFData` are not in scope, so the stand-in replaced the PNG reader (L3672). A stub extension addUIInterruptionMonitor(withDescription:handler:) (unverified) on XCTestCase cleared the last error (rc 0, L3685). This check does not replace macOS CI.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["b5c1150d:L3212 tool","b5c1150d:L3216 tool","b5c1150d:L3226 tool","b5c1150d:L3245 agent","b5c1150d:L3250 tool","b5c1150d:L3255 tool","b5c1150d:L3672 agent","b5c1150d:L3684 agent","b5c1150d:L3685 tool"],"by":["claude-code"]} -->

## F-ci-49209 Compile 51024203473 got no macOS runner; rerun-failed-jobs re-queued it
Compile 51024203473 on claude/v15-one-look at 212996204 (2026-12-22): release-probe, core-mac and apple all ended `completed cancelled` with no log lines. The apple job's annotation read `The job was not acquired by Runner of type hosted even after multiple attempts`, with `Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.` The run's conclusion was `failure`. No test ran. `gh api -X POST repos/nubi305/amika-watch/actions/runs/51024203473/rerun-failed-jobs` returned `{}` (rc 0) and the three jobs were re-queued as attempt 2. Same symptom as F-ci-2703.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3342 tool","b5c1150d:L3346 agent","b5c1150d:L3348 tool","b5c1150d:L3355 agent","b5c1150d:L3362 tool"],"by":["claude-code"]} -->

## D-49218 A stopped art-pack switch or Delete All is finished at the next launch
Decision: when her pack is switched or deleted and the app is killed part way, the next launch finishes the work through `ArtPackFiles.finishStopped()`, called at launch in AmikaPhone/AmikaPhoneApp.swift and AmikaMac/MacModel.swift. ArtPackFiles.deleteAll(stillWriting:) (unverified) is used where a write or move may still be running, so a Delete All during an import, download or move is finished at the next launch. The Watch keeps a `moving` flag for the same purpose.
Why: the lead's cross-session message: 'ArtPackStore.commit removes `current` before moving `next` in, so a kill between the two leaves no pack on any import: swap by rename, or have the next launch finish it.' The worker chose the next-launch finish.
Rejected: swap by rename (the lead offered it as the other option; not stated why not taken).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3374 tool","b5c1150d:L3413 agent","b5c1150d:L3418 tool","b5c1150d:L3428 agent"],"by":["claude-code"]} -->

## F-tests-49202 Art-pack move guards: each guard gets a test that fails without it
The lead asked that each of the three new checks in the art-pack move (the re-check of the group pack before the old one is deleted, the leftovers cleanup, and the delete-during-write guard) have its own test. After the change, 56 tests in 8 suites passed (`swift test --filter "ArtPack"`). The worker then began removing each guard in turn to confirm that a test fails without it (run ba0tpw1pe, not yet read). App-side code was only checked with `swiftc -frontend -parse`; a Mac build is needed.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3418 tool","b5c1150d:L3424 agent","b5c1150d:L3425 agent","b5c1150d:L3426 tool"],"by":["claude-code"]} -->

## D-49219 Watch pictures for one-look come from the art-proof workflow, run once on the final code
Decision: take the Watch pictures with the existing `art-proof` workflow (it runs the real Watch app with the made-up pack and without one), started once on the final code after the Compile ends.
Why: Compile only runs iPhone tests, so it cannot produce a Watch picture.
Rejected: reading Watch pictures from the Compile job.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3463 agent"],"by":["claude-code"]} -->

## F-ci-49210 Compile 51024203473 on claude/v15-one-look at 2129962: apple red on six tests after its first build
Run 51024203473 on claude/v15-one-look at 2129962 finished completed/failure. The apple job built the app and all tests for the first time (BUILD SUCCEEDED), then failed in its Probe step. Failing: OneLookSurfacesTests testAfterAPackIsReplacedNoProcessDrawsTheOldOne (XCTAssertLessThan: 0.0234375 not less than 0.001 for liveActivity 24.0; widget 44.0 and widget 110.0 still draw the pack before the new one); OneLookUITests testSafeModesHomeShowsOneStillOfHerPackAndSaysWhy (662 s, error at OneLookUITests.swift:44); OneLookUITests testHomeHasNoStraySquareAndHerLightHasNoHardSides (33.9 s); AliveBodyUITests testTheAuditFailsOnUnreadableWordsAndATooSmallButtonOnHer (43.0 s); HomeTouchUITests testALongPressBringsHerCloseAndHome (18.9 s); one more was cut from the log. core-mac: 'Test run with 4889 tests in 834 suites passed after 421.334 seconds with 1 known issue'. release-probe: success. Not measured: the Watch picture (needs art-proof).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3477 tool","b5c1150d:L3490 tool","b5c1150d:L3495 tool"],"by":["claude-code"]} -->

## D-49220 One-look test failures are fixed as test mistakes; the push waits for the gate
Decision: the six failures in Compile 51024203473 are fixed in the tests, not the app. Nothing is pushed until the full gate exits 0, then one commit with `[skip ci]` and one Compile.
Why: R-003 says tests pass before a push; the lead's message asked for an immediate push, and the agent kept the gate first.
Rejected: pushing now with the gate still running, as the lead's message asked.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3692 agent","b5c1150d:L3696 agent","b5c1150d:L3707 tool","b5c1150d:L3735 agent"],"by":["claude-code"]} -->

## D-49221 Stray-square check compares edges row by row and does not assert the pixel's place
Decision: the stray-square check covers the whole 16 pt margin, comparing the left edge with the right edge row by row, and prints the colour and place of the farthest pixel. It does not assert that this pixel lies inside the message field.
Why: the picture shows the farthest pixel is the keyboard's top edge, not a field edge, so the assertion would fail on a correct screen.
Rejected: the lead's suggested assertion that the farthest pixel lies inside the message field's frame.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3707 tool","b5c1150d:L3735 agent"],"by":["claude-code"]} -->

## F-tests-49203 A seeded Safe Mode launch covers Home with the crash report card
A launch seeded with RunLedger.seedDiedInFront(folder:build:streak:) (unverified) at streak 1 shows Safe Mode and also the 'closed unexpectedly' report card, which covers Home. A UI test that reads Home must answer the card first. Before the fix, `testSafeModesHomeShowsOneStillOfHerPackAndSaysWhy` failed after 662.420 seconds in Compile 51024203473 on 2129962, looking for her behind the card.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3586 tool","b5c1150d:L3622 tool","b5c1150d:L3671 agent"],"by":["claude-code"]} -->

## D-49222 One-look Watch picture held until Macs are free
Decision: the worker does not start the `art-proof` run (stage `art`) for the Watch picture now; it waits for the lead's merged batch67 code.
Why: the worker's words: "I'm holding it because Macs are scarce."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3807 agent"],"by":["claude-code"]} -->

## F-ci-49211 One-look: six test faults of Compile 51024203473 fixed at 818c3cbab, not yet run on a Mac
Commit 818c3cbab on `claude/v15-one-look` fixes the six apple test faults of Compile 51024203473 and makes a stopped art-pack switch or Delete All finish at the next launch. Full gate exit 0 on Linux (quick 0, swift 0, bridge 0, springcheck 0); it merges into `claude/v15-batch67` without conflicts. Not measured: the app code has only been parsed on Linux, not compiled, and the six fixes have not run on a simulator. Watch picture needs one `art-proof` run (stage `art`).

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3795 agent","b5c1150d:L3797 tool","b5c1150d:L3807 agent"],"by":["claude-code"]} -->

## D-49223 Her look's stamp is kept in memory (KeptPack), not read from pack.json on the main thread
Decision: the stamp of her kept art pack is held in memory in AmikaCore (KeptPack.swift). Whoever changes the pack sets it in the same step (ArtPackStore's changed: a commit, a finished switch, a delete). The pet publish path reads it and does not read pack.json on the main thread. Widgets and the Live Activity are renewed with each change.
Why: the lead's instruction: publishing 100 times must read the file 0 times, and a widget or Live Activity must not keep an old stamp after a change. Previously publishPet read pack.json on the main thread.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3872 tool","b5c1150d:L3924 agent","b5c1150d:L3933 agent"],"by":["claude-code"]} -->

## D-49224 importPack returns false after Delete All during an unpack; the kept defer deletes what it unpacked
Decision: in batch67's ArtPackSync.importPack, a Delete All during the unpack returns false before anything is announced or sent to the Watch. The defer then deletes what was unpacked.
Why: the lead's merge resolution (one conflict with first-run), which the worker confirmed as right.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3835 agent","b5c1150d:L3846 agent"],"by":["claude-code"]} -->

## D-49225 Her pack version is read from memory, not from disk, when her state is published
Decision: publishPet takes the installed art pack's version from `ArtPackFiles.kept` (new `KeptPack.swift`), which the store sets itself at a commit, a finished pack switch and a Delete All. It is read once at launch off the main thread, and again when the phone comes to the front if it was locked at launch.
Why: publishPet read and decoded pack.json on the main thread at every publish (commit message at L4075).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L4075 agent","b5c1150d:L4088 agent"],"by":["claude-code"]} -->

## D-49226 Pack-stamp fix pushed with [skip ci] and no Compile or full gate of its own
Decision: the worker pushed `82af2a7af` with [skip ci], ran only the focused tests and lints, and stopped until the lead writes.
Why: the lead's cross-session message: "The account is at 94% of its weekly limit (reset Dec 26 01:00 UTC): push the pack-stamp cache fix after its focused tests and the lints with [skip ci], without a full gate of your own (the joined gate covers it), then stop until I write."

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L4054 tool","b5c1150d:L4075 agent"],"by":["claude-code"]} -->

## F-tests-49204 Kept-pack guard tests were checked by mutation: each fix removed in turn must fail a test
Finding: a Python script (scratchpad `mut.py`) removed each fix line in turn (commit silent, switch silent, delete silent, overtaken read wins, unreadable = no pack, no read at Watch launch, folder change unheard) and ran the focused Swift tests. All 12 mutants failed at least one test; the clean tree passed 6 tests in 1 suite.
Command used: swift test --filter "KeptPack|ArtPack|LatestWins|HerLook|OneLook" (unverified) from AmikaCore/ with `export PATH=/opt/swift/usr/bin:$PATH` ran 91 tests in 15 suites in about 28 s, and 166 tests in 31 suites with the wider filter. The app-side wiring (AmikaPhone) is checked by reading the source, not by running it on Linux.

<!-- librarian {"since":"2026-12-22","evidence":["b5c1150d:L3975 tool","b5c1150d:L3987 agent","b5c1150d:L3988 agent","b5c1150d:L4028 tool","b5c1150d:L4066 tool"],"by":["claude-code"]} -->
