---
title: Live 3d
type: findings
---
# Live 3d

## F-live-3d-3400 MotionDirector tuning: sway needs band-limited waves; blink-rate tests need 10 min; eyes skip a look-around
- Sway made from 1D gradient (Perlin) noise leaks power below 0.04 Hz: only 60-85% of it fell in 0.04-0.6 Hz. MotionWave fixes this: a sine at the sway frequency whose phase wanders (a 0.01 Hz noise, ±2.5 rad) and whose size swells. It passes the "over 85% of power in band" test on 15 seeds (the exact share was not printed), and it never repeats.
- Talking blinks: 14 spontaneous blinks a minute, plus the gaze-linked ones, average 26 a minute over 24 seeds. Over 3 minutes the count's noise still lands outside 20-30 now and then, so the test measures 10 minutes (23.7-29.7 over 24 seeds).
- Listening glances away last 0.6-1.6 s, against holds on the person of 2.6-5.4 s. That lands inside 70-80% on the person on 15 seeds (the exact share was not printed); the earlier 0.45-1.3 s gave 81%.
- She looks back at the person for the last 2.4 s of her turn: when that window opens, the current hold is cut short.
- The eyes counter-turn against everything the head does, except a lookAround variant's own turn, which carries the eyes with it. Other variants (stretch, hairTouch) must be counter-turned, or the gaze drifts.
- The gaze-blink test's window allows 0.35 s after a blink's end. The layer skips a request within 0.25 s of a blink's end, and the test's 10% threshold sees each blink start about 30 ms late and end about 60 ms early.

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3401 art/ is git-ignored except listed sources: bundled files can't live there
art/.gitignore ignores everything except its listed sources (D-009 privacy belt). A file the app bundles via project.yml must not live in art/. If it does, the local gate passes, because the file is on disk, but CI's fresh checkout fails at XcodeGen's "Generate project" ("missing source directory"). The 3D placeholder now lives at tools/live3d/TestHumanoid.vrm. tools/live3d/test_make_test_humanoid.py::test_git_keeps_the_file fails if git ignores it.
Why: Compile run 50416438971 failed at Generate project: art/placeholder3d/TestHumanoid.vrm was never committed, though the l

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3402 Compile 50421986304: VRMKit loads and draws the placeholder on the iOS simulator; the UI test's print lines don't reach
Run 50421986304 (claude/v15-live-3d 64c2743) was green. The iPhone build compiled VRMKit 0.9.0 and the Motion code, core-mac passed, and the Live3DUITests probe passed in 53.7 s, so the status reached "ready". The screenshot fullres-live3d-home shows the placeholder full body with flat MToon-like shading, posed by MotionDirector (arms down, one arm out). Two problems: Home's speech bubble covers her feet, and the probe text overlaps the bubble. The probe text read "motion p50 0.302 ms p95 0.730 ms", the director's own time per frame on the simulator. The test's print() lines (LIVE3D-STATUS, LIVE3D-FRAME-TIME) do not appear in the apple job's log, so the scene's frame interval was not seen: it needs an XCTAttachment, or a value read off the screenshot. Device frame rate and heat: not measured.
Why: Read from the apple job log and the decoded fullres-live3d-home screenshot of run 50421986304 (64c2743)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3403 VRMKit 0.12.0 API differs from 0.9.0
VRMKit 0.12.0 has three products: VRMKit, VRMKitRuntime and VRMRealityKit; it depends on swift-simd-compat 0.1.2. VRMEntityLoader.loadEntity() (unverified) is async and throws. Bones are looked up with VRMInstance.node(for:) (unverified), which returns a node index. Spring bones are configured through `springBoneConfiguration`, with `resetSpringBones()` after a teleport. Expression values take Float. Stage code written against 0.9.0 must be re-checked against these.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1366 agent","a9a9b8c5:L1370 agent","a9a9b8c5:L1371 agent","a9a9b8c5:L1392 tool","a9a9b8c5:L1397 tool","a9a9b8c5:L1563 agent"],"by":["claude-code"]} -->

## F-live-3d-3404 VRMKit 0.12.0 spring bones: measured bands on two models (Linux)
Measured with a harness on VRMKit 0.12.0's own spring bones (Linux x86_64; device not measured). Generated `tools/live3d/TestHumanoid.vrm` after tuning: hair lag median 167 ms (167-233), settle max 0.33 s; skirt lag 117-217 ms, settled within 0.17 s of the hips stopping; 10 simulated minutes bounded (finite, tip-to-chain ratio 1.000). Before tuning, hairBack lagged 283 ms and was stiffened to 1.3 (other hair 0.9, non-hair 1.0). On the VRoid sample `VRM1_Constraint_Twist_Sample` (22 springs, 79 joints): hair lag 50-567 ms, median 483 ms, settle max 0.85 s, outside the 100-250 ms bar; not fixed yet.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1508 tool","a9a9b8c5:L1528 tool","a9a9b8c5:L1552 tool","a9a9b8c5:L1603 tool","a9a9b8c5:L1614 tool","a9a9b8c5:L1620 agent"],"by":["claude-code"]} -->

