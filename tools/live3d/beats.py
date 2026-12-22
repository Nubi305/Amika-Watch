#!/usr/bin/env python3
"""The shapes her hands make while she talks, thinks and laughs, and her hands one over the other when she waits
(docs/briefs/motion-clips.md). Each is written as where the wrist is and which way the hand points and faces; the arm is
solved to it (author.arm) and written out as angles for AmikaCore, which decides when each one comes (VoicePerformance).

    beats.py standin.vrm OUT      AmikaCore's MotionShapes.swift, and OUT/shapes.png to look at
"""
from __future__ import annotations

import os
import sys
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
from author import SIGN, Hand, arm, curled, shot, unit  # noqa: E402
from figure import Figure  # noqa: E402
from motion_import import B, BONES, REST, from_angles, joints_at, q_act, q_inv, q_mul, to_angles  # noqa: E402
from pose_sheet import at_rest  # noqa: E402

SWIFT = Path(__file__).resolve().parents[2] / "AmikaCore/Sources/AmikaCore/Motion/MotionShapes.swift"
PARTS = ("Shoulder", "UpperArm", "LowerArm", "Hand")


@dataclass
class Shape:
    """Her right hand, unless `both`: then the left one as written, or its mirror image."""
    about: str
    right: Hand | None
    left: Hand | None = None
    #: Added to the rest of her: {bone: (pitch, yaw, roll)}.
    turns: dict = field(default_factory=dict)
    #: Where the right wrist is just before the stroke, from where the stroke ends (metres), and how the hand hangs then.
    before: tuple | None = None
    point: bool = False          # the forefinger stays out while the others bend
    together: float = 0.7        # the fingers beside each other, not fanned


def H(at, fingers, palm, elbow, curl=14.0):
    return Hand(at, fingers, palm, elbow, curl)


