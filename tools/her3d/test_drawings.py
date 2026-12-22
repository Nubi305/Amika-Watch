"""From drawings alone: the made-up sheet in standin_drawn is read, built and compared with itself."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import contact  # noqa: E402
import drawings  # noqa: E402
import face  # noqa: E402
import hair  # noqa: E402
import head_parts  # noqa: E402
import likeness  # noqa: E402
import make  # noqa: E402
import preview  # noqa: E402
import render  # noqa: E402
import tune  # noqa: E402

SHEET = HERE / "standin_drawn"


@pytest.fixture(scope="module")
def drawn(tmp_path_factory):
    design, reader = drawings.read(SHEET)
    out = tmp_path_factory.mktemp("drawn") / "a.vrm"
    info = make.build(design, out)
    return design, reader, out, info


def test_as_built_she_comes_close_to_the_drawings(drawn):
    """Before her springs move; test_offline.py holds the finished, tuned file to the same bar."""
    design, reader, out, info = drawn
    assert info["triangles"] < 40_000
    m = render.Model(out)
    m.settle = lambda seconds: None
    report, shots = likeness.compare(m, design, reader)
    for view in ("front", "side", "back"):
        assert report[view]["silhouette"] >= 0.92 and report[view]["colour"] <= 13, (view, report[view])
    assert len(report["most_off"]) == 3
    assert likeness.side_by_side(shots).width > 1000


def test_the_back_hair_is_seen_as_low_as_drawn(drawn):
    """Its ends once hung inside the skirt, 12 cm short to the eye; the outlines' overlap can't tell, with the skirt behind."""
    _, reader, out, _ = drawn
    d, m = reader.back, render.Model(out)
    drawn_low = (d.ground - np.flatnonzero(d.of("hair").sum(axis=1) > 3)[-1]) / d.px
    m.pose({})
    cam = render.camera([0, 0.85, 0], np.pi, tall=1.7)
    whole, bare = (np.asarray(render.draw(m, cam, 400, 850, hide=h, fine=1), float) for h in ((), ("HairBack",)))
    low = np.flatnonzero((np.abs(whole - bare).max(axis=-1) > 30).sum(axis=1) > 2)[-1]
    assert 1.7 - low * 1.7 / 850 == pytest.approx(drawn_low, abs=0.04)


def test_nothing_shows_between_the_belt_and_the_skirt(drawn):
    """The blouse once hung out below the belt in a jagged edge."""
    m = render.Model(drawn[2])
    m.pose({})
    m.reset()
    belt = m.mesh(next(p for p in m.parts if p["name"] == "Belt"))[0]
    low = belt[:, 1].min()
    for yaw in (0.0, 0.6, np.pi / 2, np.pi):
        cam = render.camera([0, low - 0.05, 0], yaw, tall=0.10)
        whole, bare = (np.asarray(render.draw(m, cam, 500, 200, hide=("HairBack", *h), fine=1, outlines=False), float)[6:] for h in ((), ("Top", "TopYoke")))
        assert (np.abs(whole - bare).max(axis=-1) > 8)[:, 170:330].sum() == 0, yaw  # her middle: a sleeve is no part of it


def test_legs_and_shoes_are_the_drawings_own(drawn):
    design, reader, out, _ = drawn
    m = render.Model(out)
    m.pose({})
    boot = m.mesh(next(p for p in m.parts if p["name"] == "BootLeft"))[0]
    for y, front, side in ((0.10, 0.037, 0.059), (0.26, 0.050, 0.070)):  # the outline on the sheet at those heights, 1086 pixels a metre
        near = boot[np.abs(boot[:, 1] - y) < 0.016]
        assert abs(np.ptp(near[:, 0]) - front) < 0.008 and abs(np.ptp(near[:, 2]) - side) < 0.015, (y, np.ptp(near, axis=0))
    sides, middle = design["outfit"]["shoe"]
    assert abs(sides - (1896 - 1790) / 1086) < 0.006 and middle < sides


def test_shade_is_the_drawn_shade_and_no_darker():
    """Multiplied into a skin-coloured texture as it was, the shade came out twice as dark: a brown patch by the ear."""
    skin, shade = "#f9dccb", "#e6ac98"
    seen = [a * b / 255 for a, b in zip(head_parts.rgb(skin), head_parts.rgb(head_parts.tint(skin, shade)))]
    assert np.abs(np.array(seen) - head_parts.rgb(shade)).max() <= 1


def test_the_face_is_as_wide_as_its_jaw_marks(drawn):
    # The jaw was once squeezed along with the eye's outer corner, and the face came out a fifth too narrow.
    design, reader, *_ = drawn
    f = reader.s["front"]
    x, y = max((reader.face_xy(p) for p in f["jaw"]), key=lambda q: q[0])
    w = design["head"]["width"]
    assert max(b for _, b in w) == pytest.approx(x, rel=0.05)


def test_nothing_on_the_face_hangs_past_its_edge(drawn):
    design = drawn[0]
    import head_parts
    head = face.Head(design)
    for name, p in head_parts.build(head).items():
        if name.startswith(("White", "Lash", "Lower", "Crease", "Brow")):
            x, y = np.abs(p["verts"][:, 0]), p["verts"][:, 1]
            t = np.where(y < 0.5, (y - head.jaw(x)) / (0.5 - head.jaw(x)) * 0.5, y)
            assert (x <= head.w(np.maximum(t, 0)) + 0.006).all(), name


def test_the_springs_leave_her_as_drawn(drawn):
    """No collider pushes at rest: the skirt once stood a hand's width too wide after tuning."""
    m = render.Model(drawn[2])
    for name, chain in tune.chains(m).items():
        m.pose({})
        want = m.P[chain[-1]["tail"]]
        assert np.linalg.norm(tune.tip(m, chain) - want) < 0.004, name


