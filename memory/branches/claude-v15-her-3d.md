---
title: Notes from branch claude/v15-her-3d
type: branch-notes
branch: claude/v15-her-3d
---
# Notes from branch `claude/v15-her-3d`

This branch's own notes, filed and saved on it by context-librarian: one entry per id, each added at the end. The home branch reads this file in by itself at its next sync and never edits it, so nothing here needs copying by hand; a note that starts "Replaces D-x" takes D-x's place there. Don't delete this file, and don't leave it out of a merge: a note the home branch hasn't read in yet is lost with it. In a merge conflict on it, keep this branch's side (the side that still has the file, when the other deleted it).

## D-85600 Her-3d stand-in is written by Python (tools/her3d/vrm.py), not by Blender or VRoid
Decision: the stand-in VRM 1.0 file is written by tools/her3d/vrm.py (unverified) from numpy arrays. The body comes from MakeHuman's CC0 base mesh data read by `tools/her3d/extract_body.py`. Why: the VRoid Studio, Blender and MakeHuman download hosts were refused by the agent proxy (see the tools finding on blocked hosts); the transcript gives no other reason. Rejected: Blender. bpy 5.3.1 from PyPI was installed in a scratchpad venv at L63, but the writer does not use it ('No Blender.').

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L44 agent","6ad6c1b4:L48 tool","6ad6c1b4:L63 agent","6ad6c1b4:L131 agent","6ad6c1b4:L145 agent"],"by":["claude-code"]} -->

## F-art-85600 Her-3d body source: MakeHuman base mesh data (CC0)
The stand-in's body comes from MakeHuman's CC0 base mesh. `tools/her3d/extract_body.py` reads the data in a clone of github.com/makehumancommunity/mpfb2 at 30c159e4632ce72a6c0c6ec9650987cf432608cc and writes `tools/her3d/base_body.npz` (11,231 vertices, 11,156 quads, head left out). LICENSE.ASSETS.md says the assets are CC0 1.0. The GPL source is not used or run. Bone positions come from `rigs/standard/rig.game_engine.json`.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L102 agent","6ad6c1b4:L104 tool","6ad6c1b4:L114 agent","6ad6c1b4:L119 tool","6ad6c1b4:L131 agent","6ad6c1b4:L136 tool"],"by":["claude-code"]} -->

## F-art-85601 VRoid Studio facts from web search (unconfirmed)
From web search results, not fetched pages: VRoid Studio v2.14 is the newest release found. It needs macOS 11+, with 16 GB recommended. The search did not confirm VRM 1.0 export; docs/research/MODEL_3D.md says it was added in v1.20, and that was not checked here. The VRoid guidelines point to Articles 5 and 11 of the Terms of Use, which were not retrieved. Nothing was found on BepInEx or plugin modding, so the terms must be read on vroid.com before any such use.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L47 tool","6ad6c1b4:L89 agent","6ad6c1b4:L97 tool","6ad6c1b4:L98 tool"],"by":["claude-code"]} -->

## F-art-85602 Spring checks on the her-3d stand-in (Linux, VRMKit 0.12.0)
`springcheck` on `t1.vrm` (20 springs, 60 checks): 0 of 60 pass as written and 44 of 60 after `springcheck --tune`, which took about 8 minutes on 4 cores. All 30 skirt checks pass after tuning. The 16 failures are on hair chains, for example `HairBang2 head yaw lag 83 ms`. Measured on Linux only, not on the phone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L297 agent","6ad6c1b4:L330 tool","6ad6c1b4:L331 tool","6ad6c1b4:L348 agent"],"by":["claude-code"]} -->

## F-art-85603 Stand-in previews render on Linux with three.js and @pixiv/three-vrm
The previews use three and @pixiv/three-vrm from npm in a scratchpad `web/` folder, shot by `web/shots.cjs` in a headless browser with WebGL. The 'GPU stall due to ReadPixels' driver message is harmless. A 404 for `m.vrm` appeared when the file was not yet written, so write the VRM before running the shots.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L123 agent","6ad6c1b4:L162 tool","6ad6c1b4:L169 tool"],"by":["claude-code"]} -->

