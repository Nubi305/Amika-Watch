#!/usr/bin/env python3
"""Alive Amika as layered sprites: the locked portrait stays the base, and only
the eye, mouth, brow and cheek regions are repainted, once per state, with SDXL
inpainting on the same base model as art/generate.py (Animagine XL 4.0, pinned)
plus IP-Adapter Plus Face fed the portrait itself for identity, fixed seed.

Regions: the face box comes from lbpcascade_animeface (MIT, OpenCV, pinned
sha256), --face, or a regions.json; eyes, mouth, brows and cheeks are derived
from it by anime-face proportions (alive.regions_from_face). A hand-corrected
regions.json (alive.Regions.to_dict) overrides any part.

Each state becomes a feathered patch: pixels outside its mask are the base,
bit for bit. The judges (seam ratio, eye closure, pixels outside the mask) are
measured and written to <out>/report.json.

    python art/layers.py --image art/out/standin_rgba.png --cascade art/private/lbpcascade_animeface.xml
    python art/layers.py --image ... --face 300,280,260,260 --states eyes.closed,mouth.a --dry-run

Privacy (D-009): inputs and outputs stay in art/private/, art/out/ or outside the
repository. The real prompt can come from art/private/local.json ("prompt",
"negative", as for generate.py).
"""
from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import generate  # noqa: E402
from alive import Box, Patch  # noqa: E402

# Danbooru-style tags added to the portrait's prompt for each state (Animagine's
# tag vocabulary). The base already shows eyes "open" and mouth "closed".
STATE_TAGS = {
    "eyes": {"half": "half-closed eyes", "closed": "closed eyes, eyelashes, calm", "happy_closed": "closed eyes, ^_^, happy, eyelashes",
             "surprised": "surprised, wide-eyed", "look_up": "looking up"},
    "mouth": {"a": "open mouth, :o", "i": "parted lips, teeth, wide mouth", "u": "pout, small mouth",
              "e": "open mouth, teeth", "o": ":o, open mouth, round mouth", "smile": "smile, closed mouth",
              "frown": "frown, closed mouth"},
    "brows": {"raised": "raised eyebrows", "sad": "sad eyebrows, worried"},
    "blush": {"on": "blush"},
}
# Portrait tags that contradict a state are dropped from the prompt for it.
CONFLICTS = {
    "eyes": {"looking at viewer", "open eyes", "wide-eyed", "half-closed eyes", "closed eyes"},
    "mouth": {"gentle smile", "smile", "closed mouth", "open mouth", ":d", ":o", "frown"},
    "brows": set(),
    "blush": set(),
}


def prompt_for(prompt: str, layer: str, state: str) -> str:
    """The portrait's prompt without tags that contradict the state, plus the state's tags."""
    tags = [t.strip() for t in prompt.split(",") if t.strip()]
    keep = [t for t in tags if t.lower() not in CONFLICTS[layer]]
    return ", ".join(keep + [STATE_TAGS[layer][state]])


DEFAULT_STATES = [f"{l}.{s}" for l, states in STATE_TAGS.items() for s in states]
# How far the generated area reaches beyond the kept (feathered) area, so the
# kept pixels are all newly painted and match each other.
GEN_MARGIN = 1.12  # 1.35 let SDXL paint bangs over erased eyes on the stand-in
FEATHER = 0.35
DEFAULT_STRENGTH = 0.85  # 0.85 drew closed eyes on the stand-in; 1.0 and 0.9 drew worse
DEFAULT_STEPS = 24
WORK_SIZE = 1024  # SDXL's native size; the face crop is scaled to it


def parse_face(text: str) -> Box:
    x, y, w, h = (int(v) for v in text.split(","))
    return Box(x, y, w, h)


def work_box(regions: alive.Regions, shape: tuple[int, int]) -> Box:
    """The square crop sent to SDXL: the face with room around it (1.6x its width)."""
    f = regions.face
    side = round(1.6 * max(f.w, f.h))
    return Box(round(f.cx - side / 2), round(f.cy - side / 2), side, side)


