# Making her 3D model privately (2026-12)

The question: how do we make a VRM 1.0 model of her (humanoid, with spring bones for long hair and a long skirt)
that the live 3D track (D-605) can drive? Her drawings may never go to a hosted service (D-009). The machines are
the CPU build box (4 cores, 15 GB, no GPU) and the person's Mac (Apple silicon), which can be operated by screen
control once it is connected.

## Recommended path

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

Sources: github.com/saturday06/VRM-Addon-for-Blender · pypi.org/project/bpy-vrm-format · pypi.org/project/bpy ·
github.com/vrm-c/vrm-specification/tree/master/samples · github.com/tattn/VRMKit · vroid.com/en/studio/guidelines
· store.steampowered.com/app/1486350 · github.com/hyz317/StdGEN · github.com/zjp-shadow/CharacterGen ·
github.com/VAST-AI-Research/UniRig · github.com/Tencent-Hunyuan/Hunyuan3D-2 · github.com/microsoft/TRELLIS
