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
        ours = bodyrig.draw_list(data["rig"], data["layers"], posed, data["rest"], data["skeleton_waist"],
                                 data.get("clips"), data.get("canvas"))
        assert [d["file"] for d in ours] == [d["file"] for d in posed["draws"]], n
        for mine, theirs in zip(ours, posed["draws"]):
            assert _near(mine["transform"], theirs["transform"]), (n, mine["file"])
            assert ("skin" in mine) == (theirs.get("skin") is not None), (n, mine["file"])
            for a, b in zip(mine.get("skin", []), theirs.get("skin") or []):
                assert _near(a, b), (n, mine["file"])
            assert abs(mine["opacity"] - theirs["opacity"]) < 1e-9, (n, mine["file"])
            assert mine.get("feather") == theirs.get("feather"), (n, mine["file"])
            assert (mine["x"], mine["y"], mine["width"], mine["height"]) == \
                (theirs["x"], theirs["y"], theirs["width"], theirs["height"])


def test_clips_play_as_amikacore_plays_them():
    """The frames with a clip: its frame over the canvas, her live head and face on top, feathered, at the neck point."""
    data = _swift_frames()
    seen = set()
    for posed in data["frames"]:
        c = posed.get("clip")
        clip = next((x for x in data["clips"] if c and x["name"] == c["name"]), None)
        if clip is None:
            continue
        shown = bodyrig.play_clip(clip, c["elapsed"])
        files = [d["file"] for d in posed["draws"]]
        if shown is None:
            continue
        at = files.index(clip["frames"][shown[0]]["file"])
        assert posed["draws"][at]["opacity"] == pytest.approx(shown[1])
        assert files[at + 1] == "head.png" and posed["draws"][at + 1]["feather"] == clip.get("feather", 12)
        seen.add((clip["name"], shown[0]))
    assert len({name for name, _ in seen}) == 2 and len(seen) >= 6


def _walk(own_head):
    clip = {"name": "walk", "canvas": {"width": 600, "height": 1000}, "fade_in": 2, "fade_out": 2,
            "frames": [{"file": f"w_{i}.png", "hold": 1} for i in range(1, 7)],
            "neck_track": [{"x": 320, "y": 240, "angle": 0}] * 6}
    if own_head is not None:
        clip["own_head"] = own_head
    return clip


def test_a_clip_with_its_own_head_draws_no_live_head_or_face():
    """`own_head` (AliveManifest.BodyClip.ownHead, OwnHeadClipTests): the frames carry her whole figure, so her head
    and face stay with the idle body and go with it; nothing is drawn over the clip frame. Made-up art only."""
    data = _swift_frames()
    posed = dict(data["frames"][0])
    posed["look"] = {"eyes": "open", "brows": "none", "mouth": "a", "blush": False}
    face_files = {"mouth_a.png", "mouth_o.png", "eyes_closed.png", "eyes_half.png", "blush.png"}

    def draws(own_head, elapsed):
        posed["clip"] = {"name": "walk", "elapsed": elapsed}
        return bodyrig.draw_list(data["rig"], data["layers"], posed, data["rest"], data["skeleton_waist"],
                                 [_walk(own_head)], data["canvas"])

    full = draws(True, 2.5 / 24)
    assert full[-1]["file"] == "w_3.png" and full[-1]["opacity"] == 1
    assert all(d["opacity"] == 0 for d in full[:-1])
    assert not any(d["file"] in face_files for d in full)
    assert all("feather" not in d for d in full if d["file"] == "head.png")
    early = draws(True, 0.5 / 24)
    assert early[-1]["file"] == "w_1.png" and 0 < early[-1]["opacity"] < 1
    assert any(d["file"] == "head.png" and d["opacity"] == 1 for d in early[:-1])
    assert any(d["file"] == "mouth_a.png" and d["opacity"] > 0 for d in early[:-1])
    # Without the flag (absent or false) her live head and mouth ride on top, as before.
    for flag in (None, False):
        riding = draws(flag, 2.5 / 24)
        at = [d["file"] for d in riding].index("w_3.png")
        assert riding[at + 1]["file"] == "head.png" and any(d["file"] == "mouth_a.png" for d in riding[at + 1:])


def test_a_clip_plays_once_fading_in_and_out():
    clip = {"name": "wave", "fade_in": 4, "fade_out": 4,
            "frames": [{"file": f"c{i}.png", "hold": h} for i, h in enumerate([2, 2, 3, 3, 2, 2])]}
    shown = [bodyrig.play_clip(clip, (k + 0.5) / 24) for k in range(14)]
    assert [s[0] for s in shown] == [0, 0, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 5]
    # Whatever the pack asks for, no fade is over two frames: a longer one shows two bodies.
    assert shown[0][1] == pytest.approx(0.5) and shown[1][1] == shown[12][1] == 1 and shown[13][1] == pytest.approx(0.5)
    assert bodyrig.play_clip(clip, 14.5 / 24) is None and bodyrig.play_clip(clip, -0.1) is None