def test_a_hanging_tip_fails_the_tuner():
    good = (0.15, 1, 1.0, 0.3, 0.01)
    assert tune.passes(good) and not tune.passes((*good[:4], 0.08))
    assert tune.cost(good) < 0.5 < tune.cost((*good[:4], 0.08))


def test_a_setting_overrules_the_drawing(tmp_path):
    shutil.copytree(SHEET, tmp_path / "s")
    s = json.loads((SHEET / "settings.json").read_text()) | {"set": {"mouth": {"curve": 0.31}}}
    (tmp_path / "s/settings.json").write_text(json.dumps(s))
    assert drawings.read(tmp_path / "s")[0]["mouth"]["curve"] == 0.31


def test_all_52_arkit_shapes_by_apples_names(drawn):
    pairs = ("eyeBlink eyeSquint eyeWide eyeLookUp eyeLookDown eyeLookIn eyeLookOut browDown browOuterUp cheekSquint noseSneer "
             "mouthSmile mouthFrown mouthDimple mouthStretch mouthPress mouthLowerDown mouthUpperUp").split()
    single = ("jawOpen jawForward jawLeft jawRight mouthClose mouthFunnel mouthPucker mouthLeft mouthRight mouthRollLower "
              "mouthRollUpper mouthShrugLower mouthShrugUpper browInnerUp cheekPuff tongueOut").split()
    want = {p + s for p in pairs for s in ("Left", "Right")} | set(single)
    assert len(want) == 52 and set(face.arkit()) == want
    m = render.Model(drawn[2])
    assert all(m.expressions.get(n) for n in want), "a shape that moves nothing"


def test_looking_in_keeps_the_iris_before_the_white(drawn):
    m = render.Model(drawn[2])
    head = m.P[m.bones["head"]]
    m.pose({})
    eye = render.camera([head[0], head[1] + 0.06, head[2]], 0.0, 0.42)
    bare = np.asarray(render.draw(m, eye, 200, 200, hide=("HairFront", "HairSide")), float)
    m.weights = {"eyeLookInLeft": 1.0}
    turned = np.asarray(render.draw(m, eye, 200, 200, hide=("HairFront", "HairSide")), float)
    amber = lambda im: ((im[..., 0] > 140) & (im[..., 2] < 90)).sum()
    assert amber(turned) > 0.85 * amber(bare)