# She faces +z, her right hand is at -x. The wrists are where they go on the stand-in, 1.6 m tall.
SHAPES = {
    # Beats, for the words she stresses.
    "open": Shape("both hands open towards the person", H((-0.215, 0.985, 0.215), (-0.42, 0.10, 1), (0.42, 1, 0.12), (-0.55, -1, -0.45), 12),
                  H((0.225, 1.005, 0.205), (0.48, 0.14, 1), (-0.40, 1, 0.10), (0.6, -1, -0.45), 15), before=(0.045, 0.045, -0.035)),
    "offer": Shape("one hand held out, palm up", H((-0.205, 1.03, 0.255), (-0.30, 0.16, 1), (0.35, 1, 0.05), (-0.5, -1, -0.5), 13),
                   before=(0.055, 0.05, -0.06)),
    "count": Shape("a small count: the forefinger up before her", H((-0.165, 1.12, 0.215), (0.12, 1, 0.38), (0.85, -0.12, 0.35), (-0.6, -1, -0.25), 62),
                   before=(0.005, 0.045, -0.03), point=True),
    "herself": Shape("her hand on her chest", H((-0.118, 1.128, 0.148), (0.90, 0.42, -0.10), (0.05, 0.12, -1), (-1, -0.55, 0.15), 10),
                     before=(-0.03, -0.045, 0.065)),
    "you": Shape("an open hand towards the person", H((-0.115, 1.085, 0.305), (0.06, 0.22, 1), (0.72, 0.72, -0.05), (-0.55, -1, -0.4), 12),
                 before=(-0.035, 0.02, -0.095)),
    "shrug": Shape("both palms up and out, shoulders lifted", H((-0.285, 1.055, 0.165), (-0.80, 0.22, 0.75), (0.16, 1, 0.12), (-0.35, -1, -0.35), 14),
                   H((0.270, 1.035, 0.180), (0.75, 0.16, 0.80), (-0.16, 1, 0.12), (0.35, -1, -0.35), 18),
                   {"rightShoulder": (0, 0, -9), "leftShoulder": (0, 0, 8), "neck": (0, 0, 1.6), "head": (-1, 0, 4)}, before=(0.05, -0.02, -0.01)),
    "aside": Shape("one hand sweeping away, palm down", H((-0.335, 0.985, 0.165), (-0.72, 0.05, 0.75), (0.30, -1, 0.25), (-0.7, -0.8, -0.5), 14),
                   before=(0.16, 0.055, 0.045)),
    "small": Shape("the hand turning over beside her", H((-0.240, 0.915, 0.150), (-0.10, -0.05, 1), (0.80, 0.55, 0.1), (-0.5, -1, -0.8), 20),
                   before=(0.01, 0.03, -0.02)),
    # Waiting: her right hand over the back of her left. It comes off it, and is laid on it, from above.
    "clasp": Shape("one hand over the back of the other", H((-0.062, 0.925, 0.209), (0.93, -0.32, 0.02), (0.10, 0.16, -1), (-1, -0.15, -0.5), 11),
                   H((0.066, 0.915, 0.158), (-0.93, -0.32, 0.06), (0.02, 0.16, -1), (1, -0.15, -0.5), 14), together=1.0,
                   before=(0, 0.02, 0.055)),
    "rub": Shape("the same, the upper hand drawn up along the lower", H((-0.052, 0.940, 0.210), (0.93, -0.32, 0.02), (0.10, 0.16, -1), (-1, -0.15, -0.5), 9),
                 H((0.066, 0.915, 0.158), (-0.93, -0.32, 0.06), (0.02, 0.16, -1), (1, -0.15, -0.5), 14), together=1.0),
    # Thinking. Her head tips; where it turns is her gaze's.
    "chin": Shape("a hand at her chin, the other under the elbow", H((-0.045, 1.315, 0.180), (0.42, 0.80, -0.32), (0.62, -0.30, -0.72), (-0.35, -1, 0.30), 48),
                  H((0.055, 1.045, 0.175), (-0.98, 0.02, 0.12), (0.05, 1, 0.12), (1, -0.55, -0.3), 26),
                  {"neck": (0, 0, 2), "head": (1.5, 0, 5), "chest": (0.8, 0, -0.6)}, point=True),
    "cheek": Shape("her fingers against her cheek", H((-0.122, 1.352, 0.152), (0.22, 1, -0.42), (0.72, -0.40, -0.62), (-0.6, -1, 0.30), 26), None,
                   {"neck": (0, 0, -2), "head": (0, 0, -6), "chest": (0, 0, 0.8)}),
    "elbow": Shape("one hand holding the other arm", H((0.088, 1.005, 0.165), (1, 0.10, -0.28), (0.25, 0, -1), (-0.75, -1, 0.05), 34),
                   H((0.232, 0.815, 0.075), (-0.10, -1, 0.10), (-1, 0, -0.35), (0.6, 0, -1), 22),
                   {"neck": (-1, 0, 1), "head": (-3, 0, 3)}),
    # Laughing.
    "giggle": Shape("fingers before her mouth, the other hand at her waist", H((-0.092, 1.345, 0.166), (0.80, 0.56, -0.16), (0.12, -0.10, -1), (-0.7, -1, 0.15), 18),
                    H((0.080, 1.010, 0.170), (-0.98, 0.10, 0.02), (0.02, 0.05, -1), (1, -0.5, -0.3), 20)),
    "laugh": Shape("a hand to her chest, the other across her belly", H((-0.105, 1.165, 0.155), (0.86, 0.50, -0.10), (0.05, 0.12, -1), (-1, -0.7, 0.1), 16),
                   H((0.105, 0.985, 0.160), (-0.99, -0.06, 0.02), (0.02, 0.05, -1), (1, -0.4, -0.35), 16)),
}


def solve(shape, moved=(0, 0, 0)):
    """(1, bones, 4) with her arms where the shape has them; an arm it leaves alone hangs."""
    a = np.zeros((1, len(BONES), 3))
    for bone, t in shape.turns.items():
        a[0, B[bone]] = t
    rot, hips = q_mul(at_rest()[0], from_angles(*np.moveaxis(a, -1, 0))), np.zeros((1, 3))
    # The hand goes where it is written on her standing straight: her own turns come on top of it.
    still = at_rest()[0]
    for side, h in (("right", shape.right), ("left", shape.left)):
        if h:
            m = np.multiply(moved, (-SIGN[side], 1, 1))
            still = arm(still, hips, side, np.add(h.at, m), h.fingers, h.palm, h.elbow)
    for side in SIGN:
        for p in PARTS[1:]:
            rot[:, B[side + p]] = still[:, B[side + p]]
    return rot


