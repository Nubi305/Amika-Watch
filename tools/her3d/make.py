#!/usr/bin/env python3
"""Her 3D model in one command, offline, on a CPU:

    python3 tools/her3d/make.py --design <folder> --out <file.vrm>

<folder>/design.json holds the palette, proportions and curves (tools/her3d/standin/design.json is the made-up
example). Nothing leaves the machine (offline.py refuses it) and nothing is written outside --out.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline  # noqa: E402

if __name__ == "__main__":  # before any library loads
    offline.lock()

import numpy as np  # noqa: E402

import hair  # noqa: E402
import head_parts  # noqa: E402
import outfit  # noqa: E402
import vrm  # noqa: E402
from face import Head, arkit, expressions  # noqa: E402


def four(W):
    """The four strongest weights of each row, as (joints, weights)."""
    j = np.argsort(-W, axis=1, kind="stable")[:, :4]
    return j, np.take_along_axis(W, j, axis=1)


def chain_weights(p, chains: dict, sk: vrm.Skeleton, root: str, start: float):
    """Weights for hanging things: between the two nearest chains by azimuth, along the joints by height."""
    names = list(chains)
    az = np.array([chains[n]["az"] for n in names])
    W = np.zeros((len(p["t"]), len(sk.names)))
    d = np.abs((p["az"][:, None] - az + np.pi) % (2 * np.pi) - np.pi)
    o = np.argsort(d, axis=1)[:, :2]
    d2 = np.take_along_axis(d, o, axis=1)
    if len(names) == 1:
        o, share = np.c_[o, o], np.tile([1.0, 0.0], (len(d), 1))
    else:
        share = np.stack([d2[:, 1], d2[:, 0]], -1) + 1e-6
        share /= share.sum(axis=1, keepdims=True)
    for c in range(2):
        for k, n in enumerate(names):
            m = o[:, c] == k
            if not m.any():
                continue
            hs = np.asarray(chains[n]["t"], float)[:-1]
            sign = np.sign(hs[1] - hs[0])
            f = np.interp(p["t"][m] * sign, hs * sign, np.arange(len(hs)))
            hang = np.clip((p["t"][m] * sign - (start * sign)) / (abs(hs[0] - start) + 1e-6), 0, 1)
            lo = np.floor(f).astype(int)
            hi = np.minimum(lo + 1, len(hs) - 1)
            ids = np.array([sk[f"{n}_{i + 1}"] for i in range(len(hs))])
            rows = np.flatnonzero(m)
            np.add.at(W, (rows, ids[lo]), share[m, c] * hang * (1 - (f - lo)))
            np.add.at(W, (rows, ids[hi]), share[m, c] * hang * (f - lo))
            W[rows, sk[root]] += share[m, c] * (1 - hang)
    return W


def build(design: dict, out: Path) -> dict:
    pal = design["palette"]
    head, body = Head(design), outfit.Body(design)
    hh = design["head_height"]
    origin = body.J["head"] + np.array([0, design["body"]["chin"], design["body"]["face_forward"]])
    place = lambda p: p * hh + origin

    sk = vrm.Skeleton()
    for b, p, j in zip(body.bones, body.parents, body.j):
        sk.add(b, p or None, j)
    e = design["eye"]
    for side, s in (("left", 1), ("right", -1)):
        p = head.front(np.array([s * e["x"]]), np.array([e["y"]]))[0]
        n = head.normal(p[None])[0]
        sk.add(side + "Eye", "head", place(p - n * 0.30))
    humanoid = list(sk.names)
    hair_chains, skirt_chains = hair.chains(head), outfit.skirt_chains(design)
    for chains, parent, f in ((hair_chains, "head", place), (skirt_chains, "hips", lambda p: p)):
        for name, c in chains.items():
            up = parent
            for i, q in enumerate(f(c["points"])):
                joint = f"{name}_{i + 1}" if i < len(c["points"]) - 1 else f"{name}_end"
                sk.add(joint, up, q)
                up = joint

    parts: list[vrm.Part] = []
    faces = expressions() | arkit()
    hp = head_parts.build(head)
    head_parts.morphs(head, hp, faces)
    for name, p in hp.items():
        n = len(p["verts"])
        parts.append(vrm.Part(name, p["material"], place(p["verts"]), p["tris"], p["normals"], p["uv"], np.tile([sk[p["bone"]], 0, 0, 0], (n, 1)),
                              np.tile([1.0, 0, 0, 0], (n, 1)), {k: d * hh for k, d in p["morphs"].items()}))
    pick = lambda key: {k: c for k, c in hair_chains.items() if k.startswith(key)}
    cap_, back, front, sides = hair.build(head)
    n = len(cap_["verts"])
    parts.append(vrm.Part("HairCap", "haircap", place(cap_["verts"]), cap_["tris"], cap_["normals"], cap_["uv"], np.tile([sk["head"], 0, 0, 0], (n, 1)), np.tile([1.0, 0, 0, 0], (n, 1))))
    for name, p, key, start in (("HairBack", back, "HairBack", 0.40), ("HairFront", front, "HairBang", 0.86), ("HairSide", sides, "HairSide", 0.62)):
        if name == "HairFront":  # only the bangs swing
            p["t"] = np.where(np.abs(np.arctan2(np.sin(p["az"]), np.cos(p["az"]))) < 0.95, p["t"], 1.0)
        j, w = four(chain_weights(p, pick(key), sk, "head", start))
        parts.append(vrm.Part(name, "hair", place(p["verts"]), p["tris"], p["normals"], p["uv"], j, w))
    if design["hair"].get("clip"):
        c = hair.clip(head, design["hair"]["clip"])
        n = len(c["verts"])
        parts.append(vrm.Part("HairClip", "gold", place(c["verts"]), c["tris"], c["normals"], c["uv"], np.tile([sk["head"], 0, 0, 0], (n, 1)), np.tile([1.0, 0, 0, 0], (n, 1))))
    top = outfit.top(body, design)
    clothes = {"Top": top, "Skirt": outfit.skirt(body, design)} | outfit.bands(body, design) | outfit.bow(body, design, top["verts"]) | outfit.skin_parts(body, design)
    for name, p in clothes.items():
        W = p["W"]
        if name == "Skirt":
            W = chain_weights(p, skirt_chains, sk, "hips", 0.0)
        j, w = four(W)
        parts.append(vrm.Part(name, p["material"], p["verts"], p["tris"], p["normals"], p["uv"], j, w))

    M, line = vrm.Material, design["outline"]
    materials = {m.name: m for m in [
        M("skin", texture=head_parts.skin_texture(head, pal), shade=pal["skin_shade"], outline=line, outline_colour=pal["nose_line"]),
        M("paint", texture=head_parts.paint_texture(pal), shade="#ffffff", double_sided=True),
        M("iris", texture=head_parts.iris_texture(pal), shade="#ffffff"),
        M("eyewhite", texture=head_parts.white_texture(pal), shade="#ffffff"),
        M("hair", texture=hair.texture(pal), shade=pal["hair_tint"], outline=line, outline_colour=pal["hair_line"], shift=-0.15),
        M("haircap", texture=hair.texture(pal), shade=pal["hair_tint"], shift=-0.15, double_sided=True),
        M("top", texture=outfit.top_texture(design, pal, body.J), shade=pal["cloth_tint"], outline=line, outline_colour=pal["cloth_line"]),
        M("skirt", texture=outfit.skirt_texture(pal), shade=pal["cloth_tint"], outline=line, outline_colour=pal["skirt_shade"], double_sided=True),
        M("belt", colour=pal["boot"], shade=pal["boot_shade"], outline=line, outline_colour=pal["boot_shade"]),
        M("gold", colour=pal["trim"], shade=pal["boot"], outline=line, outline_colour=pal["boot_shade"], double_sided=True),
        M("cloth", colour=pal["blouse"], shade=pal["blouse_shade"], outline=line, outline_colour=pal["nose_line"]),
        M("ribbon", colour=pal["ribbon"], shade=pal["ribbon_shade"], outline=line, outline_colour=pal["ribbon_shade"]),
        M("stocking", colour=pal["stocking"], shade=pal["blouse_shade"]),
        M("boot", colour=pal["boot"], shade=pal["boot_shade"], outline=line, outline_colour=pal["boot_shade"])]}

    J = body.J
    cap = lambda node, a, b, r: {"node": node, "shape": {"capsule": {"offset": [round(float(x), 5) for x in a], "radius": r, "tail": [round(float(x), 5) for x in b]}}}
    ball = lambda node, a, r: {"node": node, "shape": {"sphere": {"offset": [round(float(x), 5) for x in a], "radius": r}}}
    colliders, legs, upper = [], [], []
    for s in ("left", "right"):
        for bone, tail, r in ((f"{s}UpperLeg", f"{s}LowerLeg", 0.075), (f"{s}LowerLeg", f"{s}Foot", 0.055)):
            legs.append(len(colliders))
            colliders.append(cap(bone, (0, 0, 0), J[tail] - J[bone], r))
    legs.append(len(colliders))
    colliders.append(ball("hips", (0, -0.01, 0.0), 0.135))
    for node, a, b, r in (("upperChest", (-0.055, 0.12, -0.005), (0.055, 0.12, -0.005), 0.085), ("chest", (0, 0.0, 0.0), (0, 0.10, 0.0), 0.095), ("hips", (0, 0.0, -0.005), (0, 0.10, 0.0), 0.12)):
        upper.append(len(colliders))
        colliders.append(cap(node, a, b, r))
    for s in ("left", "right"):
        upper.append(len(colliders))
        colliders.append(cap(f"{s}UpperArm", (0, 0, 0), J[f"{s}LowerArm"] - J[f"{s}UpperArm"], 0.045))
    skull = len(colliders)
    colliders.append({"node": "head", "shape": {"sphere": {"offset": [round(float(x), 5) for x in place(np.array([0, 0.52, head.cz])) - J["head"]], "radius": round(0.36 * hh, 5)}}})
    groups = [{"name": "legs", "colliders": legs}, {"name": "body", "colliders": upper + [skull]}]
    springs = []
    for name, c in {**hair_chains, **skirt_chains}.items():
        cfg = design["springs"]["skirt" if name.startswith("Skirt") else "bangs" if "Bang" in name else "side" if "Side" in name else "back"]
        n = len(c["points"])
        joints = []
        for i in range(n):
            node = f"{name}_{i + 1}" if i < n - 1 else f"{name}_end"
            k = i / max(n - 1, 1)
            joints.append({"node": node, "hitRadius": cfg["radius"], "stiffness": cfg["stiffness"] * (1 - 0.45 * k), "gravityPower": cfg["gravity"],
                           "gravityDir": [0, -1, 0], "dragForce": cfg["drag"]})
        springs.append({"name": name, "joints": joints, "colliderGroups": [0] if name.startswith("Skirt") else [] if "Bang" in name else [1]})
    presets = expressions()
    exp = {k: {"preset": k in presets} | ({"overrideBlink": "block"} if k == "happy" else {}) for k in faces}
    exp |= {k: {} for k in ("neutral", "lookUp", "lookDown", "lookLeft", "lookRight")}
    info = vrm.write(out, design["name"], sk, humanoid, parts, materials, exp, springs, colliders, groups, design["authors"])
    info["parts"] = {p.name: len(p.tris) for p in parts}
    return info


def main() -> None:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--design", type=Path, required=True)
    a.add_argument("--out", type=Path, required=True)
    o = a.parse_args()
    info = build(json.loads((o.design / "design.json").read_text()), o.out)
    print(json.dumps(info))


if __name__ == "__main__":
    main()
