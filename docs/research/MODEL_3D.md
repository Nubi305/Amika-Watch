# Making her 3D model privately (2026-12)

The question: how do we make a VRM 1.0 model of her (humanoid, with spring bones for long hair and a long skirt)
that the live 3D track (D-605) can drive? Her drawings may never go to a hosted service (D-009). The machines are
the CPU build box (4 cores, 15 GB, no GPU) and the person's Mac (Intel, x64, about 7 GB free), which can be operated by screen
control once it is connected.

## The private run, step by step (offline)

For whoever holds the private drawings. Steps 1 and 2 need a network and no drawing; from step 3 on, nothing needs one. How to
fill in the design is in `tools/her3d/GUIDE.md`. Every command runs from the repository's top folder.

**1. Download four packages** with Python 3.13 (any other version: the hashes below won't match, and pip stops):

    python3.13 -m venv ~/her3d
    ~/her3d/bin/pip download --only-binary :all: --require-hashes -r tools/her3d/requirements.lock -d ~/her3d-wheels

That is every download there is: one file per package, 58 MB on 64-bit Linux. pip fetches only the file that fits your machine
and refuses one whose SHA-256 isn't in the list. The body mesh (`tools/her3d/base_body.npz`, 261,635 bytes) is already in the repository.
There are no model weights, no fonts and no programs to fetch.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| `numpy-2.5.5-cp313-cp313-macosx_10_13_x86_64.whl` | 14,747,053 | `228e3d90e967495d61ddc79dd64e95267aae3bcf1b1c516a6186429106a0b444` |
| `numpy-2.5.5-cp313-cp313-macosx_11_0_arm64.whl` | 10,744,599 | `7e71ac4284c700afa654e2d15b1b174166710dca932f24045e5dc92001b5bda0` |
| `numpy-2.5.5-cp313-cp313-macosx_14_0_arm64.whl` | 5,508,218 | `e0cf407a83118faf0463ade48a4533982f1737c7c58aac29e08855f7d9ad2977` |
| `numpy-2.5.5-cp313-cp313-macosx_14_0_x86_64.whl` | 6,794,377 | `ac910558645a4b006f70596b450712b8564730c1b2ac10291fcedd656d321ec0` |
| `numpy-2.5.5-cp313-cp313-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl` | 15,278,148 | `ae2b8285d0b4eed24739c3ca9ec0fa424a0247489c01e1d5fe2815a599e11d33` |
| `numpy-2.5.5-cp313-cp313-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl` | 15,713,899 | `824025655df929268bfe6b47ed91a00d14209a6f760847cf150be446829e1ce4` |
| `scipy-1.18.1-cp313-cp313-macosx_10_15_x86_64.whl` | 31,089,958 | `3ab3523da44749156e1f68b464dc56af11ae4cbc5c739a49d05f32b982eca9f3` |
| `scipy-1.18.1-cp313-cp313-macosx_12_0_arm64.whl` | 28,715,106 | `e6fb6a55cc0ba97b59a1f288fb86dc6fce8bdfc0fffcbfd015e3a954bf2a2d93` |
| `scipy-1.18.1-cp313-cp313-macosx_14_0_arm64.whl` | 20,456,846 | `ea324d9dd34c38bfb9bec8ca4d1b407db97dbb74029f566b8e322b1b6fe56fe6` |
| `scipy-1.18.1-cp313-cp313-macosx_14_0_x86_64.whl` | 23,087,986 | `75b00eb8fb802090aa903f4ea1c7f5a584779f967361e68b7e98e531cc2d7174` |
| `scipy-1.18.1-cp313-cp313-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl` | 33,998,146 | `d416b16cccfd70fbf62400e84d0bb2f4e6af519a45557f1692c749b37f14b315` |
| `scipy-1.18.1-cp313-cp313-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl` | 35,312,578 | `fdaf5ea890a6183d0565f51a61799d67081bd5b1cf03c5f4b3fd3732108625c9` |
| `pillow-13.0.0-cp313-cp313-macosx_10_13_x86_64.whl` | 5,568,469 | `ef5fe6b7db3f501c56000ba8fe7c7e1a35ca1d45824fbeb95a67daa85cff4dbe` |
| `pillow-13.0.0-cp313-cp313-macosx_11_0_arm64.whl` | 4,852,187 | `f11a3c1358bb3c68012a7b1f41b223c3db9f7bfde90b481df028cfe1c3363313` |
| `pillow-13.0.0-cp313-cp313-manylinux_2_27_aarch64.manylinux_2_28_aarch64.whl` | 6,515,908 | `19b66ca0a4d25cc0200b381ce824c7ea090db61427315e73cfb05dbf1b35c369` |
| `pillow-13.0.0-cp313-cp313-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl` | 7,142,544 | `5f56499c1a74d2b862beb0c33b8016f99d095858455df9d21583bbbc1c15b582` |
| `fast_simplification-0.2.0-cp313-cp313-macosx_10_14_x86_64.whl` | 155,247 | `e88df81992d2594c3122e533d436529e4bb45aafba5b329cd7feb9cb1d853ed8` |
| `fast_simplification-0.2.0-cp313-cp313-macosx_11_0_arm64.whl` | 148,471 | `e82719f90e6649595f593a9d1ab859917e2b14dc203682cf290f91291431f5b9` |
| `fast_simplification-0.2.0-cp313-cp313-manylinux_2_24_aarch64.manylinux_2_28_aarch64.whl` | 274,351 | `6f011e846bf875891e3e1028bf34d89c088c74479faa91548e6ff17f0d555fe0` |
| `fast_simplification-0.2.0-cp313-cp313-manylinux_2_24_x86_64.manylinux_2_28_x86_64.whl` | 286,813 | `a8784fd759a69336f6886429905b3b12de3e40635fed0b6fded66abe2c7d20c4` |

**2. Install from those files,** still without a drawing in sight:

    ~/her3d/bin/pip install --no-index --find-links ~/her3d-wheels --require-hashes -r tools/her3d/requirements.lock

**3. Turn the network off** (on a Mac: Wi-Fi off, cable out). The next steps don't rely on it, but it costs nothing.

**4. Prove the wall holds, and rehearse on the made-up character:**

    ~/her3d/bin/python tools/her3d/sealed.py make.py --design tools/her3d/standin_drawn --out /tmp/rehearsal.vrm

Its first line must be `sealed: a test call from native code was tried and the kernel killed it (SIGSYS)` (Linux) or `... the sandbox
refused it` (Mac). If the wall isn't there, it says so and runs nothing. `sealed.py` puts the whole build behind that wall: Linux's kernel kills
the process, and anything it starts, at the first network call, whichever library makes it; on a Mac the system's sandbox denies every
network operation. So a file at the end is the proof: a build that tried to call out would have died without one. On this
box the file is 2,649,324 bytes with SHA-256 `26f2eac5dc62efa2a94bf487e21144d831499dfcc671d8a4869e5cd8f69744b1`; another processor may round differently, so a different hash there is no alarm.

**5. Make the design folder outside the repository,** say `~/private/her`: `front.png`, `side.png`, `back.png` and `settings.json` (GUIDE.md, steps 2 and 3).

**6. Build her** (about 2.5 minutes on 4 cores) and **7. draw the previews** (about 2.5 more):

    ~/her3d/bin/python tools/her3d/sealed.py make.py --design ~/private/her --out ~/private/her/her.vrm
    ~/her3d/bin/python tools/her3d/sealed.py preview.py ~/private/her/her.vrm --design ~/private/her --out ~/private/her/look

**8. Read `look/likeness.json`,** correct the marks it names, repeat 6 and 7. 0.93 overlap or more and a colour distance under 12 is what the made-up drawings reach.

**9. Before you stop:** `git status --short` must list nothing from the private folder. Both scripts write only to the paths after `--out`.

**What the wall does not cover:** the pictures afterwards. Opening them in a chat with a hosted assistant, a synced folder (iCloud
Drive, Dropbox) or a web viewer sends them out. Look at them in an ordinary image viewer on that machine.

**What was checked and what wasn't.** On Linux x86-64: steps 1, 2, 4, 6 and 7 with the made-up drawings, and a test
(`tools/her3d/test_offline.py`) runs them behind the wall in every gate. The Mac's sandbox line was not run by us, as no Mac was available;
its own check in step 4 stops it if it doesn't hold.

## Three routes compared (2026-12-22, docs/briefs/her-3d.md step 1)

| Route | Ran here | Result |
| --- | --- | --- |
| A: our own script, `tools/her3d/make.py` | Yes | A finished VRM 1.0 in seconds; pictures in `docs/img/her3d/` |
| B: VRoid Studio by hand on the Mac, then a script | No, it needs the Mac | Steps and time below |
| C: vroid-studio-mcp driving VRoid under Wine | No, dropped | See below |

**Pick: A.** The head is a height field in the front view, so eyes, mouth and every expression are curves taken from the
drawing and lifted onto the face. That is where a likeness lives, and it needs no person and no hosted service. B stays
the fallback if the lead judges the private design's face not close enough.

**A in practice.** It did not need Blender: numpy builds the meshes and writes the VRM. The body, hands included, comes
from MakeHuman's CC0 base mesh (art/MODEL_SOURCES.md). Hair, clothes and face are ours. Step 1's pictures
were drawn by three-vrm, an independent VRM 1.0 player; step 2's by our own `render.py`, which needs no browser.

**A, measured on the stand-in at step 1** (what step 2 changed is in the next section; this container, 4 cores):

- 30,248 triangles, 8 textures, 1.7 MB, 20 springs. `VRMModelCheck` accepts it, tuned or not.
- Spring checks: 0 of 60 pass as written, 44 of 60 after `springcheck --tune`. All 30 skirt checks pass. The 16 that
  fail are 4 on the back hair's two outer chains, 4 on the side locks and 8 on the bangs.
- That tune took 8 minutes here, so the springs have to be tuned before the file reaches the phone.
- Not measured: anything on an iPhone, walking and turning, likeness to a drawing (the stand-in was made from numbers,
  not from a drawing).

**A, what was weak at step 1:** the back hair is flat and reads as one sheet; the crown is slightly flat; "ou" is not round
and shows teeth; "surprised" is tame; the boots are plain; the hair clip is crude; the bow's tails stand off the chest
from the side.

**B, the exact steps** (nothing was installed; times are estimates, not measured):

1. Free disk space first. Steam's page lists 10 GB of storage, an Intel Core i5 (6th gen) and 8 GB of memory as the
   minimum, and macOS 11. The Mac has about 7 GB free, so at least 3 GB has to go. (20 min)
2. Install VRoid Studio from vroid.com, never from a mirror. (10 min)
3. New character, feminine base. Face: set eye, nose, mouth and jaw sliders against the front drawing. (1-2 h)
4. Hair: a long preset, then edit the bangs' guides by hand against the front and side drawings. (1-3 h)
5. Outfit: a long skirt and a top from the presets, then paint their textures over the exported UV templates. (1-3 h)
6. Export as VRM 1.0 with the default expressions kept, under 40k triangles, textures at 2048. Never upload to VRoid
   Hub. (10 min)
7. Our script sets the springs, leg colliders and license meta. This part is not written; it is only worth writing if B
   is chosen.

**C, why it is dropped.** Two reasons, either enough:

- VRoid Studio's guidelines restrict "reverse engineering, decompiling, or disassembling the program" (read from a
  search excerpt; vroid.com is refused here, and Articles 5 and 11 of the full terms were not read). The plugin attaches
  to VRoid's internal API through BepInEx's IL2CPP loader, which, as we read it, falls under that.
