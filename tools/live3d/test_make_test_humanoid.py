"""The 3D track's placeholder model (make_test_humanoid.py): the committed file is what the script writes, and it holds
what VRMKit's VRM 1.0 loader requires and what the runtime drives (docs/briefs/live-3d.md step 1)."""
import json
import struct
import sys
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import make_test_humanoid as m  # noqa: E402

COMMITTED = ROOT / "tools" / "live3d" / "TestHumanoid.vrm"

# VRM 1.0's required human bones (VRMC_vrm humanoid; VRMKit's VRM1.Humanoid.HumanBones decodes them as non-optional).
REQUIRED = ["hips", "spine", "head", "leftUpperLeg", "leftLowerLeg", "leftFoot", "rightUpperLeg", "rightLowerLeg",
            "rightFoot", "leftUpperArm", "leftLowerArm", "leftHand", "rightUpperArm", "rightLowerArm", "rightHand"]


def parse(data: bytes):
    magic, version, length = struct.unpack("<III", data[:12])
    assert (magic, version, length) == (0x46546C67, 2, len(data))
    json_len, json_type = struct.unpack("<II", data[12:20])
    assert json_type == 0x4E4F534A
    gltf = json.loads(data[20:20 + json_len])
    bin_len, bin_type = struct.unpack("<II", data[20 + json_len:28 + json_len])
    assert bin_type == 0x004E4942
    return gltf, data[28 + json_len:28 + json_len + bin_len]


@pytest.fixture(scope="module")
def model():
    return parse(m.make())