def angles(rot, side):
    """The arm as BoneAngles. The forearm is the elbow's bend and then its own twist, said just so: as yaw and pitch alone
    it never passes straight up, where three angles have no answer."""
    out = {p: to_angles(rot[0, B[side + p]]) for p in PARTS}
    q = rot[0, B[side + "LowerArm"]]
    yaw = np.degrees(np.arctan2(2 * (q[3] * q[1] + q[0] * q[2]), 1 - 2 * (q[1] ** 2 + q[2] ** 2)))
    # q = yaw(y) then pitch(x): x = cy sp, y = sy cp, z = -sy sp, w = cy cp.
    half = np.arctan2(np.hypot(q[1], q[2]), np.hypot(q[0], q[3]))
    pitch = 2 * np.degrees(np.arctan2(q[0], q[3]))
    pitch = (pitch + 180) % 360 - 180
    yaw = np.degrees(2 * half) * (-SIGN[side])
    out["LowerArm"] = np.array([pitch, yaw, 0.0])
    back = from_angles(*[np.array([v]) for v in out["LowerArm"]])[0]
    assert abs(abs(np.dot(back, q)) - 1) < 1e-6, (side, out["LowerArm"], q)
    return out


def splay(figure):
    """How far each finger's first joint turns, degrees about the palm's normal, to lie beside the others: a VRM's fingers
    rest a little fanned out. {bone: degrees} at `together` 1; Live3DPoseDriver does the same."""
    out = {}
    for side, sign in SIGN.items():
        at = lambda b: figure.place[figure.bone[side + b]]  # noqa: E731
        way = lambda v: np.degrees(np.arctan2(v[2], sign * v[0]))  # noqa: E731
        middle = way(at("MiddleProximal") - at("Hand"))
        for f in ("Index", "Middle", "Ring", "Little"):
            fan = way(at(f + "Intermediate") - at(f + "Proximal")) - middle
            out[f"{side}{f}Proximal"] = sign * 0.85 * fan
    return out


def fingers(figure, hands):
    """{side: (curl, together, point)} as each finger joint's turn."""
    out = {b: q[0] for b, q in curled({s: np.array([h[0]]) for s, h in hands.items()}).items()}
    for side, (_, together, point) in hands.items():
        if point:
            for joint in ("Proximal", "Intermediate", "Distal"):
                out[f"{side}Index{joint}"] = mi.q_axis([0, 0, 1], -SIGN[side] * np.array([6.0]))[0]
        for bone, turn in splay(figure).items():
            if bone.startswith(side):
                out[bone] = q_mul(mi.q_axis([0, 1, 0], np.array([turn * together]))[0], out[bone])
    return out


# MARK: how far one hand is inside the other

def tubes(figure, posed):
    """Each hand as round tubes: {side: (starts, ends, radii)}, metres; the palm four of them, a finger three."""
    out = {}
    for side, sign in SIGN.items():
        at = lambda b: posed[figure.bone[side + b]][0]  # noqa: E731
        a, b, r = [], [], []
        for f, thick in (("Index", 0.0085), ("Middle", 0.0085), ("Ring", 0.008), ("Little", 0.0075), ("Thumb", 0.009)):
            joints = ("Metacarpal", "Proximal", "Distal") if f == "Thumb" else ("Proximal", "Intermediate", "Distal")
            chain = [at(f + j) for j in joints]
            tip = chain[2] + (chain[2] - chain[1]) * 0.75
            a += [at("Hand"), *chain]
            b += [*chain, tip]
            r += [0.012, thick, thick * 0.95, thick * 0.85]
        out[side] = np.array(a), np.array(b), np.array(r)
    return out


def apart(p1, q1, p2, q2):
    """The least distance between each pair of segments."""
    d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    a, e, f = np.sum(d1 * d1, -1), np.sum(d2 * d2, -1), np.sum(d2 * r, -1)
    c, b = np.sum(d1 * r, -1), np.sum(d1 * d2, -1)
    den = a * e - b * b
    s = np.where(den > 1e-12, np.clip((b * f - c * e) / np.maximum(den, 1e-12), 0, 1), 0)
    t = (b * s + f) / e
    s = np.where(t < 0, np.clip(-c / a, 0, 1), np.where(t > 1, np.clip((b - c) / a, 0, 1), s))
    t = np.clip(t, 0, 1)
    return np.linalg.norm(p1 + d1 * s[..., None] - p2 - d2 * t[..., None], axis=-1)


def hand_in_hand(figure, turns, hips=(0, 0, 0)):
    """How deep any part of one hand is inside the other, metres (0: they touch or are apart)."""
    t = tubes(figure, figure.pose(turns, hips))
    (a, b, r), (c, d, s) = t["left"], t["right"]
    if np.linalg.norm(a[0] - c[0]) > 0.4:
        return 0.0
    n, m = len(a), len(c)
    gap = apart(np.repeat(a, m, 0), np.repeat(b, m, 0), np.tile(c, (n, 1)), np.tile(d, (n, 1)))
    return float(max(0, (np.repeat(r, m) + np.tile(s, n) - gap).max()))


