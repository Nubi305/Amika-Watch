"""Writes parts (numpy arrays) as one VRM 1.0 file: skin, morph targets, MToon, springs, colliders. No Blender."""
from __future__ import annotations

import io
import json
import struct
from dataclasses import dataclass, field

import numpy as np
from PIL import Image


def linear(hex_colour: str) -> list[float]:
    """#rrggbb (sRGB) as glTF's linear factors."""
    c = np.array([int(hex_colour[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return [round(float(x), 6) for x in np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)]


@dataclass
class Part:
    """One mesh primitive. `skin` holds up to four (joint name index, weight) pairs a vertex, as two n x 4 arrays."""
    name: str
    material: str
    verts: np.ndarray
    tris: np.ndarray
    normals: np.ndarray
    uvs: np.ndarray
    joints: np.ndarray
    weights: np.ndarray
    morphs: dict[str, np.ndarray] = field(default_factory=dict)


@dataclass
class Material:
    name: str
    colour: str = "#ffffff"
    shade: str = "#cccccc"
    texture: Image.Image | None = None
    toony: float = 0.92
    shift: float = -0.05
    outline: float = 0.0
    outline_colour: str = "#000000"
    double_sided: bool = False
    alpha: str = "OPAQUE"
    rim: str = "#000000"
    render_queue: int = 0


@dataclass
class Skeleton:
    names: list[str] = field(default_factory=list)
    parents: list[int] = field(default_factory=list)
    heads: list[np.ndarray] = field(default_factory=list)

    def add(self, name: str, parent: str | None, head) -> int:
        self.names.append(name)
        self.parents.append(-1 if parent is None else self.names.index(parent))
        self.heads.append(np.asarray(head, float))
        return len(self.names) - 1

    def __getitem__(self, name: str) -> int:
        return self.names.index(name)


class Writer:
    def __init__(self) -> None:
        self.bin = bytearray()
        self.views: list[dict] = []
        self.accessors: list[dict] = []

    def view(self, data: bytes, target: int | None = None) -> int:
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def accessor(self, a: np.ndarray, kind: str, target: int | None = None, bounds: bool = False) -> int:
        code = {"f": 5126, "H": 5123, "I": 5125, "B": 5121}[a.dtype.char]
        acc = {"bufferView": self.view(a.tobytes(), target), "componentType": code, "count": len(a), "type": kind}
        if bounds:
            acc |= {"min": a.min(axis=0).tolist(), "max": a.max(axis=0).tolist()}
        self.accessors.append(acc)
        return len(self.accessors) - 1

    def sparse(self, delta: np.ndarray) -> int:
        """A morph target's offsets, holding only the vertices that move."""
        at = np.flatnonzero(np.abs(delta).max(axis=1) > 1e-6)
        if not len(at):
            at = np.array([0])
        idx = self.view(at.astype(np.uint16 if len(delta) < 65536 else np.uint32).tobytes())
        val = self.view(delta[at].astype(np.float32).tobytes())
        full = delta.astype(np.float32)
        self.accessors.append({
            "componentType": 5126, "count": len(delta), "type": "VEC3",
            "min": np.minimum(full.min(axis=0), 0).tolist(), "max": np.maximum(full.max(axis=0), 0).tolist(),
            "sparse": {"count": len(at), "indices": {"bufferView": idx, "componentType": 5123 if len(delta) < 65536 else 5125},
                       "values": {"bufferView": val}}})
        return len(self.accessors) - 1


def png(image: Image.Image) -> bytes:
    out = io.BytesIO()
    image.save(out, "PNG", optimize=True)
    return out.getvalue()


def write(path, name: str, skeleton: Skeleton, humanoid: list[str], parts: list[Part], materials: dict[str, Material],
          expressions: dict[str, dict], springs: list[dict], colliders: list[dict], groups: list[dict],
          authors: list[str]) -> dict:
    w = Writer()
    nodes = []
    for i, n in enumerate(skeleton.names):
        p = skeleton.parents[i]
        t = skeleton.heads[i] - (skeleton.heads[p] if p >= 0 else 0)
        nodes.append({"name": n, "translation": [round(float(x), 6) for x in t]})
    for i, p in enumerate(skeleton.parents):
        if p >= 0:
            nodes[p].setdefault("children", []).append(i)
    ibm = np.tile(np.eye(4, dtype=np.float32), (len(nodes), 1, 1))
    ibm[:, 3, :3] = -np.array(skeleton.heads, np.float32)  # column-major
    skin = {"joints": list(range(len(nodes))), "inverseBindMatrices": w.accessor(ibm.reshape(-1, 16), "MAT4"), "skeleton": 0}

    images, textures, mats, order, seen = [], [], [], {}, {}
    for m in materials.values():
        order[m.name] = len(mats)
        entry = {"name": m.name, "alphaMode": m.alpha, "doubleSided": m.double_sided,
                 "pbrMetallicRoughness": {"baseColorFactor": linear(m.colour) + [1.0], "metallicFactor": 0.0, "roughnessFactor": 0.9}}
        mtoon = {"specVersion": "1.0", "transparentWithZWrite": False, "renderQueueOffsetNumber": m.render_queue,
                 "shadeColorFactor": linear(m.shade), "shadingToonyFactor": m.toony, "shadingShiftFactor": m.shift,
                 "giEqualizationFactor": 0.9, "parametricRimColorFactor": linear(m.rim), "parametricRimFresnelPowerFactor": 4.0,
                 "parametricRimLiftFactor": 0.0, "rimLightingMixFactor": 1.0, "outlineWidthMode": "none"}
        if m.texture is not None:
            data = png(m.texture)
            if data not in seen:  # two materials with one picture share it
                seen[data] = len(textures)
                images.append({"bufferView": w.view(data), "mimeType": "image/png", "name": m.name})
                textures.append({"source": len(images) - 1, "sampler": 0})
            tex = {"index": seen[data]}
            entry["pbrMetallicRoughness"]["baseColorTexture"] = tex
            mtoon["shadeMultiplyTexture"] = tex
        if m.alpha == "MASK":
            entry["alphaCutoff"] = 0.5
        if m.outline:
            mtoon |= {"outlineWidthMode": "worldCoordinates", "outlineWidthFactor": m.outline,
                      "outlineColorFactor": linear(m.outline_colour), "outlineLightingMixFactor": 0.0}
        entry["extensions"] = {"VRMC_materials_mtoon": mtoon}
        mats.append(entry)

    meshes, binds = [], {}
    triangles = 0
    for part in parts:
        n = part.normals / np.maximum(np.linalg.norm(part.normals, axis=1, keepdims=True), 1e-9)
        ws = part.weights / part.weights.sum(axis=1, keepdims=True)
        prim = {"attributes": {
            "POSITION": w.accessor(part.verts.astype(np.float32), "VEC3", 34962, True),
            "NORMAL": w.accessor(n.astype(np.float32), "VEC3", 34962),
            "TEXCOORD_0": w.accessor(part.uvs.astype(np.float32), "VEC2", 34962),
            "JOINTS_0": w.accessor(part.joints.astype(np.uint16), "VEC4", 34962),
            "WEIGHTS_0": w.accessor(ws.astype(np.float32), "VEC4", 34962)},
            "indices": w.accessor(part.tris.astype(np.uint16 if len(part.verts) < 65536 else np.uint32).reshape(-1), "SCALAR", 34963),
            "material": order[part.material]}
        triangles += len(part.tris)
        mesh = {"name": part.name, "primitives": [prim]}
        node = len(nodes)
        if part.morphs:
            prim["targets"] = [{"POSITION": w.sparse(d)} for d in part.morphs.values()]
            mesh["extras"] = {"targetNames": list(part.morphs)}
            for i, key in enumerate(part.morphs):
                binds.setdefault(key, []).append({"node": node, "index": i, "weight": 1.0})
        nodes.append({"name": part.name, "mesh": len(meshes), "skin": 0})
        meshes.append(mesh)

    presets, custom = {}, {}
    for key, e in expressions.items():
        entry = {"isBinary": False, "overrideBlink": e.get("overrideBlink", "none"),
                 "overrideLookAt": "none", "overrideMouth": e.get("overrideMouth", "none")}
        if key in binds:
            entry["morphTargetBinds"] = binds[key]
        (presets if e.get("preset", True) else custom)[key] = entry
    vrm = {"specVersion": "1.0",
           "meta": {"name": name, "version": "1", "authors": authors, "licenseUrl": "https://vrm.dev/licenses/1.0/",
                    "avatarPermission": "onlyAuthor", "allowExcessivelyViolentUsage": False,
                    "allowExcessivelySexualUsage": False, "commercialUsage": "personalNonProfit",
                    "allowPoliticalOrReligiousUsage": False, "allowAntisocialOrHateUsage": False,
                    "creditNotation": "required", "allowRedistribution": False, "modification": "prohibited"},
           "humanoid": {"humanBones": {b: {"node": skeleton[b]} for b in humanoid}},
           "firstPerson": {"meshAnnotations": []},
           "lookAt": {"offsetFromHeadBone": [0.0, 0.06, 0.08], "type": "bone",
                      "rangeMapHorizontalInner": {"inputMaxValue": 90.0, "outputScale": 9.0},
                      "rangeMapHorizontalOuter": {"inputMaxValue": 90.0, "outputScale": 9.0},
                      "rangeMapVerticalDown": {"inputMaxValue": 90.0, "outputScale": 7.0},
                      "rangeMapVerticalUp": {"inputMaxValue": 90.0, "outputScale": 7.0}},
           "expressions": {"preset": presets} | ({"custom": custom} if custom else {})}
    node_of = lambda j: {k: ([round(float(x), 5) for x in v] if isinstance(v, (list, tuple, np.ndarray)) else v)
                         for k, v in j.items()} | {"node": skeleton[j["node"]]}
    doc = {"asset": {"version": "2.0", "generator": "her3d"}, "scene": 0,
           "scenes": [{"nodes": [0] + list(range(len(skeleton.names), len(nodes)))}],
           "nodes": nodes, "meshes": meshes, "skins": [skin], "materials": mats,
           "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
           "extensionsUsed": ["VRMC_vrm", "VRMC_materials_mtoon", "VRMC_springBone"],
           "extensions": {"VRMC_vrm": vrm, "VRMC_springBone": {
               "specVersion": "1.0", "colliders": [{"node": skeleton[c["node"]], "shape": c["shape"]} for c in colliders],
               "colliderGroups": groups,
               "springs": [{**s, "joints": [node_of(j) for j in s["joints"]]} for s in springs]}}}
    if images:
        doc |= {"images": images, "textures": textures}
    doc |= {"bufferViews": w.views, "accessors": w.accessors, "buffers": [{"byteLength": len(w.bin)}]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    data = bytes(w.bin) + b"\0" * (-len(w.bin) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(data)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(data), b"BIN\0") + data)
    return {"triangles": triangles, "nodes": len(nodes), "meshes": len(meshes)}
