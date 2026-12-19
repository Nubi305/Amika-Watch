---
title: Notes from branch claude/v15-alive-body
type: branch-notes
branch: claude/v15-alive-body
---
# Notes from branch `claude/v15-alive-body`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-2700 Her full body is one AmikaCore vector scene drawn by every player and the snapshot SVG
Decision: Her full body is one AmikaCore vector scene drawn by every player and the snapshot SVG (alive-body step 1). AmikaCore builds her full body as a VScene (VectorScene.swift, BodyFigure.swift: the bust face from Shared/AmikaFace.swift ported shape for shape, same 100-unit head space and PetPalette, on a 240x480 body). AliveDirector holds a BodyLife and puts a BodyPose in every AliveFrame (breath, weight shifts, fidgets in idle/happy/waiting only, morning stretch, sleepy late night via AliveConditions.hour, lean-in while listening, attend(x:y:at:) for touch, AliveConditions.care for a flagged turn). Shared/AliveBodyView.swift draws the same scene in a Canvas at 60 fps behind FullBodySwitch (key amika.fullBody.enabled, off by default until the person's verdict). Snapshot test compares Fixtures/alive-body-rest.svg within 0.05; the preview PNG docs/previews/alive-body-step1.png is a Chromium render of that SVG. Rejected: overlaying the existing SwiftUI AmikaDrawing head on a body. Superseded in part by D-2701: the vector body is NOT her likeness and is only the fallback when no private art pack is present. The bust (AmikaAvatar) is unchanged when the switch is off.
Why: So the preview image is exactly what the apps draw, and pose, framing and care rules are tested on Linux. The person rejected the look on 2026-12-16 (L600).

<!-- librarian {"since":"2026-12-16","updated":"2026-12-16","evidence":["f14b39fe:L600 person","f14b39fe:L625 person","f14b39fe:L638 agent"],"by":["agent","claude-code"]} -->

## F-tests-2700 restSnapshotMatchesTheCommittedOne fails after each body drawing change until the fixture is rewritten
After any change to the body drawing, `restSnapshotMatchesTheCommittedOne` fails (AliveBodyTests.swift:230, Expectation failed: (Self → AliveBodyTests).sameWithin(...) (unverified)). Worked: write the SVG with AMIKA_BODY_PREVIEW=<path> (unverified) set, copy it over `AmikaCore/Tests/AmikaCoreTests/Fixtures/alive-body-rest.svg`, then rerun `swift test --filter AliveBodyTests`.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L256 tool","f14b39fe:L293 tool"],"by":["claude-code"]} -->

## F-tests-2701 Editing sources while check_all runs makes that gate run invalid
An AmikaCore source edit made while `bash .github/scripts/check_all.sh` was running made that run invalid. Fix: stop the run (TaskStop on task b9p1f03vf), run the targeted tests, then start a clean gate run.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L470 tool","f14b39fe:L476 agent","f14b39fe:L477 agent"],"missed":["2026-12-17 known_failure"],"by":["claude-code"]} -->

## F-tools-2700 `swift test --filter "Alive body"` runs no tests; filter by the type name
Tried: `swift test --filter "Alive body"` (the suite's display name with a space). Result: `Test run with 0 tests in 0 suites passed after 0.001 seconds.` Worked: `swift test --filter AliveBodyTests` (type name) ran the suite.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L217 tool","f14b39fe:L226 tool"],"by":["claude-code"]} -->

## D-2701 Full body: her real likeness comes from the private art pack (D-009), moved by the body rig; the vector body is only the
Verdict on alive-body step 1 (docs/previews/alive-body-step1.png): the vector body is not her likeness. Chosen path (agent's recommendation, the person said do what is best): the full body is made the D-008/D-009 way, privately from the reference photo (Animagine XL 4.0 + IP-Adapter, free, one image first, shown only to the person, never in git), split into body-part layers by the art tools, and moved by AliveDirector's BodyLife through an additive 'body' rig in the amika-alive manifest (bones and pivots per part). Workers build and test the rig, tools and player on the neutral stand-in only; the lead (or the person's PC) runs the private generation. The vector body stays as the fallback when no pack is present, as the drawn face does today.
Why: The person, 2026-12-16, on the Step 1 preview: the vector design does not look like the person she must resemble; 'Let's

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-art-2700 See-through layer split runs only on the PC with an NVIDIA GPU
art/seethrough.py (See-through, shitagaki-lab, SIGGRAPH 2026) splits one anime portrait into up to 23 depth-ordered inpainted layers and saves a PSD for Anime2.5DRig. It needs an NVIDIA GPU: the authors' README gives about 12-16 GB VRAM at 1280 px in bf16, about 10 GB with group offload, roughly 1.5x slower (their figures; not measured here). On CPU it is not measured (--allow-cpu to try). Never run it through its Hugging Face Space or ModelScope demo, which would upload the portrait (D-009).

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L657 tool"],"by":["claude-code"]} -->

## F-tools-2701 Messages to other sessions are refused from a cloud session attached to an owner's computer
Tried: mcp__claude-code-remote__send_message to tell the lead session the alive-body Step 1 result. Error: "non-retryable (elevated_session_untrusted_device): a message from a cloud session into one that has or had one of its owner's computers attached ... this one may not." Nothing was sent. Worked instead: the result went into the commit subject and into the final reply to the person, who can forward it.

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L568 tool","f14b39fe:L578 agent"],"missed":["2026-12-18 known_failure","2026-12-17 known_failure"],"by":["claude-code"]} -->

## D-2702 Full-body art rig: manifest body section, parts moved by BodyJoints with turn, stretch and shift
An art pack's manifest may carry an optional body section (art/MANIFEST.md 'Body'): canvas joints plus parts, each on a bone. AmikaCore BodyRig.swift: BodyJoints.posed(frame) is the single joint solve; BodyRig.transform turns each limb about its root, stretches it along itself (front-on knee foreshortening) and moves its root; head and torso copy the drawn head and upper-body transforms exactly; tails swing about ties and follow the head; skirt swings about the waist; bodyDrawList puts face patches on the head. AliveBodyView draws it when the pack has a body and every image loads, else the vector body. art/bodyrig.py cuts one standing picture plus joints into parts (nearest-bone assignment, round overlap). Rejected: a mesh-warp rig (more art-side work, no gain until real art exists).
Why: The person wants her to look like their girlfriend; only the private pack has her likeness (D-009, D-2701), so the engin

<!-- librarian {"since":"2026-12-16","evidence":[],"by":["agent"]} -->

## F-art-2701 art/.gitignore allow-lists sources: new art files are ignored until listed
The art folder's `art/.gitignore` ignores everything (`*`) except the names it lists with `!`. A new `art/bodyrig.py` and `art/test_bodyrig.py` were ignored (`git check-ignore -v` shows `art/.gitignore:3`) until `!bodyrig.py` and `!test_bodyrig.py` were added. Any new art source needs its own !name (unverified) line.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1110 agent","f14b39fe:L1120 tool","f14b39fe:L1124 agent","f14b39fe:L1125 agent","f14b39fe:L1126 tool"],"by":["claude-code"]} -->

## F-art-2702 art/MANIFEST.md json blocks are parsed by the art test
art/test_groups.py::test_every_manifest_md_example_is_valid (unverified) parses every ```json block in `art/MANIFEST.md`. A `body` example fenced as json failed the art pytest with a JSON decode error (the text started with a bare `"body": {`), which failed the full gate. Fence non-JSON examples as ```text.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1046 tool","f14b39fe:L1051 agent","f14b39fe:L1052 tool","f14b39fe:L1062 agent"],"by":["claude-code"]} -->

## F-build-2700 Swift closures with explicit arguments cannot use $0
In BodyRigTests.swift a closure with explicit arguments used `$0` and failed with `error: anonymous closure arguments cannot be used inside a closure that has explicit arguments; did you mean 'p'?` (BodyRigTests.swift:175). Name the parameter instead ({ f in ... } (unverified)).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L889 tool","f14b39fe:L899 agent"],"by":["claude-code"]} -->

## D-2703 Alive-body step 2: painted full body as raster target phone-full; vector body only the fallback
Full body is a raster pack target 'phone-full' (art/alive.py FULL_TARGETS, not in TARGETS): 1080 wide, height from the figure (full_body_box, 6% above hair), full_body {head_top_y, waist_y, feet_y}, source_box, optional skirt group (follow 0, sway_deg <=6, sway_pivot). AmikaCore: AliveManifest.fullBody, torsoStretch (0.25 of breath above waist), neckRise from waist, placement(for:frame:) (skirt follows BodyPose.skirtSwing/10), PhoneHomeLayout.fullBodyFrame. Apps: AliveArtLibrary.fullBody (strict load, never a bust fallback), AliveComposite torso in two halves at the waist, AliveBodyView shows the pack else the vector body; switch turns on once when such a pack is installed. Arms out of scope (need clips). The joint rig of D-2702 stays as an unused alternative.
Why: The person called the vector preview 'a third grader' and approved a painted full body (relayed by the lead, 2026-12-17)

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-2704 Alive-body step 3: bone turns clamped; a Python renderer is checked against the Swift frames
Decision: each bone's turn from rest is clamped (upper arm ±35°, forearm ±70° from the upper arm, head ±12°) so a rigid painted arm never flips. Face patches ride the head part's transform, with a test. A Python renderer (art/bodyrig.py) matches BodyRig.transform frame for frame, with a parity test against Swift numbers, so the lead can preview packs privately as the app draws them. Ranges go in docs/ALIVE.md. Push only to claude/v15-alive-body, with [skip ci], never force-push.
Why: the lead's instruction for step 3, so a rigid painted arm never flips and the lead can preview packs privately.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1559 tool"],"by":["claude-code"]} -->

## F-build-2701 AliveManifest.swift CodingKeys: a case list line without a trailing comma fails the build
Tried: a CodingKeys edit that put `case fullBody = "full_body" sequences, emotions, credits` on one line after `layers,`. Result: `error: expected identifier after comma in enum 'case' declaration` and `consecutive declarations on a line must be separated by ';'` from swift build. Worked: one `case` per line (case schema, ... layers, sequences, emotions, credits (unverified) then `case fullBody = "full_body"`), after which `swift build` printed `Build complete!`.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1365 tool","f14b39fe:L1370 tool","f14b39fe:L1375 tool"],"by":["claude-code"]} -->

## D-2705 Body rig turn limits and the Python renderer (alive-body step 3)
Painted parts are limited from rest: upper arm ±35°, forearm and hand ±70° from the (limited) upper arm, head and twin tails ±12° (taken back about the moved neck); legs, torso unlimited; the drawn vector body is not limited. art/bodyrig.py has part_transform/drawn_patches/draw_list/render mirroring AliveManifest.BodyRig.transform and bodyDrawList; parity is checked against AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json (BodyRigFrames JSON written by BodyRigFramesTests with AMIKA_BODY_RIG_FRAMES=/abs/path). Refresh that fixture after any rig change.
Why: Lead's step 3: a rigid painted arm must never flip; the lead previews private packs exactly as the app draws them.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-tests-2702 Body rig parity fixture: keyNotFound until regenerated with AMIKA_BODY_RIG_FRAMES
BodyRigTests `theCommittedFramesAreWhatTheRigDrawsNow()` (BodyRigTests.swift:299) fails if the fixture file lacks keys the decoder needs. Tried: a hand-built frames JSON at AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json with only frames/rest/rig; error: `keyNotFound(CodingKeys(stringValue: "rig", intValue: nil)`. Then with the rig keys added: keyNotFound(... "skeleton_waist" ...) (unverified), then keyNotFound(... "layers" ...) (unverified). Worked: generate the file from the test with AMIKA_BODY_RIG_FRAMES=/abs/path swift test --filter "BodyRig" (unverified) and copy it to the fixture path; then `swift test --filter "BodyRig"` passes. Refresh after any rig change.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1686 tool","f14b39fe:L1721 tool","f14b39fe:L1774 tool","f14b39fe:L1773 agent"],"by":["claude-code"]} -->

## F-tools-2702 Art Python tests run with the bridge venv
Run the art renderer tests with `amika-watch-bridge/.venv/bin/python -m pytest -q -p no:cacheprovider art/test_bodyrig.py` from the repo root (result: 15 passed in 2.55s).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1800 tool","f14b39fe:L1794 agent"],"by":["claude-code"]} -->

## D-2706 Skinned arms: one image per arm, linear blend skinning, inverse stepped in the start bone's frame (alive-body step 4)
Bones arm_left/arm_right (AmikaCore ArmSkin.swift): torso/upper/forearm weights by arc along shoulder→elbow→wrist (torso fade 16 px, elbow blend ±34 px, smoothstep); angles shoulder −45…+20 (negative = away from body), elbow 0…+100, zero = painting. Inverse: 3 starts, 12 steps p ← p + 0.85·M⁻¹(q − T(p)), residual < 0.75, opaque, prefer more forearm weight. Drawn by AmikaPhone/Pet/ArmSkin.metal via GraphicsContext layerShader on iPhone/Mac; watchOS has no SwiftUI shaders, draws unbent with torso. .github/scripts/metal_toolchain.sh added to app builds (Xcode 26 separate Metal toolchain). Parity fixtures: Fixtures/arm-skin.json (AMIKA_ARM_SKIN=/abs) and body-rig-frames.json (right arm skinned).
Why: Person on the rigid preview: 'Better but the arms are cut off'; the lead's spec. The plain fixed-point step missed 3.2%

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## D-2707 App workflows fetch the Metal toolchain only when it is missing
Decision: each workflow that builds the apps runs `.github/scripts/metal_toolchain.sh` in its install step (art-proof.yml, ci.yml, compile.yml, ipa.yml, mac-app.yml, mind.yml, testflight.yml, unwired.yml). The script compiles a one-line shader and downloads the Metal component only when that fails.
Why: Xcode 26 ships the Metal toolchain as a separate component that a runner's Xcode may not have (the worker's stated reason for the skinned-arm shader, L2122-L2148).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2122 agent","f14b39fe:L2148 agent","f14b39fe:L2154 tool","f14b39fe:L2158 agent"],"by":["claude-code"]} -->

## F-art-2703 SwiftUI GraphicsContext.Filter.layerShader is unconfirmed
A web search for SwiftUI layer shaders on watchOS returned the WWDC26 session 322 about layer shaders, but nothing confirming `GraphicsContext.Filter.layerShader`'s existence, signature or availability. The drawing call in BodySprites.draw (Shared/AliveBodyView.swift) and the claim that watchOS has no SwiftUI shaders are unverified until a Compile on the Apple SDK runs.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1971 tool","f14b39fe:L2334 agent"],"by":["claude-code"]} -->

## F-build-2702 check_all's evals step fails on a binary older than a comment-only source edit
check_all.sh's evals step failed with `AssertionError: /home/user/Amika-Watch/AmikaCore/.build/debug/amika-phone-turn is older than /home/user/Amika-Watch/AmikaCore/Sources/AmikaCore/ArmSkin.swift: rebuild it (cd AmikaCore && swift build --product amika-phone-turn)`. The source edit had only changed a comment, and `swift build --product amika-phone-turn` printed `Build of product 'amika-phone-turn' complete!` without relinking (binary timestamp unchanged). What worked: `rm .build/debug/amika-phone-turn`, then the rebuild, then the gate rerun passed (evals 411 passed).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2250 tool","f14b39fe:L2279 agent","f14b39fe:L2285 tool","f14b39fe:L2290 agent","f14b39fe:L2302 tool"],"by":["claude-code"]} -->

## D-2708 Her arm gestures are drawn key-pose clips, not procedural motion
Decision: each gesture (hand to chest, touching hair, hand at chin, wave) is a clip of 4 to 6 drawn key poses, each held 2 or 3 frames at 24 fps, riding her torso. While a clip plays it takes the place of that arm's layer, crossfading in and out. Clips are chosen from her mood and talk. Tests use made-up sprites only.
Why: the lead's step 5 instruction, gesture clips drawn as key poses (docs/research/POSE_RULES.md, commit d533584f).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2353 agent","f14b39fe:L2358 agent","f14b39fe:L2369 tool","f14b39fe:L2419 agent","f14b39fe:L2435 agent"],"by":["claude-code"]} -->

## D-2709 Her weight shifts follow contrapposto rules
Decision: the hip rises on the weight leg while the shoulders tilt the other way, the relaxed knee bends, shifts are slow and never symmetric (every 2 to 4 s), and every gesture rides a weight shift. Reported in docs/ALIVE.md.
Why: the lead's step 5 instruction, from the pose rules docs/research/POSE_RULES.md on the lead (commit d533584f).
Rejected: not stated.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2353 agent","f14b39fe:L2369 tool","f14b39fe:L2387 agent","f14b39fe:L2441 agent"],"by":["claude-code"]} -->

## D-2710 Gestures are drawn clips over the arm; contrapposto shoulders tilt against the hip
Gesture clips (manifest 'gestures': name, side, frames {file,x,y,width?,height?,hold}, fade_in, fade_out, loop_from) play at 24 fps forward/hold/backward, ride the torso and replace that side's arm parts with a crossfade (AmikaCore BodyGesture.swift, bodyDrawList; art/bodyrig.py play_clip). BodyLife: weight shifts every 2-4 s, share 0.55-1, never back to 0; torsoRoll = +torsoLean*w (shoulder over the weight leg drops; sign flipped in step 5); gestures and arm fidgets call ride() so they move the weight and hold it until they end. Torso lean to the relaxed side not done (rigid torso meets the skirt).
Why: Step 5 of alive-body, from the lead's D-599 and POSE_RULES.md

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-2704 art/testgroups.py testeverymanifestmdexampleisvalid runs json.loads on every json block in…
art/test_groups.py test_every_manifest_md_example_is_valid runs json.loads on every ```json block in art/MANIFEST.md and asserts validate_manifest passes. A new gestures snippet tagged ```json (starting with "gestures": [) made the test fail (FAILED art/test_groups.py::test_every_manifest_md_example_is_valid - json.dec...). Fix that worked: make the fragment a plain ``` block with no json tag; the test then passed (1 passed, 69 deselected).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2689 agent","f14b39fe:L2691 tool","f14b39fe:L2696 agent","f14b39fe:L2697 tool","f14b39fe:L2708 tool"],"by":["claude-code"]} -->

## D-2711 Gestures are whole-figure clips with her live head on top; painted arms only sway
Supersedes the arm-sprite part of D-2710. Manifest 'clips': name (wave, chest, hair, chin, shrug, hips, clasped), frames {file, hold}, canvas, neck_track {x,y,angle} per frame, fade_in, fade_out, feather (default 12). While one plays: idle body whole underneath during the fade-in, then hidden; the clip frame over the canvas; the body's head parts and face on top with their neck on the frame's neck point (lerped from the idle head by the fade), bottom edge feathered. BodyCue (greeting, touched, thanked, shy, teased, playful, thinking, askBack, dontKnow) from BodyCue.of(heard:reply:), state thinking and attend(); at most one clip every 20-40 s, cue waits 3 s, none in care or calm. Skinned arms clamped as drawn to shoulder -6..+4, elbow 0..10. Contrapposto unchanged. Pushed as 9b160eff on claude/v15-alive-body (check_all exit 0; AmikaCore 3451 tests in 633 suites). Not compiled for iPhone or Mac (Xcode only); frame time not measured; no clip pack yet, so she plays none.

<!-- librarian {"since":"2026-12-17","updated":"2026-12-17","evidence":["f14b39fe:L3122 agent","f14b39fe:L3157 tool","f14b39fe:L3169 tool"],"by":["agent","claude-code"]} -->

## F-art-2705 AliveManifest clips need body set first
Decoding a manifest with `clips` fails validate() with `missing("clips")` when no `body` is set, so the clips must be attached after the body. Tried: putting `clips` in the same JSON as the body in BodyRigFramesTests.manifest(); 8 tests failed with `Caught error: missing("clips")`. Worked: decode the body first, then decode the clips array into m.clips and call validate().

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3009 tool","f14b39fe:L3017 agent","f14b39fe:L3018 tool"],"by":["claude-code"]} -->

## D-2712 Alive clip frames are decoded per draw within a byte cap; a missing clip frame holds the last good frame
Decision: clips are not held in memory whole. Each draw decodes the current frame plus the next few into a byte-capped cache, drops frames already played, and clears on a clip change or memory warning. A frame that will not decode keeps the last good frame. ArtPack drops any clip whose frames are missing on load.
Why: the lead's review: "a clip is up to 240 full-canvas frames and must never sit in memory whole"; "A missing clip frame flips the whole figure to the vector body for that frame: hold the last good frame instead, and have ArtPack check that referenced files exist on load."

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3196 agent","f14b39fe:L3302 agent","f14b39fe:L3309 agent"],"by":["claude-code"]} -->

## F-art-2706 No symbol `careEpisode` exists; the care state is the ledger's careHold
The lead's review asked for care in the apps via a `careEpisode`. A search of both the worker branch and origin/claude/epic-brown-wgr4lg found no such symbol. The ledger's care state is SpeaksFirstLedger.careHold (unverified) (AmikaCore/Sources/AmikaCore/SpeaksFirst.swift), read by AmikaPhone/Interaction/HeartRelay.swift through `book.ledger.careHold`, and the book is `SpeaksFirstPhone.book` (SpeaksFirstBook). Use careHold for the alive-body care source.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3221 agent","f14b39fe:L3222 tool","f14b39fe:L3236 agent","f14b39fe:L3237 agent","f14b39fe:L3238 tool","f14b39fe:L3241 agent"],"by":["claude-code"]} -->

## F-tools-2703 A merge of the lead branch is refused while memory/.records.jsonl has local changes
Tried: `git merge --no-edit origin/claude/epic-brown-wgr4lg` on the worker branch. Error: "error: Your local changes to the following files would be overwritten by merge: memory/.records.jsonl Please commit your changes or stash them before you merge. Aborting. Merge with strategy ort failed." Worked: commit the memory/ folder first (git add memory && git commit -m "Notes: alive-body [skip ci]" (unverified)), then run the merge; it completed cleanly.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3210 tool","f14b39fe:L3215 agent","f14b39fe:L3216 tool"],"by":["claude-code"]} -->

## D-2713 Alive-body step 5c: care, clip cache, head blend, arm reach (lead's review)
Care for the body comes from SpeaksFirstLedger.careHold on the iPhone (the review's careEpisode does not exist), refreshed at screening via AliveCareSource; the Mac reads its last reply's care notice. Clip frames go through ClipFrameCache (AmikaCore, 64 MB, frame + 3 ahead, played dropped, last good held) behind AliveClipCache, emptied at clip end, reload and memory warning; ArtPack drops clips missing a frame file. The head on a clip blends by angle and neck point. A skinned arm's layer is clipped to ArmSkin.reach. Thinking cues the chin after 1.5 s.
Why: The lead's Opus review of steps 4-5b: MUST care in apps, MUST bounded clip memory, MUST a Compile.

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-build-2703 AmikaCore swift test filter accepts alternation
Run from AmikaCore/ on Linux after `export PATH=/opt/swift/usr/bin:$PATH`: `swift test --filter "BodyClip|BodyRig|ArmSkin|Alive|ArtPack"` ran 161 tests in 21 suites and all passed.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3568 tool"],"by":["claude-code"]} -->

## F-build-2704 Alive-body Compile 50119673724: preparingForDisplay() is unavailable on watchOS
Compile 50119673724 on claude/v15-alive-body at 975fe41d: apple failed with `/Users/runner/work/Amika-Watch/Amika-Watch/Shared/AliveBodyView.swift:230:31: error: 'preparingForDisplay()' is unavailable in watchOS`, which broke the iPhone, Watch and device builds (core-mac passed). Fixed in 6aaf8c3e so the call no longer compiles on watchOS.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3759 tool","f14b39fe:L3765 agent"],"by":["claude-code"]} -->

## F-build-2705 AliveConditions is not in scope in AmikaPhoneApp.swift
Compile 50123752469 on claude/v15-alive-body at 6aaf8c3: `AmikaPhone/AmikaPhoneApp.swift:26:37: error: cannot find 'AliveConditions' in scope`. Worked: `SpeaksFirstPhone.careHolds` in AmikaPhone/Interaction/HeartRelay.swift (a static var returning `AliveConditions.care(ledger: book.ledger)`), which `AliveCareSource.reading` now calls; fixed in 21e11114. Watch and core-mac built in that run.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3786 tool","f14b39fe:L3792 agent","f14b39fe:L3798 agent"],"by":["claude-code"]} -->

## F-ci-2700 compile.yml cancels the run in progress on the same ref
compile.yml has concurrency: group: compile-${{ github.ref }} (unverified) with `cancel-in-progress: true`, so a new dispatch or push on the same branch cancels the run already going. Run 50126368217 (claude/v15-alive-body at 21e11114) was cancelled at 15 minutes with no failed step (apple and core-mac, 18:28:13 to 18:43:15 UTC), which fits the no-runner cancellation in F-ci-175.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3825 tool","f14b39fe:L3831 tool"],"by":["claude-code"]} -->

## F-tests-2703 Speaks-first source pin expects the one-line onScreened wiring
Gate stage AmikaCore swift test failed (3458 tests, 2 issues incl. 1 known) at SpeaksFirstDeliveryTests.swift:323:9 in `eachEntryEndsWhereTheHoldIsTold`: Expectation failed: (app → "// NOT COMPILED YET ... (unverified). The test reads the app source and expects model.onScreened = { [weak model] id, _, screened in SpeaksFirstPhone.screened(...) } (unverified) on one line. Worked: keep that line as it was and move `AliveCareSource.refresh()` into `SpeaksFirstPhone.screened` in HeartRelay.swift; the rerun passed (EXIT 0, 3458 tests).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3666 tool","f14b39fe:L3669 tool","f14b39fe:L3680 agent","f14b39fe:L3685 agent","f14b39fe:L3697 agent","f14b39fe:L3703 tool"],"by":["claude-code"]} -->

## D-2714 Her decoded pack images are cleared on a memory warning too
Decision: AliveImageCache is emptied on a memory warning as well as AliveClipCache, with a hosted iPhone test of the clear (AliveMemoryWarningTests.swift).
Why: the lead's review of step 5c asked for it: "clear it on the memory warning too (same observer as AliveClipCache in AliveBodyView.swift:254), with a test of the clear."

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L3939 agent","f14b39fe:L3956 agent","f14b39fe:L3962 agent"],"by":["claude-code"]} -->

## F-ci-2701 The BODY-FRAME-TIME line is missing from the Compile job log
AliveBodyUITests.testHerFullBodyFrameTime prints BODY-FRAME-TIME simulator ... (unverified) with print(), but the apple job log of Compile 50193473720 (e15ea611) has no such line; grepping the log for the frame-time text returned nothing. The test passes its own bars (at least 300 frames, p95 under 33.3 ms), so the pass is the only frame-time evidence. Exact number not measured; device not measured.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L3887 tool","f14b39fe:L3893 agent","f14b39fe:L3895 tool"],"by":["claude-code"]} -->

## D-2715 Alive-body step 6: Import Her Art on the iPhone from a pack zip
AmikaCore ArtPackZip (plain-Swift zip reader + RFC 1951 inflate, CRC-32) and ArtPackImport (every entry checked from the listing before writing: layers/<target>/<plain name> only, no links/hidden/../absolute, <=2000 files, <=150 MB; each manifest via AliveManifest.decode and every drawn file incl. clip frames required; staged one file at a time; ArtPackStore.commit switches whole; one sentence per problem). ArtPackStore now keeps phone-full (ArtPackIndex.keptTargets) and records ArtPackInstalled.source; a pack from a file is left alone by the Bridge sync. Finder-made zips (__MACOSX) are refused per the review's no-hidden-files rule.
Why: The lead's step 6: phone-first, the iPhone could get art only through the Mac's Bridge.

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-2707 ArtPackIndex.knownTargets left out phone-full
AmikaCore/Sources/AmikaCore/ArtPack.swift:60 built knownTargets from [AliveManifest.phoneTarget] plus the Watch targets only, so the pack store and BridgeClient could not hold the phone-full target (her whole body) even though AliveManifest.phoneFullTarget exists. Found while planning Import Her Art; the import path keeps phone-full through ArtPackIndex.keptTargets (D-2715).

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4102 agent","f14b39fe:L4104 tool","f14b39fe:L4353 agent"],"by":["claude-code"]} -->

## F-art-2708 Pack zips from real tools import (zip -r and Python zipfile)
A pack zip made by zip -r -X (unverified) and by Python's zipfile (ZIP_DEFLATED) from art/proofpack.py output imports with ArtPackImport. Checked by ArtPackImportRealZipTests, which reads paths from AMIKA_IMPORT_ZIPS (colon-separated) and runs only when that is set; it is not run in the gate.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4268 agent","f14b39fe:L4279 agent","f14b39fe:L4286 agent","f14b39fe:L4287 tool"],"by":["claude-code"]} -->

## F-build-2706 AmikaCore test: #expect with a throwing call needs try on the expression
Tried: `#expect(full.body != nil && full.clips?.count == (try BodyRigFramesTests.manifest()).clips?.count)` in AmikaCore/Tests/AmikaCoreTests/ArtPackImportTests.swift. Error from `swift test`: `error: operator can throw but expression is not marked with 'try'`. Worked: hoist the throwing call to its own line (`let clipCount = try BodyRigFramesTests.manifest().clips?.count`) and compare the value inside #expect.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4229 tool","f14b39fe:L4233 agent","f14b39fe:L4238 tool","f14b39fe:L4242 agent"],"by":["claude-code"]} -->

## F-ci-2702 Alive-body memory-warning change: Compile 50218437419 green on d3f2cad0
Compile run 50218437419 on claude/v15-alive-body at d3f2cad0 finished success: apple and core-mac both green. The core-mac probe `-only-testing:AmikaPhoneTests/AliveMemoryWarningTests` passed testAMemoryWarningEmptiesBothCaches (0.027 s). The branch then carries the notes commit at 1e500693.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4030 tool","f14b39fe:L4034 agent","f14b39fe:L4040 tool"],"by":["claude-code"]} -->

## F-tests-2704 JSONEncoder key order is not stable between runs
A test that built the same pack zip twice with JSONEncoder() got different pack versions (the version is a hash of the manifest bytes), so `aMadeUpPackImportsWholeAndHerBodyAndClipsLoad` failed at ArtPackImportTests.swift:159. Worked: set encoder.outputFormatting = .sortedKeys for every manifest the test encodes.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4243 tool","f14b39fe:L4254 agent","f14b39fe:L4255 agent","f14b39fe:L4256 tool"],"by":["claude-code"]} -->

## D-2716 Import Her Art refuses Finder-made zips and zip64 archives
Decision: the iPhone import refuses any zip with an entry under `__MACOSX/`, a hidden file, encryption, zip64, more than 2,000 files, or more than 150 MB unzipped, and changes nothing. Why: the review said no hidden files, and `art/MANIFEST.md` says to zip from a terminal (`zip -r pack.zip layers`). Offered, not done: silently skip `__MACOSX/` and `.DS_Store` if the user wants Finder zips to work.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4503 agent"],"by":["claude-code"]} -->

## F-build-2707 Watch device build (arm64_32): Int is 32 bits, so 32-bit zip literals overflow
Compile 50366291311 on claude/v15-alive-body at 5cb029c3: apple failed on the real-Watch device build (arm64_32) with `/Users/runner/work/Amika-Watch/Amika-Watch/AmikaCore/Sources/AmikaCore/ArtPackZip.swift:60:71: error: integer literal '4294967295' overflows when stored into 'Int'` (also lines 60:49, 60:28, 44:67, 44:42). Core-mac passed. Linux tests did not catch it. Fixed at 4a9c3ede: sizes and offsets are read as UInt32 and converted with Int(exactly:), and offset arithmetic is done in Int64. Compile 50369892561 on 4a9c3ede was green.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4430 tool","f14b39fe:L4446 agent","f14b39fe:L4488 tool","f14b39fe:L4503 agent"],"by":["claude-code"]} -->

## F-build-2708 Whole-package release swift test is too slow to wait on here
On this Linux PC, swift test -c release --filter ArtPackImportRealZipTests (unverified) in AmikaCore/ was still compiling the whole package after about 20 minutes, so it was stopped with TaskStop. Timing was done on the debug build instead (`swift build --build-tests`, then swift test --skip-build --filter ArtPackImportRealZipTests (unverified)), which gave the 40 MB pack import time of 11.6 s (unoptimized Linux only; phone not measured).

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4364 tool","f14b39fe:L4370 agent","f14b39fe:L4373 agent","f14b39fe:L4379 tool"],"by":["claude-code"]} -->

## D-2717 Clip front occluder is cached with its frame
Decision: a clip frame may name a `front` image (a hand over her head), drawn after her head. The clip cache keys on the frames, so a frame's front loads and is held with the frame, and both count toward the 64 MB cap. If the front will not decode, the frame is not shown and the last good frame stays. In the code: BodyClip.Frame.front (optional plain PNG, clip canvas size) is drawn last in bodyDrawList, after head parts and face patches, at the frame's rect and opacity; problem() checks the name; keepingClips and ArtPackImport.drawnFiles require it; art/bodyrig.py mirrors it.
Why: the lead's cross-session request: the clip's frame must not show without its front, and a clip whose front file is missing is dropped whole like a missing frame.
Rejected: not stated.

<!-- librarian {"since":"2026-12-18","updated":"2026-12-18","evidence":["f14b39fe:L4527 agent","f14b39fe:L4568 agent","f14b39fe:L4588 agent","f14b39fe:L4608 agent"],"by":["claude-code"]} -->

## F-ci-2703 Compile 50379403103 on claude/v15-alive-body at 525b2a88 never started: no macOS runner acquired
Compile 50379403103 (compile.yml, claude/v15-alive-body at 525b2a88) was cancelled at 20:28 to 20:30 UTC on 2026-12-18 with no steps run. Both apple and core-mac said: 'The job was not acquired by Runner of type hosted even after multiple attempts. Due to capacity constraints, jobs targeting macOS arm64 runners may experience longer queue times.' Three other branches' Compiles were queued at the same time. The agent did not redispatch while the runners were jammed (R-011); the app-side changes in Shared/AliveBodyView.swift and AliveMemoryWarningTests are not compiled on macOS yet.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4764 tool","f14b39fe:L4782 tool","f14b39fe:L4788 agent","f14b39fe:L4789 tool"],"by":["claude-code"]} -->

## F-tests-2705 alive-body clip front layers: Linux gate and art tests pass on 525b2a88
`bash .github/scripts/check_all.sh` exit 0 on claude/v15-alive-body at 525b2a88: AmikaCore swift test 3468 tests in 637 suites passed with 1 known issue; the focused Swift run (171 tests) and art/test_bodyrig.py (24) passed. The draw-list fixture (Fixtures/body-rig-frames.json) was regenerated; the first fixture run failed against the stale copy as expected. Phone and Watch compile and device frame time are not measured.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4672 agent","f14b39fe:L4723 tool","f14b39fe:L4735 tool"],"by":["claude-code"]} -->

## D-2718 Clip frames carry an optional front occluder drawn after the live head
BodyClip.Frame.front (optional plain PNG, clip canvas size) is drawn last in bodyDrawList, after head parts and face patches, at the frame's rect and opacity; problem() checks the name; keepingClips and ArtPackImport.drawnFiles require it; ClipFrameCache loads it with its frame and counts its bytes; art/bodyrig.py mirrors it.
Why: Lead's request 2026-12-18: hands at hair/chin must show in front of her face

**Retired 2026-12-19:** Same decision as D-2717; its details were merged into D-2717 (lead's ruling: keep the older id).

<!-- librarian {"since":"2026-12-18","updated":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-2719 Her face takes the Watch's mic level as listening cues
Decision: the Watch's mic level (WatchViewModel.setMicLevel) is also sent to AliveCue.hear(level:), so every face on screen nods after the person's pauses and readies to answer when they stop.
Why: MOTION_SPEC's listening cues need the person's loudness; the Watch is the only listen path with a level (the iPhone and Mac have none wired).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5458 agent","f14b39fe:L5425 agent","f14b39fe:L5426 agent"],"by":["claude-code"]} -->

## D-2720 Video clips: the phone importer takes .mov; the Watch keeps PNG clips
Decision: ArtPack.isSafeName accepts .mov so the iPhone importer can take HEVC-alpha video clips (decoded per draw, live head on top); the Bridge's Watch packs stay PNG-only. Tests use a made-up tiny file, never real art.
Why: the lead's cross-session request for alive-body step 7b: "The importer accepts .mov ... The Watch keeps PNG clips."

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L4900 tool","f14b39fe:L5498 agent"],"by":["claude-code"]} -->

## D-2721 Her head follows her voice with coefficient 1.0 (was 0.6)
Decision: in AliveDirector the head's y target uses 1.0 * slowVoice (was 0.6 * slowVoice).
Why: MOTION_SPEC says her head follows her voice. Head-voice correlation measured 0.45 before and 0.52 after (MOTION-SPEC speaking line; 187 tests pass).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5420 agent","f14b39fe:L5421 tool"],"by":["claude-code"]} -->

## F-art-2709 Sway noise must be gradient noise on a 0.2/0.35/0.6 Hz lattice, not value noise
Tried: value noise (smoothstep between random lattice values) at lattice rates 0.07, 0.19 and 0.43 Hz put only 31% of its power in the 0.03-0.5 Hz band (MOTION_SPEC wants 0.05-0.5 Hz). Value noise at 0.15/0.3/0.6 Hz gave 60%. Worked: 1-D gradient (Perlin) noise at lattice rates 0.2, 0.35 and 0.6 Hz with weights 0.55, 0.3, 0.15 puts 94% of its power in 0.05-0.5 Hz; this is AliveDirector.swayNoise. Measured on Linux only.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5333 tool","f14b39fe:L5345 tool","f14b39fe:L5351 tool","f14b39fe:L5355 agent"],"by":["claude-code"]} -->

## F-ci-2704 Compile dispatch by gh api works and the run id is readable straight after
`gh api -X POST repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/dispatches -f ref=claude/v15-alive-body` dispatched without error. After `sleep 15`, `gh api "repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/runs?branch=claude/v15-alive-body&per_page=1"` returned run 50424539740 in_progress on cc918919. Its apple and core-mac jobs both went green (L5301).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L4951 agent","f14b39fe:L4952 tool","f14b39fe:L5301 tool"],"by":["claude-code"]} -->

## F-tools-2704 Retiring a note: the retire CLI is refused; the retire_note tool works; hand-deleting lines does not stick
Tried: node .context-librarian/cli.mjs retire D-2718 --reason "..." (unverified), refused with output: "doesn't take is refused; "--" ends the flags." Tried: deleting the note's lines from memory/branches/claude-v15-alive-body.md, then `node .context-librarian/cli.mjs sync --allow-deletions`; D-2718 was still in the file (grep count 1). Worked: mcp__context-librarian__retire_note with id and reason returned "Retired 2026-12-19" and wrote ARCHIVE.md.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L4846 tool","f14b39fe:L4861 tool","f14b39fe:L4872 agent","f14b39fe:L4920 tool"],"by":["claude-code"]} -->

## D-2722 alive-body step 7: MOTION_SPEC live layers and HEVC-alpha video clips
Live layers held to docs/research/MOTION_SPEC.md by AliveMotionSpecTests (simulated minutes, seeded). Listening uses loudness only (Watch mic level via AliveCue.hear; no pitch on any listen path): a >=110 ms dip after >=0.6 s speech -> nod 0.7 s later; 120 ms quiet -> glance away + catch breath (133-163 ms). Mouth leads PCM audio by 150 ms (VoiceFeed.mouthLead). Weight shifts every 20-60 s with 0.5 s anticipation (replacing POSE_RULES 2-4 s). Pose-repeat check on motion at 2-60 s lags and raw pose at 10-60 s. Reduce Motion keeps breath+blinks at 15 fps. Video clips: manifest 'video' in place of frames; ClipVideo box parser checks HEVC, <=6 s, <=8 MB, frames==neck_track, ~24 fps; importer refuses bad or stray .mov; ClipVideoDecoder (AVAssetReader BGRA) feeds AliveClipCache; fades 2-4 (default 3). Watch drops video clips; Bridge art sync stays PNG; watchOS HEVC-alpha decode not checked. iPhone/Mac do not feed AliveCue.hear (no live level there).
Why: The lead's step 7: she moves to MOTION_SPEC's numbers; clips can be video

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-apps-2700 Video clip decode is checked only on the iOS simulator in CI, not on Linux
Shared/ClipVideoDecoder.swift (AVAssetReader, BGRA into AliveClipCache) cannot run on Linux. Linux checks cover only the plain-Swift header reader ClipVideo. On macOS CI, AmikaPhoneTests/ClipVideoDecoderTests.testAnHEVCAlphaClipIsCheckedAndDecodedIntoTheClipCacheWithItsAlpha passed on the iOS simulator in Compile 50432752547 (not skipped). Its CLIP-VIDEO prints do not appear in the job log. watchOS HEVC-alpha decode is not checked; the Watch keeps PNG clips.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5994 agent","f14b39fe:L6002 agent","f14b39fe:L6014 agent"],"by":["claude-code"]} -->

## F-build-2709 Video clip play function takes an elapsed: label, not at:
A new AmikaCore test called the clip play function with `at:`, and `swift test --filter "ClipVideo|ArtPack|BodyClip"` failed with `incorrect argument label in call (have 'at:', expected 'elapsed:')` (ClipVideoTests.swift:55-57). Fixed by `sed -i 's/clip.play(at: /clip.play(elapsed: /g'` on that file. Use `elapsed:`.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5737 tool","f14b39fe:L5740 agent"],"by":["claude-code"]} -->

## F-tests-2706 ffmpeg here cannot encode HEVC with alpha; alive-body clip fixtures
ffmpeg 6.1 (/usr/bin/ffmpeg) has no HEVC-alpha encoder: ffmpeg ... -pix_fmt yuva420p -alpha_quality 0.5 -tag:v hvc1 (unverified) failed with `Unrecognized option 'alpha_quality'`. So the Linux core test uses a plain 8-frame 64x64 hvc1 test-pattern file (AmikaCore/Tests/AmikaCoreTests/Fixtures/clip-video/eight-frames.mov, not art, no alpha). The HEVC-alpha file is written with AVAssetWriter in AmikaPhoneTests/ClipVideoDecoderTests.swift and decoded only on the macOS CI simulator.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5676 tool","f14b39fe:L5680 agent","f14b39fe:L5994 agent","f14b39fe:L6002 agent"],"by":["claude-code"]} -->

## D-2723 Home with her whole figure: head to shoes between greeting and message bar
With the full body on and default text sizes, HomeStage.wholeFigure fits her figure head to shoes between the greeting and the message bar, 8 pt margin (PhoneHomeLayout.fullBodyPlan): words beside her when a 150 pt column fits, else above her in at most 30% of the band (scrolling there; no ViewThatFits, banned by check_guards), figure smaller in the rest. Height kept while the keyboard is up. Accessibility sizes keep the stacked portrait page; Watch unchanged. UI test HomeFullBodyUITests with a DEBUG made-up phone-full pack (-AmikaUITestFullBodyPack) and an emulated SE window (-AmikaUITestHomeSize 375x667) on the probe's simulator.
Why: Lead's round 2026-12-19: bubble and bar covered her hem and feet in a mockup with the person's art

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## D-2724 iPhone Home SE-size check uses a DEBUG flag on the one simulator, not a separate SE simulator
Decision: the SE-sized check of her whole figure on Home runs by a DEBUG-only launch flag `-AmikaUITestHomeSize 375x667` on the single simulator the probe picks, and HomeFullBodyUITests asserts the figure clears the bubble and the message bar at that size.
Why: the probe runs one simulator (compile.yml picks it with pick_simulator.py), so a second SE simulator was not run.
Rejected: not stated.
Not measured: a real SE simulator or device; the figure with the person's real art.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6120 tool","f14b39fe:L6404 agent","f14b39fe:L6469 agent"],"by":["claude-code"]} -->

## F-ci-2705 check_guards.py bans ViewThatFits in AmikaPhone views
check_guards.py fails with `[no_view_that_fits_on_iphone] AmikaPhone/Views/HomeStageViews.swift:140: ViewThatFits (its unchosen copy stays in the accessibility tree and audits as clipped text; pick the layout from dynamicTypeSize)`. Use a measured height (GeometryReader or a preference key) instead. After the change check_guards reported 18 guards, no problems.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6286 tool","f14b39fe:L6291 agent","f14b39fe:L6298 tool"],"by":["claude-code"]} -->

## F-ci-2706 The probe's log filter drops HOME-FULL-BODY prints; screenshots still arrive
In the Compile probe log, the filter `grep --line-buffered -E "error:|Test Case|TEST|xcodebuild: error|AUDIT|MEASURE |NAMES-SHIP"` drops lines starting with HOME-FULL-BODY, so those prints are missing. The SCREENSHOT-BEGIN blocks do arrive. To extract them: sed 's/^[0-9TZ:.-]* //' apple.log > apple2.log (unverified), then python3 .github/scripts/screens_from_log.py apple2.log <outdir> (unverified) (it needs both arguments; with no arguments it raises IndexError).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6425 agent","f14b39fe:L6433 tool","f14b39fe:L6436 agent","f14b39fe:L6443 tool","f14b39fe:L6461 agent"],"by":["claude-code"]} -->

## F-tests-2707 noPrintInTheApps fails on any print( line in the app sources
ResilienceAuditTests.noPrintInTheApps fails with `Expectation failed: (prints.map { "\($0.path):\($0.number)" } → ["AmikaPhone/Services/ArtPackSync.swift:316"]) == []` when an app source calls print(. Log through AmikaLog instead (for example AmikaLog.app.error(...) (unverified)). The gate run with it failed at AmikaCore swift test (3489 tests, 2 issues) and passed after the fix.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6351 tool","f14b39fe:L6355 agent","f14b39fe:L6366 agent","f14b39fe:L6374 agent","f14b39fe:L6391 tool"],"by":["claude-code"]} -->

## D-2725 ClipVideo box reads are range-checked
Decision: AmikaCore/Sources/AmikaCore/ClipVideo.swift reads every box and field through range-checked helpers (`read`, `u16`, `u32`, `u64`, `box`, `boxes`, each taking an `in range:` argument), so a read cannot pass the box's own end or the file's.
Why: the lead's review-49 MUST M1 flagged an out-of-bounds read (an empty `mdhd` at the file's end was read past its end), as relayed in the cross-session message.
Rejected: not stated.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6483 agent","f14b39fe:L6489 agent","f14b39fe:L6490 tool"],"by":["claude-code"]} -->

## D-2726 Review 49: import hardening limits and motion-spec tests
ClipVideo reads every field only inside its own box (fixes the trap on an empty mdhd at the end of the file; a fuzz test cuts and mutates fixtures). Import Her Art: PNG IHDR size at most min(4096, target canvas incl. clip canvases) for phone targets and 1024 for Watch targets (imageTooBig); a clip video must equal its clip canvas, at most 4096 a side; a Watch target at most 24 MB (watchTooBig); entries compressed past 16 MB + 64 KB refused from the listing; Finder __MACOSX/.DS_Store skipped and one wrapping folder around layers/ unwrapped; zip read .mappedIfSafe; the Watch is not sent .mov (ArtPackWire.watchFiles). Motion tests: talking blinks above idle per seed; weight-shift gaps 15-60 s (measured 20.2-60.0); hair/skirt lag 100-250 ms by cross-correlation (hair 175-183 ms, skirt 217-225 ms, Linux).
Why: The lead's review-49 MUST/SHOULD items

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-2710 Hair and skirt lag behind the motion that drives them by 175-225 ms on Linux
Cross-correlation over seeds 1-3 in AmikaCore (Linux): hair lags its head 175-183 ms and skirt lags its hips 217-225 ms. Both sit inside the 100-250 ms bar now in AliveMotionSpecTests. Not measured on a device.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6822 tool","f14b39fe:L6827 agent","f14b39fe:L6859 tool"],"by":["claude-code"]} -->

## F-build-2710 A long byte-array expression in a Swift test does not type-check
A PNG header helper written as one expression, Data([0x89, ...] + be32(13) + ...) + Data(tag.utf8) (unverified), failed on Linux at ArtPackImportTests.swift:97 with `error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions`. Fix: build `var bytes: [UInt8]` and append with `+=` on separate lines, then return `Data(bytes)`. After that the ArtPack and ClipVideo filters passed (51 tests in 8 suites).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6716 tool","f14b39fe:L6720 agent","f14b39fe:L6738 tool"],"by":["claude-code"]} -->

## F-tests-2708 A refused-import check fails when an earlier import in the same store succeeded
`refused(zip, store, before)` in ArtPackImportTests asserts the kept pack equals `before`. A successful import earlier in the same test changed the kept pack, so `aPNGTooLargeToDrawIsRefused()` recorded 5 issues, including 'the kept pack changed'. Fix: each successful import uses a store of its own, so `before` still holds for the refusals. Then the filter passed.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6721 tool","f14b39fe:L6731 agent","f14b39fe:L6736 agent","f14b39fe:L6737 agent"],"by":["claude-code"]} -->

## F-tests-2709 The old clip-video box reader trapped on a truncated file
Before the fix, a made-up 140-byte .mov with an empty mdhd box at its end crashed `ClipVideo` in `swift test --filter "ClipVideoTests/aMadeUp"` with `Fatal error: Index out of range` (Signal 4). Fix: each field is read only inside its own box. A fuzz test cuts and mutates the fixtures at every length and passes without a trap.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6590 tool","f14b39fe:L6575 agent","f14b39fe:L6577 tool","f14b39fe:L6622 agent"],"by":["claude-code"]} -->

## F-tools-2705 A sleep chained with tail ran in this session, against the blocked-sleep notes
sleep 60; tail -5 <task output file> (unverified) returned its output (L6857), and sleep 590; tail -3 <file> (unverified) with a 600000 ms timeout ran three times and returned output (L6892, L6896, L6901). The blocked-sleep findings (F-tools-2503, F-tools-2504) say such chains are refused, so the refusal may depend on the call's timeout or on the sleep's length; not confirmed.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6857 agent","f14b39fe:L6892 agent","f14b39fe:L6896 agent","f14b39fe:L6901 agent"],"by":["claude-code"]} -->

## D-2727 Review 49 M2 clarified: fixed PNG pixel caps, not the canvas
Import Her Art caps each PNG at a fixed 4096 px a side for phone and phone-full and 1024 for watch targets, not the manifest canvas; a layer a few px larger than its canvas must import (tested with 4 px wider). Clip videos still must equal clip.canvas exactly, at most 4096 a side. Replaces D-2726's canvas-based PNG limit.
Why: The lead's clarification after review 49: real layers overhang their canvas (hair band 296x131 on 294x294)

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-ci-2707 Compile runs share the macOS slots; a dispatch can wait about an hour
On 2026-12-19 Compiles 50462459456 (claude/v15-remind-me, queued) and 50462225066 (claude/v15-batch50, running) held the macOS slots. The alive-body worker held its dispatch until at most one Compile was active, then dispatched 50469985209 on a307f361 (it started at once). Check gh api repos/Nubi305/Amika-Watch/actions/workflows/compile.yml/runs?status=queued (unverified) before dispatching.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L7055 tool","f14b39fe:L7104 tool","f14b39fe:L7119 tool","f14b39fe:L7124 tool"],"by":["claude-code"]} -->

## D-2728 Pack exporter writes the body section into the manifest, not body.json
Decision: `art/bodyrig.py` puts the body section in the manifest when given `--manifest`, and writes `body.json` only without it. The importer is not loosened.
Why: the lead's follow-up: "The app never reads body.json; its data is in the manifest's `body` section." and "Do NOT loosen the importer." Gate exit 0 at e1a4ce3f (3498 tests in 640 suites, 1 known issue).
Rejected: loosening the importer to accept body.json (lead said not to).

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L7201 tool","f14b39fe:L7249 agent","f14b39fe:L7297 agent","f14b39fe:L7335 tool"],"by":["claude-code"]} -->

## F-art-2711 Pack export: bodyrig.py left body.json in the pack folder, which the importer refuses
`art/bodyrig.py` wrote `body.json` into `layers/phone-full/` (its `--out` folder), so a zipped pack carried a file Import Her Art refuses (names must be lower-case `.png`, `.mov` or `manifest.json`, per `ArtPackIndex.isSafeName`). The app never reads body.json; its data is in the manifest's `body` section. Fixed at e1a4ce3f: with `--manifest` the section goes into the manifest only and any stale body.json is removed; without it body.json is still written. `alive.pack_name_problems(<pack>/layers)` lists refused names before zipping. The repo has no zip writer.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L7211 tool","f14b39fe:L7215 tool","f14b39fe:L7249 agent","f14b39fe:L7283 tool","f14b39fe:L7290 tool","f14b39fe:L7335 tool","f14b39fe:L7345 agent"],"by":["claude-code"]} -->
