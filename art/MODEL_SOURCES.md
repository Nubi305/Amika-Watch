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

## VRM1_Constraint_Twist_Sample_tuning.json (the same sample's springs, tuned)

- **What it is:** the spring tuner's choices for the sample above (a stiffness scale and a drag for each of its 12
  long springs), written by `springcheck --tune VRM1_Constraint_Twist_Sample.vrm VRM1_Constraint_Twist_Sample_tuning.json`
  (tools/live3d/springcheck, Live3DTune) on 2026-12-19, with round 4's cloth grid. It is 1 KB: the repository no longer
  keeps the 10.8 MB tuned copy (review-52). `SpringTuner.apply` rebuilds the tuned file from the sample and these
  choices; only the `stiffness` and `dragForce` of the long springs' joints in `VRMC_springBone` change, the JSON is
  re-serialized and the binary chunk is byte for byte the original's.
  - The rebuilt file's sha256 on Linux, stored in the JSON: `b3efa620d3c7faddaf309dc57a754efdba1c82c8c7b6cb251ffac83511e61775`
    (the same bytes the removed tuned copy had). springcheck checks it on every run; with `LIVE3D_FULL_TUNE=1` (ci.yml's
    rest shard) it runs the whole grid again and must choose the same.
  - **The count is in-sample.** 33 of the sample's 36 turn checks pass tuned (0 untuned on this grid's measure; round 3's
    tune passed 27). The tuner chose these numbers on this very sample, so the count says how well it fits this model
    and nothing about her own model, which is tuned on import and measured then.
- **License:** the original's (VRM Public License 1.0, (c) 2022 pixiv Inc.), whose meta allows modification with
  redistribution (`allowModificationRedistribution`). Its meta is unchanged.
- **Only in Debug builds of the app,** with the untuned sample: the app writes the tuned file to Caches the first time
  `-AmikaLive3DModel twist` asks for it (Live3DModel.tunedSample). Release builds exclude both (project.yml).
