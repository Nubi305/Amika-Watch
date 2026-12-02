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
- Alive Amika (D-27), see [Alive Amika](#alive-amika-d-27) below: `alive.py` (shared core: patches, judges,
  framing, export, manifest), `layers.py` (layered sprites, SDXL inpainting), `pose.py` (Talking Head Anime 3),
  `standin.py` (the neutral stand-in the tools are built on), `seethrough.py` (See-through layer split, PC GPU job,
  own `requirements-seethrough.txt`), `MANIFEST.md` (the format the apps read), `test_alive.py`,
  `test_layers_pose.py` and `test_seethrough.py`.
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

## Alive Amika (D-27)

Two ways to make her blink, breathe, sway, lip-sync and show emotions from the one locked portrait. Both write the
same thing: a base image plus small feathered patches per eye, mouth, brow and blush state, and a manifest per
target (`MANIFEST.md`): Watch 40/41/42/44/45/46/49 mm and iPhone 1024 px.

The tools are built and judged on a **stand-in** (`standin.py`: a neutral girl from Animagine XL 4.0 and
`generate.py`'s placeholder prompt, no reference). They never see the user's portrait (D-009); the lead runs them on
it in its private folder. Every input and output must be in `art/private/`, `art/out/` (git-ignored) or outside the
repository; the tools refuse anything else.

### Run it

```sh
pip install -r art/requirements.txt && pip install --no-deps tha3==0.1.9
mkdir -p art/private
curl -o art/private/lbpcascade_animeface.xml \
  https://raw.githubusercontent.com/nagadomi/lbpcascade_animeface/master/lbpcascade_animeface.xml
python art/standin.py                    # or bring your own RGBA portrait (transparent background)
# A: layered sprites (SDXL inpainting; on CPU about 2 min per state at --work-size 768)
python art/layers.py --image art/out/standin_rgba.png --cascade art/private/lbpcascade_animeface.xml --preview
# B: posing model (downloads the THA3 weights once into art/private/tha3 and checks their hashes)
python art/pose.py --image art/out/standin_rgba.png --cascade art/private/lbpcascade_animeface.xml --fetch --preview
python art/alive.py validate art/out/alive/*/*/manifest.json
python art/alive.py compare art/out/alive/layers art/out/alive/pose
```

`--face x,y,w,h` or `--regions regions.json` replace the detector; `--dry-run` prints the plan and loads nothing;
`--quantize-watch` writes 256-colour PNGs for the Watch; `--preview` saves full frames to `<out>/preview/` for the
one preview the user sees first (D-27). `layers.py` takes the real prompt from `art/private/local.json` like
`generate.py`.

### Where the eyes and mouth are

`lbpcascade_animeface` (nagadomi, MIT, the licence is in the XML's header) finds the face box with OpenCV. The file
is pinned: sha256 `9376d30ac38db6bda2a68b88b3b76bbd7e6aa33af47f7f5c76bc88ca75f1ce30` (downloaded 2026-12-02);
`alive.detect_face` refuses any other. Its box runs from about the hairline to below the chin. The eyes, mouth,
brows and cheeks are **derived** from the box by proportions measured on the stand-in (`alive.regions_from_face`:
eye centres at 43 % of the height and 31 %/69 % of the width, mouth at 62.5 %). A face drawn otherwise gets a
hand-corrected `regions.json` (`alive.Regions.to_dict()`), which overrides any part. No anime landmark detector was
installed or tried (decided for a small, pinned, CPU-only dependency); the pose tool doesn't need the proportions
to be exact, since it grows each region to the area THA3 actually changes.

### The judges

Measured by the tools for every state and written to `<out>/report.json`; tested on synthetic faces in CI.

- **Outside the mask = the base, bit for bit.** Each patch's alpha is its feathered mask, and `alive.composite`
  keeps the base pixel wherever alpha is 0. `changed_outside_mask` counts the pixels that differ: it must be 0.
- **Seams.** `seam_ratio`: Sobel gradient energy on the mask's border band (its feathered pixels plus 2 px outside)
  in the composite, over the same band in the base. 1.0 adds no edge; the judge is at most 1.5. A hard-edged patch
  of the wrong colour scores far above it (test).
- **Closed eyes are closed.** `eye_openness(open, frame, eye)`: the share of the open eye's own pixels (inside its
  ellipse, neither the cheek tone below nor the bangs/forehead tone above) still within 40 of their colour. 1.0 =
  unchanged; the judge for `closed` is at most 0.4. Plain non-skin counts and run lengths were tried first and
  failed on the stand-in (lashes and bangs made a drawn closed eye score 0.6-0.8). Limit: it shows the open eye is
  gone, not that a good closed eye replaced it (a first SDXL try that erased the eyes and painted hair also
  scored low), so the preview still gets a look.
- Sharpness: Laplacian variance of the face box at each target size. Drift: mean absolute difference outside the
  face between two frames (0 for layers by construction).

### Models and licences (alive)

| Part | Source | Pinned | Licence |
|---|---|---|---|
| Talking Head Anime 3, code | `tha3==0.1.9` on PyPI (a packaging of `pkhungurn/talking-head-anime-3-demo`) | version | MIT |
| THA3 weights (20 files) | Hugging Face `ksuriuri/talking-head-anime-3-models` @ `a538612b602a019e8c59c8d08e89727a3c34525b`, `zalgo3/talking-head-anime-3-models` @ `9b4698394d7f622c8d522fefc3220aaf28a1308e` | sha256 of every file (`pose.WEIGHT_SHA256`; identical on both mirrors) | CC BY 4.0 |
| Face box | `nagadomi/lbpcascade_animeface` | sha256 above | MIT |
| OpenCV | `opencv-python-headless` 4.x (5.x dropped `CascadeClassifier` from the main module) | version | Apache-2.0 |
| Inpainting | the base model, IP-Adapter and image encoder in the table above | revisions above | as above |
| See-through, code | `shitagaki-lab/see-through` @ `fc4440db7c076518e313f378e28b1504e9886a95` | commit; the checkout must be that commit, unchanged | Apache-2.0 |
| See-through weights | `layerdifforg/seethroughv0.0.2_layerdiff3d` @ `4477e6ce529bc6a141732e1a55a4932176db3b89` (10.2 GB), `layerdifforg/seethroughv0.0.1_marigold` @ `4f4ffc46050b6feb764b628859968a26e76e6b6a` (3.3 GB) | sha256 of all 40 files (`seethrough.WEIGHT_SHA256`) | CreativeML OpenRAIL++-M |

**Every Hugging Face download is pinned by revision and sha256** (docs/REUSE.md "Fix first" 1). `layers.py` and
`standin.py` load Animagine XL 4.0 and IP-Adapter only from `alive.pinned_snapshot`: it fetches just the pinned files
at the pinned revision, checks every hash (`alive.HF_PINS`, read from the files and matched to the Hub's LFS sha256
on 2026-12-02) and hands the loader the local folder, so an altered or extra file is never read. `generate.py` (the
portrait step, not part of this piece) still loads by repo name and revision only.

**Credit (See-through):** "See-through by Jian Lin, Chengze Li et al. (shitagaki-lab, SIGGRAPH 2026): code
Apache-2.0; LayerDiff3D and Marigold weights CreativeML OpenRAIL++-M", also in every `seethrough.py` report.

**Credit (CC BY 4.0, shown with any output of `pose.py`; also in every pose manifest's `credits`):** "Talking Head
Anime 3 by Pramook Khungurn: code MIT, model weights CC BY 4.0
(https://github.com/pkhungurn/talking-head-anime-3-demo)". The weights are loaded only after their hash matches,
with `torch.load(weights_only=True)` (tensors only, no code), through a replacement for tha3's own loader.
`tha3` lists wxPython (its GUI) as a dependency; `pose.py` doesn't use it, hence `--no-deps`.

`regions.json` may also hold `keep_out: [{cx, cy, r}]` (image px): circles cut out of every mask, hard-edged and
after feathering, so a facial mark such as a mole is never repainted (both tools; tested).

### Results on the stand-in (2026-12-02)

One run each, CPU only (bfloat16, AMX), on `standin.py`'s seed-7 girl, 1024 px; face box (264, 155, 498, 498) from
the cascade. Numbers are from `report.json` and `alive.py compare`; "looks" is one person-free look at the previews.

**A, layers** (`--work-size 768`, 20 steps, strength 0.85, all 15 states): every state `changed_outside_mask` 0;
seam ratio 0.32-1.19 (mouth.e highest); closed-eye openness 0.31 / 0.22 at full size. 505 CPU s (139 s wall) per
state, about 35 min for all 15; peak RSS about 11 GB (not re-measured on this run).
Looks: closed eyes closed; mouth a, i, o, frown and smile read; surprised reads. Weak: `half` came out fully closed
(a retry at strength 0.6 gave an open eye with a recoloured iris instead) and `happy_closed` the same as `closed` (no ^_^ arc); `e` is a pale smear and `u` hardly differs from `closed`;
the brows are under the bangs, so `raised`/`sad` hardly show; `blush` is blotchy; `surprised` and `look_up`
repainted the iris plain pink (the stand-in prompt names no eye colour: name it in the private prompt).

**B, pose** (THA3 `standard_float`, 42 frames: 14 states + 16 sway + 12 breathing): every state
`changed_outside_mask` 0; seam ratio 0.77-1.34; closed-eye openness 0.27 / 0.16. 6.9 CPU s per frame, 81 s wall
for all. The base is THA3's neutral re-render, not the portrait: mean drift 12.9 outside the face (of 255).
Looks: the expression geometry is right (a real half blink, a ^_^ arc, brows that move, open vowels), but the face
is soft (THA3 works at 512 px with the face 128 px wide) and closed lids are a grey-beige patch on the pale skin.

### C, See-through (`seethrough.py`): a PC GPU job ("amika-studio")

See-through splits the portrait into up to 23 depth-ordered layers, each inpainted where others hid it (front and
back hair, face, eye whites, irises, lashes, brows, mouth, clothes) and writes a PSD that Anime2.5DRig rigs (the
runtime session's part). It is the strongest form of the layered method (REUSE.md section 1 item 5). Run it
**locally only**: its Hugging Face Space and ModelScope demo would upload the portrait (D-009).

```sh
# in its own environment: CUDA PyTorch, then pip install -r art/requirements-seethrough.txt
python art/seethrough.py --fetch     # pinned code + 13.5 GB of pinned weights into art/private/seethrough, verified
python art/seethrough.py --check     # JSON {"ready", device, gpu, vram_gb, problems}; exit 0 = ready
python art/seethrough.py --image art/private/hero_rgba.png [--group-offload]   # -> art/out/alive/seethrough/hero/
```

For the installer's "amika-studio" job: run `--check`, then the image run; both exit non-zero with a reason. It needs
an NVIDIA GPU. VRAM is not measured here: the authors give 12-16 GB at 1280 px in bf16 for their own script, and
about 10 GB with group offload, also for their script (the authors' figures; this tool's are not measured).
`--group-offload` turns the same diffusers group offload on (`enable_group_offload(device, num_blocks_per_group=1)`
on both pipelines, right after loading, as See-through's loaders do); it is slower, and it is refused on the CPU.
Their NF4 8 GB route downloads other, unpinned weights, so it is not offered. Without a GPU it refuses unless
`--allow-cpu`. See-through's loaders put everything on `cuda` and fetch by repo name; `seethrough.py` loads the two
pipelines itself from the verified folders on the chosen device and hands them to See-through's own code, which then
runs unchanged. (Those loaders are also the only place See-through acts on its own `group_offload` argument, which
is why the tool applies it itself; before 2026-12-02 the flag did nothing here.) The checkout must be the pinned
commit with no tracked file changed and no untracked `.py`, `.pyi`, `.pyd`, `.so` or `.pth` file: `--check` and every
run refuse it otherwise. Its output is a PSD and layer PNGs plus `report.json` (timing, layer boxes), not an `amika-alive`
manifest: the layers are parts for a rig, not states. Whether Anime2.5DRig can shape the vowels is not checked here
(See-through's README says it does "blinking, lip-sync"); until someone tries it, a/i/u/e/o come from A.

**Not run here.** The weights were downloaded and verified, a separate environment was built at See-through's pins,
but running See-through's code in this cloud session was refused by its permission policy, and it has no GPU. So C
on the stand-in is **not measured**: no layers, sharpness, size or time. CI tests the pins, the refusals and the
glue against a fake of See-through's module (`test_seethrough.py`), never the model.

### A vs B

| | A layers | B pose |
|---|---|---|
| Face sharpness (Laplacian variance), watch-41 | 17,907 | 11,992 |
| Face sharpness, phone 1024 | 6,802 | 1,782 |
| Drift outside the face vs the portrait | 0 (base is the portrait) | 12.9 (re-rendered) |
| Drift outside the face, sequences (phone) | none (runtime sways) | 6.8 max |
| Watch bytes, PNG | 124-185 KB, all 7 under 200 KB | 150-221 KB: 45/46/49 mm over |
| Watch bytes, `--quantize-watch` | not measured | 44-57 KB |
| iPhone bytes | 1.39 MB | 19.6 MB (with sway and breathing frames) |
| CPU to make a set | about 2 h CPU (35 min wall) | about 5 min CPU (81 s wall) |
| Closed-eye openness at Watch sizes | 0.42-0.45 / 0.27-0.29 | 0.25-0.28 / 0.14-0.18 |

At Watch sizes A's left closed eye measures above the 0.4 judge (it passes at full size, and looks closed);
hair strands over that eye surviving the downscale is the likely reason, not verified.

**Recommendation: A for both the Watch and the iPhone**, with the runtime's breathing and sway transforms (the
runtime session draws sway as a rotation and never plays sequences). It keeps the portrait itself, twice to four
times sharper, and fits spec 4.5's 200 KB at every Watch size without quantising, so **no budget change is
proposed**. B is the fallback where A fails a state, and the faster way to preview; its weak spots (soft face, grey
lids, re-rendered base) are what the Watch would show. Not built, worth trying next: B's render of a state as the
starting image for A's inpainting at low strength, to get B's expression shapes at A's sharpness.

### Not measured

See-through (C) on anything, so no A/B/C comparison yet; on the real portrait (the lead runs it); on a real Watch or iPhone; the runtime's frame rate and battery cost;
quantized layers sets; how far a pose sway frame moves the eyes (the runtime does not combine them); THA3's head
angles in degrees; A's peak memory on this run; whether another seed fixes A's weak states.
