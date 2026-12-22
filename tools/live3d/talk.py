#!/usr/bin/env python3
"""Her saying one recorded line, before and after a change to how she moves: a video of both side by side with the line's
sound and nothing to say which is which, and the numbers (docs/briefs/motion-clips.md).

    talk.py standin.vrm LINE.wav LEFT.json RIGHT.json OUT.mp4 [SEED] [SECONDS]
        both dumps from springcheck --dump-talk LINE.json FILE.json standin.vrm
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
from beats import deepest, fingers  # noqa: E402
from figure import Figure  # noqa: E402
from motion_import import B, BONES, FPS, joints_at  # noqa: E402
from motion_judge import formula  # noqa: E402

FACE = ("blink", "aa", "ih", "ou", "ee", "oh", "happy", "sad", "surprised", "relaxed", "angry")
HEAD_START = 0.5  # SpokenLine.headStart: the sound starts this long after the dump does
#: A wrist slower than this is resting, m/s.
STILL = 0.04
#: Where a foot turns when its heel comes up, from the ankle (MotionLegs.toes); a point this near its lowest is down, m.
TOES, DOWN = (0.0, -0.05, 0.12), 0.0003
BOX = dict(size=(540, 960), middle=(0.0, 0.83), tall=1.72, smooth=1)


def held(track, k):
    """{side: (curl, together, point)} at frame `k`; a dump from before she had fingers holds them as the model does."""
    f = track["fingers"][k] if track.get("fingers") else [0] * 6
    return {"left": f[:3], "right": f[3:]}


def turns(figure, track, clip, k):
    return {b: clip.rot[k, B[b]] for b in BONES} | fingers(figure, held(track, k))


def numbers(figure, track):
    """Hand in hand; how much of the time both hands rest and each moves; the feet: how fast one goes while it is on the
    floor, the highest one is lifted; how far her hips go side to side, and the knees."""
    clip = formula(track, track["name"])
    pos, turned = joints_at(clip.rot, clip.hips)
    # The wrists against her chest, so her whole body swaying is not a gesture.
    v = {s: np.linalg.norm(np.diff(pos[s + "Hand"] - pos["chest"], axis=0), axis=-1) * FPS for s in ("left", "right")}
    out = {"hand in hand mm": 1000 * deepest(figure, clip, lambda k: turns(figure, track, clip, k)).max(),
           "both hands still %": 100 * np.mean((v["left"] < STILL) & (v["right"] < STILL)),
           "both hands moving %": 100 * np.mean((v["left"] > STILL) & (v["right"] > STILL))}
    slide, lift = 0.0, 0.0
    for side in ("left", "right"):
        heel = pos[side + "Foot"]
        # A step turns on the toes, so the heel and the toes each count while they are down themselves.
        for p in (heel, heel + mi.q_act(turned[side + "Foot"], np.array(TOES))):
            up = p[:, 1] - np.percentile(p[:, 1], 5)
            speed = np.linalg.norm(np.diff(p[:, [0, 2]], axis=0), axis=-1) * FPS * 100
            slide, lift = max(slide, speed[np.maximum(up[1:], up[:-1]) < DOWN].max(initial=0)), max(lift, up.max() * 100)
    return out | {"foot on the floor cm/s": slide, "foot lifted cm": lift, "hips side to side cm": np.ptp(clip.hips[:, 0]) * 100}


def shot(model, track, k, kept={}):  # noqa: B006 - a worker keeps the figure it has read
    if model not in kept:
        kept[model] = Figure(model)
        mi.use_body(kept[model].joints)
    one = dict(track, frames=[track["frames"][0]])
    clip = formula(one, "frame")
    face = dict(zip(FACE, track["face"][0])) if track.get("face") else None
    return kept[model].draw(turns(kept[model], one, clip, 0), clip.hips[0], face=face, **BOX)


def film(model, sound, tracks, path, seconds=None):
    n = min(len(t["frames"]) for t in tracks)
    if seconds:
        n = min(n, int(seconds * FPS))
    w, h = BOX["size"]
    one = lambda t, k: {"name": "", "frames": [t["frames"][k]], "playing": [""],  # noqa: E731
                        "fingers": [t["fingers"][k]] if t.get("fingers") else None, "face": [t["face"][k]] if t.get("face") else None}
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        jobs = [[pool.submit(shot, model, one(t, k), 0) for t in tracks] for k in range(n)]
        out = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w * len(tracks)}x{h}",
                                "-r", str(FPS), "-i", "-", "-itsoffset", str(HEAD_START), "-i", str(sound), "-c:v", "libx264", "-pix_fmt", "yuv420p",
                                "-crf", "25", "-preset", "slow", "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart", str(path)],
                               stdin=subprocess.PIPE)
        for pair in jobs:
            img = Image.new("RGB", (w * len(tracks), h))
            for i, job in enumerate(pair):
                img.paste(job.result(), (w * i, 0))
            out.stdin.write(img.tobytes())
        out.stdin.close()
        if out.wait():
            raise RuntimeError("ffmpeg failed")


def main(argv):
    if len(argv) < 6:
        print(__doc__)
        return 2
    model, sound, out = argv[1], argv[2], Path(argv[5])
    seed = argv[6] if len(argv) > 6 else "7"
    figure = Figure(model)
    mi.use_body(figure.joints)
    sides = [json.loads(Path(p).read_text()) for p in argv[3:5]]
    for label, tracks in zip(("left", "right"), sides):
        rows = [numbers(figure, t) for t in tracks]
        print(f"{label}: " + "; ".join(f"{k} " + " ".join(f"{r[k]:.1f}" for r in rows) for k in rows[0]))
    out.parent.mkdir(parents=True, exist_ok=True)
    film(model, sound, [next(t for t in tracks if t["name"] == f"line/{seed}") for tracks in sides], out,
         float(argv[7]) if len(argv) > 7 else None)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
