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

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L95 agent","a9a9b8c5:L340 tool","a9a9b8c5:L344 agent","a9a9b8c5:L349 tool"],"by":["claude-code"]} -->

## F-build-3400 VRMKit does not compile on this Linux PC
Tried: `swift build --target VRMKit` in a scratch clone of VRMKit 0.9.0. Error: `error: no such module 'UIKit'` (Sources/VRMKit/Extensions/PlatformTypes.swift:6). So VRMKit and the RealityKit stage are checked only by the macOS Compile job, not by check_all.sh on Linux.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L120 agent","a9a9b8c5:L124 tool","a9a9b8c5:L128 agent"],"by":["claude-code"]} -->

## F-live3d-3400 MotionDirectorTests gaze test fails on five seeds
`swift test` in the step 2 copy: `theHeadFollowsBigShiftsAndTheEyesKeepTheGaze(seed:)` fails at MotionDirectorTests.swift:206 and :207. The check that head yaw plus eye yaw equals the traced gaze is off by 0.28 to 6.5 (limit 0.01), on seeds 7 and others. Not fixed yet.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L529 tool"],"by":["claude-code"]} -->

## F-tools-3400 glTF validator checks only core glTF for a VRM file
`npm install gltf-validator@2` in a scratch directory left the module missing: `Error: Cannot find module 'gltf-validator'`. A plain `npm install gltf-validator` worked. Validating `art/placeholder3d/TestHumanoid.vrm` gives 0 errors, 0 warnings, 8 infos, but the validator reports `VRMC_vrm`, `VRMC_springBone` and `VRMC_materials_mtoon` as UNSUPPORTED_EXTENSION, so the VRM parts are not checked by it.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L232 agent","a9a9b8c5:L233 tool","a9a9b8c5:L236 agent","a9a9b8c5:L237 tool"],"by":["claude-code"]} -->

## F-tools-3401 matplotlib is missing on this PC; preview with a scratch venv
Tried: `import matplotlib, numpy` with the bridge venv and with system `python3` both failed with `ModuleNotFoundError: No module named 'matplotlib'`. A preview image was made instead in a scratch venv (`python3 -m venv pv`) with numpy and pillow installed.

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L242 agent","a9a9b8c5:L246 tool","a9a9b8c5:L250 agent"],"by":["claude-code"]} -->

## F-tools-3402 Swift can be built in a copy of AmikaCore while check_all runs
A copy of AmikaCore's Sources with a Package.swift in the scratch directory (`/tmp/claude-0/s/311401631289/scratchpad/corecopy`) builds on Linux (`Build complete! (40.98s)`) and runs `swift test` without touching the repo that check_all is testing. Editing repo sources while check_all runs makes its result invalid (F-tests-2701).

<!-- librarian {"since":"2026-12-18","evidence":["a9a9b8c5:L454 agent","a9a9b8c5:L504 agent","a9a9b8c5:L512 tool"],"by":["claude-code"]} -->
