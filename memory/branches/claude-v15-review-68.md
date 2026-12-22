---
title: Notes from branch claude/v15-review-68
type: branch-notes
branch: claude/v15-review-68
---
# Notes from branch `claude/v15-review-68`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-52200 review-68 runs its gate in a separate worktree at the reviewed commit, not on the review branch
Decision: the gate runs in a detached worktree at the reviewed commit `6a48c7b92` (scratchpad/wt), with `amika-watch-bridge/.venv` symlinked from the main checkout, so the review branch `claude/v15-review-68` stays untouched.
Why: the brief says "Review only: change no code, commit nothing, push nothing."
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L32 agent","c7113a4b:L68 agent"],"by":["claude-code"]} -->

## F-ci-52200 A git worktree has no bridge venv; symlink it in before check_all.sh
git worktree add --detach <dir> <sha> (unverified) makes a checkout without `amika-watch-bridge/.venv`. Symlinking the main checkout's venv into the worktree (ln -s /home/user/Amika-Watch/amika-watch-bridge/.venv <wt>/amika-watch-bridge/.venv (unverified)) let the Python parts of the gate run (`venv ok`). `check_all.sh` must run in the background with a long timeout; it takes many minutes.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L68 agent","c7113a4b:L69 tool","c7113a4b:L73 agent"],"missed":["2026-12-22 known_failure"],"by":["claude-code"]} -->

## F-look-52200 At 6a48c7b92 the lint passes and the app icons are the only bundled pictures
`python3 .github/scripts/lint_one_look.py` prints `lint_one_look: 0 problem(s)` at 6a48c7b92. `AmikaPhone/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png` and the Watch one are byte-identical (`cmp` gave no output). The only other bundled pictures are the two made-up test models `tools/live3d/TestRig.vrm` and `TestHumanoid.vrm`, which project.yml excludes from Release. No SF symbol or emoji in shipping code reads as a face except `hand.raised.fill` (x2) and `heart.fill` (x1).

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L84 tool","c7113a4b:L89 agent","c7113a4b:L93 tool"],"by":["claude-code"]} -->

## F-look-52201 Under D-606 the checkup says pass for surfaces that show only the glow (review-68 early word, not run on a device)
Read from code at 6a48c7b92; the review is still running and this is not verified on a device. With the App Group off for the extensions only (D-606), widgets, Lock Screen, StandBy, Live Activity, Dynamic Island and Watch complications show the glow. `PhoneCheckup.swift:188` tests `ArtPackFiles.groupRoot != nil` in the app process, which still has its group, so the `noAppGroup` branch (line 194) never fires and those surfaces read pass. The complication check (line 198) judges only by the pack version the Watch reported, so it also reads pass. `docs/KNOWN_ISSUES.md` claims the checkup names each such surface. `Shared/HerLook.swift:227` says "not imported yet" on those surfaces though the pack is imported. Test `CheckupTests.swift:122` covers only a look the probe is handed. Suggested fix: the app learns the extensions' state (testflight.yml stamps an Info.plist key), the checkup and Settings say plainly why, and a test covers app-has-group and extension-lacks-group.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L177 agent"],"by":["claude-code"]} -->

## F-tools-52200 A git merge-base or git log on another branch's commit exits 128 until that branch is fetched
The first Bash command of the review (git merge-base 6a48c7b92 5ffe331cd; git log --oneline 5ffe331cd..6a48c7b92; ... (unverified)) ended with `Exit code 128` with no message, because the reviewed branch was not fetched into the clone. After `git fetch origin claude/v15-batch52 claude/v15-one-look claude/v15-batch65 claude/epic-brown-wgr4lg` (L59) the commits were present. Fetch the branch first.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L44 tool","c7113a4b:L59 agent"],"by":["claude-code"]} -->

## R-52200 Delete the built-in drawn Amika; her approved art is the only look
The user, 2026-12-22, as quoted in the one-look brief: "delete that drawing artwork that we have because you keep giving me the wrong one every time you do an update or some type of new ability you add the wrong artwork." No surface draws a character of our own: Home, the floating window, Watch, widgets, Live Activity, notifications and Mac all show what `HerLookSource.now(on:)` picks (her imported 3D model, else her imported art pack, else a soft glow that is no character). Her private art never enters git (D-009); tests use the made-up test pack only.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L44 tool"],"by":["claude-code"]} -->