def test_preview_draws_the_faces_under_the_lock(drawn, tmp_path):
    r = subprocess.run([sys.executable, str(HERE / "preview.py"), str(drawn[2]), "--out", str(tmp_path), "--only", "faces"], capture_output=True, text=True, timeout=600)
    assert r.returncode == 0, r.stderr
    assert (tmp_path / "faces.png").stat().st_size > 50_000


@pytest.fixture(scope="module")
def heads():
    return {n: face.Head(d) for n, d in (("drawn", drawings.read(SHEET)[0]), ("numbers", json.loads((HERE / "standin/design.json").read_text())))}


def jawline(head, yaw, step=0.05, px=1200):
    """How sharply the face's outline turns, in degrees, at each step of 0.05 head heights from the chin up to the ear."""
    th, t = np.linspace(-2.2, 2.2, 177), np.linspace(0, 0.6, 41)
    a, b = np.meshgrid(th, t, indexing="ij")
    p = head.around(np.abs(a), b)
    x = (p[..., 0] * np.sign(a) * np.cos(yaw) - p[..., 2] * np.sin(yaw) + 0.8) * px
    y = (0.7 - p[..., 1]) * px
    im = Image.new("L", (int(1.6 * px), int(0.75 * px)))
    d = ImageDraw.Draw(im)
    for i in range(len(th) - 1):
        for j in range(len(t) - 1):
            d.polygon([(x[k], y[k]) for k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))], fill=255)
    m = np.asarray(im) > 0
    low = np.flatnonzero(m.any(axis=1))[-1]
    cx, cy, r, q = np.flatnonzero(m[low]).mean(), 0.25 * px, np.arange(0.7 * px), []
    for w in np.linspace(0, 1.55, 600):  # out from the middle of the face, from straight down to level with the ear
        row, col = np.clip((cy + r * np.cos(w)).astype(int), 0, m.shape[0] - 1), np.clip((cx + r * np.sin(w)).astype(int), 0, m.shape[1] - 1)
        far = r[np.flatnonzero(m[row, col])[-1]] / px
        q.append([far * np.sin(w), 0.45 - far * np.cos(w)])
    q = np.array([k for k in q if k[1] < 0.42])
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    at = np.linspace(0, s[-1], int(s[-1] / step))
    v = np.diff(np.stack([np.interp(at, s, q[:, k]) for k in (0, 1)], -1), axis=0)
    return np.diff(np.degrees(np.arctan2(v[:, 1], v[:, 0])))


@pytest.mark.parametrize("degrees", [0, 20, 35, 45, 60])
def test_the_jaw_runs_in_one_soft_curve_from_ear_to_chin(heads, degrees):
    """It once ended below the ear in a square corner that stuck out past the neck."""
    for name, head in heads.items():
        turns = np.abs(jawline(head, np.radians(degrees)))
        assert len(turns) >= 8 and turns.max() <= 30, (name, degrees, turns.round())


def test_the_underside_of_the_jaw_ends_inside_the_neck(drawn):
    """A ledge wider than the neck was that corner, and its edge the brown line under it."""
    m = render.Model(drawn[2])
    m.pose({})
    part = {p["name"]: m.mesh(p)[0] for p in m.parts if p["name"] in ("Skin", "Neck")}
    chin, hh = m.P[m.named["contactChin"]], drawn[0]["head_height"]
    skin, neck = part["Skin"], part["Neck"]
    inner = skin[(np.abs(skin[:, 0]) < 0.12 * hh) & (skin[:, 2] < chin[2] - 0.12 * hh) & (skin[:, 1] < chin[1] + 0.16 * hh)]
    ring = neck[np.abs(neck[:, 1] - chin[1] - 0.14 * hh) < 0.06 * hh]
    middle = (ring.max(axis=0) + ring.min(axis=0)) / 2
    assert len(inner) > 10 and len(ring) >= 24
    low = inner[inner[:, 2] < middle[2]]
    assert np.hypot(*(low - middle)[:, [0, 2]].T).max() < np.hypot(*(ring - middle)[:, [0, 2]].T).max()


