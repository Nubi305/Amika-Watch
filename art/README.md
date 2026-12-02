# Amika art

Code and docs only. **No image, no reference photo and no description of a real person is in this repository, and
none will be** (decision D-009: Amika's look follows a private reference photo, and the repository is public). The
reference, the real prompt and every output stay on the machine that runs the script, in git-ignored folders.

- `generate.py`: makes one portrait from a local reference image. `--dry-run` prints the resolved settings without
  loading any model.
- `check_sizes.py`: checks Watch state PNGs against spec 4.5 (240x240, RGBA with transparent pixels, all together
  under 200 KB).
- `test_art.py`: pytest for argument handling, the private-path guards, `git check-ignore` on every reference and
  output path, `generate()` wired through stubbed torch/diffusers/transformers, and the size checker on synthetic
  squares.
- `PIPELINE.md`: the plan for the Watch states and the idle video loop, not run.
- `.gitignore`: ignores everything in `art/` except these source files, so `art/private/` (reference, local
  settings) and `art/out/` (outputs) and any image or video file, in any letter case, stay out of git.

## Run it

```sh
pip install -r art/requirements.txt       # on CUDA, install torch for your CUDA version first
mkdir -p art/private
cp /path/to/reference.jpg art/private/ref.jpg
# art/private/local.json (git-ignored) holds the real settings; any key is optional:
#   {"reference": "ref.jpg", "prompt": "...", "negative": "...", "seed": 1}
python art/generate.py --dry-run   # check the settings
python art/generate.py             # one image
```

Command-line options (`--reference`, `--prompt`, `--negative`, `--seed`, `--steps`, `--width`, `--height`,
`--guidance`, `--ip-scale`, `--out`, `--device`) override `local.json`, which overrides the defaults below. The
script refuses a reference stored in the repository outside `art/private/`, and an `--out` in the repository outside
`art/out/` or `art/private/`. Outputs: `art/out/amika_hero.png` and `art/out/amika_hero_240.png` (centre-cropped to a
square, so non-square outputs are not stretched). It prints the device, sampling time, peak RSS (`null` on Windows,
where Python has no `resource` module) and, on CUDA, peak VRAM.

The committed default prompt is a neutral placeholder: it names no hair, eye or face features. D-009's style
(Amika's anime illustration style with the reference's features, not photoreal, one small cherry-blossom hairpin as
Amika's signature) goes in the real prompt in `local.json`; only the hairpin is in the placeholder.

## Models and licences

| Part | Hugging Face id | Revision (pinned) | Licence |
|---|---|---|---|
| Base model | `cagliostrolab/animagine-xl-4.0` | `2b7c1b397761bf5bd3cc42e5b39ec99314a75a96` | CreativeML OpenRAIL++-M |
| IP-Adapter | `h94/IP-Adapter`, `sdxl_models/ip-adapter-plus-face_sdxl_vit-h.safetensors` | `018e402774aeeddd60609b4ecdb7e298259dc729` | Apache-2.0 |
| Image encoder | `h94/IP-Adapter`, `models/image_encoder` (ViT-H) | same | Apache-2.0 |

Revisions and licence tags were read from the Hugging Face API on 2026-12-02. All free and open-weight (rule R-001).
OpenRAIL++ carries use restrictions (no harmful or deceptive use, among others); read the model card before sharing
outputs. Make a likeness of a real person only with that person's consent.

OpenAmika's avatar: the first brief used OpenAmika's `docs/images/amika-avatar.png` as the reference. D-009 replaced
it before any image was made, the avatar was never downloaded, and nothing here reproduces OpenAmika's character
design any more, so its licence terms were not read and are not relied on.

## Settings (defaults)

| Setting | Value |
|---|---|
| Base model | `cagliostrolab/animagine-xl-4.0@2b7c1b397761bf5bd3cc42e5b39ec99314a75a96` |
| IP-Adapter | `h94/IP-Adapter/sdxl_models/ip-adapter-plus-face_sdxl_vit-h.safetensors@018e402774aeeddd60609b4ecdb7e298259dc729` |
| Seed | `20261202` (CPU generator: the starting latents match on CPU and CUDA; the final pixels will differ, since CPU runs float32 and CUDA float16) |
| Size | `832x832` (the brief's minimum; Animagine 4's card lists `1024x1024` for square, use `--width/--height 1024` on a GPU) |
| Steps | `28` |
| Guidance (CFG) | `5.0` (Animagine 4 suggests 4 to 7) |
| IP-Adapter scale | `0.6` |
| Scheduler | `EulerAncestralDiscreteScheduler` (Euler a, the card's preferred sampler) |
| Precision | float16 on CUDA, float32 on CPU |
| Prompt | `1girl, solo, original, safe, small cherry blossom hairpin, gentle smile, looking at viewer, upper body, facing viewer, simple background, white background, pastel colors, masterpiece, high score, great score, absurdres` |
| Negative | `lowres, bad anatomy, bad hands, extra fingers, missing fingers, fewer digits, text, watermark, signature, logo, username, error, cropped, jpeg artifacts, worst quality, low quality, low score, bad score, average score, blurry, nsfw, explicit, questionable, nude, cleavage, revealing clothes, suggestive, sexual` |

The prompt follows the card's order: `1girl`, character (`original`), rating (`safe`), general tags, quality tags.
`test_art.py` parses this table and fails if any row differs from `generate.py`.

## What was checked, and what was not

- Checked: `pytest art` passes (see the test list above). `generate()` runs end to end with stubbed torch, diffusers
  and transformers, including with no `resource` module (as on Windows). The diffusers 0.43.0 and transformers
  5.25.0 sources (downloaded wheels, read, not installed) have the calls the script makes: `load_ip_adapter(repo,
  subfolder=, weight_name=, revision=)`, `set_ip_adapter_scale`, `image_encoder=` on the SDXL pipeline,
  `CLIPVisionModelWithProjection` and transformers' `dtype=` keyword.
- **Not run**: real generation. No model was downloaded and no image was made in this repository's sessions (D-009:
  images are made only in the lead session's private space). Generation time, peak RAM and how closely IP-Adapter
  Plus Face at 0.6 keeps the reference's identity: **not measured**.
- Not checked: that torch 2.15.0 works with these diffusers and transformers versions. torch 2.15.0 is on PyPI;
  it was not installed here (the session tried only the download.pytorch.org CPU index, which this container's
  proxy blocks, and the stubs made a real torch unnecessary for the tests).
- `requirements.txt` pins the top-level packages and the transitive ones that affect loading and numerics
  (huggingface-hub, tokenizers, numpy); other transitive packages are unpinned, so reproducibility is partial.
- Expected CPU cost, not measured: SDXL is slow on CPU and needs a lot of RAM in float32. Time one 64x64, 1-step run
  first and extrapolate before a full run.
