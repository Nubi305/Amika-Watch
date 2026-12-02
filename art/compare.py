#!/usr/bin/env python3
"""Compare A (layers.py) and B (pose.py) outputs made from the same portrait.

    python art/compare.py --layers art/out/layers --pose art/out/pose

Reads each generator's manifests and report.json; prints a JSON table:
- sharpness at Watch size: mean Laplacian variance of every frame, drawn as the
  runtime draws it, in the watch41 set (and its ratio to the base's own);
- drift: mean absolute pixel difference between consecutive frames outside the
  face box, on the full-resolution frames (A's composites, B's raw THA renders);
- size: bytes of every Watch set and the iPhone set;
- CPU time: model time from report.json (A: inpainting, B: rendering).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402

FACE_CLIPS = ["blink", "talk_a", "talk_i", "talk_u", "talk_e", "talk_o",
              "happy", "sad", "surprised", "thinking", "alert"]


def sharpness(folder: Path) -> dict:
    m = json.loads((folder / "manifest.json").read_text())
    vals = [alive.laplacian_variance(alive.render_frame(folder, m, f)) for f in m["frames"]]
    base = alive.laplacian_variance(alive.load_rgba(folder / m["base"]))
    return {"mean": round(float(np.mean(vals)), 1), "base": round(base, 1),
            "ratio_to_base": round(float(np.mean(vals)) / max(base, 1e-6), 3), "frames": len(vals)}


def sizes(root: Path) -> dict:
    out = {}
    for t in alive.TARGETS:
        f = root / t / "manifest.json"
        if f.is_file():
            out[t] = json.loads(f.read_text())["bytes_total"]
    return out


def drift_layers(root: Path) -> float:
    full = root / "full"
    face = alive.Face.from_json(json.loads((root / "face.json").read_text()))
    base = alive.load_rgba(full / "base.png")
    import layers
    regs = layers.regions(face, ["eyes", "mouth", "brows", "blush"])
    frames = [base]
    for fid, comp in layers.COMPOSE.items():
        im = base
        for lname in sorted(comp, key=lambda n: layers.Z[n]):
            p = full / f"{lname}_{comp[lname]}.png"
            if p.is_file():
                im = alive.composite(im, alive.load_rgba(p), regs[lname].box.x0, regs[lname].box.y0)
        frames += [im, base]
    return alive.drift(frames, face.bbox)


def drift_pose(root: Path) -> float:
    raw = root / "raw"
    face = alive.Face.from_json(json.loads((root / "face.json").read_text()))
    rest = alive.load_rgba(raw / "rest_0.png")
    frames = [rest]
    for c in FACE_CLIPS:
        for p in sorted(raw.glob(f"{c}_*.png")):
            frames += [alive.load_rgba(p), rest]
    return alive.drift(frames, face.bbox)


def main(argv=None) -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--layers", type=Path, default=alive.OUT_DIR / "layers")
    p.add_argument("--pose", type=Path, default=alive.OUT_DIR / "pose")
    p.add_argument("--watch", default="watch41")
    a = p.parse_args(argv)
    table = {}
    for name, root, drift_fn, time_key in (("A_layers", a.layers, drift_layers, "paint_cpu_s"),
                                            ("B_pose", a.pose, drift_pose, "render_cpu_s")):
        if not (root / "report.json").is_file():
            table[name] = "not run"
            continue
        rep = json.loads((root / "report.json").read_text())
        table[name] = {
            f"sharpness_{a.watch}": sharpness(root / a.watch),
            "drift_outside_face": round(drift_fn(root), 3),
            "bytes": sizes(root),
            "model_cpu_s": rep.get(time_key),
            "model_wall_s": rep.get(time_key.replace("cpu", "wall")),
            "device": rep.get("device"),
        }
    print(json.dumps(table, indent=1))
    return 0


if __name__ == "__main__":
    sys.exit(main())
