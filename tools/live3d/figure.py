"""A VRM 1.0 model posed and drawn on the CPU, for looking at motion (docs/briefs/motion-clips.md). Meant for the made-up
stand-in that `tools/her3d/make.py --design standin` writes: its bones all rest unturned, which `Figure` insists on.

The look is the model's own MToon colours in two tones, with a dark line where one part ends in front of another. Hair
and skirt hang straight down from her head and hips; there are no springs here, so they do not swing or collide.
"""
from __future__ import annotations

import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from motion_import import q_act, q_mul, q_unit, read_glb  # noqa: E402

WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
KIND = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}
PAPER = np.array([0.957, 0.953, 0.941])


def srgb(c):
    c = np.clip(np.asarray(c, float), 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


class Figure:
    def __init__(self, path):
        g, binary = read_glb(path)
        nodes = g["nodes"]
        if any(abs(n.get("rotation", [0, 0, 0, 1])[3]) < 1 - 1e-6 for n in nodes):
            raise ValueError(f"{path}: a bone rests turned; only a normalized model can be drawn")
        self.parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
        self.names = [n["name"] for n in nodes]
        self.place = {}
        for i in range(len(nodes)):
            self._at(nodes, i)
        human = g["extensions"]["VRMC_vrm"]["humanoid"]["humanBones"]
        self.bone = {b: v["node"] for b, v in human.items()}  # VRM name -> node
        self.joints = {b: self.place[i] for b, i in self.bone.items()}

        def table(part, kind, count, w):
            at = g["bufferViews"][part["bufferView"]].get("byteOffset", 0) + part.get("byteOffset", 0)
            return np.frombuffer(binary, KIND[kind], count * w, at).reshape(count, w)

        def read(i):
            a = g["accessors"][i]
            kind, count, w = a["componentType"], a["count"], WIDTH[a["type"]]
            out = table(a, kind, count, w) if "bufferView" in a else np.zeros((count, w), KIND[kind])
            if some := a.get("sparse"):  # only the ones that are not 0 are written, as a face's shapes are
                out = out.copy()
                out[table(some["indices"], some["indices"]["componentType"], some["count"], 1)[:, 0]] = table(some["values"], kind, some["count"], w)
            return out

        def picture(i):
            v = g["bufferViews"][g["images"][g["textures"][i]["source"]]["bufferView"]]
            raw = binary[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
            return linear(np.asarray(Image.open(io.BytesIO(raw)).convert("RGB")) / 255.0)

        self.materials = []
        for m in g["materials"]:
            pbr, toon = m["pbrMetallicRoughness"], m["extensions"]["VRMC_materials_mtoon"]
            t = pbr.get("baseColorTexture")
            self.materials.append(dict(lit=np.array(pbr["baseColorFactor"][:3]), shade=np.array(toon["shadeColorFactor"]),
                                       shift=toon.get("shadingShiftFactor", 0), both=m.get("doubleSided", False),
                                       image=picture(t["index"]) if t else None))
        cols = {k: [] for k in ("v", "n", "uv", "j", "w", "t", "m", "p")}
        base = 0
        #: {expression: [(where its vertices start, how each moves)]}
        self.face = {}
        shown = {(b["node"], b["index"]): (name, b["weight"]) for name, e in
                 g["extensions"]["VRMC_vrm"].get("expressions", {}).get("preset", {}).items() for b in e.get("morphTargetBinds") or []}
        holder = {n["mesh"]: i for i, n in enumerate(nodes) if "mesh" in n}
        skin = g["skins"][0]["joints"]
        for part, mesh in enumerate(g["meshes"]):
            for p in mesh["primitives"]:
                a = p["attributes"]
                v = read(a["POSITION"]).astype(float)
                t = read(p["indices"]).reshape(-1, 3).astype(int)
                cols["v"].append(v)
                cols["n"].append(read(a["NORMAL"]).astype(float))
                cols["uv"].append(read(a["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in a else np.zeros((len(v), 2)))
                cols["j"].append(np.array(skin)[read(a["JOINTS_0"]).astype(int)])
                cols["w"].append(read(a["WEIGHTS_0"]).astype(float))
                cols["t"].append(t + base)
                cols["m"].append(np.full(len(t), p["material"]))
                cols["p"].append(np.full(len(t), part))
                for k, target in enumerate(p.get("targets", [])):
                    if (holder.get(part), k) in shown and "POSITION" in target:
                        name, weight = shown[holder[part], k]
                        self.face.setdefault(name, []).append((base, read(target["POSITION"]).astype(float) * weight))
                base += len(v)
        for k, x in cols.items():
            setattr(self, k, np.concatenate(x))
        self.parts = [m["name"] for m in g["meshes"]]

    def _at(self, nodes, i):
        if i not in self.place:
            up = self._at(nodes, self.parent[i]) if i in self.parent else 0
            self.place[i] = np.array(nodes[i].get("translation", [0, 0, 0]), float) + up
        return self.place[i]

    def pose(self, turns, hips=(0, 0, 0)):
        """{VRM bone: its local turn} -> every node's model-space place and turn."""
        local = {self.bone[b]: np.asarray(q, float) for b, q in turns.items() if b in self.bone}
        human = set(self.bone.values())
        done = {}

        def at(i):
            if i in done:
                return done[i]
            up = self.parent.get(i)
            q = local.get(i, np.array([0, 0, 0, 1.0]))
            if up is None:
                done[i] = (self.place[i] + (np.asarray(hips) if i in human else 0), q_unit(q))
            else:
                p, r = at(up)
                here = p + q_act(r, self.place[i] - self.place[up])
                if i not in human and up in human:  # a chain of hair or skirt hangs down, facing the way she does
                    r = q_unit(r * np.array([0, 1, 0, 1.0]))
                done[i] = (here, q_unit(q_mul(r, q)))
            return done[i]

        for i in range(len(self.names)):
            at(i)
        return done

    def skinned(self, posed, face=None):
        q = np.array([posed[i][1] for i in range(len(self.names))])
        p = np.array([posed[i][0] for i in range(len(self.names))])
        rest = np.array([self.place[i] for i in range(len(self.names))])
        rested = self.v
        if face:
            rested = rested.copy()
            for name, weight in face.items():
                for start, moves in self.face.get(name, []) if weight else []:
                    rested[start:start + len(moves)] += weight * moves
        v, n = np.zeros_like(self.v), np.zeros_like(self.n)
        for k in range(4):
            j, w = self.j[:, k], self.w[:, k:k + 1]
            v += w * (q_act(q[j], rested - rest[j]) + p[j])
            n += w * q_act(q[j], self.n)
        return v, n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)

    def draw(self, turns, hips=(0, 0, 0), view=0.0, size=(400, 700), middle=(0.0, 0.82), tall=1.85, smooth=2, face=None):
        """A picture from `view` degrees round her (0 in front, + towards her left), `tall` metres high about `middle`
        (metres right of her centre and above the floor), her face as `face` {expression: weight}."""
        v, n = self.skinned(self.pose(turns, hips), face)
        a = np.radians(view)
        right, toward = np.array([np.cos(a), 0, -np.sin(a)]), np.array([np.sin(a), 0, np.cos(a)])
        W, H = size[0] * smooth, size[1] * smooth
        scale = H / tall
        x, y, z = W / 2 + (v @ right - middle[0]) * scale, H / 2 - (v[:, 1] - middle[1]) * scale, v @ toward
        t = self.t
        X, Y, Z = x[t], y[t], z[t]
        area = (X[:, 1] - X[:, 0]) * (Y[:, 2] - Y[:, 0]) - (X[:, 2] - X[:, 0]) * (Y[:, 1] - Y[:, 0])
        both = np.array([m["both"] for m in self.materials])[self.m]
        x0, x1 = np.clip(np.floor(X.min(1)), 0, W).astype(int), np.clip(np.ceil(X.max(1)) + 1, 0, W).astype(int)
        y0, y1 = np.clip(np.floor(Y.min(1)), 0, H).astype(int), np.clip(np.ceil(Y.max(1)) + 1, 0, H).astype(int)
        keep = np.nonzero(((area < -1e-6) | (both & (area > 1e-6))) & (x1 > x0) & (y1 > y0))[0]
        # Every pixel of every triangle's box at once; the nearest that lies inside its triangle wins.
        wide, cells = (x1 - x0)[keep], ((x1 - x0) * (y1 - y0))[keep]
        depth, face = np.full(W * H, -np.inf), np.full(W * H, -1)
        bary = np.zeros((W * H, 2))
        for part in np.array_split(np.arange(len(keep)), max(1, int(cells.sum() // 4_000_000) + 1)):
            if not len(part):
                continue
            f = np.repeat(keep[part], cells[part])
            k = np.arange(len(f)) - np.repeat(np.cumsum(cells[part]) - cells[part], cells[part])
            w = np.repeat(wide[part], cells[part])
            px, py = x0[f] + k % w, y0[f] + k // w
            dx, dy = px + 0.5 - X[f, 0], py + 0.5 - Y[f, 0]
            b = (dx * (Y[f, 2] - Y[f, 0]) - (X[f, 2] - X[f, 0]) * dy) / area[f]
            c = ((X[f, 1] - X[f, 0]) * dy - dx * (Y[f, 1] - Y[f, 0])) / area[f]
            ok = (b >= 0) & (c >= 0) & (b + c <= 1)
            f, b, c, at = f[ok], b[ok], c[ok], (py * W + px)[ok]
            d = Z[f, 0] + b * (Z[f, 1] - Z[f, 0]) + c * (Z[f, 2] - Z[f, 0])
            order = np.lexsort((d, at))
            last = order[np.append(at[order][1:] != at[order][:-1], True)] if len(order) else order
            last = last[d[last] > depth[at[last]]]
            depth[at[last]], face[at[last]] = d[last], f[last]
            bary[at[last]] = np.stack([b[last], c[last]], -1)
        img = np.tile(PAPER, (W * H, 1))
        on = np.nonzero(face >= 0)[0]
        f, b, c = face[on], bary[on, 0:1], bary[on, 1:2]
        mix = lambda q: q[t[f, 0]] * (1 - b - c) + q[t[f, 1]] * b + q[t[f, 2]] * c  # noqa: E731
        normal, uv = mix(n), mix(self.uv)
        normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-9)
        normal[np.sum(normal * toward, -1) < 0] *= -1
        light = toward + 0.25 * right + np.array([0, 0.45, 0])
        facing = normal @ (light / np.linalg.norm(light))
        colour = np.zeros((len(on), 3))
        for i, m in enumerate(self.materials):
            mine = self.m[f] == i
            if mine.any():
                base = np.ones(3)
                if m["image"] is not None:
                    h, w = m["image"].shape[:2]
                    u = np.clip((uv[mine] % 1.0) * [w, h], 0, [w - 1, h - 1]).astype(int)
                    base = m["image"][u[:, 1], u[:, 0]]
                lit = np.clip((facing[mine] + m["shift"] - 0.12) / 0.08, 0, 1)[:, None]
                colour[mine] = base * (m["shade"] + (m["lit"] - m["shade"]) * lit)
        img[on] = srgb(colour)
        img, z = img.reshape(H, W, 3), np.where(np.isfinite(depth), depth, -9).reshape(H, W)
        line = np.zeros((H, W), bool)
        for axis in (0, 1):  # a line on the nearer side of every step in depth
            step = np.diff(z, axis=axis)
            cut = [slice(None)] * 2
            cut[axis] = slice(1, None)
            line[tuple(cut)] |= step > 0.018
            cut[axis] = slice(None, -1)
            line[tuple(cut)] |= step < -0.018
        img[line] *= 0.35
        return Image.fromarray((img * 255).astype(np.uint8)).resize(size, Image.LANCZOS)


