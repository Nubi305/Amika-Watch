---
title: Notes from branch claude/v15-motion-clips
type: branch-notes
branch: claude/v15-motion-clips
---
# Notes from branch `claude/v15-motion-clips`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-18200 Motion clips: retarget CC0 skeleton clips onto her rig; judge them against the formulas
Decision: retarget skeleton-only GLB clips (opensakura KayKit clips first) onto her rig with tools/live3d/motion_import.py, and judge each clip against the formula it would replace with tools/live3d/motion_judge.py on the script-made test humanoid only.
Why: the brief's ask is that she moves like a real person, not like formulas ("like a real person, not just there"). Formulas were the baseline to beat, so the judge measures clip vs formula side by side.
Rejected: waiting on the blocked hosts (quaternius.com, opengameart.org, kaylousberg.itch.io return 403), so GitHub copies are used instead.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L29 agent","27b22fcf:L58 agent","27b22fcf:L108 agent","27b22fcf:L152 agent"],"by":["claude-code"]} -->

## F-art-18200 Motion clip source: opensakura's web/assets/clips are KayKit animations (CC0)
zeekk0/opensakura web/assets/clips holds Idle, Talk, Wave, WaveSmall, Laugh, Think and other .glb clips made by Kay Lousberg (KayKit Character Animations), CC0 1.0 (LICENSE.txt in that folder). They use a 'Rig_Medium' skeleton (hips, spine, chest, neck_01, head, upperarm_l/r, lowerarm, hand, upperleg, lowerleg). Cloned read-only to /home/user/zeekk0/opensakura with GIT_LFS_SKIP_SMUDGE=1 and --depth 1.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L58 agent","27b22fcf:L98 tool","27b22fcf:L124 agent","27b22fcf:L125 tool"],"by":["claude-code"]} -->

## F-art-18201 Motion judge: frame arrays must be float
In tools/live3d/motion_judge.py, np.array(track["frames"]) on the dumped rest pose gave integer arrays, which truncated the reconstructed bone angles and showed a false spike (a 1.1 head jump). Fix: np.array(track["frames"], float). The spike disappeared after the fix.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L245 agent","27b22fcf:L246 agent","27b22fcf:L250 tool"],"by":["claude-code"]} -->

## F-tools-18200 Sandbox refuses quaternius.com, opengameart.org and kaylousberg.itch.io
curl to quaternius.com, opengameart.org and kaylousberg.itch.io returned `curl: (56) CONNECT tunnel failed, response 403`. Get third-party animation packs from GitHub instead: git clone with GIT_LFS_SKIP_SMUDGE=1 --depth 1 works (used for J-Ponzo/gltf-universal-animation-library, the Quaternius Universal Animation Library standard, CC0 1.0 per its LICENSE, and KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0, cloned to /home/user/thirdparty).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L99 tool","27b22fcf:L108 agent","27b22fcf:L110 tool","27b22fcf:L120 tool"],"by":["claude-code"]} -->

## F-art-18202 Leg-through-skirt patches came from the judge's renderer, not the clips
tools/live3d/motion_judge.py Mannequin drew faces far-first with no depth buffer, so thighs looked as if they passed through the skirt. Measured thigh-to-skirt distance was 0 cm out in every clip (leg out max 0.00), so the clips were fine. Fixed by drawing with a depth for every pixel; the strips were clean on re-render.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L397 agent","27b22fcf:L407 agent","27b22fcf:L433 agent"],"by":["claude-code"]} -->

## F-build-18200 springcheck test: MotionBone.allCases.map(\.rawValue) does not compile
In tools/live3d/springcheck/Tests/SpringCheckTests/MotionDumpTests.swift, #expect(MotionBone.allCases.map(\.rawValue) == ["hips", ...]) (unverified) failed with `error: type of expression is ambiguous without a type annotation`. MotionBone is `enum MotionBone: Int`, so its raw values are Int, not strings. Fix: compare case names with MotionBone.allCases.map { "\($0)" } == [...] (unverified).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L477 tool","27b22fcf:L486 agent","27b22fcf:L489 tool"],"by":["claude-code"]} -->

## D-18201 The clips for Think, Talk and Laugh beat today's formulas on the numbers and go in (Talk cut into…
Decision: the clips for Think, Talk and Laugh beat today's formulas on the numbers and go in (Talk cut into separate moves; Laugh about 3 s, once per laugh). Idle and Wave keep the formula.
Why: Idle holds her arms out like a game character; the Wave clip is a big leaning hail and its toned-down version looks like pointing; the small one hardly shows. Jerk, bones moving and hand-in-skirt numbers are in docs/reports/motion-clips/README.md.
Rejected: not stated.
Status: the lead has not ruled; the remaining clips wait on it.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L579 agent","27b22fcf:L617 agent"],"by":["claude-code"]} -->

