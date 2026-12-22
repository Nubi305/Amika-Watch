# Art pipeline (plan, not run)

Runs only after the user's verdict on the one hero image, and like it, only on the machine that holds the
private reference (D-009): no output of these steps is ever committed. Each step makes **one image, shown to the user, before
the next** (the user's standing preference: no batches of variants). Everything here is free and open-weight
(rule R-001), runs locally, and keeps the reference and outputs in `art/private/` and `art/out/` (git-ignored; the
repository is public, so no faces of real people go into it).

## 1. Six Watch states

States: `idle`, `listening`, `thinking`, `talking`, `happy`, `alert`, plus `sad`. Spec 4.5's asset list and the
first brief name six, but spec 4.5's state enum has seven (it includes `sad`) and the lead's task list says seven
frames, so this plans seven; drop `sad` if the lead settles on six.

Same identity across all six:
- same base model, IP-Adapter Plus Face, reference image and IP-Adapter scale as the approved hero;
- same seed family: seed = hero seed + state index (0..6), so each state is reproducible;
- same prompt, with only the expression/pose tags swapped:

| State | Tags added to the hero prompt |
|---|---|
| idle | `gentle smile, closed mouth, looking at viewer` |
| listening | `head tilt, hand to ear, attentive, slight smile` |
| thinking | `looking up, finger to chin, thinking, closed mouth` |
| talking | `open mouth, :d, looking at viewer` |
| happy | `closed eyes, ^_^, big smile, blush` |
| alert | `surprised, wide eyes, exclamation mark, raised eyebrows` |
| sad | `sad, frown, downcast eyes, closed mouth` |

`generate.py` already takes `--prompt` and `--seed`, so each state is one command, for example:

```sh
python art/generate.py --seed 20261203 \
  --prompt "<the real prompt from art/private/local.json>, head tilt, hand to ear, attentive" \
  --out art/out/states/listening_full.png
```

### Background removal

Free models, either one:
- **BiRefNet** (`ZhengPeng7/BiRefNet`, MIT) through `transformers` with `trust_remote_code=True`, pinned to
  `revision="e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4"` (read from the HF API 2026-12-02) so the remote code that
  runs is fixed; best edges on hair.
- **rembg** (MIT) with its `isnet-anime` model, made for anime art: `rembg i -m isnet-anime in.png out.png`.

Then crop to the character's bounding box with a small margin, pad to square, and resize to **240x240 RGBA** with
Lanczos. Quantise if the budget needs it (`pngquant --quality 70-90`, GPL-3.0 tool, output is yours; or Pillow
`quantize(256)` keeping alpha).

### Size check

```sh
python art/check_sizes.py art/out/states/*.png
```

Passes when every file is a 240x240 RGBA PNG with transparent pixels and all files together are **under 200 KB**
(spec 4.5). Seven files fit at under about 28 KB each. How large these PNGs come out before quantising is not
measured; quantise if the checker reports the budget.

There is no code-drawn Amika any more (docs/briefs/one-look.md): without this art the apps show a soft glow.

## 2. Idle video loop for the iPhone home (user's NVIDIA PC)

From the user's verified free list. Avoid "fake-free" wrappers that send jobs to Muapi or the Higgsfield API and
bill for them: use only the local apps and open weights below.

### Wan2GP (simplest)

`deepbeepmeep/Wan2GP` (WanGP Community License 2.0, per its LICENSE.txt as read by the lead's review: free to use,
outputs may be sold, but the tool itself may not be sold, white-labelled or hosted as a paid service), a local Gradio app for Wan models tuned for low VRAM.
1. `git clone https://github.com/deepbeepmeep/Wan2GP`, install its requirements in a venv, `python wgp.py`.
2. Choose **Wan 2.2 TI2V-5B** (Apache-2.0), image-to-video, start image = the approved idle state (full size).
3. Prompt: `anime girl breathing softly, slow blink, hair moving slightly in a breeze, static camera, plain background`.
   Negative: `camera movement, zoom, text, watermark, morphing face, extra limbs`.
4. 720p, about 5 s (121 frames at 24 fps). VRAM: not measured; Wan2GP's offloading targets low-VRAM cards.

### ComfyUI

`comfyanonymous/ComfyUI` (GPL-3.0; the workflows and outputs are yours).
- Wan 2.2 TI2V-5B: the official Wan 2.2 5B template (load image, Wan 2.2 5B model, umt5 text encoder, Wan 2.2 VAE,
  `Wan22ImageToVideoLatent`, KSampler, `CreateVideo`). VRAM: not measured.
- **FramePack** (`lllyasviel/FramePack`, Apache-2.0, HunyuanVideo-based): standalone app or the ComfyUI
  FramePack wrapper nodes. Image-to-video from one frame; FramePack's own documentation says 6 GB VRAM (not measured here); good for a long, stable idle.

### Making the loop seamless

Generate about 5 s, then cross-fade the last 0.5 s into the first frame (`ffmpeg -filter_complex xfade`), or play it
forward then reversed (ping-pong). Export HEVC with alpha only if the background was removed per frame (BiRefNet on
each frame); otherwise keep the plain pastel background and match the app's background colour.

Licences to keep with the outputs: Wan2GP (WanGP Community License 2.0), Wan 2.2 (Apache-2.0), FramePack (Apache-2.0), HunyuanVideo weights used by
FramePack (Tencent Hunyuan Community Licence: read its territory and user-count terms before sharing).
