---
title: Notes from branch claude/v15-motion-audit
type: branch-notes
branch: claude/v15-motion-audit
---
# Notes from branch `claude/v15-motion-audit`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-80700 OpenANI-1 weights and gesture clips are not shipped; ideas only
Decision: do not ship the OpenANI-1 weights (`openani-1-body.safetensors`, `openani-1-face.safetensors`), its 8 gesture clips or `rig-track.npz`. Its inference code is ideas only.
Why: the model card and safetensors header say the model was trained on Unity animations, synthetic neural-generated and hand-authored animations, and evaluated against ANI-2. No training data is published or licensed, and the repo shows the Ani player's own format and private package. The Apache-2.0 licence covers only what the author owns.
Rejected: shipping the weights or clips under Apache-2.0.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L61 tool","d862f37a:L75 tool","d862f37a:L91 tool","d862f37a:L149 tool","d862f37a:L174 agent"],"by":["claude-code"]} -->

## D-80701 OpenSakura's 26 GLB clips are cleared to ship as CC0, pending the lead
Decision: the motion-audit verdict is that OpenSakura's 26 clips in `web/assets/clips/*.glb` may ship in a public repository and an App Store app. Credit is recorded as Quaternius; Kay Lousberg (www.kaylousberg.com); edits by MekaHime Inc. / OpenSakura contributors, CC0 1.0.
Why: `web/assets/clips/LICENSE.txt` dedicates the clips to CC0 1.0, and each GLB repeats this in its asset.copyright. The upstream listings for Quaternius and KayKit also show CC0. All 26 are skeleton-only, with no meshes, skins or images.
Not verified: the original zips were not downloaded, so their hashes and a frame-by-frame match are unchecked. The MekaHime overlay dedication rests on the README's 'as authorized by MekaHime Inc.'. Do not copy `web/assets/avatar.vrm` or the voice.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L98 agent","d862f37a:L100 tool","d862f37a:L113 tool","d862f37a:L124 agent","d862f37a:L125 agent","d862f37a:L130 tool","d862f37a:L174 agent"],"by":["claude-code"]} -->