def read(gltf, binary, accessor):
    a = gltf["accessors"][accessor]
    view = gltf["bufferViews"][a["bufferView"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    fmt = {5126: "f", 5123: "H", 5125: "I"}[a["componentType"]]
    size = struct.calcsize(fmt)
    assert view["byteOffset"] % size == 0
    assert a["count"] * width * size <= view["byteLength"]
    flat = struct.unpack_from("<" + fmt * (a["count"] * width), binary, view["byteOffset"])
    return [flat[i:i + width] for i in range(0, len(flat), width)]


def test_git_keeps_the_file():
    # The app bundles it (project.yml): a path git ignores builds here and fails on CI's fresh checkout, as art/ did.
    import subprocess
    ignored = subprocess.run(["git", "check-ignore", "-q", str(COMMITTED)], cwd=ROOT, check=False)
    assert ignored.returncode == 1, f"git ignores {COMMITTED.relative_to(ROOT)}"


def test_the_committed_file_is_what_the_script_writes():
    assert COMMITTED.read_bytes() == m.make(), "run: python3 tools/live3d/make_test_humanoid.py tools/live3d/TestHumanoid.vrm"


def test_it_is_small():
    assert len(m.make()) < 512 * 1024


def test_vrm_1_0_with_every_required_human_bone(model):
    gltf, _ = model
    vrm = gltf["extensions"]["VRMC_vrm"]
    assert vrm["specVersion"] == "1.0"
    bones = vrm["humanoid"]["humanBones"]
    for bone in REQUIRED:
        assert bone in bones, bone
    for bone, ref in bones.items():
        assert gltf["nodes"][ref["node"]]["name"] == bone
    for ext in ("VRMC_vrm", "VRMC_springBone", "VRMC_materials_mtoon"):
        assert ext in gltf["extensionsUsed"]


def test_meta_names_our_own_license(model):
    meta = model[0]["extensions"]["VRMC_vrm"]["meta"]
    for key in ("name", "authors", "licenseUrl"):  # VRMKit's VRM1.Meta decodes these as non-optional
        assert meta[key]
    assert meta["licenseUrl"] == m.LICENSE_URL
    assert meta["allowRedistribution"] is True
    assert meta["modification"] == "allowModificationRedistribution"


def test_rest_pose_is_the_spec_t_pose_with_no_rotations(model):
    gltf, _ = model
    for node in gltf["nodes"]:
        assert "rotation" not in node and "scale" not in node and "matrix" not in node, node["name"]
    pos = dict((n, p) for n, _, p in m.JOINTS)
    assert pos["leftHand"][0] > pos["leftUpperArm"][0] > 0  # her left is +X
    assert pos["rightHand"][0] < pos["rightUpperArm"][0] < 0
    assert pos["leftUpperArm"][1] == pos["leftHand"][1]  # arms straight out
    assert pos["leftEye"][2] > 0  # facing +Z


def test_every_index_points_at_something(model):
    gltf, binary = model
    n_nodes = len(gltf["nodes"])
    for node in gltf["nodes"]:
        for c in node.get("children", []):
            assert 0 <= c < n_nodes
    children = [c for n in gltf["nodes"] for c in n.get("children", [])]
    assert len(children) == len(set(children)), "a node with two parents"
    for view in gltf["bufferViews"]:
        assert view["byteOffset"] + view["byteLength"] <= len(binary)
    skin = gltf["skins"][0]
    for j in skin["joints"]:
        assert 0 <= j < n_nodes
    assert gltf["accessors"][skin["inverseBindMatrices"]]["count"] == len(skin["joints"])


def test_skin_weights_are_normalised_and_joints_in_range(model):
    gltf, binary = model
    n_joints = len(gltf["skins"][0]["joints"])
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            joints = read(gltf, binary, prim["attributes"]["JOINTS_0"])
            weights = read(gltf, binary, prim["attributes"]["WEIGHTS_0"])
            positions = read(gltf, binary, prim["attributes"]["POSITION"])
            assert len(joints) == len(weights) == len(positions)
            for j, w in zip(joints, weights):
                assert abs(sum(w) - 1) < 1e-5
                assert all(0 <= x < n_joints for x in j)
            indices = [i[0] for i in read(gltf, binary, prim["indices"])]
            assert len(indices) % 3 == 0 and max(indices) < len(positions)


def test_inverse_bind_matrices_undo_each_joints_rest_place(model):
    gltf, binary = model
    skin = gltf["skins"][0]
    mats = read(gltf, binary, skin["inverseBindMatrices"])
    world = {}

    def walk(i, base):
        t = gltf["nodes"][i].get("translation", [0, 0, 0])
        p = tuple(b + x for b, x in zip(base, t))
        world[i] = p
        for c in gltf["nodes"][i].get("children", []):
            walk(c, p)

    for root in gltf["scenes"][0]["nodes"]:
        walk(root, (0.0, 0.0, 0.0))
    for j, mat in zip(skin["joints"], mats):
        assert [round(-x, 5) for x in world[j]] == [round(x, 5) for x in mat[12:15]]


def test_every_expression_the_runtime_drives_has_a_morph_target(model):
    gltf, binary = model
    presets = gltf["extensions"]["VRMC_vrm"]["expressions"]["preset"]
    for name in ("blink", "aa", "ih", "ou", "ee", "oh", "happy", "sad", "surprised", "relaxed"):
        bind = presets[name]["morphTargetBinds"][0]
        node = gltf["nodes"][bind["node"]]
        prim = gltf["meshes"][node["mesh"]]["primitives"][0]
        deltas = read(gltf, binary, prim["targets"][bind["index"]]["POSITION"])
        assert max(abs(c) for d in deltas for c in d) > 0.001, f"{name} moves nothing"
    face = next(mesh for mesh in gltf["meshes"] if mesh["name"] == "Face")
    assert len(face["weights"]) == len(face["primitives"][0]["targets"])


def test_blink_closes_the_eyes(model):
    gltf, binary = model
    presets = gltf["extensions"]["VRMC_vrm"]["expressions"]["preset"]
    bind = presets["blink"]["morphTargetBinds"][0]
    prim = gltf["meshes"][gltf["nodes"][bind["node"]]["mesh"]]["primitives"][0]
    pos = read(gltf, binary, prim["attributes"]["POSITION"])
    delta = read(gltf, binary, prim["targets"][bind["index"]]["POSITION"])
    head_y = dict((n, p) for n, _, p in m.JOINTS)["head"][1]
    eye = [i for i, p in enumerate(pos) if p[1] > head_y + 0.06]  # the eyes, above the mouth
    before = max(pos[i][1] for i in eye) - min(pos[i][1] for i in eye)
    after = max(pos[i][1] + delta[i][1] for i in eye) - min(pos[i][1] + delta[i][1] for i in eye)
    assert after < before * 0.15


def test_hair_and_skirt_springs_with_colliders_on_the_legs(model):
    gltf, _ = model
    sb = gltf["extensions"]["VRMC_springBone"]
    assert sb["specVersion"] == "1.0"
    names = {s["name"] for s in sb["springs"]}
    assert {"hairBack", "hairLeft", "hairRight", "skirtFront", "skirtBack", "skirtLeft", "skirtRight"} <= names
    for spring in sb["springs"]:
        assert len(spring["joints"]) >= 4
        for a, b in zip(spring["joints"], spring["joints"][1:]):
            assert b["node"] in gltf["nodes"][a["node"]].get("children", []), f"{spring['name']}: not a chain"
        for g in spring["colliderGroups"]:
            assert 0 <= g < len(sb["colliderGroups"])
    legs = next(g for g in sb["colliderGroups"] if g["name"] == "legs")
    leg_nodes = {gltf["nodes"][sb["colliders"][c]["node"]]["name"] for c in legs["colliders"]}
    assert {"leftUpperLeg", "rightUpperLeg", "leftLowerLeg", "rightLowerLeg"} <= leg_nodes
    for spring in sb["springs"]:
        if spring["name"].startswith("skirt"):
            assert sb["colliderGroups"].index(legs) in spring["colliderGroups"]


def test_materials_are_mtoon_1_0(model):
    gltf, _ = model
    for mat in gltf["materials"]:
        assert mat["extensions"]["VRMC_materials_mtoon"]["specVersion"] == "1.0"


def test_main_writes_the_file(tmp_path):
    out = tmp_path / "x" / "h.vrm"
    assert m.main(["make_test_humanoid.py", str(out)]) == 0
    assert out.read_bytes() == m.make()
    assert m.main(["make_test_humanoid.py"]) == 2


# The test rig (--rig, review-52): the same body made the way VRoid exports, in place of pixiv's sample (D-009).
RIG = ROOT / "tools" / "live3d" / "TestRig.vrm"
PRESETS = ["happy", "angry", "sad", "relaxed", "surprised", "aa", "ih", "ou", "ee", "oh", "blink", "blinkLeft",
           "blinkRight", "lookUp", "lookDown", "lookLeft", "lookRight", "neutral"]


@pytest.fixture(scope="module")
def rig():
    return parse(m.make(rig=True))


def world_matrices(gltf):
    """Each node's world matrix (row-major 4x4 lists), from its translation and rotation."""
    def local(n):
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        t = n.get("translation", [0, 0, 0])
        return [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w), t[0]],
                [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w), t[1]],
                [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y), t[2]], [0, 0, 0, 1]]

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]

    parent = {c: i for i, n in enumerate(gltf["nodes"]) for c in n.get("children", [])}
    out = {}

    def world(i):
        if i not in out:
            out[i] = local(gltf["nodes"][i]) if i not in parent else mul(world(parent[i]), local(gltf["nodes"][i]))
        return out[i]
    return {i: world(i) for i in range(len(gltf["nodes"]))}


