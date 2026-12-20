---
title: Notes from branch claude/v15-live-3d
type: branch-notes
branch: claude/v15-live-3d
---
# Notes from branch `claude/v15-live-3d`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-3400 live-3d step 1 uses a generated placeholder model, not her own 3D model
Decision: the 3D track's committed model is `art/placeholder3d/TestHumanoid.vrm`, written by `tools/live3d/make_test_humanoid.py` (102292 bytes, byte-identical across runs). Her own 3D model and textures stay out of git, out of tests and out of any network use.
Why: the brief says her 3D model and textures are private and are never committed, never in tests, and never sent anywhere (D-009).

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L33 tool","a9a9b8c5:L214 agent","a9a9b8c5:L226 tool"],"by":["claude-code"]} -->

## D-3401 live-3d loader: VRMKit 0.9.0 as a package dependency, no code copied
Decision: VRMKit 0.9.0 is added to `project.yml` as a package after MindLlama, and listed in `THIRD_PARTY_NOTICES.md` with its MIT notice. None of its code is copied into the repo.
Why: its MIT license was read at the tag (L340), and R-017 says steal the idea and rebuild it, do not copy code. The transcript does not state a reason for choosing VRMKit over other loaders.

**Superseded 2026-12-19:** VRMKit pin moved from 0.9.0 to 0.12.0 by the lead's round; see the new VRMKit 0.12.0 decision.

<!-- librarian {"since":"2026-12-18","updated":"2026-12-19","evidence":["a9a9b8c5:L95 agent","a9a9b8c5:L340 tool","a9a9b8c5:L344 agent","a9a9b8c5:L349 tool"],"by":["claude-code"]} -->

## F-build-3400 VRMKit does not compile on this Linux PC
VRMKit does not compile on this Linux PC
Tried at 0.9.0: `swift build --target VRMKit` in a scratch clone of VRMKit 0.9.0. Error: `error: no such module 'UIKit'` (Sources/VRMKit/Extensions/PlatformTypes.swift:6). So VRMKit and the RealityKit stage at 0.9.0 are checked only by the macOS Compile job, not by check_all.sh on Linux.
At 0.12.0 (the pin since this round): `swift build --target VRMKitRuntime` builds on Linux (`Build of target: 'VRMKitRuntime' complete! (12.89s)`). The VRMKit and VRMRealityKit targets at 0.12.0 are not built here.

<!-- librarian {"since":"2026-12-18","updated":"2026-12-19","evidence":["a9a9b8c5:L120 agent","a9a9b8c5:L124 tool","a9a9b8c5:L128 agent","a9a9b8c5:L1392 tool","a9a9b8c5:L1387 agent"],"by":["claude-code"]} -->

## F-live3d-3400 MotionDirectorTests gaze test fails on five seeds
`swift test` in the step 2 copy: `theHeadFollowsBigShiftsAndTheEyesKeepTheGaze(seed:)` fails at MotionDirectorTests.swift:206 and :207. The check that head yaw plus eye yaw equals the traced gaze is off by 0.28 to 6.5 (limit 0.01), on seeds 7 and others. Not fixed yet.

**Retired 2026-12-19:** Fixed in 14bd34f: the gaze test now skips look-around clips, and gate 3 passed. The 'Not fixed yet' line is stale. The t

<!-- librarian {"since":"2026-12-18","updated":"2026-12-19","evidence":["a9a9b8c5:L529 tool"],"by":["claude-code"]} -->

## F-tools-3400 glTF validator checks only core glTF for a VRM file
`npm install gltf-validator@2` in a scratch directory left the module missing: `Error: Cannot find module 'gltf-validator'`. A plain `npm install gltf-validator` worked. Validating `art/placeholder3d/TestHumanoid.vrm` gives 0 errors, 0 warnings, 8 infos, but the validator reports `VRMC_vrm`, `VRMC_springBone` and `VRMC_materials_mtoon` as UNSUPPORTED_EXTENSION, so the VRM parts are not checked by it.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L232 agent","a9a9b8c5:L233 tool","a9a9b8c5:L236 agent","a9a9b8c5:L237 tool"],"by":["claude-code"]} -->

## F-tools-3401 matplotlib is missing on this PC; preview with a scratch venv
Tried: `import matplotlib, numpy` with the bridge venv and with system `python3` both failed with `ModuleNotFoundError: No module named 'matplotlib'`. A preview image was made instead in a scratch venv (`python3 -m venv pv`) with numpy and pillow installed.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L242 agent","a9a9b8c5:L246 tool","a9a9b8c5:L250 agent"],"by":["claude-code"]} -->

## F-tools-3402 Swift can be built in a copy of AmikaCore while check_all runs
A copy of AmikaCore's Sources with a Package.swift in the scratch directory (`/tmp/claude-0/s/311401631289/scratchpad/corecopy`) builds on Linux (`Build complete! (40.98s)`) and runs `swift test` without touching the repo that check_all is testing. Editing repo sources while check_all runs makes its result invalid (F-tests-2701).

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L454 agent","a9a9b8c5:L504 agent","a9a9b8c5:L512 tool"],"by":["claude-code"]} -->

## F-live-3d-3400 MotionDirector tuning: sway needs band-limited waves; blink-rate tests need 10 min; eyes skip a look-around
- Sway made from 1D gradient (Perlin) noise leaks power below 0.04 Hz: only 60-85% of it fell in 0.04-0.6 Hz. MotionWave fixes this: a sine at the sway frequency whose phase wanders (a 0.01 Hz noise, ±2.5 rad) and whose size swells. It passes the "over 85% of power in band" test on 15 seeds (the exact share was not printed), and it never repeats.
- Talking blinks: 14 spontaneous blinks a minute, plus the gaze-linked ones, average 26 a minute over 24 seeds. Over 3 minutes the count's noise still lands outside 20-30 now and then, so the test measures 10 minutes (23.7-29.7 over 24 seeds).
- Listening glances away last 0.6-1.6 s, against holds on the person of 2.6-5.4 s. That lands inside 70-80% on the person on 15 seeds (the exact share was not printed); the earlier 0.45-1.3 s gave 81%.
- She looks back at the person for the last 2.4 s of her turn: when that window opens, the current hold is cut short.
- The eyes counter-turn against everything the head does, except a lookAround variant's own turn, which carries the eyes with it. Other variants (stretch, hairTouch) must be counter-turned, or the gaze drifts.
- The gaze-blink test's window allows 0.35 s after a blink's end. The layer skips a request within 0.25 s of a blink's end, and the test's 10% threshold sees each blink start about 30 ms late and end about 60 ms early.