def test_a_video_clip_plays_a_frame_per_neck_point_crossfading_two():
    # Step 7b: `video` in place of `frames`, one video frame per neck_track point, a 3-frame crossfade by default, played as 2.
    clip = {"name": "wave", "video": "clip_wave.mov", "canvas": {"width": 600, "height": 1000},
            "neck_track": [{"x": 300, "y": 200 + i, "angle": 0} for i in range(8)]}
    frames = bodyrig.clip_frames(clip)
    assert [(f["file"], f["video_frame"], f["hold"]) for f in frames] == [("clip_wave.mov", i, 1) for i in range(8)]
    shown = [bodyrig.play_clip(clip, (k + 0.5) / 24) for k in range(8)]
    assert [s[0] for s in shown] == list(range(8))
    assert shown[0][1] == pytest.approx(0.5) and shown[3][1] == 1 and shown[7][1] == pytest.approx(0.5)
    assert bodyrig.play_clip({**clip, "fade_in": 2}, 0.5 / 24)[1] == pytest.approx(0.5)
    assert bodyrig.play_clip(clip, 8.5 / 24) is None


def test_a_feathered_head_fades_at_its_bottom_edge():
    square = Image.new("RGBA", (20, 20), (0, 200, 0, 255))
    draws = [{"file": "h.png", "x": 0, "y": 0, "width": 20, "height": 20, "transform": list(bodyrig.IDENTITY),
              "opacity": 1.0, "feather": 10}]
    out = np.array(bodyrig.render_frame(draws, {"h.png": square}, (20, 20)))
    assert out[2, 10, 3] == 255 and out[9, 10, 3] == 255
    assert 0 < out[15, 10, 3] < 255 and out[19, 10, 3] < 20
    assert list(out[:, 10, 3]) == sorted(out[:, 10, 3], reverse=True)


def test_the_painted_arm_only_sways():
    data = _swift_frames()
    arm_part = next(p for p in data["rig"]["parts"] if p["bone"] == "arm_right")
    for posed in data["frames"]:
        draws = bodyrig.draw_list(data["rig"], data["layers"], posed, data["rest"], data["skeleton_waist"])
        d = next(x for x in draws if x["file"] == arm_part["file"])
        torso, upper, fore = d["skin"]
        turn = lambda a, b: bodyrig.wrapped(math.degrees(math.atan2(a[1], a[0]) - math.atan2(b[1], b[0])))  # noqa: E731
        sign = d["arm"].sign
        assert bodyrig.SWAY_SHOULDER[0] - 1e-9 <= sign * turn(upper, torso) <= bodyrig.SWAY_SHOULDER[1] + 1e-9
        assert bodyrig.SWAY_ELBOW[0] - 1e-9 <= sign * turn(fore, upper) <= bodyrig.SWAY_ELBOW[1] + 1e-9


def test_brows_are_drawn_as_solid_as_the_frame_says():
    raised = {"file": "brows_raised.png", "x": 0, "y": 0, "width": 4, "height": 2}
    layers = {"brows": {"default": None, "states": {"raised": raised}}}
    look = {"eyes": "open", "brows": "focused", "mouth": "closed", "blush": False}
    assert bodyrig.drawn_patches(layers, look) == [(raised, 1.0)]
    assert bodyrig.drawn_patches(layers, {**look, "brow_mix": 0.4}) == [(raised, 0.4)]
    assert bodyrig.drawn_patches(layers, {**look, "brow_mix": 0.0}) == []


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


# ---------------------------------------------------------------- skinned arms (AmikaCore ArmSkin.swift)

ARM_FIXTURE = alive.REPO_ROOT / "AmikaCore/Tests/AmikaCoreTests/Fixtures/arm-skin.json"


def _made_up_arm():
    data = json.loads(ARM_FIXTURE.read_text())
    return data, bodyrig.ArmSkin(data["side"], data["shoulder"], data["elbow"], data["wrist"])


def _edge(arm, p):
    def seg(a, b):
        d = b - a
        t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
        return np.hypot(*(p - (a + t[:, None] * d)).T)
    return np.minimum.reduce([seg(arm.shoulder, arm.elbow), seg(arm.elbow, arm.wrist),
                              np.hypot(*(p - arm.wrist).T) - 6])


