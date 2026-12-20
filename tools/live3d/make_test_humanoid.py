#!/usr/bin/env python3
"""The 3D track's placeholder model: a simple test humanoid, written as a VRM 1.0 file (docs/briefs/live-3d.md).

Her own 3D model and textures are private (D-009): never committed, never in tests, loaded at run time from the art
pack the person imports. The repository and the tests get this one instead. Every vertex comes from this script, so
the file's license is ours to set (art/MOTION_SOURCES.md records it); nothing in it is copied from another model.

What it holds, so the runtime has everything to drive:
  - the VRM 1.0 humanoid skeleton (hips to toes, both arms to the hands, neck, head, eyes) in the spec's rest pose
    (T-pose, facing +Z, every joint's local rotation the identity);
  - a body mesh built from tapered prisms, each part skinned to one bone; a skirt skinned across four spring chains;
  - a face mesh skinned to the head, with morph targets for blink, the five vowels (aa ih ou ee oh) and four
    emotions (happy, sad, surprised, relaxed), bound to the VRM expression presets;
  - MToon materials (VRMC_materials_mtoon 1.0) with flat colours, no textures;
  - spring chains for hair (back, left, right) and skirt (front, back, left, right), with colliders on the legs,
    hips and chest (VRMC_springBone 1.0).

With --rig it writes the test rig instead (TestRig.vrm): the same body made the way VRoid exports models, for the
tests and Debug builds that need one (it replaces pixiv's sample, which was not made-up test data; review-52, D-009):
every human bone rests at its own skewed local rotation (not normalized), the springs are loose until the spring tuner
tunes them, and all 18 VRM 1.0 expression presets are there (the four look presets bind nothing: it looks with its eye
bones).

Deterministic: the same script writes the same bytes (test_make_test_humanoid.py checks both committed files).

    python3 tools/live3d/make_test_humanoid.py tools/live3d/TestHumanoid.vrm
    python3 tools/live3d/make_test_humanoid.py --rig tools/live3d/TestRig.vrm
"""
from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

# glTF constants
FLOAT, USHORT, UINT = 5126, 5123, 5125
ARRAY_BUFFER, ELEMENT_ARRAY_BUFFER = 34962, 34963

LICENSE_URL = "https://vrm.dev/licenses/1.0/"

# The skeleton: name -> (parent, world position in metres). VRM 1.0 rest pose: T-pose, facing +Z, her left is +X.
JOINTS: list[tuple[str, str | None, tuple[float, float, float]]] = [
    ("hips", None, (0.0, 0.86, 0.0)),
    ("spine", "hips", (0.0, 0.96, 0.0)),
    ("chest", "spine", (0.0, 1.08, 0.0)),
    ("upperChest", "chest", (0.0, 1.19, 0.0)),
    ("neck", "upperChest", (0.0, 1.31, 0.0)),
    ("head", "neck", (0.0, 1.38, 0.0)),
    ("leftEye", "head", (0.032, 1.465, 0.075)),
    ("rightEye", "head", (-0.032, 1.465, 0.075)),
    ("leftShoulder", "upperChest", (0.03, 1.28, 0.0)),
    ("leftUpperArm", "leftShoulder", (0.15, 1.28, 0.0)),
    ("leftLowerArm", "leftUpperArm", (0.39, 1.28, 0.0)),
    ("leftHand", "leftLowerArm", (0.61, 1.28, 0.0)),
    ("rightShoulder", "upperChest", (-0.03, 1.28, 0.0)),
    ("rightUpperArm", "rightShoulder", (-0.15, 1.28, 0.0)),
    ("rightLowerArm", "rightUpperArm", (-0.39, 1.28, 0.0)),
    ("rightHand", "rightLowerArm", (-0.61, 1.28, 0.0)),
    ("leftUpperLeg", "hips", (0.08, 0.82, 0.0)),
    ("leftLowerLeg", "leftUpperLeg", (0.08, 0.46, 0.0)),
    ("leftFoot", "leftLowerLeg", (0.08, 0.08, 0.0)),
    ("leftToes", "leftFoot", (0.08, 0.02, 0.1)),
    ("rightUpperLeg", "hips", (-0.08, 0.82, 0.0)),
    ("rightLowerLeg", "rightUpperLeg", (-0.08, 0.46, 0.0)),
    ("rightFoot", "rightLowerLeg", (-0.08, 0.08, 0.0)),
    ("rightToes", "rightFoot", (-0.08, 0.02, 0.1)),
]
HUMAN_BONES = [name for name, _, _ in JOINTS]

