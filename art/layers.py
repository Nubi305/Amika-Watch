#!/usr/bin/env python3
"""A: layered sprites from one portrait (decision D-016).

1. Find the eyes, brows and mouth with hysts/anime-face-detector (MIT code, MIT
   weights on Hugging Face, revisions and sha256 pinned in alive.py): a face box and
   28 landmarks.
2. Inpaint only those regions with SDXL inpainting on the same base model as the hero
   portrait (Animagine XL 4.0), with the IP-Adapter Plus Face fed the portrait's own
   face for identity, fixed seed per layer. Eyes: open (the portrait itself), half,
   closed, happy-closed (^^), surprised, looking up. Mouths: closed (the portrait),
   a, i, u, e, o, smile, frown. Optional: brows (raised, troubled) and a blush overlay.
3. Write a base image plus feathered RGBA patches with offsets and a manifest
   (schema amika.sprites/1) per target: the seven Watch sizes and the iPhone (1024).

Judges, run on every patch and written to report.json: pixels outside the patch mask
are identical to the base (exact); the seam (gradient energy on the mask border over
the base's) and, for eye states, the eye-openness ratio against the open eye.

    python art/layers.py --portrait art/private/portrait.png --tags "1girl, solo, ..."
    python art/layers.py --portrait ... --dry-run

The portrait, the tags that describe it and every output stay private (D-009).
"""
from __future__ import annotations

import argparse
import json
import sys
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import generate  # noqa: E402  (pinned base model, IP-Adapter, quality tags)

QUALITY = "masterpiece, high score, great score, absurdres"
NEGATIVE = generate.DEFAULT_NEGATIVE

# layer -> state -> (prompt tags, strength). None = the portrait already shows it.
LAYER_STATES: dict[str, dict[str, tuple[str, float] | None]] = {
    "eyes": {
        "open": None,
        "half": ("half-closed eyes, sleepy", 0.9),
        "closed": ("closed eyes, eyelashes", 0.95),
        "happy_closed": ("happy, ^_^, closed eyes, curved eyes", 0.95),
        "surprised": ("surprised, wide-eyed, small pupils", 0.9),
        "up": ("looking up, eyes looking up", 0.9),
    },
    "mouth": {
        "closed": None,
        "a": ("open mouth, wide open mouth, talking", 0.95),
        "i": ("grin, teeth, parted lips", 0.95),
        "u": ("pout, small open mouth", 0.95),
        "e": ("open mouth, talking, half-open mouth", 0.95),
        "o": ("o mouth, :o, round open mouth", 0.95),
        "smile": ("smile, closed mouth, happy", 0.9),
        "frown": ("frown, closed mouth, sad", 0.9),
    },
    "brows": {
        "neutral": None,
        "raised": ("raised eyebrows", 0.85),
        "troubled": ("furrowed brow, worried, sad eyebrows", 0.85),
    },
    "blush": {
        "none": None,
        "on": ("blush, blushing, pink cheeks", 0.6),
    },
}
OPTIONAL_LAYERS = ("brows", "blush")
Z = {"blush": 1, "mouth": 2, "eyes": 3, "brows": 4}

# Clips the runtime plays, composed from layer states (schema amika.sprites/1).
COMPOSE = {
    "rest": {},
    "blink_0": {"eyes": "half"}, "blink_1": {"eyes": "closed"}, "blink_2": {"eyes": "half"},
    "talk_a": {"mouth": "a"}, "talk_i": {"mouth": "i"}, "talk_u": {"mouth": "u"},
    "talk_e": {"mouth": "e"}, "talk_o": {"mouth": "o"},
    "happy": {"eyes": "happy_closed", "mouth": "smile", "blush": "on"},
    "sad": {"mouth": "frown", "brows": "troubled", "eyes": "half"},
    "surprised": {"eyes": "surprised", "mouth": "o", "brows": "raised"},
    "thinking": {"eyes": "up", "mouth": "closed"},
    "alert": {"eyes": "surprised", "mouth": "a", "brows": "raised"},
    "listening": {"mouth": "smile", "brows": "raised"},
}
CLIPS = {
    "rest": {"fps": 1, "loop": False, "frames": ["rest"]},
    "blink": {"fps": 16, "loop": False, "frames": ["blink_0", "blink_1", "blink_2"]},
    **{f"talk_{v}": {"fps": 12, "loop": False, "frames": [f"talk_{v}"]} for v in "aiueo"},
    **{e: {"fps": 1, "loop": False, "frames": [e]}
       for e in ("happy", "sad", "surprised", "thinking", "alert", "listening")},
}
STATES = {
    "idle": {"clip": "rest", "blink": True, "motion": "breathe"},
    "listening": {"clip": "listening", "blink": True, "motion": "breathe"},
    "thinking": {"clip": "thinking", "blink": True},
    "talking": {"clip": "rest", "visemes": True, "blink": True},
    "happy": {"clip": "happy", "blink": False},
    "sad": {"clip": "sad", "blink": True},
    "alert": {"clip": "alert", "blink": False},
}
MOTION = {"breathe": {"scale": [1.0, 1.03], "period_s": 2.0},
          "sway": {"rotate_deg": [-1.5, 1.5], "period_s": 4.0}}

