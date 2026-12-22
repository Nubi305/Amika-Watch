# Making her 3D model privately (2026-12)

The question: how do we make a VRM 1.0 model of her (humanoid, with spring bones for long hair and a long skirt)
that the live 3D track (D-605) can drive? Her drawings may never go to a hosted service (D-009). The machines are
the CPU build box (4 cores, 15 GB, no GPU) and the person's Mac (Intel, x64, about 7 GB free), which can be operated by screen
control once it is connected.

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
33,248 triangles for the drawn character, 35,704 for the one made from numbers. Each file is 2.5 MB; its textures come to
18 MiB unpacked with mipmaps (worked out, not measured on a phone). `VRMModelCheck` accepts both.

**How the hair moves** (`tools/her3d/movement.py`; the drawn character, the same five clips before and after):

| Clip | Largest fringe gap, mm | Fringe turn, degrees | Back hair in an arm or hand, points |
| --- | --- | --- | --- |
| walk | 28.7 → 2.2 | 29 → 3 | 35 → 21 |
| turn | 35.6 → 7.4 | 75 → 12 | 198 → 33 |
| laugh | 21.3 → 3.8 | 24 → 4 | 24 → 12 |
| talk | 17.4 → 3.5 | 19 → 4 | 19 → 7 |
| think | 14.5 → 1.8 | 21 → 2 | 19 → 7 |

The gap is how much further from the head the fringe gets than it is drawn. Seven of the points are in an arm when she
stands still. Held in a 15-degree lean, back hair touching nothing ends within 3 degrees of vertical, half a second after
she stops. In a forward lean her own back holds it up, so there it lies along her back and the skirt, 11 to 18 degrees off.

**springcheck** passes 36 of 66 on the drawn character and 41 of 66 on the other, down from 54 and 55 of 60. That is the price of the two rules above. Its
bars ask each spring to come round after its bone, 100 to 250 ms late; hair that hangs straight does not come round, and a
fringe that stays put is not late. All 26 hair misses are of that kind; four skirt chains miss by 17 ms. `tune.py` holds
hair to its own bars (settled in 2 s, never far from its length, rests as drawn, hangs in a lean) and the skirt to springcheck's.

**Walking.** The legs used to come out through the back of the skirt at each step. Bars lie across the shins now, and a
test counts leg pixels in front of the skirt through a stride from three sides: none on either character.

**Offline.** `make.py` and `preview.py` refuse sockets and new programs before any library loads, and forked workers inherit
that. A test also runs the whole command under a kernel filter that kills any process that opens a socket. The filter is
Linux's; on a Mac only the first guard runs, so turn the network off there.

**Still weak:** in a fast spin some back hair still brushes the near hand; the profile is plainer than the front; "angry"
reads as weak; shoes have an edge line but no laces or heel. Not measured: anything on an iPhone, how VRMKit draws her,
real private drawings.

**On an iPhone.** Compile's simulator job can already print frame times (`Live3DUITests`, `-AmikaLive3DProbe`), for the
placeholder only. To run it on this character it needs three small changes in `AmikaPhone/Live3D`: the made-up VRM as a third Debug model
(`-AmikaLive3DModel standin`), the process's memory and the Metal device's `currentAllocatedSize` in the probe's line, and
one UI test that reads them. That gives a Mac's GPU, not a phone's. GitHub's Macs have no iPhone attached, so frame time
and heat on an iPhone need the same Debug build run on a real one.

Pictures in `docs/img/her3d/`: `step2_drawn_*` (body, head, faces, 52 ARKit shapes, likeness, motion clips, walk), `step2_clips_before.png` and `step2_clips_after.png` (the same five clips),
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
