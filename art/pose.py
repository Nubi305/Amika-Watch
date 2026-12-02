#!/usr/bin/env python3
"""B: make Amika move from one portrait with Talking Head Anime 3 (decision D-016).

Talking Head Anime 3 (Pramook Khungurn), the `tha3` PyPI package (MIT); model weights
CC BY 4.0 from the Hugging Face mirrors ksuriuri/ and zalgo3/talking-head-anime-3-models
(identical sha256 in both, pinned below and verified before load; loaded with
torch.load(weights_only=True)).

The portrait (RGBA, any size) is scaled and padded to THA's 512 px framing (face box
about 92 px tall centred at (256, 152), as THA's own sample images are framed),
then posed: blink, the five vowels, emotions, head sway and breathing. Output: one
sprite folder per Watch size plus the iPhone (1024 px), each with a manifest
(schema amika.sprites/1). Face-only frames are stored as patches over the base;
moving frames as whole images.

    python art/pose.py --portrait art/private/portrait.png --out art/out/pose
    python art/pose.py --portrait ... --dry-run    # resolve settings, load nothing

The portrait and outputs stay in git-ignored folders or outside the repository (D-009).
"""
from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402

THA_MIRRORS = {  # repo -> commit, read from the HF API 2026-12-02
    "ksuriuri/talking-head-anime-3-models": "a538612b602a019e8c59c8d08e89727a3c34525b",
    "zalgo3/talking-head-anime-3-models": "9b4698394d7f622c8d522fefc3220aaf28a1308e",
}
THA_SHA256 = {  # identical across both mirrors (checked 2026-12-02)
    "separable_float/editor.pt": "ecbc46808aeed3088a215d3884d0b162d76337211d73a9bb21cdd92fc45fc50b",
    "separable_float/eyebrow_decomposer.pt": "1fbf5015083876653d64885481cc7b7145df0321101648b2692696042f97b799",
    "separable_float/eyebrow_morphing_combiner.pt": "de9cacc5d47e65e9c5b4b6317c0e86a31a27a5d01378edff3010a10f6deab106",
    "separable_float/face_morpher.pt": "e6977e73e3fcfc7614e37592f255d67d0eeba0cd86e7e700ecacffd7a4e53818",
    "separable_float/two_algo_face_body_rotator.pt": "79d2609cdac8fc61335c3f3045dc20094324bd5854d6427b21d4c388928282cf",
    "separable_half/editor.pt": "a3b00f325d241df80c1177684b304d76f716f816d43dc3a038bb7eaf6bba6d05",
    "separable_half/eyebrow_decomposer.pt": "b2842fbaa865a76f2c573c11eae5043b6e3401997b4ff8f7bfd14aae51aa0e10",
    "separable_half/eyebrow_morphing_combiner.pt": "5a3b34d36bfb67c71e08561ef9969c2222cfc262023db10ff28f8bb690f8736b",
    "separable_half/face_morpher.pt": "c3e5824c5234ba3048fcc8426e6d1b54e27dd47ac8ff3d3e94268feb369caaaf",
    "separable_half/two_algo_face_body_rotator.pt": "cfffc72c4509c9b9d39858049cf756b5697dec227855f3385bae0542f81725e9",
    "standard_float/editor.pt": "11953fe7767b6ff98e028e16d025239275bb046e440b9c9c8f59096f9f9c781e",
    "standard_float/eyebrow_decomposer.pt": "0648f8f649212b0ebba62630d289112395862d486d927d28a1dda12583e42178",
    "standard_float/eyebrow_morphing_combiner.pt": "07211acbba94eec777b894abfef6fe14504a9066dfd97fe828f1889f6031201a",
    "standard_float/face_morpher.pt": "64487e894d6a6d7fdac8c9103ab8dcb7313ea0cb19d58116863a6b696ed2faaa",
    "standard_float/two_algo_face_body_rotator.pt": "6f5bf9d7430f89641a5971d055fc24bd4306f40c17fe2a0deaed52138a9cb08b",
    "standard_half/editor.pt": "3ef0733f62bb8107d25e32d775d0f36abe72ad960b56d1d686ededd62eb8bb31",
    "standard_half/eyebrow_decomposer.pt": "56176ef6126c9ecbf2f33a9078a7975044672ce5df7cf62f48b95b6672056080",
    "standard_half/eyebrow_morphing_combiner.pt": "ccbbb532f581df140a98f57387503dfc60cfe60fac5c78318259fcd55fbe1652",
    "standard_half/face_morpher.pt": "7d4ee28ca05645c2a8ea923f34621bb4778f633a5d5fa5a33c18440a55fac1cc",
    "standard_half/two_algo_face_body_rotator.pt": "f20df3d6a5431011454fa8484b02d5e7ce89692fef4ed0b5b68615f837ed4f98",
}
THA_NETWORKS = ["eyebrow_decomposer", "eyebrow_morphing_combiner", "face_morpher",
                "two_algo_face_body_rotator", "editor"]
