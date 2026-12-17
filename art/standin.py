#!/usr/bin/env python3
"""Make the stand-in portrait the alive tools are built and judged on.

Decision D-009: the tools never see the user's portrait. This makes a neutral
anime girl with the same base model as art/generate.py (Animagine XL 4.0, pinned)
from generate.py's placeholder prompt, with no reference image and no IP-Adapter,
on a white background, then removes the background (alive.matte_white).

    python art/standin.py                       # art/out/standin.png (+ standin_rgba.png)
    python art/standin.py --size 512 --steps 4  # quick check of the setup
    python art/standin.py --full-body           # art/out/standin_full.png: head to toe, 832x1216 (the
                                                # full-body target's stand-in, art/MANIFEST.md "Full body")

On CPU it runs in bfloat16 when the CPU supports it (--dtype float32 to force).
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import generate  # noqa: E402

STANDIN_SEED = 7
STANDIN_PROMPT = generate.DEFAULT_PROMPT.replace(
    "upper body, facing viewer", "upper body, facing viewer, straight-on, head straight, arms at sides")
# The full-body stand-in: the same neutral girl, standing, head to toe, on a tall SDXL size.
STANDIN_FULL_PROMPT = generate.DEFAULT_PROMPT.replace(
    "upper body, facing viewer", "full body, standing, head to toe, facing viewer, straight-on, head straight, "
    "arms at sides, feet visible")
FULL_SIZE = (832, 1216)        # width, height: an SDXL training size near 2:3


def plan(args) -> dict:
    """What a run makes: prompt, size (width, height) and output path."""
    full = getattr(args, "full_body", False)
    out = args.out
    if full and out == alive.OUT_DIR / "standin.png":
        out = alive.OUT_DIR / "standin_full.png"
    size = FULL_SIZE if full else (args.size, args.size)
    return {"prompt": STANDIN_FULL_PROMPT if full else STANDIN_PROMPT, "width": size[0], "height": size[1],
            "out": out}


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "standin.png")
    p.add_argument("--seed", type=int, default=STANDIN_SEED)
    p.add_argument("--steps", type=int, default=generate.DEFAULT_STEPS)
    p.add_argument("--size", type=int, default=generate.DEFAULT_SIZE)
    p.add_argument("--guidance", type=float, default=generate.DEFAULT_GUIDANCE)
    p.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    p.add_argument("--dtype", choices=["auto", "float32", "bfloat16", "float16"], default="auto")
    p.add_argument("--full-body", action="store_true", help="her whole body standing, on a tall canvas")
    p.add_argument("--dry-run", action="store_true")
    return p


def pick_dtype(torch, device: str, dtype: str):
    if dtype != "auto":
        return getattr(torch, dtype)
    if device == "cuda":
        return torch.float16
    return torch.bfloat16 if torch.backends.mkldnn.is_available() else torch.float32


def run(args) -> dict:
    import torch
    from diffusers import EulerAncestralDiscreteScheduler, StableDiffusionXLPipeline

    device = args.device if args.device != "auto" else ("cuda" if torch.cuda.is_available() else "cpu")
    dtype = pick_dtype(torch, device, args.dtype)
    pipe = StableDiffusionXLPipeline.from_pretrained(   # hash-verified local files only (alive.HF_PINS)
        alive.pinned_snapshot(generate.BASE_MODEL), torch_dtype=dtype, use_safetensors=True)
    pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
    pipe.to(device)
    gen = torch.Generator(device="cpu").manual_seed(args.seed)
    t0 = time.monotonic()
    what = plan(args)
    image = pipe(prompt=what["prompt"], negative_prompt=generate.DEFAULT_NEGATIVE,
                 num_inference_steps=args.steps, guidance_scale=args.guidance,
                 width=what["width"], height=what["height"], generator=gen).images[0]
    seconds = time.monotonic() - t0
    args.out = what["out"]
    args.out.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.out)
    import numpy as np
    rgba = alive.matte_white(np.array(image.convert("RGB")))
    rgba_path = args.out.with_name(args.out.stem + "_rgba.png")
    alive.save_png(rgba, rgba_path)
    return {"out": str(args.out), "rgba": str(rgba_path), "device": device, "dtype": str(dtype),
            "sampling_seconds": round(seconds, 1), "peak_rss_mb": generate.peak_rss_mb()}


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    problems = alive.check_paths(outputs=[plan(args)["out"]])
    if args.size < 64 or args.size % 8:
        problems.append("--size must be a multiple of 8 and at least 64")
    if args.steps < 1:
        problems.append("--steps must be at least 1")
    for msg in problems:
        print(f"error: {msg}", file=sys.stderr)
    if problems:
        return 2
    if args.dry_run:
        what = plan(args)
        print(json.dumps({"prompt": what["prompt"], "seed": args.seed, "steps": args.steps,
                          "size": what["width"] if what["width"] == what["height"] else [what["width"], what["height"]],
                          "out": str(what["out"])}, indent=2))
        return 0
    print(json.dumps(run(args), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
