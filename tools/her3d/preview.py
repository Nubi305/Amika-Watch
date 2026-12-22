#!/usr/bin/env python3
"""Pictures to judge her by, drawn offline by render.py:

    python3 tools/her3d/preview.py <file.vrm> --out <folder> [--design <the drawings' folder>]

turntable.gif, faces.png (every expression), arkit.png, walk.gif and turn.gif (hair and skirt by the file's own springs),
views.png; with --design also likeness.png and likeness.json: her beside the drawings, and what is most off.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from multiprocessing import get_context
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline  # noqa: E402

if __name__ == "__main__":  # before any library loads
    offline.lock()
    os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")  # one process a core; more threads only fight

import numpy as np  # noqa: E402
from PIL import ImageDraw  # noqa: E402

import contact  # noqa: E402
from render import ARMS_DOWN, Model, camera, draw, euler, sheet  # noqa: E402

FACES = ["neutral", "happy", "sad", "angry", "surprised", "relaxed", "blink", "aa", "ih", "ou", "ee", "oh"]
FPS = 20
MODEL: list = []  # the model and its height


def walk(t):
    """A plain walk on the spot, one step in half a second: enough to swing hair and skirt."""
    w = 2 * np.pi * t
    pose = {"hips": euler(0, 0.10 * np.sin(w), 0.03 * np.sin(w)), "spine": euler(0.03, -0.14 * np.sin(w), 0), "head": euler(0, 0.05 * np.sin(w), 0)}
    for side, s in (("left", 1), ("right", -1)):
        k = s * np.sin(w)
        pose[side + "UpperLeg"] = euler(-0.42 * k, 0, 0)
        pose[side + "LowerLeg"] = euler(0.15 + 0.55 * max(0, s * np.cos(w)), 0, 0)
        pose[side + "UpperArm"] = euler(0.32 * k, 0, 0) @ ARMS_DOWN[side + "UpperArm"]
        pose[side + "LowerArm"] = euler(0, -s * 0.35, 0)
    return pose, (0, -0.012 + 0.012 * np.cos(2 * w), 0)


def turning(t):
    """Looks over her shoulder and back, quickly, then turns right round."""
    ease = lambda a, b: (lambda k: k * k * (3 - 2 * k))(np.clip((t - a) / (b - a), 0, 1))
    look = 0.9 * (ease(0.2, 0.6) - ease(1.1, 1.5))
    return ARMS_DOWN | {"head": euler(0, look * 0.6, 0), "upperChest": euler(0, look * 0.4, 0), "hips": euler(0, 2 * np.pi * ease(1.7, 2.7), 0)}, (0, 0, 0)


HAND = {"think": contact.touch, "laugh": contact.cover}  # pose sheets whose hand goes to her face, and the rule for it (contact.py)
FACE = {"laugh": "happy"}  # and those with a face of their own


def clip_pose(keys, t):
    """A pose sheet's keys (tools/live3d/pose_sheet.py) at a time, eased between them: local turns, yaw then pitch then roll."""
    at = [k["seconds"] for k in keys]
    i = int(np.clip(np.searchsorted(at, t) - 1, 0, len(keys) - 2))
    w = np.clip((t - at[i]) / (at[i + 1] - at[i]), 0, 1)
    w = w * w * (3 - 2 * w)
    mix = lambda f: np.array(f(keys[i]), float) * (1 - w) + np.array(f(keys[i + 1]), float) * w
    pose = {}
    for b in (b for b, j in keys[0]["joints"].items() if "pitch_yaw_roll" in j):
        x, y, z = np.radians(mix(lambda k: k["joints"][b]["pitch_yaw_roll"]))
        pose[b] = euler(0, y, 0) @ euler(x, 0, 0) @ euler(0, 0, z)
    return pose, mix(lambda k: k["hips_offset_m"])


def feeling(keys, t):
    """How much of a clip's own face shows: in by the second key, before the hand arrives; from the last but one it eases to a third."""
    ease = lambda a, b: (lambda k: k * k * (3 - 2 * k))(np.clip((t - a) / (b - a), 0, 1))
    return float(ease(keys[0]["seconds"], keys[1]["seconds"]) * (1 - 0.65 * ease(keys[-2]["seconds"], keys[-1]["seconds"])))


def play(job):
    """Every frame of one movement, simulated once: the bones' turns and places at frame k / fps."""
    kind, times = job
    m, frames, step = MODEL[0], [], 0
    keys = json.loads(kind.read_text())["keys"] if isinstance(kind, Path) else None
    rule = HAND.get(kind.stem) if keys else None
    move = (lambda t: clip_pose(keys, t)) if keys else {"walk": walk, "turn": turning, "still": lambda t: (ARMS_DOWN, (0, 0, 0))}[kind]
    hand = "right"
    if rule:  # the hand that comes nearest her chin
        for k in keys:
            m.pose(*move(k["seconds"]), keep=True)
            hand = contact.nearest(m)
            if k["label"] in ("held", "bob, low"):
                break
    m.pose(*move(0.0))
    m.settle(1.5)
    for t in times:
        while step < int(t * 60):
            step += 1
            m.pose(*move(step / 60), keep=True)
            if rule:
                rule(m, hand)
            m.step()
        frames.append((m.R.copy(), m.P.copy()))
    return frames