## F-mac-85600 The person's Mac is recorded as Intel x64 with about 7 GB free
docs/research/MODEL_3D.md was changed from 'Apple silicon' to 'Intel, x64, about 7 GB free'. No source for the figure appears in the transcript, so treat it as unconfirmed until the user says so.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L298 agent"],"by":["claude-code"]} -->

## F-tests-85600 Lid-gap test must compare curves on one x grid
In `tools/her3d/test_her3d.py`, the blink test compared the two lid curves index by index and measured a gap of 0.0119 against a limit of 0.01, so it failed on a blink that was fine. The test now interpolates both curves on one shared x grid. 8 of 8 pass.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L304 tool","6ad6c1b4:L309 agent","6ad6c1b4:L315 tool"],"by":["claude-code"]} -->

## F-tools-85600 Blocked download hosts from the her-3d session
The agent proxy refused these hosts with HTTP 403 or no connection (curl gave 000): download.blender.org, download.vroid.com, vroid.com, files.makehumancommunity.org, extensions.blender.org. The MakeHuman GitHub page gave 403, while raw.githubusercontent.com gave 200 and the repo cloned through the git proxy. The proxy's notice says: 'Don't test which hosts work.' Use the allowed hosts, or ask the person to allow the host needed.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L44 agent","6ad6c1b4:L48 tool"],"by":["claude-code"]} -->

## F-ci-85600 check_all's app files parse passes without checking anything when the lead ref is not fetched
Replaces F-ci-2900.

git diff inside the for loop prints 'fatal: bad revision origin/claude/epic-brown-wgr4lg' and the loop runs zero times, so the step exits 0 (seen 2026-12-22 on claude/v15-her-3d). Fetch the lead branch by name before the gate when Swift app files changed.

<!-- librarian {"since":"2026-12-22","evidence":[],"missed":["2026-12-22 known_failure"],"by":["agent"]} -->

## D-85601 Her-3d: route A (headless script) is the pick for the 3D version of her; route B is the fallback; route C dropped
Decision: Route A, the headless script in tools/her3d (writes a rigged VRM 1.0 straight from a design file, no Blender), is the pick for the live 3D version of her. Route B (VRoid Studio by hand on the Intel Mac) is the fallback if A cannot get the private face close enough.
Why: only route A could be run in this environment. Route B is written steps only, not run, and needs about 10 GB, so at least 3 GB must be freed first. Route C was dropped because the network refused the VRoid, Steam and Wine downloads, and VRoid's guidelines restrict reverse engineering.
Rejected: route C, `vroid-studio-mcp` under Wine.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L530 agent","6ad6c1b4:L536 agent"],"by":["claude-code"]} -->

## F-art-85604 Her-3d route A stand-in: measured numbers on Linux
tools/her3d builds a VRM 1.0 stand-in from a design file: 30,248 triangles, 1.7 MB, 20 spring chains; `VRMModelCheck` accepts it. Hair and skirt turn checks: 0 of 60 before tuning, 44 of 60 after (all skirt checks pass; the 16 failures are in the bangs, side locks and outer back hair). The tuning is not in make.py yet. Weak spots: back hair reads as one flat sheet; the 'ou' mouth is not round and shows teeth; boots and the hair clip are crude. The her3d tests (python -m pytest -q tools/her3d (unverified), 8 passed) are not in check_all.sh or CI yet. Not measured: likeness, walking and turning, anything on an iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L391 tool","6ad6c1b4:L536 agent"],"by":["claude-code"]} -->

## D-85602 Her-3d factory locks itself offline before any library loads
Decision: `tools/her3d/make.py` calls `offline.lock()` (in `tools/her3d/offline.py`) before numpy or any other library loads. After the lock, opening a socket, looking up a host or starting another program is refused. `tools/her3d/test_offline.py` also runs the whole command under a Linux kernel filter that kills it at the first socket call.
Why: the lead's instruction: "Whatever you build must be provably offline, because the lead runs it on the private design: add a test that the factory opens no network connection."

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L581 tool","6ad6c1b4:L568 agent","6ad6c1b4:L575 agent"],"by":["claude-code"]} -->