def deepest(figure, clip, turns):
    """hand_in_hand of each frame of a clip, `turns(k)` being frame k's {bone: turn}."""
    pos, _ = joints_at(clip.rot, clip.hips)
    near = np.linalg.norm(pos["leftHand"] - pos["rightHand"], axis=-1) < 0.3
    return np.array([hand_in_hand(figure, turns(k), clip.hips[k]) if near[k] else 0.0 for k in range(len(near))])


# MARK: writing it out

def turned(figure, s):
    """{bone: its turn} of a shape, for a picture."""
    rot = solve(s)
    turns = {b: rot[0, B[b]] for b in BONES}
    turns.update(fingers(figure, {side: (h.curl if h else 18, s.together, s.point and side == "right")
                                  for side, h in (("right", s.right), ("left", s.left))}))
    return turns


def number(v):
    return f"{v:.1f}".rstrip("0").rstrip(".").replace("-0", "0") if abs(v) < 0.05 else f"{v:.1f}".rstrip("0").rstrip(".")


def written(a):
    parts = [f"{n}: {number(v)}" for n, v in zip(("pitch", "yaw", "roll"), a) if abs(v) >= 0.05]
    return f"BoneAngles({', '.join(parts)})" if parts else ".zero"


def swift():
    lines = ["// Made by tools/live3d/beats.py: change the shapes there and run it again.", "",
             "/// The shapes her arms make, solved to where the hand goes (tools/live3d/beats.py). A shape for one hand is her right",
             "/// one's; the left one's is its mirror image.", "extension ArmShape {"]
    for name, s in SHAPES.items():
        lines.append(f"    /// {s.about[0].upper()}{s.about[1:]}.")
        for tail, moved in (("", (0, 0, 0)), ("Before", s.before)):
            if moved is None:
                continue
            rot, args = solve(s, moved), []
            for side, h in (("right", s.right), ("left", s.left)):
                if h:
                    a = angles(rot, side)
                    curl = f", curl: {number(h.curl if not tail else h.curl + 6)}" + (f", together: {number(s.together)}" if s.together != 0.7 else "") + (", points: true" if s.point and side == "right" else "")
                    args.append(f"{side}: Arm(shoulder: {written(np.array(s.turns.get(side + 'Shoulder', (0, 0, 0)), float))}, upper: {written(a['UpperArm'])},\n"
                                f"                    lower: {written(a['LowerArm'])}, hand: {written(a['Hand'])}{curl})")
            rest = {b: t for b, t in s.turns.items() if not b.endswith("Shoulder")}
            if rest and not tail:
                args.append("body: [" + ", ".join(f".{b}: {written(np.array(t, float))}" for b, t in rest.items()) + "]")
            lines.append(f"    static let {name}{tail} = ArmShape(\n        " + ",\n        ".join(args) + ")")
    return "\n".join(lines) + "\n}\n"


def main(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    model, out = argv[1], Path(argv[2])
    out.mkdir(parents=True, exist_ok=True)
    figure = Figure(model)
    mi.use_body(figure.joints)
    for name in SHAPES:
        print(f"{name:8} hand in hand {1000 * hand_in_hand(figure, turned(figure, SHAPES[name])):.1f} mm")
    box = dict(size=(300, 380), middle=(0, 1.17), tall=0.92, smooth=2)
    names = [n for n in argv[3:]] or list(SHAPES)
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        jobs = [[pool.submit(shot, model, turned(figure, SHAPES[n]), np.zeros(3), v, box) for v in (0, 60)] for n in names]
        cols = 7
        rows = -(-len(names) // cols)
        img = Image.new("RGB", (300 * cols, rows * (2 * 380 + 26)), "white")
        d = ImageDraw.Draw(img)
        for i, (n, pair) in enumerate(zip(names, jobs)):
            x, y = 300 * (i % cols), (i // cols) * (2 * 380 + 26)
            d.text((x + 6, y + 4), n, fill="black", font=ImageFont.load_default(17))
            for k, job in enumerate(pair):
                img.paste(job.result(), (x, y + 26 + 380 * k))
    img.save(out / "shapes.png", optimize=True)
    if len(argv) == 3:
        SWIFT.write_text(swift())
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