DEFAULT_SEED = 20261202
DEFAULT_STEPS = 20
DEFAULT_IP_SCALE = 0.5
CLOSED_EYE_MAX_RATIO = 0.6  # judge: closed-eye openness / open-eye openness


# ---------------------------------------------------------------- regions and masks

@dataclass
class Region:
    layer: str
    box: alive.Box  # the patch rectangle, in portrait pixels
    shapes: list[alive.Box]  # ellipses inside it that the mask covers


def regions(face: alive.Face, layers: list[str]) -> dict[str, Region]:
    """Patch rectangles. Each holds its ellipses plus a margin for the feather, so
    the mask (and the patch's alpha) is 0 on the rectangle's edge."""
    d = face.eye_distance
    feather = max(2, round(0.06 * d))
    out = {}

    def grow(b: alive.Box, m: int) -> alive.Box:
        return alive.Box(b.x0 - m, b.y0 - m, b.x1 + m, b.y1 + m)

    if "eyes" in layers:
        e1, e2 = face.eye_boxes()
        out["eyes"] = Region("eyes", grow(alive.Box(min(e1.x0, e2.x0), min(e1.y0, e2.y0),
                                                    max(e1.x1, e2.x1), max(e1.y1, e2.y1)), 2 * feather),
                             [e1, e2])
    if "mouth" in layers:
        m = face.mouth_box()
        out["mouth"] = Region("mouth", grow(m, 2 * feather), [m])
    if "brows" in layers:
        b = face.brows_box()
        half = (b.x0 + b.x1) // 2
        out["brows"] = Region("brows", grow(b, 2 * feather),
                              [alive.Box(b.x0, b.y0, half - 1, b.y1), alive.Box(half + 1, b.y0, b.x1, b.y1)])
    if "blush" in layers:
        e1, e2 = face.eye_boxes()
        m = face.mouth_box()
        h = max(4, (m.y0 - max(e1.y1, e2.y1)) + round(0.15 * d))
        y0 = max(e1.y1, e2.y1) - round(0.05 * d)
        c1 = alive.Box(e1.x0, y0, e1.x0 + round(0.45 * e1.w + 0.1 * d), y0 + h)
        c2 = alive.Box(e2.x1 - round(0.45 * e2.w + 0.1 * d), y0, e2.x1, y0 + h)
        out["blush"] = Region("blush", grow(alive.Box(c1.x0, y0, c2.x1, y0 + h), 2 * feather), [c1, c2])
    return out


