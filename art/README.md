# Amika art

Code and docs only. **No images are in this repository, and none were generated in the session that wrote
this.** The repository is public, and the identity reference is a private photo the user keeps off git, so the
reference and every output stay on the machine that runs the script.

- `generate.py`: makes one portrait from a local reference image (`--reference`), with `--prompt` and
  `--negative` overrides. `--dry-run` prints the resolved settings without loading any model.
- `check_sizes.py`: checks Watch state PNGs against spec 4.5 (240x240, RGBA, all together under 200 KB).
- `test_art.py`: pytest for the script's argument handling and the size checker, on synthetic squares.
- `PIPELINE.md`: the plan for the six Watch states and the idle video loop, not run.
- `.gitignore`: keeps `art/private/` (the reference) and `art/out/` (outputs), plus any image file, out of git.

## Run it

```sh
pip install -r art/requirements.txt       # on CUDA, install torch for your CUDA version first
mkdir -p art/private && cp /path/to/reference.png art/private/ref.png
python art/generate.py --reference art/private/ref.png --dry-run   # check settings
python art/generate.py --reference art/private/ref.png             # one image
```

Outputs: `art/out/amika_hero.png` and `art/out/amika_hero_240.png`. The script prints the device, sampling time and
peak RSS. It refuses a reference stored inside the repository anywhere other than `art/private/`.

## Models and licences

| Part | Hugging Face id | Revision (pinned) | Licence |
|---|---|---|---|
| Base model | `cagliostrolab/animagine-xl-4.0` | `2b7c1b397761bf5bd3cc42e5b39ec99314a75a96` | CreativeML OpenRAIL++-M |
| IP-Adapter | `h94/IP-Adapter`, `sdxl_models/ip-adapter-plus-face_sdxl_vit-h.safetensors` | `018e402774aeeddd60609b4ecdb7e298259dc729` | Apache-2.0 |
| Image encoder | `h94/IP-Adapter`, `models/image_encoder` (ViT-H) | same | Apache-2.0 |

Revisions and licence tags were read from the Hugging Face API on 2026-12-02. All free and open-weight (rule R-001).
OpenRAIL++ carries use restrictions (no harmful or deceptive use, among others); read the model card before sharing
outputs. Making a likeness of a real person should be done only with that person's consent.

## Settings (defaults)

| Setting | Value |
|---|---|
| Seed | `20261202` (CPU generator, so it is the same on CPU and CUDA) |
| Size | 832 x 832 |
| Steps | 28 |
| Guidance (CFG) | 5.0 (Animagine 4 suggests 4 to 7) |
| IP-Adapter scale | 0.6 |
| Precision | float16 on CUDA, float32 on CPU |
| Prompt | Animagine 4 tag format with its quality tags (`masterpiece, high score, great score, absurdres`); see `DEFAULT_PROMPT` |
| Negative | low quality, extra/missing fingers, text, watermark, and NSFW terms; see `DEFAULT_NEGATIVE` |

## What was checked, and what was not

- Checked: `pytest art` passes (argument handling, private-reference guard, defaults, downscale, size checker).
  The diffusers 0.43.0 and transformers 5.25.0 source (downloaded wheels, read, not installed) has the calls the
  script makes: `load_ip_adapter(repo, subfolder=, weight_name=, revision=)`, `set_ip_adapter_scale`,
  `image_encoder=` on the SDXL pipeline, `CLIPVisionModelWithProjection`, and transformers' `dtype=` keyword.
- **Not run**: `generate()` itself. No model was downloaded and no image was made (the user's direction changed
  to a private reference that only the lead session holds). Generation time and peak RAM: **not measured**.
- Not checked: that the pinned torch 2.15.0 wheel works with these versions (download.pytorch.org is not reachable
  from this container, and torch was not installed here).
- Expected CPU cost, not measured: SDXL at 832x832 is minutes per step on 4 CPU cores and needs roughly 12 to 16 GB
  RAM in float32. Measure one 64x64, 1-step run first and extrapolate before a full run.