- VRoid Studio cannot be downloaded here: vroid.com, download.vroid.com, Steam and WineHQ are all refused by the
  session's network.

## Route A from drawings (2026-12-22, step 2)

The real design arrives as drawings, so step 2 drew a second made-up character (`tools/her3d/standin_drawn`: front, side
and back) and built her from the pictures alone. How to do it with other drawings: `tools/her3d/GUIDE.md`.

**What a person fills in:** about 38 marks in pixels, the height, the side view's chin and facing, a name and 6 colours.
Everything else (silhouette, face profile, hair, skirt, painted top) is read from the drawings.

**Likeness,** the model drawn in the drawings' own pose and scale:

| View | Silhouette overlap | Colour distance (Lab, lower is nearer) |
| --- | --- | --- |
| Front | 0.953 | 7.8 |
| Side | 0.940 | 11.4 |
| Back | 0.950 | 9.1 |

Most off, all from the side: the back of the chest and arm is 23 mm too far out, the back of the neck and shoulders 18 mm,
and the neck and shoulders' colours are 16 apart. A caution: the same session made the drawings and the builder, so this is a kind test. Drawings
with painted shading or loose lines will score lower; how much is not measured.

**Measured** (this container, 4 cores): 2.5 minutes to build with nothing else running, about 2.5 to draw the previews;
36,594 triangles for the drawn character, 39,138 for the one made from numbers. Each file is 2.6 MB; its textures come to
18 MiB unpacked with mipmaps (worked out, not measured on a phone). `VRMModelCheck` accepts both.