## D-18202 Use the clips for shape and arms only
Decision: use the clips for shape and arms only. Build long idles from several bases with noise, weight shifts and no-repeat mixing on top. Author the missing conversational moves from key poses with spring timing and seeded variation, where a clip is thin. Step 3 report stays the same: idle, talk, wave, laugh, think against the formulas, with pictures.
Why: 17 of 26 clips are hand-keyed over one 2.5 s Idle base and run 1.1 to 5 s long; a short idle loop would be the 'main tell' MOTION_SPEC warns about.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L589 agent","27b22fcf:L617 agent"],"by":["claude-code"]} -->

## F-art-18203 Every motion row misses the 1 cm/s foot-slide bar (1.9 to 2.8 cm/s at p95, today's motion…
Every motion row misses the 1 cm/s foot-slide bar (1.9 to 2.8 cm/s at p95, today's motion included); the clips' own feet do not move, the layers on top do. In WeightShiftLayer.pose the hips can jump 5.8 mm in one frame when weight changes sides. The formula wave bends the elbow 88 degrees off its hinge. Think's hands reach 0.99 self-repeat against the 0.95 limit. Measured on the Python stand-in, not the Swift director; ten-minute run, care, Reduce Motion, CPU per frame and the blind side-by-side are not measured.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L579 agent"],"by":["claude-code"]} -->

## F-art-18204 art/MOTIONSOURCES.md lists all 26 clips with made-from source, length and SHA-256; 17 are…
art/MOTION_SOURCES.md lists all 26 clips with made-from source, length and SHA-256; 17 are hand-keyed over UAL1 Idle_Loop (Idle.glb is the Idle_Loop itself). The sources are as LICENSE.txt says; the original zips were not downloaded, so their hashes are unchecked, and no clip was matched frame by frame to its original. Blocked hosts: quaternius.com, opengameart.org, kaylousberg.itch.io.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L596 tool","27b22fcf:L601 tool","27b22fcf:L618 tool"],"by":["claude-code"]} -->

## F-ci-18200 The 'app files parse' step compares app files against origin/claude/epic-brown-wgr4lg
The 'app files parse' step compares app files against origin/claude/epic-brown-wgr4lg. In a worker clone where that ref was never fetched, the step printed `fatal: bad revision 'origin/claude/epic-brown-wgr4lg'` and still passed without checking anything. Fix: `git fetch -q --depth=1 origin claude/epic-brown-wgr4lg:refs/remotes/origin/claude/epic-brown-wgr4lg`, then the step ran over 35 changed app files and passed (exit 0).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L535 agent","27b22fcf:L538 tool"],"by":["claude-code"]} -->

## F-tools-18201 Running checkall's AmikaCore swift test inside a 30-minute part was cut off with [killed]
Running check_all's AmikaCore swift test inside a 30-minute part was cut off with `[killed]`. Rerunning that step alone as a background run with timeout 5400000 finished: 4742 tests in 815 suites passed with 1 known issue (about 464 s per long suite).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L546 agent","27b22fcf:L547 agent","27b22fcf:L561 tool"],"by":["claude-code"]} -->

## D-18203 Pose pictures use her-3d's made-up stand-in, not the block doll
Decision: Use her-3d's stand-in (branch `claude/v15-her-3d`, folder `tools/her3d`, made-up adult proportions, long skirt and hair) for the pose pictures from now on.
Why: the block doll hides hands, hips and skirt.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L627 tool"],"by":["claude-code"]} -->

## F-art-18205 tools/her3d builds a rigged VRM offline from the standin folder
python3 tools/her3d/make.py --design standin --out <file.vrm> (unverified) writes a rigged VRM 1.0 with no Blender and no network. It needed `fast-simplification` installed (pip into ~/venv/m). The stand-in output had 30,248 triangles, 212 nodes and 44 meshes.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L642 tool","27b22fcf:L652 agent","27b22fcf:L657 tool"],"by":["claude-code"]} -->

## F-art-18206 Motion retarget KeyError on finger parent joint names
`tools/live3d/motion_import.py` retarget raised `KeyError: 'thumb_1_l'` on the Idle clip, because the finger's parent joint was built with the number in the wrong place. Fix: name the parent by its number (thumb_{n-1} (unverified)) and rerun; Talk, Think and Laugh then retargeted.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L679 tool","27b22fcf:L682 agent","27b22fcf:L683 agent","27b22fcf:L687 tool"],"by":["claude-code"]} -->

## F-art-18207 Pose-sheet joint-pixel test needs a wide enough view
`tools/live3d/test_pose_sheet.py::test_the_figure_is_drawn_where_its_joints_are` failed with `assert np.float64(nan) > 0.4`: the raised hand's pixel was outside the 200-px-wide view, so the ink slice was empty. Fix: view size (400, 380) and `assert x > 200`. The rerun result is not yet shown.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L728 tool","27b22fcf:L736 agent"],"by":["claude-code"]} -->

## D-18204 Talk's beats and the director's clips follow the lead's voice-motion plan
Decision: when motion items 4 and 5 start, merge claude/v15-voice-motion (b77bb7a98) first and give Talk's beats to its plan: it decides when a stroke comes and how big; the clips are the shapes. No second timing path. The foot-slide fix stays with the worker (the lead measured 5.2 cm of slide unchanged).
Why: the lead's message: 'When you reach item 4 and 5 ... merge that branch first and give your beats to its plan ... Don't write a second timing path.'

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L822 tool","27b22fcf:L829 agent"],"by":["claude-code"]} -->

## D-18205 Pose sheets and idles are drawn on her3d's stand-in, not Amika's model
Decision: the pose sheets and the wave and idles are drawn on her3d's made-up stand-in (`/home/user/her3d/standin.vrm`, from claude/v15-her-3d at b889558). The stand-in is not copied into the motion branch.
Why: the figure is a made-up stand-in, not Amika, and her reference stays out of git (D-009).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L815 agent","27b22fcf:L840 tool"],"by":["claude-code"]} -->

## F-art-18208 Motion clips: a straight leg cannot reach the floor in the hip stance on the stand-in
On her3d's made-up stand-in (`/home/user/her3d/standin.vrm`), a straight leg can't reach the floor in the hip stance, so the free foot floats. Fixed in `tools/live3d/author.py`: the hips drop (y about -0.012 to -0.017 m) until both legs reach the floor. After the fix the feet slide 0.0 cm/s between steps (bar: under 1 cm/s).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L976 agent","27b22fcf:L1015 tool"],"by":["claude-code"]} -->

## F-art-18209 Motion clips: the free knee bends out through the hanging skirt in the hip stance
In the hip stance the free knee showed through the hanging skirt; leg-through-skirt rose from 4.2 to 6.1 cm once the hips could sink (seed 7). Turning the free foot out less (right (-0.020, 0.022, 13)) and bringing it closer brought our idles to 4.0 cm (today's idle 0.3). A knee still shows through the skirt for under a second in the filmed minute; not fixed. The skirt hangs still in these pictures (no springs in pose_sheet.py).

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1003 tool","27b22fcf:L1012 agent","27b22fcf:L1013 agent","27b22fcf:L1029 tool","27b22fcf:L1064 agent"],"by":["claude-code"]} -->

## F-art-18210 Motion clips: OpenSakura's Talk clip gives three distinct moves
Talk in OpenSakura's clips gives three distinct moves: both hands, left lifts, right presses (talk_both_hands, talk_left_lifts, talk_right_presses in docs/reports/pose-sheets/). A fourth stretch looked the same as talk_left_lifts, so Talk has no more clip-based moves; other beats have to be authored.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L815 agent"],"by":["claude-code"]} -->

## F-art-18211 Motion clips: repeat check on our idles
The repeat check (head and hips correlation over 60 s, bar 0.95) gives 0.88 in the worst 60 s window of ten minutes for our idles. Hands repeat up to 0.99 in some windows, and the spec has no bar for hands. The 30-second loop test has not been watched by anyone yet.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1029 tool","27b22fcf:L1064 agent"],"by":["claude-code"]} -->

## F-art-18212 pose_sheet: the wave keys cut the waving hand off the picture
The whole-body picture cut off the waving hand in the 'hand out' keys. `pose_sheet.py` page() now takes an `across` offset; the wave sheet shifts the frame by 60 px so the hand shows. Checked on the rendered wave sheet.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1039 agent","27b22fcf:L1040 agent","27b22fcf:L1047 tool"],"by":["claude-code"]} -->

## F-tests-18200 AmikaCore swift test under load: runs past 600 s with test failures, then passes on rerun
Tried: `swift test` for AmikaCore (gate AmikaCore step) on claude/v15-motion-clips. First run: "✘ Test run with 4742 tests in 815 suites failed after 735.351 seconds with 3 issues (including 1 known issue)." Failures included "a crisis verdict that drops the exchange in flight: nothing traps and nothing of the pair is learned" failed after 652.460 seconds, "aDeedWithNoTurnIdIsNotCleared()" failed after 657.466 seconds, and suite "Crash-proof: the learn queue" failed after 658.262 seconds. The known-issue case was `aCasualAskWithNoSubjectIsAKnownGap()` at SpeaksFirstCheckInSpaceTests.swift:45:13. Rerun on the same tree: "✘ Test run with 4742 tests in 815 suites passed after 565.867 seconds with 1 known issue." The cause is not diagnosed. Failures at about 650 s sit past the 600 s wait bound (R-97200), so a wait may be the cause, but that is unverified.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1111 agent","27b22fcf:L1113 tool"],"by":["claude-code"]} -->

## D-18206 Her feet are planted by MotionLegs, last in MotionDirector.frame; layers never set leg angles
On `claude/v15-motion-clips` (item 3): `AmikaCore/Sources/AmikaCore/Motion/MotionLegs.swift` solves both legs from the hips to where the feet stand, after every layer that moves the hips. Layers (`SwayLayer`, `WeightShiftLayer`) set hips and spine only; do not add leg counter-rolls back. The solve needs joints: a `body` on `MotionDirector` (default `MotionBody.standard`), read from a model by `Live3DPoseDriver`. The app's stage (`AmikaPhone/Live3D/Live3DStage.swift`) still has to hand the driver's `body` to its director, once the lead opens that folder; until then the test models' feet slide 0.56 cm/s at most.

The hip push in `WeightShiftLayer` is signed (-1 right, 1 left), so it never jumps. `MotionBone.mirror` must stay a table: working it out from names cost about 220 us a frame.

Measured by `springcheck --time-motion`, `springcheck --dump-motion` and `tools/live3d/feet.py`; report in `docs/reports/feet/`.
Why: Countering the pelvis's roll in the legs kept the soles level but let the feet travel up to 5.7 cm with the hips.

<!-- librarian {"since":"2026-12-22","evidence":[],"by":["agent"]} -->

## F-build-18201 springcheck's release build takes about 460 to 475 s cold on this Linux PC
`swift build -c release --product springcheck` in tools/live3d/springcheck took 460 to 475 s from a cold build (run in the background; the 600 s tool limit was hit once). An incremental rebuild after a source edit takes 4 to 9 s. Swift is at /opt/swift/usr/bin, not on PATH.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1230 tool","27b22fcf:L1283 tool"],"by":["claude-code"]} -->

## F-tools-18202 save_note refuses a note that names an identifier not in the session or project files
`save_note` returned: "`WeightShiftLayer.stance().pop` isn't in this session's transcript or the project's files, so it may be mistyped. Correct them and save again." The note was resent with the same text and saved with that identifier marked (unverified). An empty call fails the schema check first (kind, title and body required). Check every identifier against the code before saving, or resend it knowing it is marked unverified.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1378 tool","27b22fcf:L1384 agent","27b22fcf:L1362 tool"],"by":["claude-code"]} -->

## D-18207 MotionTypes.swift merge conflict: one copy of the mirrors table kept, HEAD side
Decision: resolved the MotionTypes.swift conflict by keeping the HEAD side (one copy of the MotionBone.mirrors table) and finishing the merge without committing yet.
Why: both sides had made the same table fix.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1443 agent","27b22fcf:L1444 agent"],"by":["claude-code"]} -->

## F-build-18202 Merging voice-motion into motion-clips: AmikaCore swift test fails to link on MindGovernor
Merging origin/claude/v15-voice-motion (94443f6) into claude/v15-motion-clips gave one conflict, in AmikaCore/Sources/AmikaCore/Motion/MotionTypes.swift. Then `swift test --filter 'Motion|Alive|Voice'` in AmikaCore/ (with PATH=/opt/swift/usr/bin:$PATH) failed at link: `undefined reference to '$s9AmikaCore12MindGovernorC6engine6policy9appActive5clockAcA0C6Engine_p_AA0C6PolicyVSb20FoundationEssentials4DateVyYbctcfC'` at AmikaCore/Tests/AmikaPhoneTurnTests/GovernorTests.swift:32. Deleting the AmikaPhoneTurnTests.build folder and AmikaCorePackageTests.* under .build/x86_64-unknown-linux-gnu/debug then failed with `error: unable to load output file map`. Not yet resolved.

<!-- librarian {"since":"2026-12-22","evidence":["27b22fcf:L1457 tool","27b22fcf:L1463 agent"],"by":["claude-code"]} -->
