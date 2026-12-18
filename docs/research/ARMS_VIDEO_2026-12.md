# Her arms: what can make them move like a person's (2026-12-17)

The person's verdicts on the body rig previews: v1 (rigid parts) "Better but the arms are cut off"; v2 (skinned arms)
"Arms are still bad". They sent a list of open-source Higgsfield alternatives (jutsuhq/open-source-higgsfield, 138
projects) and asked whether any can help. Read from the repos' own READMEs and `data/projects.json` (shallow clones,
2026-12-17); nothing installed.

## What a 2D rig can and can't do

Warping or bending the one painted arm can't change what the arm *is*: a raised hand, a bent wrist, fingers in a new
pose or an arm turned toward the viewer were never painted. That is why both rig previews read as paper. Real-looking
arm motion needs new pixels for every frame, drawn by a video model.

## What in the list fits (character animation from one picture)

| Pick | What it does | Needs | License |
|---|---|---|---|
| **Kawarimi** (jutsuhq/kawarimi-local-character-swap, MIT) | Animates a character from **one image** with the motion of a **driving video** (Wan 2.2 Animate 14B on ComfyUI). Record anyone doing a gesture; she does it. | NVIDIA GPU, CUDA 13, Windows or Linux; 12 GB VRAM recommended (GGUF Q3 below 12 GB; a 33-frame 480p draft in 116 s on an RTX 3070 8 GB); ~22 GB disk. No Mac. Output 16 fps, clips up to 30 s. | MIT; Wan 2.2 Animate Apache-2.0 |
| **WanGP** (deepbeepmeep/Wan2GP) | One app for many open video models, from 4 GB VRAM for some: Wan Animate 2, LongCat Avatar (talking from a picture), Vidu S3 Avatar (portrait + voice → talking with gestures, from 16 GB). | NVIDIA GPU, Windows or Linux | WanGP Community License 2.0 (read before any commercial use) |
| **FramePack** (lllyasviel/FramePack) | Image to video from a prompt ("she waves"), 13B model, long clips. | NVIDIA RTX 30/40/50, 6 GB VRAM min, Windows or Linux | Apache-2.0 |
| Swapjutsu (jutsuhq, MIT) | Mac app that prepares the clip on the Mac, then renders on Seedance (paid) or on your own ComfyUI with Wan 2.2 Animate (a GPU again). | | |

Skipped: the truck, ads, camera-orbit, VFX and film studios (not about a character's body); the MiniMax H3 studios
(heavier, same GPU need); every API front end (paid keys, and her picture would leave the person's machines, D-009).

## What it would take

A Windows or Linux PC with an NVIDIA card (8 GB works for drafts, 12–16 GB is comfortable), reachable from these
sessions over Remote Control. Her picture stays on the person's own machines. Plan:
1. Kawarimi installed there, with the person's OK.
2. Short driving clips: a wave, hand on hip, touching her hair, a shrug, thinking with a hand at her chin, talking
   hands, an idle sway. Any person can record them, or use free stock clips.
3. Each rendered from her full-body picture at 480p, then upscaled.
4. The app plays them as body clips, with her live head (blinks, lip sync, expressions) laid over each frame along
   the clip's neck track (alive-body).

## CPU-only, measured here

SDXL inpainting can redraw her arm in a pose from the skinned warp: one keyframe takes about 2 minutes on this CPU,
and gives a properly drawn hand. It also changed the arm itself (a band appeared on the forearm). The motion
*between* keyframes is still a warp, so this helps the stills, not the movement. The video route above is what fixes
the movement.