def test_skinned_arm_matches_amikacore():
    """Forward and inverse maps, case for case, against the numbers ArmSkinTests wrote."""
    data, arm = _made_up_arm()
    assert len(data["cases"]) == 20
    for case in data["cases"]:
        bones = arm.bones(data["torso"], case["shoulder"], case["elbow"])
        assert all(_near(a, b) for a, b in zip(bones, case["bones"]))
        fwd = arm.forward(np.array(case["points"]), bones)
        assert np.abs(fwd - np.array(case["forward"])).max() < 1e-6
        probes = np.repeat(fwd, 2, axis=0)
        probes[1::2] += (7, 3)
        inv = arm.inverse(probes, bones, lambda p: _edge(arm, p) <= 16)
        for mine, theirs in zip(inv, case["inverse"]):
            assert np.isnan(mine[0]) == (theirs is None)
            if theirs is not None:
                assert _near(mine, theirs, 1e-6)


def test_every_painted_pixel_is_found_and_the_plain_step_is_not_enough():
    """Every 3 px of the made-up arm, the whole angle range: the bone-frame step finds every pixel within 0.75 px;
    the plain step (p += 0.85 (q - T(p))) misses some (ArmSkin.swift's note: 3,974 of 125,356 measured)."""
    _, arm = _made_up_arm()
    xs, ys = np.mgrid[130:200:3, 270:500:3]
    pts = np.stack([xs.ravel(), ys.ravel()], axis=1).astype(float)
    pts = pts[_edge(arm, pts) <= 15.5]
    opaque = (lambda p: _edge(arm, p) <= 16)
    found = plain = total = 0
    worst = 0.0
    for s in range(-45, 21, 5):
        for e in range(0, 101, 10):
            bones = arm.bones(bodyrig.IDENTITY, s, e)
            q = arm.forward(pts, bones)
            inv = arm.inverse(q, bones, opaque)
            ok = ~np.isnan(inv[:, 0])
            found += ok.sum()
            total += len(q)
            worst = max(worst, np.hypot(*(arm.forward(inv[ok], bones) - q[ok]).T).max())
            plain += (~np.isnan(arm.inverse(q, bones, opaque, bone_frame=False)[:, 0])).sum()
    assert found == total and worst < bodyrig.SKIN_TOLERANCE
    assert total - plain > 0.01 * total


def test_skinned_angles_are_clamped_and_zero_is_the_painting():
    data, arm = _made_up_arm()
    assert arm.bones(bodyrig.IDENTITY, -90, 170) == arm.bones(bodyrig.IDENTITY, -45, 100)
    bones = arm.bones(bodyrig.IDENTITY, 0, 0)
    pts = np.array(data["cases"][0]["points"])
    assert np.abs(arm.forward(pts, bones) - pts).max() < 1e-9
    frames = _swift_frames()
    for posed in frames["frames"]:
        s, e = arm.angles(frames["rest"], posed)
        assert -45 <= s <= 20 and 0 <= e <= 100


def test_render_bends_a_skinned_arm(tmp_path):
    """A made-up arm image bent at the elbow: the hand moves, the shoulder stays."""
    _, arm = _made_up_arm()
    w, h = 340, 560
    ys, xs = np.mgrid[0:h, 0:w]
    pts = np.stack([xs.ravel() + 0.5, ys.ravel() + 0.5], axis=1)
    img = np.zeros((h * w, 4), np.uint8)
    img[_edge(arm, pts) <= 16] = (180, 150, 140, 255)
    image = Image.fromarray(img.reshape(h, w, 4), "RGBA")
    bones = arm.bones(bodyrig.IDENTITY, -38, 80)
    draw = {"file": "arm.png", "x": 0, "y": 0, "width": w, "height": h, "opacity": 1.0,
            "transform": list(bodyrig.IDENTITY), "skin": [list(b) for b in bones], "arm": arm}
    out = np.array(bodyrig.render_frame([draw], {"arm.png": image}, (w, h)))
    hand = arm.forward(arm.wrist[None], bones)[0]
    assert out[int(hand[1]), int(hand[0]), 3] == 255
    assert out[int(arm.wrist[1]), int(arm.wrist[0]), 3] == 0          # the hand has left its painted place
    assert out[int(arm.shoulder[1]) + 4, int(arm.shoulder[0]), 3] == 255


def test_skinned_arms_are_cut_whole():
    img = stick_figure()
    masks = bodyrig.assign(img[..., 3], JOINTS)
    merged = bodyrig.skinned_arms(masks)
    for side in ("left", "right"):
        assert not any(f"{b}_{side}" in merged for b in ("upper_arm", "forearm", "hand"))
        whole = np.logical_or.reduce([masks[f"{b}_{side}"] for b in ("upper_arm", "forearm", "hand")])
        assert np.array_equal(merged[f"arm_{side}"], whole)
    bones = [p["bone"] for p in bodyrig.cut(img, merged)]
    assert bones.index("arm_left") < bones.index("head") and "upper_arm_left" not in bones