def masks_for(layer: str, regions: alive.Regions, shape: tuple[int, int],
              gen_margin: float = GEN_MARGIN) -> tuple[np.ndarray, np.ndarray]:
    """(generate mask, keep mask): SDXL repaints the larger ellipse; the patch keeps
    the smaller, feathered one."""
    ells = regions.layer_ellipses(layer)
    gen = alive.ellipse_mask(shape, [alive.Ellipse(e.cx, e.cy, e.rx * gen_margin, e.ry * gen_margin)
                                     for e in ells], 1e-6)
    keep = alive.ellipse_mask(shape, ells, FEATHER)
    return alive.apply_keep_out(gen, regions.keep_out), alive.apply_keep_out(keep, regions.keep_out)


class DiffusersInpainter:
    """SDXL inpainting with Animagine XL 4.0 + IP-Adapter Plus Face (generate.py's pins)."""

    def __init__(self, device: str = "auto", dtype: str = "auto", ip_scale: float = generate.DEFAULT_IP_SCALE):
        import torch
        from diffusers import EulerAncestralDiscreteScheduler, StableDiffusionXLInpaintPipeline
        from transformers import CLIPVisionModelWithProjection
        import standin
        self.torch = torch
        self.device = device if device != "auto" else ("cuda" if torch.cuda.is_available() else "cpu")
        dt = standin.pick_dtype(torch, self.device, dtype)
        # Only hash-verified local files are loaded (alive.HF_PINS).
        base = alive.pinned_snapshot(generate.BASE_MODEL)
        ip = alive.pinned_snapshot(generate.IP_ADAPTER_REPO)
        encoder = CLIPVisionModelWithProjection.from_pretrained(
            ip / generate.IMAGE_ENCODER_SUBFOLDER, dtype=dt, use_safetensors=True)
        pipe = StableDiffusionXLInpaintPipeline.from_pretrained(
            base, image_encoder=encoder, torch_dtype=dt, use_safetensors=True)
        pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
        pipe.load_ip_adapter(str(ip), subfolder=generate.IP_ADAPTER_SUBFOLDER,
                             weight_name=generate.IP_ADAPTER_WEIGHT)
        pipe.set_ip_adapter_scale(ip_scale)
        pipe.to(self.device)
        self.pipe = pipe

    def __call__(self, image, mask, prompt: str, negative: str, seed: int, reference,
                 steps: int, strength: float, guidance: float):
        gen = self.torch.Generator(device="cpu").manual_seed(seed)
        return self.pipe(prompt=prompt, negative_prompt=negative, image=image, mask_image=mask,
                         ip_adapter_image=reference, num_inference_steps=steps, strength=strength,
                         guidance_scale=guidance, width=image.width, height=image.height,
                         generator=gen).images[0]