def test_the_profile_has_the_drawings_nose_and_lips(drawn):
    """The nose was a notch and the lips were flat: the mesh had too few rows on the middle line."""
    head = face.Head(drawn[0])
    v, tri, _ = face.skin_mesh(head)
    y, z = v[:, 1], v[:, 2]
    line = np.flatnonzero((np.abs(v[:, 0]) < 1e-6) & (z > 0.2) & (y < 0.5) & (y > 0.03))
    line = line[np.argsort(y[line])]
    at = np.linspace(0.05, 0.45, 161)
    assert np.abs(np.interp(at, y[line], z[line]) - head.profile(at)).max() < 0.012
    nose, lip = head.nose["y"], drawn[0]["mouth"]["y"]
    shape = lambda a: float(np.interp(a, y[line], z[line]))
    under = min(shape(a) for a in np.linspace(lip + 0.02, nose, 40))
    lips = max(shape(a) for a in np.linspace(lip - 0.02, lip + 0.04, 40))
    dip = min(shape(a) for a in np.linspace(lip - 0.08, lip - 0.01, 40))
    assert shape(nose + 0.006) - under > 0.035 and lips - under > 0.006 and lips - dip > 0.010


def test_the_crown_is_round(heads):
    """At Home's size the corners of its few rows showed against a plain background."""
    for name, head in heads.items():
        _, back, front, _ = hair.build(head)
        for p in (back, front):
            for a, b in zip(p["starts"], [*p["starts"][1:], len(p["verts"])]):
                middle = p["verts"][a:b].reshape(-1, len(hair.SECTION), 3).mean(axis=1)[:-1]
                over = p["t"][a:b].reshape(-1, len(hair.SECTION))[:-1, 0] > 0.62
                d = np.diff(middle, axis=0)
                d /= np.linalg.norm(d, axis=1, keepdims=True)
                turn = np.degrees(np.arccos(np.clip(np.einsum("ij,ij->i", d[:-1], d[1:]), -1, 1)))[over[1:-1]]
                if p is front or a >= p["starts"][head.spec["hair"]["back"]["layers"][0]["count"]]:
                    assert not len(turn) or turn.max() < 22, (name, turn.round())


def test_her_lids_rest_a_little_lower_than_drawn_wide_open(heads):
    for head in heads.values():
        e = head.spec["eye"]
        up, low = head.eye_curves()
        drawn_up, drawn_low = np.array(e["upper"]), np.array(e["lower"])
        gap = lambda u, l: (u[1:-1, 1] - np.interp(u[1:-1, 0], l[:, 0], l[:, 1])).max()
        assert gap(up, low) == pytest.approx(0.9 * gap(drawn_up, drawn_low) * e["scale"], rel=0.02)


# The thinking clip's held pose (motion-clips' pose sheet "think", key 4): pitch, yaw and roll in degrees.
THINK = {
    "hips": [-0.5, 0.0, 0.0], "spine": [0.6, -1.5, 0.4], "chest": [0.9, -1.8, 0.5], "upperChest": [0.9, -1.7, 0.8],
    "neck": [1.9, -2.4, 4.8], "head": [5.4, -4.5, 5.9], "rightShoulder": [-1.7, -5.7, 2.0], "rightUpperArm": [-37.1, 81.0, 32.4],
    "rightLowerArm": [-13.8, 113.1, -11.8], "rightHand": [-12.5, 46.3, 5.5], "rightIndexProximal": [0.0, -0.0, 58.5],
    "rightIndexIntermediate": [0.0, -0.0, 57.8], "rightIndexDistal": [0.0, -0.0, 57.8], "rightMiddleProximal": [-2.3, -1.3, 58.5],
    "rightMiddleIntermediate": [-2.1, -1.2, 57.8], "rightMiddleDistal": [-2.3, -1.2, 57.8], "rightRingProximal": [-1.7, -1.0, 58.5],
    "rightRingIntermediate": [-1.7, -1.0, 57.8], "rightRingDistal": [-1.8, -1.0, 57.8], "rightLittleProximal": [-6.8, 3.6, 62.3],
    "rightLittleIntermediate": [-5.5, -1.5, 57.7], "rightLittleDistal": [-3.3, -1.8, 57.8], "rightThumbMetacarpal": [5.5, -6.3, 3.0],
    "rightThumbProximal": [10.5, -16.1, -2.8], "rightThumbDistal": [26.4, -62.0, -15.9],
}