THA_MODELS = ["separable_float", "standard_float", "separable_half", "standard_half"]

# THA framing, measured with the face detector on tha3's sample images
# (lambda_00, lambda_01, crypko_00, crypko_03): face box ~ (210, 106)-(302, 198).
THA_SIZE = 512
THA_FACE_CENTRE = (256.0, 152.0)
THA_FACE_SIZE = 92.0


# ---------------------------------------------------------------- weights

def weight_path(model: str, network: str) -> Path:  # downloads; needs network
    from huggingface_hub import hf_hub_download
    name = f"{model}/{network}.pt"
    errors = []
    for repo, rev in THA_MIRRORS.items():
        try:
            p = Path(hf_hub_download(repo, name, revision=rev))
        except Exception as e:  # mirror down: try the next one
            errors.append(f"{repo}: {e}")
            continue
        alive.verify_sha256(p, THA_SHA256[name])
        return p
    raise RuntimeError(f"could not fetch {name}: {errors}")


def safe_torch_load(path, sha256: str | None = None):
    """torch.load with weights_only=True, after checking the pinned sha256."""
    import torch
    path = Path(path)
    if sha256 is None:
        key = f"{path.parent.name}/{path.name}"
        sha256 = THA_SHA256.get(key)
        if sha256 is None:
            raise ValueError(f"no pinned sha256 for {path}")
    alive.verify_sha256(path, sha256)
    return torch.load(path, map_location="cpu", weights_only=True)


def load_poser(model: str, device: str):
    """THA3 poser with every weight file hash-checked and loaded weights_only."""
    import importlib

    import torch
    mode = importlib.import_module(f"tha3.poser.modes.{model}")
    files = {n: str(weight_path(model, n)) for n in THA_NETWORKS}
    mode.torch_load = safe_torch_load  # the module's loaders call torch_load(file_name)
    poser = mode.create_poser(torch.device(device), module_file_names=files)
    poser.get_modules()  # load now, so a bad file fails here
    return poser


# ---------------------------------------------------------------- framing

def tha_transform(face: alive.Face) -> tuple[float, float, float]:
    """(scale, dx, dy) mapping portrait pixels into THA's 512 px frame."""
    size = (face.bbox.w + face.bbox.h) / 2
    s = THA_FACE_SIZE / size
    cx = (face.bbox.x0 + face.bbox.x1) / 2
    cy = (face.bbox.y0 + face.bbox.y1) / 2
    return s, THA_FACE_CENTRE[0] - cx * s, THA_FACE_CENTRE[1] - cy * s


def frame_for_tha(portrait: Image.Image, face: alive.Face) -> tuple[Image.Image, alive.Face]:
    """Scale and pad the portrait so the head sits where THA expects it."""
    s, dx, dy = tha_transform(face)
    w, h = portrait.size
    scaled = portrait.convert("RGBA").resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
    out = Image.new("RGBA", (THA_SIZE, THA_SIZE), (0, 0, 0, 0))
    out.paste(scaled, (round(dx), round(dy)), scaled)  # onto transparency; clips at the edges
    moved = alive.Face(face.bbox.scaled(s, dx, dy), face.points * s + np.array([dx, dy], dtype=np.float32))
    return out, moved


def to_tensor(image: Image.Image):
    """PIL RGBA -> THA input: 1x4x512x512, linear RGB, in [-1, 1], transparent -> 0."""
    import torch
    a = np.asarray(image.convert("RGBA"), dtype=np.float32) / 255.0
    rgb = a[..., :3]
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    a = np.concatenate([lin, a[..., 3:]], axis=2)
    a[a[..., 3] <= 0] = 0
    return torch.from_numpy(a.transpose(2, 0, 1) * 2 - 1).unsqueeze(0)