## F-look-52202 lint_one_look.py lets most made-up drawn characters through
Tried: 14 made-up offenders (a drawn character in a scratch checkout of claude/v15-one-look at 6a48c7b92) run through `python3 .github/scripts/lint_one_look.py`. Review-68 reported: 'I added 14 made-up offenders in a scratch checkout; 3 were caught.' Passed without a message: a widget view that takes a timeline entry and draws Circles, SF Symbol faces, emoji text, `Path` via `.init`, a `typealias Path`, CGPath ellipse with CALayer, RealityKit implicit mesh, base64 image in code, and state passed as String or Bool. Still needed: close these gaps in the lint and add a test for each one.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L192 tool","c7113a4b:L206 agent","c7113a4b:L318 agent"],"by":["claude-code"]} -->

## F-look-52203 Each one-look lint rule fails its own test when switched off
Checked in the scratch checkout by switching each rule off in turn (`mut.py`): the matching test in `.github/scripts/test_lint_one_look.py` failed in all six cases (deleted names, pieces, drawing primitives, test pack outside DEBUG, eyes and mouth, state view, pictures). Removing the lint line from `.github/scripts/check_all.sh` fails `test_check_all_and_ci_run_it` and `test_every_lint_and_check_ci_runs_is_in_check_all`. Not covered by that check: the blink and audit expected-failure tests and the pixel checks in `OneLookSurfacesTests`, which need a Mac.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L258 tool","c7113a4b:L318 agent"],"by":["claude-code"]} -->

## F-look-52204 Safe Mode sets the imported art pack aside, and the one-look test expects the opposite
`AmikaCore/Sources/AmikaCore/CrashShieldRuns.swift:251` `heldBack` = [.mind, .voice, .look3D, .artPack]. Shared/ArtPackDisplay.swift:285 (unverified) (`guard shield.allows() else { return (nil, nil) }`) then returns nothing, so Home shows the glow. VoiceOver says 'Her look is not imported yet' (Shared/HerLook.swift:201 (unverified)), which is false. The banner at `CrashShieldRuns.swift:259` names her mind, voice and 3D look only. AmikaPhoneUITests/OneLookUITests.swift:54-60 (unverified) expects the pack to show in Safe Mode. Not yet confirmed by a run: Compile 50973147304 on 6a48c7b92.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L221 agent","c7113a4b:L228 tool","c7113a4b:L232 agent","c7113a4b:L236 tool","c7113a4b:L238 agent","c7113a4b:L311 agent","c7113a4b:L315 tool","c7113a4b:L318 agent"],"by":["claude-code"]} -->

## F-look-52205 A replaced art pack can still show old pictures in a live widget or complication
Every pack version is written to the same folder (AmikaCore/Sources/AmikaCore/ArtPack.swift:189-192 (unverified), `current/<target>`). `AliveImageCache` keys by path and size share only (Shared/ArtPackDisplay.swift:178 (unverified)). The cache is cleared only by the app's library reload (`:276`) or a memory warning (`:242`), and an extension never calls either. `HerLook.swift:68-71` re-reads the manifest for this reason, but the pictures still come from the cache. Check: in OneLookSurfacesTests, install `bust`, draw `AmikaStill(surface: .widget)`, install a pack in another colour without `AliveArtLibrary.shared.reload()`, and draw again. The existing tests always reload, which hides this.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L290 agent","c7113a4b:L295 agent","c7113a4b:L302 agent","c7113a4b:L303 tool","c7113a4b:L318 agent"],"by":["claude-code"]} -->