def one(job):
    (kind, arg, size), (R, P) = job
    m = MODEL[0]
    tall = MODEL[1]
    (m.R, m.P), m.weights = (R, P), {}
    whole = lambda yaw: camera([0, tall / 2, 0], yaw, tall * 3.05)
    if kind in ("walk", "turn"):
        return draw(m, whole(0.55 if kind == "walk" else 0.0), *size)
    if isinstance(kind, Path):
        if kind.stem in FACE:
            m.weights = {FACE[kind.stem]: feeling(json.loads(kind.read_text())["keys"], arg)}
        return draw(m, camera([0, tall * 0.74, 0], 0.3, tall * 1.7), *size)
    head = P[m.bones["head"]]
    if kind == "body":
        return draw(m, whole(arg), *size)
    if kind == "head":
        return draw(m, camera(head + [0, 0.06, 0], arg, 1.45), *size)
    if arg != "neutral":
        m.weights = {arg: 1.0}
    im = draw(m, camera(head + [0, 0.035, 0.02], 0.35, 1.0), *size)
    ImageDraw.Draw(im).text((8, 6), arg, fill="#333344")
    return im


def main() -> None:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("model", type=Path)
    a.add_argument("--out", type=Path, required=True)
    a.add_argument("--design", type=Path)
    a.add_argument("--only", nargs="*", help="views faces arkit turntable walk turn likeness")
    a.add_argument("--clips", type=Path, nargs="*", default=[], help="pose sheets (docs/reports/pose-sheets/*.json) to play on her")
    o = a.parse_args()
    o.out.mkdir(parents=True, exist_ok=True)
    want = set(o.only or ["views", "faces", "arkit", "turntable", "walk", "turn", "likeness"])
    from face import arkit
    around = (0.0, 0.6, np.pi / 2, np.pi)
    jobs = {"views": [("body", y, (480, 1000)) for y in around] + [("head", y, (620, 620)) for y in around], "faces": [("face", f, (420, 420)) for f in FACES],
            "arkit": [("face", f, (240, 240)) for f in arkit()], "turntable": [("body", k / 24 * 2 * np.pi, (300, 620)) for k in range(24)],
            "walk": [("walk", 1 + k / FPS, (330, 620)) for k in range(FPS)], "turn": [("turn", k / 12, (330, 620)) for k in range(42)]}
    jobs = {k: v for k, v in jobs.items() if k in want}
    moves = ["turntable", "walk", "turn"] + [c.stem for c in o.clips]
    jobs |= {c.stem: [(c, k / 12, (440, 520)) for k in range(int(json.loads(c.read_text())["seconds"] * 12) + 6)] for c in o.clips}
    m = Model(o.model)
    MODEL[:] = [m, m.mesh(m.parts[0])[0][:, 1].max() + 0.06]  # before the fork, so each worker has it
    moving = {k: v for k, v in jobs.items() if k not in ("views", "faces", "arkit", "turntable")}
    with ProcessPoolExecutor(mp_context=get_context("fork")) as pool:
        still, *played = pool.map(play, [("still", [0.5])] + [(v[0][0], [j[1] for j in v]) for v in moving.values()])
        played = dict(zip(moving, played))
        done = pool.map(one, [(j, played[name][i] if name in played else still[0]) for name, v in jobs.items() for i, j in enumerate(v)])
        for name, v in jobs.items():
            shots = [next(done) for _ in v]
            if name in moves:
                shots[0].save(o.out / f"{name}.gif", save_all=True, append_images=shots[1:], duration=1000 // {"turntable": 12, "walk": FPS, "turn": 12}.get(name, 12), loop=0)
                sheet(shots[:: max(len(shots) // 8, 1)][:8], 8).save(o.out / f"{name}.png")
            elif name == "views":
                sheet(shots[:4], 4).save(o.out / "body.png"), sheet(shots[4:], 4).save(o.out / "head.png")
            else:
                sheet(shots, {"faces": 4, "arkit": 9}[name]).save(o.out / f"{name}.png")
    if o.design and "likeness" in want and (o.design / "settings.json").exists():
        import drawings
        import likeness
        design, reader = drawings.read(o.design)
        report, shots = likeness.compare(Model(o.model), design, reader)
        likeness.side_by_side(shots).save(o.out / "likeness.png")
        (o.out / "likeness.json").write_text(json.dumps(report, indent=1) + "\n")
        print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
