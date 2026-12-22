"""motion_import.py and motion_judge.py on made-up skeletons and made-up motion: no third-party clip is needed."""
import json
import struct
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import motion_import as mi  # noqa: E402
import motion_judge as mj  # noqa: E402

IDENTITY = np.array([0, 0, 0, 1.0])
UAL = mi.SKELETONS["ual"]


def still(frames=31, **angles):
    a = np.zeros((frames, len(mi.BONES), 3))
    a[:, mi.B["leftUpperArm"], 2], a[:, mi.B["rightUpperArm"], 2] = -72, 72
    for bone, v in angles.items():
        a[:, mi.B[bone]] = v
    feet = {s: np.repeat([[x, 0.0, 0.0]], frames, 0) for s, x in (("left", 0.1), ("right", -0.1))}
    return mi.Clip("made up", mi.from_angles(*np.moveaxis(a, -1, 0)), np.zeros((frames, 3)), source={"feet": feet})


def made_up_glb(path, turns, size=1.1):
    """A skeleton-only GLB with UAL's names, larger than her, every joint resting at its own skewed rotation, playing
    `turns` ({her bone: (frames, 4) local turns about the model's axes})."""
    order = [n for n, _, _ in mi.JOINTS if n in UAL]
    rest = {n: mi.q_axis([np.sin(i + 1), np.cos(2 * i), 0.3], 20.0 + 11 * i) for i, n in enumerate(order)}
    frames = len(next(iter(turns.values())))
    nodes, blob, views, accessors, channels, samplers = [], b"", [], [], [], []

    def store(values, kind):
        nonlocal blob
        data = np.asarray(values, "<f4").tobytes()
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)})
        accessors.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(values), "type": kind,
                          "max": [float(np.max(values))]})
        blob += data
        return len(accessors) - 1

    times = store((np.arange(frames) / mi.FPS)[:, None], "SCALAR")
    model = {}
    for i, n in enumerate(order):
        up = mi.PARENT[n]
        model[n] = mi.q_mul(model[up] if up else IDENTITY, turns.get(n, np.repeat(IDENTITY[None], frames, 0)))
        above = rest[up] if up else IDENTITY
        place = (mi.REST[n] - (mi.REST[up] if up else 0)) * size
        nodes.append({"name": UAL[n], "rotation": mi.q_mul(mi.q_inv(above), rest[n]).tolist(),
                      "translation": mi.q_act(mi.q_inv(above), place).tolist(), "children": []})
        if up:
            nodes[order.index(up)]["children"].append(i)
        parent_now = mi.q_mul(model[up], rest[up]) if up else IDENTITY
        values = mi.q_mul(mi.q_inv(np.broadcast_to(parent_now, (frames, 4))), mi.q_mul(model[n], rest[n]))
        samplers.append({"input": times, "output": store(values, "VEC4"), "interpolation": "LINEAR"})
        channels.append({"sampler": i, "target": {"node": i, "path": "rotation"}})
    g = {"asset": {"version": "2.0"}, "nodes": nodes, "bufferViews": views, "accessors": accessors,
         "animations": [{"channels": channels, "samplers": samplers}]}
    text = json.dumps(g).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 0) + struct.pack("<II", len(text), 0x4E4F534A) + text
                     + struct.pack("<II", len(blob), 0x004E4942) + blob)


def test_angles_are_motiondirectors_convention():
    # MotionTypes.swift: her left upper arm hangs at roll -72; pitch + turns the front down; yaw + turns to her left.
    hang = mi.q_act(mi.from_angles(0, 0, -72.0), np.array([1.0, 0, 0]))
    assert hang[1] == pytest.approx(-np.sin(np.radians(72)))
    front = np.array([0, 0, 1.0])
    assert mi.q_act(mi.from_angles(30.0, 0, 0), front)[1] < 0 < mi.q_act(mi.from_angles(0, 30.0, 0), front)[0]
    a = np.random.default_rng(1).uniform(-80, 80, (200, 3))
    assert np.allclose(mi.to_angles(mi.from_angles(*a.T)), a)