# Spring chains: name -> list of (joint name, world position); the first joint's parent is given separately.
HAIR_CHAINS = {
    "hairBack": ("head", [(0.0, 1.56, -0.07), (0.0, 1.44, -0.12), (0.0, 1.29, -0.13), (0.0, 1.14, -0.13), (0.0, 1.0, -0.12)]),
    "hairLeft": ("head", [(0.08, 1.52, 0.02), (0.1, 1.42, 0.01), (0.105, 1.3, 0.0), (0.105, 1.19, 0.0)]),
    "hairRight": ("head", [(-0.08, 1.52, 0.02), (-0.1, 1.42, 0.01), (-0.105, 1.3, 0.0), (-0.105, 1.19, 0.0)]),
}
SKIRT_CHAINS = {
    "skirtFront": ("hips", [(0.0, 0.9, 0.09), (0.0, 0.76, 0.13), (0.0, 0.62, 0.17), (0.0, 0.5, 0.2)]),
    "skirtBack": ("hips", [(0.0, 0.9, -0.09), (0.0, 0.76, -0.13), (0.0, 0.62, -0.17), (0.0, 0.5, -0.2)]),
    "skirtLeft": ("hips", [(0.13, 0.9, 0.0), (0.17, 0.76, 0.0), (0.21, 0.62, 0.0), (0.24, 0.5, 0.0)]),
    "skirtRight": ("hips", [(-0.13, 0.9, 0.0), (-0.17, 0.76, 0.0), (-0.21, 0.62, 0.0), (-0.24, 0.5, 0.0)]),
}

# Flat MToon colours: (base RGBA, shade RGB), linear.
MATERIALS = {
    "skin": ((0.98, 0.82, 0.72, 1.0), (0.86, 0.6, 0.55)),
    "dress": ((0.42, 0.55, 0.86, 1.0), (0.24, 0.3, 0.56)),
    "hair": ((0.36, 0.22, 0.2, 1.0), (0.2, 0.11, 0.12)),
    "shoes": ((0.25, 0.22, 0.28, 1.0), (0.12, 0.1, 0.14)),
    "face": ((0.18, 0.12, 0.14, 1.0), (0.1, 0.06, 0.08)),
}

# Expression presets -> morph target names on the face mesh.
EXPRESSIONS = ["blink", "aa", "ih", "ou", "ee", "oh", "happy", "sad", "surprised", "relaxed"]
# The rig's extra morph targets; with these and the five that bind nothing (neutral and the four looks), all 18 presets.
RIG_EXTRA = ["angry", "blinkLeft", "blinkRight"]
RIG_UNBOUND = ["neutral", "lookUp", "lookDown", "lookLeft", "lookRight"]


def q_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
            aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz)


def q_conj(q):
    return (-q[0], -q[1], -q[2], q[3])


def q_rotate(q, v):
    x, y, z, _ = q_mul(q_mul(q, (v[0], v[1], v[2], 0.0)), q_conj(q))
    return (x, y, z)


def q_axis(axis, degrees):
    a = norm(axis)
    h = math.radians(degrees) / 2
    return (a[0] * math.sin(h), a[1] * math.sin(h), a[2] * math.sin(h), math.cos(h))


def rig_rest(i):
    """The rig's world rest rotation for the i-th human bone: skewed, as VRoid's J_Bip bones are, each its own."""
    return q_axis((math.sin(1.3 * i + 0.4), math.cos(0.7 * i + 1.1), math.sin(0.5 * i + 2.0)), 12 + (i * 29) % 47)


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def norm(a):
    n = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    return (0.0, 1.0, 0.0) if n == 0 else (a[0] / n, a[1] / n, a[2] / n)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def r6(v):
    """Rounds every coordinate, so the bytes don't depend on the platform's last float bit."""
    return tuple(round(x, 6) for x in v)


