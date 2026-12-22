"""beats.py on made-up hands: no model with fingers is in the repository."""
import sys
from pathlib import Path

import numpy as np
import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import beats  # noqa: E402
import motion_import as mi  # noqa: E402
from figure import Figure  # noqa: E402
from motion_import import B, BONES, joints_at, q_act, q_mul  # noqa: E402

FINGERS = {"Index": 0.022, "Middle": 0.003, "Ring": -0.016, "Little": -0.034}
JOINTS = ("Proximal", "Intermediate", "Distal")


class Hands:
    """Two straight-fingered hands on the test body's arms: all beats.hand_in_hand asks of a Figure."""
    bone = {s + n: s + n for s in beats.SIGN for n in ["Hand", "ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
            + [f + j for f in FINGERS for j in JOINTS]}
    place = {}

    def pose(self, turns, hips=(0, 0, 0)):
        rot = np.array([[turns.get(b, np.array([0, 0, 0, 1.0])) for b in BONES]])
        pos, turn = joints_at(rot, np.array([hips], float))
        out = {}
        for side, sign in beats.SIGN.items():
            at, q = pos[side + "Hand"][0], turn[side + "Hand"][0]
            put = lambda name, x, z, r=q: out.update({side + name: (at + q_act(q, np.array([sign * x, 0, z])), r)})  # noqa: E731, B023
            put("Hand", 0, 0)
            for n, x in zip(("Metacarpal", "Proximal", "Distal"), (0.02, 0.045, 0.07)):
                put("Thumb" + n, x, 0.035)
            for f, z in FINGERS.items():
                bend = turns.get(f"{side}{f}Proximal", np.array([0, 0, 0, 1.0]))
                here = at + q_act(q, np.array([sign * 0.08, 0, z]))
                for k, j in enumerate(JOINTS):
                    out[side + f + j] = (here + q_act(q_mul(q, bend), np.array([sign * 0.03 * k, 0, 0])), q)
        return out


def held(shape):
    rot = beats.solve(shape)
    return {b: rot[0, B[b]] for b in BONES}


def test_the_distance_between_two_lines_is_the_least_there_is():
    r = np.random.default_rng(5)
    p, q, a, b = r.uniform(-1, 1, (4, 40, 3))
    u = np.linspace(0, 1, 81)[:, None]
    for i, d in enumerate(beats.apart(p, q, a, b)):
        one, two = p[i] + (q[i] - p[i]) * u, a[i] + (b[i] - a[i]) * u
        looked = np.linalg.norm(one[:, None] - two[None], axis=-1).min()
        assert d <= looked + 1e-9 and d == pytest.approx(looked, abs=0.02)


def crossed():
    """The pose she had: her fingers straight through each other."""
    H, was = beats.H, beats.SHAPES["clasp"]
    return beats.Shape("", H((-0.046, 0.918, 0.186), (0.88, -0.46, -0.06), (0.0, 0.1, -1), was.right.elbow),
                       H((0.066, 0.912, 0.176), (-0.86, -0.50, 0.08), (-0.1, 0.15, -1), was.left.elbow))


def test_one_hand_over_the_other_touches_and_crossed_ones_are_found():
    hands = Hands()
    assert beats.hand_in_hand(hands, held(beats.SHAPES["clasp"])) < 0.003
    assert beats.hand_in_hand(hands, held(crossed())) > 0.008
    assert beats.hand_in_hand(hands, {}) == 0


def test_the_deepest_of_a_clip_is_its_worst_frame():
    good, bad = beats.solve(beats.SHAPES["clasp"])[0], beats.solve(crossed())[0]
    clip = mi.Clip("c", np.stack([good, bad, good]), np.zeros((3, 3)))
    deep = beats.deepest(Hands(), clip, lambda k: {b: clip.rot[k, B[b]] for b in BONES})
    assert deep.argmax() == 1 and deep[1] > 0.008


@pytest.mark.parametrize("name", beats.SHAPES)
def test_every_shape_is_written_out_as_it_was_solved(name):
    """The angles in MotionShapes.swift turn the arm as the solve did, on a real elbow."""
    shape = beats.SHAPES[name]
    rot = beats.solve(shape)
    for side, hand in (("right", shape.right), ("left", shape.left)):
        if not hand:
            continue
        said = beats.angles(rot, side)
        for part in ("UpperArm", "LowerArm", "Hand"):
            q = mi.from_angles(*said[part])
            assert abs(np.dot(q, rot[0, B[side + part]])) == pytest.approx(1, abs=1e-6)
        assert said["LowerArm"][2] == 0 and 0 <= said["LowerArm"][1] * -beats.SIGN[side] <= 160


def test_the_swift_file_has_every_shape():
    text = beats.SWIFT.read_text()
    for name, shape in beats.SHAPES.items():
        assert f"static let {name} = ArmShape(" in text
        assert (f"static let {name}Before = ArmShape(" in text) == (shape.before is not None)


def test_a_face_moves_only_the_vertices_its_shape_has():
    figure = Figure(HERE / "TestHumanoid.vrm")
    posed = figure.pose({})
    still, open_ = figure.skinned(posed)[0], figure.skinned(posed, {"aa": 1.0})[0]
    moved = np.linalg.norm(open_ - still, axis=-1) > 1e-6
    assert 0 < moved.sum() < 0.2 * len(moved)
    assert np.allclose(figure.skinned(posed, {"aa": 0.5})[0], (still + open_) / 2)
