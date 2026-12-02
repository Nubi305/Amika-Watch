#!/usr/bin/env python3
"""Alive Amika with a posing model: Talking Head Anime 3 (THA3) redraws the
locked portrait with her eyes, mouth, brows, head and breathing moved.

Code: the `tha3` PyPI package (MIT, a packaging of pkhungurn/talking-head-anime-3-demo).
Weights: CC BY 4.0 (Pramook Khungurn), from the Hugging Face mirrors in THA_MIRRORS.
Both mirrors hold the same 20 files (sha256 compared 2026-12-02); every file is
checked against WEIGHT_SHA256 before it is loaded, and loaded with
torch.load(weights_only=True), so a file can hold tensors only, never code.

Out: the same format as art/layers.py (art/MANIFEST.md): THA's neutral render is
the base; each eye/mouth/brow state is a feathered patch cut where it differs from
the base; the head sway and breathing are sequences of patches.

    python art/pose.py --image art/out/standin_rgba.png --cascade art/private/lbpcascade_animeface.xml
    python art/pose.py --image ... --face 300,280,260,260 --dry-run

Privacy (D-009): inputs and outputs stay in art/private/, art/out/ or outside the repo.
"""
from __future__ import annotations

import argparse
import dataclasses
import importlib
import json
import math
import sys
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
from alive import Box, Patch  # noqa: E402

# Hugging Face mirrors of the THA3 weights, revisions pinned (read 2026-12-02).
THA_MIRRORS = {
    "ksuriuri/talking-head-anime-3-models": "a538612b602a019e8c59c8d08e89727a3c34525b",
    "zalgo3/talking-head-anime-3-models": "9b4698394d7f622c8d522fefc3220aaf28a1308e",
}
MODULES = ("eyebrow_decomposer", "eyebrow_morphing_combiner", "face_morpher",
           "two_algo_face_body_rotator", "editor")