## D-85603 Her-3d renderer and spring tuner are numpy-only
Decision: `tools/her3d/render.py` draws the VRM file and tools/her3d/tune.py (unverified) searches the long springs, both with numpy alone: no browser, no Blender, no graphics card, no network.
Why: the lead: "Keep it numpy-only if you can: I like that it needs no Blender."

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L581 tool","6ad6c1b4:L638 agent"],"by":["claude-code"]} -->

## F-art-85605 A Python-level lock alone misses native code in numpy, scipy and Pillow
The Python lock cannot see socket calls made by compiled code inside numpy, scipy and Pillow, so the kernel-filter test in `tools/her3d/test_offline.py` is needed. Check: with the `offline.lock()` call removed from `tools/her3d/make.py`, `tools/her3d/test_offline.py::test_make_locks_before_any_library_loads` failed ("1 failed, 10 deselected"). The kernel test runs on Linux only and is skipped on a Mac, where only the Python lock applies.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L560 tool","6ad6c1b4:L575 agent"],"by":["claude-code"]} -->

## F-art-85606 numpy spring checks match the Swift springcheck within one frame
tools/her3d/tune.py (unverified) checks agree with `tools/live3d/springcheck` to within one 17 ms frame on the same file; the search was trusted only after this comparison.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L713 agent"],"by":["claude-code"]} -->

## F-art-85607 Spring search on the stand-in takes about two minutes
The tools/her3d/tune.py (unverified) search on the stand-in `t2.vrm` took 82 s, 1 min 55 s in all, and 44 of 60 checks passed before the hair and skirt retune.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L722 tool","6ad6c1b4:L714 agent"],"by":["claude-code"]} -->

## F-tools-85601 her-3d span-fill raster is about twice as fast with identical output
The span-fill raster in `tools/her3d/render.py` cut one 620x620 frame from 4.6 s to 2.1 s; the output matched the old raster with max pixel difference 0.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L651 tool","6ad6c1b4:L659 tool"],"by":["claude-code"]} -->

## R-85600 Her-3d stays out of the phone app until the lead says it landed
From the her-3d brief: stay out of AmikaPhone/ and Shared/ until the lead says it landed (AmikaPhone/Live3D/Live3DStage.swift is the phone-side file in question).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L593 agent"],"by":["claude-code"]} -->

## D-85604 her-3d: plain os.fork is allowed under the offline lock
Decision: tools/her3d/offline.py refuses socket calls and starting another program (subprocess, os.system, exec, spawn, forkpty), but allows a plain os.fork, so multiprocessing can run the tuning on every core. The child is this same locked process copied.
Why: the tuning run in make.py through a multiprocessing pool raised `PermissionError: tools/her3d works offline and alone: os.fork refused`, so os.fork was removed from the refused list.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L981 tool","6ad6c1b4:L989 tool","6ad6c1b4:L994 agent"],"by":["claude-code"]} -->

## F-art-85608 her-3d offline lock refuses os.fork under multiprocessing
Tried: running the spring tuner (tune.py via make.py) with a multiprocessing pool under the offline lock. Error: `PermissionError: tools/her3d works offline and alone: os.fork refused` (from multiprocessing popen_fork.py _launch). Fixed by allowing plain os.fork in offline.py (see the decision on it). test_offline.py: 13 passed, 1 deselected.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L981 tool","6ad6c1b4:L994 agent","6ad6c1b4:L998 tool"],"by":["claude-code"]} -->

## F-art-85609 her-3d spring tuner results on Linux (not measured on a phone)
On the stand-in, the tuner passed 57 of 60 springchecks (HairBang1, HairBang2 and HairBang3 pitch failed); after a later tuning, the same checks also had HairBang2 pitch and HairSideLeft pitch failing on the drawn stand-in full make. A tune takes about 52 to 155 s on 4 cores with OPENBLAS_NUM_THREADS=1. Her-3d pytest: 19 passed in 22.10s. Not measured: likeness, walking, anything on an iPhone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L824 tool","6ad6c1b4:L870 tool","6ad6c1b4:L892 tool","6ad6c1b4:L998 tool"],"by":["claude-code"]} -->

