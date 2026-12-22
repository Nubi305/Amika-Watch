"""figure.py and pose_sheet.py on the script-made test humanoid and a made-up clip: no third-party file is needed."""
import json
import sys
from pathlib import Path

import numpy as np
import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import motion_import as mi  # noqa: E402
import pose_sheet as ps  # noqa: E402
from figure import PAPER, Figure  # noqa: E402

MODEL = HERE / "TestHumanoid.vrm"
STILL = np.array([0, 0, 0, 1.0])


@pytest.fixture(scope="module")
def figure():
    return Figure(MODEL)


def made_up(frames=31):
    """Both forearms up before her, the right one swinging."""
    a = np.zeros((frames, len(mi.BONES), 3))
    a[:, mi.B["leftUpperArm"]], a[:, mi.B["rightUpperArm"]] = (0, -20, -70), (0, 20, 70)
    a[:, mi.B["leftLowerArm"], 1] = -80
    a[:, mi.B["rightLowerArm"], 1] = 80 + 25 * np.sin(np.linspace(0, np.pi, frames))
    fingers = {b: np.repeat(STILL[None], frames, 0) for b in mi.FINGERS.values()}
    return mi.Clip("Made", mi.from_angles(*np.moveaxis(a, -1, 0)), np.zeros((frames, 3)), source={"fingers": fingers})


def ink(img):
    return np.abs(np.asarray(img) / 255.0 - PAPER).sum(-1) > 0.1


def test_the_figure_is_drawn_where_its_joints_are(figure):
    """A raised hand's pixels are at the place the JSON gives for it."""
    turns = {"leftUpperArm": mi.from_angles(0.0, 0.0, 40.0)}
    view = dict(size=(400, 380), middle=(0.0, 0.83), tall=1.76)
    hand = figure.pose(turns)[figure.bone["leftHand"]][0]
    x, y = ps.pixel(hand, view)
    assert x > 200  # her left is the picture's right
    near = (slice(int(y) - 3, int(y) + 4), slice(int(x) - 3, int(x) + 4))
    assert ink(figure.draw(turns, **view))[near].mean() > 0.4
    assert not ink(figure.draw({"leftUpperArm": mi.from_angles(0.0, 0.0, -80.0)}, **view))[near].any()


def test_what_is_nearer_hides_what_is_behind_from_either_side(figure):
    view = dict(size=(120, 120), middle=(0.0, 1.45), tall=0.4)
    front, back = (np.asarray(figure.draw({}, view=v, **view)).astype(int) for v in (0, 180))
    face = (slice(66, 78), slice(54, 66))
    assert front[face].mean() > back[face].mean() + 20  # skin before, dark hair behind


def test_a_bone_that_rests_turned_is_refused():
    with pytest.raises(ValueError, match="rests turned"):
        Figure(HERE / "TestRig.vrm")


def test_a_move_starts_and_ends_at_rest_on_planted_feet_and_the_other_arm_stays_down():
    move = ps.Move("m", "", made_up(), 0, 30, ("right",))
    clip = ps.played(move)
    assert clip.length == pytest.approx(0.5 + 1.0 + 0.6, abs=0.04)
    rest = ps.at_rest()[0][0]
    for k in (0, -1):
        for side in ("left", "right"):
            assert mi.angle(clip.rot[k, mi.B[side + "UpperArm"]], rest[mi.B[side + "UpperArm"]]) < 0.01
    assert mi.angle(clip.rot[:, mi.B["leftLowerArm"]], rest[mi.B["leftLowerArm"]]).max() < 0.01
    assert mi.angle(clip.rot[:, mi.B["rightLowerArm"]], rest[mi.B["rightLowerArm"]]).max() > 45
    pos, _ = mi.joints_at(clip.rot, clip.hips)
    assert np.ptp(pos["leftFoot"], axis=0).max() < 1e-4 and np.ptp(pos["rightFoot"], axis=0).max() < 1e-4
    step = mi.angle(clip.rot[1:], clip.rot[:-1]).max()
    assert step < 12  # no jump where the clip takes over or lets go


def test_the_stroke_is_the_far_point_of_the_swing_and_keys_are_in_order():
    move = ps.Move("m", "", made_up(), 0, 30, ("right",))
    keys, stroke = ps.keyed(move, ps.played(move))
    frames = [k for _, k in keys]
    assert frames == sorted(set(frames)) and keys[0] == ("rest", 0)
    assert stroke == pytest.approx(1.0, abs=0.07)


def test_a_sheet_is_written_with_its_joints(tmp_path):
    move = ps.Move("m", "made up", made_up(), 0, 30, ("right",))
    before = dict(mi.REST)
    try:
        ps.sheet(MODEL, move, tmp_path)
    finally:
        mi.REST.update(before)
    data = json.loads((tmp_path / "m.json").read_text())
    assert [k["key"] for k in data["keys"]] == list(range(1, len(data["keys"]) + 1))
    joint = data["keys"][2]["joints"]["rightHand"]
    assert joint["whole"] == ps.pixel(joint["m"], ps.BODY) and len(joint["pitch_yaw_roll"]) == 3
    assert data["model_sha256"] and data["clip"] == "Made.glb"
    from PIL import Image
    assert Image.open(tmp_path / "m.png").size[0] == ps.BODY["size"][0] * len(data["keys"])


def test_reach_puts_the_wrist_there_and_keeps_the_hand_turned_as_it_was():
    clip = made_up()
    pos, turn = mi.joints_at(clip.rot, clip.hips)
    goal = pos["leftHand"] + [0.03, 0.05, -0.02]
    out = mi.reach(clip, "left", goal)
    now, after = mi.joints_at(out.rot, out.hips)
    assert np.allclose(now["leftHand"], goal, atol=1e-6)
    assert mi.angle(after["leftHand"], turn["leftHand"]).max() < 1e-3
