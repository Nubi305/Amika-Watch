#!/usr/bin/env python3
"""Generate one Amika portrait with free, open-weight models, locally.

Model: Animagine XL 4.0 (OpenRAIL++) through diffusers, with the SDXL
IP-Adapter Plus Face (h94/IP-Adapter, Apache-2.0) fed a reference image for
identity. Runs on CUDA when available, else CPU.

The reference image is a local file you pass with --reference. It is never
committed: keep it in art/private/ (git-ignored) or outside the repository.
The repository is public, so this script refuses a reference that sits inside
the repository anywhere but art/private/. Outputs go to art/out/ (git-ignored).

One run makes one image. Use --dry-run to print the resolved settings without
loading any model.

    python art/generate.py --reference art/private/ref.png
    python art/generate.py --reference ~/ref.png --steps 30 --seed 7 --dry-run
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

# Animagine XL 4.0 prompt format: subject tags, then its quality tags at the end.
DEFAULT_PROMPT = (
    "1girl, solo, amika, pink hair, twintails, ahoge, cherry blossom hair ornament, "
    "blue eyes, light blue ribbons, blush, gentle smile, looking at viewer, "
    "red and white kimono collar, upper body, facing viewer, "
    "simple background, white background, pastel colors, "
    "masterpiece, high score, great score, absurdres"
)
DEFAULT_NEGATIVE = (
    "lowres, bad anatomy, bad hands, extra fingers, missing fingers, fewer digits, "
    "text, watermark, signature, logo, username, error, cropped, jpeg artifacts, "
    "worst quality, low quality, low score, bad score, average score, blurry, "
    "nsfw, nude, cleavage, revealing clothes, suggestive, sexual"
)
DEFAULT_SEED = 20261202
DEFAULT_STEPS = 28
DEFAULT_SIZE = 832
DEFAULT_GUIDANCE = 5.0  # Animagine 4 card recommends CFG 4-7
DEFAULT_IP_SCALE = 0.6
SMALL_SIZE = 240  # spec 4.5


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--reference", required=True, type=Path,
                   help="local reference image for identity (never committed)")
    p.add_argument("--prompt", default=DEFAULT_PROMPT)
    p.add_argument("--negative", default=DEFAULT_NEGATIVE)
    p.add_argument("--seed", type=int, default=DEFAULT_SEED)
    p.add_argument("--steps", type=int, default=DEFAULT_STEPS)
    p.add_argument("--width", type=int, default=DEFAULT_SIZE)
    p.add_argument("--height", type=int, default=DEFAULT_SIZE)
    p.add_argument("--guidance", type=float, default=DEFAULT_GUIDANCE)
    p.add_argument("--ip-scale", type=float, default=DEFAULT_IP_SCALE)
    p.add_argument("--out", type=Path, default=OUT_DIR / "amika_hero.png")
    p.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    p.add_argument("--dry-run", action="store_true",
                   help="print resolved settings as JSON and exit; loads no model")
    return p


def _inside(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def validate(args: argparse.Namespace) -> list[str]:
    """Return a list of problems; empty means the arguments are usable."""
    problems = []
    ref = args.reference.expanduser().resolve()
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
        "out": str(args.out), "device": args.device,
    }


def downscale(src: Path, dst: Path, size: int = SMALL_SIZE) -> Path:
    from PIL import Image
    with Image.open(src) as im:
        im.convert("RGBA").resize((size, size), Image.LANCZOS).save(dst, optimize=True)
    return dst


def generate(args: argparse.Namespace) -> dict:  # pragma: no cover - needs model weights
    import resource
    import torch
    from diffusers import StableDiffusionXLPipeline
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
    pipe.load_ip_adapter(IP_ADAPTER_REPO, subfolder=IP_ADAPTER_SUBFOLDER,
                         weight_name=IP_ADAPTER_WEIGHT, revision=IP_ADAPTER_REVISION)
    pipe.set_ip_adapter_scale(args.ip_scale)
    pipe.to(device)

    ref = load_image(str(args.reference.expanduser().resolve()))
    gen = torch.Generator(device="cpu").manual_seed(args.seed)
    t0 = time.monotonic()
    image = pipe(prompt=args.prompt, negative_prompt=args.negative,
                 ip_adapter_image=ref, num_inference_steps=args.steps,
                 guidance_scale=args.guidance, width=args.width, height=args.height,
                 generator=gen).images[0]
    seconds = time.monotonic() - t0

    args.out.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.out)
    small = downscale(args.out, args.out.with_name(args.out.stem + f"_{SMALL_SIZE}.png"))
    # ru_maxrss is KiB on Linux, bytes on macOS.
    rss = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
    peak_mb = rss / (1024 * 1024) if sys.platform == "darwin" else rss / 1024
    return {"out": str(args.out), "small": str(small), "device": device,
            "sampling_seconds": round(seconds, 1), "peak_rss_mb": round(peak_mb)}


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    problems = validate(args)
    if problems:
        for msg in problems:
            print(f"error: {msg}", file=sys.stderr)
        return 2
    if args.dry_run:
        print(json.dumps(settings(args), indent=2))
        return 0
    print(json.dumps(generate(args), indent=2))  # pragma: no cover
    return 0  # pragma: no cover


if __name__ == "__main__":
    sys.exit(main())