def test_a_thinking_hand_touches_the_chin_and_never_sinks_in(drawn, tmp_path):
    """The hand once went into the chin. The model names the place, so that a clip lands on any face."""
    other = tmp_path / "b.vrm"
    make.build(json.loads((HERE / "standin/design.json").read_text()), other)
    for path in (drawn[2], other):
        m = render.Model(path)
        assert m.parent[m.named[contact.POINT]] == m.bones["head"] and m.parent[m.named[contact.FINGER]] == m.named[contact.POINT]
        turn = lambda x, y, z: render.euler(0, y, 0) @ render.euler(x, 0, 0) @ render.euler(0, 0, z)
        m.pose({b: turn(*np.radians(a)) for b, a in THINK.items()})
        goal = m.P[m.named[contact.FINGER]]
        finger = lambda: (m.P[m.bones["rightIndexIntermediate"]] + m.P[m.bones["rightIndexDistal"]]) / 2
        assert contact.nearest(m) == "right" and 0.005 < np.linalg.norm(finger() - goal) < contact.FAR
        assert contact.touch(m, "right") > 0.99 and np.linalg.norm(finger() - goal) < 0.002
        assert -0.001 < contact.apart(m, "right") < 0.002
        side = contact.unit(m.P[m.bones["rightIndexProximal"]] - m.P[m.bones["rightLittleProximal"]])
        assert side @ contact.unit(m.P[m.named[contact.POINT]] - goal) > 0.98  # the thumb side lies under the jaw
        arm = [np.linalg.norm(m.P[m.bones[a]] - m.P[m.bones[b]]) for a, b in (("rightUpperArm", "rightLowerArm"), ("rightLowerArm", "rightHand"))]
        m.pose({})
        assert np.allclose(arm, [np.linalg.norm(m.P[m.bones[a]] - m.P[m.bones[b]]) for a, b in (("rightUpperArm", "rightLowerArm"), ("rightLowerArm", "rightHand"))])
        assert contact.touch(m, "right") == 0.0  # arms out: nothing moves


def test_a_clip_starts_at_rest_even_when_its_hand_goes_to_the_chin(drawn, tmp_path):
    """Finding the chin hand once left her in the held pose, so the clip began there and her hair whipped back."""
    names = ["hips", *THINK]
    key = lambda label, at, pose: {"label": label, "seconds": at, "hips_offset_m": [0, 0, 0], "joints": {b: {"pitch_yaw_roll": pose.get(b, [0, 0, 0])} for b in names}}
    clip = tmp_path / "think.json"
    clip.write_text(json.dumps({"keys": [key("rest", 0.0, {}), key("held", 1.0, THINK), key("down", 2.0, {})]}))
    m = render.Model(drawn[2])
    preview.MODEL[:] = [m, 1.6]
    frames = preview.play((clip, [0.0, 1.0]))
    hand, place = m.bones["rightIndexIntermediate"], m.named[contact.FINGER]
    away = [np.linalg.norm(P[hand] - P[place]) for _, P in frames]
    assert away[0] > 0.3 and away[1] < 0.03
    m.pose({})
    m.settle(1.5)
    hair = [s["tail"] for s in m.springs]
    assert np.abs(frames[0][1][hair] - m.P[hair]).max() < 1e-6
