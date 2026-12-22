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
         "arm_left", "arm_right",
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


def skinned_arms(masks: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    """Each side's upper arm, forearm and hand as one skinned arm (ArmSkin.swift): `arm_left`, `arm_right`."""
    out = dict(masks)
    for side in ("left", "right"):
        pieces = [out.pop(f"{b}_{side}") for b in ("upper_arm", "forearm", "hand") if f"{b}_{side}" in out]
        if pieces:
            out[f"arm_{side}"] = np.logical_or.reduce(pieces)
    return out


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
         "upper_arm_right", "forearm_right", "hand_right", "thigh_left", "shin_left", "thigh_right", "shin_right",
         "arm_left", "arm_right"]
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
    if bone in ("torso", "arm_left", "arm_right"):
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


# ---------------------------------------------------------------- skinned arms (AmikaCore ArmSkin.swift)

SHOULDER_RANGE = (-45.0, 20.0)
ELBOW_RANGE = (0.0, 100.0)
# As drawn, the painted arm keeps to small sways (ArmSkin.swayShoulder, swayElbow); big moves are whole-figure clips.
SWAY_SHOULDER = (-6.0, 4.0)
SWAY_ELBOW = (0.0, 10.0)
TORSO_FADE = 16.0
ELBOW_BLEND = 34.0
SKIN_TOLERANCE = 0.75
SKIN_ITERATIONS = 12
SKIN_STEP = 0.85


def _smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


class ArmSkin:
    """One painted arm, shoulder to fingertips, moved by blending the torso, upper-arm and forearm bones per pixel.
    Points are arrays of shape (N, 2), canvas pixels."""

    def __init__(self, side: str, shoulder, elbow, wrist):
        self.side = side
        self.shoulder, self.elbow, self.wrist = (np.asarray(v, float) for v in (shoulder, elbow, wrist))
        self.sign = -1.0 if side == "left" else 1.0
        self.upper_length = float(np.hypot(*(self.elbow - self.shoulder)))

    @classmethod
    def of(cls, rig: dict, part: dict):
        side = {"arm_left": "left", "arm_right": "right"}.get(part["bone"])
        if side is None:
            return None
        j = rig["joints"]
        pts = [_pt(j, f"{n}_{side}") for n in ("shoulder", "elbow", "wrist")]
        return None if None in pts else cls(side, *pts)

    def bones(self, torso, shoulder_deg, elbow_deg):
        s = min(SHOULDER_RANGE[1], max(SHOULDER_RANGE[0], shoulder_deg))
        e = min(ELBOW_RANGE[1], max(ELBOW_RANGE[0], elbow_deg))
        upper = then(rotation(self.sign * s, tuple(self.shoulder)), tuple(torso))
        forearm = then(rotation(self.sign * e, tuple(self.elbow)), upper)
        return [tuple(torso), upper, forearm]

    def arc(self, p):
        def project(a, b):
            d = b - a
            t = np.clip(((p - a) @ d) / max(1e-9, d @ d), 0, 1)
            return t, np.hypot(*(p - (a + t[:, None] * d)).T)
        t1, d1 = project(self.shoulder, self.elbow)
        t2, d2 = project(self.elbow, self.wrist)
        lower = float(np.hypot(*(self.wrist - self.elbow)))
        return np.where(d1 <= d2, t1 * self.upper_length, self.upper_length + t2 * lower)

    def weights(self, p):
        s = self.arc(p)
        t = 1 - _smoothstep(0, TORSO_FADE, s)
        f = _smoothstep(self.upper_length - ELBOW_BLEND, self.upper_length + ELBOW_BLEND, s)
        return np.stack([t, (1 - t) * (1 - f), (1 - t) * f], axis=1)

    @staticmethod
    def _apply(m, p):
        return np.stack([m[0] * p[:, 0] + m[2] * p[:, 1] + m[4], m[1] * p[:, 0] + m[3] * p[:, 1] + m[5]], axis=1)

    def forward(self, p, bones):
        p = np.asarray(p, float).reshape(-1, 2)
        w = self.weights(p)
        return sum(w[:, i:i + 1] * self._apply(bones[i], p) for i in range(3))

    def inverse(self, q, bones, opaque, bone_frame: bool = True):
        """The painted point shown at each q, NaN where none. `opaque(points) -> bool array`. bone_frame=False is the
        plain step p += 0.85 (q - T(p)) (kept to measure it against; ArmSkin.swift uses the bone-frame step)."""
        q = np.asarray(q, float).reshape(-1, 2)
        out = np.full_like(q, np.nan)
        best = np.full(len(q), -np.inf)
        for bone in bones:
            back = inverted(bone)
            if back is None:
                continue
            p = self._apply(back, q)
            for _ in range(SKIN_ITERATIONS):
                r = q - self.forward(p, bones)
                if bone_frame:
                    r = np.stack([back[0] * r[:, 0] + back[2] * r[:, 1], back[1] * r[:, 0] + back[3] * r[:, 1]], axis=1)
                p = p + SKIN_STEP * r
            ok = (np.hypot(*(q - self.forward(p, bones)).T) < SKIN_TOLERANCE) & opaque(p)
            f = self.weights(p)[:, 2]
            take = ok & (f > best)
            out[take] = p[take]
            best[take] = f[take]
        return out

    def angles(self, rest: dict, posed: dict):
        n = self.side

        def direction(j, a, b):
            p, q = _pt(j, f"{a}_{n}"), _pt(j, f"{b}_{n}")
            return math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
        rj, pj = rest["joints"], posed["joints"]
        upper = wrapped(direction(pj, "shoulder", "elbow") - direction(rj, "shoulder", "elbow"))
        fore = wrapped(direction(pj, "elbow", "wrist") - direction(rj, "elbow", "wrist"))
        s = min(SHOULDER_RANGE[1], max(SHOULDER_RANGE[0], self.sign * upper))
        e = min(ELBOW_RANGE[1], max(ELBOW_RANGE[0], self.sign * wrapped(fore - upper)))
        return s, e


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
    if eyes:
        out.append((eyes, 1.0))
    if brows and brows.get("file"):
        out.append((brows, min(1.0, max(0.0, look.get("brow_mix", 1.0)))))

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