**How the hair moves** (`tools/her3d/movement.py`; the drawn character, the same five clips before and after):

| Clip | Largest fringe gap, mm | Fringe turn, degrees | Back hair in an arm or hand, points |
| --- | --- | --- | --- |
| walk | 28.7 → 2.4 | 29 → 3 | 35 → 21 |
| turn | 35.6 → 7.4 | 75 → 12 | 198 → 33 |
| laugh | 21.3 → 3.8 | 24 → 4 | 24 → 12 |
| talk | 17.4 → 3.5 | 19 → 4 | 19 → 7 |
| think | 14.5 → 2.0 | 21 → 2 | 19 → 6 |

The gap is how much further from the head the fringe gets than it is drawn. Seven of the points are in an arm when she
stands still. Held in a 15-degree lean, back hair touching nothing ends within 3 degrees of vertical, half a second after
she stops. In a forward lean her own back holds it up, so there it lies along her back and the skirt, 11 to 18 degrees off.

**springcheck** passes 35 of 66 on the drawn character and 41 of 66 on the other, down from 54 and 55 of 60. That is the price of the two rules above. Its
bars ask each spring to come round after its bone, 100 to 250 ms late; hair that hangs straight does not come round, and a
fringe that stays put is not late. All 27 hair misses are of that kind; four skirt chains miss by 17 ms. `tune.py` holds
hair to its own bars (settled in 2 s, never far from its length, rests as drawn, hangs in a lean) and the skirt to springcheck's.