def feather_mask(region: Region, feather: int) -> np.ndarray:
    """uint8 alpha over region.box: ellipses, blurred by `feather`, then forced to 0
    within `feather` px of the box edge so nothing leaks past the rectangle."""
    b = region.box
    m = Image.new("L", (b.w, b.h), 0)
    d = ImageDraw.Draw(m)
    for s in region.shapes:
        d.ellipse((s.x0 - b.x0, s.y0 - b.y0, s.x1 - b.x0, s.y1 - b.y0), fill=255)
    a = np.asarray(m.filter(ImageFilter.GaussianBlur(feather / 2)), dtype=np.uint8).copy()
    e = max(1, feather // 2)
    a[:e, :] = 0
    a[-e:, :] = 0
    a[:, :e] = 0
    a[:, -e:] = 0
    return a


def make_patch(base: Image.Image, painted: Image.Image, region: Region, feather: int) -> Image.Image:
    """RGBA patch the size of region.box: the inpainted pixels with the feathered
    mask as alpha (times the base's own alpha, so transparency is kept)."""
    b = region.box
    rgb = painted.convert("RGB").crop((b.x0, b.y0, b.x1, b.y1))
    alpha = feather_mask(region, feather).astype(np.float32)
    base_a = np.asarray(alive.crop_padded(base, b))[..., 3].astype(np.float32)
    a = np.round(alpha * base_a / 255).astype(np.uint8)
    out = np.dstack([np.asarray(rgb), a])
    out[a == 0] = 0  # fully transparent pixels carry no colour
    return Image.fromarray(out, "RGBA")


# ---------------------------------------------------------------- judges

def judge_patch(base: Image.Image, patch: Image.Image, x: int, y: int) -> dict:
    """exact: every pixel outside the patch's mask equals the base after compositing.
    seam: gradient energy on the mask border, composite over base."""
    comp = alive.composite(base, patch, x, y)
    alpha = np.zeros((base.height, base.width), dtype=np.uint8)
    pa = np.asarray(patch)[..., 3]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(base.width, x + patch.width), min(base.height, y + patch.height)
    alpha[y0:y1, x0:x1] = pa[y0 - y:y1 - y, x0 - x:x1 - x]
    outside = alpha == 0
    b = np.asarray(base.convert("RGBA"))
    c = np.asarray(comp)
    exact = bool((b[outside] == c[outside]).all())
    return {"exact_outside": exact, "seam_ratio": round(alive.seam_ratio(base, comp, alpha), 3)}


# ---------------------------------------------------------------- inpainting

def load_pipeline(device: str):  # needs torch, diffusers, the weights
    import torch
    from diffusers import EulerAncestralDiscreteScheduler, StableDiffusionXLInpaintPipeline
    from transformers import CLIPVisionModelWithProjection
    dtype = torch.float16 if device == "cuda" else torch.bfloat16  # bf16 halves CPU RAM
    enc = CLIPVisionModelWithProjection.from_pretrained(
        generate.IP_ADAPTER_REPO, subfolder=generate.IMAGE_ENCODER_SUBFOLDER,
        revision=generate.IP_ADAPTER_REVISION, dtype=dtype)
    pipe = StableDiffusionXLInpaintPipeline.from_pretrained(
        generate.BASE_MODEL, revision=generate.BASE_REVISION, image_encoder=enc,
        torch_dtype=dtype, use_safetensors=True)
    pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
    pipe.load_ip_adapter(generate.IP_ADAPTER_REPO, subfolder=generate.IP_ADAPTER_SUBFOLDER,
                         weight_name=generate.IP_ADAPTER_WEIGHT, revision=generate.IP_ADAPTER_REVISION)
    pipe.set_progress_bar_config(disable=True)
    return pipe.to(device)


def context_box(face: alive.Face, region: Region) -> alive.Box:
    """Square crop the model sees: the whole face plus margin, so it draws the region
    in context and at a size SDXL likes once scaled to the working resolution."""
    fb = face.bbox
    side = int(max(fb.w, fb.h) * 1.6)
    cx = (region.box.x0 + region.box.x1) / 2 * 0.3 + (fb.x0 + fb.x1) / 2 * 0.7
    cy = (region.box.y0 + region.box.y1) / 2 * 0.3 + (fb.y0 + fb.y1) / 2 * 0.7
    return alive.Box(int(cx - side / 2), int(cy - side / 2), int(cx - side / 2) + side, int(cy - side / 2) + side)


def inpaint(pipe, base: Image.Image, face: alive.Face, region: Region, prompt: str, strength: float,
            seed: int, steps: int, ip_scale: float, res: int) -> Image.Image:
    """The full-size portrait with `region` repainted (only the region matters)."""
    import torch
    ctx = context_box(face, region)
    flat = alive.flatten(alive.crop_padded(base, ctx)).resize((res, res), Image.LANCZOS)
    m = Image.new("L", base.size, 0)
    d = ImageDraw.Draw(m)
    for s in region.shapes:  # the model repaints a little more than the ellipses
        pad = max(2, round(0.08 * face.eye_distance))
        d.ellipse((s.x0 - pad, s.y0 - pad, s.x1 + pad, s.y1 + pad), fill=255)
    mask = alive.crop_padded(m.convert("RGBA"), ctx).convert("L").resize((res, res), Image.NEAREST)
    ref = alive.flatten(alive.crop_padded(base, face.bbox))
    pipe.set_ip_adapter_scale(ip_scale)
    out = pipe(prompt=prompt, negative_prompt=NEGATIVE, image=flat, mask_image=mask, ip_adapter_image=ref,
               strength=strength, num_inference_steps=steps, guidance_scale=generate.DEFAULT_GUIDANCE,
               width=res, height=res, generator=torch.Generator("cpu").manual_seed(seed)).images[0]
    back = out.resize((ctx.w, ctx.h), Image.LANCZOS)
    full = alive.flatten(base).copy()
    full.paste(back, (ctx.x0, ctx.y0))
    return full


# ---------------------------------------------------------------- output

def layer_seed(seed: int, layer: str) -> int:
    """One fixed seed per layer, so every state of a layer starts from the same noise."""
    return seed + sum(ord(c) for c in layer)


def scale_patch(patch: Image.Image, x: int, y: int, crop: alive.Box, s: float):
    """Move a portrait-space patch into a target's sprite space. The patch is
    resampled on its own, so its alpha stays 0 where it was 0 on the edges."""
    nx, ny = (x - crop.x0) * s, (y - crop.y0) * s
    x0, y0 = int(np.floor(nx)), int(np.floor(ny))
    x1, y1 = int(np.ceil(nx + patch.width * s)), int(np.ceil(ny + patch.height * s))
    canvas = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    big = patch.resize((max(1, round(patch.width * s)), max(1, round(patch.height * s))), Image.LANCZOS)
    canvas.paste(big, (round(nx) - x0, round(ny) - y0))
    a = np.asarray(canvas).copy()
    a[a[..., 3] == 0] = 0
    return Image.fromarray(a, "RGBA"), x0, y0


def write_target(target: str, side: int, base: Image.Image, patches: dict, crop: alive.Box,
                 folder: Path, colors: int | None) -> dict:
    folder.mkdir(parents=True, exist_ok=True)
    s = side / crop.w
    small_base = alive.crop_padded(base, crop).resize((side, side), Image.LANCZOS)
    alive.save_png(small_base, folder / "base.png", colors)
    layers = {}
    for lname, states in patches.items():
        out_states = {}
        for st, val in states.items():
            if val is None:
                out_states[st] = None
                continue
            p, x, y = scale_patch(val[0], val[1], val[2], crop, s)
            fname = f"{lname}_{st}.png"
            alive.save_png(p, folder / fname, colors)
            out_states[st] = {"file": fname, "x": x, "y": y}
        layers[lname] = {"z": Z[lname], "states": out_states}
    frames = {fid: {"compose": {k: v for k, v in comp.items() if k in layers}}
              for fid, comp in COMPOSE.items()}
    manifest = {
        "schema": alive.SCHEMA, "generator": "layers", "target": target, "size": [side, side],
        "base": "base.png", "layers": layers, "frames": frames, "clips": CLIPS,
        "visemes": {**{v: f"talk_{v}" for v in "aiueo"}, "rest": "rest"}, "blink": "blink",
        "states": STATES, "motion": MOTION,
    }
    alive.write_manifest(folder, manifest)
    return manifest


def build_args(argv=None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="layered sprite generator (A)")
    p.add_argument("--portrait", type=Path, required=True, help="RGBA portrait, any size (private)")
    p.add_argument("--tags", default="1girl, solo",
                   help="tags that describe the portrait (kept private: pass them, never commit them)")
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "layers")
    p.add_argument("--layers", default="eyes,mouth,brows,blush")
    p.add_argument("--seed", type=int, default=DEFAULT_SEED)
    p.add_argument("--steps", type=int, default=DEFAULT_STEPS)
    p.add_argument("--ip-scale", type=float, default=DEFAULT_IP_SCALE)
    p.add_argument("--res", type=int, default=0, help="working resolution (default 768 CPU, 1024 CUDA)")
    p.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    p.add_argument("--targets", default=",".join(alive.TARGETS))
    p.add_argument("--watch-colors", type=int, default=128)
    p.add_argument("--face-json", type=Path)
    p.add_argument("--dry-run", action="store_true")
    return p.parse_args(argv)