## D-85605 Her-3d rest-pose colliders must not touch the body
Decision: leg colliders are replaced with ball colliders at down 0.55, 0.80 and 1.0 (radii 0.10, 0.11, 0.115), and each collider's radius is clamped to the gap so nothing touches at rest.
Why: the tuned preview showed the skirt resting wider than drawn, because the leg colliders pushed it at rest (L1309). The agent's note in make.py: a collider that already pushes at rest would hold the skirt or hair off its shape.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1309 agent","6ad6c1b4:L1310 agent","6ad6c1b4:L1417 agent"],"by":["claude-code"]} -->

## D-85606 Her-3d preview runs each movement in one process
Decision: preview.py simulates every frame of one movement in a single process (play() (unverified)), not a multiprocessing pool.
Why: the pool run failed with `PermissionError: tools/her3d works offline and alone: os.fork refused` (L1044); the single-process preview then ran several times faster, 1m55 to 2m52 real per character (L1397).
Rejected: the process pool (refused by the offline lock).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1044 agent","6ad6c1b4:L1383 agent","6ad6c1b4:L1387 tool","6ad6c1b4:L1397 agent"],"by":["claude-code"]} -->

## F-art-85610 Her-3d preview: clip_pose KeyError on joints without pitch_yaw_roll
Using a pose sheet from origin/claude/v15-motion-clips in tools/her3d/preview.py: `KeyError: 'pitch_yaw_roll'` at `clip_pose`, because finger joints have no `pitch_yaw_roll` key. Fixed by iterating only the bones that have it. Pose sheets: docs/reports/pose-sheets/ (talk_both_hands, think, laugh).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1355 tool","6ad6c1b4:L1364 agent","6ad6c1b4:L1342 tool","6ad6c1b4:L1350 tool"],"by":["claude-code"]} -->

## F-art-85611 Her-3d drawn stand-in likeness numbers on Linux
standin_drawn after the tuning in this session: front silhouette 0.943 colour 8.2; side 0.93 colour 11.7; back 0.942 colour 9.8. Most off: side neck and shoulders colours 17 apart; back upper skirt 16 apart; side chest and arms 14 apart. Standin tune passes 57 of 60, failing HairBang1/2/3 pitch. Measured on Linux only; not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1387 tool","6ad6c1b4:L1404 tool"],"by":["claude-code"]} -->

## F-tools-85602 A Bash rm with a wildcard after cd is refused by the safety check
`rm -f pv_*/*` after a `cd` was denied: "Dangerous rm operation detected: 'pv_*/*'". Claude Code cannot follow the cd, so it cannot see what the target removes. Use the full path with the wildcard, and leave out the cd. Nothing was removed; the agent did not work around the check.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1329 tool"],"by":["claude-code"]} -->

## D-85607 Her-3d leg clearance: slimmer bars across the shins, thigh balls kept
Decision: leg clearance in tools/her3d/make.py uses bars lying across the shins, thigh balls kept, slimmed so the skirt has room.
Why: the hanging skirt chains slide off a ball and round the trailing shin (L1541); the bars sit 3 mm from the resting skirt, so when only the hips tilt the skirt lands on the legs at once and hardly swings (L1577). A reduction of 0.03 m kept the leg test at 0 on both characters, and 0.06 m reached 66 and 26 pixels (L1579).
Rejected: bigger balls on the shins (L1541); full-size bars (L1577).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1541 agent","6ad6c1b4:L1550 agent","6ad6c1b4:L1577 agent","6ad6c1b4:L1579 tool","6ad6c1b4:L1592 agent"],"by":["claude-code"]} -->

## D-85608 Her-3d back hair lock lengths follow the built locks
Decision: drawings.py lengthens each back lock to the length it is given, up to three passes, and hair.drape takes behind=True for back locks.
Why: the code assumed the longest lock always reaches its random extreme, and no lock does (L1730); the comment in drawings.py says each lock is shortened by chance and by its place, so it is measured then made up (L1746). The back hair ends where drawn after this (L1781).
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1730 agent","6ad6c1b4:L1746 agent","6ad6c1b4:L1769 agent","6ad6c1b4:L1781 agent"],"by":["claude-code"]} -->