CLIP_FPS = 24.0
CLIP_FEATHER = 12.0


CLIP_VIDEO_FADE = 3
CLIP_LONGEST_FADE = 2


def clip_frames(clip: dict) -> list[dict]:
    """A clip's frames: as listed, or for a video clip (step 7b: `video` in place of `frames`) one per neck_track
    point, each the video with its frame index (AliveManifest.BodyClip's decoder)."""
    if clip.get("video") and not clip.get("frames"):
        return [{"file": clip["video"], "hold": 1, "video_frame": i} for i in range(len(clip.get("neck_track") or []))]
    return clip.get("frames") or []


def clip_fades(clip: dict):
    """Its crossfades in and out, frames, never over CLIP_LONGEST_FADE: a video clip's default to 3 (BodyClip.fades)."""
    default = CLIP_VIDEO_FADE if clip.get("video") else None
    return tuple(None if n is None else min(n, CLIP_LONGEST_FADE)
                 for n in (clip.get("fade_in", default), clip.get("fade_out", default)))


def play_clip(clip: dict, elapsed: float):
    """The frame shown and how solid the clip is over the idle body, `elapsed` seconds in (BodyClip.play): its frames
    once through, fading in over `fade_in` frames and out over `fade_out`; None once over."""
    frames = clip_frames(clip)
    holds = [max(1, fr["hold"]) for fr in frames]
    total, f = sum(holds), math.floor(elapsed * CLIP_FPS)
    if not frames or f < 0 or f >= total:
        return None
    index, edge = len(frames) - 1, 0
    for i, h in enumerate(holds):
        if f < edge + h:
            index = i
            break
        edge += h

    def ramp(n, k):
        return 1.0 if not n or n <= 0 else min(1.0, (k + 1) / n)
    fade_in, fade_out = clip_fades(clip)
    return index, min(ramp(fade_in, f), ramp(fade_out, total - 1 - f))


def head_on_clip(idle, rig: dict, clip: dict, shown, canvas: dict):
    """Her live head on a clip frame (AliveManifest.headOnClip): its neck moved by as much as the frame's neck point
    is off her standing neck, and turned toward its angle, both by how solid the clip is."""
    neck = _pt(rig["joints"], "neck")
    if neck is None or shown[0] >= len(clip["neck_track"]):
        return tuple(idle)
    n = clip["neck_track"][shown[0]]
    at = (n["x"] * canvas["width"] / clip["canvas"]["width"], n["y"] * canvas["height"] / clip["canvas"]["height"])
    live = apply(idle, neck)
    k = shown[1]
    to = (live[0] + (at[0] - neck[0]) * k, live[1] + (at[1] - neck[1]) * k)
    # An angle and a point mixed, never the matrix entries: her head keeps its size all the way.
    return then(then(then(tuple(idle), translation(-live[0], -live[1])), rotation(n["angle"] * k)), translation(*to))


BAND_OVERLAP = 1.0