**The face** (`step2_head_before_after.png`, at 20, 35, 45 and 60 degrees):

- *Jaw.* It ended below the ear in a square corner wider than the neck. It now climbs in one curve from chin to earlobe and closes inside the
  neck. The sharpest turn in that outline, per 5% of the head's height, is 13/16/21/26/27 degrees seen from 0/20/35/45/60 (16/14/20/22/19 on
  the other character). A test holds both under 30.
- *Hand on the chin.* The model names the place (`contactChin`, and `contactChinFinger` for the index finger), and `contact.py` brings the hand
  there, thumb side under the jaw. While held, the hand is within 0.3 mm of the skin on both characters. As it leaves, the gap is 2 mm at most
  until the hand is let go.
- *Profile.* Extra rows down the middle of the face carry the drawing's nose, lips and chin: 340 triangles.
- *Crown.* The top strands get more rows only where they turn sharply: 2,976 triangles on the drawn character, 3,060 on the other.
- *Eyes.* The lids rest 90% as open as drawn, and the upper lash line is 18% thicker.

**Walking.** The legs used to come out through the back of the skirt at each step. Bars lie across the shins now, and a
test counts leg pixels in front of the skirt through a stride from three sides: none on either character.

**Offline.** `make.py` and `preview.py` refuse sockets and new programs before any library loads, and forked workers inherit
that. `sealed.py` adds the system's own wall around both, and a test runs the whole command behind it on Linux ("The private run", above).
The first guard lets a process fork, because the spring search uses four workers; it still refuses to start another program.

**Still weak:** in a fast spin some back hair still brushes the near hand; as the thinking hand leaves the chin its
wrist bends sharply for a few frames; "angry" reads as weak; shoes have an edge line but no laces or heel. Not measured: anything on an iPhone, how VRMKit draws her,
real private drawings.

**On an iPhone.** Compile's simulator job can already print frame times (`Live3DUITests`, `-AmikaLive3DProbe`), for the
placeholder only. To run it on this character it needs three small changes in `AmikaPhone/Live3D`: the made-up VRM as a third Debug model
(`-AmikaLive3DModel standin`), the process's memory and the Metal device's `currentAllocatedSize` in the probe's line, and
one UI test that reads them. That gives a Mac's GPU, not a phone's. GitHub's Macs have no iPhone attached, so frame time
and heat on an iPhone need the same Debug build run on a real one.

Pictures in `docs/img/her3d/`: `step2_drawn_*` (body, head, faces, 52 ARKit shapes, likeness, motion clips, walk), `step2_head_before_after.png`, `step2_clips_before.png` and `step2_clips_after.png` (the same five clips),
`step2_numbers_*` (the other character).

