#!/usr/bin/env python3
"""Cut a full-body picture of her into the body rig's parts (art/MANIFEST.md "Body").

Decision D-2701: her real likeness comes from the private art pack (D-009), and the
rig moves it. This takes one standing, front-facing, background-free picture and
her joints on it (placed by hand or by a pose model, in a JSON file), and writes one
PNG per part plus the manifest's `body` section:

    python art/bodyrig.py --image art/private/body.png --joints art/private/body_joints.json \
        --out art/private/body_parts [--manifest art/private/phone/manifest.json]

Every opaque pixel goes to the part of the nearest bone (head, torso, arms, hands,
legs), with the skirt between the waist and its hem and her twin tails beside her
head (when given as boxes); each part is cut a little wider than its share
(`--overlap`, round), so no gap opens at a joint as it turns. Parts are listed
bottom first: tails, legs, skirt, torso, arms, hands, head.

Privacy (D-009): inputs and outputs stay in art/private/, art/out/ or outside the
repository (alive.check_paths). The tests run on drawn shapes only.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402

REQUIRED_JOINTS = ["neck", "waist", "shoulder_left", "elbow_left", "wrist_left", "shoulder_right", "elbow_right",
                   "wrist_right", "hip_left", "knee_left", "ankle_left", "hip_right", "knee_right", "ankle_right"]

# Bottom first. Each bone: (root joint, end joint) or a rule below.
ORDER = ["tail_left", "tail_right", "thigh_left", "shin_left", "thigh_right", "shin_right", "skirt", "torso",
         "upper_arm_left", "forearm_left", "upper_arm_right", "forearm_right", "hand_left", "hand_right", "head"]
SEGMENTS = {
    "torso": ("waist", "neck"),
    "upper_arm_left": ("shoulder_left", "elbow_left"), "forearm_left": ("elbow_left", "wrist_left"),
    "upper_arm_right": ("shoulder_right", "elbow_right"), "forearm_right": ("elbow_right", "wrist_right"),
    "thigh_left": ("hip_left", "knee_left"), "shin_left": ("knee_left", "ankle_left"),
    "thigh_right": ("hip_right", "knee_right"), "shin_right": ("knee_right", "ankle_right"),
}


def check_joints(joints: dict) -> list[str]:
    return [f"missing joint {name}" for name in REQUIRED_JOINTS if name not in joints]


def _segment_distance(xs: np.ndarray, ys: np.ndarray, a, b) -> np.ndarray:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length2 = max(1e-9, dx * dx + dy * dy)
    t = np.clip(((xs - ax) * dx + (ys - ay) * dy) / length2, 0, 1)
    return np.hypot(xs - (ax + t * dx), ys - (ay + t * dy))


def _point(joints: dict, name: str) -> tuple[float, float]:
    p = joints[name]
    return float(p["x"]), float(p["y"])


def assign(alpha: np.ndarray, joints: dict, tails: dict[str, alive.Box] | None = None,
           skirt_hem: float | None = None) -> dict[str, np.ndarray]:
    """Which part each opaque pixel belongs to: {bone: bool mask}. Every opaque pixel is in exactly one."""
    h, w = alpha.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float64)
    opaque = alpha > 8
    neck = _point(joints, "neck")
    waist = _point(joints, "waist")
    shoulder_span = abs(_point(joints, "shoulder_right")[0] - _point(joints, "shoulder_left")[0])
    # The head is a bone from the neck up, about as long as the shoulders are wide.
    head_top = (neck[0], neck[1] - 1.1 * shoulder_span)
    segments = dict(SEGMENTS)
    names = list(segments) + ["head", "hand_left", "hand_right"]
    distances = [_segment_distance(xs, ys, _point(joints, a), _point(joints, b)) for a, b in segments.values()]
    distances.append(_segment_distance(xs, ys, neck, head_top))
    for side in ("left", "right"):
        # The hand: from the wrist on along the forearm, a third of its length.
        e, wr = np.array(_point(joints, f"elbow_{side}")), np.array(_point(joints, f"wrist_{side}"))
        tip = wr + (wr - e) * 0.45
        distances.append(_segment_distance(xs, ys, wr, tip) * 0.9)
    stack = np.stack(distances)
    # Above the neck it is head (or hair), whatever is nearest; the shoulders' line stays torso.
    nearest = np.argmin(stack, axis=0)
    labels = np.array(names)[nearest]
    labels = np.where((ys < neck[1]) & np.isin(labels, ["torso"]), "head", labels)
    # The skirt: below the waist down to its hem, whatever the legs' bones say.
    knee_y = min(_point(joints, "knee_left")[1], _point(joints, "knee_right")[1])
    hem = skirt_hem if skirt_hem is not None else waist[1] + 0.55 * (knee_y - waist[1])
    hips = [_point(joints, "hip_left"), _point(joints, "hip_right")]
    in_skirt = (ys > waist[1]) & (ys <= hem) & np.isin(labels, ["thigh_left", "thigh_right", "torso"])
    labels = np.where(in_skirt, "skirt", labels)
    # The torso does not reach below the waist (it would hang over the skirt).
    labels = np.where((labels == "torso") & (ys > waist[1]), "skirt" if hem > waist[1] else
                      ("thigh_left" if hips[0][0] < hips[1][0] else "thigh_right"), labels)
    for bone, box in (tails or {}).items():
        inside = (xs >= box.x) & (xs < box.x2) & (ys >= box.y) & (ys < box.y + box.h)
        labels = np.where(inside & np.isin(labels, ["head", "torso", "upper_arm_left", "upper_arm_right"]), bone, labels)
    return {bone: opaque & (labels == bone) for bone in ORDER if np.any(opaque & (labels == bone))}


def _dilate(mask: np.ndarray, r: int) -> np.ndarray:
    """A round dilation by r pixels (a disc), with numpy only."""
    if r <= 0:
        return mask
    out = mask.copy()
    h, w = mask.shape
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy > r * r:
                continue
            src = mask[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
            out[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)] |= src
    return out


def cut(image: np.ndarray, masks: dict[str, np.ndarray], overlap: int = 6) -> list[dict]:
    """Each part: its pixels and a little past them (round), cropped to its box. Bottom first."""
    opaque = image[..., 3] > 8
    parts = []
    for bone in ORDER:
        if bone not in masks:
            continue
        grown = _dilate(masks[bone], overlap) & opaque
        ys, xs = np.nonzero(grown)
        x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
        piece = image[y0:y1, x0:x1].copy()
        piece[..., 3] = np.where(grown[y0:y1, x0:x1], piece[..., 3], 0)
        parts.append({"name": bone, "bone": bone, "x": x0, "y": y0, "width": x1 - x0, "height": y1 - y0,
                      "pixels": piece})
    return parts


def body_section(joints: dict, parts: list[dict], prefix: str = "body_") -> dict:
    return {
        "joints": {k: {"x": float(v["x"]), "y": float(v["y"])} for k, v in joints.items()},
        "parts": [{"name": p["name"], "file": f"{prefix}{p['name']}.png", "x": p["x"], "y": p["y"],
                   "width": p["width"], "height": p["height"], "bone": p["bone"]} for p in parts],
    }


def parse_box(text: str) -> alive.Box:
    x, y, w, h = (int(v) for v in text.split(","))
    return alive.Box(x, y, w, h)


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--image", type=Path, required=True, help="standing, front-facing, RGBA (background removed)")
    p.add_argument("--joints", type=Path, required=True, help='JSON: {"neck": {"x": .., "y": ..}, ...}, canvas px')
    p.add_argument("--out", type=Path, required=True, help="folder for the part PNGs and body.json")
    p.add_argument("--manifest", type=Path, help="a manifest to add the body section to (written in place)")
    p.add_argument("--tail-left", type=parse_box, help="x,y,w,h of her screen-left twin tail")
    p.add_argument("--tail-right", type=parse_box, help="x,y,w,h of her screen-right twin tail")
    p.add_argument("--skirt-hem", type=float, help="the skirt's hem, canvas y (default: part way to the knees)")
    p.add_argument("--overlap", type=int, default=6)
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    outputs = [args.out] + ([args.manifest] if args.manifest else [])
    problems = alive.check_paths([args.image, args.joints], outputs)
    joints = json.loads(args.joints.read_text()) if not problems else {}
    problems += check_joints(joints) if not problems else []
    if problems:
        for line in problems:
            print(f"bodyrig: {line}", file=sys.stderr)
        return 2
    image = alive.load_rgba(args.image)
    tails = {k: v for k, v in (("tail_left", args.tail_left), ("tail_right", args.tail_right)) if v}
    parts = cut(image, assign(image[..., 3], joints, tails, args.skirt_hem), args.overlap)
    args.out.mkdir(parents=True, exist_ok=True)
    section = body_section(joints, parts)
    for part, entry in zip(parts, section["parts"]):
        alive.save_png(part["pixels"], args.out / entry["file"])
    (args.out / "body.json").write_text(json.dumps(section, indent=2))
    if args.manifest:
        manifest = json.loads(args.manifest.read_text())
        manifest["body"] = section
        args.manifest.write_text(json.dumps(manifest, indent=2))
    print(f"bodyrig: {len(parts)} parts in {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