VARIANTS = ("standard_float", "separable_float", "standard_half", "separable_half")
# sha256 of every weight file; identical on both mirrors (compared 2026-12-02).
WEIGHT_SHA256 = {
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
CREDIT = ("Talking Head Anime 3 by Pramook Khungurn: code MIT, model weights CC BY 4.0 "
          "(https://github.com/pkhungurn/talking-head-anime-3-demo)")
DEFAULT_WEIGHTS_DIR = alive.PRIVATE_DIR / "tha3"

# THA3's 45 pose parameters, in its order (tha3/poser/modes/pose_parameters.py).
PARAMETERS = (
    "eyebrow_troubled_left", "eyebrow_troubled_right", "eyebrow_angry_left", "eyebrow_angry_right",
    "eyebrow_lowered_left", "eyebrow_lowered_right", "eyebrow_raised_left", "eyebrow_raised_right",
    "eyebrow_happy_left", "eyebrow_happy_right", "eyebrow_serious_left", "eyebrow_serious_right",
    "eye_wink_left", "eye_wink_right", "eye_happy_wink_left", "eye_happy_wink_right",
    "eye_surprised_left", "eye_surprised_right", "eye_relaxed_left", "eye_relaxed_right",
    "eye_unimpressed_left", "eye_unimpressed_right", "eye_raised_lower_eyelid_left",
    "eye_raised_lower_eyelid_right", "iris_small_left", "iris_small_right", "mouth_aaa", "mouth_iii",
    "mouth_uuu", "mouth_eee", "mouth_ooo", "mouth_delta", "mouth_lowered_corner_left",
    "mouth_lowered_corner_right", "mouth_raised_corner_left", "mouth_raised_corner_right", "mouth_smirk",
    "iris_rotation_x", "iris_rotation_y", "head_x", "head_y", "neck_z", "body_y", "body_z", "breathing",
)

# Layer states as THA3 poses. A name without _left/_right sets both sides.
POSES = {
    "eyes": {
        "open": {},
        "half": {"eye_wink": 0.55},
        "closed": {"eye_wink": 1.0},
        "happy_closed": {"eye_happy_wink": 1.0},
        "surprised": {"eye_surprised": 1.0, "iris_small": 0.3},
        "look_up": {"iris_rotation_x": 0.8},  # + is up (checked on the stand-in)
    },
    "mouth": {
        "closed": {},
        "a": {"mouth_aaa": 1.0}, "i": {"mouth_iii": 1.0}, "u": {"mouth_uuu": 1.0},
        "e": {"mouth_eee": 1.0}, "o": {"mouth_ooo": 1.0},
        "smile": {"mouth_raised_corner": 1.0}, "frown": {"mouth_lowered_corner": 1.0},
    },
    "brows": {"raised": {"eyebrow_raised": 1.0}, "sad": {"eyebrow_troubled": 1.0}},
}
SWAY_FRAMES = 16
BREATH_FRAMES = 12
SEQUENCE_FEATHER_PX = 4   # soft edge outside a sway or breathing frame's changed box


def pose_vector(pose: dict[str, float]) -> list[float]:
    v = [0.0] * len(PARAMETERS)
    for name, value in pose.items():
        names = [name] if name in PARAMETERS else [f"{name}_left", f"{name}_right"]
        for n in names:
            if n not in PARAMETERS:
                raise KeyError(f"unknown THA3 parameter {name!r}")
            v[PARAMETERS.index(n)] = float(value)
    return v


def sway_poses(n: int = SWAY_FRAMES) -> list[dict]:
    """One slow loop of head and body sway (small: a living idle, not a dance)."""
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        out.append({"head_y": 0.18 * math.sin(t), "neck_z": 0.10 * math.sin(t + math.pi / 3),
                    "head_x": 0.06 * math.sin(2 * t), "body_y": 0.08 * math.sin(t)})
    return out


def head_pose(pose: dict) -> dict:
    """The manifest's per-frame head pose: THA's own head parameters, each in
    [-1, 1] of THA's range (yaw = head_y, pitch = head_x, roll = neck_z). Their
    angle in degrees is not measured."""
    return {"yaw": pose.get("head_y", 0.0), "pitch": pose.get("head_x", 0.0), "roll": pose.get("neck_z", 0.0)}


def breath_poses(n: int = BREATH_FRAMES) -> list[dict]:
    return [{"breathing": (1 - math.cos(2 * math.pi * i / n)) / 2} for i in range(n)]


def preview_sequences() -> dict[str, list[dict]]:
    """Sequences rendered for review only (blink, vowels, emotions)."""
    blink = [POSES["eyes"][s] for s in ("open", "half", "closed", "half", "open")]
    vowels = [POSES["mouth"][s] for s in ("closed", "a", "i", "u", "e", "o", "closed")]
    emotions = []
    for sel in alive.EMOTIONS.values():
        p = {}
        for layer, state in sel.items():
            p.update(POSES.get(layer, {}).get(state, {}))
        emotions.append(p)
    return {"blink": blink, "vowels": vowels, "emotions": emotions}


# ---------------------------------------------------------------- weights

def verify_weights(folder: Path, variant: str) -> list[str]:
    problems = []
    for m in MODULES:
        rel = f"{variant}/{m}.pt"
        f = folder / rel
        if not f.is_file():
            problems.append(f"{rel}: missing")
        elif (got := alive.sha256_file(f)) != WEIGHT_SHA256[rel]:
            problems.append(f"{rel}: sha256 {got} is not the pinned {WEIGHT_SHA256[rel]}")
    return problems


def fetch_weights(folder: Path, variant: str) -> list[str]:
    """Download a variant's 5 files from the first mirror that serves them, then verify."""
    from huggingface_hub import hf_hub_download
    for repo, rev in THA_MIRRORS.items():
        try:
            for m in MODULES:
                hf_hub_download(repo, f"{variant}/{m}.pt", revision=rev, local_dir=folder)
        except Exception as e:  # noqa: BLE001 - try the next mirror
            print(f"warning: {repo}: {e}", file=sys.stderr)
            continue
        if not verify_weights(folder, variant):
            return []
    return verify_weights(folder, variant) or ["no mirror served the weights"]


def safe_loader(torch, folder: Path, variant: str):
    """torch_load replacement for tha3: hash check, then tensors only."""
    def load(file_name):
        p = Path(file_name)
        rel = f"{variant}/{p.name}"
        if rel not in WEIGHT_SHA256 or alive.sha256_file(p) != WEIGHT_SHA256[rel]:
            raise ValueError(f"{p}: not a pinned THA3 weight file")
        return torch.load(p, map_location="cpu", weights_only=True)
    return load


class Poser:
    """THA3 wrapped: RGBA uint8 512x512 in, RGBA uint8 512x512 out."""

    def __init__(self, folder: Path, variant: str = "standard_float", device: str = "cpu"):
        import torch
        self.torch = torch
        problems = verify_weights(folder, variant)
        if problems:
            raise ValueError("; ".join(problems))
        mod = importlib.import_module(f"tha3.poser.modes.{variant}")
        mod.torch_load = safe_loader(torch, folder, variant)
        files = {m: str(folder / variant / f"{m}.pt") for m in MODULES}
        self.device = torch.device(device)
        self.poser = mod.create_poser(self.device, module_file_names=files)
        self.dtype = torch.float16 if variant.endswith("half") else torch.float32
        if self.poser.get_num_parameters() != len(PARAMETERS):
            raise ValueError("this tha3 build has a different pose parameter list")

    @staticmethod
    def to_tensor_array(rgba: np.ndarray) -> np.ndarray:
        """THA3's input: linear RGB and alpha in [-1, 1], CHW; transparent = all -1."""
        x = rgba.astype(np.float64) / 255
        rgb = x[:, :, :3]
        lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
        out = np.dstack([lin, x[:, :, 3:4]])
        out[rgba[:, :, 3] == 0] = 0
        return (out * 2 - 1).transpose(2, 0, 1).astype(np.float32)

    @staticmethod
    def from_tensor_array(chw: np.ndarray) -> np.ndarray:
        x = np.clip((chw.transpose(1, 2, 0) + 1) / 2, 0, 1)
        rgb = x[:, :, :3]
        srgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.power(rgb, 1 / 2.4) - 0.055)
        out = np.dstack([srgb, x[:, :, 3:4]])
        out = np.rint(np.clip(out, 0, 1) * 255).astype(np.uint8)
        out[out[:, :, 3] == 0] = 0
        return out

    def __call__(self, framed: np.ndarray, pose: dict) -> np.ndarray:
        t = self.torch
        img = t.from_numpy(self.to_tensor_array(framed)).to(self.device, self.dtype)
        p = t.tensor([pose_vector(pose)], device=self.device, dtype=self.dtype)
        with t.no_grad():
            out = self.poser.pose(img.unsqueeze(0), p)[0].float().cpu().numpy()
        return self.from_tensor_array(out)


