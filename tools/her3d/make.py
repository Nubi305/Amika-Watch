#!/usr/bin/env python3
"""Her 3D model in one command, offline, on a CPU:

    python3 tools/her3d/make.py --design <folder> --out <file.vrm>

<folder> holds front.png, side.png, back.png and settings.json (GUIDE.md says how to fill it in), or one design.json with
every number (tools/her3d/standin is that example, tools/her3d/standin_drawn the drawn one). Nothing leaves the machine (offline.py refuses it) and nothing is written outside --out.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import offline  # noqa: E402

if __name__ == "__main__":  # before any library loads
    offline.lock()
    os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")  # one process a core; more threads only fight

import numpy as np  # noqa: E402

import contact  # noqa: E402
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
    body, hh = outfit.Body(design), design["head_height"]
    origin = body.J["head"] + np.array([0, design["body"]["chin"], design["body"]["face_forward"]])
    # Where the neck's column meets the head, in head units: the underside of the jaw closes inside it.
    neck = [(body.J["head"][2] - 0.030 - origin[2]) / hh, design["body"]["neck_radius"] / hh]
    head = Head(design | {"head": design["head"] | {"neck": neck}})
    fit = outfit.fit(design, body.J)
    if "fit" in design:
        origin = np.array([0, design["fit"]["chin"], origin[2]])
    place = lambda p: p * hh + origin
    J = dict(zip(body.bones, fit(body.j)))
    worn = {"belt": True, "bow": True, "clip": True, "collar": True} | design.get("parts", {})

    top = outfit.top(body, design)
    body_top = top["verts"].copy()
    cloth = fit(body_top)
    skirt = outfit.skirt(body, design)["verts"]
    skirt = skirt if design["skirt"].get("outline") else fit(skirt)

    sk = vrm.Skeleton()
    for b, p, j in zip(body.bones, body.parents, J.values()):
        sk.add(b, p or None, j)
    e = design["eye"]
    for side, s in (("left", 1), ("right", -1)):
        p = head.front(np.array([s * e["x"]]), np.array([e["y"]]))[0]
        n = head.normal(p[None])[0]
        sk.add(side + "Eye", "head", place(p - n * 0.30))
    humanoid = list(sk.names)
    # Where a hand rests on her chin (contact.py): a point on the skin and half a finger out from it, along its normal.
    sk.add(contact.POINT, "head", place(head.chin()[0]))
    sk.add(contact.FINGER, contact.POINT, place(head.chin()[0]))
    lips, cover = contact.before_mouth(head)
    sk.add(contact.MOUTH, "head", place(lips))
    sk.add(contact.COVER, contact.MOUTH, place(cover))
    hair_chains, skirt_chains = hair.chains(head), outfit.skirt_chains(design)
    for chains, parent, f in ((hair_chains, "head", place), (skirt_chains, "hips", lambda p: p)):
        for name, c in chains.items():
            up = parent
            line = f(c["points"])
            if "Side" in name:
                line[:, 2] += hair.drape(line, cloth)
            if "Back" in name:
                line[:, 2] += hair.drape(line, skirt, 0.02, 0.045, behind=True)
            for i, q in enumerate(line):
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
        p["verts"] = place(p["verts"])
        if name == "HairSide":
            for lock in np.split(p["verts"], p["starts"][1:]):  # views: each lock moves in place
                rings = lock.reshape(-1, len(hair.SECTION), 3)
                rings[:, :, 2] += hair.drape(rings.mean(axis=1), cloth)[:, None]
        if name == "HairBack":  # long hair lies over the skirt, not in it; the locks at a little different depths, as they were
            for i, lock in enumerate(np.split(p["verts"], p["starts"][1:])):
                rings = lock.reshape(-1, len(hair.SECTION), 3)
                rings[:, :, 2] += hair.drape(rings.mean(axis=1), skirt, 0.014 + 0.012 * (i * 0.618 % 1), 0.045, behind=True)[:, None]
        parts.append(vrm.Part(name, "hair", p["verts"], p["tris"], p["normals"], p["uv"], j, w))
    if worn["clip"] and design["hair"].get("clip"):
        c = hair.clip(head, design["hair"]["clip"])
        n = len(c["verts"])
        parts.append(vrm.Part("HairClip", "gold", place(c["verts"]), c["tris"], c["normals"], c["uv"], np.tile([sk["head"], 0, 0, 0], (n, 1)), np.tile([1.0, 0, 0, 0], (n, 1))))
    clothes = {"Top": top, "Skirt": outfit.skirt(body, design)} | outfit.bands(body, design) | outfit.bow(body, design, top["verts"]) | outfit.skin_parts(body, design)
    sk.heads[sk[contact.FINGER]] = place(head.chin()[0]) + head.chin()[1] * contact.finger(J, fit(clothes["HandRight"]["verts"]))
    if design["outfit"].get("legs"):
        clothes = {k: p for k, p in (clothes | outfit.drawn_legs(design, J, body.bones)).items() if p}
    clothes = {k: p for k, p in clothes.items() if all(on or not k.lower().startswith(part) for part, on in worn.items())}
    for name, p in clothes.items():
        if not (name == "Skirt" and design["skirt"].get("outline") or p.get("drawn")):
            p["verts"] = fit(p["verts"])
        if name == "Belt":
            outfit.over(p, next(x.verts for x in parts if x.name == "Top"), skirt.reshape(design["skirt"]["rows"], -1, 3))
        W = p["W"]
        if name == "Top":  # seen edge-on beside the collar, the shoulder's far side would show as a dark scrap of outline
            c = body_top[p["tris"]].mean(axis=1)
            bare = (np.abs(c[:, 0]) < 0.13) & (c[:, 1] > 1.262)
            j, w = four(W)
            parts.append(vrm.Part("TopYoke", "yoke", p["verts"], p["tris"][bare], p["normals"], p["uv"], j, w))
            p["tris"] = p["tris"][~bare]
        if name == "Skirt":
            W = chain_weights(p, skirt_chains, sk, "hips", 0.0)
        j, w = four(W)
        parts.append(vrm.Part(name, p["material"], p["verts"], p["tris"], p["normals"], p["uv"], j, w))

    M, line = vrm.Material, design["outline"]
    materials = {m.name: m for m in [
        M("skin", texture=head_parts.skin_texture(head, pal), shade=head_parts.tint(pal["skin"], pal["skin_shade"]), toony=0.72, outline=line, outline_colour=pal["nose_line"]),
        M("paint", texture=head_parts.paint_texture(pal), shade="#ffffff", double_sided=True),
        M("iris", texture=head_parts.iris_texture(pal), shade="#ffffff"),
        M("eyewhite", texture=head_parts.white_texture(pal), shade="#ffffff"),
        M("hair", texture=hair.texture(pal), shade=pal["hair_tint"], outline=line, outline_colour=pal["hair_line"], shift=-0.15),
        M("haircap", texture=hair.texture(pal), shade=pal["hair_tint"], shift=-0.15, double_sided=True),
        M("top", texture=design.get("images", {}).get("top") or outfit.top_texture(design, pal, body.J), shade=pal["cloth_tint"], outline=line, outline_colour=pal["cloth_line"]),
        M("yoke", texture=design.get("images", {}).get("top") or outfit.top_texture(design, pal, body.J), shade=pal["cloth_tint"], double_sided=True),
        M("skirt", texture=outfit.skirt_texture(pal, design["skirt"].get("rows_colour")), shade=pal["cloth_tint"], outline=line, outline_colour=pal["skirt_shade"], double_sided=True),
        M("belt", colour=pal.get("belt", pal["boot"]), shade=pal.get("belt_shade", pal["boot_shade"]), outline=line, outline_colour=pal["boot_shade"]),
        M("gold", colour=pal["trim"], shade=pal["boot"], outline=line, outline_colour=pal["boot_shade"], double_sided=True),
        M("cloth", colour=pal["blouse"], shade=pal["blouse_shade"], outline=line, outline_colour=pal["nose_line"]),
        M("ribbon", colour=pal["ribbon"], shade=pal["ribbon_shade"], outline=line, outline_colour=pal["ribbon_shade"]),
        M("stocking", colour=pal["stocking"], shade=pal["blouse_shade"]),
        M("boot", texture=outfit.boot_texture(pal, design["outfit"].get("shoe")), shade=head_parts.tint(pal["boot"], pal["boot_shade"]), outline=line, outline_colour=pal["boot_shade"])]}

    cap = lambda node, a, b, r: {"node": node, "shape": {"capsule": {"offset": [round(float(x), 5) for x in a], "radius": r, "tail": [round(float(x), 5) for x in b]}}}
    ball = lambda node, a, r: {"node": node, "shape": {"sphere": {"offset": [round(float(x), 5) for x in a], "radius": r}}}
    colliders, legs, upper, bars = [], [], [], []
    for s in ("left", "right"):
        for bone, tail, r in ((f"{s}UpperLeg", f"{s}LowerLeg", 0.075), (f"{s}LowerLeg", f"{s}Foot", 0.055)):
            legs.append(len(colliders))
            colliders.append(cap(bone, (0, 0, 0), J[tail] - J[bone], r))
        # A step pushes the knee and the thigh above it far forward, between the skirt's chains: these are wide enough to meet one.
        for down, r in ((0.55, 0.10), (0.80, 0.11), (1.0, 0.115)):
            legs.append(len(colliders))
            colliders.append(ball(f"{s}UpperLeg", (J[f"{s}LowerLeg"] - J[f"{s}UpperLeg"]) * down, r))
        # Behind her the skirt hangs between the legs, and slid off a ball round the trailing shin: these bars lie across it.
        out_, in_ = np.array([0.05 if s == "left" else -0.05, 0, 0]), np.array([-0.15 if s == "left" else 0.15, 0, 0])
        for down in (0.0, 0.2, 0.4, 0.6):
            legs.append(len(colliders))
            bars.append(len(colliders))
            at = (J[f"{s}Foot"] - J[f"{s}LowerLeg"]) * down
            colliders.append(cap(f"{s}LowerLeg", at + out_, at + in_, 0.09))
    legs.append(len(colliders))
    colliders.append(ball("hips", (0, -0.01, 0.0), 0.135))
    for node, a, b, r in (("upperChest", (-0.055, 0.12, -0.005), (0.055, 0.12, -0.005), 0.075), ("chest", (0, 0.0, 0.0), (0, 0.10, 0.0), 0.088), ("hips", (0, 0.0, 0.0), (0, 0.10, 0.0), 0.105)):
        upper.append(len(colliders))
        colliders.append(cap(node, a, b, r))
    for s in ("left", "right"):
        upper.append(len(colliders))
        colliders.append(cap(f"{s}UpperArm", (0, 0, 0), J[f"{s}LowerArm"] - J[f"{s}UpperArm"], 0.045))
    # What long hair lies on: bars across her back and down the back of the skirt, just under the hair as drawn. Its springs
    # are led by gravity, so without them it would fall into her.
    rest = []
    hips = J["hips"]
    line = np.array(sorted(((v[1], v[2]) for v in skirt if v[2] < 0 and abs(v[0]) < 0.04)))
    low = min(sk.heads[sk[f"{n}_end"]][1] for n in hair_chains if "Back" in n) - 0.05
    for y in np.arange(J["spine"][1], max(low, 0.05), -0.09):
        near = line[np.abs(line[:, 0] - y) < 0.05]
        if len(near):
            rest.append(len(colliders))
            z = near[:, 1].min() + 0.075
            colliders.append(cap("hips", np.array([-0.09, y, z]) - hips, np.array([0.09, y, z]) - hips, 0.075))
    for bone, up, wide in (("upperChest", 0.10, 0.10), ("upperChest", 0.0, 0.10), ("chest", 0.0, 0.08), ("spine", 0.0, 0.07)):
        y = J[bone][1] + up
        back = cloth[(np.abs(cloth[:, 1] - y) < 0.03) & (np.abs(cloth[:, 0]) < 0.08), 2]
        if len(back):
            rest.append(len(colliders))
            at = np.array([0, y, back.min() + 0.075]) - J[bone]
            colliders.append(cap(bone, at - [wide, 0, 0], at + [wide, 0, 0], 0.075))
    # Her arms hang beside the long hair: thick, and with a wall on the outside (up, as they are drawn), or it swings round them.
    for s in ("left", "right"):
        for bone, end, share in (("UpperArm", "LowerArm", 1), ("LowerArm", "Hand", 1), ("Hand", "Hand", 0)):
            along = (J[f"{s}{end}"] - J[f"{s}{bone}"]) if share else (J[f"{s}Hand"] - J[f"{s}LowerArm"]) * 0.45
            for up in (0.0, 0.075):
                rest.append(len(colliders))
                colliders.append(cap(f"{s}{bone}", np.array([0, up, 0]), along + [0, up, 0], 0.060))
    # The side locks hang in front of her shoulders: bars across her front, behind the locks as drawn, keep them there.
    chest, shoulder = [], J["leftUpperArm"][1]
    locks = np.array([sk.heads[sk[j]] for j in sk.names if j.startswith("HairSide")])
    for up, wide in ((0.01, 0.17), (-0.06, 0.13), (-0.13, 0.10)):
        near = locks[np.abs(locks[:, 1] - shoulder - up) < 0.08]
        if len(near):
            chest.append(len(colliders))
            at = np.array([0, shoulder + up, near[:, 2].min() - 0.074]) - J["upperChest"]
            colliders.append(cap("upperChest", at - [wide, 0, 0], at + [wide, 0, 0], 0.06))
    skull = len(colliders)
    colliders.append({"node": "head", "shape": {"sphere": {"offset": [round(float(x), 5) for x in place(np.array([0, 0.52, head.cz])) - J["head"]], "radius": round(0.36 * hh, 5)}}})
    groups = [{"name": "legs", "colliders": legs}, {"name": "body", "colliders": upper + [skull]}, {"name": "hair rests on", "colliders": rest}, {"name": "head", "colliders": [skull]}, {"name": "chest", "colliders": chest}]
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
        springs.append({"name": name, "joints": joints, "colliderGroups": [0] if name.startswith("Skirt") else [3] if "Bang" in name else [0, 1, 2] if "Back" in name else [4]})
    # As drawn, nothing touches: a collider that already pushes at rest would hold the skirt or the hair off its shape.
    for i, c in enumerate(colliders):
        (kind, shape), = c["shape"].items()
        start = J[c["node"]] + shape["offset"]
        along = (J[c["node"]] + shape["tail"] - start) if kind == "capsule" else np.zeros(3)
        for s in springs:
            if any(i in groups[g]["colliders"] for g in s["colliderGroups"]):
                for joint in s["joints"][1:]:
                    q = sk.heads[sk[joint["node"]]] - start
                    gap = np.linalg.norm(q - along * np.clip(q @ along / max(along @ along, 1e-9), 0, 1)) - joint["hitRadius"] - (0.033 if i in bars else 0.003)  # room behind the legs for the skirt to swing
                    shape["radius"] = round(float(max(min(shape["radius"], gap), 0.01)), 5)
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
    a.add_argument("--untuned", action="store_true", help="skip the spring search (about a minute on four cores)")
    o = a.parse_args()
    if (o.design / "design.json").exists():
        design = json.loads((o.design / "design.json").read_text())
    else:
        import drawings
        design = drawings.read(o.design)[0]
    info = build(design, o.out)
    if not o.untuned:
        import render
        import tune
        tune.rewrite(o.out, tune.search(render.Model(o.out)))
        info["springs"] = [f"{name} {axis}" for name, axis, c in tune.measure(render.Model(o.out)) if not tune.passes(c, name)]
    print(json.dumps(info))


if __name__ == "__main__":
    main()
