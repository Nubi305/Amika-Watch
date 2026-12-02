#!/usr/bin/env python3
"""Generate one portrait with free, open-weight models, locally.

Model: Animagine XL 4.0 (OpenRAIL++) through diffusers, with the SDXL
IP-Adapter Plus Face (h94/IP-Adapter, Apache-2.0) fed a reference image for
identity. Runs on CUDA when available, else CPU (Linux, macOS, Windows).

The repository is public (decision D-009): the reference image, the real
prompt and every output stay on the machine that runs this. The committed
default prompt is a neutral placeholder that describes no one. Put the real
settings in art/private/local.json (git-ignored), for example

    {"reference": "ref.png", "prompt": "...", "negative": "...", "seed": 1}

("reference" is relative to art/private/). Command-line options override the
file. References must sit in art/private/ or outside the repository; outputs
must go to art/out/ or art/private/ (both git-ignored) or outside the repository.

One run makes one image. Use --dry-run to print the resolved settings without
loading any model.

    python art/generate.py --dry-run
    python art/generate.py
    python art/generate.py --reference ~/ref.png --seed 7
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

ART_DIR = Path(__file__).resolve().parent
REPO_ROOT = ART_DIR.parent
PRIVATE_DIR = ART_DIR / "private"
OUT_DIR = ART_DIR / "out"

# Pinned model revisions (Hugging Face commit SHAs, read 2026-12-02).
BASE_MODEL = "cagliostrolab/animagine-xl-4.0"
BASE_REVISION = "2b7c1b397761bf5bd3cc42e5b39ec99314a75a96"
IP_ADAPTER_REPO = "h94/IP-Adapter"
IP_ADAPTER_REVISION = "018e402774aeeddd60609b4ecdb7e298259dc729"
IP_ADAPTER_SUBFOLDER = "sdxl_models"
IP_ADAPTER_WEIGHT = "ip-adapter-plus-face_sdxl_vit-h.safetensors"
# The "vit-h" SDXL adapters use the ViT-H image encoder in models/image_encoder.
IMAGE_ENCODER_SUBFOLDER = "models/image_encoder"

# Animagine XL 4.0 prompt format: 1girl, character, series, rating, general tags,
# quality tags last. This placeholder describes no one; the real prompt lives in
# art/private/local.json. The cherry-blossom hairpin is Amika's signature (D-009).
DEFAULT_PROMPT = (
    "1girl, solo, original, safe, "
    "small cherry blossom hairpin, gentle smile, looking at viewer, "
    "upper body, facing viewer, simple background, white background, pastel colors, "
    "masterpiece, high score, great score, absurdres"
)
DEFAULT_NEGATIVE = (
    "lowres, bad anatomy, bad hands, extra fingers, missing fingers, fewer digits, "
    "text, watermark, signature, logo, username, error, cropped, jpeg artifacts, "
    "worst quality, low quality, low score, bad score, average score, blurry, "
    "nsfw, explicit, questionable, nude, cleavage, revealing clothes, suggestive, sexual"
)
DEFAULT_SEED = 20261202
DEFAULT_STEPS = 28
DEFAULT_SIZE = 832
DEFAULT_GUIDANCE = 5.0  # Animagine 4 card recommends CFG 4-7
DEFAULT_IP_SCALE = 0.6
SMALL_SIZE = 240  # spec 4.5
LOCAL_SETTINGS = "local.json"  # in PRIVATE_DIR, git-ignored


def build_parser() -> argparse.ArgumentParser:
    """Options default to None so art/private/local.json can fill them in."""
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--reference", type=Path,
                   help="local reference image (art/private/ or outside the repo; never committed)")
    p.add_argument("--prompt")
    p.add_argument("--negative")
    p.add_argument("--seed", type=int)
    p.add_argument("--steps", type=int)
    p.add_argument("--width", type=int)
    p.add_argument("--height", type=int)
    p.add_argument("--guidance", type=float)
    p.add_argument("--ip-scale", type=float)
    p.add_argument("--out", type=Path)
    p.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    p.add_argument("--dry-run", action="store_true",
                   help="print resolved settings as JSON and exit; loads no model")
    return p


def defaults() -> dict:
    return {"reference": None, "prompt": DEFAULT_PROMPT, "negative": DEFAULT_NEGATIVE,
            "seed": DEFAULT_SEED, "steps": DEFAULT_STEPS, "width": DEFAULT_SIZE,
            "height": DEFAULT_SIZE, "guidance": DEFAULT_GUIDANCE, "ip_scale": DEFAULT_IP_SCALE,
            "out": OUT_DIR / "amika_hero.png"}


def resolve(args: argparse.Namespace) -> list[str]:
    """Fill unset options from art/private/local.json, then the defaults. Returns problems."""
    local = {}
    f = PRIVATE_DIR / LOCAL_SETTINGS
    if f.is_file():
        try:
            local = json.loads(f.read_text(encoding="utf-8"))
        except (OSError, ValueError) as e:
            return [f"cannot read {f}: {e}"]
        unknown = set(local) - set(defaults())
        if unknown:
            return [f"unknown keys in {f}: {sorted(unknown)}"]
        if local.get("reference"):
            local["reference"] = PRIVATE_DIR / local["reference"]
        if local.get("out"):
            local["out"] = Path(local["out"])
    for key, value in defaults().items():
        if getattr(args, key) is None:
            setattr(args, key, local.get(key, value))
    return []


def _inside(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def validate(args: argparse.Namespace) -> list[str]:
    """Return a list of problems; empty means the arguments are usable."""
    problems = []
    if args.reference is None:
        return ["no reference: pass --reference or set \"reference\" in art/private/local.json"]
    ref = Path(args.reference).expanduser().resolve()
    out = Path(args.out).expanduser().resolve()
    if _inside(out, REPO_ROOT) and not (_inside(out, OUT_DIR) or _inside(out, PRIVATE_DIR)):
        problems.append("--out is inside the repository; use art/out/ or art/private/ "
                        "(git-ignored) or a folder outside the repository")
    if not ref.is_file():
        problems.append(f"reference not found: {args.reference}")
    elif _inside(ref, REPO_ROOT) and not _inside(ref, PRIVATE_DIR):
        problems.append("reference is inside the repository; move it to art/private/ "
                        "(git-ignored) or outside the repository")
    if not args.prompt.strip():
        problems.append("--prompt is empty")
    if args.steps < 1:
        problems.append("--steps must be at least 1")
    for name in ("width", "height"):
        v = getattr(args, name)
        if v < 64 or v % 8:
            problems.append(f"--{name} must be a multiple of 8 and at least 64")
    if not 0.0 <= args.ip_scale <= 1.5:
        problems.append("--ip-scale must be between 0 and 1.5")
    if args.guidance <= 0:
        problems.append("--guidance must be positive")
    return problems


def settings(args: argparse.Namespace) -> dict:
    return {
        "base_model": BASE_MODEL, "base_revision": BASE_REVISION,
        "ip_adapter": f"{IP_ADAPTER_REPO}/{IP_ADAPTER_SUBFOLDER}/{IP_ADAPTER_WEIGHT}",
        "ip_adapter_revision": IP_ADAPTER_REVISION,
        "image_encoder": f"{IP_ADAPTER_REPO}/{IMAGE_ENCODER_SUBFOLDER}",
        "prompt": args.prompt, "negative": args.negative, "seed": args.seed,
        "steps": args.steps, "width": args.width, "height": args.height,
        "guidance": args.guidance, "ip_scale": args.ip_scale,
        "reference": str(Path(args.reference).expanduser().resolve()),
        "scheduler": "EulerAncestralDiscreteScheduler",
        "out": str(args.out), "device": args.device,
    }


def downscale(src: Path, dst: Path, size: int = SMALL_SIZE) -> Path:
    from PIL import Image
    with Image.open(src) as im:
        w, h = im.size
        side = min(w, h)  # centre-crop to a square so nothing is stretched
        box = ((w - side) // 2, (h - side) // 2, (w + side) // 2, (h + side) // 2)
        im.convert("RGBA").crop(box).resize((size, size), Image.LANCZOS).save(dst, optimize=True)
    return dst


def peak_rss_mb() -> int | None:
    """Peak resident memory of this process in MB, or None where it can't be read."""
    try:
        import resource  # Unix only; absent on Windows
    except ImportError:
        return None
    rss = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    # ru_maxrss is KiB on Linux, bytes on macOS.
    return round(rss / (1024 * 1024) if sys.platform == "darwin" else rss / 1024)