def from_tensor(t) -> Image.Image:
    a = ((t.detach().float().cpu().numpy().transpose(1, 2, 0) + 1) / 2).clip(0, 1)
    rgb = a[..., :3]
    srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * rgb ** (1 / 2.4) - 0.055)
    out = np.concatenate([srgb, a[..., 3:]], axis=2)
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- poses

PARAM_NAMES: list[str] = []


def param_names() -> list[str]:
    """THA3's 45 pose parameter names, in order (from tha3's own table)."""
    if not PARAM_NAMES:
        try:
            from tha3.poser.modes.pose_parameters import get_pose_parameters
            pp = get_pose_parameters()
            PARAM_NAMES.extend(pp.get_parameter_name(i) for i in range(pp.get_parameter_count()))
        except ImportError:  # tha3 not installed: the same table, for tests
            two = ["eyebrow_troubled", "eyebrow_angry", "eyebrow_lowered", "eyebrow_raised",
                   "eyebrow_happy", "eyebrow_serious", "eye_wink", "eye_happy_wink", "eye_surprised",
                   "eye_relaxed", "eye_unimpressed", "eye_raised_lower_eyelid", "iris_small"]
            for g in two:
                PARAM_NAMES.extend([f"{g}_left", f"{g}_right"])
            PARAM_NAMES.extend(["mouth_aaa", "mouth_iii", "mouth_uuu", "mouth_eee", "mouth_ooo",
                            "mouth_delta", "mouth_lowered_corner_left", "mouth_lowered_corner_right",
                            "mouth_raised_corner_left", "mouth_raised_corner_right", "mouth_smirk",
                            "iris_rotation_x", "iris_rotation_y", "head_x", "head_y", "neck_z",
                            "body_y", "body_z", "breathing"])
    return PARAM_NAMES


def pose_vector(**kw: float) -> list[float]:
    """45 values; keyword names without _left/_right set both sides."""
    names = param_names()
    v = [0.0] * len(names)
    for k, val in kw.items():
        hits = [i for i, n in enumerate(names) if n == k or n in (f"{k}_left", f"{k}_right")]
        if not hits:
            raise KeyError(f"unknown THA pose parameter {k}")
        for i in hits:
            v[i] = float(val)
    return v


EMOTIONS = {
    "happy": dict(eye_happy_wink=1.0, eyebrow_happy=0.8, mouth_raised_corner=1.0, mouth_aaa=0.25),
    "sad": dict(eyebrow_troubled=1.0, eye_relaxed=0.4, mouth_lowered_corner=1.0),
    "surprised": dict(eye_surprised=1.0, eyebrow_raised=1.0, mouth_ooo=0.6, iris_small=0.4),
    "thinking": dict(iris_rotation_x=-0.7, iris_rotation_y=0.4, eyebrow_lowered=0.3,
                     mouth_lowered_corner=0.3),
    "alert": dict(eye_surprised=0.6, eyebrow_raised=0.8, mouth_aaa=0.3),
    "listening": dict(eye_surprised=0.25, eyebrow_raised=0.4, mouth_raised_corner=0.5),
}
VOWELS = {"a": "mouth_aaa", "i": "mouth_iii", "u": "mouth_uuu", "e": "mouth_eee", "o": "mouth_ooo"}


def sequences() -> dict[str, dict]:
    """name -> {fps, loop, moves (whole picture moves?), poses: [kw dicts]}."""
    seq = {
        "rest": {"fps": 1, "loop": False, "moves": False, "poses": [{}]},
        "blink": {"fps": 24, "loop": False, "moves": False,
                  "poses": [dict(eye_wink=w) for w in (0.5, 1.0, 1.0, 0.5)]},
    }
    for v, p in VOWELS.items():
        seq[f"talk_{v}"] = {"fps": 12, "loop": False, "moves": False,
                            "poses": [{p: 0.5}, {p: 1.0}]}
    for name, kw in EMOTIONS.items():
        moves = any(k.startswith(("head", "neck", "body")) for k in kw)
        seq[name] = {"fps": 12, "loop": False, "moves": moves,
                     "poses": [{k: v * t for k, v in kw.items()} for t in (0.5, 1.0)]}
    n = 8
    seq["breathe"] = {"fps": 4, "loop": True, "moves": True,
                      "poses": [dict(breathing=(1 - math.cos(2 * math.pi * i / n)) / 2) for i in range(n)]}
    seq["sway"] = {"fps": 4, "loop": True, "moves": True,
                   "poses": [dict(neck_z=0.10 * math.sin(2 * math.pi * i / n),
                                  head_y=0.12 * math.sin(2 * math.pi * i / n),
                                  body_y=0.05 * math.sin(2 * math.pi * i / n)) for i in range(n)]}
    return seq


