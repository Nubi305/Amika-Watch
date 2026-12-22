"""Draws a VRM 1.0 file with numpy alone: no browser, no graphics card, no network.

It reads the file make.py wrote, not the maker's own arrays, so what it shows is what the file holds: morph targets,
skinning, spring bones (the VRM 1.0 algorithm), MToon's two-tone shading and its outlines.
"""
from __future__ import annotations

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image

TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
LIGHT = np.array([0.24, 0.57, 0.78])
BACKGROUND = "#dfe6ee"


def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def turn(axis, angle):
    """A rotation matrix from an axis and an angle."""
    x, y, z = unit(np.asarray(axis, float))
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(angle) * k + (1 - np.cos(angle)) * (k @ k)


def euler(x=0.0, y=0.0, z=0.0):
    return turn((1, 0, 0), x) @ turn((0, 1, 0), y) @ turn((0, 0, 1), z)


def between(a, b):
    """The shortest rotation from direction a to direction b."""
    a, b = unit(np.asarray(a, float)), unit(np.asarray(b, float))
    c = np.cross(a, b)
    s = np.linalg.norm(c)
    return np.eye(3) if s < 1e-9 else turn(c / s, np.arctan2(s, a @ b))


ARMS_DOWN = {"leftUpperArm": euler(0, 0, -1.22), "rightUpperArm": euler(0, 0, 1.22),
             "leftLowerArm": euler(0, -0.25, 0), "rightLowerArm": euler(0, 0.25, 0)}