## F-tools-80700 Network refusals in the motion-audit session
unity.com, support.unity.com and animation.inc fail with getaddrinfo ENOTFOUND. quaternius.itch.io returns connect_rejected HTTP 403 from the agent proxy. mocap.cs.cmu.edu:443 also returns connect_rejected HTTP 403 (curl to https://mocap.cs.cmu.edu/faqs.php gave 000, then the proxy message in the motion-audit session). Because of this, the Unity Asset Store terms, the ANI-2 terms, the Quaternius/KayKit zips and the CMU mocap terms could not be read or downloaded. Do not work around these hosts; ask the user to allow them.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["d862f37a:L140 tool","d862f37a:L167 subagent","d862f37a:L509 agent","d862f37a:L532 agent"],"by":["claude-code"]} -->

## D-80702 Motion-audit tools: ideas only, nothing from them ships; LAM-A2E only as ONNX
Decision: None of the four 3D-making tools (OpenANImates, OpenVibeModel, blender-skills, mcp-for-blender, vroid-studio-mcp) ships in the app; they are ideas or desk tools only. LAM-A2E may ship only as the ONNX conversion, with its undisclosed training data recorded.
Why: mcp-for-blender is GPL-3.0 since 2.4.0 and sends telemetry by default; vroid-studio-mcp hooks a closed Windows app; the upstream LAM file is a pickle and its training data is undisclosed.
Rejected: copying code from any of these repos into Amika.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L271 tool","d862f37a:L278 tool","d862f37a:L290 tool","d862f37a:L318 agent"],"by":["claude-code"]} -->

## F-art-80700 LAM-A2E audio-to-face model: licence, file format and training data
Code is Apache-2.0 (`LICENSE`). The Hugging Face card for `3DAIGC/LAM_audio2exp` says apache-2.0. The upstream weight `lam_audio2exp_streaming.tar` holds a PyTorch pickle that `engines/infer.py` loads with `torch.load`; its only callables are OrderedDict, FloatStorage and _rebuild_tensor_v2 (disassembled, not run). Use the ONNX copy `chibifire/lam-a2e-onnx` (Apache-2.0, one 202 MB file), not the upstream file. `adolon-ai/lam-a2e` records its base checkpoint as 'unknown' in provenance.json, so skip it. The upstream authors have not published the training data. Nothing was run; these are file reads only.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L222 tool","d862f37a:L230 tool","d862f37a:L235 tool","d862f37a:L243 tool","d862f37a:L253 tool"],"by":["claude-code"]} -->

## F-tools-80701 mcp-for-blender: GPL-3.0 since 2.4.0 and telemetry on by default
`ahujasid/mcp-for-blender` is MIT only up to 2.3.4 (`LICENSE-MIT`); from 2.4.0 it is GPL-3.0, so its code must not be copied into Amika. Without opt-in it still sends usage telemetry (install ID, session ID, tool name, success, duration, versions, OS, timestamp). Setting `DISABLE_TELEMETRY=true` stops it (`src/blender_mcp/telemetry.py`). Its install script pipes a remote script into the shell.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L278 tool","d862f37a:L284 agent","d862f37a:L286 tool"],"by":["claude-code"]} -->

## F-tools-80702 xxd is not installed in the sandbox
`xxd` is not available here: `/bin/bash: line 20: xxd: command not found`. For a hex dump, use `python3 -I` instead; it worked for reading a pickle's header.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L243 tool"],"by":["claude-code"]} -->

## F-art-80701 Licences of the motion and avatar repos cloned for the motion-data table
Licence check of motion and avatar repos (session d862f37a, 2026-12-22): each repo's own LICENSE file was read from a shallow git clone. MIT: `tattn/VRMKit` at a14a52c (its test assets carry CC0), `met4citizen/TalkingHead` at 7dfb8c0, met4citizen/HeadTTS (unverified) at a6f0e1e, `h0541yomi/poseloom` (CREDITS.md: MIT for its source; MediaPipe Apache-2.0 bundles are downloaded at setup), `HumanAIGC/lite-avatar` at 5b7ec85. Apache-2.0: `letta-ai/letta` at 8816d3a; `HumanAIGC-Engineering/OpenAvatarChat` at 8b7b3b4; `aigc3d/LAM` at 3395736 (code Apache-2.0, but its LICENSE_WEIGHT is Attribution-NonCommercial 4.0 International). `ubisoft/ubisoft-laforge-ZeroEGGS` at 5225afd: License.md is CC BY-NC-ND 4.0. TalkingHead's example avatars brunette.glb (Ready Player Me), avatar.glb (Avaturn), avatarsdk.glb and vroid.glb are for non-commercial use only. `duixcom/duix-mobile` at 690fe81 is under the duix.com Community License Agreement, not MIT. `NVIDIA/Audio2Face-3D` at 4d61b6b: README lists the NVIDIA Software License Agreement for its AI products. `tk256ailab/fbx2vrma-converter`: its postinstall runs setup.sh to fetch an FBX2glTF binary when missing. `moeru-ai/airi` at 15ccd04: its bundled idle_loop.vrma (sha256 `ace95ba6dcc0bdf2ed1081c002332b4184441117c8d543b6f642b3d2c5cf99be`) has no provenance in the docs found. From web search only, not checked against files: BEAT2 listed as Apache-2.0; Trinity Speech-Gesture needs permission; PATS-derived and a gesture annotation dataset look CC…

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L396 tool","d862f37a:L400 tool","d862f37a:L408 tool","d862f37a:L413 tool","d862f37a:L421 tool","d862f37a:L425 tool","d862f37a:L434 tool","d862f37a:L346 agent","d862f37a:L354 tool","d862f37a:L355 tool"],"by":["claude-code"]} -->

## F-tools-80703 Hugging Face dataset API lookup failed; licence files from git clones worked instead
Tried: curl of https://huggingface.co/api/datasets/H-Liu1997/BEAT2 (unverified) piped into `python3 -I -c` with `json.load(sys.stdin)` (for licence tags of BEAT2, BEAT, facebook/seamless-interaction). It raised a Traceback at json.load, so the reply did not parse as JSON and no dataset licence tags were read. Worked instead: shallow clones with GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 (unverified) and reading each repo's LICENSE file (or `--no-checkout` plus git show (unverified) for dataset repos). Later in the same audit, curl of the raw README at https://huggingface.co/<repo>/raw/main/README.md worked: datasets/H-Liu1997/BEAT2 and datasets/H-Liu1997/BEAT returned 200 with `license: apache-2.0`; nvidia/Audio2Face-3D-v3.0 returned 200 with `license: other` and `license_name: nvidia-open-model-license`; datasets/nvidia/Audio2Face-3D-Dataset-v1.0.0-claire returned 401.

<!-- librarian {"since":"2026-12-22","updated":"2026-12-22","evidence":["d862f37a:L360 agent","d862f37a:L365 tool","d862f37a:L371 agent","d862f37a:L343 agent","d862f37a:L433 agent","d862f37a:L473 tool","d862f37a:L510 tool"],"by":["claude-code"]} -->

## D-80703 Motion audit: OpenSakura clips only as gestures over the live base
Decision: the 26 CC0 clips from OpenSakura (`web/assets/clips/`) are used only as gestures layered over her live base, never as the base. They need retargeting to her skeleton first, and care episodes do not play Wave, Yay, Dance or the nod clips.
Why: 17 of the 26 are one 2.5 s idle with a hand-keyed overlay, so played alone they would be the fixed loop that MOTION_SPEC forbids.
Rejected: playing the clips as her base motion.
Status: recommended by the motion audit (session d862f37a); the lead has not ruled on it yet. Clip licence (CC0) is as quoted in the repo's LICENSE.txt, unverified upstream.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L532 agent"],"by":["claude-code"]} -->

## F-apps-80700 Apple 3D body pose API: 17 joints, no hand or finger joints
Apple's `VNDetectHumanBodyPose3DRequest` (iOS 17.0+) returns a VNHumanBodyPose3DObservation (unverified). Its joint-name type lists 17 joints: topHead, centerHead, centerShoulder, left and right Shoulder, Elbow, Wrist, Hip, Knee, Ankle, root, spine (plus init(rawValue:)). No finger or hand joints. Read from developer.apple.com/tutorials/data/documentation/vision/vnhumanbodypose3dobservation/jointname.json (200). Search results only, not checked: forum reports of the sample failing on iOS 17 / Xcode 15 and on Vision Pro; the '91 joints' ARKit claim was not found in any result.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L510 tool","d862f37a:L516 tool"],"by":["claude-code"]} -->

## F-art-80702 Voice-motion videos: talking clips freeze the body during hand moves
Branch `claude/v15-voice-motion` at 47a07a7e2, `docs/reports/voice-motion/A.mp4` to `D.mp4` (blind judged, ranking D, B, A, C; key: A = dip on every stress, B = dips on a few stresses (what the code does now), C = today's un-told line, D = B with no talking clip). B's few-dip head logic is the one to ship. In B, during every hand move the shoulders and head go flat (breath and sway stop), the torso snaps about 6 px sideways on entry and exit, and a half-faded arm shows on change frames. Hands in B and A: four moves; D: one. Suggested fix: keep breath, sway and head running under a hand move, bring the move in from the torso's current position, no cross-fade. Suggested smallest talking set: `talk_right_presses` first, `talk_left_lifts` second, `talk_both_hands` later. These are recommendations, not decided. Not measured on a phone or with her own art. Evidence: VOICE_MOTION.md section 4.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L673 tool","d862f37a:L678 tool","d862f37a:L688 tool","d862f37a:L696 agent"],"by":["claude-code"]} -->

## F-tools-80704 Sandbox Python for video analysis: no cv2 or matplotlib
The sandbox has ffmpeg and ffprobe at /usr/bin and Python with numpy and PIL, but no cv2 and no matplotlib. Tried `import cv2` and `import matplotlib`; each failed with `ModuleNotFoundError: No module named 'cv2'` (and the matplotlib equivalent). Worked: track with numpy on raw frames piped from ffmpeg (-f rawvideo -pix_fmt rgb24 (unverified)), and draw the charts with PIL.

<!-- librarian {"since":"2026-12-22","evidence":["d862f37a:L558 tool","d862f37a:L629 tool","d862f37a:L634 tool"],"by":["claude-code"]} -->
