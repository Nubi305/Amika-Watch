#!/usr/bin/env python3
"""Make base_body.npz: an adult woman's body in a T-pose, from MakeHuman's CC0 base mesh (art/MODEL_SOURCES.md).

Only data files are read from a clone of github.com/makehumancommunity/mpfb2 (LICENSE.ASSETS.md: CC0 1.0); none of
its GPL code is used or run. The head is left out: anime faces are built by face.py. Run once; the result is committed.

    python3 tools/her3d/extract_body.py <mpfb2 clone> tools/her3d/base_body.npz
"""
from __future__ import annotations

import gzip
import json
import sys
from pathlib import Path

import numpy as np

# Macro targets, each at a weight: an adult woman of average build with even proportions.
TARGETS = [
    ("macrodetails/universal-female-young-averagemuscle-averageweight", 0.45),
    ("macrodetails/universal-female-young-averagemuscle-minweight", 0.55),
    ("macrodetails/caucasian-female-young", 0.5),
    ("macrodetails/asian-female-young", 0.5),
    ("macrodetails/proportions/female-young-averagemuscle-averageweight-idealproportions", 0.8),
]
SIDE = {"l": "left", "r": "right"}
BONES = {"pelvis": "hips", "spine_01": "spine", "spine_02": "chest", "spine_03": "upperChest", "neck_01": "neck",
         "head": "head"}
for s, side in SIDE.items():
    BONES |= {f"clavicle_{s}": f"{side}Shoulder", f"upperarm_{s}": f"{side}UpperArm", f"lowerarm_{s}": f"{side}LowerArm",
              f"hand_{s}": f"{side}Hand", f"thigh_{s}": f"{side}UpperLeg", f"calf_{s}": f"{side}LowerLeg",
              f"foot_{s}": f"{side}Foot", f"ball_{s}": f"{side}Toes"}
    for f, name in {"index": "Index", "middle": "Middle", "ring": "Ring", "pinky": "Little"}.items():
        for i, seg in enumerate(["Proximal", "Intermediate", "Distal"], 1):
            BONES[f"{f}_0{i}_{s}"] = f"{side}{name}{seg}"
    for i, seg in enumerate(["Metacarpal", "Proximal", "Distal"], 1):
        BONES[f"thumb_0{i}_{s}"] = f"{side}Thumb{seg}"


def rotation(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """The smallest rotation taking direction a to direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def main(repo: Path, out: Path) -> None:
    data = repo / "src/mpfb/data"
    verts, faces, groups, group = [], [], {}, ""
    for line in (data / "3dobjs/base.obj").read_text().splitlines():
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            verts.append([float(x) for x in p[1:4]])
        elif p[0] == "g":
            group = p[1]
        elif p[0] == "f":
            f = [int(x.split("/")[0]) - 1 for x in p[1:]]
            groups.setdefault(group, set()).update(f)
            if group == "body":
                faces.append(f)
    v = np.array(verts)
    for name, weight in TARGETS:
        for line in gzip.open(data / f"targets/{name}.target.gz", "rt"):
            p = line.split()
            if len(p) == 4 and p[0].isdigit():
                v[int(p[0])] += weight * np.array([float(x) for x in p[1:]])
    v *= 0.1  # decimetres to metres; MakeHuman is already Y up, facing +Z, her left +X
    rig = json.loads((data / "rigs/standard/rig.game_engine.json").read_text())
    rig = rig.get("bones", rig)

    def point(d: dict) -> np.ndarray:
        if d["strategy"] == "CUBE":
            return v[sorted(groups[d["cube_name"]])].mean(axis=0)
        if d["strategy"] == "VERTEX":
            return v[d["vertex_index"]]
        return v[d["vertex_indices"]].mean(axis=0)

    names = list(BONES)
    head = {n: point(rig[n]["head"]) for n in names}
    tail = {n: point(rig[n]["tail"]) for n in names}
    # T-pose: each limb bone's direction is set, children inherit; joints and skin follow.
    want = {}
    for s, x in (("l", 1.0), ("r", -1.0)):
        for b in ("upperarm", "lowerarm", "hand"):
            want[f"{b}_{s}"] = np.array([x, 0, 0])
        want[f"thigh_{s}"] = want[f"calf_{s}"] = np.array([0.0, -1.0, 0.0])
    child = {"upperarm": "lowerarm", "lowerarm": "hand", "hand": "middle_01", "thigh": "calf", "calf": "foot"}
    rot: dict[str, np.ndarray] = {}
    newhead: dict[str, np.ndarray] = {}
    order = sorted(names, key=lambda n: depth(rig, n))
    for n in order:
        parent = rig[n]["parent"]
        pr = rot.get(parent, np.eye(3))
        newhead[n] = newhead[parent] + pr @ (head[n] - head[parent]) if parent in newhead else head[n]
        rot[n] = pr
        base, s = n[:-2], n[-1]
        if n in want:
            d = pr @ (head[f"{child[base]}_{s}"] - head[n])
            rot[n] = rotation(d, want[n]) @ pr
        elif base == "foot":
            rot[n] = np.eye(3)  # soles stay flat
    raw = json.loads((data / "rigs/standard/weights.game_engine.json").read_text())["weights"]
    w = np.zeros((len(v), len(names)))
    for j, n in enumerate(names):
        for i, x in raw.get(n, []):
            w[i, j] = x
    w /= np.maximum(w.sum(axis=1, keepdims=True), 1e-9)
    posed = np.zeros_like(v)
    for j, n in enumerate(names):
        posed += w[:, j:j + 1] * ((v - head[n]) @ rot[n].T + newhead[n])
    # Leave out the head: every vertex above the neck's top.
    top = newhead["head"][1] + 0.012
    use = sorted({i for f in faces for i in f if posed[i, 1] < top or abs(posed[i, 0]) > 0.15})
    index = {old: new for new, old in enumerate(use)}
    kept = [[index[i] for i in f] for f in faces if all(i in index for i in f)]
    used = sorted({i for f in kept for i in f})
    remap = {old: new for new, old in enumerate(used)}
    kept = [[remap[i] for i in f] for f in kept]
    use = [use[i] for i in used]
    p, wb = posed[use], w[use]
    floor = p[:, 1].min()
    p[:, 1] -= floor
    best = np.argsort(-wb, axis=1)[:, :4]
    bw = np.take_along_axis(wb, best, axis=1)
    bw /= bw.sum(axis=1, keepdims=True)
    joints = np.array([newhead[n] for n in names]) - [0, floor, 0]
    np.savez_compressed(out, verts=p.astype(np.float32), quads=np.array(kept, np.uint16),
                        joints=joints.astype(np.float32), bones=np.array([BONES[n] for n in names]),
                        parents=np.array([BONES.get(rig[n]["parent"], "") for n in names]),
                        skin=best.astype(np.uint8), weights=bw.astype(np.float32))
    print(f"{len(p)} vertices, {len(kept)} quads")
    for n, j in zip(names, joints):
        print(f"{BONES[n]:24s} {j.round(3)}")


def depth(rig: dict, n: str) -> int:
    d = 0
    while rig[n]["parent"]:
        n, d = rig[n]["parent"], d + 1
    return d


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