class Part:
    """One primitive's vertex streams, built up piece by piece."""

    def __init__(self):
        self.pos: list[tuple] = []
        self.nrm: list[tuple] = []
        self.uv: list[tuple] = []
        self.joints: list[tuple] = []
        self.weights: list[tuple] = []
        self.idx: list[int] = []

    def vertex(self, p, n, joints, weights, uv=(0.5, 0.5)):
        self.pos.append(r6(p))
        self.nrm.append(r6(norm(n)))
        self.uv.append(uv)
        j = list(joints) + [0] * (4 - len(joints))
        w = list(weights) + [0.0] * (4 - len(weights))
        total = sum(w)
        self.joints.append(tuple(j))
        self.weights.append(tuple(round(x / total, 6) for x in w))
        return len(self.pos) - 1

    def prism(self, a, b, ra, rb, joint, sides=10, cap=True, flat=1.0):
        """A tapered prism from `a` (radius ra) to `b` (radius rb), skinned wholly to `joint`. `flat` squashes it
        front to back (a torso is wider than it is deep)."""
        axis = norm(sub(b, a))
        ref = (0.0, 0.0, 1.0) if abs(axis[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = norm(cross(axis, ref))
        v = norm(cross(axis, u))
        ring_a, ring_b = [], []
        for i in range(sides):
            t = 2 * math.pi * i / sides
            d = add(scale(u, math.cos(t)), scale(v, math.sin(t) * flat))
            ring_a.append(self.vertex(add(a, scale(d, ra)), d, [joint], [1.0]))
            ring_b.append(self.vertex(add(b, scale(d, rb)), d, [joint], [1.0]))
        for i in range(sides):
            k = (i + 1) % sides
            self.idx += [ring_a[i], ring_a[k], ring_b[k], ring_a[i], ring_b[k], ring_b[i]]
        if cap:
            for ring, centre, n, flip in ((ring_a, a, scale(axis, -1), True), (ring_b, b, axis, False)):
                c = self.vertex(centre, n, [joint], [1.0])
                for i in range(sides):
                    k = (i + 1) % sides
                    self.idx += [c, ring[k], ring[i]] if flip else [c, ring[i], ring[k]]

    def ellipsoid(self, centre, radii, joint, rings=12, segments=16):
        grid = []
        for r in range(rings + 1):
            phi = math.pi * r / rings
            row = []
            for s in range(segments):
                theta = 2 * math.pi * s / segments
                n = (math.sin(phi) * math.sin(theta), math.cos(phi), math.sin(phi) * math.cos(theta))
                p = add(centre, (n[0] * radii[0], n[1] * radii[1], n[2] * radii[2]))
                row.append(self.vertex(p, n, [joint], [1.0]))
            grid.append(row)
        for r in range(rings):
            for s in range(segments):
                k = (s + 1) % segments
                a, b, c, d = grid[r][s], grid[r][k], grid[r + 1][k], grid[r + 1][s]
                self.idx += [a, d, c, a, c, b]


def build(rig=False):
    """Returns the glTF JSON and its binary chunk."""
    nodes: list[dict] = []
    index: dict[str, int] = {}
    world: dict[str, tuple] = {}
    turn: dict[str, tuple] = {}  # each node's world rest rotation (the identity but in the rig)

    def node(name, parent, pos, rest=(0.0, 0.0, 0.0, 1.0)):
        local = pos if parent is None else q_rotate(q_conj(turn[parent]), sub(pos, world[parent]))
        index[name] = len(nodes)
        world[name] = pos
        turn[name] = rest
        nodes.append({"name": name, "translation": list(r6(local))})
        if rig and parent is not None:
            nodes[-1]["rotation"] = list(r6(q_mul(q_conj(turn[parent]), rest)))
        if parent is not None:
            nodes[index[parent]].setdefault("children", []).append(index[name])

    node("Root", None, (0.0, 0.0, 0.0))
    for i, (name, parent, pos) in enumerate(JOINTS):
        node(name, parent or "Root", pos, rig_rest(i) if rig else (0.0, 0.0, 0.0, 1.0))
    chain_joints: dict[str, list[str]] = {}
    for chains in (HAIR_CHAINS, SKIRT_CHAINS):
        for chain, (parent, points) in chains.items():
            names = []
            for k, p in enumerate(points):
                n = f"{chain}{k}"
                node(n, parent if k == 0 else names[-1], p)
                names.append(n)
            chain_joints[chain] = names
    skin_joints = [n for n in index if n != "Root"]
    joint_slot = {n: i for i, n in enumerate(skin_joints)}

    def J(name):
        return joint_slot[name]

    parts = {m: Part() for m in ("skin", "dress", "hair", "shoes")}
    w = world
    # Torso: the dress top over the chest, skin at the neck.
    parts["dress"].prism(w["hips"], w["spine"], 0.13, 0.12, J("hips"), flat=0.7)
    parts["dress"].prism(w["spine"], w["chest"], 0.12, 0.13, J("spine"), flat=0.7)
    parts["dress"].prism(w["chest"], w["upperChest"], 0.13, 0.135, J("chest"), flat=0.72)
    parts["dress"].prism(w["upperChest"], w["neck"], 0.135, 0.07, J("upperChest"), flat=0.72)
    parts["skin"].prism(w["neck"], w["head"], 0.04, 0.04, J("neck"))
    parts["skin"].ellipsoid(add(w["head"], (0.0, 0.1, 0.0)), (0.095, 0.115, 0.1), J("head"))
    # Arms: short dress sleeves, skin below.
    for side in ("left", "right"):
        parts["dress"].prism(w[f"{side}Shoulder"], w[f"{side}UpperArm"], 0.055, 0.05, J(f"{side}Shoulder"))
        parts["dress"].prism(w[f"{side}UpperArm"], lerp(w[f"{side}UpperArm"], w[f"{side}LowerArm"], 0.4), 0.05, 0.045,
                             J(f"{side}UpperArm"))
        parts["skin"].prism(lerp(w[f"{side}UpperArm"], w[f"{side}LowerArm"], 0.4), w[f"{side}LowerArm"], 0.036, 0.032,
                            J(f"{side}UpperArm"))
        parts["skin"].prism(w[f"{side}LowerArm"], w[f"{side}Hand"], 0.032, 0.026, J(f"{side}LowerArm"))
        tip = add(w[f"{side}Hand"], (0.1 if side == "left" else -0.1, 0.0, 0.0))
        parts["skin"].prism(w[f"{side}Hand"], tip, 0.03, 0.02, J(f"{side}Hand"), flat=0.45)
        parts["skin"].prism(w[f"{side}UpperLeg"], w[f"{side}LowerLeg"], 0.065, 0.045, J(f"{side}UpperLeg"))
        parts["skin"].prism(w[f"{side}LowerLeg"], w[f"{side}Foot"], 0.045, 0.032, J(f"{side}LowerLeg"))
        parts["shoes"].prism(add(w[f"{side}Foot"], (0.0, 0.0, -0.04)), w[f"{side}Toes"], 0.04, 0.035, J(f"{side}Foot"),
                             flat=0.6)
    # Hair: a cap on the head, and a ribbon down each chain.
    parts["hair"].ellipsoid(add(w["head"], (0.0, 0.125, -0.01)), (0.104, 0.1, 0.11), J("head"), rings=8)
    for chain, width in (("hairBack", 0.16), ("hairLeft", 0.05), ("hairRight", 0.05)):
        ribbon(parts["hair"], [w[n] for n in chain_joints[chain]], [J(n) for n in chain_joints[chain]], width,
               across=(1.0, 0.0, 0.0) if chain == "hairBack" else (0.0, 0.0, 1.0))
    skirt(parts["dress"], w, chain_joints, J)

    face = face_part(w, J("head"), rig)
    return assemble(nodes, index, skin_joints, parts, face, chain_joints, rig, turn, world)


def lerp(a, b, t):
    return add(a, scale(sub(b, a), t))


def ribbon(part: Part, points, joints, width, across):
    """A two-sided strip down a chain; each row is skinned to the chain joint above it."""
    rows = []
    for k, p in enumerate(points):
        j = joints[max(k - 1, 0)]
        half = width * (1.0 - 0.5 * k / (len(points) - 1)) / 2
        down = norm(sub(points[min(k + 1, len(points) - 1)], points[max(k - 1, 0)]))
        n = norm(cross(across, down))
        rows.append((part.vertex(add(p, scale(across, -half)), n, [j], [1.0]),
                     part.vertex(add(p, scale(across, half)), n, [j], [1.0])))
    for k in range(len(rows) - 1):
        a, b = rows[k]
        c, d = rows[k + 1]
        part.idx += [a, c, d, a, d, b, a, d, c, a, b, d]


def skirt(part: Part, w, chain_joints, J):
    """A flared cone of 16 columns whose rings follow the four skirt chains, each vertex blended between the two
    chains it lies between."""
    order = ["skirtFront", "skirtLeft", "skirtBack", "skirtRight"]  # around +Y from +Z towards +X
    columns = 16
    levels = len(chain_joints["skirtFront"])
    grid = []
    for lv in range(levels):
        row = []
        for c in range(columns):
            t = 4 * c / columns
            i0 = int(t) % 4
            i1 = (i0 + 1) % 4
            f = t - int(t)
            a = w[chain_joints[order[i0]][lv]]
            b = w[chain_joints[order[i1]][lv]]
            angle = 2 * math.pi * c / columns
            ra = math.hypot(a[0], a[2])
            rb = math.hypot(b[0], b[2])
            r = ra * (1 - f) + rb * f
            p = (r * math.sin(angle), a[1] * (1 - f) + b[1] * f, r * math.cos(angle))
            jl = max(lv - 1, 0)
            j0, j1 = J(chain_joints[order[i0]][jl]), J(chain_joints[order[i1]][jl])
            weights = [1.0 - f, f] if f > 0 else [1.0]
            joints = [j0, j1] if f > 0 else [j0]
            row.append(part.vertex(p, (math.sin(angle), 0.2, math.cos(angle)), joints, weights))
        grid.append(row)
    for lv in range(levels - 1):
        for c in range(columns):
            k = (c + 1) % columns
            a, b, cc, d = grid[lv][c], grid[lv][k], grid[lv + 1][k], grid[lv + 1][c]
            part.idx += [a, b, cc, a, cc, d]


def face_part(w, head_joint, rig=False):
    """Eyes and mouth as flat shapes just in front of the face, with one morph target per expression."""
    part = Part()
    names = EXPRESSIONS + (RIG_EXTRA if rig else [])
    targets: dict[str, dict[int, tuple]] = {e: {} for e in names}
    head = w["head"]
    fz = head[2] + 0.099
    forward = (0.0, 0.0, 1.0)

    def disc(cx, cy, rx, ry, n=12):
        centre = part.vertex((cx, cy, fz), forward, [head_joint], [1.0])
        ring = [part.vertex((cx + rx * math.cos(2 * math.pi * i / n), cy + ry * math.sin(2 * math.pi * i / n), fz),
                            forward, [head_joint], [1.0]) for i in range(n)]
        for i in range(n):
            part.idx += [centre, ring[i], ring[(i + 1) % n]]
        return centre, ring

    # Eyes: a blink folds each eye flat onto its lower third; happy curves it into an arc; surprised widens it.
    for ex in (0.032, -0.032):
        cy = head[1] + 0.085
        centre, ring = disc(ex, cy, 0.016, 0.022)
        for vi in [centre] + ring:
            x, y, _ = part.pos[vi]
            dy = y - cy
            targets["blink"][vi] = (0.0, -dy * 0.92 - 0.006, 0.0)
            targets["happy"][vi] = (0.0, -dy * 0.75 + 0.004, 0.0)
            targets["relaxed"][vi] = (0.0, -dy * 0.4 - 0.002, 0.0)
            targets["surprised"][vi] = ((x - ex) * 0.25, dy * 0.3, 0.0)
            targets["sad"][vi] = (0.0, -dy * 0.2 - abs(x - ex) * 0.15 * (1 if (x - ex) * ex > 0 else 0), 0.0)
            if rig:
                # One eye shut (her left is +X), and angry: the inner corners pulled down.
                targets["blinkLeft" if ex > 0 else "blinkRight"][vi] = targets["blink"][vi]
                targets["angry"][vi] = (0.0, -dy * 0.35 - abs(x - ex) * 0.2 * (1 if (x - ex) * ex < 0 else 0), 0.0)
    # Mouth: closed it is a thin dark line; each vowel opens and shapes it.
    my = head[1] + 0.035
    centre, ring = disc(0.0, my, 0.02, 0.003, n=16)
    shapes = {
        "aa": (1.0, 7.0), "ih": (1.25, 2.4), "ou": (0.55, 3.6), "ee": (1.35, 3.0), "oh": (0.75, 5.0),
        "surprised": (0.7, 5.0),
    }
    for vi in [centre] + ring:
        x, y, _ = part.pos[vi]
        dx, dy = x, y - my
        for name, (sx, sy) in shapes.items():
            prev = targets[name].get(vi, (0.0, 0.0, 0.0))
            targets[name][vi] = add(prev, (dx * (sx - 1), dy * (sy - 1), 0.0))
        corner = (dx / 0.02) ** 2
        targets["happy"][vi] = add(targets["happy"].get(vi, (0.0, 0.0, 0.0)), (dx * 0.25, 0.006 * corner, 0.0))
        targets["sad"][vi] = add(targets["sad"].get(vi, (0.0, 0.0, 0.0)), (0.0, -0.005 * corner, 0.0))
        targets["relaxed"][vi] = add(targets["relaxed"].get(vi, (0.0, 0.0, 0.0)), (0.0, 0.002 * corner, 0.0))
        if rig:
            targets["angry"][vi] = add(targets["angry"].get(vi, (0.0, 0.0, 0.0)), (dx * -0.15, -0.006 * corner, 0.0))
    dense = {e: [r6(targets[e].get(i, (0.0, 0.0, 0.0))) for i in range(len(part.pos))] for e in names}
    return part, dense


class Bin:
    def __init__(self):
        self.data = bytearray()
        self.views: list[dict] = []
        self.accessors: list[dict] = []

    def add(self, fmt, rows, gl_type, comp, target=None, minmax=False):
        while len(self.data) % 4:
            self.data.append(0)
        start = len(self.data)
        for r in rows:
            self.data += struct.pack("<" + fmt * (len(r) if isinstance(r, tuple) else 1), *(r if isinstance(r, tuple) else (r,)))
        view = {"buffer": 0, "byteOffset": start, "byteLength": len(self.data) - start}
        if target:
            view["target"] = target
        self.views.append(view)
        acc = {"bufferView": len(self.views) - 1, "componentType": comp, "count": len(rows), "type": gl_type}
        if minmax:
            cols = list(zip(*rows))
            acc["min"] = [min(c) for c in cols]
            acc["max"] = [max(c) for c in cols]
        self.accessors.append(acc)
        return len(self.accessors) - 1


def primitive(b: Bin, part: Part, material: int, targets=None):
    attrs = {
        "POSITION": b.add("f", part.pos, "VEC3", FLOAT, ARRAY_BUFFER, minmax=True),
        "NORMAL": b.add("f", part.nrm, "VEC3", FLOAT, ARRAY_BUFFER),
        "TEXCOORD_0": b.add("f", part.uv, "VEC2", FLOAT, ARRAY_BUFFER),
        "JOINTS_0": b.add("H", part.joints, "VEC4", USHORT, ARRAY_BUFFER),
        "WEIGHTS_0": b.add("f", part.weights, "VEC4", FLOAT, ARRAY_BUFFER),
    }
    prim = {"attributes": attrs, "indices": b.add("I", part.idx, "SCALAR", UINT, ELEMENT_ARRAY_BUFFER),
            "material": material, "mode": 4}
    if targets:
        prim["targets"] = [{"POSITION": b.add("f", t, "VEC3", FLOAT, ARRAY_BUFFER, minmax=True)} for t in targets]
    return prim


def assemble(nodes, index, skin_joints, parts, face, chain_joints, rig=False, turn=None, rest_world=None):
    names = EXPRESSIONS + (RIG_EXTRA if rig else [])
    b = Bin()
    mat_names = list(MATERIALS)
    materials = []
    for name in mat_names:
        base, shade = MATERIALS[name]
        materials.append({
            "name": name,
            "pbrMetallicRoughness": {"baseColorFactor": list(base), "metallicFactor": 0.0, "roughnessFactor": 1.0},
            "doubleSided": name in ("hair", "dress"),
            "extensions": {"VRMC_materials_mtoon": {
                "specVersion": "1.0", "shadeColorFactor": list(shade), "shadingToonyFactor": 0.9,
                "shadingShiftFactor": -0.05, "giEqualizationFactor": 0.9,
                "outlineWidthMode": "worldCoordinates" if name != "face" else "none",
                "outlineWidthFactor": 0.002 if name != "face" else 0.0,
                "outlineColorFactor": [0.12, 0.08, 0.1], "outlineLightingMixFactor": 1.0,
            }},
        })
    # Inverse bind matrices: the rest pose has no rotation, so each is a translation by minus the joint's world place.
    world = {}

    def walk(i, base):
        t = nodes[i]["translation"]
        p = (base[0] + t[0], base[1] + t[1], base[2] + t[2])
        world[nodes[i]["name"]] = p
        for c in nodes[i].get("children", []):
            walk(c, p)

    walk(0, (0.0, 0.0, 0.0))
    ibm = []
    for n in skin_joints:
        p = world[n]
        if not rig:
            ibm.append((1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0,
                        round(-p[0], 6), round(-p[1], 6), round(-p[2], 6), 1.0))
            continue
        # The rig's bones rest turned: the inverse of the joint's world matrix, R^T and -R^T p, column-major.
        p = rest_world[n]
        inv = q_conj(turn[n])
        cols = [q_rotate(inv, (1.0, 0.0, 0.0)), q_rotate(inv, (0.0, 1.0, 0.0)), q_rotate(inv, (0.0, 0.0, 1.0)),
                scale(q_rotate(inv, p), -1.0)]
        ibm.append(tuple(round(v, 6) for c in cols for v in (*c, 0.0))[:15] + (1.0,))
    ibm_acc = b.add("f", ibm, "MAT4", FLOAT)

    body_prims = [primitive(b, parts[m], mat_names.index(m)) for m in ("skin", "dress", "hair", "shoes")]
    face_part, face_targets = face
    face_prim = primitive(b, face_part, mat_names.index("face"), [face_targets[e] for e in names])
    meshes = [
        {"name": "Body", "primitives": body_prims},
        {"name": "Face", "primitives": [face_prim], "weights": [0.0] * len(names),
         "extras": {"targetNames": names}},
    ]
    body_node = len(nodes)
    nodes.append({"name": "Body", "mesh": 0, "skin": 0})
    face_node = len(nodes)
    nodes.append({"name": "Face", "mesh": 1, "skin": 0})
    scene_nodes = [index["Root"], body_node, face_node]

    # Spring bones: hair and skirt; colliders on the legs, hips and chest keep the skirt and hair out of her body.
    colliders, groups = [], []

    def local(node_name, v):
        # A collider's offsets are in its node's space: turned back by the rig's rest.
        return q_rotate(q_conj(turn[node_name]), v) if rig else v

    def capsule(node_name, tail, radius):
        colliders.append({"node": index[node_name], "shape": {"capsule": {"offset": [0.0, 0.0, 0.0], "radius": radius,
                                                                          "tail": list(r6(local(node_name, tail)))}}})
        return len(colliders) - 1

    def sphere(node_name, offset, radius):
        colliders.append({"node": index[node_name],
                          "shape": {"sphere": {"offset": list(r6(local(node_name, offset))), "radius": radius}}})
        return len(colliders) - 1

    legs = []
    for side in ("left", "right"):
        legs.append(capsule(f"{side}UpperLeg", sub(world[f"{side}LowerLeg"], world[f"{side}UpperLeg"]), 0.07))
        legs.append(capsule(f"{side}LowerLeg", sub(world[f"{side}Foot"], world[f"{side}LowerLeg"]), 0.05))
    hips = sphere("hips", (0.0, 0.0, 0.0), 0.13)
    body = [capsule("chest", (0.0, 0.11, 0.0), 0.12), capsule("upperChest", (0.0, 0.1, 0.0), 0.12),
            sphere("head", (0.0, 0.1, 0.0), 0.1)]
    groups.append({"name": "legs", "colliders": legs + [hips]})
    groups.append({"name": "body", "colliders": body})
    springs = []
    for chain, chain_names in chain_joints.items():
        hair = chain.startswith("hair")
        # The back hair is the longest chain: stiffer, so its tip lags the head 100-250 ms like the others (MOTION_SPEC,
        # measured with VRMKit's spring bones in tools/live3d/springcheck).
        stiffness = (1.3 if chain == "hairBack" else 0.9) if hair else 1.0
        drag = 0.4 if hair else 0.5
        if rig:
            # Loose, as a model straight out of VRoid is: the spring tuner's work (SpringTuner).
            stiffness, drag = (0.35, 0.08) if hair else (0.5, 0.12)
        joints = [{"node": index[n], "hitRadius": 0.02, "stiffness": stiffness, "gravityPower": 0.4 if hair else 0.6,
                   "gravityDir": [0.0, -1.0, 0.0], "dragForce": drag} for n in chain_names]
        springs.append({"name": chain, "joints": joints, "colliderGroups": [1] if hair else [0], "center": index["Root"]})

    def bind(name):
        binds = [{"node": face_node, "index": names.index(name), "weight": 1.0}] if name in names else []
        return {"morphTargetBinds": binds,
                "isBinary": False, "overrideBlink": "none", "overrideLookAt": "none", "overrideMouth": "none"}

    presets = {e: bind(e) for e in names + (RIG_UNBOUND if rig else [])}
    for e in ("happy", "sad", "surprised", "relaxed"):
        presets[e]["overrideMouth"] = "blend"
    vrm = {
        "specVersion": "1.0",
        "meta": {
            "name": "Amika test rig (generated)" if rig else "Amika test humanoid (placeholder)",
            "version": "1",
            "authors": ["Amika-Watch project (generated by tools/live3d/make_test_humanoid.py)"],
            "licenseUrl": LICENSE_URL,
            "avatarPermission": "everyone",
            "commercialUsage": "corporation",
            "creditNotation": "unnecessary",
            "allowRedistribution": True,
            "modification": "allowModificationRedistribution",
            "allowExcessivelyViolentUsage": False,
            "allowExcessivelySexualUsage": False,
            "allowPoliticalOrReligiousUsage": False,
            "allowAntisocialOrHateUsage": False,
        },
        "humanoid": {"humanBones": {n: {"node": index[n]} for n in HUMAN_BONES}},
        "lookAt": {
            "offsetFromHeadBone": list(r6(local("head", (0.0, 0.085, 0.08)))) if rig else [0.0, 0.085, 0.08],
            "type": "bone",
            "rangeMapHorizontalInner": {"inputMaxValue": 90.0, "outputScale": 10.0},
            "rangeMapHorizontalOuter": {"inputMaxValue": 90.0, "outputScale": 10.0},
            "rangeMapVerticalDown": {"inputMaxValue": 90.0, "outputScale": 10.0},
            "rangeMapVerticalUp": {"inputMaxValue": 90.0, "outputScale": 10.0},
        },
        "expressions": {"preset": presets},
    }
    gltf = {
        "asset": {"version": "2.0", "generator": "tools/live3d/make_test_humanoid.py"},
        "extensionsUsed": ["VRMC_vrm", "VRMC_springBone", "VRMC_materials_mtoon"],
        "extensions": {"VRMC_vrm": vrm, "VRMC_springBone": {"specVersion": "1.0", "colliders": colliders,
                                                            "colliderGroups": groups, "springs": springs}},
        "scene": 0,
        "scenes": [{"nodes": scene_nodes}],
        "nodes": nodes,
        "meshes": meshes,
        "skins": [{"joints": [index[n] for n in skin_joints], "inverseBindMatrices": ibm_acc, "skeleton": index["Root"]}],
        "materials": materials,
        "accessors": b.accessors,
        "bufferViews": b.views,
        "buffers": [{"byteLength": 0}],
    }
    while len(b.data) % 4:
        b.data.append(0)
    gltf["buffers"][0]["byteLength"] = len(b.data)
    return gltf, bytes(b.data)


def glb(gltf: dict, binary: bytes) -> bytes:
    text = json.dumps(gltf, sort_keys=True, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    body = struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(binary), 0x004E4942) + binary
    return struct.pack("<III", 0x46546C67, 2, 12 + len(body)) + body


def make(rig: bool = False) -> bytes:
    return glb(*build(rig))


def main(argv: list[str]) -> int:
    rig = "--rig" in argv[1:]
    args = [a for a in argv[1:] if a != "--rig"]
    if len(args) != 1:
        print("\n".join(line.strip() for line in __doc__.strip().splitlines()[-2:]))
        return 2
    out = Path(args[0])
    out.parent.mkdir(parents=True, exist_ok=True)
    data = make(rig)
    out.write_bytes(data)
    print(f"{out}: {len(data)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
