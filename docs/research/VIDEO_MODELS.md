# Video models for her motion clips (2026-12)

The question: which open video models can make lifelike motion clips of one drawn character from a few still
drawings of her (rest pose plus gesture keys) and keep her look, running only on local machines? (Her pictures
never go to a hosted service.) This is research, not a decision; the decision goes in the notes.

How sure each line is: licenses and features come from model cards and READMEs; anything a third party claims, or
any time or memory figure that was estimated rather than measured, says so.

## Measured here

LTX-Video 2B 0.9.8 distilled runs on the 4-core CPU build box (AMX bf16, 15 GB RAM, no GPU):

- **Speed:** 480×928 × 97 frames takes about 5.4 min; 512×768 × 121 frames takes about 7 min.
- **Setup:** diffusers `LTXConditionPipeline`, frame conditions from her drawings, 8 distilled steps, no
  guidance.
- **Quality:** the motion is real (weight shift, head turn, hair and skirt redrawn every frame), but her look
  drifts over a clip unless frames are pinned.

## Ranked for the CPU box

1. **LTX-Video 2B 0.9.8 distilled** (LTX-Video Open Weights License; not read in full).
   - It is the only small model that takes keyframes natively, at any frame, with a strength per frame.
   - The pose-control LoRAs exist only for the 13B model.
2. **Wan2.2-TI2V-5B with a 3-step distill** (Apache-2.0).
   - It conditions on the first frame only, so it can't close a loop by itself.
   - Estimated at about 1.5× LTX's time at 480p and 7× at 720p.
   - It fits in 15 GB only if the text encoder runs first and is unloaded.
3. **Wan2.1-Fun-1.3B-Control or VACE-1.3B** (reference image plus a pose video).
   - 480p only; estimated 20–40 min per clip with a 4-step distill.
   - Anime quality is unverified, and the weights' license is unclear.
4. **EchoMimicV3 1.3B** (Apache-2.0): audio plus pose, half body. It mostly repeats what the live face layer
   already does.

Nothing of 13B or more fits: the bf16 weights alone exceed 15 GB of RAM.

## On an Apple-silicon Mac (estimated 64 GB or more)

1. **Wan2.2-Animate-14B / Wan-Animate-2-14B** (Apache-2.0).
   - It takes her drawing plus a video of a real person doing the gesture, recorded locally, so the motion
     carries real timing and weight.
   - Anime support isn't claimed, and running on Apple's GPU (MPS) is unverified.
2. **Index-AniSora V3.2**: built on Wan2.2 and tuned for anime, with any frame pinnable. No license is stated for
   V3.2 (V2 and V3 are Apache-2.0).
3. **Wan2.2 I2V-A14B first-last-frame** with a 4-step LoRA, run through mlx-video (MIT) or the Draw Things app.
4. **LTX-2.x 22B** (community license, free under $10M revenue), through ltx-2-mlx, which has keyframe
   interpolation.

One unverified report puts Wan 2.2 14B on a 64 GB M1 Max at 82 min for a 2 s clip.

## Skipped, and why

- **FramePack:** needs NVIDIA (per its README).
- **HunyuanVideo family:** its license territory excludes the EU, UK and South Korea.
- **ToonCrafter:** only 16 frames at 512×320, about 24 GB.
- **MimicMotion, StableAnimator:** built on Stable Video Diffusion, which carries the Stability Community
  license.
- **CogVideoX-5B, Hallo3:** custom licenses (per secondary sources).
- **AMASS mocap:** non-commercial only. CMU mocap may go in a product but not be resold.

## What staying CPU-only costs

- **Pose transfer from a real performance:** good quality needs the 14B models.
- **A character LoRA,** the main cure for drift: every trainer found needs a GPU (about 30 GB). Training in the
  cloud is ruled out; training on a Mac is unverified.
- **Anime-tuned weights:** these are 14B.
- **720p, long clips and fast iteration.**

## Recipe on the CPU box (LTX 2B distilled)

1. **Build every clip around the rest pose:** rest → key → rest. No clip starts from a generated frame, so drift
   can't build up from clip to clip. The app crossfades 2–4 frames at the rest pose.
2. **Pin frames:**
   - the rest drawing at frame 0 and at the last frame, strength 1.0;
   - the gesture key at about 40% of the clip, strength 0.8–1.0.
   - Clips are 8n+1 frames, pinned frames sit on multiples of 8, 49–73 frames (2–3 s) drift less than 97, and
     the size is 480×928.
3. **Loops:** pin the same rest drawing at frame 0 and frame N, then drop frame N when playing.
4. **Prompt:** one fixed sentence for her look plus the motion verbs. Keep a fixed seed per gesture.
5. **Colours:** put every key on the same background first (done: a matte onto one flat colour). Snapping colours
   to her palette is untested.
6. **Review:** one clip at a time; a rejected clip gets a new seed.
7. **Timing:** a gesture's key frame index can come from a real person's timing of that gesture.

## Sources

github.com/Lightricks/LTX-Video · huggingface.co/Lightricks/LTX-Video · huggingface.co/Lightricks/LTX-2 ·
github.com/Wan-Video/Wan2.2 · huggingface.co/Wan-AI/Wan-Animate-2-14B · github.com/aigc-apps/VideoX-Fun ·
huggingface.co/fastvideo/fastwan2.2-ti2v-5b-fullattn-diffusers · github.com/bilibili/Index-anisora ·
github.com/ali-vilab/UniAnimate-DiT · github.com/antgroup/animate-x · arxiv.org/abs/2508.09454 ·
github.com/Blaizzy/mlx-video · github.com/dgrauet/ltx-2-mlx · github.com/lllyasviel/FramePack ·
github.com/Doubiiu/ToonCrafter · huggingface.co/BadToBest/EchoMimicV3 · github.com/MeiGen-AI/InfiniteTalk ·
arxiv.org/abs/2509.08519 · huggingface.co/tencent/HunyuanVideo-1.5 · huggingface.co/tencent/MimicMotion ·
amass.is.tue.mpg.de/license.html · mocap.cs.cmu.edu/resources.php