def clip_shift(shifts, y: float) -> tuple[float, float]:
    """How far a clip's picture is moved at height `y` (AliveManifest.shift): `shifts` are [y, dx, dy], top to bottom."""
    if not shifts:
        return 0.0, 0.0
    if y <= shifts[0][0]:
        return shifts[0][1], shifts[0][2]
    for a, b in zip(shifts, shifts[1:]):
        if y <= b[0]:
            k = (y - a[0]) / (b[0] - a[0])
            return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k
    return shifts[-1][1], shifts[-1][2]


def in_bands(draw: dict, shifts) -> list[dict]:
    """A clip's picture in bands, each moved so that it meets the next (AliveManifest.inBands): she leans from the feet up."""
    if not shifts:
        return [draw]
    top, bottom = draw["y"], draw["y"] + draw["height"]
    out = []

    def add(start, end, t):
        a, b = max(top, start), min(bottom, end + BAND_OVERLAP)
        if b > a:
            out.append({**draw, "band": [a, b], "transform": list(t)})
    add(-math.inf, shifts[0][0], translation(shifts[0][1], shifts[0][2]))
    for a, b in zip(shifts, shifts[1:]):
        h = b[0] - a[0]
        sx, sy = (b[1] - a[1]) / h, (b[2] - a[2]) / h
        add(a[0], b[0], (1.0, 0.0, sx, 1 + sy, a[1] - sx * a[0], a[2] - sy * a[0]))
    add(shifts[-1][0], math.inf, translation(shifts[-1][1], shifts[-1][2]))
    return out


def draw_list(rig: dict, layers: dict, posed: dict, rest: dict, skeleton_waist,
              clips: list[dict] | None = None, canvas: dict | None = None) -> list[dict]:
    """Everything drawn for her body this frame, bottom first, the face patches right after the last head part and
    moved with it (AliveManifest.bodyDrawList). While a clip plays: the idle body whole under it while it fades in,
    then gone; the clip frame over the canvas; her head parts and face on top at the frame's neck point, feathered;
    then the frame's `front` (a hand over her head), if it has one."""
    heads = [i for i, part in enumerate(rig["parts"]) if part["bone"] == "head"]
    last_head = heads[-1] if heads else None
    playing = None
    c = posed.get("clip")
    clip = next((x for x in clips or [] if c and x["name"] == c["name"]), None)
    if clip is not None and canvas is not None:
        shown = play_clip(clip, c["elapsed"])
        if shown is not None:
            playing = (clip, shown)
    idle_opacity = 1.0 if playing is None or playing[1][1] < 1 else 0.0
    # `own_head`: the clip's frames carry her whole figure; her head and face stay with the idle body and go with it.
    live_head = playing is not None and not playing[0].get("own_head", False)
    # How her living pose moves the clip's picture (AliveManifest.clipShifts; the frame record carries them).
    shifts = c.get("shifts") if playing is not None else None
    out, head = [], []
    for i, part in enumerate(rig["parts"]):
        t = part_transform(rig, part, posed, rest, skeleton_waist)
        is_head = part["bone"] == "head"
        on_clip = is_head and live_head
        if on_clip:
            t = head_on_clip(t, rig, playing[0], playing[1], canvas)
        draw = {"file": part["file"], "x": part["x"], "y": part["y"], "width": part["width"],
                "height": part["height"], "transform": list(t), "opacity": 1.0 if on_clip else idle_opacity}
        if on_clip:
            draw["feather"] = playing[0].get("feather", CLIP_FEATHER)
        arm = ArmSkin.of(rig, part)
        if arm is not None:
            s_deg, e_deg = arm.angles(rest, posed)
            s_deg = min(SWAY_SHOULDER[1], max(SWAY_SHOULDER[0], s_deg))
            e_deg = min(SWAY_ELBOW[1], max(SWAY_ELBOW[0], e_deg))
            draw["skin"] = [list(b) for b in arm.bones(t, s_deg, e_deg)]
            draw["arm"] = arm
        (head if on_clip else out).append(draw)
        if i != last_head:
            continue
        face = [{"file": patch["file"], "x": patch["x"], "y": patch["y"], "width": patch["width"],
                 "height": patch["height"], "transform": list(t),
                 "opacity": opacity * (1.0 if live_head or playing is None else idle_opacity)}
                for patch, opacity in drawn_patches(layers, posed.get("look") or {"eyes": "open", "brows": "none",
                                                                                   "mouth": "closed", "blush": False})]
        if live_head:
            head.extend(face)
        elif playing is None:
            out.extend(face)
        else:
            out.extend(d for d in face if d["opacity"] > 0)
    if playing:
        frame = clip_frames(playing[0])[playing[1][0]]
        drawn = {"file": frame["file"], "x": 0, "y": 0, "width": canvas["width"], "height": canvas["height"],
                 "transform": list(IDENTITY), "opacity": playing[1][1]}
        if "video_frame" in frame:
            # A video clip's frame (this preview does not decode .mov: render_frame skips it; the apps draw it).
            drawn["video_frame"] = frame["video_frame"]
        out.extend(in_bands(drawn, shifts))
        out.extend(head)
        # What lies over her head in this frame (a hand, fingers): last, where the frame is, as solid as it.
        if frame.get("front"):
            out.extend(in_bands({"file": frame["front"], "x": 0, "y": 0, "width": canvas["width"], "height": canvas["height"],
                                 "transform": list(IDENTITY), "opacity": playing[1][1]}, shifts))
    return out