# Motion the runtime draws itself with transforms (spec 19.1: breathing 1.0 -> 1.03 over
# 2 s). The Watch uses these instead of whole-picture frames, to stay inside 200 KB.
RUNTIME_MOTION = {"breathe": {"scale": [1.0, 1.03], "period_s": 2.0},
                  "sway": {"rotate_deg": [-1.5, 1.5], "period_s": 4.0}}

# Runtime states (spec 4.5 enum) -> clips.
STATES = {
    "idle": {"clip": "breathe", "blink": True},
    "listening": {"clip": "listening", "blink": True},
    "thinking": {"clip": "thinking", "blink": True},
    "talking": {"clip": "rest", "visemes": True, "blink": True},
    "happy": {"clip": "happy", "blink": False},
    "sad": {"clip": "sad", "blink": True},
    "alert": {"clip": "alert", "blink": False},
}


# ---------------------------------------------------------------- output

def build_args(argv=None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description="THA3 sprite generator (B)")
    p.add_argument("--portrait", type=Path, required=True, help="RGBA portrait, any size (private)")
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "pose")
    p.add_argument("--model", choices=THA_MODELS, default="separable_float")
    p.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    p.add_argument("--targets", default=",".join(alive.TARGETS),
                   help="comma list from: " + ",".join(alive.TARGETS))
    p.add_argument("--watch-colors", type=int, default=128,
                   help="palette size for Watch PNGs (0 = full colour)")
    p.add_argument("--face-json", type=Path, help="use these landmarks instead of the detector")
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
    bad = [t for t in args.targets.split(",") if t not in alive.TARGETS]
    if bad:
        problems.append(f"unknown targets {bad}")
    if args.model.endswith("half") and args.device == "cpu":
        problems.append("half-precision THA models need --device cuda")
    return problems


def render_all(poser, image_t, device: str) -> dict[str, list[Image.Image]]:
    import torch
    out = {}
    dtype = poser.get_dtype()
    img = image_t.to(device=device, dtype=dtype)
    with torch.no_grad():
        for name, s in sequences().items():
            frames = []
            for kw in s["poses"]:
                pose = torch.tensor([pose_vector(**kw)], device=device, dtype=dtype)
                frames.append(from_tensor(poser.pose(img, pose)[0]))
            out[name] = frames
    return out


def face_patch(base: Image.Image, frame: Image.Image, region: alive.Box, tol: int = 2):
    """(patch, x, y) holding the frame where it differs from the base inside `region`,
    or None when nothing there differs by more than `tol`. Pixels outside the region
    are taken from the base (frozen), which is what makes face frames cheap."""
    b = np.asarray(base.convert("RGBA"), dtype=np.int16)
    f = np.asarray(frame.convert("RGBA"), dtype=np.int16)
    r = region.clip(base.width, base.height)
    diff = np.abs(f - b).max(axis=2)[r.y0:r.y1, r.x0:r.x1] > tol
    if not diff.any():
        return None
    ys, xs = np.nonzero(diff)
    x0, y0, x1, y1 = r.x0 + xs.min(), r.y0 + ys.min(), r.x0 + xs.max() + 1, r.y0 + ys.max() + 1
    return frame.crop((x0, y0, x1, y1)), int(x0), int(y0)


