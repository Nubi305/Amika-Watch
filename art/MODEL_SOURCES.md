# 3D model sources (the public placeholders)

Her own 3D model and textures are private (D-009): never committed, never in tests, never sent anywhere. The app
reads her model at run time from the art pack the person imports. The repository holds only these placeholders. Each
is checked against its own license, which is recorded here. Both files live in `tools/live3d/`, because `art/` is
git-ignored apart from its listed sources (F-live-3d-3401).

## TestHumanoid.vrm (the default)

- **What:** a simple test humanoid in VRM 1.0, about 100 KB: 15 required bones plus the optional ones the stage
  drives; hair and skirt spring chains with leg and body colliders; 10 expressions; MToon materials.
- **Made by:** `tools/live3d/make_test_humanoid.py` (stdlib Python, deterministic; `tools/live3d/test_make_test_humanoid.py`
  checks that the committed file is what the script writes).
- **License:** written by this repository's own script; no third-party content. Its meta names the VRM Public
  License 1.0 (`https://vrm.dev/licenses/1.0/`) with redistribution and modification allowed and no credit needed.

## VRM1_Constraint_Twist_Sample.vrm (the second placeholder: MToon, hair springs, all 18 expressions)

- **Source:** `samples/VRM1_Constraint_Twist_Sample/vrm/VRM1_Constraint_Twist_Sample.vrm` in
  github.com/vrm-c/vrm-specification. Fetched from raw.githubusercontent.com at commit
  `94e82dd346fa6cf0337c4421728640e5252dd38e` (2026-12-19).
  - sha256 `12c2b97e95e700783a6a550dc0eee2d7880aeedccef9ae67bc4c5a2f0f2631a2`, 10,776,032 bytes.
  - Committed unchanged.
- **Made by:** pixiv Inc., in VRoid. VRM 1.0.
- **Contents:** 22 spring chains (79 joints), 13 colliders, MToon materials, node constraints (roll and aim), and
  the 18 preset expressions. It has no long skirt; the skirt path is tested on TestHumanoid.vrm.
  - The 18 presets: aa, angry, blink, blinkLeft, blinkRight, ee, happy, ih, lookDown, lookLeft, lookRight, lookUp,
    neutral, oh, ou, relaxed, sad, surprised.
- **License, read from the file's own `VRMC_vrm.meta` on 2026-12-19:**

  | field | value |
  |---|---|
  | licenseUrl | `https://vrm.dev/licenses/1.0/` (VRM Public License 1.0) |
  | copyrightInformation | (c) 2022 pixiv Inc. |
  | authors | pixiv Inc. |
  | commercialUsage | corporation |
  | allowRedistribution | true |
  | modification | allowModificationRedistribution |
  | creditNotation | unnecessary |
  | avatarPermission | everyone |
  | allowAntisocialOrHateUsage | false |
  | allowExcessivelySexualUsage | true |
  | allowExcessivelyViolentUsage | true |
  | allowPoliticalOrReligiousUsage | true |

  The sample's README in that repository says the same: "VRM Public License 1.0, (c) 2022 pixiv Inc." The
  repository root has no LICENSE file of its own (404 at that commit).
- **Not normalized.** Its bones rest at non-identity local rotations (VRoid's J_Bip bones). MotionDirector's turns
  go through `MotionRetarget` (AmikaCore), which turns each bone about the model's axes.
- **Only in Debug builds of the app.** Release builds exclude it (project.yml). It is for tests and for looking at
  MToon, springs and expressions on a real VRoid model.

## VRM1_Constraint_Twist_Sample_tuned.vrm (the same sample, springs tuned)

- **Made from:** `VRM1_Constraint_Twist_Sample.vrm` above, by `springcheck --tune` (tools/live3d/springcheck,
  Live3DTune) on 2026-12-19, again the same day with round 4's cloth grid (33 of 36 turn checks pass, from 27). Only the `stiffness` and `dragForce` of the long springs' joints in `VRMC_springBone`
  changed; the JSON was re-serialized and the binary chunk is byte for byte the original's.
  - sha256 `b3efa620d3c7faddaf309dc57a754efdba1c82c8c7b6cb251ffac83511e61775`. The tuner is deterministic on Linux:
    two runs wrote the same bytes.
- **License:** the original's (VRM Public License 1.0, (c) 2022 pixiv Inc.), whose meta allows modification with
  redistribution (`allowModificationRedistribution`). Its meta is unchanged.
- **Only in Debug builds of the app,** in place of the untuned file, which stays in the repository for the tuner's
  test. Release builds exclude it (project.yml).