## F-live-3d-3405 VRoid Twist sample: look expressions bind no morphs (bone lookAt); eye turns ~2.5 deg for (20,10)
pixiv's VRM1_Constraint_Twist_Sample has all 18 VRM 1.0 presets, but lookUp/Down/Left/Right bind no morph target because its lookAt type is bone; the other 13 each move morph weights (springcheck test). lookAtTarget .angles(yaw 20, pitch 10) turns the left eye about 2.5 degrees after 10 updates (its range maps are small).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3406 Compile prints 'clip-' attachments in order, up to 80, 720 px JPEG
compile.yml's Probe screenshots step now skips clip-* in the 30-shot loop and prints clip-*.png sorted, up to 80, scaled to 720 px JPEG q80, between SCREENSHOT-BEGIN/END markers (decode with .github/scripts/screens_from_log.py). Live3DUITests.testRecordsHerIdlingThenTalkingAsFrames names frames clip-live3d-NNN-tSS.SS (time since the first frame).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3407 Compile 50438564092: Live3DUITests green on VRMKit 0.12; the simulator's element screenshots give only ~0.8 fps
Run 50438564092 (6f30406), both Live3DUITests passed (load 55.7 s, clip 26.8 s). Simulator probe (read off the screenshot): frames p50 16.68 ms p95 83.79 ms; motion p50 0.225 ms p95 0.558 ms (device: not measured). Her feet now end above Home's bubble. The clip test got only 6 frames in 7.5 s (t 0, 1.40, 2.75, 4.00, 5.09, 6.28 s): XCUIElement.screenshot takes ~1.2 s each, too slow for a clip; frames need recording inside the app. A '.' in an attachment name is split by the xcresult export (clip-live3d-004-t05_0_UUID.09).

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3408 Spring tuner on pixiv's Twist sample: 0/36 -> 27/36 (Linux, 60 Hz)
Live3DTune (tools/live3d/springcheck) with the lead's grid (stiffness x{0.4..3.0} x drag {0.04..0.3}) and bars (lag 100-250 ms, 1-3 overshoots >3 mm past final rest, settled within 2 s of turn end, peak <=45% of chain) on 12 long springs x 3 turns (25 deg in 0.4 s after 3 s settle): before 0/36 (hair lag median ~350 ms, hair overshoots 0), after 27/36: hair 21/24, hips-driven tops 2/6 (lag stays 67-117 ms even at x0.4; these 2-joint cloth springs start at drag 0.05 near leg colliders), sleeves 4/6 (pitch turns barely swing them, 0 overshoots). The lead's prototype reported 20/24, 6/6, 6/6. Release tune 11.6 s, debug 268 s; deterministic on Linux (same bytes twice, debug equal to release). Tuned copy tools/live3d/VRM1_Constraint_Twist_Sample_tuned.vrm sha256 2ee98890...192d; only stiffness/dragForce changed.
Why: Measured by springcheck --tune and SpringTunerTests in this session

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3409 JSONSerialization numbers 0 and 1 pass 'is Bool' (Linux and Apple)
A JSON 0 or 1 comes back as NSNumber and 'value is Bool' is true for it, so a check that refuses Bool refused node index 0 and 1. Test the class instead: type(of: n) == type(of: NSNumber(value: true)) (__NSCFBoolean on both Foundations). Fixed in AmikaCore VRMModelCheck JSONInt.isBoolean; test missingOrDanglingBonesAreNamed covers it.
Why: VRMModelCheck refused a model whose hips were node 0 until fixed

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-live-3d-3410 Spring tuner run times on Linux
Measured: the release `springcheck` measure of a model takes about 0.57 s; `springcheck --tune` on the Twist sample takes 11.6 s in release. The debug swift test --filter SpringTuner (unverified) run takes about 268 s, mostly the tune itself. The release product build took 227 s on a cold build.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L2763 tool","a9a9b8c5:L2777 agent","a9a9b8c5:L2779 tool","a9a9b8c5:L2855 tool"],"by":["claude-code"]} -->

## F-live-3d-3411 Compile 50460761050: round 3 green; offscreen clip 240 frames, mouth visibly moves
Run 50460761050 on 278c6a1 (fix 09d1ef7): apple and core-mac success. Live3DUITests: load test passed 40.8 s, clip test passed 41.8 s. The recorder reported 'done 240 frames; talking 120; mouth open 98; written 240'; compile.yml printed LIVE3D-CLIP-FILES 240 as live3dclip/clip3d-fNNN-tNNNNNms. The VRoid sample's mouth visibly opens in the face pane (clearest at 5.0 s); mean face-pane frame-to-frame change 0.82 idle vs 1.34 talking (grey levels). Seen, not fixed: with -AmikaLive3DClip, Home's own 3D stage drew nothing in the final screenshot (it draws in the load test); cause not investigated. Earlier run 50456804705 failed on one build error in Live3DImport.swift (check(fileAt:) returns data and summary).
Why: Read from the run's log and printed frames in this session

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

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
