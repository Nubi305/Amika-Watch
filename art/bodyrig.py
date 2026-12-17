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

It also draws a pack's body exactly as the apps do (`render`), for a private preview:

    python art/bodyrig.py render --manifest art/private/phone/manifest.json \
        --parts art/private/phone --out art/out/body_frames [--frames poses.json]

The poses come from AmikaCore (BodyRigFrames JSON: the director's frames solved into
joints, AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json by default);
each part's move is computed here the way AliveManifest.BodyRig.transform does it,
turn limits included, and the face patches ride the head part
(AliveManifest.bodyDrawList). test_bodyrig.py checks every number against Swift's.

Privacy (D-009): inputs and outputs stay in art/private/, art/out/ or outside the
repository (alive.check_paths). The tests run on drawn shapes only.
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


# ---------------------------------------------------------------- moving the parts (AmikaCore BodyRig.swift)

# The most a painted part turns from rest, degrees (AliveManifest.BodyRig; docs/ALIVE.md).
UPPER_ARM_LIMIT = 35.0
FOREARM_LIMIT = 70.0
HEAD_LIMIT = 12.0
BONES = ["fixed", "torso", "head", "tail_left", "tail_right", "skirt", "upper_arm_left", "forearm_left", "hand_left",
         "upper_arm_right", "forearm_right", "hand_right", "thigh_left", "shin_left", "thigh_right", "shin_right"]
SPANS = {
    "upper_arm_left": ("shoulder_left", "elbow_left"), "forearm_left": ("elbow_left", "wrist_left"),
    "hand_left": ("elbow_left", "wrist_left"),
    "upper_arm_right": ("shoulder_right", "elbow_right"), "forearm_right": ("elbow_right", "wrist_right"),
    "hand_right": ("elbow_right", "wrist_right"),
    "thigh_left": ("hip_left", "knee_left"), "shin_left": ("knee_left", "ankle_left"),
    "thigh_right": ("hip_right", "knee_right"), "shin_right": ("knee_right", "ankle_right"),
}
DEFAULT_FRAMES = alive.REPO_ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/body-rig-frames.json"

# An affine transform in VTransform's layout: (a, b, c, d, tx, ty); x' = a x + c y + tx, y' = b x + d y + ty.
IDENTITY = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)


def then(first, second):
    """`first`, then `second` (VTransform.then)."""
    p, q = second, first
    return (p[0] * q[0] + p[2] * q[1], p[1] * q[0] + p[3] * q[1], p[0] * q[2] + p[2] * q[3],
            p[1] * q[2] + p[3] * q[3], p[0] * q[4] + p[2] * q[5] + p[4], p[1] * q[4] + p[3] * q[5] + p[5])


def translation(x, y):
    return (1.0, 0.0, 0.0, 1.0, float(x), float(y))


def scaling(k):
    return (k, 0.0, 0.0, k, 0.0, 0.0)


def rotation(degrees, about=(0.0, 0.0)):
    """Clockwise on screen (y down), about a point."""
    r = math.radians(degrees)
    cs, sn = math.cos(r), math.sin(r)
    return then(then(translation(-about[0], -about[1]), (cs, sn, -sn, cs, 0.0, 0.0)), translation(*about))


def apply(t, p):
    return (t[0] * p[0] + t[2] * p[1] + t[4], t[1] * p[0] + t[3] * p[1] + t[5])


def inverted(t):
    a, b, c, d, tx, ty = t
    det = a * d - b * c
    if abs(det) <= 1e-12:
        return None
    return (d / det, -b / det, -c / det, a / det, (c * ty - d * tx) / det, (b * tx - a * ty) / det)


def wrapped(degrees):
    """An angle in (-180, 180]."""
    d = math.fmod(degrees, 360)
    if d > 180:
        d -= 360
    if d <= -180:
        d += 360
    return d


def clamp(v, limit):
    return max(-limit, min(limit, v))


def rig_scale(rig: dict, rest: dict) -> float:
    """Canvas pixels per body unit: neck to the ankles' middle, on the canvas over the same at rest."""
    j, r = rig["joints"], rest["joints"]
    canvas = (j["ankle_left"]["y"] + j["ankle_right"]["y"]) / 2 - j["neck"]["y"]
    body = (r["ankle_left"]["y"] + r["ankle_right"]["y"]) / 2 - r["neck"]["y"]
    return canvas / body if body > 0 else 0.0


def body_to_canvas(rig: dict, rest: dict):
    k = rig_scale(rig, rest)
    neck, rn = rig["joints"]["neck"], rest["joints"]["neck"]
    return then(scaling(k), translation(neck["x"] - rn["x"] * k, neck["y"] - rn["y"] * k))


def _pt(joints: dict, name: str):
    p = joints.get(name)
    return None if p is None else (float(p["x"]), float(p["y"]))