def test_retarget_gives_back_the_motion_whatever_the_rest_rotations(tmp_path):
    t = np.arange(31) / 30
    turns = {"leftUpperArm": mi.from_angles(10 * t, -30 * t, -70 + 20 * t), "chest": mi.from_angles(8 * t, 5 * t, 0 * t),
             "head": mi.from_angles(-12 * t, 25 * t, 4 * t)}
    made_up_glb(tmp_path / "c.glb", turns)
    clip = mi.retarget(tmp_path / "c.glb", "c")
    assert len(clip.rot) == 31
    for bone in UAL:
        want = turns.get(bone, np.repeat(IDENTITY[None], 31, 0))
        assert mi.angle(clip.rot[:, mi.B[bone]], want).max() < 0.05, bone


def test_planted_feet_stay_flat_and_still_while_the_hips_travel():
    clip = still()
    t = np.arange(31) / 30
    clip.hips = np.stack([0.02 * np.sin(6 * t), 0.01 * np.cos(6 * t), 0.01 * np.sin(3 * t)], -1)
    moving = mj.measure(clip)
    m = mj.measure(mi.plant(clip))
    assert moving["skate_max"] > 5
    assert m["skate_max"] < 0.01 and m["foot_height"] < 0.01
    assert 2 < m["knee_max"] < 45


def test_close_loop_and_stretch():
    clip = still(head=(0, 0, 0))
    clip.rot[:, mi.B["head"]] = mi.from_angles(np.linspace(0, 5, 31), np.zeros(31), np.zeros(31))
    assert mj.measure(clip)["seam_deg"] == pytest.approx(5, abs=0.01)
    closed = mi.close_loop(clip)
    assert mj.measure(closed)["seam_deg"] < 1e-3
    assert mi.stretch(closed, 3.0).length == pytest.approx(3.0)


def test_posture_takes_the_slouch_off_and_keeps_the_arms():
    slouch = still(chest=(12, 0, 0), head=(0, 10, 0))
    clip = still(chest=(12, 0, 0), head=(0, 10, 6))
    out = mi.posture(clip, slouch)
    assert mi.angle(out.rot[:, mi.B["chest"]], IDENTITY).max() < 1e-3
    assert mi.angle(out.rot[:, mi.B["head"]], IDENTITY).max() == pytest.approx(6, abs=0.2)
    _, was = mi.joints_at(clip.rot, clip.hips)
    _, now = mi.joints_at(out.rot, out.hips)
    assert mi.angle(was["leftHand"], now["leftHand"]).max() < 1e-3


def test_touch_puts_the_hand_where_it_means_to():
    clip = still(rightUpperArm=(0, 60, 50), rightLowerArm=(0, 90, 0))
    at = np.array([0, -0.1, 0.12])
    out = mi.touch(clip, "right", at)
    pos, turn = mi.joints_at(out.rot, out.hips)
    tip = pos["rightHand"] + mi.q_act(turn["rightHand"], np.array([-0.1, 0, 0]))
    assert np.allclose(tip - (pos["head"] + mi.HEAD_CENTRE), at, atol=1e-3)
    assert np.allclose(np.linalg.norm(pos["rightHand"] - pos["rightLowerArm"], axis=-1), 0.22)


def test_a_hand_in_the_body_is_seen_and_a_clear_one_is_not():
    assert mj.measure(still(rightUpperArm=(0, 0, 30)))["in_torso"] == 0
    assert mj.measure(still(rightUpperArm=(0, 0, 72), rightLowerArm=(0, 0, 80)))["in_torso"] > 1


def test_a_leg_out_of_the_skirt_is_seen_and_a_standing_one_is_not():
    assert mj.measure(still())["in_leg_out"] == 0
    assert mj.measure(still(leftUpperLeg=(-50, 0, 0)))["in_leg_out"] > 2