## The earlier plan (before route A was built)

1. **On the Mac, by hand in VRoid Studio (free).** The newest release found is v2.14; it needs macOS 11+, with
   16 GB recommended.
   - Start from a built-in sample. Hair groups have per-group bones and sway; skirts and one-pieces come from the
     clothes items.
   - The texture editor exports UV templates and takes PNG layers (iris, highlight, eye white, lashes, brows,
     mouth, clothes).
   - Export as VRM 1.0 (added in v1.20; still present in v2.14 is not verified). VRM 0.x also loads in VRMKit.
   - VRoid has no scripting API, so this is all done in its interface, by the person or by screen control.
   - Time: 3–8 h for a first usable avatar per guides; 1–3 days for a close match with custom textures
     (estimate).
   - Never upload to VRoid Hub.
2. **Textures from her drawings,** painted onto VRoid's UV templates, privately.
3. **One headless Blender script,** on the build box or the Mac: `pip install bpy==5.3.1 bpy-vrm-format==4.10.6`
   (bpy 5.3.1 wheels are Python 3.13 only).
   - It imports the VRM, adds leg capsule colliders, tunes the hair and skirt joints (stiffness, gravity, drag),
     checks the expressions, sets the license meta (no redistribution) and exports VRM 1.0.
   - Measured on the build box with pixiv's sample VRM: import, recolour, one spring retuned and a VRM 1.0 export
     took 11.9 s with a peak of 752 MB. 22 springs, 13 colliders and 18 preset expressions were kept.
4. **iPhone:** VRMKit 0.11 (MIT) loads VRM 0.x and 1.0 into RealityKit on iOS 18+. It handles spring bones with
   extended colliders and limits, MToon, expressions and .vrma animations.

## Runner-up

Script-edit pixiv's VRoid-made sample VRM: swap textures and recolour. It needs no Mac, but a script can't
reshape the face or hairstyle well, and a long pleated skirt (mesh, weights, spring chains) is hard to build
headless. The likeness is weaker.

## The placeholder model for the public repository

(Superseded 2026-12-20, review-52: the pixiv sample below was removed; the repository holds only models its own
script makes, TestHumanoid.vrm and TestRig.vrm. See art/MODEL_SOURCES.md.)

`VRM1_Constraint_Twist_Sample` (pixiv, made in VRoid) from `vrm-c/vrm-specification/samples`. Its embedded meta
allows company commercial use, modification and redistribution, with no credit needed (read from the file).
Seed-san (VirtualCast) requires credit and has a robot-arm design.

## Licenses

- **VRoid Studio guidelines** (from search snippets; vroid.com is unreachable from the cloud session):
  individuals and companies may use exported models commercially and set their own model's terms. An app that
  generates models from VRoid meshes or textures is forbidden, so she ships as a fixed model, not an in-app avatar
  maker.
- **VRM Add-on for Blender:** MIT OR GPL-3.0-or-later. Blender is GPL. Neither binds the exported file.

## Image-to-3D: not usable here

All of these need an NVIDIA GPU, and none gives a face rig or spring chains:

- StdGEN: its checkpoints are research-only and 22 GB.
- CharacterGen: one fused mesh.
- InstantMesh, TRELLIS and UniRig: need CUDA.
- TripoSR: a generic fused mesh.
- Hunyuan3D 2.x: the Tencent community license excludes the EU, UK and South Korea.

The face would have to be rebuilt by hand anyway.

## Risks

- Long VRoid skirts swing badly out of the box; fix with colliders and joint tuning, then test on the phone.
- Drawing hair guides by screen control is slow, so lean on presets and sliders.
- iPhone cost (triangles, textures, MToon outlines) is not measured.

Sources: github.com/brainrom/vroid-studio-mcp (0696c34) · github.com/makehumancommunity/mpfb2 (30c159e) ·
github.com/saturday06/VRM-Addon-for-Blender · pypi.org/project/bpy-vrm-format · pypi.org/project/bpy ·
github.com/vrm-c/vrm-specification/tree/master/samples · github.com/tattn/VRMKit · vroid.com/en/studio/guidelines
· store.steampowered.com/app/1486350 · github.com/hyz317/StdGEN · github.com/zjp-shadow/CharacterGen ·
github.com/VAST-AI-Research/UniRig · github.com/Tencent-Hunyuan/Hunyuan3D-2 · github.com/microsoft/TRELLIS
