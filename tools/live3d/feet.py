#!/usr/bin/env python3
"""Her feet before and after the legs were solved (MotionLegs.swift): the numbers, and her lower half side by side.

    feet.py standin.vrm BEFORE.json AFTER.json OUT
        both dumps from springcheck --dump-motion FILE.json standin.vrm (BEFORE's code took no model)
"""
from __future__ import annotations

import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
from author import SIGN, curled, film, shot  # noqa: E402
from figure import Figure  # noqa: E402
from motion_import import FPS, joints_at  # noqa: E402
from motion_judge import SEEDS, formula  # noqa: E402
from pose_sheet import turns_at  # noqa: E402

FEET = ("leftFoot", "rightFoot", "leftToes", "rightToes")
SHOWN = 7
LOW = dict(size=(480, 560), middle=(0.0, 0.42), tall=1.0, smooth=1)


def feet(clip):
    """Every foot joint each frame (frames, 4, 3), metres."""
    pos, _ = joints_at(clip.rot, clip.hips)
    return np.stack([pos[j] for j in FEET], 1)


def slide(clip):
    """(95th percentile and most of the fastest foot joint, cm/s; the farthest one gets from where it stood, cm)."""
    p = feet(clip)
    v = np.linalg.norm(np.diff(p, axis=0), axis=-1).max(1) * FPS * 100
    return np.percentile(v, 95), v.max(), np.linalg.norm(p - p[0], axis=-1).max() * 100


def main(argv):
    if len(argv) != 5:
        print(__doc__)
        return 2
    model, out = argv[1], Path(argv[4])
    out.mkdir(parents=True, exist_ok=True)
    mi.use_body(Figure(model).joints)
    sides = {}
    for label, path in (("before", argv[2]), ("after", argv[3])):
        tracks = {t["name"]: t for t in json.loads(Path(path).read_text())}
        sides[label] = {(k, s): formula(tracks[f"{k}/{s}"], label) for k in ("idle", "thinking", "talking") for s in SEEDS}
    print("| motion | | p95 cm/s | max cm/s | farthest cm |\n|---|---|---|---|---|")
    for kind in ("idle", "thinking", "talking"):
        for label, runs in sides.items():
            m = np.array([slide(runs[kind, s]) for s in SEEDS])
            print(f"| {kind} | {label} | {m[:, 0].mean():.2f} | {m[:, 1].max():.2f} | {m[:, 2].max():.2f} |")
    clips = [(label, runs["idle", SHOWN]) for label, runs in sides.items()]
    for _, c in clips:
        c.source["fingers"] = curled({s: np.full(len(c.rot), 18.0) for s in SIGN})
    # The two frames where the old feet are farthest apart, with a line down where each ankle stands at first.
    p = feet(clips[0][1])[:, 0]
    keys = sorted((int(np.argmin(p[:, 0])), int(np.argmax(p[:, 0]))))
    w, h = LOW["size"]
    img = Image.new("RGB", (w * 4, h + 30), "white")
    d = ImageDraw.Draw(img)
    for i, (label, c) in enumerate(clips):
        for j, k in enumerate(keys):
            x0 = w * (2 * i + j)
            img.paste(shot(model, turns_at(c, k), c.hips[k], 0, LOW), (x0, 30))
            d.text((x0 + 8, 5), f"{label}, {k / FPS:.1f} s", fill="black", font=ImageFont.load_default(18))
            for x in feet(clips[1][1])[0, :2, 0]:
                at = x0 + w / 2 + (x - LOW["middle"][0]) * h / LOW["tall"]
                d.line([(at, 30 + h * 0.8), (at, 30 + h)], fill=(220, 30, 30), width=1)
    img.save(out / "feet.png", optimize=True)
    start = max(0, keys[0] - 6 * FPS)
    cut = [(label, mi.Clip(c.name, c.rot[start:start + 20 * FPS], c.hips[start:start + 20 * FPS], loops=False)) for label, c in clips]
    for _, c in cut:
        c.source["fingers"] = curled({s: np.full(len(c.rot), 18.0) for s in SIGN})
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        film(pool, model, cut, out / "feet.mp4", 15, LOW)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