<!-- librarian {"since":"2026-12-19","updated":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3401 art/ is git-ignored except listed sources: bundled files can't live there
art/.gitignore ignores everything except its listed sources (D-009 privacy belt). A file the app bundles via project.yml must not live in art/. If it does, the local gate passes, because the file is on disk, but CI's fresh checkout fails at XcodeGen's "Generate project" ("missing source directory"). The 3D placeholder now lives at tools/live3d/TestHumanoid.vrm. tools/live3d/test_make_test_humanoid.py::test_git_keeps_the_file fails if git ignores it.
Why: Compile run 50416438971 failed at Generate project: art/placeholder3d/TestHumanoid.vrm was never committed, though the l

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3402 Compile 50421986304: VRMKit loads and draws the placeholder on the iOS simulator; the UI test's print lines don't reach
Run 50421986304 (claude/v15-live-3d 64c2743) was green. The iPhone build compiled VRMKit 0.9.0 and the Motion code, core-mac passed, and the Live3DUITests probe passed in 53.7 s, so the status reached "ready". The screenshot fullres-live3d-home shows the placeholder full body with flat MToon-like shading, posed by MotionDirector (arms down, one arm out). Two problems: Home's speech bubble covers her feet, and the probe text overlaps the bubble. The probe text read "motion p50 0.302 ms p95 0.730 ms", the director's own time per frame on the simulator. The test's print() lines (LIVE3D-STATUS, LIVE3D-FRAME-TIME) do not appear in the apple job's log, so the scene's frame interval was not seen: it needs an XCTAttachment, or a value read off the screenshot. Device frame rate and heat: not measured.
Why: Read from the apple job log and the decoded fullres-live3d-home screenshot of run 50421986304 (64c2743)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3402 live-3d: the placeholder model lives in tools/live3d/, not art/
Decision: The placeholder VRM is committed at `tools/live3d/TestHumanoid.vrm` (same bytes, 102292 bytes), and `project.yml` bundles it from there.
Why: Compile 50416438971 on a757a8c failed at Generate project: `Target "AmikaPhone" has a missing source directory`. `art/.gitignore` ignores everything in art/ except its listed sources, so the file was never committed; the local gate passed only because the file sat on disk.
Rejected: loosening `art/.gitignore`, because it is the D-009 privacy belt.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1036 tool","a9a9b8c5:L1044 tool","a9a9b8c5:L1049 agent","a9a9b8c5:L1051 tool","a9a9b8c5:L1069 agent","a9a9b8c5:L1140 agent"],"by":["claude-code"]} -->

## D-3403 VRMKit is on check_guards' remote-package allowlist
Decision: `https://github.com/tattn/VRMKit.git` is added to `ALLOWED_REMOTE_PACKAGES` in `.github/scripts/check_guards.py`, with its licence reason in the comment. It went into the step-1 commit.
Why: gate 1 failed with `project.yml: remote package VRMKit is not in ALLOWED_REMOTE_PACKAGES (spec 17.2)`, and the brief names VRMKit (D-605).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L722 tool","a9a9b8c5:L732 agent","a9a9b8c5:L733 agent","a9a9b8c5:L738 agent"],"by":["claude-code"]} -->

## D-3404 aLongGap test uses a Swift Testing time limit, not a wall-clock Date() bound
Decision: `aLongGapRestartsTheSchedulesInsteadOfReplayingThem` in MotionDirectorTests.swift checks its time with a Swift Testing time limit instead of comparing `Date()` values.
Why: R-024 says nothing a test asserts may depend on the real clock, and the wall-clock bound broke that rule.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L760 agent","a9a9b8c5:L761 tool","a9a9b8c5:L768 agent","a9a9b8c5:L773 tool"],"by":["claude-code"]} -->

## F-tools-3403 check_all reads the working tree while it runs: an edit mid-run voids its result
Editing a file while `.github/scripts/check_all.sh` runs means the gate tests a tree that changed under it, so its result does not cover the final tree. Found in live-3d gate 2, where step-2 Live3DStage edits were moved out and the run was stopped. Gate 3 then ran on the final tree and passed (exit 0, 3603 Swift tests). Move edits out, or wait for the gate to finish.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L861 agent","a9a9b8c5:L1089 agent","a9a9b8c5:L1097 tool","a9a9b8c5:L1128 tool"],"by":["claude-code"]} -->

## D-3405 VRMKit pinned to 0.12.0, not 0.9.0
Decision: `project.yml` pins VRMKit `exactVersion: 0.12.0` (tag commit 34ef46a8c59b2c1de0cf97bb5b534f170bcae148) in place of 0.9.0.
Why: the lead's round asked for it after the tags 0.10.0, 0.11.0 and 0.12.0 were found on the remote; 0.12.0's VRMKitRuntime builds on Linux (12.89 s).
Rejected: keeping the 0.9.0 pin from the previous round.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1270 tool","a9a9b8c5:L1273 agent","a9a9b8c5:L1313 agent","a9a9b8c5:L1392 tool","a9a9b8c5:L1640 agent","a9a9b8c5:L1660 agent"],"by":["claude-code"]} -->

## D-3406 VRoid sample added as a Debug-only second placeholder
Decision: `VRM1_Constraint_Twist_Sample.vrm` (pixiv, VRM Public License 1.0) is added beside the generated placeholder, not in place of it. The generated model stays the default. Release builds exclude the sample (`EXCLUDED_SOURCE_FILE_NAMES` in project.yml).
Why: the sample is 10.8 MB and the IPA limit is 200 MB (`.github/scripts/check_ipa.py`); its license is certain, so the generated model stays the default.
Rejected: replacing the generated model with the sample.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1273 agent","a9a9b8c5:L1454 tool","a9a9b8c5:L1656 tool","a9a9b8c5:L1660 agent","a9a9b8c5:L1662 tool"],"by":["claude-code"]} -->

## D-3407 Her look: Drawn default, 3D (beta) only after the person approves
Decision: Settings gets a switch 'Her look: Drawn / 3D (beta)', default Drawn. The 3D look becomes the default only after the person approves it.
Why: the lead's round: 'Her look: Drawn / 3D (beta)', default Drawn. The person must approve the 3D look before it becomes the default.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1305 tool","a9a9b8c5:L1313 agent"],"by":["claude-code"]} -->

## F-art-3400 VRoid sample license: where to read it
`VRM1_Constraint_Twist_Sample.vrm` (pixiv, from vrm-c/vrm-specification samples, 10,776,032 bytes, sha256 12c2b97e95e700783a6a550dc0eee2d7880aeedccef9ae67bc4c5a2f0f2631a2) has its own meta: allowRedistribution true, creditNotation unnecessary, commercialUsage corporation, modification allowModificationRedistribution, licenseUrl https://vrm.dev/licenses/1.0/, copyright (c) 2022 pixiv Inc. Its samples README says 'VRM Public License 1.0'. Fetching `LICENSE` at the repo root returned 404 at that raw path; the sample README is the readable source.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1454 tool","a9a9b8c5:L1459 agent","a9a9b8c5:L1460 tool","a9a9b8c5:L1465 agent"],"by":["claude-code"]} -->

## F-build-3401 Linux harness: `import simd` fails; MotionDirector types need public initializers
A Linux harness that did `import simd` failed: `error: no such module 'simd'`. Fix: `import SIMDCompat` with the swift-simd-compat 0.1.2 package. MotionFrame(...) (unverified) and MotionTrace(...) (unverified) failed with `'MotionFrame' initializer is inaccessible due to 'internal' protection level`; the harness used `MotionPose` instead.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1488 tool","a9a9b8c5:L1492 tool","a9a9b8c5:L1497 agent"],"by":["claude-code"]} -->

## F-live-3d-3403 VRMKit 0.12.0 API differs from 0.9.0
VRMKit 0.12.0 has three products: VRMKit, VRMKitRuntime and VRMRealityKit; it depends on swift-simd-compat 0.1.2. VRMEntityLoader.loadEntity() (unverified) is async and throws. Bones are looked up with VRMInstance.node(for:) (unverified), which returns a node index. Spring bones are configured through `springBoneConfiguration`, with `resetSpringBones()` after a teleport. Expression values take Float. Stage code written against 0.9.0 must be re-checked against these.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1366 agent","a9a9b8c5:L1370 agent","a9a9b8c5:L1371 agent","a9a9b8c5:L1392 tool","a9a9b8c5:L1397 tool","a9a9b8c5:L1563 agent"],"by":["claude-code"]} -->

## F-live-3d-3404 VRMKit 0.12.0 spring bones: measured bands on two models (Linux)
Measured with a harness on VRMKit 0.12.0's own spring bones (Linux x86_64; device not measured). Generated `tools/live3d/TestHumanoid.vrm` after tuning: hair lag median 167 ms (167-233), settle max 0.33 s; skirt lag 117-217 ms, settled within 0.17 s of the hips stopping; 10 simulated minutes bounded (finite, tip-to-chain ratio 1.000). Before tuning, hairBack lagged 283 ms and was stiffened to 1.3 (other hair 0.9, non-hair 1.0). On the VRoid sample `VRM1_Constraint_Twist_Sample` (22 springs, 79 joints): hair lag 50-567 ms, median 483 ms, settle max 0.85 s, outside the 100-250 ms bar; not fixed yet.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1508 tool","a9a9b8c5:L1528 tool","a9a9b8c5:L1552 tool","a9a9b8c5:L1603 tool","a9a9b8c5:L1614 tool","a9a9b8c5:L1620 agent"],"by":["claude-code"]} -->

## D-3408 Spring bones: VRMKit 0.12.0's own springs, not our own F-art-24 implementation
Step 3 uses VRMKit 0.12.0's built-in spring bones (run in VRMInstance.update after the afterAnimation handler). tools/live3d/springcheck (Swift Testing, Linux, pinned VRMKit 0.12.0 + swift-simd-compat 0.1.2) holds the bars: TestHumanoid hair lag 167-233 ms and skirt 117-217 ms (inside MOTION_SPEC 100-250), settle <= 0.33 s, fastest tip per minute ~0.94-1.10 m/s after minute 1 (no growth), stretch 1.000. The VRoid sample is bounded (minute 1 17 m/s is the snap out of the T-pose, then 1.2-1.4 m/s) and settles <= 0.85 s; its long hair lags 50-567 ms from its own stiffness (printed, not held to the bar). TestHumanoid's back hair is stiffer (1.3) to land in the bar. The app poses through MotionRetarget (local = rest * R^-1 * turn * R) so non-normalized VRoid rest rotations work.
Why: Measured on Linux (tools/live3d/springcheck): bounded, no growth over 10 simulated minutes, settled well within 2 s on b

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3405 VRoid Twist sample: look expressions bind no morphs (bone lookAt); eye turns ~2.5 deg for (20,10)
pixiv's VRM1_Constraint_Twist_Sample has all 18 VRM 1.0 presets, but lookUp/Down/Left/Right bind no morph target because its lookAt type is bone; the other 13 each move morph weights (springcheck test). lookAtTarget .angles(yaw 20, pitch 10) turns the left eye about 2.5 degrees after 10 updates (its range maps are small).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3406 Compile prints 'clip-' attachments in order, up to 80, 720 px JPEG
compile.yml's Probe screenshots step now skips clip-* in the 30-shot loop and prints clip-*.png sorted, up to 80, scaled to 720 px JPEG q80, between SCREENSHOT-BEGIN/END markers (decode with .github/scripts/screens_from_log.py). Live3DUITests.testRecordsHerIdlingThenTalkingAsFrames names frames clip-live3d-NNN-tSS.SS (time since the first frame).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3407 Compile 50438564092: Live3DUITests green on VRMKit 0.12; the simulator's element screenshots give only ~0.8 fps
Run 50438564092 (6f30406), both Live3DUITests passed (load 55.7 s, clip 26.8 s). Simulator probe (read off the screenshot): frames p50 16.68 ms p95 83.79 ms; motion p50 0.225 ms p95 0.558 ms (device: not measured). Her feet now end above Home's bubble. The clip test got only 6 frames in 7.5 s (t 0, 1.40, 2.75, 4.00, 5.09, 6.28 s): XCUIElement.screenshot takes ~1.2 s each, too slow for a clip; frames need recording inside the app. A '.' in an attachment name is split by the xcresult export (clip-live3d-004-t05_0_UUID.09).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3409 Lip sync: Kokoro's phoneme timings drive her mouth; without Kokoro the system voice's mouth is estimated from the spelli
Decision: The 3D look's mouth is planned before the audio plays. With Kokoro's tokens and durations (AmikaVoiceKit KokoroSpeech), AmikaCore's SpeechPlanner (MotionLipSync.swift) makes aa/ih/ou/ee/oh visemes, stresses and the gesture timing. Without Kokoro, the system voice's plan is estimated from the spelling and stretched to the audio's length. The mouth leads the audio by 0.18 s (mouthLead) with a 0.06 s ramp.
Why: docs/briefs/live-3d.md step 4 asks for lip sync from Kokoro's tokens, and the brief's bar is a 100-300 ms lead.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1926 agent","a9a9b8c5:L2022 agent","a9a9b8c5:L2038 agent","a9a9b8c5:L2048 tool"],"by":["claude-code"]} -->

## D-3410 Home: the 3D camera fits her above where the words start
Decision: The 3D body fits between 0.03 and 0.87 of her square (PhoneHome body3DTop and body3DBottom); Home's words start at wordsStart 0.90, so they never cover her feet.
Why: step 7 of the live-3d brief: the speech bubble covered her feet in 3D; the Compile 50438564092 screenshot shows her feet clear of the bubble.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2130 agent","a9a9b8c5:L2302 agent","a9a9b8c5:L2337 agent"],"by":["claude-code"]} -->

## F-tests-3400 VoiceRoute source-scan test fails when a call sits between VoiceMouth.follow and play()
Tried: inserting Live3DSpeech.shared.audioStarted(...) (unverified) between `VoiceMouth.shared.follow(pcm: audio, player: p)` and `if p.play() { return }` in PhoneAlwaysListening.swift. Error in the gate: `✘ Test theIPhonesVoiceStillFeedsHerMouth() failed after 179.058 seconds with 1 issue.` (AmikaCore/Tests/AmikaCoreTests/VoiceRouteTests.swift, a source scan that expects the `if p.play() { return }` line to follow the follow call directly).
Worked: moving the Live3DSpeech call above the play() check, so the scanned `if p.play() { return }` line stays intact; `swift test --filter "theIPhonesVoiceStillFeedsHerMouth|VoiceRoute"` then passed (68 tests in 12 suites).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2211 tool","a9a9b8c5:L2217 tool","a9a9b8c5:L2232 agent","a9a9b8c5:L2233 tool"],"by":["claude-code"]} -->

## F-tools-3404 A chained sleep is sometimes refused by the Bash tool
Replaces F-tools-2503.

A chained sleep is sometimes refused: `sleep 400; tail -5 <task output file>` was refused in another session with "Blocked: sleep 400 followed by: tail -5 ... To wait for a condition, use Monitor with an until-loop ... Do not chain shorter sleeps to work around this block.", and `sleep 240` followed by `tail -2` was refused the same way. It is not every chained sleep: in session a9a9b8c5, `sleep 400; tail -5` (L2190), `sleep 540; grep` (L2201), `sleep 580; grep` (L2205), `sleep 590; gh api` (L2309) and `sleep 595; gh api` (L2315, L2325) all ran normally. When one is refused, wait with a background until-loop (`until grep -q "ALL PASSED\|FAILED:" <file>; do sleep 5; done`, run_in_background: true) or Read the output file.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2190 agent","a9a9b8c5:L2201 agent","a9a9b8c5:L2205 agent","a9a9b8c5:L2254 agent","a9a9b8c5:L2258 agent","a9a9b8c5:L2262 agent","a9a9b8c5:L2309 agent","a9a9b8c5:L2315 agent","a9a9b8c5:L2325 agent"],"by":["claude-code"]} -->

## F-live-3d-3408 Spring tuner on pixiv's Twist sample: 0/36 -> 27/36 (Linux, 60 Hz)
Live3DTune (tools/live3d/springcheck) with the lead's grid (stiffness x{0.4..3.0} x drag {0.04..0.3}) and bars (lag 100-250 ms, 1-3 overshoots >3 mm past final rest, settled within 2 s of turn end, peak <=45% of chain) on 12 long springs x 3 turns (25 deg in 0.4 s after 3 s settle): before 0/36 (hair lag median ~350 ms, hair overshoots 0), after 27/36: hair 21/24, hips-driven tops 2/6 (lag stays 67-117 ms even at x0.4; these 2-joint cloth springs start at drag 0.05 near leg colliders), sleeves 4/6 (pitch turns barely swing them, 0 overshoots). The lead's prototype reported 20/24, 6/6, 6/6. Release tune 11.6 s, debug 268 s; deterministic on Linux (same bytes twice, debug equal to release). Tuned copy tools/live3d/VRM1_Constraint_Twist_Sample_tuned.vrm sha256 2ee98890...192d; only stiffness/dragForce changed.
Why: Measured by springcheck --tune and SpringTunerTests in this session

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3409 JSONSerialization numbers 0 and 1 pass 'is Bool' (Linux and Apple)
A JSON 0 or 1 comes back as NSNumber and 'value is Bool' is true for it, so a check that refuses Bool refused node index 0 and 1. Test the class instead: type(of: n) == type(of: NSNumber(value: true)) (__NSCFBoolean on both Foundations). Fixed in AmikaCore VRMModelCheck JSONInt.isBoolean; test missingOrDanglingBonesAreNamed covers it.
Why: VRMModelCheck refused a model whose hips were node 0 until fixed

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3411 Debug VRoid placeholder is the spring-tuned copy
Decision: The Debug-only VRoid sample the app uses is `VRM1_Constraint_Twist_Sample_tuned` (tools/live3d/VRM1_Constraint_Twist_Sample_tuned.vrm). project.yml and Live3DStage.swift point at it; the untuned file stays in tools/live3d but is not bundled.
Why: the untuned sample's long springs passed 0 of 36 MOTION_SPEC turn checks; the tuned copy passes 27 of 36. Its licence allows modification with redistribution (art/MODEL_SOURCES.md).
Rejected: not stated.

**Superseded 2026-12-20:** The Debug VRoid sample `VRM1_Constraint_Twist_Sample_tuned` and its tuned copy were removed in review-52 MUST 3; the Deb

<!-- librarian {"since":"2026-12-19","updated":"2026-12-20","evidence":["a9a9b8c5:L2796 agent","a9a9b8c5:L2813 agent","a9a9b8c5:L2822 agent","a9a9b8c5:L2835 agent","a9a9b8c5:L2779 tool"],"by":["claude-code"]} -->

## D-3412 Import Her 3D Model: checked, tuned, kept private
Decision: An imported VRM is read by AmikaCore VRMModelCheck before anything keeps it. It refuses a file that is not a whole VRM 1.0 model inside the caps (60 MB file, images at most 4096 px, 120k triangles). A kept model is tuned on import, stored in Application Support/Her3DModel out of backups with complete file protection, never sent to the Watch or anywhere, and Delete All removes it.
Why: docs/briefs/live-3d.md round 3, item 1 (the person's own model stays on the iPhone; no real model in the repo, D-009).
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2521 agent","a9a9b8c5:L2911 agent","a9a9b8c5:L2953 agent","a9a9b8c5:L2960 agent"],"by":["claude-code"]} -->

## F-build-3402 Long dictionary and byte-array literals in tests fail Swift type-checking
Tried: a made-up VRM test file written as one large `root` dictionary literal, and PNG/JPEG header builders written as one long array expression. Error from `swift build --build-tests` on Linux: `error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions` (VRMModelCheckTests.swift:46, then :54). Worked: typed `let` pieces (`let meta: [String: Any]`, `let vrm: [String: Any]`) and header bytes built with `+=` statements; the rebuild printed no errors.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2579 tool","a9a9b8c5:L2592 agent","a9a9b8c5:L2597 tool","a9a9b8c5:L2602 agent","a9a9b8c5:L2603 tool"],"by":["claude-code"]} -->

## F-live-3d-3410 Spring tuner run times on Linux
Measured: the release `springcheck` measure of a model takes about 0.57 s; `springcheck --tune` on the Twist sample takes 11.6 s in release. The debug swift test --filter SpringTuner (unverified) run takes about 268 s, mostly the tune itself. The release product build took 227 s on a cold build.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2763 tool","a9a9b8c5:L2777 agent","a9a9b8c5:L2779 tool","a9a9b8c5:L2855 tool"],"by":["claude-code"]} -->

## F-live-3d-3411 Compile 50460761050: round 3 green; offscreen clip 240 frames, mouth visibly moves
Run 50460761050 on 278c6a1 (fix 09d1ef7): apple and core-mac success. Live3DUITests: load test passed 40.8 s, clip test passed 41.8 s. The recorder reported 'done 240 frames; talking 120; mouth open 98; written 240'; compile.yml printed LIVE3D-CLIP-FILES 240 as live3dclip/clip3d-fNNN-tNNNNNms. The VRoid sample's mouth visibly opens in the face pane (clearest at 5.0 s); mean face-pane frame-to-frame change 0.82 idle vs 1.34 talking (grey levels). Seen, not fixed: with -AmikaLive3DClip, Home's own 3D stage drew nothing in the final screenshot (it draws in the load test); cause not investigated. Earlier run 50456804705 failed on one build error in Live3DImport.swift (check(fileAt:) returns data and summary).
Why: Read from the run's log and printed frames in this session

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3413 Live3D import keeps the bytes it checked, read once
Decision: the import reads the model once through VRMModelCheck.check(fileAt:) (unverified) and keeps the bytes that call returned, so what was checked is what is kept. Why: the build error in Compile 50456804705 (the import had destructured a tuple into a Summary); the code comment says the same: 'what was checked is what is kept'. Rejected: a second mapped read of the file after the check.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3211 tool","a9a9b8c5:L3226 agent","a9a9b8c5:L3234 agent","a9a9b8c5:L3265 tool"],"by":["claude-code"]} -->

## D-3414 Clip recorder waits for each offscreen render, bounded at 30 s
Decision: the clip recorder waits for each offscreen render on a semaphore bounded at 30 s, as VRMKit's offscreen renderer does, because its completion comes on another thread. Why: stated in the code comment at AmikaPhone/Live3D/Live3DClip.swift. Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3241 agent","a9a9b8c5:L3246 tool"],"by":["claude-code"]} -->

## F-live-3d-3412 Compile 50456804705 (4108aff): apple build failed on the import's destructured read
Apple build failed at AmikaPhone/Live3D/Live3DImport.swift:120:45 with `cannot assign value of type '(data: Data, summary: VRMModelCheck.Summary)' to type 'VRMModelCheck.Summary'`. Cause: VRMModelCheck.check(fileAt:) (unverified) returns the bytes together with the summary. core-mac passed. Fixed in 09d1ef7 by using the returned bytes; Compile 50460761050 on 278c6a1 then went green.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3211 tool","a9a9b8c5:L3217 tool","a9a9b8c5:L3235 tool","a9a9b8c5:L3324 agent"],"by":["claude-code"]} -->

## F-live-3d-3413 Spring tuner on the pixiv sample: hip cloth and sleeves still under the lead's bar
On the pixiv VRoid sample the tuner gets long hair to 21/24 (lead's prototype 20/24) and 27/36 overall (from 0/36). Hip-driven cloth is 2/6 and sleeves 4/6, against the lead's prototype 6/6 on both. The cloth still lags only 67 to 117 ms even at the grid's softest stiffness (x0.4); the grid was kept, not widened. Not measured on a device.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3389 agent"],"by":["claude-code"]} -->

## F-live-3d-3414 Clip recorder run blanks Home's own 3D stage
In Compile 50460761050's screenshot taken during the clip recording, Home's own 3D stage drew nothing while the recorder ran. Seen in the screenshot only; not investigated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3353 agent","a9a9b8c5:L3366 agent","a9a9b8c5:L3371 tool","a9a9b8c5:L3389 agent"],"by":["claude-code"]} -->

## F-live-3d-3415 VRoid sample arms: the old idle angles put the hand-on-hip wrist 16 cm in front of the chest
Round 4, measured on Linux with Live3DTune's pose driver on VRM1_Constraint_Twist_Sample_tuned.vrm: the clip at seed 7 starts in the handOnHip base idle. Its old angles (upper arm pitch 10 roll -48, forearm yaw -96) put the left wrist at (0.22, 1.08, 0.16) m, in front of the chest, which is the "arm lifted stiffly from the side" the lead saw; the right arm hung 71 deg below horizontal with a 12 deg elbow. The "Hi!" wave never played: its word was under 0.25 s from the plan's start, so SpeechLayer dropped it. Fixes: the arm angles in MotionClips were solved numerically for elbow and wrist targets on the model (relaxed: pitch 3 yaw -22 roll -78, forearm yaw -15; hand on hip: 41/-41.5/-80, forearm -74.5; hands front: 8.5/-49/-74.5, forearm -61.5), and a too-close gesture moves to the next stress 0.5 s or more ahead. After the fixes the Linux measure of the clip gives: arms 23.5 deg from an A-pose (idle-arm frames), chest pitch 4.66 deg, hips 4.5 cm, wrist 76.4 cm while talking, max viseme 0.66. The tuner's cloth grid (stiffness x0.15-0.3, drag 0.4-0.5, cloth springs only) takes the sample from 27/36 to 33/36 (cloth 12/12, at x0.2 drag 0.08); debug tune test 430 s.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3416 Compile 50475992710 (round 4, 4b8471b): both Live3D UI tests pass, Home draws after the recording, simulator motion numb
Compile 50475992710 on claude/v15-live-3d 4b8471b: success. testHerPlaceholderLoadsAndDrawsIn3DOnHome passed (76.7 s); testRecordsHerIdlingThenTalkingAsFrames passed (53.8 s), including the new checks that the body bars are met and that Home's stage is ready and drawn (over 2% of its pixels differ from its corner) after a recording. LIVE3D-CLIP-FILES 240. LIVE3D-MOTION simulator: frames 240, talking 120, idle arms 169; arms from bind 59.0 deg, from A-pose 23.5 deg, drop 65.3 deg; chest pitch 4.66 deg; hips 4.5 cm; wrist talking 76.4 cm; max viseme 0.66; bars met (the same numbers as the Linux test). In the frames: arms hang relaxed with the left hand on the hip, the wave plays from about 4.5 s, and the mouth opens less, but the VRoid sample's open mouth still draws as a flat red shape (smaller), with no teeth or tongue. Which of the three recorder changes fixed the blank Home (waiting for Home's stage to load, taking the renderer apart, rebuilding Home's stage) was not isolated.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3415 Live3D round 4: cloth springs get a softer, heavier-drag search in the tuner; hair keeps its grid
Decision: SpringTuner also tries stiffness x0.15-0.3 and drag up to 0.5, only for cloth springs (not driven by the head or neck).
Why: the skirt and sleeves failed the spring bars on the VRoid sample (0/36 untuned), and the round-4 item asked for stiffness down to x0.15 and drag to 0.5 for cloth. Result: 27/36 to 33/36, cloth 12/12, hair 21/24 unchanged.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3938 agent","a9a9b8c5:L3943 tool","a9a9b8c5:L4049 agent"],"by":["claude-code"]} -->

## D-3416 Live3D round 4: the upper-arm bars count only idle-arm frames
Decision: the upper-arm bars (from bind pose, from A-pose) are measured only on frames where no gesture or variant has the arms.
Why: the wave raises an arm near the T-pose on purpose, so counting those frames fails a correct pose; before the scope, the run failed with "upper arm 8.2° from an A-pose" (L3671), and after it the bars passed at 59.0° and 23.5°.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L3671 tool","a9a9b8c5:L3765 agent","a9a9b8c5:L3770 tool"],"by":["claude-code"]} -->

## F-live-3d-3417 VRMKit 0.12.0 has a spring center: setCenter(_:share:forJoint:)
VRMKit 0.12.0's SpringBoneRig.swift exposes `setCenter(_ center: Node, share: Float, forJoint joint: Node)`. The center has to be above the joint, and no spring may swing it; the springs restart at rest when it is set. Share 0 swings the spring as if it had no center, 1 as if the center were the spring's center. Not yet used in Amika's code.
Why: the lead's research sweep asked for hair and skirt chains in a center space tied to her body, and the worker checked whether VRMKit already exposes center before writing its own.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4241 agent","a9a9b8c5:L4242 tool"],"by":["claude-code"]} -->

## F-live-3d-3418 Research sweep 2026-12: TalkingHead's example avatars are CC BY-NC 4.0; idle eye-jump gap table sums to 1.715
From the lead's docs/research/REPO_SWEEP_2026-12.md (origin/claude/epic-brown-wgr4lg 20aa948), section 3: TalkingHead (MIT) has example avatars under CC BY-NC 4.0 (brunette.glb), so they must not be used. The idle eye-jump gap table (10 bands, 800 to 4800 ms, ±0.25 target offset) sums to 1.715 as written and must be normalized first. three-vrm is MIT; the spec's license is unclear (no LICENSE at the repo root). VRMKit is MIT and active.
Why: the lead's research note, read by the live-3d worker before building motion recipes.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4223 tool","a9a9b8c5:L4217 tool"],"by":["claude-code"]} -->

## F-live-3d-3419 Research recipes in her 3D motion: what was built, limits kept, and what is not done
Built on claude/v15-live-3d (5d60d12, Compile request bf6679e) from docs/research/REPO_SWEEP_2026-12.md section 3, ideas and numbers only:
- IdleSineLayer (Live2D periods; amplitudes scaled to 3D by our choice: head yaw 1.5, pitch 0.8, roll 1.0, body yaw 0.4 deg). Live2D's breath sine is not used: BreathLayer already breathes.
- Blink shape 1/3 closing, 1/6 shut, 1/2 opening of a 160-320 ms blink (MOTION_SPEC length kept, Live2D proportions).
- Gaze: body takes 25% of the head turn (spine/chest); eye contact chance 0.2 idle, 0.5 talking (listening/thinking keep MOTION_SPEC's own rules); idle waits from OUR 10-band table (0.8-4.8 s, sums to 1, mean about 2.65 s); AIRI's own weights were not available or used.
- Stances: TalkingHead's 5-30 s became 17.5-29.5 s: MOTION_SPEC's acceptance test measures side changes where the hips cross ±1 cm and needs 15-62 s; 16-30 still gave 14.65 s.
- Emotion: blend time to an emotion (surprised 0.15, happy 0.4, sad/relaxed 0.5 ours) and back at neutral's 0.6 s, tau = blend/3, snap 0.005; blinks wait only while a blend runs (a held emotion lasts minutes, so pausing for the whole hold would stop blinking); emotion cap 0.8.
- Kokoro mouth: rules only in SpeechPlanner.kokoro (system voice keeps its spelling estimate); peak ratio applied to both (aa/ih/ee x 0.6/0.9).
- GestureTags: parser and plan wiring in AmikaCore only. NOT done: her mind's prompt does not emit tags, and the TTS path does not strip them (other sessions' files; tell the lead). ok/thumbup/thumbdown play nothing: MotionBone has no finger bones.
- Spring centers: Live3DSpringCenter (share 0.6) in the stage; the tuner still tunes without centers.
Why: The lead's 12:57 research round; the next round needs to know which recipe numbers changed to fit MOTION_SPEC and which

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3420 Compile 50497863117 on bf6679e: research recipes pass on the simulator
Compile 50497863117 (claude/v15-live-3d bf6679e) succeeded: Live3DUITests both passed (106.0 s, 53.5 s), LIVE3D-CLIP-FILES 240, LIVE3D-MOTION simulator equal to Linux (A-pose 23.4 deg, chest 4.67 deg, hips 4.3 cm, wrist 76.5 cm, max viseme 0.59), bars met. Frame 5.00 s shows the wave with hair in place; Home draws after the recording. Seen and not fixed: in handsFront on Home the two hands overlap each other in front of her belly (a round 4 pose, not this round).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3417 Stance changes every 17.5-29.5 s, not TalkingHead's 5-30 s
Decision: WeightShiftLayer's stance timer is 17.5-29.5 s on a skewed draw (WeightShiftLayer.interval (unverified)).
Why: the motion spec needs weight shifts 15-62 s apart; with a 16 s floor the seed 7 run gave a 14.65 s gap and failed weightShiftsComeEveryTwentyToSixtySeconds.
Rejected: TalkingHead's 5 s floor (5-30 s), which gives gaps below the spec's 15 s.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4568 tool","a9a9b8c5:L4575 agent","a9a9b8c5:L4536 agent","a9a9b8c5:L4816 agent"],"by":["claude-code"]} -->

## D-3418 Spring centers applied in the iPhone stage with share 0.6
Decision: Live3DStage calls Live3DSpringCenter.apply after the pose driver loads, so hair is tied to the chest and clothes to the hips, share 0.6.
Why: VRMKit 0.12 exposes setSpringBoneCenter(_:share:forJoint:); on Linux a 4 cm hip slide moved the spring tips 6.4 cm free and 2.6 cm centered.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4582 tool","a9a9b8c5:L4647 tool","a9a9b8c5:L4653 agent"],"by":["claude-code"]} -->

## D-3419 Emotion blinks wait only while a blend runs
Decision: blinks wait only while an emotion blend is running, not for the whole held emotion.
Why: a held emotion can last minutes, and pausing blinks for the whole hold would stop her blinking.
Rejected: pausing blinks for the whole held emotion.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4816 agent"],"by":["claude-code"]} -->

## F-build-3403 Motion and springcheck test run times on this PC
AmikaCore swift test --filter Motion (unverified) ran in about 77 s (first run) and 92 s (after the stance fix). `swift test` in tools/live3d/springcheck took about 625 s on its own and 806 s as the gate's springcheck step inside check_all.sh. Plan for about 10 minutes and poll for the result; the gate's AmikaCore step took about 328 s.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4530 tool","a9a9b8c5:L4576 tool","a9a9b8c5:L4685 tool","a9a9b8c5:L4722 tool","a9a9b8c5:L4703 tool"],"by":["claude-code"]} -->

## D-3420 Import Her 3D Model: which errors keep or refuse a VRM (review-52)
Decision: Only the tuner's `noSprings` keeps a VRM untuned. Any other tuner error refuses the file with one sentence and the old model stays (Live3DImportTune.swift maps errors; Live3DImport.swift wires it). A present accessor or sparse `byteOffset` that is not a non-negative integer (-1, 4.5, true, "0") is refused, and the triangle cap counts all meshes together.
Why: review-52 MUSTs on round 3: `try? SpringTuner.tune` turned every error into "keep untuned" (Live3DImport.swift:131), and invalid offsets read as 0 (VRMModelCheck.swift:157, 170-171).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4823 tool","a9a9b8c5:L4880 agent","a9a9b8c5:L4894 agent","a9a9b8c5:L4945 agent"],"by":["claude-code"]} -->

## D-3421 Import Her 3D Model: the VRM is read into memory, never mapped
Decision: The VRM file is read through a bounded read into memory and is never memory-mapped. The source audit test requires handle.read(upToCount:) (unverified) and no `.mappedIfSafe` or `.alwaysMapped` in VRMModelCheck.swift.
Why: the file could change under a mapping (header of VRMModelCheck.swift); the audit test failed at L4905 on `options: .mappedIfSafe`, and it was changed to the bounded-read check at L4913.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4905 tool","a9a9b8c5:L4913 agent","a9a9b8c5:L4919 agent"],"by":["claude-code"]} -->

## D-3422 Spring tuning cost: gate tunes one humanoid; full sample moves to the rest shard
Decision: check_all tunes only TestHumanoid (about 2 s). The full pixiv sample tune and its byte check run only in ci.yml's rest shard. The import gives the tuner a budget of about 20 s; past it the grid stops and keeps the best found so far (`Result.complete` false). The tuned 10.8 MB copy is not committed: the test re-tunes and compares a stored SHA-256.
Why: springcheck took 336.6 s on the gate (lead's message, L4823).
Rejected: committing the tuned 10.8 MB copy (repo weight).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4823 tool","a9a9b8c5:L4934 agent"],"by":["claude-code"]} -->

## F-general-3400 Swift Testing @Test(arguments:) (unverified) cannot take [Any] (unverified)
Tried: `@Test(arguments: [-1 as Any, 4.5 as Any, true as Any, "0" as Any])` with a parameter `bad: Any`. Error: `type 'Any' does not conform to the 'Sendable' protocol` (macro expansion @Test, from AmikaCore/Tests/AmikaCoreTests/VRMModelCheckTests.swift). Worked: pass a String label as the argument (`"-1"`, `"4.5"`, `"true"`, "\"0\"" (unverified)) and build the Any value inside the test body.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L4899 tool","a9a9b8c5:L4904 agent"],"by":["claude-code"]} -->

## D-3423 Live3D sample springs come from a tuning file, not a tuned copy
Decision: the Debug VRoid sample's spring choices live in tools/live3d/VRM1_Constraint_Twist_Sample_tuning.json (12 choices, with the sha256 of the tuned file they make, b3efa620d3c7faddaf309dc57a754efdba1c82c8c7b6cb251ffac83511e61775). The app applies them to the untuned sample at load (SpringTuner.apply). The 10.8 MB VRM1_Constraint_Twist_Sample_tuned.vrm was removed from git.
Why: review-52 SHOULD: 'Replace the 10.8 MB tuned copy with tuning JSON.'

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5104 agent","a9a9b8c5:L5137 agent","a9a9b8c5:L5168 tool","a9a9b8c5:L5244 agent","a9a9b8c5:L5321 agent"],"by":["claude-code"]} -->

## D-3424 Full spring re-tune runs only in ci.yml's rest shard
Decision: springcheck's Swift tests use the stored choices. The full re-tune runs only when LIVE3D_FULL_TUNE=1, in ci.yml's rest shard.
Why: springcheck took 2m25s with the full re-tune skipped (it was 336.6 s before).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5167 agent","a9a9b8c5:L5308 agent"],"by":["claude-code"]} -->

## D-3425 Lip sync: schwa maps to E; stress and length marks are rest
Decision: Viseme.of maps ə (schwa) to E (half-open), ᵻ and j to i, and ˈ ˌ ː ᵊ to rest (no mouth of their own).
Why: take sheet live-3d take 1 (HeadTTS's span rules, MIT, ideas only). The older tests that expected schwa as AI were updated to match.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5269 agent","a9a9b8c5:L5301 agent","a9a9b8c5:L5309 agent"],"by":["claude-code"]} -->

## D-3426 A gesture holds to its phrase's end; the newest gesture wins
Decision: a gesture's stroke holds to its phrase's end, at most `longestHold` 3 s past its word. A newer gesture cue fades the older one out.
Why: take sheet live-3d take 7 (gesture hold to phrase end).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5426 agent","a9a9b8c5:L5432 agent","a9a9b8c5:L5438 agent","a9a9b8c5:L5447 agent"],"by":["claude-code"]} -->

## D-3427 Idles mirror with the weight foot; weight shifts keep their own timing
Decision: a base idle repeated back to back is mirrored (she stands on the other foot). A symmetric idle (rest) is never picked twice running. Weight shifts keep their own 20-60 s timing, decoupled from the idle mirror. Idle holds are 9-22 s (test mean 15.5 s).
Why: take sheet live-3d take 5 (mirrored stances, Bates-5 holds).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5476 agent","a9a9b8c5:L5483 agent","a9a9b8c5:L5499 agent","a9a9b8c5:L5510 agent","a9a9b8c5:L5515 agent","a9a9b8c5:L5517"],"by":["claude-code"]} -->

## D-3428 Head-kick loudness peak decays only down to the current level
Decision: the loudness peak used for the head kick decays only down to her current loudness: peak = max(loudness, peak * decay). A steady voice no longer re-peaks every few frames.
Why: StageFeedTests failed with 'turned up without a new peak at frame 11' (the decay alone let a held level re-peak). Fixed; StageFeedTests 4/4 pass.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5706 tool","a9a9b8c5:L5712 agent","a9a9b8c5:L5713 tool"],"by":["claude-code"]} -->

## F-live-3d-3421 A Debug tune of the placeholder can run past the import's 20 s budget
Tried: a Debug-build test ran Live3DImportTune.run on TestHumanoid with the import's 20 s budget. The tuner returned complete: false and the test failed: 'recorded an issue at ImportTuneTests.swift:31:9: Expectation failed ... .complete → false' (21.4 s). Fix: the test passes a 600 s budget and says the budget only bounds the test; the app keeps 20 s.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5035 tool","a9a9b8c5:L5044 agent","a9a9b8c5:L5045 tool"],"by":["claude-code"]} -->

## F-live-3d-3422 springcheck timings on Linux
`swift build -c release --product springcheck` took 350.77 s. `springcheck --tune` on VRM1_Constraint_Twist_Sample.vrm took 30.98 s wall and wrote 0/36 before, 33/36 after. `swift test` in tools/live3d/springcheck took 2m25s (145 s) with the full re-tune skipped (336.6 s with it).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5130 tool","a9a9b8c5:L5138 tool","a9a9b8c5:L5308 agent"],"by":["claude-code"]} -->

## F-live-3d-3423 The 33 of 36 spring count is in-sample
The 33 of 36 turn-check count is in-sample: the tuner tunes and measures the same VRoid sample, so it does not show the bars on a new model. Her own model is tuned and measured on import.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5207 agent","a9a9b8c5:L5212 tool","a9a9b8c5:L5244 agent"],"by":["claude-code"]} -->

## F-live-3d-3424 Live3D Swift files written on Linux are not compiled yet
AmikaPhone/Live3D/Live3DClip.swift (header: 'NOT COMPILED YET'), Live3DStage.swift and project.yml were changed on Linux and are not compiled. CI's xcodebuild is the check.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5183 tool","a9a9b8c5:L5188 agent","a9a9b8c5:L5193 tool"],"by":["claude-code"]} -->

## F-live-3d-3425 Take 2: 3D mouth on recorded speech, per-sound envelope
On the Kokoro af_heart fixture (LipSync3DMeasureTests, open = any mouth weight > 0.1, 30 fps): the old global 180 ms mouth lead gave open in silence 23.9%, closed in a vowel 12.8%, closed on m/b/p 13.2%. Per-sound envelopes (rise 2d/3 before, peak d/2 in, gone 3d/2; long sounds hold and leave within 60 ms), the plan's first opening still 180 ms ahead (MOTION_SPEC 100-300 ms), m/b/p shutting the lips 0.9 and open again by their end give 3.3% / 4.4% / 85.3%, max weight 0.59 (bars 6% / 4.5% / 85%, so margins are thin). The 200 ms shape cap now applies only to holds (h, glottal stop, punctuation): a sound keeps its own length, else a 450 ms final vowel closed for 200 ms. Audio-only mouth is AmikaCore MotionAudioMouth (AIRI numbers; doc example A 0.49, I 0.078 reproduced). Commit d73f2dd.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3426 Takes 3 and 6: tone keys do not reach the phone; stage uses [face:] tags and AliveCareSource
BrainSegment tone keys stay in Bridge/brain and never reach the iPhone's 3D stage, so the stage turns the plan's [face:] tag into a MotionToneCue (MotionTone.of(face:)). Care comes from AliveCareSource.now (no new flag needed). Heard loudness goes through MotionStageFeed.hear into director.cue. VoiceKick: TalkingHead's per-frame max decay re-peaks on a steady voice; ours decays the peak only down to the current loudness, so a held level never kicks again. Commits ead821b, b8c65ed; iOS compile only by the Compile run.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3427 Take sheet round: gate exit 0, Compile 50524791844 success on e31f9eb
Takes 1-7 and review-52 fixes on claude/v15-live-3d. Gate exit 0 on d1e0764 (AmikaCore 3824 tests with 1 known issue, springcheck 19, Bridge pytest 4308 passed). Compile 50524791844 on e31f9eb: apple and core-mac success; Live3DUITests 2/2 passed; LIVE3D-MOTION: frames 240, talking 120, idle arms 169; arms from bind 58.9 deg, from A-pose 23.4 deg, drop 65.3 deg; chest pitch 4.67 deg; hips 4.3 cm; wrist talking 76.5 cm; max viseme 0.59; bars met (same as round 4: the seeded clip). The first gate run failed DeleteAllTests: the debug tuned-sample cache from 3c47f92 was an unlisted store; now listed under her3DModel and wiped by Her3DModelFiles.deleteAll.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-3429 Live-3d take 2: the 200 ms shape cap and the 180 ms mouth lead are narrowed
Decision: The 200 ms cap on a mouth shape applies only to h, the glottal stop and punctuation. The 180 ms mouth lead applies only to her first opening in a line. Each other sound gets its own envelope (rise 2d/3 before, peak d/2 in, gone 3d/2; a long sound holds and leaves within 60 ms).
Why: With the cap on every sound, a 450 ms final vowel closed for 200 ms while she was still saying it (the agent's report on take 2).
Rejected: a single global 180 ms lead with a 200 ms cap on every sound (the take sheet's original recipe).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L5986 agent","a9a9b8c5:L6013 agent","a9a9b8c5:L6332 agent"],"by":["claude-code"]} -->

## D-3430 Live-3d takes 5 and 4: weight shift and lid smoothing are not wired the way the take sheet said
Decision: The weight shift is not tied to which side her stance is on. Lid smoothing is not used for her face expressions.
Why: The weight shift tied to the stance side broke the motion spec's 20 to 60 s timing test. Lid smoothing on the face would break the blend times in the recipes.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6332 agent"],"by":["claude-code"]} -->

## D-3431 Delete All also removes the debug tuned-sample cache of the 3D stage
Decision: Live3DImport's Delete All wipes the debug tuned VRoid sample cached under Caches, and the cache is listed as a her3DModel store in DeleteAll.swift knownStoringCalls, following the Live3DClip precedent.
Why: DeleteAllTests everyStoringCallInTheAppsIsAListedStore failed with `Live3DStage.swift .write(to:` and `Live3DStage.swift FileManager.default.urls(for:` not in the known list; after the fix the test passed 24 of 24.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6179 tool","a9a9b8c5:L6206 agent","a9a9b8c5:L6212 tool"],"by":["claude-code"]} -->

## F-tests-3401 DeleteAllTests fails on any new file write in the apps that is not a listed store
DeleteAllTests everyStoringCallInTheAppsIsAListedStore fails when an app source writes files or looks up a directory and that call is not in DeleteAll.swift knownStoringCalls (around line 272). Failure text: `Expectation failed: (found.subtracting(known).sorted() → ["AmikaPhone/Live3D/Live3DStage.swift .write(to:", "AmikaPhone/Live3D/Live3DStage.swift FileManager.default.urls(for:"]) == []`. Fix: list the call under its Store and wipe it in that store's deleteAll (Live3DImport.swift Her3DModelFiles.deleteAll).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6179 tool","a9a9b8c5:L6184 tool","a9a9b8c5:L6201 tool"],"by":["claude-code"]} -->

## F-tools-3405 A background gate run given a 600000 ms timeout is killed at 10 minutes
Running `bash .github/scripts/check_all.sh` with run_in_background and timeout 600000 stopped at 10 minutes, not on a failure. The gate takes about 38 to 42 minutes (real 42m18s and 38m40s on d1e0764). Relaunch it with timeout 5400000 and poll the log for `^real`, bounded.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6086 agent","a9a9b8c5:L6129 agent","a9a9b8c5:L6168 tool","a9a9b8c5:L6255 tool"],"by":["claude-code"]} -->

## D-3432 Export compliance: ITSAppUsesNonExemptEncryption is NO (D-64800)
Decision: ITSAppUsesNonExemptEncryption is set to NO (D-64800), declared in the lead's commit 475cb1232.
Why: the lead's TestFlight fix (builds 15-21 were dropped by App Store Connect); the lead's message gives no further reason.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6372 tool","a9a9b8c5:L6382 tool"],"by":["claude-code"]} -->

## D-3433 Lead merge 475cb1232 into claude/v15-live-3d pushed without a new iOS Compile
Decision: merge the lead's 475cb1232 into claude/v15-live-3d, push as d05c6c27e with [skip ci], and do not start a new Compile. The last iOS build check stays Compile 50524791844 on e31f9eb.
Why: the merge changes nothing in the 3D code; the gate exit 0 after the merge (AmikaCore 3834 tests with 1 known issue, springcheck 19, Python 4314 passed).

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6447 agent","a9a9b8c5:L6437 tool"],"by":["claude-code"]} -->

## F-ci-3400 Full check_all gate after a lead merge takes about 45 minutes on this machine
The full gate (`bash .github/scripts/check_all.sh` with `export PATH=/opt/swift/usr/bin:$PATH`) ran 45m15s real after the merge of 475cb1232. Python: 4314 passed, 24 skipped in 576.66s. AmikaCore: 3834 tests in 687 suites passed after 425.666 s with 1 known issue. springcheck: 19 tests in 6 suites passed in 116.652 s.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6419 tool","a9a9b8c5:L6437 tool"],"by":["claude-code"]} -->

## F-ship-3400 App Store Connect drops TestFlight builds when App Intent text names an Apple product
App Store Connect refused TestFlight builds 15-21 with ITMS-90626 because an App Intent description said "iPhone". The lead's lint `.github/scripts/lint_intent_text.py` now fails on Apple product names in App Intent text. Say "phone" and "watch" instead.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L6372 tool","a9a9b8c5:L6388 agent","a9a9b8c5:L6389 tool"],"by":["claude-code"]} -->

## D-3434 Live-3d review-52 MUST 1: care keeps her body and face calm
Decision: in a care turn MotionDirector drops a tagged happy or surprised face, word-driven beats, nods, the reaction and tone cues (gated on `care` at MotionDirector.swift:138-140, 166-169, 176).
Why: crisis audit 2026-12-20 hole 13 and review-52: a `[face:happy]` tag smiled during a care hold.
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["a9a9b8c5:L6490 agent","a9a9b8c5:L6502 tool","a9a9b8c5:L6520 agent","a9a9b8c5:L6521 tool","a9a9b8c5:L6472 tool"],"by":["claude-code"]} -->

## D-3435 Live-3d review-52 MUST 2: stream care hold is set when the care event arrives
Decision: StreamRelay gets a take-once `takeCareHold()`; a crisis-kind care event arms it and the hold is set on arrival, not at the stream's end. A medical note does not arm it; one hold per turn.
Why: crisis audit hole 13: her body gestured from her words on a streamed Mac turn until the hold was set at the stream's end (StreamingRelay.swift:156, PhoneModel.swift:1545).
Rejected: not stated.

<!-- librarian {"since":"2026-12-20","evidence":["a9a9b8c5:L6570 agent","a9a9b8c5:L6575 agent","a9a9b8c5:L6580 agent","a9a9b8c5:L6585 tool","a9a9b8c5:L6596 agent"],"by":["claude-code"]} -->

## D-3436 Live-3d review-52 MUST 3: the pixiv VRoid sample is replaced by a generated test rig
Decision: `tools/live3d/make_test_humanoid.py --rig` writes `tools/live3d/TestRig.vrm` (108,296 bytes) as the Debug-only and test model, in place of pixiv's sample `VRM1_Constraint_Twist_Sample.vrm`. Its springs are tuned from `tools/live3d/TestRig_tuning.json`. The pixiv sample, its tuning file and the tuned copy are deleted from the repository. `TestHumanoid.vrm` stays byte-identical. The rig is used by the springcheck tests, the Debug `-AmikaLive3DModel rig` path, Delete All and ci.yml.
Why: the lead's MUST 3: 'The pixiv sample model is still in the springcheck tests and the Debug build ... replace it with a generated test rig, or drop it.'
Rejected: not stated. Status: done at ad59cad5f (gate exit 0); Compile 50588711173 on 01d334a7d green, Live3DUITests 2/2.

<!-- librarian {"since":"2026-12-20","updated":"2026-12-20","evidence":["a9a9b8c5:L6656 agent","a9a9b8c5:L6666 agent","a9a9b8c5:L6621 agent","a9a9b8c5:L6607 tool","a9a9b8c5:L6707 agent","a9a9b8c5:L6772 agent","a9a9b8c5:L6871 agent","a9a9b8c5:L6922 agent","a9a9b8c5:L7043 agent","a9a9b8c5:L7050 tool"],"by":["claude-code"]} -->

## F-build-3404 A mutating call inside #expect does not compile in Swift tests
Tried: #expect(!relay.takeCareHold()) (unverified) on a mutating method of StreamRelay. Error: `cannot use mutating member on immutable value: '$0' is immutable` (macro expansion #expect). Worked: assign the result first (let took = relay.takeCareHold(); #expect(!took) (unverified)).

<!-- librarian {"since":"2026-12-20","evidence":["a9a9b8c5:L6576 tool","a9a9b8c5:L6580 agent","a9a9b8c5:L6585 tool"],"by":["claude-code"]} -->

## F-live-3d-3428 Review-52 MUSTs 1-3: care calm face, stream care hold, generated TestRig replaces pixiv sample
MUST 1: MotionDirector gates the [face:] tag, beats, nods and reactions on !care (inCare); CareCalmTests (3) failed before, pass after.
MUST 2: StreamRelay.takeCareHold() is true once when the stream's care event shows a card; StreamingRelay calls SpeaksFirstPhone.turnRead(.flagged) right then, not at the stream's end. StreamCareHoldTests failed to compile first, then passed.
MUST 3: pixiv's VRM1_Constraint_Twist_Sample.vrm and its tuning were removed (D-009: not made-up). In their place, make_test_humanoid.py --rig writes tools/live3d/TestRig.vrm (108,296 bytes): the TestHumanoid body with every human bone resting at its own skewed rotation, full inverse bind matrices, colliders in node space, loose springs (hair 0.35/0.08, skirt 0.5/0.12) and all 18 presets (looks + neutral bind nothing). TestHumanoid.vrm bytes are unchanged. TestRig_tuning.json comes from springcheck --tune (7 choices). Measured on Linux: untuned 0/21 checks pass, tuned 12/21 (hair 5/9, skirt 7/12); the full re-tune takes 83 s in debug. springcheck: 19/19 pass with LIVE3D_FULL_TUNE=1. LIVE3D-MOTION linux on the tuned rig: wrist talking 81.1 cm (76.5 on the sample), other numbers the same. Debug app flag: -AmikaLive3DModel rig; the caches prefix is test-rig-tuned- (deleteAll also removes the old vroid-sample-tuned- files).

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-live-3d-3429 Review-52 Compile 50588711173 green on the test rig
Compile 50588711173 on 01d334a7d (live-3d review-52 MUSTs 1-3, after the lead merge 475cb1232): success, core-mac and apple. Live3DUITests 2/2, recorded with -AmikaLive3DModel rig (the generated TestRig.vrm). LIVE3D-CLIP-FILES 240. LIVE3D-MOTION simulator: frames 240, talking 120, idle arms 169; arms from bind 58.9 deg, from A-pose 23.4 deg, drop 65.3 deg; chest pitch 4.67 deg; hips 4.3 cm; wrist talking 81.1 cm; max viseme 0.59; bars met. Same as Linux. Not merged: the lead's newer batch53 commits (4c259e679 and others), which this round did not ask for.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-live-3d-3430 Hole 13 re-check: care arriving mid-reply clears a tagged face in 0.12 s
The Fable auditor re-checked 0988c827f: when care arrived mid-reply, a tagged happy or surprised face was still 0.59 at that moment and took 0.97 s to reach 0 (the neutral blend). The fix, in MotionDirector: on care arrival, take careAt and the shown weights; while in care, happy and surprised are capped at shown * (1 - easeInOutCubic((t - careAt) / careClear)), with careClear 0.12 s. A happy or surprised tone lets go (it is set to neutral), and pending nods and reactions are cleared. Beats and nods in progress already stopped on the first care frame. Tests: careArrivingMidReplyClearsATaggedFaceWithin150ms (happy and surprised) failed first with 50 issues (0.30 falling to 0.05 after 11.15 s), then passed; careArrivingMidReplyStopsABeatOrNodInProgress passed both before and after. Motion tests 135/135.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-live-3d-3431 Care clears every expression source within 0.12 s; no tone starts in care
review-52 at 0988c827f: a happy tone cue from before a mid-reply care hold kept her at 0.7 for about 2.4 s. The fix, in MotionDirector: on care arrival the tone layer is reset (EmoteLayer()); in care no tone cue is taken (any tone, sad included); the emotion target is neutral (not her state's own or a tagged face); and happy, sad, angry, surprised and relaxed are capped at what showed on arrival, easing to 0 over careClear (0.12 s). Pending nods and reactions are cleared; beats, nods and reactions in progress stop on the first care frame. Tests in CareCalmTests, one per source: tone cue (5 tones; failed first, 398 issues), state's own face (happy, waitingForYou, listening, sad; failed first, 174 issues), tagged face (earlier round), reaction under way (its lift, pitch and roll, stops; the glance away it started before care continues as a gaze shift, yaw, not stopped), no new tone in care (it passed before too, for happy). The take-3 test aCareTurnShowsNoHappyOrSurprised, which let sad show in care, is replaced by aCareTurnShowsNoToneAtAll.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## F-live-3d-3432 Compile 50602618026 green after care clears every expression source
Compile 50602618026 on 79dc23c53 (care clears every expression source within 0.12 s): success. Live3DUITests 2/2, LIVE3D-CLIP-FILES 240. LIVE3D-MOTION simulator: arms from bind 58.9 deg, from A-pose 23.4 deg, drop 65.3 deg; chest pitch 4.67 deg; hips 4.3 cm; wrist talking 81.1 cm; max viseme 0.59; bars met. Gate before push: AmikaCore 3844 tests (1 known issue), springcheck 19, Bridge 4314.

<!-- librarian {"since":"2026-12-20","evidence":[],"by":["agent"]} -->

## D-3437 Live-3d review-52: care suppresses sad tones too; take-3 test now expects neutral
Decision: while care holds, MotionDirector takes no tone cue at all, sad included, and her face goes to neutral within 0.12 s of care arriving, from any source (tone cue, tagged face, her state's own face, reaction). The take-3 test that let sad show in care (aCareTurnShowsNoHappyOrSurprised) is replaced by aCareTurnShowsNoToneAtAll.
Why: review-52 at 0988c827f: a happy tone cue from before a mid-reply care hold kept her at 0.7 for about 2.4 s. The lead's rule: within 0.15 s of care every expression is neutral and no new one starts while care holds.

<!-- librarian {"since":"2026-12-20","evidence":["a9a9b8c5:L7225 tool","a9a9b8c5:L7319 agent","a9a9b8c5:L7320 agent","a9a9b8c5:L7443 agent"],"by":["claude-code"]} -->