## F-merge-52200 Trial merge of origin/claude/v15-batch65 into one-look conflicts; AmikaFace.swift needs a delete
Tried: `git merge --no-commit --no-ff origin/claude/v15-batch65` in the scratch checkout at 6a48c7b92. Conflicts: CHANGELOG.md, Shared/AliveAvatar.swift, Shared/AliveBodyView.swift, docs/compile/REQUEST.md; modify/delete on Shared/AmikaFace.swift (deleted in HEAD by one-look, modified in batch65, which left batch65's copy in the tree). The lint on that tree reported 44 problems. Aborted with `git merge --abort`. Worked: nothing merged; the merge must delete AmikaFace.swift and drop or move what watch-alive added there.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L306 agent","c7113a4b:L308 tool","c7113a4b:L318 agent"],"by":["claude-code"]} -->

## F-tools-52201 Read of a large saved tool output fails over 25,000 tokens
Reading a saved tool-output file in one go failed with 'File content (30802 tokens) exceeds maximum allowed tokens (25000)'. Reading with offset 22 and limit 560 worked. The error suggests a limit of 835 or less for that range.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L371 tool","c7113a4b:L373 agent"],"by":["claude-code"]} -->

## F-tools-52202 git cat-file -t takes one object per call
`git cat-file -t 2ae6fb975 726c051fc f5eca981d 2bd5c74ad f802c1caf` failed with 'fatal: too many arguments'. Run git cat-file once per object.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L346 tool"],"by":["claude-code"]} -->

## D-52201 review-68 verdict on claude/v15-one-look at 2ae6fb975: NOT YET
Decision: NOT YET. Nothing merged or pushed. The three earlier MUSTs (extensions without the App Group, Safe Mode still, replaced pack) read as fixed and the Linux full gate passed (exit 0), but the Apple-side fixes never ran because the iPhone test target does not build (M1) and core-mac stalled (M2). Re-check only after one green Compile with OneLookSurfacesTests and both OneLookUITests in the passed list.
Why: Compile 50998758663 red on apple (AliveBodyUITests.swift:52) and core-mac (SWIFT-TEST-STALLED); Apple-only fixes were only read, not measured.
Rejected: passing on the basis of the Linux gate alone.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L641 tool","c7113a4b:L664 tool","c7113a4b:L687 tool","c7113a4b:L697 agent"],"by":["claude-code"]} -->

## F-ci-52201 Compile 50998758663 on claude/v15-one-look at 2ae6fb975 is red on apple and core-mac
apple: `AmikaPhoneUITests/AliveBodyUITests.swift:52:17: error: sending value of non-Sendable type '(XCUIAccessibilityAuditIssue) -> Bool' risks causing data races` (the audit closure appends to a local `var failed`); the target does not build, so no iPhone unit or UI test ran. core-mac: `SWIFT-TEST-STALLED no output for 150 s, 317 s into the run`, the sample showing `MotionSpecTests.sheReactsWithinAQuarterSecondOfThePersonFinishing(seed:)` computing; the same suite passes on Linux. release-probe was green. Read a failed step with `python3 .github/scripts/ci_summary.py --run 50998758663`.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L641 tool","c7113a4b:L664 tool","c7113a4b:L646 agent"],"by":["claude-code"]} -->

## F-look-52206 lint_one_look.py guard tests: two guards turned off fail no test; apps are not covered by planted offenders
Turning off each guard in .github/scripts/lint_one_look.py: 14 of 16 fail a test (file allow-list, picture hash, magic bytes, picture-as-text, extension symbol/emoji/face/Image/shapes/Shared views checks, extension files not found, packages not read). Switching off `types_without_her` or removing the `restingStill` piece fails no test. Planted offenders in the widget and complication extensions are caught (Ellipse, a `ce.smiling` symbol, `figure.stand`, `(=^.^=)`, Circle). Planted offenders in the apps (AmikaPhone/Views and similar) passed the lint.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L546 tool","c7113a4b:L551 agent","c7113a4b:L554 tool","c7113a4b:L568 agent","c7113a4b:L616 tool"],"by":["claude-code"]} -->

## F-merge-52201 Trial merges of one-look's sibling branches into 2ae6fb975 conflict and add lint problems
f5eca981d (crash shield): conflicts only in docs/compile/REQUEST.md; AmikaCore tests (Checkup, CrashShield, HerLook, FreezeLog, NativeCrash, PetTests, DeleteAll) 216 passed; scripts pytest 909 passed. 2bd5c74ad: conflicts in AmikaCore Checkup files, AmikaPhone/Float/FloatRenderer.swift, docs; lint_one_look reports 9 problems. f802c1caf: conflicts in AmikaPhone/Pet/PhonePet.swift, AmikaWatch/Services/HourlyScheduler.swift, Shared/AliveBodyView.swift; lint reports 13 problems. Both keep AmikaFace.swift deleted on the merge.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L472 tool","c7113a4b:L479 tool","c7113a4b:L506 agent","c7113a4b:L591 tool","c7113a4b:L609 tool"],"by":["claude-code"]} -->

## F-tests-52200 Full check_all.sh gate on 2ae6fb975 exits 0 (Linux)
Gate exit 0 on 2ae6fb975: Bridge pytest 4412 passed, 24 skipped; AmikaCore swift test 4865 tests in 832 suites passed with 1 known issue; lint_one_look 0 problems; check_guards 18 guards, no problems; live3d springcheck passed. Linux only; no iPhone or Watch test ran on this commit.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L687 tool","c7113a4b:L609 tool"],"by":["claude-code"]} -->

## F-tools-52203 Running scripts pytest with system python fails: httpx missing; use the bridge venv
In a git worktree, python3 -m pytest .github/scripts (unverified) fails collecting .github/scripts/test_watch_reply.py with `ModuleNotFoundError: No module named 'httpx'`. Fix: symlink the bridge venv in (`ln -sfn /home/user/Amika-Watch/amika-watch-bridge/.venv amika-watch-bridge/.venv`), then `amika-watch-bridge/.venv/bin/python -m pytest -q .github/scripts -p no:cacheprovider` (909 passed, 1 skipped, about 5 min).

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L591 tool","c7113a4b:L599 tool","c7113a4b:L604 agent","c7113a4b:L609 tool"],"by":["claude-code"]} -->

## F-ci-52202 Compile 51017316105 on one-look 32e5f488a fails in apple: the iPhone test target does not build
Run 51017316105 on `claude/v15-one-look` at 32e5f488a: apple failed at 'AmikaPhone with its unit and UI tests (build-for-testing, iOS Simulator)' with `AmikaPhoneTests/AliveMemoryWarningTests.swift:34:89: error: missing argument for parameter 'version' in call` and the same error at line 52. Both call `AliveImageCache.image(at:)`, which has taken `version:` since 2ae6fb975. core-mac and release-probe were cancelled, so no Apple test ran on this commit.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L812 agent","c7113a4b:L814 tool","c7113a4b:L820 tool","c7113a4b:L787 tool","c7113a4b:L800 tool"],"by":["claude-code"]} -->

## F-look-52207 One-look lint guards: the two untested guards now fail their tests when switched off
On one-look 32e5f488a, `.github/scripts/lint_one_look.py` with `types_without_her` not called fails `test_the_whole_run_asks_every_extension_view_for_her_still`, and with the `restingStill` piece removed from its table it fails `test_the_whole_run_keeps_safe_modes_still_behind_the_packs_guard` (`.github/scripts/test_lint_one_look.py`). Run with pytest -q -p no:cacheprovider.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L793 tool"],"by":["claude-code"]} -->

## F-review-52200 Review-68 verdict on one-look 32e5f488a on lead f5eca981d: NOT YET
Blocked by the apple build error (AliveMemoryWarningTests lines 34 and 52). Read, not measured: the pack move (ArtPackMove, ArtPackSync, ArtPackReceiver, ArtPackDisplay) reads safe for lost-copy cases; Home's stray square is covered by the page colour and the glow has its own square; `Stage` glow radius changed from height * 0.62 to height / 2 in a shared view, which touches the Watch too. Not measured: everything Apple-side, including the light and dark pictures, and whether iOS still starts the floating window from a covered layer.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L834 agent","c7113a4b:L825 agent","c7113a4b:L759 agent"],"by":["claude-code"]} -->

## F-tests-52201 ArtPackMove: five guards can be removed with no test failing
Mutation check of `AmikaCore/Sources/AmikaCore/ArtPackMove.swift` on one-look 32e5f488a (run in a scratch worktree, removed afterwards; Swift via /opt/swift/usr/bin). Turned off with no failing test: the re-check of the group's copy before the app's copy is deleted after a move; the isIntact check before leftovers without pack.json are deleted; discardStaging after a failed copy (output 'SURVIVES failed copy leaves staging'); the same-folder refusal ('SURVIVES same folder not refused'); the same-version rule. Caught: older app copy dropped though the group's is not intact; a whole pack not beating a damaged one; app copy never deleted after the move; app pack with no group pack losing; older app pack winning.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L800 tool","c7113a4b:L814 tool","c7113a4b:L824 agent"],"by":["claude-code"]} -->

## F-ci-52203 Compile 51024203473 on one-look 2129962: apple red at Probe with six failed tests
Compile 51024203473 on claude/v15-one-look at 2129962: apple failed at Probe (BUILD SUCCEEDED, 20 tests passed, six failed). OneLookSurfacesTests testAfterAPackIsReplacedNoProcessDrawsTheOldOne: widget 110 still draws the old pack (0.028 against a 0.001 bar); widget 44 0.024; liveActivity 56 0.028. OneLookUITests testHomesCornerIsThePageAtALargeTextSize: 237 > 12 (bust, dark, large text). OneLookUITests testSafeModesHomeShowsOneStillOfHerPackAndSaysWhy: safe-mode-bust pixels=180498 head=0.000. Also AliveBodyUITests testTheAuditFailsOnUnreadableWordsAndATooSmallButtonOnHer, HomeTouchUITests testALongPressBringsHerCloseAndHome, OneLookUITests testHomeHasNoStraySquareAndHerLightHasNoHardSides. Commit 818c3cbab says these are fixed; its apple result is not read.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L978 tool","c7113a4b:L984 tool","c7113a4b:L994 tool"],"by":["claude-code"]} -->

## F-ci-52204 Batch67 Compile 51049591556 on d104cdb40: AmikaCore test failures and a cancelled apple job
Shared Compile 51049591556 on claude/v15-batch67 at d104cdb40: apple cancelled; core-mac (others) failed at AmikaCore swift test with 5082 tests in 864 suites and 2 issues (1 known issue). Failures: LatestWinsTests.swift:170 `stillThinkingOnATypedTurnPublishesNothingAndThePublishIsOffMain` (the owed-reload order check: `writes[1]` lacked `if Self.petReload.take(job) {`); SpeaksFirstCheckInSpaceTests.swift:45 `aCasualAskWithNoSubjectIsAKnownGap` recorded a known issue. release-probe green. Fix c8b1be108 takes the owed reload first; 861a523c9 pushed with [skip ci]; neither is read on a Compile yet.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L947 tool","c7113a4b:L953 tool","c7113a4b:L961 agent","c7113a4b:L962 tool","c7113a4b:L968 tool"],"by":["claude-code"]} -->

## F-tests-52202 ArtPackMove stopped-switch guards survive mutation on one-look 818c3cbab
Mutation check (scratchpad mut5.py, 13 mutations, worktree at 818c3cbab, run with PATH=/opt/swift/usr/bin:$PATH): 11 mutations fail their named test. Two survive, meaning no test fails: `move does not finish a stopped switch` and `launch does not finish a stopped switch` (ArtPackMove). The baseline (unmutated) run passed.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L905 agent","c7113a4b:L924 tool","c7113a4b:L933 tool"],"by":["claude-code"]} -->

## F-tools-52204 screens_from_log.py takes a log file and an output directory
`python3 .github/scripts/screens_from_log.py` with no arguments fails with `IndexError: list index out of range`. With <log> <out dir> (unverified) (for example apple24.log and a shots folder) it wrote 8 screenshots and printed 8 screenshots -> <out dir> (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L992 agent","c7113a4b:L994 tool"],"by":["claude-code"]} -->

## D-52202 Review-68 round 4 verdict on one-look 818c3cbab as joined in batch67: NOT YET
Decision: NOT YET. Why: no Apple job ran any test on the joined branch (apple cancelled before any step in 51049591556 and 51053969353), so the six fixed one-look UI tests (`OneLookUITests`, the `AliveBodyUITests` bait test, `HomeTouchUITests.testALongPressBringsHerCloseAndHome`, `AliveMemoryWarningTests`, the 8 `OneLookSurfacesTests`) have never passed on a simulator. The replaced-pack and Safe Mode proofs exist only as those UI tests, so they are the MUST. No code MUST was found by reading or by the Linux tests. Rejected: a YES on the Linux and lint evidence alone, because the Linux tests cannot show the simulator behaviour. Also not checked: the new commit 82af2a7af (KeptPack pack stamp) got only a read, and its two OneLookSurfacesTests assertions have not run on a simulator.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L1128 agent","c7113a4b:L1104 tool","c7113a4b:L1116 tool"],"by":["claude-code"]} -->

## F-ci-52205 Batch67 full gate failed on the pin test on 39c4b4ae8 (300 s), but the focused run passes at 662e930bd
Full gate on claude/v15-batch67 at d104cdb40 exited 1 on `AmikaCore` `LatestWinsTests.swift:170` (`stillThinkingOnATypedTurnPublishesNothingAndThePublishIsOffMain`), and the lead's fix c8b1be108 was taken as closing it. The full gate on the joined tip 39c4b4ae8 (Merge claude/v15-forget-fix into batch67) failed the same test again: 'failed after 300.097 seconds with 1 issue', 5117 tests in 865 suites, 2 issues (1 known). At the later tip 662e930bd the focused run `swift test --filter "LatestWins|ArtPack|DeleteAll|OneLook|HerLook"` passed 154 tests in 45 suites, but no full gate has run on 662e930bd. Treat the pin as not yet closed by a full gate; the 300 s failure looks like a timeout, not a logic failure (not confirmed).

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L1042 tool","c7113a4b:L1065 tool","c7113a4b:L1073 tool","c7113a4b:L1088 tool","c7113a4b:L1128 agent"],"by":["claude-code"]} -->

## F-look-52208 The one-look stray-square test can pass with a square on both sides, and misses one above the message bar
The one-look stray-square test compares the left margin with the right margin, so a square on both sides passes. Its rows start at min(bottom-48, field.minY-8), so a square above the message bar is outside what it checks. The Safe Mode guard test also expects the pack to show, while `CrashShieldRuns.swift:251` holds back `.artPack` (F-look-52204). Fix before one-look can pass.

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L1128 agent"],"by":["claude-code"]} -->
