# 3D model sources (the public placeholders)

Her own 3D model and textures are private (D-009): never committed, never in tests, never sent anywhere. The app
reads her model at run time from the art pack the person imports. The repository holds only these placeholders. Both
are made by this repository's own script, from no other model. Both files live in `tools/live3d/`, because `art/` is
git-ignored apart from its listed sources (F-live-3d-3401).

## TestHumanoid.vrm (the default)

- **What:** a simple test humanoid in VRM 1.0, about 100 KB: 15 required bones plus the optional ones the stage
  drives; hair and skirt spring chains with leg and body colliders; 10 expressions; MToon materials.
- **Made by:** `tools/live3d/make_test_humanoid.py` (stdlib Python, deterministic; `tools/live3d/test_make_test_humanoid.py`
  checks that the committed file is what the script writes).
- **License:** written by this repository's own script; no third-party content. Its meta names the VRM Public
  License 1.0 (`https://vrm.dev/licenses/1.0/`) with redistribution and modification allowed and no credit needed.

## TestRig.vrm (the test rig: bones resting turned, loose springs, all 18 expressions)

- **What:** the same body as TestHumanoid, made the way VRoid exports models: every human bone rests at its own
  skewed local rotation (not normalized, so MotionRetarget's rest handling is exercised), the hair and skirt springs
  are loose until the spring tuner tunes them, the inverse bind matrices and colliders carry those rotations, and all
  18 VRM 1.0 expression presets are there (the four look presets bind nothing: it looks with its eye bones). About
  106 KB.
- **Why:** it replaces pixiv's `VRM1_Constraint_Twist_Sample.vrm`, which was a real third-party model rather than
  made-up test data (review-52, D-009). It was removed from the repository on 2026-12-20 with its tuning.
- **Made by:** `python3 tools/live3d/make_test_humanoid.py --rig tools/live3d/TestRig.vrm` (deterministic;
  `tools/live3d/test_make_test_humanoid.py` checks the committed file is what the script writes).
  sha256 `4d19195d019fedc5fae09db491031e5b03929ba1d006431cf80487c2b45af334`.
- **License:** written by this repository's own script; no third-party content. Its meta names the VRM Public
  License 1.0 with redistribution and modification allowed and no credit needed, as TestHumanoid's does.
- **Only in Debug builds of the app** and in springcheck's tests: `-AmikaLive3DModel rig` asks for it
  (Live3DModel.tunedRig). Release builds exclude it and its tuning (project.yml).

## TestRig_tuning.json (the test rig's springs, tuned)

- **What:** the spring tuner's choices for the test rig (`springcheck --tune tools/live3d/TestRig.vrm
  tools/live3d/TestRig_tuning.json`): a stiffness scale and drag for each of its 7 long springs. `SpringTuner.apply`
  rebuilds the tuned file from the rig and these choices; only the springs' `stiffness` and `dragForce` change.
  - The rebuilt file's sha256 on Linux, stored in the JSON: `a5ddf280e98f8b070cc200cd8fc8fa586e6266aea52fa11a2476c2bf51c83e79`. springcheck checks it on every run; with
    `LIVE3D_FULL_TUNE=1` (ci.yml's rest shard) it runs the whole grid again and must choose the same.
  - **The count is in-sample.** 12 of the rig's 21 turn checks pass tuned, 0 untuned. The rest are roll and pitch
    turns that barely move a chain hanging along the turn's axis, which no stiffness or drag changes.

## tools/her3d/base_body.npz (the body under the clothes)

- **What:** an adult woman's body in a T-pose without its head: 11,231 vertices, 11,156 quads, joints and bone weights.
- **Source:** MakeHuman's base mesh, macro targets and `game_engine` rig weights, from
  `github.com/makehumancommunity/mpfb2` at `30c159e4632ce72a6c0c6ec9650987cf432608cc`, by the MakeHuman team.
- **License:** CC0 1.0 for the assets (that repository's LICENSE.md, section C, and LICENSE.ASSETS.md). Its code is
  GPLv3: none of it is used, run or copied.
- **Made by:** `tools/her3d/extract_body.py`. sha256 `302a907de783672802d07ef1b76742584c761147e422bf29c0dd125f483bb2ee`.
- **Not in the app:** only `tools/her3d` reads it. The stand-in in `tools/her3d/standin/` is our own made-up design.