# ---------------------------------------------------------------- build

def layer_mask(shape, neutral: np.ndarray, renders: list[np.ndarray], regions: alive.Regions,
               layer: str) -> np.ndarray:
    """A feathered mask over everything a layer's states change. Starts from the
    layer's regions (alive.regions_from_face on the THA frame) and grows each to
    hold the blobs the renders change within 1.8x its size; re-rendering noise
    (thin, faint) does not count (alive.significant_box)."""
    ells = []
    for e in regions.layer_ellipses(layer):
        box = e.box()
        window = alive.Ellipse(e.cx, e.cy, e.rx * 1.8, e.ry * 1.8).box()
        for r in renders:
            b = alive.significant_box(neutral, r, window)
            if b is not None:
                box = box.union(b)
        ells.append(alive.ellipse_for_box(box, margin=1.15))
    return alive.apply_keep_out(alive.ellipse_mask(shape, ells, 0.35), regions.keep_out)


def build(image: np.ndarray, face: Box, poser, layers=("eyes", "mouth", "brows"),
          sequences: bool = True, preview_dir: Path | None = None,
          keep_out: list[alive.Ellipse] | None = None) -> tuple[alive.AliveSet, dict]:
    """Frame the portrait for THA3, render every state, cut patches. Returns the
    set (in THA's 512 px frame) and a report with timings and judges. `keep_out`
    (image px circles, alive.Regions.keep_out) are never patched."""
    fr = alive.tha_framing(face)
    framed = alive.apply_framing(image, fr)
    face_t = Box.around(alive.THA_FACE_CENTER[0] - alive.THA_FACE_WIDTH / 2,
                        alive.THA_FACE_CENTER[1] - face.h * fr.scale / 2,
                        alive.THA_FACE_CENTER[0] + alive.THA_FACE_WIDTH / 2,
                        alive.THA_FACE_CENTER[1] + face.h * fr.scale / 2)
    regions_t = dataclasses.replace(alive.regions_from_face(face_t),
                                    keep_out=[e.scaled(fr.scale, fr.dx, fr.dy) for e in (keep_out or [])])
    t0 = time.process_time()
    w0 = time.monotonic()
    neutral = poser(framed, {})
    first = {"cpu_s": time.process_time() - t0, "wall_s": time.monotonic() - w0}
    report = {"framing": fr.to_dict(), "face_in_frame": face_t.to_dict(),
              "neutral_drift_outside_face": round(alive.drift_outside(framed, neutral, face_t), 2),
              "first_frame": {k: round(v, 3) for k, v in first.items()}, "states": {}}
    states: dict[str, dict[str, Patch | None]] = {}
    frames = 0
    save_cpu = save_wall = 0.0
    t0, w0 = time.process_time(), time.monotonic()
    for layer in layers:
        renders = {s: poser(framed, pose) for s, pose in POSES[layer].items() if pose}
        frames += len(renders)
        mask = layer_mask(neutral.shape[:2], neutral, list(renders.values()), regions_t, layer)
        states[layer] = {s: None for s, pose in POSES[layer].items() if not pose}
        for s, r in renders.items():
            patch = alive.make_patch(r, mask)
            states[layer][s] = patch
            info = {}
            if patch is not None:
                frame = alive.composite(neutral, [patch])
                info["seam_ratio"] = round(alive.seam_ratio(neutral, frame, patch), 3)
                info["changed_outside_mask"] = alive.pixels_changed_outside(neutral, frame, [patch])
                info["residual_outside_mask"] = round(float(np.abs(
                    r.astype(int) - neutral.astype(int))[~alive.mask_union(r.shape[:2], [patch])].mean()), 3)
            report["states"][f"{layer}.{s}"] = info
            if preview_dir is not None:     # saving previews is not part of making the set: timed apart
                t1, w1 = time.process_time(), time.monotonic()
                alive.save_png(r, preview_dir / f"{layer}_{s}.png")
                save_cpu += time.process_time() - t1
                save_wall += time.monotonic() - w1
    seqs = None
    if sequences:
        seqs = {}
        for name, poses, fps in (("sway", sway_poses(), 8), ("breathing", breath_poses(), 6)):
            fr_patches = []
            for pose in poses:
                r = poser(framed, pose)
                frames += 1
                box = alive.changed_box(neutral, r, 8)
                if box is None:
                    fr_patches.append(None)
                    continue
                # A box mask: the whole head moves, so the changed box is covered corner to corner.
                m = alive.box_mask(r.shape[:2], box, SEQUENCE_FEATHER_PX)
                fr_patches.append(alive.make_patch(r, alive.apply_keep_out(m, regions_t.keep_out)))
            # None frames stay so frame i keeps its time slot and its head pose.
            seqs[name] = {"fps": fps, "loop": True, "frames": fr_patches,
                          "head": [head_pose(pose) for pose in poses]}
            report[f"{name}_drift_outside_face_max"] = round(max(
                (alive.drift_outside(neutral, alive.composite(neutral, [p]), face_t)
                 for p in fr_patches if p is not None), default=0.0), 2)
    # The clocks stop here: the preview renders below are not part of the set, and are timed apart.
    per = (time.process_time() - t0 - save_cpu) / max(frames, 1)
    report["frames_rendered"] = frames
    report["cpu_s_per_frame"] = round(per, 3)
    report["wall_s_total"] = round(time.monotonic() - w0 - save_wall, 1)
    if preview_dir is not None:
        t1, w1, n = time.process_time(), time.monotonic(), 0
        for name, poses in preview_sequences().items():
            for i, pose in enumerate(poses):
                alive.save_png(poser(framed, pose), preview_dir / f"preview_{name}_{i:02d}.png")
                n += 1
        report["preview"] = {"frames_rendered": n, "cpu_s": round(time.process_time() - t1 + save_cpu, 1),
                             "wall_s": round(time.monotonic() - w1 + save_wall, 1)}
    # Eye closure judged on the eye mask at THA scale.
    closed = states.get("eyes", {}).get("closed")
    if closed is not None:
        frame = alive.composite(neutral, [closed])
        report["closed_openness"] = [round(alive.eye_openness(neutral, frame, e), 3)
                                     for e in (regions_t.eye_left, regions_t.eye_right)]
    s = alive.AliveSet(method="pose", base=neutral, face=face_t, states=states, sequences=seqs,
                       credits=[CREDIT], timing={"cpu_s_per_frame": report["cpu_s_per_frame"]})
    return s, report


