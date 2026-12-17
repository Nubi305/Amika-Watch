"""Tests for art/bodyrig.py (art/MANIFEST.md "Body"): a full-body picture cut into
the rig's parts. Every picture here is a stick figure drawn with numpy, never a
portrait or likeness (D-009). No model is loaded.
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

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


# ---------------------------------------------------------------- the renderer against AmikaCore's numbers

def _swift_frames():
    return json.loads(bodyrig.DEFAULT_FRAMES.read_text())


def _near(a, b, tol=1e-6):
    return len(a) == len(b) and all(abs(x - y) <= tol for x, y in zip(a, b))


def test_every_part_moves_as_amikacore_moves_it():
    """Frame for frame, part for part: the transforms Swift's BodyRig.transform wrote (BodyRigFramesTests)."""
    data = _swift_frames()
    assert len(data["frames"]) >= 10
    for n, posed in enumerate(data["frames"]):
        ours = bodyrig.draw_list(data["rig"], data["layers"], posed, data["rest"], data["skeleton_waist"])
        assert [d["file"] for d in ours] == [d["file"] for d in posed["draws"]], n
        for mine, theirs in zip(ours, posed["draws"]):
            assert _near(mine["transform"], theirs["transform"]), (n, mine["file"])
            assert abs(mine["opacity"] - theirs["opacity"]) < 1e-9, (n, mine["file"])
            assert (mine["x"], mine["y"], mine["width"], mine["height"]) == \
                (theirs["x"], theirs["y"], theirs["width"], theirs["height"])


def test_the_face_rides_the_head_part():
    data = _swift_frames()
    seen = set()
    for posed in data["frames"]:
        face = bodyrig.drawn_patches(data["layers"], posed["look"])
        assert [p["file"] for p, _ in face] == [f["file"] for f in posed["face"]]
        assert [o for _, o in face] == pytest.approx([f["opacity"] for f in posed["face"]])
        draws = posed["draws"]
        head = max(i for i, d in enumerate(draws) if d["file"] == "head.png")
        for i, d in enumerate(draws[head + 1:head + 1 + len(face)]):
            assert d["transform"] == draws[head]["transform"]
            seen.add(d["file"])
    assert {"mouth_a.png", "mouth_o.png", "blush.png"} <= seen


def test_the_frames_reach_the_turn_limits():
    data = _swift_frames()
    rig, rest, waist = data["rig"], data["rest"], data["skeleton_waist"]
    head = next(p for p in rig["parts"] if p["bone"] == "head")
    arm = next(p for p in rig["parts"] if p["bone"] == "upper_arm_left")
    rest_arm = math.degrees(math.atan2(rest["joints"]["elbow_left"]["y"] - rest["joints"]["shoulder_left"]["y"],
                                       rest["joints"]["elbow_left"]["x"] - rest["joints"]["shoulder_left"]["x"]))
    head_turns, arm_turns = [], []
    for posed in data["frames"]:
        t = bodyrig.part_transform(rig, head, posed, rest, waist)
        head_turns.append(math.degrees(math.atan2(t[1], t[0])))
        t = bodyrig.part_transform(rig, arm, posed, rest, waist)
        # the arm's stretch is along itself; its turn is how the rest direction is carried
        r = math.radians(rest_arm)
        v = (t[0] * math.cos(r) + t[2] * math.sin(r), t[1] * math.cos(r) + t[3] * math.sin(r))
        arm_turns.append(bodyrig.wrapped(math.degrees(math.atan2(v[1], v[0])) - rest_arm))
    assert max(abs(a) for a in head_turns) == pytest.approx(bodyrig.HEAD_LIMIT)
    assert max(abs(a) for a in arm_turns) == pytest.approx(bodyrig.UPPER_ARM_LIMIT)


def test_rotation_matches_vtransform():
    t = bodyrig.rotation(90, (10, 0))
    assert _near(bodyrig.apply(t, (20, 0)), (10, 10))     # clockwise on screen, y down
    assert _near(bodyrig.then(t, bodyrig.inverted(t)), bodyrig.IDENTITY)


def test_render_draws_a_part_where_its_transform_puts_it(tmp_path):
    square = Image.new("RGBA", (10, 10), (255, 0, 0, 255))
    draws = [{"file": "sq.png", "x": 0, "y": 0, "width": 20, "height": 20,
              "transform": list(bodyrig.translation(30, 40)), "opacity": 0.5}]
    out = np.array(bodyrig.render_frame(draws, {"sq.png": square}, (100, 100)))
    assert out[50, 40, 3] == pytest.approx(128, abs=1) and out[50, 40, 0] == 255
    assert out[30, 20, 3] == 0 and out[70, 60, 3] == 0


def test_render_refuses_paths_in_the_repository(tmp_path):
    assert bodyrig.main(["render", "--manifest", str(Path(__file__)), "--parts", str(tmp_path),
                         "--out", str(Path(__file__).parent / "frames_here")]) == 2


def test_render_writes_a_frame_per_pose(tmp_path):
    data = _swift_frames()
    parts = tmp_path / "parts"
    parts.mkdir()
    for part in data["rig"]["parts"]:
        Image.new("RGBA", (10, 10), (90, 90, 120, 255)).save(parts / part["file"])
    manifest = {"canvas": {"width": 240, "height": 460}, "layers": data["layers"], "body": data["rig"]}
    (tmp_path / "manifest.json").write_text(json.dumps(manifest))
    assert bodyrig.main(["render", "--manifest", str(tmp_path / "manifest.json"), "--parts", str(parts),
                         "--out", str(tmp_path / "out")]) == 0
    assert len(list((tmp_path / "out").glob("frame_*.png"))) == len(data["frames"])