def generate(args: argparse.Namespace) -> dict:
    import torch
    from diffusers import EulerAncestralDiscreteScheduler, StableDiffusionXLPipeline
    from diffusers.utils import load_image
    from transformers import CLIPVisionModelWithProjection

    device = args.device
    if device == "auto":
        device = "cuda" if torch.cuda.is_available() else "cpu"
    dtype = torch.float16 if device == "cuda" else torch.float32

    encoder = CLIPVisionModelWithProjection.from_pretrained(
        IP_ADAPTER_REPO, subfolder=IMAGE_ENCODER_SUBFOLDER,
        revision=IP_ADAPTER_REVISION, dtype=dtype)  # transformers>=4.56 name
    pipe = StableDiffusionXLPipeline.from_pretrained(
        BASE_MODEL, revision=BASE_REVISION, image_encoder=encoder,
        torch_dtype=dtype, use_safetensors=True)
    # Animagine 4's card prefers Euler a.
    pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
    pipe.load_ip_adapter(IP_ADAPTER_REPO, subfolder=IP_ADAPTER_SUBFOLDER,
                         weight_name=IP_ADAPTER_WEIGHT, revision=IP_ADAPTER_REVISION)
    pipe.set_ip_adapter_scale(args.ip_scale)
    pipe.to(device)

    ref = load_image(str(Path(args.reference).expanduser().resolve()))
    gen = torch.Generator(device="cpu").manual_seed(args.seed)
    t0 = time.monotonic()
    image = pipe(prompt=args.prompt, negative_prompt=args.negative,
                 ip_adapter_image=ref, num_inference_steps=args.steps,
                 guidance_scale=args.guidance, width=args.width, height=args.height,
                 generator=gen).images[0]
    seconds = time.monotonic() - t0

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    image.save(out)
    small = downscale(out, out.with_name(out.stem + f"_{SMALL_SIZE}.png"))
    result = {"out": str(out), "small": str(small), "device": device,
              "sampling_seconds": round(seconds, 1), "peak_rss_mb": peak_rss_mb()}
    if device == "cuda":
        result["peak_vram_mb"] = round(torch.cuda.max_memory_allocated() / 2**20)
    return result


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    problems = resolve(args) or validate(args)
    if problems:
        for msg in problems:
            print(f"error: {msg}", file=sys.stderr)
        return 2
    if args.dry_run:
        print(json.dumps(settings(args), indent=2))
        return 0
    print(json.dumps(generate(args), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
