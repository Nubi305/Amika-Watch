"""author.py on the test humanoid's own joints: no model file is needed."""
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import author  # noqa: E402
from motion_import import FPS, REST, joints_at, q_act  # noqa: E402
from motion_judge import measure, repeat  # noqa: E402


@pytest.mark.parametrize("side", ["left", "right"])
def test_an_arm_reaches_its_mark_on_its_hinge_with_the_hand_turned_as_asked(side):
    sign = author.SIGN[side]
    rot, hips = author.at_rest(1)[0], np.zeros((1, 3))
    wrist = REST[side + "UpperArm"] + [-sign * 0.05, -0.22, 0.2]
    fingers, palm = author.unit([-sign * 0.8, -0.5, 0.1]), (0, 0, -1)
    rot = author.arm(rot, hips, side, wrist, fingers, palm, (sign, -0.2, -0.4))
    pos, turn = joints_at(rot, hips)
    assert np.allclose(pos[side + "Hand"][0], wrist, atol=1e-6)
    assert np.allclose(q_act(turn[side + "Hand"], np.array([sign, 0, 0]))[0], fingers, atol=1e-6)
    assert q_act(turn[side + "Hand"], np.array([0, -1, 0]))[0] @ palm > 0.9
    assert measure(author.Clip("a", np.repeat(rot, 20, 0), np.repeat(hips, 20, 0), loops=False))["off_hinge"] < 0.01


def test_mirroring_twice_changes_nothing_and_once_swaps_the_hands():
    rot, hips, _, _ = author.solve(author.STANCES[2])
    once = author.mirrored(rot, hips)
    a, b = joints_at(rot, hips)[0], joints_at(*once)[0]
    assert np.allclose(a["leftHand"] * [-1, 1, 1], b["rightHand"], atol=1e-9)
    assert np.allclose(author.mirrored(*once)[0], rot)


def test_the_three_stances_differ_at_a_glance():
    hands = [np.concatenate([joints_at(c.rot, c.hips)[0][s + "Hand"][0] for s in author.SIGN])
             for c in map(author.standing, author.STANCES)]
    for i in range(3):
        for j in range(i):
            assert np.linalg.norm(hands[i] - hands[j]) > 0.12


@pytest.fixture(scope="module")
def long_run():
    return author.idle(7, 240)


def test_her_feet_stand_still_except_in_a_step(long_run):
    pos, _ = joints_at(long_run.rot, long_run.hips)
    for foot in ("leftFoot", "rightFoot"):
        speed = np.linalg.norm(np.diff(pos[foot][:, [0, 2]], axis=0), axis=-1) * FPS * 100
        up = pos[foot][:, 1] - REST[foot][1]
        down = np.minimum(up[1:], up[:-1]) < 0.002
        assert speed[down].max() < 1.0
        assert speed.max() > 3  # and she does step, or the check above says nothing
        assert np.mean(down) > 0.9


def test_no_stance_twice_running_and_no_fixed_order(long_run):
    names = [n for _, n in author.idle(3, 900).source["visits"]]
    assert all(a.rstrip("'") != b.rstrip("'") for a, b in zip(names, names[1:]))
    assert len(set(names)) == 6
    # No order of four that comes round again and again.
    fours = [tuple(names[i:i + 4]) for i in range(len(names) - 3)]
    assert max(fours.count(f) for f in fours) <= 3
    assert repeat(long_run) < 0.95


def test_nothing_jumps(long_run):
    pos, _ = joints_at(long_run.rot, long_run.hips)
    for joint in ("head", "hips", "leftHand", "rightHand"):
        step = np.linalg.norm(np.diff(pos[joint], axis=0), axis=-1)
        assert step.max() < 0.03                                   # under 0.9 m/s
        assert np.abs(np.diff(step)).max() < 0.008                 # and no kick in a single frame


def test_the_same_seed_is_the_same_idle_and_another_is_not():
    a, b, c = author.idle(5, 20), author.idle(5, 20), author.idle(6, 20)
    assert np.array_equal(a.rot, b.rot) and not np.allclose(a.rot, c.rot)


def test_the_wave_is_beside_her_head_on_a_real_elbow_and_ends_at_rest():
    w = author.wave()
    pos, turn = joints_at(w.rot, w.hips)
    k = int((author.WAVE_UP + 0.4) * FPS)
    tip = pos["rightHand"] + q_act(turn["rightHand"], np.array([-0.15, 0, 0]))
    assert tip[k, 1] > pos["head"][k, 1] and pos["rightLowerArm"][k, 1] < pos["rightUpperArm"][k, 1]
    assert pos["rightHand"][k, 0] < pos["head"][k, 0] - 0.12
    up = slice(int((author.WAVE_UP + 0.1) * FPS), int((author.WAVE_UP + author.WAVE_SWINGS) * FPS))
    turned = np.diff(np.sign(np.diff(tip[up, 0])))
    assert np.count_nonzero(turned) >= 3                            # out, in, out, in
    m = measure(w)
    assert m["off_hinge"] < 10 and m["in_head"] == 0 and m["in_torso"] == 0
    rest = author.at_rest(1)[0][0]
    assert np.allclose(np.abs(np.sum(w.rot[-1] * rest, -1))[8:16], 1, atol=1e-6)
    assert author.WAVE_UP + author.WAVE_SWINGS == pytest.approx(1.2, abs=0.05)