## D-85609 Her-3d test_offline spring bar loosened to 7 missed springs
Decision: tools/her3d/test_offline.py allows up to 7 of the 60 springs to miss the check (it was 5, then 6). This loosens a bar; it is not a fix.
Why: the Swift springcheck itself misses six of the sixty on this file, so the test is set to match it (L1795). Whether the gate's springcheck step fails on these is not verified.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1645 agent","6ad6c1b4:L1786 tool","6ad6c1b4:L1795 agent"],"by":["claude-code"]} -->

## D-85610 check_all.sh runs the her-3d tests in the gate
Decision: .github/scripts/check_all.sh adds tools/her3d to its Python test list, next to tools/live3d.
Why: not stated.
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1658 agent"],"by":["claude-code"]} -->

## F-art-85612 Her-3d tools/her3d tests take about 5 minutes; preview pictures about 2.5 minutes each
Run from /home/user/Amika-Watch with OPENBLAS_NUM_THREADS=1: `python -m pytest -q -p no:cacheprovider tools/her3d --durations=8` gave `34 passed in 304.91s`. An earlier run gave `1 failed, 30 passed in 208.09s`, the failure being `test_she_comes_close_to_the_drawings_in_every_view` on untuned springs. `tools/her3d/preview.py` through pv.sh took about 2 to 2.5 minutes per character. Run these in the background and read the output file.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1466 tool","6ad6c1b4:L1489 agent","6ad6c1b4:L1594 agent","6ad6c1b4:L1608 tool","6ad6c1b4:L1799 tool"],"by":["claude-code"]} -->

## F-art-85613 Her-3d leg parts are named LegLeft and BootLeft; a name filter on 'leg' hides nothing
A leg-hiding script that filtered parts by 'leg' read 0 on every file, which proved nothing. The leg parts are named `LegLeft` and `BootLeft`. test_offline.legs_through (unverified) counts pixels where a leg shows through the skirt: it read up to 372 on the old `standin.vrm` without the shin colliders and 68 with them, and 146 and 19 on two older builds; with the bars in make.py it reads 0 on both `standin.vrm` and `standin_drawn.vrm`.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1510 tool","6ad6c1b4:L1515 agent","6ad6c1b4:L1520 tool","6ad6c1b4:L1524 agent","6ad6c1b4:L1564 tool","6ad6c1b4:L1567 agent"],"by":["claude-code"]} -->

## F-art-85614 Bigger colliders on the shins do not stop the hanging skirt chains; bars across the shin do
Bigger balls on the shins did not help: the hanging chains slide sideways off a ball and round the leg. A bar lying across the leg cannot be slid round. Bars across the shins, with the thigh balls kept, cut the leg-through total from about 500 to 165 pixels on `standin.vrm` and from 408 to 183 on `standin_drawn.vrm`.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1541 agent","6ad6c1b4:L1546 tool","6ad6c1b4:L1550 agent"],"by":["claude-code"]} -->

## F-art-85615 Her-3d spring tuner and Swift springcheck now name the same failing springs (within a frame)
`tools/her3d/tune.py` and `tools/live3d/springcheck` were compared spring by spring: lag readings differ by about 1 to 2 ms. After the tuner's upper lag limit was set to `LATEST = 0.25 - 2 * DT`, the FAIL lists match. Final step 2 count by springcheck: 54 of 60 on `standin_drawn`, 55 of 60 on `standin`.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1635 tool","6ad6c1b4:L1639 agent","6ad6c1b4:L1641 tool","6ad6c1b4:L1644 agent","6ad6c1b4:L1786 tool"],"by":["claude-code"]} -->

## F-art-85616 Her-3d step 2 measured on Linux: likeness, triangles and springs
`standin_drawn` (Ione, drawn): triangles 32174, 7 images, 20 springs. Likeness (silhouette / colour): front 0.944 / 8.2, side 0.93 / 12.0, back 0.942 / 9.3. `standin` (Wren): triangles 34808, under the test bar of 40,000. Phone cost (triangles, textures, outlines) not measured.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1681 tool","6ad6c1b4:L1748 tool","6ad6c1b4:L1786 tool","6ad6c1b4:L1799 tool"],"by":["claude-code"]} -->