def validate(args) -> list[str]:
    problems = []
    if not args.portrait.expanduser().is_file():
        problems.append(f"portrait not found: {args.portrait}")
    for path, what in ((args.portrait, "--portrait"), (args.out, "--out")):
        msg = alive.check_private_path(path, what)
        if msg:
            problems.append(msg)
    layers = args.layers.split(",")
    unknown = [x for x in layers if x not in LAYER_STATES]
    if unknown:
        problems.append(f"unknown layers {unknown}")
    if not {"eyes", "mouth"} <= set(layers):
        problems.append("eyes and mouth are required layers")
    bad = [t for t in args.targets.split(",") if t not in alive.TARGETS]
    if bad:
        problems.append(f"unknown targets {bad}")
    if args.steps < 1:
        problems.append("--steps must be at least 1")
    return problems


def run(args) -> dict:
    import torch
    device = args.device
    if device == "auto":
        device = "cuda" if torch.cuda.is_available() else "cpu"
    res = args.res or (1024 if device == "cuda" else 768)
    base = alive.load_rgba(args.portrait)
    face = (alive.Face.from_json(json.loads(args.face_json.read_text())) if args.face_json
            else alive.detect_face(base, device="cpu"))
    feather = max(2, round(0.06 * face.eye_distance))
    layer_names = args.layers.split(",")
    regs = regions(face, layer_names)
    skin = alive.skin_colour(base, face)
    eye_boxes = face.eye_boxes()
    open_eye = np.mean([alive.eye_openness(base, e, skin) for e in eye_boxes])

    with alive.Timer() as t_load:
        pipe = load_pipeline(device)
    patches, judges = {}, {}
    with alive.Timer() as t_paint:
        for lname in layer_names:
            reg = regs[lname]
            patches[lname] = {}
            for st, spec in LAYER_STATES[lname].items():
                if spec is None:
                    patches[lname][st] = None
                    continue
                tags, strength = spec
                prompt = f"{args.tags}, {tags}, {QUALITY}"
                with alive.Timer() as t:
                    painted = inpaint(pipe, base, face, reg, prompt, strength,
                                      layer_seed(args.seed, lname), args.steps, args.ip_scale, res)
                patch = make_patch(base, painted, reg, feather)
                patches[lname][st] = (patch, reg.box.x0, reg.box.y0)
                j = judge_patch(base, patch, reg.box.x0, reg.box.y0)
                j["seconds"] = round(t.wall, 1)
                if lname == "eyes":
                    comp = alive.composite(base, patch, reg.box.x0, reg.box.y0)
                    o = np.mean([alive.eye_openness(comp, e, skin) for e in eye_boxes])
                    j["openness_ratio"] = round(float(o / max(open_eye, 1e-6)), 3)
                    if st == "closed":
                        j["closed_ok"] = j["openness_ratio"] <= CLOSED_EYE_MAX_RATIO
                judges[f"{lname}.{st}"] = j
                alive.save_png(patch, args.out / "full" / f"{lname}_{st}.png")
                print(f"{lname}.{st}: {j}", flush=True)
    alive.save_png(base, args.out / "full" / "base.png")
    crop = alive.sprite_box(face, base.size)
    report = {"device": device, "res": res, "steps": args.steps, "seed": args.seed,
              "load_s": round(t_load.wall, 1), "paint_wall_s": round(t_paint.wall, 1),
              "paint_cpu_s": round(t_paint.cpu, 1), "open_eye_openness": round(float(open_eye), 3),
              "judges": judges, "targets": {}}
    for target in args.targets.split(","):
        side = alive.TARGETS[target]
        colors = args.watch_colors if target.startswith("watch") and args.watch_colors else None
        m = write_target(target, side, base, patches, crop, args.out / target, colors)
        report["targets"][target] = {"bytes": m["bytes_total"],
                                     "problems": alive.validate_manifest(args.out / target, m)}
    (args.out / "face.json").write_text(json.dumps(face.to_json()))
    (args.out / "report.json").write_text(json.dumps(report, indent=1))
    return report


def main(argv=None) -> int:
    args = build_args(argv)
    problems = validate(args)
    if problems:
        for m in problems:
            print(f"error: {m}", file=sys.stderr)
        return 2
    if args.dry_run:
        print(json.dumps({"portrait": str(args.portrait), "out": str(args.out), "layers": args.layers,
                          "seed": args.seed, "steps": args.steps, "ip_scale": args.ip_scale,
                          "states": {k: [s for s, v in LAYER_STATES[k].items() if v]
                                     for k in args.layers.split(",")}}, indent=1))
        return 0
    print(json.dumps(run(args), indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