def test_the_committed_rig_is_what_the_script_writes():
    assert RIG.read_bytes() == m.make(rig=True), "run: python3 tools/live3d/make_test_humanoid.py --rig tools/live3d/TestRig.vrm"
    assert len(RIG.read_bytes()) < 512 * 1024
    import subprocess
    assert subprocess.run(["git", "check-ignore", "-q", str(RIG)], cwd=ROOT, check=False).returncode == 1


def test_the_rig_is_made_up_and_its_own(rig):
    meta = rig[0]["extensions"]["VRMC_vrm"]["meta"]
    assert meta["name"] == "Amika test rig (generated)"
    assert meta["licenseUrl"] == "https://vrm.dev/licenses/1.0/"


def test_the_rigs_bones_rest_turned_each_its_own_way(rig):
    gltf, _ = rig
    bones = gltf["extensions"]["VRMC_vrm"]["humanoid"]["humanBones"]
    turns = [tuple(gltf["nodes"][b["node"]].get("rotation", [0, 0, 0, 1])) for b in bones.values()]
    assert all(abs(t[3]) < 0.9999 for t in turns), "a human bone rests at identity"
    assert len(set(turns)) == len(turns)


def test_the_rigs_rest_pose_is_the_humanoids_body(rig, model):
    # Same world joint positions, and each inverse bind matrix undoes its joint's world matrix: the mesh rests as drawn.
    gltf, binary = rig
    hum, _ = model
    rw, hw = world_matrices(gltf), world_matrices(hum)
    names = {n["name"]: i for i, n in enumerate(hum["nodes"])}
    for i, n in enumerate(gltf["nodes"]):
        if n["name"] in names:
            for k in range(3):
                assert abs(rw[i][k][3] - hw[names[n["name"]]][k][3]) < 1e-4, n["name"]
    skin = gltf["skins"][0]
    for joint, ibm in zip(skin["joints"], read(gltf, binary, skin["inverseBindMatrices"])):
        inv = [[ibm[c * 4 + r] for c in range(4)] for r in range(4)]  # column-major
        prod = [[sum(inv[r][k] * rw[joint][k][c] for k in range(4)) for c in range(4)] for r in range(4)]
        for r in range(4):
            for c in range(4):
                assert abs(prod[r][c] - (1 if r == c else 0)) < 1e-4, gltf["nodes"][joint]["name"]


def test_the_rig_has_all_18_presets_and_loose_springs(rig, model):
    gltf, _ = rig
    preset = gltf["extensions"]["VRMC_vrm"]["expressions"]["preset"]
    assert sorted(preset) == sorted(PRESETS)
    for name in ("lookUp", "lookDown", "lookLeft", "lookRight", "neutral"):
        assert preset[name]["morphTargetBinds"] == []
    for name in set(PRESETS) - {"lookUp", "lookDown", "lookLeft", "lookRight", "neutral"}:
        assert preset[name]["morphTargetBinds"], name
    stiff = [j["stiffness"] for s in gltf["extensions"]["VRMC_springBone"]["springs"] for j in s["joints"]]
    placeholder = [j["stiffness"] for s in model[0]["extensions"]["VRMC_springBone"]["springs"] for j in s["joints"]]
    assert max(stiff) < min(placeholder)