# ---------------------------------------------------------------- CLI

def parse_face(text: str) -> Box:
    x, y, w, h = (int(v) for v in text.split(","))
    return Box(x, y, w, h)


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--image", type=Path, required=True, help="RGBA portrait (transparent background)")
    g = p.add_mutually_exclusive_group()
    g.add_argument("--face", type=parse_face, help="face box x,y,w,h in image px")
    g.add_argument("--cascade", type=Path, help="lbpcascade_animeface.xml (pinned sha256)")
    g.add_argument("--regions", type=Path, help="regions.json (alive.Regions); its face box and keep_out circles are used")
    p.add_argument("--weights", type=Path, default=DEFAULT_WEIGHTS_DIR)
    p.add_argument("--variant", choices=VARIANTS, default="standard_float")
    p.add_argument("--fetch", action="store_true", help="download the weights from the pinned mirrors")
    p.add_argument("--device", default="cpu")
    p.add_argument("--out", type=Path, default=alive.OUT_DIR / "alive" / "pose")
    p.add_argument("--targets", default=",".join(alive.TARGETS))
    p.add_argument("--quantize-watch", action="store_true")
    p.add_argument("--no-sequences", action="store_true")
    p.add_argument("--preview", action="store_true", help="also save every raw render to <out>/preview/")
    p.add_argument("--dry-run", action="store_true")
    return p