## D-85611 Her-3d hair fixes are made on a scratch copy while the gate runs
Decision: the agent copies tools/her3d to a scratch folder (w/her3d) and keeps the current clips as the 'before' set; the repo copy is not changed until the gate is 0.
Why: the gate keeps testing the pushed code, so the agent works on a copy and keeps the current clips as the "before" set.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1828 agent","6ad6c1b4:L1829 agent"],"by":["claude-code"]} -->

## F-art-85617 Her-3d hair movement on the Linux stand-in (not measured on a phone)
Measured with movement.py on the stand-in. Before the hair change: walk fringe gap 30.7 mm, fringe turn 43.4 mm, hair in arms 0; turn fringe gap 54.5 mm, hair in arms 1. After the bars under the hair in make.py: walk fringe gap 9.8 mm, hair in arms 22; turn fringe gap 23.5 mm, hair in arms 97. After the tune with HOLD 5.0 and FRINGE 0.03: turn fringe gap 7.4 mm, hair in arms still 97. Long hair holds within about 4 degrees of straight when she stands still. Open: hair goes into the arms on the turn clip.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L1844 tool","6ad6c1b4:L1856 tool","6ad6c1b4:L1862 tool","6ad6c1b4:L1867 agent"],"by":["claude-code"]} -->

## D-85612 Her-3d: side hair locks get firmer springs and bars across her front
Decision: the side locks get firmer springs, and bars across her front give them something to rest on; then both characters are rebuilt with a full spring search.
Why: not stated. The transcript shows the lock bend and hair-in-arms measurements on the walk, turn and laugh clips that came before it.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2034 tool","6ad6c1b4:L2049 agent","6ad6c1b4:L2064 tool"],"by":["claude-code"]} -->

## F-art-85618 Her-3d drawn stand-in: springcheck fails the hair springs
On the drawn stand-in (`tools/her3d/standin_drawn`), swift run springcheck <vrm> (unverified) in tools/live3d/springcheck fails the hair springs (HairBack1 to HairBack7 pitch and roll, HairSideLeft and HairSideRight pitch, roll and yaw), with lags from -17 to 50 ms. The skirt springs pass. tools/her3d/tune.py's passes() (unverified) therefore judges skirt springs by springcheck's bars and hair by its own rules. Not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2116 tool","6ad6c1b4:L2167 tool"],"by":["claude-code"]} -->

## F-art-85619 Her-3d step 2 likeness after the drawn-stand-in fixes (Linux)
Silhouette overlap and Lab colour distance for the drawn stand-in, after the step-2 fixes: front 0.953 / 7.8, side 0.940 / 11.4, back 0.950 / 9.1. Before the fixes: 0.944 / 8.2, 0.930 / 12.0, 0.942 / 9.3. Measured on Linux; not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2108 tool","6ad6c1b4:L2156 agent"],"by":["claude-code"]} -->

## F-tests-85601 Side work during a running gate is read-only or single-core
While `check_all.sh` runs, a worker does only read-only work or single-core work, run as OPENBLAS_NUM_THREADS=1 nice -n 19 <python> (unverified), so the gate's timing tests stay valid. The her-3d face worker did this during its gate run.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2212 agent","6ad6c1b4:L2213 agent"],"by":["claude-code"]} -->