def part_transform(rig: dict, part: dict, posed: dict, rest: dict, skeleton_waist) -> tuple:
    """How `part` is moved this frame, canvas pixels: AliveManifest.BodyRig.transform(for:joints:).

    `posed` and `rest` are BodyRigFrameRecord dicts (joints, head, upper, lower, hair_swing, skirt_swing)."""
    to_canvas = body_to_canvas(rig, rest)
    k = rig_scale(rig, rest)
    rj, pj = rest["joints"], posed["joints"]

    def turn(root, end):
        r0, e0, r1, e1 = _pt(rj, root), _pt(rj, end), _pt(pj, root), _pt(pj, end)
        if None in (r0, e0, r1, e1):
            return 0.0
        return wrapped(math.degrees(math.atan2(e1[1] - r1[1], e1[0] - r1[0])
                                    - math.atan2(e0[1] - r0[1], e0[0] - r0[0])))

    def limited(bone):
        side = "left" if bone.endswith("_left") else "right"
        upper = clamp(turn(f"shoulder_{side}", f"elbow_{side}"), UPPER_ARM_LIMIT)
        if bone.startswith("upper_arm"):
            return upper
        if bone.startswith("forearm") or bone.startswith("hand"):
            return upper + clamp(wrapped(turn(f"elbow_{side}", f"wrist_{side}") - upper), FOREARM_LIMIT)
        return None

    def limb(root, end, limit):
        r0, e0, r1, e1 = _pt(rj, root), _pt(rj, end), _pt(pj, root), _pt(pj, end)
        canvas_root = _pt(rig["joints"], root)
        if None in (r0, e0, r1, e1, canvas_root):
            return IDENTITY
        before = math.degrees(math.atan2(e0[1] - r0[1], e0[0] - r0[0]))
        after = before + (turn(root, end) if limit is None else limit)
        stretch = math.hypot(e1[0] - r1[0], e1[1] - r1[1]) / max(1e-9, math.hypot(e0[0] - r0[0], e0[1] - r0[1]))
        a, b = apply(to_canvas, r1), apply(to_canvas, r0)
        moved = (a[0] - b[0], a[1] - b[1])
        t = translation(-canvas_root[0], -canvas_root[1])
        t = then(t, rotation(-before))
        t = then(t, (stretch, 0.0, 0.0, 1.0, 0.0, 0.0))
        t = then(t, rotation(after))
        return then(t, translation(canvas_root[0] + moved[0], canvas_root[1] + moved[1]))

    def carried(frm, to):
        inverse, back = inverted(tuple(frm)), inverted(to_canvas)
        if inverse is None or back is None:
            return IDENTITY
        return then(then(then(back, inverse), tuple(to)), to_canvas)

    def head_move():
        move = carried(rest["head"], posed["head"])
        angle = math.degrees(math.atan2(move[1], move[0]))
        kept = clamp(angle, HEAD_LIMIT)
        neck = _pt(rig["joints"], "neck")
        if kept == angle or neck is None:
            return move
        return then(move, rotation(kept - angle, apply(move, neck)))

    bone = part["bone"]
    if bone == "head":
        return head_move()
    if bone == "torso":
        return carried(rest["upper"], posed["upper"])
    if bone in ("tail_left", "tail_right"):
        left = bone == "tail_left"
        neck = _pt(rig["joints"], "neck") or (0.0, 0.0)
        tie = _pt(rig["joints"], "tie_left" if left else "tie_right") or (
            neck[0] + (-1 if left else 1) * 39 * k, neck[1] - 39 * k)
        return then(rotation(posed["hair_swing"], tie), head_move())
    if bone == "skirt":
        waist = _pt(rig["joints"], "waist") or (0.0, 0.0)
        w = (float(skeleton_waist["x"]), float(skeleton_waist["y"]))
        a, b = apply(to_canvas, apply(tuple(posed["lower"]), w)), apply(to_canvas, w)
        return then(rotation(posed["skirt_swing"], waist), translation(a[0] - b[0], a[1] - b[1]))
    if bone in SPANS:
        root, end = SPANS[bone]
        return limb(root, end, limited(bone))
    return IDENTITY


# The face's names (AliveManifest's eyeNames, fallbacks and browNames).
EYE_NAMES = {"open": "open", "half": "half", "closed": "closed", "happyClosed": "happy_closed",
             "surprised": "surprised", "lookUp": "look_up"}
EYE_FALLBACKS = {"half": ["closed"], "happyClosed": ["closed"]}
MOUTH_FALLBACKS = {"i": ["e", "a"], "e": ["i", "a"], "u": ["o", "a"], "o": ["u", "a"]}
BROW_NAMES = {"worried": "sad", "focused": "raised"}


def _pick(layers: dict, layer: str, names: list[str]):
    value = layers.get(layer)
    if value is None:
        return None
    states = value.get("states", {})
    for name in names:
        if name in states:
            return states[name] if states[name].get("file") else None
    fallback = value.get("default")
    if fallback is None or fallback not in states:
        return None
    return states[fallback] if states[fallback].get("file") else None


