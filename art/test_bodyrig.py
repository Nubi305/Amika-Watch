"""Tests for art/bodyrig.py (art/MANIFEST.md "Body"): a full-body picture cut into
the rig's parts. Every picture here is a stick figure drawn with numpy, never a
portrait or likeness (D-009). No model is loaded.
"""
import json
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import alive  # noqa: E402
import bodyrig  # noqa: E402

# The skeleton of AmikaCore's BodySkeleton, doubled (canvas px).
JOINTS = {name: {"x": x * 2, "y": y * 2} for name, (x, y) in {
    "neck": (120, 126), "waist": (120, 214), "shoulder_left": (86, 142), "elbow_left": (78, 195),
    "wrist_left": (76, 245), "shoulder_right": (154, 142), "elbow_right": (162, 195), "wrist_right": (164, 245),
    "hip_left": (108, 252), "knee_left": (107, 345), "ankle_left": (107, 438), "hip_right": (132, 252),
    "knee_right": (133, 345), "ankle_right": (133, 438),
}.items()}


def _line(img, a, b, r, colour):
    h, w = img.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    d = bodyrig._segment_distance(xs.astype(float), ys.astype(float), a, b)
    img[d <= r] = colour


def stick_figure():
    img = np.zeros((960, 480, 4), np.uint8)
    p = {k: (v["x"], v["y"]) for k, v in JOINTS.items()}
    grey, dark = (200, 200, 200, 255), (120, 120, 140, 255)
    for a, b in bodyrig.SEGMENTS.values():
        _line(img, p[a], p[b], 14, grey)
    _line(img, p["neck"], (240, 150), 46, dark)          # a round head above the neck
    _line(img, (150, 160), (140, 420), 16, dark)          # a tail hanging beside the head, screen left
    for side in ("left", "right"):
        w = np.array(p[f"wrist_{side}"])
        _line(img, tuple(w), tuple(w + (0, 24)), 10, grey)   # hands
    return img


def test_every_opaque_pixel_is_in_exactly_one_part():
    img = stick_figure()
    masks = bodyrig.assign(img[..., 3], JOINTS, {"tail_left": alive.Box(120, 140, 50, 300)})
    total = np.zeros(img.shape[:2], int)
    for m in masks.values():
        total += m
    assert np.all(total[img[..., 3] > 8] == 1)
    assert np.all(total[img[..., 3] <= 8] == 0)
    for bone in ("head", "torso", "hand_left", "hand_right", "shin_left", "forearm_right", "skirt", "tail_left"):
        assert bone in masks, bone


def test_parts_land_where_their_bones_are():
    img = stick_figure()
    masks = bodyrig.assign(img[..., 3], JOINTS)
    ys, xs = np.nonzero(masks["head"])
    assert ys.max() <= JOINTS["neck"]["y"] + 1
    ys, xs = np.nonzero(masks["shin_left"])
    assert xs.mean() < 240 and ys.min() > JOINTS["waist"]["y"]
    ys, xs = np.nonzero(masks["hand_right"])
    assert ys.mean() > JOINTS["wrist_right"]["y"] - 4 and xs.mean() > 240


def test_cut_overlaps_and_stays_on_the_canvas():
    img = stick_figure()
    parts = bodyrig.cut(img, bodyrig.assign(img[..., 3], JOINTS), overlap=6)
    names = [p["name"] for p in parts]
    assert names[-1] == "head" and names.index("skirt") < names.index("torso")
    for p in parts:
        assert p["x"] >= 0 and p["y"] >= 0 and p["x"] + p["width"] <= 480 and p["y"] + p["height"] <= 960
        assert p["pixels"].shape[:2] == (p["height"], p["width"])
    # Overlap: the torso's cut reaches past the waist into the skirt's pixels.
    torso = next(p for p in parts if p["name"] == "torso")
    assert torso["y"] + torso["height"] > JOINTS["waist"]["y"] + 3


def test_missing_joints_are_named():
    joints = dict(JOINTS)
    del joints["knee_right"]
    assert bodyrig.check_joints(joints) == ["missing joint knee_right"]


def test_main_writes_parts_and_the_manifest_body(tmp_path):
    img = stick_figure()
    image = tmp_path / "body.png"
    alive.save_png(img, image)
    joints = tmp_path / "joints.json"
    joints.write_text(json.dumps(JOINTS))
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({"schema": "amika-alive/1"}))
    out = tmp_path / "parts"
    assert bodyrig.main(["--image", str(image), "--joints", str(joints), "--out", str(out),
                         "--manifest", str(manifest)]) == 0
    body = json.loads(manifest.read_text())["body"]
    assert set(bodyrig.REQUIRED_JOINTS) <= set(body["joints"])
    assert any(p["bone"] == "head" for p in body["parts"])
    for p in body["parts"]:
        assert (out / p["file"]).exists()


def test_refuses_paths_inside_the_repository(tmp_path, capsys):
    joints = tmp_path / "joints.json"
    joints.write_text(json.dumps(JOINTS))
    code = bodyrig.main(["--image", str(alive.REPO_ROOT / "docs" / "x.png"), "--joints", str(joints),
                         "--out", str(tmp_path / "o")])
    assert code == 2
    assert "inside the repository" in capsys.readouterr().err


@pytest.mark.parametrize("r", [0, 3])
def test_dilate_is_round(r):
    m = np.zeros((11, 11), bool)
    m[5, 5] = True
    d = bodyrig._dilate(m, r)
    assert d.sum() == {0: 1, 3: 29}[r]
