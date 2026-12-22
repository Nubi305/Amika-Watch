"""The 3D factory on its made-up stand-in: the file it writes is a whole VRM 1.0 with a face that works."""
import json
import struct
import sys
from pathlib import Path

import numpy as np
import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import make  # noqa: E402
from face import Head, expressions, skin_mesh, warp  # noqa: E402

DESIGN = json.loads((HERE / "standin/design.json").read_text())


@pytest.fixture(scope="module")
def model(tmp_path_factory):
    out = tmp_path_factory.mktemp("her3d") / "a.vrm"
    info = make.build(DESIGN, out)
    data = out.read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    return info, json.loads(data[20:20 + size]), data


def test_same_design_writes_the_same_bytes(model, tmp_path):
    make.build(DESIGN, tmp_path / "b.vrm")
    assert (tmp_path / "b.vrm").read_bytes() == model[2]


def test_under_40k_triangles_and_no_redistribution(model):
    info, doc, _ = model
    assert info["triangles"] < 40_000
    meta = doc["extensions"]["VRMC_vrm"]["meta"]
    assert meta["allowRedistribution"] is False and meta["modification"] == "prohibited"


def test_every_expression_moves_the_face(model):
    presets = model[1]["extensions"]["VRMC_vrm"]["expressions"]["preset"]
    for name in ("aa", "ih", "ou", "ee", "oh", "blink", "happy", "sad", "surprised", "relaxed"):
        assert presets[name]["morphTargetBinds"], name


def test_human_bones_are_in_a_t_pose(model):
    doc = model[1]
    bones = doc["extensions"]["VRMC_vrm"]["humanoid"]["humanBones"]
    assert {"hips", "head", "leftHand", "rightFoot", "leftEye", "rightEye"} <= set(bones)
    assert all("rotation" not in n for n in doc["nodes"])


def test_hair_and_skirt_have_springs_and_the_skirt_meets_the_legs(model):
    s = model[1]["extensions"]["VRMC_springBone"]
    names = [x["name"] for x in s["springs"]]
    assert sum(n.startswith("HairBack") for n in names) >= 3 and sum(n.startswith("Skirt") for n in names) >= 8
    legs = s["colliderGroups"][0]
    assert legs["name"] == "legs" and len(legs["colliders"]) >= 4
    assert all(x["colliderGroups"] == [0] for x in s["springs"] if x["name"].startswith("Skirt"))


def test_a_blink_closes_both_lids_onto_one_line():
    head = Head(DESIGN)
    u, l = head.eye_lines(17)
    e = expressions()["blink"]
    x = np.linspace(u[1, 0], u[-2, 0], 15)
    apart = lambda a, b: np.abs(np.interp(x, a[:, 0], a[:, 1]) - np.interp(x, b[:, 0], b[:, 1])).max()
    assert apart(u, l) > 0.1 and apart(warp(head, e, u), warp(head, e, l)) < 0.004


def test_an_open_mouth_parts_the_lips():
    # The upper lip once followed the lower one down, and skin covered the open mouth.
    head = Head(DESIGN)
    u, l = head.mouth_lines(21)
    e = expressions()["aa"]
    assert (warp(head, e, u)[1:-1, 1] >= u[1:-1, 1] - 1e-9).all()
    assert warp(head, e, l)[10, 1] < l[10, 1] - 0.05


def test_no_skin_bridges_the_mouth_or_the_eyes():
    head = Head(DESIGN)
    v, tri, xy = skin_mesh(head)
    e = expressions()["aa"]
    q = v[:, :2].copy()
    front = np.isfinite(xy[:, 0])
    q[front] = warp(head, e, xy[front])
    for p in ([0.0, 0.11], [0.02, 0.12], [DESIGN["eye"]["x"], DESIGN["eye"]["y"]]):
        t = q[tri]
        side = lambda a, b: (b[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (p[0] - a[:, 0])
        s = np.stack([side(t[:, 0], t[:, 1]), side(t[:, 1], t[:, 2]), side(t[:, 2], t[:, 0])])
        hit = (s > 0).all(axis=0) & (v[tri][:, :, 2].min(axis=1) > 0.1)
        assert not hit.any(), p