def drawn_patches(layers: dict, look: dict) -> list[tuple[dict, float]]:
    """The face patches a frame draws, in order, with their opacity (AliveManifest.drawnPatches)."""
    out = []
    eyes = _pick(layers, "eyes", [EYE_NAMES.get(look["eyes"], "open")] + EYE_FALLBACKS.get(look["eyes"], []))
    brow_name = BROW_NAMES.get(look["brows"])
    brows = layers.get("brows", {}).get("states", {}).get(brow_name) if brow_name else None
    for patch in (eyes, brows if brows and brows.get("file") else None):
        if patch:
            out.append((patch, 1.0))

    def mouth(name):
        return _pick(layers, "mouth", [name] + MOUTH_FALLBACKS.get(name, []))

    mix = min(1.0, max(0.0, look.get("mouth_mix", 1.0)))
    to = mouth(look["mouth"])
    frm = look.get("mouth_from")
    if frm is not None and mix < 1:
        old = mouth(frm)
        if old is not None and old != to:
            out.append((old, 1 - mix if to is None else 1.0))
    if to is not None:
        out.append((to, 1.0 if frm is None else mix))
    if look.get("blush"):
        blush = layers.get("blush", {}).get("states", {}).get("on")
        if blush and blush.get("file"):
            out.append((blush, 1.0))
    return [(p, o) for p, o in out if o > 0.004]


def draw_list(rig: dict, layers: dict, posed: dict, rest: dict, skeleton_waist) -> list[dict]:
    """Everything drawn for her body this frame, bottom first, the face patches right after the last head part and
    moved with it (AliveManifest.bodyDrawList)."""
    heads = [i for i, part in enumerate(rig["parts"]) if part["bone"] == "head"]
    last_head = heads[-1] if heads else None
    out = []
    for i, part in enumerate(rig["parts"]):
        t = part_transform(rig, part, posed, rest, skeleton_waist)
        out.append({"file": part["file"], "x": part["x"], "y": part["y"], "width": part["width"],
                    "height": part["height"], "transform": list(t), "opacity": 1.0})
        if i != last_head:
            continue
        for patch, opacity in drawn_patches(layers, posed.get("look") or {"eyes": "open", "brows": "none",
                                                                          "mouth": "closed", "blush": False}):
            out.append({"file": patch["file"], "x": patch["x"], "y": patch["y"], "width": patch["width"],
                        "height": patch["height"], "transform": list(t), "opacity": opacity})
    return out


def render_frame(draws: list[dict], images: dict[str, Image.Image], size: tuple[int, int]) -> Image.Image:
    """Composite one frame: each image stretched into its rect, moved by its transform, at its opacity."""
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    for d in draws:
        im = images.get(d["file"])
        if im is None or d["width"] <= 0 or d["height"] <= 0:
            continue
        place = (d["width"] / im.width, 0.0, 0.0, d["height"] / im.height, float(d["x"]), float(d["y"]))
        inverse = inverted(then(place, tuple(d["transform"])))
        if inverse is None:
            continue
        a, b, c, dd, tx, ty = inverse
        layer = im.transform(size, Image.Transform.AFFINE, (a, c, tx, b, dd, ty), resample=Image.Resampling.BILINEAR)
        if d["opacity"] < 1:
            alpha = np.array(layer.getchannel("A"), np.float32) * max(0.0, d["opacity"])
            layer.putalpha(Image.fromarray(alpha.round().astype(np.uint8), "L"))
        canvas.alpha_composite(layer)
    return canvas


def build_render_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(prog="bodyrig.py render", description="Draw a pack's body as the apps do, per frame.")
    p.add_argument("--manifest", type=Path, required=True, help="the pack's manifest, with its body section")
    p.add_argument("--parts", type=Path, required=True, help="folder with the part and face PNGs")
    p.add_argument("--out", type=Path, required=True, help="folder for frame_NNN.png")
    p.add_argument("--frames", type=Path, default=DEFAULT_FRAMES, help="BodyRigFrames JSON from AmikaCore (poses)")
    return p


def render_main(argv: list[str]) -> int:
    args = build_render_parser().parse_args(argv)
    problems = alive.check_paths([args.manifest, args.parts], [args.out])
    manifest = json.loads(args.manifest.read_text()) if not problems else {}
    if not problems and not manifest.get("body"):
        problems.append(f"{args.manifest} has no body section")
    if problems:
        for line in problems:
            print(f"bodyrig: {line}", file=sys.stderr)
        return 2
    poses = json.loads(args.frames.read_text())
    rig, layers = manifest["body"], manifest.get("layers", {})
    size = (int(manifest["canvas"]["width"]), int(manifest["canvas"]["height"]))
    images: dict[str, Image.Image] = {}
    args.out.mkdir(parents=True, exist_ok=True)
    for n, posed in enumerate(poses["frames"]):
        draws = draw_list(rig, layers, posed, poses["rest"], poses["skeleton_waist"])
        for d in draws:
            if d["file"] not in images and (args.parts / d["file"]).exists():
                images[d["file"]] = Image.open(args.parts / d["file"]).convert("RGBA")
        render_frame(draws, images, size).save(args.out / f"frame_{n:03d}.png")
    print(f"bodyrig: {len(poses['frames'])} frames in {args.out}")
    return 0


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
    argv = sys.argv[1:] if argv is None else argv
    if argv[:1] == ["render"]:
        return render_main(argv[1:])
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