def resolve_keep_out(args) -> list[alive.Ellipse]:
    if args.regions:
        return alive.Regions.from_dict(json.loads(args.regions.read_text(encoding="utf-8"))).keep_out
    return []


def resolve_face(args, image: np.ndarray) -> Box | None:
    if args.face:
        return args.face
    if args.regions:
        return alive.Regions.from_dict(json.loads(args.regions.read_text(encoding="utf-8"))).face
    if args.cascade:
        return alive.detect_face(image, args.cascade)
    return None


def main(argv: list[str] | None = None, poser_factory=None) -> int:
    args = build_parser().parse_args(argv)
    targets = {}
    problems = alive.check_paths([args.image] + ([args.regions] if args.regions else []),
                                 [args.out, args.weights])
    for t in args.targets.split(","):
        if t not in alive.TARGETS:
            problems.append(f"unknown target {t!r}")
        else:
            targets[t] = alive.TARGETS[t]
    if not args.image.is_file():
        problems.append(f"image not found: {args.image}")
    if problems:
        for msg in problems:
            print(f"error: {msg}", file=sys.stderr)
        return 2
    image = alive.load_rgba(args.image)
    if image[:, :, 3].min() == 255:
        print("error: the image has no transparent pixels; THA3 needs the background removed "
              "(art/PIPELINE.md: BiRefNet or rembg; alive.matte_white for a white background)", file=sys.stderr)
        return 2
    face = resolve_face(args, image)
    if face is None:
        print("error: no face: pass --face, --regions or --cascade (no face was detected)", file=sys.stderr)
        return 2
    plan = {"image": str(args.image), "face": face.to_dict(), "framing": alive.tha_framing(face).to_dict(),
            "variant": args.variant, "weights": str(args.weights), "targets": list(targets),
            "out": str(args.out)}
    if args.dry_run:
        print(json.dumps(plan, indent=2))
        return 0
    if poser_factory is None:
        if args.fetch:
            problems = fetch_weights(args.weights, args.variant)
        else:
            problems = verify_weights(args.weights, args.variant)
        if problems:
            for msg in problems:
                print(f"error: {msg} (pass --fetch to download from the pinned mirrors)", file=sys.stderr)
            return 2
        poser = Poser(args.weights, args.variant, args.device)
    else:
        poser = poser_factory(args)
    s, report = build(image, face, poser, sequences=not args.no_sequences,
                      preview_dir=args.out / "preview" if args.preview else None,
                      keep_out=resolve_keep_out(args))
    manifests = alive.export(s, args.out, targets, args.quantize_watch)
    report["bytes"] = {t: m["bytes_total"] for t, m in manifests.items()}
    report["plan"] = plan
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "timing.json").write_text(json.dumps(s.timing, indent=2) + "\n", encoding="utf-8")
    (args.out / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