def write_target(target: str, side: int, frames: dict[str, list[Image.Image]], crop: alive.Box,
                 face_region: alive.Box, folder: Path, colors: int | None,
                 whole_frames: bool = True) -> dict:
    """One target's sprite folder. whole_frames=False (the Watch) leaves out the clips
    that move the whole picture; the runtime does breathe/sway with RUNTIME_MOTION."""
    folder.mkdir(parents=True, exist_ok=True)
    scale = side / crop.w

    def fit(im):
        return alive.crop_padded(im, crop).resize((side, side), Image.LANCZOS)

    region = alive.Box(face_region.x0 - crop.x0, face_region.y0 - crop.y0,
                       face_region.x1 - crop.x0, face_region.y1 - crop.y0).scaled(scale)
    base = fit(frames["rest"][0])
    alive.save_png(base, folder / "base.png", colors)
    man_frames, clips = {"rest": {"patches": []}}, {}
    for name, s in sequences().items():
        if s["moves"] and not whole_frames:
            continue
        ids = []
        for i, im in enumerate(frames[name]):
            fid = "rest" if name == "rest" else f"{name}_{i}"
            ids.append(fid)
            if fid == "rest":
                continue
            small = fit(im)
            if s["moves"]:
                alive.save_png(small, folder / f"{fid}.png", colors)
                man_frames[fid] = {"image": f"{fid}.png"}
            else:
                p = face_patch(base, small, region)
                if p is None:
                    man_frames[fid] = {"patches": []}
                else:
                    alive.save_png(p[0], folder / f"{fid}.png", colors)
                    man_frames[fid] = {"patches": [{"file": f"{fid}.png", "x": p[1], "y": p[2]}]}
        clips[name] = {"fps": s["fps"], "loop": s["loop"], "frames": ids}
    states = {k: dict(v) for k, v in STATES.items()}
    for v in states.values():
        if v["clip"] not in clips:
            v["clip"] = "rest"
    if "breathe" not in clips:
        states["idle"]["motion"] = "breathe"
    manifest = {
        "schema": alive.SCHEMA, "generator": "pose", "target": target, "size": [side, side],
        "base": "base.png", "layers": {}, "frames": man_frames, "clips": clips,
        "visemes": {**{v: f"talk_{v}" for v in VOWELS}, "rest": "rest"},
        "blink": "blink", "states": states, "motion": RUNTIME_MOTION,
        "credits": "Talking Head Anime 3 by Pramook Khungurn (MIT code, CC BY 4.0 weights)",
    }
    alive.write_manifest(folder, manifest)
    return manifest


def run(args) -> dict:
    import torch
    device = args.device
    if device == "auto":
        device = "cuda" if torch.cuda.is_available() else "cpu"
    portrait = alive.load_rgba(args.portrait)
    with alive.Timer() as t_detect:
        face = (alive.Face.from_json(json.loads(args.face_json.read_text())) if args.face_json
                else alive.detect_face(portrait, device="cpu"))
    framed, face512 = frame_for_tha(portrait, face)
    with alive.Timer() as t_load:
        poser = load_poser(args.model, device)
    with alive.Timer() as t_render:
        frames = render_all(poser, to_tensor(framed), device)
    n_frames = sum(len(v) for v in frames.values())
    crop = alive.sprite_box(face512, framed.size)
    fr = face512.bbox
    pad = 0.12 * fr.h  # the face box plus a little, for brows and chin
    face_region = alive.Box(int(fr.x0 - pad), int(fr.y0 - pad), int(fr.x1 + pad), int(fr.y1 + pad))
    report = {"device": device, "model": args.model, "frames": n_frames,
              "detect_s": round(t_detect.wall, 2), "load_s": round(t_load.wall, 2),
              "render_wall_s": round(t_render.wall, 2), "render_cpu_s": round(t_render.cpu, 2),
              "targets": {}}
    for target in args.targets.split(","):
        side = alive.TARGETS[target]
        colors = args.watch_colors if target.startswith("watch") and args.watch_colors else None
        m = write_target(target, side, frames, crop, face_region, args.out / target, colors,
                         whole_frames=not target.startswith("watch"))
        report["targets"][target] = {"bytes": m["bytes_total"],
                                     "problems": alive.validate_manifest(args.out / target, m)}
    # the raw 512 px frames, for the comparison (drift, sharpness)
    raw = args.out / "raw"
    for name, ims in frames.items():
        for i, im in enumerate(ims):
            alive.save_png(im, raw / f"{name}_{i}.png")
    (args.out / "face.json").write_text(json.dumps(face512.to_json()))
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
        print(json.dumps({"portrait": str(args.portrait), "out": str(args.out), "model": args.model,
                          "targets": {t: alive.TARGETS[t] for t in args.targets.split(",")},
                          "sequences": {k: len(v["poses"]) for k, v in sequences().items()}}, indent=1))
        return 0
    print(json.dumps(run(args), indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
