"""From drawings alone: the made-up sheet in standin_drawn is read, built and compared with itself."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import drawings  # noqa: E402
import face  # noqa: E402
import head_parts  # noqa: E402
import likeness  # noqa: E402
import make  # noqa: E402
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