def build(image: np.ndarray, regions: alive.Regions, inpaint, states: list[str], prompt: str,
          negative: str, seed: int, steps: int, strength: float, guidance: float,
          work_size: int = WORK_SIZE, preview_dir: Path | None = None,
          gen_margin: float = GEN_MARGIN) -> tuple[alive.AliveSet, dict]:
    """Repaint each state and cut its patch. `inpaint` is DiffusersInpainter or a
    test double with the same call."""
    from PIL import Image
    H, W = image.shape[:2]
    wb = work_box(regions, image.shape[:2])
    # SDXL sees RGB: transparent pixels become white (the stand-in's background).
    rgb = image.copy()
    rgb[rgb[:, :, 3] == 0, :3] = 255
    crop = alive.crop(rgb, wb)
    crop[crop[:, :, 3] == 0, :3] = 255
    crop_img = Image.fromarray(crop[:, :, :3]).resize((work_size, work_size), Image.LANCZOS)
    reference = Image.fromarray(alive.crop(rgb, regions.face.pad(regions.face.w // 6))[:, :, :3])
    states_out: dict[str, dict[str, Patch | None]] = {
        l: {d: None} for l, d in alive.LAYER_DEFAULTS.items() if d is not None}
    report = {"work_box": wb.to_dict(), "regions": regions.to_dict(), "states": {}}
    total_cpu = total_wall = 0.0
    for key in states:
        layer, state = key.split(".")
        gen_mask, keep_mask = masks_for(layer, regions, (H, W), gen_margin)
        m_crop = alive.crop(np.dstack([np.zeros((H, W, 3), np.uint8),
                                       np.rint(gen_mask * 255).astype(np.uint8)]), wb)[:, :, 3]
        m_img = Image.fromarray(m_crop).resize((work_size, work_size), Image.NEAREST)
        p = prompt_for(prompt, layer, state)
        c0, w0 = time.process_time(), time.monotonic()
        out = inpaint(crop_img, m_img, p, negative, seed, reference, steps, strength, guidance)
        cpu, wall = time.process_time() - c0, time.monotonic() - w0
        total_cpu += cpu
        total_wall += wall
        back = np.array(out.convert("RGB").resize((wb.w, wb.h), Image.LANCZOS))
        edited = image.copy()
        c = wb.clamp(W, H)
        edited[c.y:c.y2, c.x:c.x2, :3] = back[c.y - wb.y:c.y2 - wb.y, c.x - wb.x:c.x2 - wb.x]
        patch = alive.make_patch(edited, keep_mask)
        states_out.setdefault(layer, {})[state] = patch
        frame = alive.composite(image, [patch])
        info = {"cpu_s": round(cpu, 1), "wall_s": round(wall, 1),
                "seam_ratio": round(alive.seam_ratio(image, frame, patch), 3),
                "changed_outside_mask": alive.pixels_changed_outside(image, frame, [patch])}
        if layer == "eyes":
            info["openness"] = [round(alive.eye_openness(image, frame, e), 3)
                                for e in (regions.eye_left, regions.eye_right)]
        report["states"][key] = info
        if preview_dir is not None:
            alive.save_png(frame, preview_dir / f"{layer}_{state}.png")
        print(f"{key}: {json.dumps(info)}", file=sys.stderr, flush=True)
    n = max(len(states), 1)
    report["cpu_s_per_state"] = round(total_cpu / n, 1)
    report["wall_s_per_state"] = round(total_wall / n, 1)
    s = alive.AliveSet(method="layers", base=image, face=regions.face, states=states_out,
                       timing={"cpu_s_per_state": report["cpu_s_per_state"],
                               "wall_s_per_state": report["wall_s_per_state"]})
    return s, report


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--image", type=Path, required=True, help="the locked portrait, RGBA")
    g = p.add_mutually_exclusive_group()
    g.add_argument("--face", type=parse_face, help="face box x,y,w,h in image px")
    g.add_argument("--cascade", type=Path, help="lbpcascade_animeface.xml (pinned sha256)")
    g.add_argument("--regions", type=Path, help="regions.json (alive.Regions.to_dict)")
    p.add_argument("--states", default=",".join(DEFAULT_STATES),
                   help="layer.state list (default: all non-default states)")
    p.add_argument("--prompt", help="the portrait's prompt (default: art/private/local.json, else "
                                    "generate.py's placeholder)")
    p.add_argument("--negative")
    p.add_argument("--seed", type=int, default=generate.DEFAULT_SEED)
    p.add_argument("--steps", type=int, default=DEFAULT_STEPS)
    p.add_argument("--strength", type=float, default=DEFAULT_STRENGTH)
    p.add_argument("--guidance", type=float, default=generate.DEFAULT_GUIDANCE)
    p.add_argument("--ip-scale", type=float, default=generate.DEFAULT_IP_SCALE)
    p.add_argument("--work-size", type=int, default=WORK_SIZE)
    p.add_argument("--gen-margin", type=float, default=GEN_MARGIN,
                   help="repainted area / kept area (radius ratio, at least 1)")
    p.add_argument("--device", default="auto")
    p.add_argument("--dtype", choices=["auto", "float32", "bfloat16", "float16"], default="auto")
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "alive" / "layers")
    p.add_argument("--targets", default=",".join(alive.TARGETS))
    p.add_argument("--quantize-watch", action="store_true")
    p.add_argument("--preview", action="store_true", help="save each full composite to <out>/preview/")
    p.add_argument("--dry-run", action="store_true")
    return p


def local_prompt() -> tuple[str | None, str | None]:
    f = generate.PRIVATE_DIR / generate.LOCAL_SETTINGS
    if not f.is_file():
        return None, None
    d = json.loads(f.read_text(encoding="utf-8"))
    return d.get("prompt"), d.get("negative")


def resolve_regions(args, image: np.ndarray) -> alive.Regions | None:
    if args.regions:
        return alive.Regions.from_dict(json.loads(args.regions.read_text(encoding="utf-8")))
    face = args.face or (alive.detect_face(image, args.cascade) if args.cascade else None)
    return alive.regions_from_face(face) if face else None


def main(argv: list[str] | None = None, inpainter_factory=None) -> int:
    args = build_parser().parse_args(argv)
    problems = alive.check_paths([args.image] + ([args.regions] if args.regions else []), [args.out])
    states = [s for s in args.states.split(",") if s]
    for key in states:
        layer, _, state = key.partition(".")
        if state not in STATE_TAGS.get(layer, {}):
            problems.append(f"unknown state {key!r}; known: {', '.join(DEFAULT_STATES)}")
    targets = {}
    for t in args.targets.split(","):
        if t not in alive.ALL_TARGETS:
            problems.append(f"unknown target {t!r}")
        else:
            targets[t] = alive.ALL_TARGETS[t]
    if not 0 < args.strength <= 1:
        problems.append("--strength must be in (0, 1]")
    if args.steps < 1:
        problems.append("--steps must be at least 1")
    if args.gen_margin < 1:
        problems.append("--gen-margin must be at least 1")
    if args.work_size < 256 or args.work_size % 8:
        problems.append("--work-size must be a multiple of 8 and at least 256")
    if not args.image.is_file():
        problems.append(f"image not found: {args.image}")
    if problems:
        for msg in problems:
            print(f"error: {msg}", file=sys.stderr)
        return 2
    image = alive.load_rgba(args.image)
    regions = resolve_regions(args, image)
    if regions is None:
        print("error: no face: pass --face, --regions or --cascade (no face was detected)", file=sys.stderr)
        return 2
    lp, ln = local_prompt()
    prompt = args.prompt or lp or generate.DEFAULT_PROMPT
    negative = args.negative or ln or generate.DEFAULT_NEGATIVE
    plan = {"image": str(args.image), "regions": regions.to_dict(), "states": states,
            "seed": args.seed, "steps": args.steps, "strength": args.strength, "targets": list(targets),
            "prompt_source": "--prompt" if args.prompt else ("local.json" if lp else "placeholder"),
            "out": str(args.out)}
    if args.dry_run:
        print(json.dumps(plan, indent=2))
        return 0
    inpaint = (inpainter_factory or (lambda a: DiffusersInpainter(a.device, a.dtype, a.ip_scale)))(args)
    s, report = build(image, regions, inpaint, states, prompt, negative, args.seed, args.steps,
                      args.strength, args.guidance, args.work_size,
                      preview_dir=args.out / "preview" if args.preview else None, gen_margin=args.gen_margin)
    manifests = alive.export(s, args.out, targets, args.quantize_watch)
    report["bytes"] = {t: m["bytes_total"] for t, m in manifests.items()}
    plan.pop("regions")
    report["plan"] = plan
    (args.out / "timing.json").write_text(json.dumps(s.timing, indent=2) + "\n", encoding="utf-8")
    (args.out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in report.items() if k != "regions"}, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