## D-85613 Her-3d thinking hand is placed by named chin contact nodes
Decision: a thinking hand is placed by two named nodes under the head bone, `contactChin` (on the skin at the front of the chin) and `contactChinFinger` (half a finger out along the skin's normal), in tools/her3d/contact.py. The index finger's middle bone is taken to `contactChinFinger`, so a clip lands on any face. On both made-up faces the curled finger touches within 0.3 mm (Linux).
Why: the earlier hand went into the chin; the test docstring says "The hand once went into the chin. The model names the place, so that a clip lands on any face."

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2498 agent","6ad6c1b4:L2543 agent","6ad6c1b4:L2553 tool","6ad6c1b4:L2606 tool","6ad6c1b4:L2621 agent"],"by":["claude-code"]} -->

## D-85614 Her-3d hair crown uses CORNER = 14.0
Decision: hair.py sets `CORNER = 14.0`, and over the crown (crown=True) the lock outline is refined row by row.
Why: over the crown the outline showed every corner. Counts for corner values 999, 14, 12 and 10 were compared; 14 was picked for the fewest extra triangles that still follow the crown (L2440 numbers; L2444 applied).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2430 tool","6ad6c1b4:L2440 tool","6ad6c1b4:L2444 agent"],"by":["claude-code"]} -->

## D-85615 Her-3d jaw blend values
Decision: face.py uses `smooth(-0.3, 0.45, -c)` for the jaw, and `1 - 0.30 * smooth(0, 0.9, -c)` on the lower outline.
Why: the sharpest turn of the jaw outline over 0.05 head heights (jawline in jaw3.py) was smallest with these values: max turn 19 to 27 degrees on the drawn face versus 21 to 32 before (L2365, L2369).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2359 agent","6ad6c1b4:L2360 tool","6ad6c1b4:L2365 tool","6ad6c1b4:L2369 agent"],"by":["claude-code"]} -->

## F-art-85620 Her-3d sealed.py kills native socket calls with SIGSYS (Linux)
`tools/her3d/sealed.py` runs a script with the network shut by a seccomp filter set by the process itself. When the test calls socket from native code, the kernel kills it and the test prints `sealed: a test call from native code was tried and the kernel killed it (SIGSYS)`. This is the filter working, and it runs on Linux only. A Mac needs Wi-Fi off as well (GUIDE.md).

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2678 tool","6ad6c1b4:L2592 tool"],"by":["claude-code"]} -->

## F-art-85621 Her-3d contact node is absent in the old model
Running the thinking-hand touch check on `before_face.vrm` raised `KeyError: 'contactChin'`, because older models have no `contactChin` node. Only models rebuilt by make.py with contact.py carry `contactChin` and `contactChinFinger` under the head bone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2531 tool","6ad6c1b4:L2543 agent"],"by":["claude-code"]} -->

## F-art-85622 Her-3d drawn stand-in likeness on Linux
`standin_drawn` likeness (Linux, not measured on a phone): front silhouette 0.953 and colour 7.8; side 0.94 and colour 11.4; back 0.95 and colour 9.1. Most off: the side outline at the chest and arms is 23 mm too far out (front.wrist, outfit.sleeve), and the side neck and shoulders are 18 mm too far out.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2674 agent","6ad6c1b4:L2678 tool"],"by":["claude-code"]} -->

## F-build-85600 Her-3d offline venv installs from hashed wheels
A fresh Python 3.13 venv installs the offline set with pip install --no-index --find-links <wheels> --require-hashes -r requirements.lock (unverified); the lock holds SHA-256 hashes per wheel (macOS and Linux). The wheel list came from `pypi.py`. Installed: numpy 2.5.5, scipy 1.18.1, pillow 13.0.0, fast_simplification 0.2.0.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2577 agent","6ad6c1b4:L2592 tool","6ad6c1b4:L2579 tool"],"by":["claude-code"]} -->

## F-tests-85602 Her-3d jaw/profile/crown/lids/thinking tests are slow; a 118 s timeout kills them
`test_drawings.py -k "jaw or profile or crown or lids or thinking"` took 60 to 173 s on this Linux box. Run under `timeout 118`, it was killed with `Exit code 143` and `Terminated` (L2601). Run it with a 600000 ms timeout, or in the background, and read the output file.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2601 tool","6ad6c1b4:L2604 agent","6ad6c1b4:L2606 tool","6ad6c1b4:L2612 tool","6ad6c1b4:L2621 agent"],"by":["claude-code"]} -->

## F-art-85623 Her-3d clip must start at rest when the hand goes to the chin
Finding the chin hand once left her in the held pose, so the clip began there and her hair whipped back. Fixed in tools/her3d/preview.py: the rest pose is set after the held key, not before the loop. Test test_a_clip_starts_at_rest_even_when_its_hand_goes_to_the_chin in tools/her3d/test_drawings.py fails when that rest-pose line is taken out of preview.py (AssertionError at test_drawings.py:305) and passes with the fix. Before that, the test failed with `NameError: name 'preview' is not defined` until import preview  # noqa: E402 (unverified) was added after `import make`.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2796 agent","6ad6c1b4:L2800 tool","6ad6c1b4:L2806 agent","6ad6c1b4:L2807 tool","6ad6c1b4:L2815 agent"],"by":["claude-code"]} -->

## F-art-85624 Her-3d: lead's picture review closed both MUSTs on dc0068709
The lead reviewed every picture of dc0068709 and judged by pictures only: the jaw at 20 to 60 degrees is right, the crown is round, and the hand rests on the chin in the thinking clip. Both MUSTs are closed. The lead asked for the gate to finish and the cleared sha to be pushed, then likeness numbers no worse at front, side and back, one before-and-after sheet for the four views, and the sealed-run proof. Not measured on a phone.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2830 tool"],"by":["claude-code"]} -->

## R-85601 Her-3d sealed run must be proven with strace before private data runs
Before anything private runs, tools/her3d/sealed.py (unverified) is proven on a machine state with all downloads present: list every process it starts; show that a socket, a DNS lookup and a subprocess with network each fail inside it; show that nothing is written outside the output folder. Use strace or an equivalent, not only Python hooks. The lead repeats this proof himself. Lead's words: "prove the sealed run: `sealed.py` on a machine state with all downloads present: list every process it starts, show that a socket, a DNS lookup and a subprocess with network each fail inside it and that nothing is written outside the output folder (strace or an equivalent, not only Python hooks). I repeat that proof myself before anything private runs." Why: lead's instruction, 2026-12-22.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L2830 tool"],"by":["claude-code"]} -->

## D-85616 Her-3d parked on the lead's word; untested WIP pushed with [skip ci]
Decision: stop the running full gate on dc0068709 (its tools tests were at 72% and never reached an exit code), commit the untuned her-3d work, and push it to claude/v15-her-3d as 2dc78455f with [skip ci]. Start again only when the lead writes. Next three steps are in tools/her3d/NEXT.md.
Why: the lead said to park: "The lead says to park." The worker's stated reason for pushing was "committing and pushing what I have".
Rejected: not stated.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L3157 agent","6ad6c1b4:L3165 agent","6ad6c1b4:L3170 agent","6ad6c1b4:L3174 tool"],"by":["claude-code"]} -->

## F-art-85625 Her-3d art tests on dc0068709 (Linux): 291 passed in 461 s
On dc0068709 the her-3d art pytest run printed `291 passed in 461.41s (0:07:41)`. The tools pytest run was stopped at 72% and never finished, so the full her-3d gate has no exit code for that sha.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L3162 tool","6ad6c1b4:L3165 agent"],"by":["claude-code"]} -->

## F-tools-85603 Linux PC has strace, unshare and gdb; ltrace, bpftrace and perf are missing
Checked with `which strace ltrace bpftrace unshare perf gdb`: printed /usr/bin/strace, /usr/bin/unshare and /usr/bin/gdb, and exited with code 2 (ltrace, bpftrace and perf not installed). strace is the tool for the sealed-run proof in R-85601.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L3002 agent","6ad6c1b4:L3004 tool"],"by":["claude-code"]} -->

## F-tools-85604 sealed.py Linux filter: syscall numbers for x86_64 and aarch64 only (from reading, not tested)
Reading tools/her3d/sealed.py: its Linux filter selects syscall numbers by machine type, `{"x86_64": (41, 42, 425), "aarch64": (198, 203, 425)}`, and does not check the architecture. The worker's reading is that 32-bit and x32 network calls are therefore not blocked. This is not tested. The strace proof in R-85601 is still required before private data runs.

<!-- librarian {"since":"2026-12-22","evidence":["6ad6c1b4:L3002 agent","6ad6c1b4:L3176 agent"],"by":["claude-code"]} -->