class Model:
    def __init__(self, path):
        data = Path(path).read_bytes()
        n = struct.unpack("<I", data[12:16])[0]
        self.doc = d = json.loads(data[20:20 + n])
        self.bin = data[28 + n:]
        self.nodes = d["nodes"]
        self.parent = np.full(len(self.nodes), -1)
        for i, node in enumerate(self.nodes):
            for c in node.get("children", []):
                self.parent[c] = i
        self.local = np.array([node.get("translation", [0, 0, 0]) for node in self.nodes], float)
        self.order = []
        todo = [i for i in range(len(self.nodes)) if self.parent[i] < 0]
        while todo:
            i = todo.pop(0)
            self.order.append(i)
            todo += self.nodes[i].get("children", [])
        self.rot = np.tile(np.eye(3), (len(self.nodes), 1, 1))
        self.move = np.zeros(3)
        vrm = d["extensions"]["VRMC_vrm"]
        self.bones = {k: v["node"] for k, v in vrm["humanoid"]["humanBones"].items()}
        self.named = {n["name"]: i for i, n in enumerate(self.nodes) if "name" in n}
        self.expressions = vrm["expressions"].get("preset", {}) | vrm["expressions"].get("custom", {})
        self.weights: dict[str, float] = {}
        self._materials()
        self._meshes()
        self.world()
        self._springs()

    # --- reading -----------------------------------------------------------------------------------------------
    def view(self, i):
        v = self.doc["bufferViews"][i]
        return self.bin[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]

    def array(self, i):
        a = self.doc["accessors"][i]
        w = WIDTHS[a["type"]]
        out = np.zeros((a["count"], w)) if "bufferView" not in a else \
            np.frombuffer(self.view(a["bufferView"]), TYPES[a["componentType"]], a["count"] * w).reshape(-1, w).copy()
        if "sparse" in a:
            s = a["sparse"]
            at = np.frombuffer(self.view(s["indices"]["bufferView"]), TYPES[s["indices"]["componentType"]], s["count"])
            out[at] = np.frombuffer(self.view(s["values"]["bufferView"]), np.float32, s["count"] * w).reshape(-1, w)
        return out

    def _materials(self):
        d, self.materials = self.doc, []
        for m in d["materials"]:
            t, p = m["extensions"]["VRMC_materials_mtoon"], m["pbrMetallicRoughness"]
            tex = p.get("baseColorTexture")
            image = None
            if tex:
                im = Image.open(io.BytesIO(self.view(d["images"][d["textures"][tex["index"]]["source"]]["bufferView"])))
                image = to_linear(np.asarray(im.convert("RGB"), float) / 255)
            self.materials.append(dict(
                name=m["name"], base=np.array(p["baseColorFactor"][:3]), shade=np.array(t["shadeColorFactor"]), image=image,
                toony=t["shadingToonyFactor"], shift=t["shadingShiftFactor"], double=m.get("doubleSided", False),
                line=t.get("outlineWidthFactor", 0) if t.get("outlineWidthMode") == "worldCoordinates" else 0,
                line_colour=np.array(t.get("outlineColorFactor", [0, 0, 0]))))

    def _meshes(self):
        self.parts = []
        joints = np.array(self.doc["skins"][0]["joints"])
        ibm = self.array(self.doc["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        self.bind = np.zeros((len(self.nodes), 3))
        self.bind[joints] = ibm[:, :3, 3]
        for i, node in enumerate(self.nodes):
            if "mesh" not in node:
                continue
            mesh = self.doc["meshes"][node["mesh"]]
            for prim in mesh["primitives"]:
                a = prim["attributes"]
                morphs = [self.array(t["POSITION"]).astype(float) for t in prim.get("targets", [])]
                self.parts.append(dict(
                    name=mesh["name"], node=i, v=self.array(a["POSITION"]).astype(float), n=self.array(a["NORMAL"]).astype(float),
                    uv=self.array(a["TEXCOORD_0"]).astype(float), joints=joints[self.array(a["JOINTS_0"]).astype(int)],
                    weights=self.array(a["WEIGHTS_0"]).astype(float), tris=self.array(prim["indices"]).reshape(-1, 3).astype(int),
                    material=prim["material"], morphs=morphs))

    # --- posing ------------------------------------------------------------------------------------------------
    def world(self):
        self.R, self.P = np.zeros((len(self.nodes), 3, 3)), np.zeros((len(self.nodes), 3))
        for i in self.order:
            p = self.parent[i]
            if p < 0:
                self.R[i], self.P[i] = self.rot[i], self.local[i] + (self.move if i == 0 else 0)
            else:
                self.R[i], self.P[i] = self.R[p] @ self.rot[i], self.P[p] + self.R[p] @ self.local[i]

    def pose(self, rotations: dict, move=(0, 0, 0), keep=False):
        """Sets the human bones; keep=True leaves the springs as they swing."""
        for b in self.bones.values():
            self.rot[b] = np.eye(3)
        for b, r in rotations.items():
            if b in self.bones:
                self.rot[self.bones[b]] = r
        self.move = np.asarray(move, float)
        self.world()

    def mesh(self, part):
        """A part's posed vertices and normals."""
        v = part["v"].copy()
        for name, k in self.weights.items():
            for b in self.expressions[name].get("morphTargetBinds", []):
                if k and b["node"] == part["node"]:
                    v += k * b["weight"] * part["morphs"][b["index"]]
        out, nn = np.zeros_like(v), np.zeros_like(v)
        for k in range(4):
            j, w = part["joints"][:, k], part["weights"][:, k:k + 1]
            out += w * (np.einsum("nij,nj->ni", self.R[j], v + self.bind[j]) + self.P[j])
            nn += w * np.einsum("nij,nj->ni", self.R[j], part["n"])
        return out, unit(nn)

    # --- springs (VRMC_springBone 1.0) -------------------------------------------------------------------------
    def _springs(self):
        s = self.doc["extensions"].get("VRMC_springBone", {})
        self.colliders = [(c["node"], np.array(sh["offset"]), np.array(sh.get("tail", sh["offset"])), sh["radius"])
                          for c in s.get("colliders", []) for sh in [c["shape"].get("sphere") or c["shape"]["capsule"]]]
        self.springs = []
        for sp in s.get("springs", []):
            near = sorted({c for g in sp.get("colliderGroups", []) for c in s["colliderGroups"][g]["colliders"]})
            for a, b in zip(sp["joints"], sp["joints"][1:]):
                self.springs.append(dict(node=a["node"], tail=b["node"], stiff=a.get("stiffness", 1.0), drag=a.get("dragForce", 0.5), near=near,
                                         g=np.array(a.get("gravityDir", [0, -1, 0]), float) * a.get("gravityPower", 0.0), hit=a.get("hitRadius", 0.0),
                                         axis=unit(self.local[b["node"]]), length=np.linalg.norm(self.local[b["node"]]), name=sp["name"]))
        self.reset()

    def reset(self):
        for s in self.springs:
            self.rot[s["node"]] = np.eye(3)
        self.world()
        for s in self.springs:
            s["now"] = s["before"] = self.P[s["tail"]].copy()

    def step(self, dt=1 / 60):
        """One step of every spring, after pose(). Parents come before children, as the file lists them."""
        for s in self.springs:
            i, p = s["node"], self.parent[s["node"]]
            head = self.P[p] + self.R[p] @ self.local[i]
            q = s["now"] + (s["now"] - s["before"]) * (1 - s["drag"]) + self.R[p] @ s["axis"] * (s["stiff"] * dt) + s["g"] * dt
            q = head + unit(q - head) * s["length"]
            for c in s["near"]:
                node, a, b, r = self.colliders[c]
                a, b = self.P[node] + self.R[node] @ a, self.P[node] + self.R[node] @ b
                ab = b - a
                k = np.clip((q - a) @ ab / (ab @ ab), 0, 1) if ab @ ab > 1e-12 else 0.0
                away = q - (a + ab * k)
                d = np.linalg.norm(away)
                if d < r + s["hit"]:
                    q = q + away / (d + 1e-9) * (r + s["hit"] - d)
                    q = head + unit(q - head) * s["length"]
            s["before"], s["now"] = s["now"], q
            self.rot[i] = between(s["axis"], self.R[p].T @ (q - head))
            self.R[i], self.P[i] = self.R[p] @ self.rot[i], head
            self.P[s["tail"]] = head + self.R[i] @ self.local[s["tail"]]
        self.world()

    def settle(self, seconds=1.5):
        self.reset()
        for _ in range(int(seconds * 60)):
            self.step()


def to_linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def to_srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def camera(at, yaw=0.0, distance=None, fov=20.0, tall=None):
    """Looks at a point from an angle. With `tall` (metres the picture's height covers) it is flat, as a drawing is."""
    return dict(at=np.asarray(at, float), yaw=yaw, distance=distance, fov=np.radians(fov), tall=tall)


def project(p, cam, w, h):
    """World points to (x pixels, y pixels, depth)."""
    q = (p - cam["at"]) @ turn((0, 1, 0), -cam["yaw"]).T
    if cam["tall"]:
        k = h / cam["tall"]
        return np.stack([w / 2 + q[:, 0] * k, h / 2 - q[:, 1] * k, -q[:, 2]], -1)
    z = cam["distance"] - q[:, 2]
    k = h / 2 / np.tan(cam["fov"] / 2) / z
    return np.stack([w / 2 + q[:, 0] * k, h / 2 - q[:, 1] * k, z], -1)


def raster(screen, tris, ids, zbuf, tri_buf, bary, chunk=1_500_000):
    """Fills the depth, triangle and barycentric buffers, by the span of pixels each triangle covers in each row."""
    h, w = zbuf.shape
    p = screen[tris]
    area = (p[:, 1, 0] - p[:, 0, 0]) * (p[:, 2, 1] - p[:, 0, 1]) - (p[:, 1, 1] - p[:, 0, 1]) * (p[:, 2, 0] - p[:, 0, 0])
    lo = np.maximum(np.ceil(p[:, :, 1].min(axis=1) - 0.5), 0).astype(int)
    hi = np.minimum(np.floor(p[:, :, 1].max(axis=1) - 0.5), h - 1).astype(int)
    rows = np.where(np.abs(area) > 1e-9, np.maximum(hi - lo + 1, 0), 0)
    t = np.repeat(np.arange(len(tris)), rows)
    y = lo[t] + np.arange(len(t)) - np.repeat(np.cumsum(rows) - rows, rows)
    left, right = np.full(len(t), np.inf), np.full(len(t), -np.inf)
    for i in range(3):
        a, b = p[t, i], p[t, (i + 1) % 3]
        dy = b[:, 1] - a[:, 1]
        k = (y + 0.5 - a[:, 1]) / np.where(dy == 0, 1, dy)
        x = np.where((dy != 0) & (k >= 0) & (k <= 1), a[:, 0] + (b[:, 0] - a[:, 0]) * k, np.nan)
        left, right = np.fmin(left, x), np.fmax(right, x)
    x0 = np.maximum(np.ceil(np.clip(left, -1, w + 1) - 0.5), 0).astype(int)
    x1 = np.minimum(np.floor(np.clip(right, -1, w + 1) - 0.5), w - 1).astype(int)
    count = np.maximum(x1 - x0 + 1, 0)
    ends = np.cumsum(count)
    if not len(ends) or not ends[-1]:
        return
    cuts = np.searchsorted(ends, np.arange(chunk, ends[-1], chunk))
    for s in np.split(np.arange(len(t)), cuts):
        n = count[s]
        r = np.repeat(s, n)
        x = x0[r] + np.arange(n.sum()) - np.repeat(np.cumsum(n) - n, n)
        u, v = t[r], y[r]
        q, px, py, k = p[u], x + 0.5, v + 0.5, 1 / area[u]
        w0 = ((q[:, 1, 0] - px) * (q[:, 2, 1] - py) - (q[:, 1, 1] - py) * (q[:, 2, 0] - px)) * k
        w1 = ((q[:, 2, 0] - px) * (q[:, 0, 1] - py) - (q[:, 2, 1] - py) * (q[:, 0, 0] - px)) * k
        w2 = 1 - w0 - w1
        z = w0 * q[:, 0, 2] + w1 * q[:, 1, 2] + w2 * q[:, 2, 2]
        ok = np.flatnonzero(z < zbuf[v, x])
        ok = ok[np.argsort(-z[ok], kind="stable")]  # the nearest is written last
        v, x = v[ok], x[ok]
        zbuf[v, x] = z[ok]
        tri_buf[v, x] = ids[u[ok]]
        bary[v, x] = np.stack([w0[ok], w1[ok], w2[ok]], -1)


def sample(image, uv):
    h, w = image.shape[:2]
    x, y = uv[:, 0] * w - 0.5, uv[:, 1] * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    p = lambda i, j: image[(y0 + j) % h, (x0 + i) % w]
    return (p(0, 0) * (1 - fx) + p(1, 0) * fx) * (1 - fy) + (p(0, 1) * (1 - fx) + p(1, 1) * fx) * fy


def draw(model: Model, cam, w, h, background=BACKGROUND, fine=2, outlines=True, hide=(), mask=False):
    """A picture of the model as it is posed now. mask=True also returns which pixels she covers."""
    W, H = w * fine, h * fine
    zbuf = np.full((H, W), np.inf)
    tri_buf = np.full((H, W), -1)
    bary = np.zeros((H, W, 3))
    pos, nrm, uvs, tris, mats, line = [], [], [], [], [], []
    base = 0
    turned = turn((0, 1, 0), -cam["yaw"])
    for part in model.parts:
        if part["name"] in hide:
            continue
        m = model.materials[part["material"]]
        v, n = model.mesh(part)
        for hull in ([False, True] if m["line"] and outlines else [False]):
            q = v + n * m["line"] * hull
            s = project(q, cam, W, H)
            t = part["tris"]
            a, b, c = s[t[:, 0]], s[t[:, 1]], s[t[:, 2]]
            facing = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0]) < 0
            keep = ~facing if hull else np.ones(len(t), bool) if m["double"] else facing
            back = ~facing[keep]
            pos.append(s), nrm.append(n), uvs.append(part["uv"]), tris.append(t[keep] + base)
            mats.append(np.full(keep.sum(), part["material"]))
            line.append(np.where(back & (not hull), 2, int(hull)))
            base += len(v)
    pos, nrm, uvs, tris, mats, line = (np.concatenate(x) for x in (pos, nrm, uvs, tris, mats, line))
    raster(pos, tris, np.arange(len(tris)), zbuf, tri_buf, bary)
    img = np.zeros((H, W, 3)) + to_linear(np.array([int(background[i:i + 2], 16) for i in (1, 3, 5)]) / 255)
    yy, xx = np.nonzero(tri_buf >= 0)
    t, b = tri_buf[yy, xx], bary[yy, xx]
    if not cam["tall"]:  # perspective-correct
        b = b / pos[tris[t], 2]
        b /= b.sum(axis=1, keepdims=True)
    uv = np.einsum("nk,nki->ni", b, uvs[tris[t]])
    n = unit(np.einsum("nk,nki->ni", b, nrm[tris[t]]))
    n[line[t] == 2] *= -1
    light = unit(LIGHT)  # fixed in the world, as in the app
    if cam.get("light") == "camera":
        light = turned.T @ light
    lit = n @ light
    colour = np.zeros((len(t), 3))
    for i, m in enumerate(model.materials):
        at = np.flatnonzero(mats[t] == i)
        if not len(at):
            continue
        tex = sample(m["image"], uv[at]) if m["image"] is not None else 1.0
        x = lit[at] + m["shift"]
        k = np.clip((x + 1 - m["toony"]) / max(2 - 2 * m["toony"], 1e-3), 0, 1)[:, None]
        c = tex * (m["shade"] * (1 - k) + m["base"] * k) * 0.92 + tex * m["base"] * 0.06
        o = line[t][at] == 1
        c[o] = m["line_colour"]
        colour[at] = c
    img[yy, xx] = colour
    img = img.reshape(h, fine, w, fine, 3).mean(axis=(1, 3))
    out = Image.fromarray((to_srgb(img) * 255 + 0.5).astype(np.uint8))
    if mask:
        return out, (tri_buf >= 0).reshape(h, fine, w, fine).mean(axis=(1, 3)) > 0.5
    return out


def sheet(images, columns):
    w, h = max(i.width for i in images), max(i.height for i in images)
    out = Image.new("RGB", (w * columns, h * -(-len(images) // columns)), BACKGROUND)
    for k, im in enumerate(images):
        out.paste(im, (k % columns * w, k // columns * h))
    return out