def render_frame(draws: list[dict], images: dict[str, Image.Image], size: tuple[int, int]) -> Image.Image:
    """Composite one frame: each image stretched into its rect, moved by its transform, at its opacity."""
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    for d in draws:
        im = images.get(d["file"])
        if im is not None and d.get("feather"):
            im = _feathered(im, d["feather"] * im.height / max(1e-9, d["height"]))
        if im is None or d["width"] <= 0 or d["height"] <= 0:
            continue
        if d.get("arm") is not None and d.get("skin"):
            canvas.alpha_composite(_skinned_layer(d, im, size))
            continue
        place = (d["width"] / im.width, 0.0, 0.0, d["height"] / im.height, float(d["x"]), float(d["y"]))
        inverse = inverted(then(place, tuple(d["transform"])))
        if inverse is None:
            continue
        a, b, c, dd, tx, ty = inverse
        if d.get("band"):
            # Only these rows of the image.
            rows = [round((y - d["y"]) * im.height / d["height"]) for y in d["band"]]
            cut = Image.new("RGBA", im.size, (0, 0, 0, 0))
            cut.paste(im.convert("RGBA").crop((0, rows[0], im.width, rows[1])), (0, rows[0]))
            im = cut
        layer = im.transform(size, Image.Transform.AFFINE, (a, c, tx, b, dd, ty), resample=Image.Resampling.BILINEAR)
        if d["opacity"] < 1:
            alpha = np.array(layer.getchannel("A"), np.float32) * max(0.0, d["opacity"])
            layer.putalpha(Image.fromarray(alpha.round().astype(np.uint8), "L"))
        canvas.alpha_composite(layer)
    return canvas


def _feathered(im: Image.Image, band: float) -> Image.Image:
    """The image's bottom `band` pixels fading to clear (her live head melting into a clip's hair and neck)."""
    rgba = np.array(im, np.float32)
    y = np.arange(im.height, dtype=np.float32) + 0.5
    ramp = np.clip((im.height - y) / max(band, 1e-9), 0, 1)
    rgba[:, :, 3] *= ramp[:, None]
    return Image.fromarray(rgba.round().astype(np.uint8), "RGBA")


def _skinned_layer(d: dict, im: Image.Image, size: tuple[int, int]) -> Image.Image:
    """A skinned arm drawn as the shader draws it: each canvas pixel's painted source by the inverse map."""
    arm, bones = d["arm"], [tuple(b) for b in d["skin"]]
    src = np.array(im.resize((max(1, round(d["width"])), max(1, round(d["height"]))), Image.Resampling.BILINEAR))

    def lookup(p):
        x = np.floor(p[:, 0] - d["x"]).astype(int)
        y = np.floor(p[:, 1] - d["y"]).astype(int)
        inside = (x >= 0) & (y >= 0) & (x < src.shape[1]) & (y < src.shape[0])
        alpha = np.zeros(len(p))
        alpha[inside] = src[y[inside], x[inside], 3]
        return x, y, inside, alpha

    ys, xs = np.mgrid[0:size[1], 0:size[0]]
    q = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], axis=1)
    found = arm.inverse(q, bones, lambda p: lookup(np.nan_to_num(p, nan=-1e9))[3] > 5)
    x, y, inside, _ = lookup(np.nan_to_num(found, nan=-1e9))
    out = np.zeros((len(q), 4), np.uint8)
    out[inside] = src[y[inside], x[inside]]
    if d["opacity"] < 1:
        out[:, 3] = (out[:, 3] * max(0.0, d["opacity"])).round().astype(np.uint8)
    return Image.fromarray(out.reshape(size[1], size[0], 4), "RGBA")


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
        draws = draw_list(rig, layers, posed, poses["rest"], poses["skeleton_waist"], manifest.get("clips"),
                          manifest.get("canvas"))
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
    p.add_argument("--skinned-arms", action="store_true",
                   help="cut each arm whole, shoulder to fingertips (bones arm_left, arm_right), to be bent by skinning")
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
    masks = assign(image[..., 3], joints, tails, args.skirt_hem)
    parts = cut(image, skinned_arms(masks) if args.skinned_arms else masks, args.overlap)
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
