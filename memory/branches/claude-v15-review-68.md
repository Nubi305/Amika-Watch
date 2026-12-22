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

<!-- librarian {"since":"2026-12-22","evidence":["c7113a4b:L68 agent","c7113a4b:L69 tool","c7113a4b:L73 agent"],"by":["claude-code"]} -->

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