def test_a_loop_repeats_and_noise_does_not():
    t = np.arange(76) / 30
    loop = still(76)
    loop.rot[:, mi.B["head"]] = mi.from_angles(5 * np.sin(2 * np.pi * t / 2.5), 0 * t, 0 * t)
    assert mj.repeat(loop) > 0.99
    rng = np.random.default_rng(2)
    run = still(1800)
    walk = np.cumsum(rng.normal(size=(1800, 3)), 0) * 0.3
    run.rot[:, mi.B["head"]] = mi.from_angles(*(walk - walk.mean(0)).T)
    run.loops = False
    assert mj.repeat(run) < 0.95


@pytest.mark.parametrize("same_name", [False, True])
def test_layers_are_what_is_left_over_the_base_idle(same_name):
    """The base idle's crossfade is found again, beginning between two frames, also when the same idle comes back on the
    other foot, which the trace does not name."""
    hip = np.zeros((22, 3))
    hip[mi.B["leftUpperArm"]], hip[mi.B["rightUpperArm"]] = (41, -41.5, -80), (3, 22, 78)
    rest = np.zeros((22, 3))  # whole numbers, as in a dump
    rest[mi.B["leftUpperArm"]], rest[mi.B["rightUpperArm"]] = (3, -22, -78), (3, 22, 78)
    before, after = hip, (mj.mirrored(hip) if same_name else rest)
    t = np.arange(300)
    u = np.clip((t - 99.6) / 30 / 1.4, 0, 1)
    w = (u ** 3 * (u * (u * 6 - 15) + 10))[:, None, None]
    layer = np.zeros((300, 22, 3))
    layer[:, :, 2] = 1.5 * np.sin(t / 40)[:, None]
    a = before + (after - before) * w + layer
    rows = np.concatenate([a.reshape(300, 66), np.zeros((300, 3))], -1).tolist()
    names = ["handOnHip"] * 300 if same_name else ["handOnHip"] * 100 + ["rest"] * 200
    stills = {"handOnHip": np.array(hip), "rest": np.array(rest)}
    delta, _ = mj.layers_of({"frames": rows, "playing": names}, stills)
    assert np.abs(delta - layer).max() < 0.5


def test_the_mannequin_draws():
    clip = still()
    img = np.asarray(mj.Mannequin().draw(clip.rot[0], clip.hips[0], 0, (80, 140))).astype(int)
    assert (np.abs(img - img[0, 0]).sum(-1) > 60).mean() > 0.05


def test_the_skirt_hides_the_thighs_behind_it():
    """The renderer once sorted whole faces: bare leg showed through the skirt of a clip whose legs were inside it."""
    clip = still(leftUpperLeg=(-10, 9, 0), rightUpperLeg=(-5, -9, 0), leftLowerLeg=(12, 0, 0), rightLowerLeg=(7, 0, 0))
    assert mj.measure(clip)["in_leg_out"] == 0
    w, h = 136, 232
    img = np.asarray(mj.Mannequin().draw(clip.rot[0], clip.hips[0], 0, (w, h))).astype(int)
    row = lambda y: int(h - 0.06 * h - y * h / 1.85)  # noqa: E731
    skirt = img[row(0.80):row(0.56), w // 2 - 12:w // 2 + 12]
    assert (skirt[..., 2] > skirt[..., 0]).all()  # blue cloth, no skin


def test_a_clip_under_the_live_layers_keeps_its_feet_where_it_stands():
    n = 60
    clip = mi.Clip("c", np.tile([0, 0, 0, 1.0], (n, len(mi.BONES), 1)), np.zeros((n, 3)), loops=False)
    clip.source["feet"] = {s: np.zeros((n, 3)) for s in ("left", "right")}
    clip = mi.plant(clip)
    sway = np.sin(np.arange(n) / 9)
    delta = np.zeros((n, len(mi.BONES), 3))
    delta[:, mi.B["hips"], 2] = 4 * sway  # the pelvis rolls and travels 3 cm
    moved = mj.layered(clip, delta, np.stack([0.03 * sway, 0 * sway, 0.004 * sway], -1), "c")
    pos, turn = mi.joints_at(moved.rot, moved.hips)
    for foot in ("leftFoot", "rightFoot", "leftToes", "rightToes"):
        assert np.ptp(pos[foot], axis=0).max() < 1e-5
    assert np.ptp(moved.hips[:, 0]) > 0.05
