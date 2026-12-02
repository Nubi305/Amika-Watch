# Brief: art (branch claude/v15-art)

You are one of several Claude Code sessions building Amika Watch v1.5 in parallel (an AI companion, Amika from
OpenAmika, on Apple Watch + iPhone). Lead session: session_01E2Fzvjg9MPV57DYBrUApSA. Your piece: **Amika's art**,
generated with free, local, open-weight models only (decision D-008 in memory/decisions.md; the user's verified list
of free tools is summarised there). Push only to claude/v15-art; never force-push; never push elsewhere.

## The one hard rule

The user's standing preference for AI images: **make ONE image, show it, and wait for the user's verdict before
generating more. No batches of variants.** You make exactly one final image in this task. If it comes out wrong,
you do not generate another: you report honestly what is wrong and stop. Test runs that make an image are images:
keep every intermediate low-step smoke test to a 64x64, 1-step run whose output you delete and never show.

## What to make

One hero portrait of **Amika as she looks in OpenAmika**. Reference:
`GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/zeekk0/openamika /tmp/openamika`, then
`/tmp/openamika/docs/images/amika-avatar.png`. Read OpenAmika's LICENSE and README about the avatar before using it as a
reference, and note what they say in art/README.md. She has pink twin-tails with cherry-blossom hair ornaments, an
antenna curl (ahoge), blue eyes, light-blue ribbons, a soft blush, a red-and-white kimono-style collar. Upper body,
facing the viewer, gentle smile, soft pastel background that is easy to remove (plain, light). Wholesome and fully
clothed: safe-for-work in every way.

Model: Animagine XL 4.0 (`cagliostrolab/animagine-xl-4.0`, OpenRAIL++), with an SDXL IP-Adapter (`h94/IP-Adapter`,
Apache-2.0) fed the reference portrait for identity, through `diffusers` on CPU (PyPI is reachable; Hugging Face
download hosts are allowed in this environment). Use Animagine 4's documented prompt format (tags plus its quality
tags) and a negative prompt that rules out low quality, extra fingers, text, watermark and anything not safe for work.
Pick a size and step count that a 4-CPU container can finish (measure a 1-step timing first and extrapolate),
832x832 or larger if the time allows. Fixed seed.

## What to deliver (in the repository, branch claude/v15-art)

- `art/generate.py`: the exact, reproducible script (model ids pinned to the revision SHAs you used, seed, prompt,
  negative prompt, steps, size, IP-Adapter scale), running on CPU or CUDA automatically, so the user can re-run it on
  their GPU PC. Pinned versions in `art/requirements.txt`.
- `art/out/amika_hero.png` (the one image) and `art/out/amika_hero_240.png` (downscaled to 240x240, spec 4.5).
- `art/README.md`: models and licenses, the reference and what OpenAmika's license says about it, time taken and
  peak RAM (measured), seed and settings, and the honest state of the result (what looks right, what does not).
- `art/PIPELINE.md`: the plan, NOT run, for after the user's verdict: (1) the six Watch states (idle, listening,
  thinking, talking, happy, alert) with the same identity (same seed family + IP-Adapter + per-state expression
  tags), background removal with a free model (e.g. BiRefNet or rembg), 240x240 transparent PNGs, under 200 KB total
  (spec 4.5), and a size check script; (2) ComfyUI / Wan2GP workflows for the user's NVIDIA PC from the user's free
  list (Wan 2.2 TI2V-5B or FramePack image-to-video for a short breathing/blink idle loop for the iPhone home),
  with VRAM needs and licenses (avoid the 'fake-free' wrappers that bill Muapi or the Higgsfield API).
- A test: `art/test_art.py` (pytest) that checks the 240x240 file's size, dimensions and mode, and that generate.py's
  settings match README.md.

## When done

Push the branch, then send ONE message to the lead (claude-code-remote send_message, session_id
session_01E2Fzvjg9MPV57DYBrUApSA): branch, commit, the image path, generation time and peak RAM, and your honest
assessment of how close she is to the reference. Do not open a pull request. Rules R-001..R-006 in memory/rules.md
apply (free models only, report only what you checked, tests pass before pushing, your branch only, do not change
context-librarian, ask the user only for their own decisions).
