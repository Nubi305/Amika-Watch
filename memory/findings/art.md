---
title: Art
type: findings
---
# Art

## F-art-03 Hair bands over bare skin: a fill under the bands shows a dark line; keep the picture under them
On real art (long hair over bare shoulders), 4 hair bands with a fill under them showed a jagged dark line along the shoulder at +-1.8 and +-3 degrees: the fill does not redraw the shoulder's outline. A head mask fading out over about 110 px above its cut, without bands, looked cleaner, and the lead uses that. Now the body keeps the picture under the bands (where solid), so a band moves over a copy of itself; on the stand-in the band drifts off its copy by up to 11.6 px at 1.8 degrees (34 px at 5), phone 1024 px, and no outline shows. Bands are off by default (--hair-bands N is needed with --hair-mask) and the tool says to check them on the art.
Why: The lead's run on the real art with 49da45b

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":["e2f266b5:L2129 tool","e2f266b5:L2137 tool","e2f266b5:L2142 tool"],"by":["agent"]} -->

## F-lipsync-01 Lip-sync at 30 fps: closures, closing fade and the 15 ms closure lead
Measured in AmikaCore LipSyncMeasureTests (Kokoro af_heart recording with its phoneme durations, judged per ms as a 30 fps player draws). (1) Kokoro/misaki stress marks ˈ ˌ arrive as tokens with durations; mapped as consonants they drew an open "i" — merge them into the next phoneme. (2) A closing fade of 40 ms costs a whole frame per closure (m/b/p drawn closed 86% -> 49%): close at once, fade only opening and shape changes. (3) Closure lead trade-off (closed in a vowel / m/b/p closed): 0 ms 7.3/73.8, 15 ms 4.1/86.5 (chosen), 25 ms 0.5/56.2. (4) A faster release under the gate in the audio-only path trades silence-open 5.4->3.6% for vowel-closed 5.9->8.9%: rejected. Result: timings open in silence 16.5% -> 5.5%, m/b/p closed 44.8% -> 86.5%, closed in a vowel 0 -> 4.1%; flicker and pops 0.

<!-- librarian {"since":"2026-12-03","updated":"2026-12-03","evidence":[],"by":["agent"]} -->

## F-art-04 --quantize-watch bands her cheeks; grouped Watch packs are over budget on stand-in art
Measured on synthetic stand-in art (smooth shading, not the real art). `--quantize-watch` takes grouped Watch packs to 29–40 KB, but a cheek gradient of 325 colours drops to 4 colours in steps of about 7 brightness levels, with visible blotches. libimagequant is not in this Pillow (features.check_feature False). Without it, grouped Watch packs are 208–337 KB against 83–138 KB flat, over the 200 KB budget in spec 4.5.

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L1074 tool","61181598:L1089 tool","61181598:L1096 tool"],"by":["claude-code"]} -->

## F-art-05 A real soft matte tops out at alpha 254: solid means >= 250
art/alive.py counted only alpha 255 as solid, so on a real matte (max 254) no patch lay on the solid head and every one was dropped silently. Now: solidify() makes alpha >= 250 inside the picture 255 before cutting (reported as solidified_levels, at most 5); rest_error is measured against the base so made solid; recut_patch reports dropped_share and lost_states; the group command exits 1 when eyes.closed or mouth.a is dropped whole or any patch loses more than 2% (DROP_LIMIT). Tested on stand-in art capped at 254 (art/test_groups.py). Grouped-picture tests compare against the solidified base (_solid(base)), since rim pixels at alpha 250 to 254 otherwise differ from the base by up to 5 levels.

<!-- librarian {"since":"2026-12-03","evidence":["61181598:L919 agent","61181598:L930 agent","61181598:L1048 agent","61181598:L1049 tool"]} -->

## F-art-01 The private art pack is built and passes the Bridge and AmikaCore
2026-12-02: the lead built the private art pack (D-009: lives only in the lead's private folder, never in git) from the locked look and its existing state frames with art/alive.py export: phone and watch-40..49, eyes open/half/closed/happy_closed/surprised/look_up, mouth closed/a/i/u/e/o/smile. Checked: the Bridge with ART_PACK_DIR served it (26 files downloaded, every SHA-256 matched, 401 without the key); AmikaCore ArtPackIndex.decode and AliveManifest.validate accepted all 8 targets (local probe, not committed). Full-colour Watch targets are 170-260 KB (over the 200 KB figure on five sizes; nothing enforces it); 256-colour versions were 46-62 KB but banded. Not checked: the apps drawing it on a simulator or device. CI screenshots show the drawn face because CI builds hold no private art. The pack was handed to the user as a file.

<!-- librarian {"since":"2026-12-02","updated":"2026-12-03","evidence":[],"by":["agent","person"]} -->

## F-art-09 Animagine XL 4.0 with ip-adapter-plus-facesdxlvit-h at 1024 px, 28 steps, on CPU: about 4 min for…
Animagine XL 4.0 with ip-adapter-plus-face_sdxl_vit-h at 1024 px, 28 steps, on CPU: about 4 min for one portrait (attempt 2). Each of the six states plus the blink frame took 107 to 153 s; peak RAM 11.8 GB. postprocess.py removes backgrounds with skytnt/anime-seg isnetis.onnx (Apache-2.0, via onnxruntime), crops CROP = (80, 0,944, 864) and quantizes to 200 colours: 240 px PNGs, 120 KB total after the wider crop (the first pass, before the crop change, was 103.8 KB). Not accepted yet: expressions read too weakly, the blink frame does not close the eyes, and each frame was regenerated whole, so hair shifts between frames.
Corrected 2026-12-02 by the self-check (L1976); it said: "Animagine XL 4.0 with ip-adapter-plus-face_sdxl_vit-h at 1024 px, 28 steps, on CPU: about 4 min for one portrait (attempt 2). Each of the six states plus the blink frame took 107 to 153 s; peak RAM 11.8 GB. postprocess.py removes backgroun…"

<!-- librarian {"since":"2026-12-02","updated":"2026-12-02","evidence":["ca86516d:L1767 agent","ca86516d:L1953 tool","ca86516d:L1965 tool","ca86516d:L1980 agent","ca86516d:L1976 agent"],"by":["claude-code"]} -->

## F-art-10 Sources for the talking-head posing model: mirrors, code and licences checked from this PC
From this environment, github.com returned 403 and dropbox.com returned 000, so the official Dropbox weights cannot be fetched. Hugging Face mirrors `ksuriuri/talking-head-anime-3-models` and `zalgo3/talking-head-anime-3-models` hold the same 20 .pt files (sha256 identical, checked 20/20). `queuerra/tha3-onnx` is licence cc-by-4.0 and holds `tha3-tensorrt-fp16.onnx`. The PyPI package `tha3` 0.1.9 (author 34j, licence "MIT; CC-BY-4.0", source https://github.com/34j/tha3) holds the loading code. Quality on Amika's portrait is not measured.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L3519 agent","ca86516d:L3523 tool","ca86516d:L3527 tool","ca86516d:L3531 tool","ca86516d:L3540 agent","ca86516d:L3541 tool"],"by":["claude-code"]} -->

## F-art-11 Depth-based head warp: torch thread count decides the frame time
In the depth-based head-pose tool, multi-threaded torch elementwise ops ran 50 to 80 times slower than single-threaded on this box. Forcing 1 thread took a frame from about 6 s to 0.27 s at 1024 px (headpose.py, _torch_threads). Depth at the silhouette mixes with the background, so only the eroded interior is warped and the edge is extended outward (headpose.py, _prepare). Stand-in only; real artwork is not measured.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L3860 subagent","ca86516d:L3862 agent"],"by":["claude-code"]} -->

## F-art-12 art/alive.py group silently drops every patch when the head layer matte never reaches 255
On the private portrait the matte's alpha tops out at 254, so art/alive.py group dropped every patch's pixels and still exited 0. The private workaround set alpha 250 and above to 255 before grouping. Check dropped_patch_pixels in the tool output, not the exit code.

<!-- librarian {"since":"2026-12-02","evidence":["ca86516d:L11179 agent","ca86516d:L11181 tool","ca86516d:L11185 tool","ca86516d:L11217 agent"],"by":["claude-code"]} -->

## F-art-45700 Private body rig: arms painted out behind with SDXL inpaint; a full-strength '1girl' prompt draws a stray face
Method (private scratch only, D-009): arm masks by skin hue inside a corridor per arm, closed so hair strands on the arm go with it; pre-fill the hole from its edges; SDXL inpaint per arm on a 2x crop at strength 0.82 (torso, skirt, hair continue well). Pass 1 left a skin-coloured band behind each upper arm. A second pass at strength 1.0 with '1girl' in the prompt drew a tiny face there; mirroring hair row by row gave zigzags against the white ground. What worked: hair-only prompt ('no humans, close-up, long dark brown hair, hair strands'), negatives '1girl, face, eyes, person, lace' plus 'hair ornament, hairclip, gold' (one seed added a gold clip), strength 0.9, band masked minus the torso polygon. Parts: 12 (feet fixed, two hair tails, skirt, torso, upper arm/forearm/hand per side, head) plus 10 face states pasted from the 1024 head renders, the head leveled about the neck. Gestures: a raised wave with rigid painted arms looked broken; hand on hip and small sways read naturally.
Why: How the lead built the moving full-body rig privately on 2026-12-17, so the next rig is faster

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-2700 See-through layer split runs only on the PC with an NVIDIA GPU
art/seethrough.py (See-through, shitagaki-lab, SIGGRAPH 2026) splits one anime portrait into up to 23 depth-ordered inpainted layers and saves a PSD for Anime2.5DRig. It needs an NVIDIA GPU: the authors' README gives about 12-16 GB VRAM at 1280 px in bf16, about 10 GB with group offload, roughly 1.5x slower (their figures; not measured here). On CPU it is not measured (--allow-cpu to try). Never run it through its Hugging Face Space or ModelScope demo, which would upload the portrait (D-009).

<!-- librarian {"since":"2026-12-16","evidence":["f14b39fe:L657 tool"],"by":["claude-code"]} -->

## F-art-2701 art/.gitignore allow-lists sources: new art files are ignored until listed
The art folder's `art/.gitignore` ignores everything (`*`) except the names it lists with `!`. A new `art/bodyrig.py` and `art/test_bodyrig.py` were ignored (`git check-ignore -v` shows `art/.gitignore:3`) until `!bodyrig.py` and `!test_bodyrig.py` were added. Any new art source needs its own !name (unverified) line.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1110 agent","f14b39fe:L1120 tool","f14b39fe:L1124 agent","f14b39fe:L1125 agent","f14b39fe:L1126 tool"],"missed":["2026-12-19 known_failure"],"by":["claude-code"]} -->

## F-art-2702 art/MANIFEST.md json blocks are parsed by the art test
art/test_groups.py::test_every_manifest_md_example_is_valid (unverified) parses every ```json block in `art/MANIFEST.md`. A `body` example fenced as json failed the art pytest with a JSON decode error (the text started with a bare `"body": {`), which failed the full gate. Fence non-JSON examples as ```text.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1046 tool","f14b39fe:L1051 agent","f14b39fe:L1052 tool","f14b39fe:L1062 agent"],"by":["claude-code"]} -->

## F-art-13 Body rig v2: skinned arms (one image per arm, blended bones, inverse warp) fix the 'arms are cut off' verdict
Private preview rig v2 (scratch only, D-009): each arm is one layer from shoulder to fingertips, with its line art (taken within 3 px of the skin mask) and the fingertips (the old mask missed the left hand's fingers in shadow; a looser value floor inside a hand box, grown up to 12 px from the clean mask, left arm only; on the right the same rule leaked into the pale skirt). Linear blend skinning by arc position: torso weight fades over ~16 px below the shoulder; forearm weight ramps over ±34 px across the elbow (±24 left a step at a 90-degree bend). Inverse warp by a fixed-point iteration from three starts (one per bone's inverse). A single start failed at shoulder -44 / elbow +101 (the arm vanished). Arms are driven by angle deltas from rest; hand on hip is about shoulder -38, elbow +80. The method was sent to alive-body for the app (Metal distortion shader).
Why: The person's verdict on rig v1 (2026-12-17): 'Better but the arms are cut off'; rigid arm parts tear at shoulder and elb

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-14 Arm drawings guided by an anatomical depth mannequin (bones, then muscles) beat unguided repaints
Private (scratch only, D-009): rig/mannequin.py builds the arm as bones (shoulder, elbow, wrist, hand) with muscle volumes as a depth map. Pieces: a deltoid teardrop from over the shoulder joint down the outer third of the upper arm; the upper arm fullest at 30%; an elbow point on the outside of the bend; the forearm fullest at 15% below the elbow, tapering to a slim wrist; a flat hand. Near is bright. rig/gesture2.py inpaints the arm with SDXL plus diffusers/controlnet-depth-sdxl-1.0-small (fp16, 320 MB, openrail++) at conditioning 0.75, strength 0.82, 30 steps: about 140 s per drawing on CPU. Against the unguided repaint at strength 0.5 (version 3), the hand-on-hip key drawing has a rounded shoulder, a clear elbow, a tapering forearm and no band artifact (one drawing compared, by eye). The reference sheet itself is not copied (paid pixiv FANBOX art); only its method is used.
Why: The person sent an arm anatomy sheet (bones then muscle volumes, pronation) on 2026-12-17; applying its method fixed the

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-15 CPU art tools installed privately: RIFE, Real-ESRGAN anime, ToonOut, MediaPipe, FLUX.2 Klein 4B (person approved 2026-12
Private scratch only (D-009), art-private/tools and the private venv. Measured on this 4-core CPU: RIFE v4 (TensorForger/RIFE-safetensors, MIT, 12 MB) gives one 832x1280 in-between in 7.6 s. Real-ESRGAN anime 6B (BSD-3, 18 MB, minimal RRDBNet in tools/kit.py) takes 10 s for a 256 px tile at 4x; lines get crisper but face detail flattens (freckles, lip tint), so use it on the body, not the face. Also installed: ToonOut (BiRefNet fine-tune, MIT, 885 MB; HF code from ZhengPeng7/BiRefNet plus timm and torchvision 0.29.2), MediaPipe 1.4 with pose_landmarker_heavy, and FLUX.2 Klein 4B (Apache-2.0; the 9B is non-commercial and is not used): about 16 GB in the private HF cache, needing diffusers 0.43, run by rig/klein_pose.py with the text encoder first and then freed, because RAM is 15 GB. To make room I deleted a duplicate Animagine and IP-Adapter cache in /root/.cache (10.3 GB) and an old alive-tools/headpose .venv (5.6 GB). Independent anatomy-guided drawings vary in shading between frames (one in-between came out dark), and mean/std colour transfer turned it olive. Anchoring each in-between on a RIFE frame between rest and key, then a depth-guided redraw at strength 0.62, is being tried.
Why: The person approved installing these from their anime-character tool list; facts the next session needs to use them

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-16 Gesture in-betweens: RIFE frame as the start, then a depth-guided redraw, keeps colours steady
Private (D-009). rig/gesture3.py: RIFE (tools/kit.py) makes quarter-step frames between the rest frame and the key frame. Each is redrawn in the arms' region (the changed pixels plus both arms' anatomical mannequins at the matching fraction of the key angles) with SDXL plus the depth ControlNet at conditioning 0.8, strength 0.62, 30 steps: about 175 s per frame on 4 CPU cores. The 5 drawings (rest, 0.25, 0.5, 0.75, key) keep her own skin and hair colours, with no doubled arms. One RIFE frame between each pair gives 9 path frames for a smooth 0.4 s move (amika_hips_v2.mp4). Leftover: at 0.75 the hair is drawn over the upper arms, while the key frame has the arms over the hair, so there is a small pop. The previous approach, drawing each in-between alone and then mean/std colour transfer, gave one dark arm and an olive cast.
Why: Independent drawings flickered in shading; this is the working recipe for every gesture

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-17 FLUX.2 Klein 4B re-poses her whole figure naturally on CPU (~5.5 min); arm-only inpainting never looked real
Private (D-009). rig/klein_pose.py, with her straight full-body picture (768x1152) as the only reference image and an edit prompt ('Make her stand with both hands on her hips ... Keep everything else exactly the same: the same girl, face, hair with the cherry blossom clip, top, skirt, shoes, style, background'), 4 steps, guidance 1.0, seed 608. On 4 CPU cores: text encoder 69 s (then freed), denoise 259 s (about 100 s per step), total 329 s. RAM is fine on 15 GB because the weights are memory-mapped. The result is a coherent hands-on-hips figure: arms in proportion, hands at the waist with fingers forward, natural elbows and shoulders, the same outfit and hair clip, the face close to hers and in the same anime style. Why the arm-only paths failed: inpainting or warping arms onto a frozen body can't move the shoulders, torso, hair and light with the pose, so it reads as pasted, whatever the anatomy guide.
Why: The person rejected every arm-only approach ('something is still off', 'they don't look real'); the whole-figure edit is

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-18 Gesture clips: RIFE ghosts far arm moves; Klein may move the other arm
RIFE between two Klein drawings works only when the move is small: pairs that differ in more than about 12,000 pixels (at 768 by 1152) came out as a cross-faded ghost arm, so the clip builder now adds a RIFE frame only below that. A Klein in-between asked for one hand rising also moved the other arm out (hair_1), even with the words 'her left arm relaxed at her side'. Pasting the idle arm back by a skin mask fixed the arm but left broken hair strands and smudges at the hip seam, because Klein redraws hair and pleats a few pixels differently each time. A wide geometric lock zone gave a double arm. What works better: redraw the bad in-between with 'Change only her right arm, nothing else' and a new seed, add one more in-between where the hand jumps (waist to ear), and time the drawings as limited animation (each held 3 or 4 frames at 24 fps, the way back one frame slower) instead of 1 frame each, which played the move in 0.3 s.
Why: Built the first whole-figure gesture clip (hair tuck) from FLUX.2 Klein drawings and checked its frames

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-19 Klein in-betweens follow a red arm guide when the prompt names positions, not the gesture
FLUX.2 [klein] 4B draws a true halfway arm pose when the idle drawing carries a thick red line for the arm (shoulder, elbow, wrist; the angles interpolated between idle and key with MediaPipe landmarks, so the hand moves on an arc) and the prompt says only where the elbow and hand are ('the elbow lifted out to the side where the line bends and the hand at her stomach, in front of her body, where the line ends, then remove the red line completely'). Naming the gesture in the prompt ('on its way up to tuck her hair') made all three in-betweens jump to the finished pose. A stick-figure skeleton given as a second image also worked but took 378 s against 204 s for the red line on CPU. About one in three red-line edits failed by leaving the line in and not moving the arm; the runner now counts red pixels and draws again with the next seed. Wave and shrug need the forearm to swing outward; the others fold it across her middle.
Why: Tested pose guides for her gesture in-betweens after Klein kept jumping to the finished pose

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-20 Guided Klein in-betweens leave the old arm unless it is painted out first
With only a red guide line over the idle drawing, FLUX.2 [klein] drew the new arm along the line but kept her original hanging forearm and hand at her thigh, so the hair tuck's stomach and collarbone frames (and the first wave frames) had two arms on one side. Fixed by painting the moving arm out of the idle drawing before drawing the guide: skin near the idle shoulder-elbow-wrist line plus its outline and hand, filled with OpenCV Telea from the hair and skirt around it; Klein redraws the fill cleanly. A skin-area check did not tell bad frames from good (1.25 to 1.27 against 1.19 to 1.27 of the idle frame), so every frame is checked by eye.
Why: The user saw two arms on one side in the first guided hair clip

<!-- librarian {"since":"2026-12-17","evidence":[],"by":["agent"]} -->

## F-art-2703 SwiftUI GraphicsContext.Filter.layerShader is unconfirmed
A web search for SwiftUI layer shaders on watchOS returned the WWDC26 session 322 about layer shaders, but nothing confirming `GraphicsContext.Filter.layerShader`'s existence, signature or availability. The drawing call in BodySprites.draw (Shared/AliveBodyView.swift) and the claim that watchOS has no SwiftUI shaders are unverified until a Compile on the Apple SDK runs.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L1971 tool","f14b39fe:L2334 agent"],"by":["claude-code"]} -->

## F-art-2704 art/testgroups.py testeverymanifestmdexampleisvalid runs json.loads on every json block in…
art/test_groups.py test_every_manifest_md_example_is_valid runs json.loads on every ```json block in art/MANIFEST.md and asserts validate_manifest passes. A new gestures snippet tagged ```json (starting with "gestures": [) made the test fail (FAILED art/test_groups.py::test_every_manifest_md_example_is_valid - json.dec...). Fix that worked: make the fragment a plain ``` block with no json tag; the test then passed (1 passed, 69 deselected).

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L2689 agent","f14b39fe:L2691 tool","f14b39fe:L2696 agent","f14b39fe:L2697 tool","f14b39fe:L2708 tool"],"by":["claude-code"]} -->

## F-art-2705 AliveManifest clips need body set first
Decoding a manifest with `clips` fails validate() with `missing("clips")` when no `body` is set, so the clips must be attached after the body. Tried: putting `clips` in the same JSON as the body in BodyRigFramesTests.manifest(); 8 tests failed with `Caught error: missing("clips")`. Worked: decode the body first, then decode the clips array into m.clips and call validate().

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3009 tool","f14b39fe:L3017 agent","f14b39fe:L3018 tool"],"by":["claude-code"]} -->

## F-art-2706 No symbol `careEpisode` exists; the care state is the ledger's careHold
The lead's review asked for care in the apps via a `careEpisode`. A search of both the worker branch and origin/claude/epic-brown-wgr4lg found no such symbol. The ledger's care state is SpeaksFirstLedger.careHold (unverified) (AmikaCore/Sources/AmikaCore/SpeaksFirst.swift), read by AmikaPhone/Interaction/HeartRelay.swift through `book.ledger.careHold`, and the book is `SpeaksFirstPhone.book` (SpeaksFirstBook). Use careHold for the alive-body care source.

<!-- librarian {"since":"2026-12-17","evidence":["f14b39fe:L3221 agent","f14b39fe:L3222 tool","f14b39fe:L3236 agent","f14b39fe:L3237 agent","f14b39fe:L3238 tool","f14b39fe:L3241 agent"],"by":["claude-code"]} -->

## F-art-21 Two-arm gestures: one guided arm per Klein edit; fill the erased arm from the key drawing
Asked to move two guided arms in one edit, FLUX.2 [klein] moved only one and kept the blur where the other was painted out; shy and shrug drifted into hand-on-hip poses. One arm per edit (stage 1: picture-right arm on the idle drawing; stage 2: picture-left arm on stage 1's result) follows the guides. The word 'hip' in the position words ('the hand at her hip') pulled Klein into a hand-on-hip pose; '... height, not touching her' does not. The Telea blur fill of the erased arm was often kept as a gray smudge (the prompt asks to keep everything else the same). Filling the erased arm from the gesture's key drawing instead, lined up on the lower body by phase correlation, gives a clean picture, because in every key the hanging arm is gone from that spot; where the key has skin there, the blur fill is kept. A clean-up edit asked to 'remove the extra arm' removed the wrong one (the raised arm).
Why: Chin, shrug, shy and hips in-betweens with both arms guided in one edit came out wrong

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-22 Wave in-betweens drawn from the key pose; all seven gesture clips built
For the wave, guided in-betweens drawn on the idle drawing kept the old hanging hand (2 of 3) or did not move the arm; a Klein 'remove the extra arm' edit removed the raised one instead. Drawing them on the KEY drawing works: its raised arm stands against plain background, so painting it out leaves no arm to keep. Fill the erased spot from the idle drawing (lined up on the lower body), and keep an ellipse around her face out of the erase, or the cheek is erased too. One frame drew a peace sign; 'the hand open with all five fingers together and the palm facing forward, no peace sign' fixed it. All seven clips (hair, chest, wave, chin, shrug, shy, hips) are 4 to 6 whole-figure drawings each, checked frame by frame for two arms and smudges.
Why: The wave's in-betweens from the idle drawing kept a hanging arm or ignored the guide

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-23 A guided arm can fork at the elbow: two forearms from one upper arm
In the shrug's 25% in-between, Klein's first-arm pass drew one upper arm with two forearms forking from the elbow (one toward her waist, one out to the hand), and the frame-by-frame check missed it at strip size. Redrawn with 'one upper arm and one forearm, the hand open' and new seeds; both tries were clean. Check each in-between at full size around the elbows, not only for a second hand.
Why: The user circled a glitch in the shrug clip's first in-between

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-24 Real hair and skirt motion needs separate layers, a node chain that hangs from its root, and a warp; follower chains flu
The v5 pack had the long hair baked into the body layer (only a neck strip moved) and the skirt as a rigid tilt with finger pieces and a blurred hole behind it. Re-cut (private rig/v6_cut.py): back_hair (behind body, hair painted ~20 px under the arms so a swing never opens a gap), front_hair (hair lying over the shoulders, drawn over the body; shoulder under it inpainted), body (lining under the skirt: skirt colours x0.84, shrunk 8 px at the waist to 48 px at the hem), skirt (with its own outline; under-hand area filled), arms (forearms and hands over the skirt), head. Rest composite = base (mean error 0.11/255). Physics: a chain whose node goal turns with its parent segment (spring-bone 'follower' form) fed itself energy: offsets grew to 692 px; adding velocity from the length constraint made it worse. Stable form: Verlet nodes, each a damped spring toward bend_i*anchor-carried rest + (1-bend_i)*(rest hung straight down from the moved root), length constraint, clamp to a limit. Measured on 16 s of weight shifts, a 5 deg head tilt, talking nods and a hop: hair tips up to 29 px, hem up to 14 px, bounded, settles. The skirt must hang from the hips (translation of its root), not turn with a whole-figure lean about the feet, or the hem barely moves.
Why: v6 prototype on the private pack (D-009): two physics formulations tried, offsets measured over 16 s of life drive

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-25 An open video model (LTX-Video 2B 0.9.8 distilled) runs privately on this CPU box: 4 s of her in about 5.4 min
Layer bending (F-art-24) can't redraw folds, light or strands; a video model can. LTX-Video 2B 0.9.8 distilled (Lightricks/LTX-Video ltxv-2b-0.9.8-distilled.safetensors, 6.34 GB; VAE from the same file; scheduler from Lightricks/LTX-Video-0.9.5) with diffusers LTXConditionPipeline, image condition at frame 0, guidance 1, 8 distilled timesteps: 480x928, 97 frames = 32 s/step, 325 s with decode. T5-XXL text encoder is 19 GB fp32: load one shard at a time into bf16 in memory (meta model + assign; tie encoder.embed_tokens to shared), encode once, save the embeddings (1x128x4096), free it; needs sentencepiece. Result: real motion (weight shift, head tilt, hair and skirt redrawn every frame, feet move); her look drifts by the clip's end (hair spread narrows, eyes change). Next: pin the last frame to her picture too (seamless loop, no drift), upscale. Anonymous HF downloads hit 429 once; a big quota warning was printed. Private script: rig/ltx_try.py.
Why: Measured on the private picture (D-009), local only; 4 cores with AMX bf16, 15 GB RAM, no GPU

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-26 Three research reports on real-person motion: motion spec, video models, real-time avatars
Motion spec: no fixed loop (base + additive layers on random timing), blinks 17/min idle and 26 talking, saccades jump, listening gaze 70-80%, weight shift every 20-60 s, self-touch every 1-4 min, mouth leads voice 100-300 ms, hair/skirt lag 100-250 ms; repetition and frozen faces are the main tells. Video models: on the CPU box only LTX 2B distilled is practical (keyframes at any frame); build every clip rest->key->rest so drift can't accumulate, 49-73 frames; pose-driven or anime-tuned models (Wan-Animate 14B, AniSora) need a 64 GB-class Mac or an NVIDIA GPU; a character LoRA needs a GPU. Real-time: products like Grok's Ani use a live 3D character; on iPhone the open path is a VRoid VRM model in RealityKit with VRMKit (MIT, iOS 18, experimental), mocap clips, spring bones, procedural gaze/blink/breath and visemes from KokoroSpeech tokens and durations; Watch gets pre-rendered sprite atlases. Going 3D changes her from a drawing (R-015, D-478): the person's call.
Why: Research agents, 2026-12-18; docs/research/MOTION_SPEC.md, VIDEO_MODELS.md, AVATARS_REALTIME.md

<!-- librarian {"since":"2026-12-18","evidence":[],"by":["agent"]} -->

## F-art-27 Her 3D model: VRoid Studio on the Mac by hand, then one headless Blender script; image-to-3D can't run here
VRoid Studio (free, Mac, GUI only, no scripting) builds body, hair groups with sway bones, skirt and face textures; export VRM 1.0 (or 0.x; VRMKit loads both). Then pip bpy==5.3.1 (cp313) + bpy-vrm-format==4.10.6 headless: import VRM, add leg colliders, tune hair/skirt joints, set meta, export VRM 1.0 (measured on pixiv's sample: 11.9 s, peak 752 MB, 22 springs, 13 colliders, 18 expressions kept). Placeholder for the public repo: pixiv VRM1_Constraint_Twist_Sample (vrm-c/vrm-specification/samples; meta allows commercial use, modification, redistribution, no credit). Image-to-3D (StdGEN research-only 22 GB, CharacterGen, InstantMesh, TRELLIS, UniRig) all need CUDA and give no face rig or spring chains. Risk: long VRoid skirts swing badly until colliders and joints are tuned.
Why: Research agent 2026-12-19, docs/research/MODEL_3D.md; bpy round trip measured on the build box

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-2707 ArtPackIndex.knownTargets left out phone-full
AmikaCore/Sources/AmikaCore/ArtPack.swift:60 built knownTargets from [AliveManifest.phoneTarget] plus the Watch targets only, so the pack store and BridgeClient could not hold the phone-full target (her whole body) even though AliveManifest.phoneFullTarget exists. Found while planning Import Her Art; the import path keeps phone-full through ArtPackIndex.keptTargets (D-2715).

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4102 agent","f14b39fe:L4104 tool","f14b39fe:L4353 agent"],"by":["claude-code"]} -->

## F-art-2708 Pack zips from real tools import (zip -r and Python zipfile)
A pack zip made by zip -r -X (unverified) and by Python's zipfile (ZIP_DEFLATED) from art/proofpack.py output imports with ArtPackImport. Checked by ArtPackImportRealZipTests, which reads paths from AMIKA_IMPORT_ZIPS (colon-separated) and runs only when that is set; it is not run in the gate.

<!-- librarian {"since":"2026-12-18","evidence":["f14b39fe:L4268 agent","f14b39fe:L4279 agent","f14b39fe:L4286 agent","f14b39fe:L4287 tool"],"by":["claude-code"]} -->

## F-art-2709 Sway noise must be gradient noise on a 0.2/0.35/0.6 Hz lattice, not value noise
Tried: value noise (smoothstep between random lattice values) at lattice rates 0.07, 0.19 and 0.43 Hz put only 31% of its power in the 0.03-0.5 Hz band (MOTION_SPEC wants 0.05-0.5 Hz). Value noise at 0.15/0.3/0.6 Hz gave 60%. Worked: 1-D gradient (Perlin) noise at lattice rates 0.2, 0.35 and 0.6 Hz with weights 0.55, 0.3, 0.15 puts 94% of its power in 0.05-0.5 Hz; this is AliveDirector.swayNoise. Measured on Linux only.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L5333 tool","f14b39fe:L5345 tool","f14b39fe:L5351 tool","f14b39fe:L5355 agent"],"by":["claude-code"]} -->

## F-art-2710 Hair and skirt lag behind the motion that drives them by 175-225 ms on Linux
Cross-correlation over seeds 1-3 in AmikaCore (Linux): hair lags its head 175-183 ms and skirt lags its hips 217-225 ms. Both sit inside the 100-250 ms bar now in AliveMotionSpecTests. Not measured on a device.

<!-- librarian {"since":"2026-12-19","evidence":["f14b39fe:L6822 tool","f14b39fe:L6827 agent","f14b39fe:L6859 tool"],"by":["claude-code"]} -->

## F-art-65700 live-3d round 3 clip: body nearly static over 8 s (A-pose arms, no visible breath or weight shift); open mouth a flat re
On the pixiv placeholder, rendering, gaze and mouth opening work, but across 8 s the arms stay near the bind pose, no breathing or weight shift shows at full-body scale, and at 7.97 s the open mouth is a flat red shape. Round 4 asks for measured motion (upper-arm angle off bind >= 15 deg, chest pitch range >= 1.5 deg, hip travel >= 1 cm, a wrist moving >= 5 cm while talking), a viseme weight cap of 0.8, and a fix for the recorder blanking Home's 3D stage.
Why: Lead's look at 8 of 240 frames from Compile 50460761050

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-65701 Import Her Art refuses a whole pack that carries layers/phone-full/body.json (bodyrig's intermediate file)
The importer accepts only manifest.json, .png and .mov under layers/<target>/ (ArtPackIndex.isSafeName), so the private pack v5, which still carried art/bodyrig.py's body.json in phone-full, was refused whole as unsafeEntry. The app never reads body.json (its data is the manifest's body section). Without it (v6, 223 entries) the real importer keeps all 9 targets: phone 19, phone-full 61, each watch 19. The repo's pack exporter should leave body.json out, or the importer could skip it by name; asked of alive-body.
Why: Lead's private import check with the real ArtPackImport on the lead 709ea8a43, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-65702 Import Her 3D Model fuzzed: 0 traps over 357k inputs; MUSTs are keeping VRMKit-unloadable files, invalid offsets read as
On Linux: 204k mutation iterations through the check, VRMKit load and 20 updates, 50k image-header iterations and 103,560 crafted inputs gave 0 traps and 0 hangs. MUSTs: Live3DImport.swift:131 try? SpringTuner.tune keeps files VRMKit can't load and announces them; VRMModelCheck byteOffset -1/4.5/true/'0' reads as 0; 2,000 4096x4096 PNGs and 5,000 node instances (counted as 1,656 triangles) pass. springcheck gate step 336.6 s.
Why: review-52 on live-3d 09d1ef7, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-14200 VRM spring tuner prototype: per-spring stiffness x drag search moves VRoid-style hair into the 100-250 ms lag bar
On VRM1_Constraint_Twist_Sample (public, pixiv), simulating the VRMC_springBone algorithm at a fixed 60 Hz step (VRMKit 0.12 steps at 1/60 s, SpringBoneRig.swift): long hair (>= 12 cm) passes the motion-spec bars in 1 of 24 checks as authored (lag median 367 ms, no overshoot), 20 of 24 after a per-spring grid search over a stiffness scale and dragForce (median 183 ms). Hips-driven cloth 0/6 -> 6/6, sleeves 0/6 -> 6/6. Bounded over 10 simulated minutes of random drive. Settle must be measured against the final rest (gravity shifts it after a turn). The VRM model cannot reach both 100-250 ms lag and a 1.1-1.3 s pendulum period; lag is chosen. Per-frame drag makes results frame-rate dependent: 120 Hz scored 13/24. Asked live-3d (round 3) to build the tuner in tools/live3d and run it on import.
Why: Lead's private prototype on the public pixiv sample, 2026-12-19

<!-- librarian {"since":"2026-12-19","evidence":[],"by":["agent"]} -->

## F-art-3400 VRoid sample license: where to read it
`VRM1_Constraint_Twist_Sample.vrm` (pixiv, from vrm-c/vrm-specification samples, 10,776,032 bytes, sha256 12c2b97e95e700783a6a550dc0eee2d7880aeedccef9ae67bc4c5a2f0f2631a2) has its own meta: allowRedistribution true, creditNotation unnecessary, commercialUsage corporation, modification allowModificationRedistribution, licenseUrl https://vrm.dev/licenses/1.0/, copyright (c) 2022 pixiv Inc. Its samples README says 'VRM Public License 1.0'. Fetching `LICENSE` at the repo root returned 404 at that raw path; the sample README is the readable source.

<!-- librarian {"since":"2026-12-19","evidence":["a9a9b8c5:L1454 tool","a9a9b8c5:L1459 agent","a9a9b8c5:L1460 tool","a9a9b8c5:L1465 agent"],"by":["claude-code"]} -->
